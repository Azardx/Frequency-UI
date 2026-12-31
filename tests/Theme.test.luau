-- tests/Theme.test.luau
local Test = require("Test")
local Theme = require("Core.Theme")
local Shim = require("Shim")

local colorMeta = getmetatable(Color3.new(0, 0, 0))
if colorMeta.__index == nil then
	colorMeta.__index = Color3
	function Color3.Lerp(self, goal, alpha)
		return Color3.new(self.R + (goal.R - self.R) * alpha, self.G + (goal.G - self.G) * alpha, self.B + (goal.B - self.B) * alpha)
	end
end

local DARK_TEXT = Color3.fromRGB(11, 12, 14)
local WHITE = Color3.new(1, 1, 1)
local BACKDROPS = {
	Color3.fromRGB(0, 0, 0),
	Color3.fromRGB(128, 128, 128),
	Color3.fromRGB(255, 255, 255),
}

local function linearChannel(channel)
	if channel <= 0.04045 then
		return channel / 12.92
	end
	return ((channel + 0.055) / 1.055) ^ 2.4
end

local function luminance(color)
	return 0.2126 * linearChannel(color.R) + 0.7152 * linearChannel(color.G) + 0.0722 * linearChannel(color.B)
end

local function contrast(first, second)
	local a = luminance(first)
	local b = luminance(second)
	return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05)
end

local function composite(foreground, transparency, background)
	return Color3.new(
		foreground.R * (1 - transparency) + background.R * transparency,
		foreground.G * (1 - transparency) + background.G * transparency,
		foreground.B * (1 - transparency) + background.B * transparency
	)
end

local function colorDistance(first, second)
	return math.abs(first.R - second.R) + math.abs(first.G - second.G) + math.abs(first.B - second.B)
end

local function surfacesFor(theme)
	local surfaces = {}
	for _, backdrop in ipairs(BACKDROPS) do
		local window = composite(theme.WindowColor, theme.WindowTransparency, backdrop)
		table.insert(surfaces, window)
		table.insert(surfaces, composite(theme.SurfaceColor, theme.SurfaceTransparency, window))
		table.insert(surfaces, composite(theme.ControlColor, theme.ControlTransparency, window))
		table.insert(surfaces, composite(theme.ControlColor, theme.ControlHoverTransparency, window))
		table.insert(surfaces, composite(theme.ControlColor, theme.ControlPressedTransparency, window))
		table.insert(surfaces, composite(theme.PopoverColor, theme.PopoverTransparency, window))
	end
	return surfaces
end

Test.case("carbon tokens match spec", function()
	local c = Theme.new()
	Test.equal(c.Name, "Carbon")
	Test.equal(c.WindowColor, Color3.fromRGB(20, 20, 19))
	Test.equal(c.WindowTransparency, 0.04)
	Test.equal(c.SurfaceTransparency, 0.945)
	Test.equal(c.ControlTransparency, 0.935)
	Test.equal(c.ControlHoverTransparency, 0.90)
	Test.equal(c.ControlPressedTransparency, 0.88)
	Test.equal(c.RowHoverTransparency, 0.93)
	Test.equal(c.RowPressedTransparency, 0.90)
	Test.equal(c.TrackTransparency, 0.88)
	Test.equal(c.RadiusWindow, 16); Test.equal(c.RadiusCard, 14); Test.equal(c.RadiusRow, 12)
	Test.equal(c.TitlebarHeight, 48); Test.equal(c.SidebarWidth, 208)
	Test.equal(c.RowHeight, 56); Test.equal(c.RowCompactHeight, 44)
	Test.equal(c.MotionFast, 0.12); Test.equal(c.MotionNormal, 0.18)
	Test.equal(c.FontFamily, "rbxasset://fonts/families/GothamSSm.json")
	Test.equal(c.Accent, Color3.fromRGB(237, 224, 180))
	Test.equal(c.OnAccent, DARK_TEXT)
end)

Test.case("snow tokens, accent override and fallback", function()
	local s = Theme.new("Snow")
	Test.equal(s.Name, "Snow")
	Test.equal(s.WindowColor, Color3.fromRGB(244, 242, 237))
	Test.equal(s.Accent, Color3.fromRGB(28, 27, 24))
	Test.equal(s.OnAccent, WHITE)
	Test.equal(s.Success, Color3.fromRGB(10, 94, 39))
	Test.equal(s.Error, Color3.fromRGB(163, 27, 22))
	local t = Theme.new("Carbon", Color3.fromRGB(10, 132, 255))
	Test.equal(t.Accent, Color3.fromRGB(10, 132, 255))
	Test.equal(t.OnAccent, DARK_TEXT)
	Test.equal(Theme.new("Nope").Name, "Carbon")
	Test.deepEqual(Theme.list(), { "Carbon", "Snow" })
end)

Test.case("carbon full palette matches spec section 6", function()
	local c = Theme.new("Carbon")
	Test.equal(c.Accent, Color3.fromRGB(237, 224, 180))
	Test.equal(c.OnAccent, Color3.fromRGB(11, 12, 14))
	Test.equal(c.StrokeColor, Color3.fromRGB(255, 250, 240))
	Test.equal(c.StrokeTransparency, 0.88)
	Test.equal(c.SurfaceColor, Color3.fromRGB(255, 250, 240))
	Test.equal(c.SurfaceTransparency, 0.945)
	Test.equal(c.ControlColor, Color3.fromRGB(255, 250, 240))
	Test.equal(c.ControlTransparency, 0.935)
	Test.equal(c.ControlHoverTransparency, 0.90)
	Test.equal(c.ControlPressedTransparency, 0.88)
	Test.equal(c.RowHoverTransparency, 0.93)
	Test.equal(c.RowPressedTransparency, 0.90)
	Test.equal(c.TrackColor, Color3.fromRGB(255, 250, 240))
	Test.equal(c.TrackTransparency, 0.88)
	Test.equal(c.PopoverColor, Color3.fromRGB(26, 25, 23))
	Test.equal(c.PopoverTransparency, 0.02)
	Test.equal(c.PopoverStrokeTransparency, 0.86)
	Test.equal(c.TextPrimary, Color3.fromRGB(245, 243, 238))
	Test.equal(c.TextPrimaryTransparency, 0)
	Test.equal(c.TextSecondary, Color3.fromRGB(245, 243, 238))
	Test.equal(c.TextSecondaryTransparency, 0.34)
	Test.equal(c.TextMuted, Color3.fromRGB(245, 243, 238))
	Test.equal(c.TextMutedTransparency, 0.43)
	Test.equal(c.TextPlaceholder, Color3.fromRGB(168, 164, 156))
	Test.equal(c.FocusRing, c.Accent)
	Test.equal(c.GlowColor, c.Accent)
	Test.equal(c.Success, Color3.fromRGB(48, 209, 88))
	Test.equal(c.Warning, Color3.fromRGB(255, 214, 10))
	Test.equal(c.Error, Color3.fromRGB(255, 158, 150))
	Test.equal(c.Info, Color3.fromRGB(108, 184, 255))
	Test.equal(c.ErrorFill, Color3.fromRGB(255, 90, 80))
	Test.equal(c.OnError, DARK_TEXT)
	Test.equal(c.ScrimColor, Color3.new(0, 0, 0))
	Test.equal(c.ScrimTransparency, 0.45)
end)

Test.case("snow full palette and per-theme status colors", function()
	local s = Theme.new("Snow")
	Test.equal(s.StrokeColor, Color3.fromRGB(28, 27, 24))
	Test.equal(s.StrokeTransparency, 0.86)
	Test.equal(s.WindowTransparency, 0.04)
	Test.equal(s.SurfaceColor, Color3.new(0, 0, 0))
	Test.equal(s.SurfaceTransparency, 0.955)
	Test.equal(s.ControlColor, Color3.new(0, 0, 0))
	Test.equal(s.ControlTransparency, 0.94)
	Test.equal(s.ControlHoverTransparency, 0.9)
	Test.equal(s.ControlPressedTransparency, 0.88)
	Test.equal(s.RowHoverTransparency, 0.92)
	Test.equal(s.RowPressedTransparency, 0.88)
	Test.equal(s.TrackColor, Color3.new(0, 0, 0))
	Test.equal(s.TrackTransparency, 0.85)
	Test.equal(s.PopoverColor, Color3.fromRGB(252, 251, 248))
	Test.equal(s.PopoverTransparency, 0)
	Test.equal(s.PopoverStrokeTransparency, 0.86)
	Test.equal(s.TextPrimary, Color3.fromRGB(11, 12, 14))
	Test.equal(s.TextPrimaryTransparency, 0)
	Test.equal(s.TextSecondary, Color3.fromRGB(11, 12, 14))
	Test.equal(s.TextSecondaryTransparency, 0.28)
	Test.equal(s.TextMuted, Color3.fromRGB(11, 12, 14))
	Test.equal(s.TextMutedTransparency, 0.36)
	Test.equal(s.TextPlaceholder, Color3.fromRGB(74, 79, 87))
	Test.equal(s.FocusRing, s.Accent)
	Test.equal(s.Success, Color3.fromRGB(10, 94, 39))
	Test.equal(s.Warning, Color3.fromRGB(107, 74, 0))
	Test.equal(s.Error, Color3.fromRGB(163, 27, 22))
	Test.equal(s.Info, Color3.fromRGB(11, 74, 145))
	Test.equal(s.ErrorFill, Color3.fromRGB(198, 40, 40))
	Test.equal(s.OnError, WHITE)
	Test.equal(s.ScrimColor, Color3.new(0, 0, 0))
	Test.equal(s.ScrimTransparency, 0.45)
end)

Test.case("text and placeholder tokens meet WCAG AA across backdrops", function()
	for _, name in ipairs(Theme.list()) do
		local theme = Theme.new(name)
		local surfaces = surfacesFor(theme)
		Test.truthy(colorDistance(theme.TextPlaceholder, theme.TextPrimary) > 0.05, name .. " placeholder must differ from primary")
		Test.truthy(colorDistance(theme.TextPlaceholder, theme.TextSecondary) > 0.05, name .. " placeholder must differ from secondary")
		for index, surface in ipairs(surfaces) do
			local primary = composite(theme.TextPrimary, theme.TextPrimaryTransparency, surface)
			local secondary = composite(theme.TextSecondary, theme.TextSecondaryTransparency, surface)
			local muted = composite(theme.TextMuted, theme.TextMutedTransparency, surface)
			local entries = {
				{ "TextPrimary", contrast(primary, surface) },
				{ "TextSecondary", contrast(secondary, surface) },
				{ "TextMuted", contrast(muted, surface) },
				{ "TextPlaceholder", contrast(theme.TextPlaceholder, surface) },
			}
			for _, entry in ipairs(entries) do
				Test.truthy(entry[2] >= 4.5, name .. " " .. entry[1] .. " contrast " .. tostring(entry[2]) .. " on surface " .. index)
			end
			Test.truthy(colorDistance(theme.TextPlaceholder, primary) > 0.05, name .. " effective placeholder must differ from effective primary on surface " .. index)
		end
	end
end)

Test.case("semantic status foregrounds and ErrorFill meet WCAG contrast", function()
	for _, name in ipairs(Theme.list()) do
		local theme = Theme.new(name)
		local surfaces = surfacesFor(theme)
		for index, surface in ipairs(surfaces) do
			local statuses = {
				{ "Success", theme.Success },
				{ "Warning", theme.Warning },
				{ "Error", theme.Error },
				{ "Info", theme.Info },
			}
			for _, entry in ipairs(statuses) do
				local ratio = contrast(entry[2], surface)
				Test.truthy(ratio >= 4.5, name .. " " .. entry[1] .. " contrast " .. tostring(ratio) .. " on surface " .. index)
			end
			local fillRatio = contrast(theme.ErrorFill, surface)
			Test.truthy(fillRatio >= 3, name .. " ErrorFill graphic contrast " .. tostring(fillRatio) .. " on surface " .. index)
		end
		local onErrorRatio = contrast(theme.OnError, theme.ErrorFill)
		Test.truthy(onErrorRatio >= 4.5, name .. " OnError contrast " .. tostring(onErrorRatio))
		Test.truthy(colorDistance(theme.ErrorFill, theme.Error) > 0.05, name .. " ErrorFill must differ from Error foreground")
	end
end)

Test.case("focus ring token meets non-text contrast", function()
	for _, name in ipairs(Theme.list()) do
		local theme = Theme.new(name)
		for index, surface in ipairs(surfacesFor(theme)) do
			local ratio = contrast(theme.FocusRing, surface)
			Test.truthy(ratio >= 3, name .. " FocusRing contrast " .. tostring(ratio) .. " on surface " .. index)
		end
	end
end)

Test.case("pressed control surface is distinct from normal and hover", function()
	for _, name in ipairs(Theme.list()) do
		local theme = Theme.new(name)
		Test.truthy(theme.ControlTransparency > theme.ControlHoverTransparency, name .. " normal must be more transparent than hover")
		Test.truthy(theme.ControlHoverTransparency - theme.ControlPressedTransparency >= 0.02, name .. " pressed must be distinct from hover")
		for index, backdrop in ipairs(BACKDROPS) do
			local window = composite(theme.WindowColor, theme.WindowTransparency, backdrop)
			local normal = composite(theme.ControlColor, theme.ControlTransparency, window)
			local hover = composite(theme.ControlColor, theme.ControlHoverTransparency, window)
			local pressed = composite(theme.ControlColor, theme.ControlPressedTransparency, window)
			Test.truthy(colorDistance(pressed, hover) > 0.01, name .. " pressed must differ visually from hover on backdrop " .. index)
			Test.truthy(colorDistance(pressed, normal) > 0.01, name .. " pressed must differ visually from normal on backdrop " .. index)
		end
	end
end)

Test.case("layout, typography and motion constants", function()
	local c = Theme.new()
	Test.equal(c.RadiusWindow, 16)
	Test.equal(c.RadiusCard, 14)
	Test.equal(c.RadiusRow, 12)
	Test.equal(c.RadiusControl, 10)
	Test.equal(c.RadiusSmall, 8)
	Test.equal(c.RadiusPill, 999)
	Test.equal(c.FontFamily, "rbxasset://fonts/families/GothamSSm.json")
	Test.equal(c.TextTitle, 16)
	Test.equal(c.TextHeading, 13)
	Test.equal(c.TextLabel, 14)
	Test.equal(c.TextBody, 13)
	Test.equal(c.TextSmall, 12)
	Test.equal(c.TitlebarHeight, 48)
	Test.equal(c.SidebarWidth, 208)
	Test.equal(c.RowHeight, 56)
	Test.equal(c.RowCompactHeight, 44)
	Test.equal(c.SectionPadding, 12)
	Test.equal(c.SectionGap, 10)
	Test.equal(c.ElementGap, 8)
	Test.equal(c.ContentPadding, 16)
	Test.equal(c.MotionFast, 0.12)
	Test.equal(c.MotionNormal, 0.18)
end)

Test.case("accent pressed token keeps text contrast and follows override", function()
	for _, name in ipairs(Theme.list()) do
		local theme = Theme.new(name)
		Test.equal(theme.AccentPressed, theme.Accent:Lerp(theme.OnAccent, 0.14))
		Test.truthy(colorDistance(theme.AccentPressed, theme.Accent) > 0.02, name .. " AccentPressed must differ from Accent")
		local ratio = contrast(theme.OnAccent, theme.AccentPressed)
		Test.truthy(ratio >= 4.5, name .. " OnAccent over AccentPressed contrast " .. tostring(ratio))
	end
	local custom = Theme.new("Carbon", Color3.fromRGB(0, 150, 255))
	Test.equal(custom.AccentPressed, custom.Accent:Lerp(custom.OnAccent, 0.14))
	Test.truthy(colorDistance(custom.AccentPressed, custom.Accent) > 0.02, "custom AccentPressed must differ from Accent")
	local customRatio = contrast(custom.OnAccent, custom.AccentPressed)
	Test.truthy(customRatio >= 4.5, "custom OnAccent over AccentPressed contrast " .. tostring(customRatio))
end)

Test.case("accent override recomputes OnAccent and is isolated", function()
	local bright = Theme.new("Carbon", Color3.fromRGB(255, 230, 0))
	Test.equal(bright.Accent, Color3.fromRGB(255, 230, 0))
	Test.equal(bright.OnAccent, Color3.fromRGB(11, 12, 14))
	local dark = Theme.new("Snow", Color3.fromRGB(20, 40, 200))
	Test.equal(dark.Accent, Color3.fromRGB(20, 40, 200))
	Test.equal(dark.OnAccent, Color3.new(1, 1, 1))
	local plain = Theme.new("Snow")
	Test.equal(plain.Accent, Color3.fromRGB(28, 27, 24))
	Test.equal(plain.OnAccent, Color3.new(1, 1, 1))
	Test.equal(Theme.new("Carbon"), Theme.new("Carbon"))
end)

Test.case("unknown theme warns and list is fresh", function()
	local before = #Shim.warnings
	local fallback = Theme.new("Nope", nil)
	Test.equal(fallback.Name, "Carbon")
	Test.equal(#Shim.warnings, before + 1)
	Test.truthy(string.find(Shim.warnings[#Shim.warnings], "Nope", 1, true) ~= nil)
	Test.truthy(string.find(Shim.warnings[#Shim.warnings], "[Frequency]", 1, true) ~= nil)
	local list = Theme.list()
	Test.deepEqual(list, { "Carbon", "Snow" })
	Test.truthy(list ~= Theme.list())
end)

Test.case("disabled tokens derive from muted and control tokens in both themes", function()
	local expected = {
		Carbon = { textTransparency = 0.68, controlTransparency = 1, iconTransparency = 0.64 },
		Snow = { textTransparency = 0.61, controlTransparency = 1, iconTransparency = 0.58 },
	}
	for _, name in ipairs(Theme.list()) do
		local theme = Theme.new(name)
		local values = expected[name]
		Test.equal(theme.DisabledText, theme.TextMuted)
		Test.truthy(math.abs(theme.DisabledTextTransparency - values.textTransparency) < 1e-9, name .. " DisabledTextTransparency")
		Test.truthy(math.abs(theme.DisabledControlTransparency - values.controlTransparency) < 1e-9, name .. " DisabledControlTransparency")
		Test.truthy(math.abs(theme.DisabledIconTransparency - values.iconTransparency) < 1e-9, name .. " DisabledIconTransparency")
		Test.truthy(math.abs(theme.DisabledTextTransparency - math.min(1, theme.TextMutedTransparency + 0.25)) < 1e-9)
		Test.truthy(math.abs(theme.DisabledControlTransparency - math.min(1, theme.ControlTransparency + 0.30)) < 1e-9)
		Test.truthy(math.abs(theme.DisabledIconTransparency - math.min(1, theme.TextSecondaryTransparency + 0.30)) < 1e-9)
		Test.truthy(theme.DisabledTextTransparency > theme.TextMutedTransparency, name .. " disabled text must be more muted")
	end
end)
