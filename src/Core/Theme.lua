-- Carbon/Snow token tables for Frequency UI (spec section 6).
-- Pure core module: Roblox datatypes are only touched inside functions so
-- unit tests can run under luau.exe with the Shim installed.
local Util = require("Core.Util")

local Theme = {}

local STATUS = {
	Carbon = {
		Success = { 48, 209, 88 },
		Warning = { 255, 214, 10 },
		Error = { 255, 158, 150 },
		Info = { 108, 184, 255 },
	},
	Snow = {
		Success = { 10, 94, 39 },
		Warning = { 107, 74, 0 },
		Error = { 163, 27, 22 },
		Info = { 11, 74, 145 },
	},
}

local PALETTES = {
	Carbon = {
		Accent = { 255, 255, 255 },
		Window = { 11, 12, 14 },
		WindowTransparency = 0.12,
		Stroke = { 255, 255, 255 },
		StrokeTransparency = 0.86,
		Surface = { 255, 255, 255 },
		SurfaceTransparency = 0.94,
		Control = { 255, 255, 255 },
		ControlTransparency = 0.93,
		ControlHoverTransparency = 0.89,
		ControlPressedTransparency = 0.87,
		Track = { 255, 255, 255 },
		TrackTransparency = 0.86,
		Popover = { 15, 16, 19 },
		PopoverTransparency = 0.02,
		PopoverStrokeTransparency = 0.86,
		Text = { 255, 255, 255 },
		TextPrimaryTransparency = 0,
		TextSecondaryTransparency = 0.32,
		TextMutedTransparency = 0.40,
		TextPlaceholder = { 184, 188, 196 },
		ErrorFill = { 255, 90, 80 },
		Sidebar = { 7, 9, 13 },
		SidebarTransparency = 0.22,
		Divider = { 255, 255, 255 },
		DividerTransparency = 0.90,
		CardStrokeTransparency = 0.92,
		ControlStrokeTransparency = 0.88,
		GlowTransparency = 0.86,
	},
	Snow = {
		Accent = { 11, 12, 14 },
		Window = { 242, 243, 245 },
		WindowTransparency = 0.04,
		Stroke = { 11, 12, 14 },
		StrokeTransparency = 0.86,
		Surface = { 0, 0, 0 },
		SurfaceTransparency = 0.955,
		Control = { 0, 0, 0 },
		ControlTransparency = 0.94,
		ControlHoverTransparency = 0.90,
		ControlPressedTransparency = 0.88,
		Track = { 0, 0, 0 },
		TrackTransparency = 0.85,
		Popover = { 255, 255, 255 },
		PopoverTransparency = 0,
		PopoverStrokeTransparency = 0.86,
		Text = { 11, 12, 14 },
		TextPrimaryTransparency = 0,
		TextSecondaryTransparency = 0.28,
		TextMutedTransparency = 0.36,
		TextPlaceholder = { 74, 79, 87 },
		ErrorFill = { 198, 40, 40 },
		Sidebar = { 228, 232, 240 },
		SidebarTransparency = 0.45,
		Divider = { 11, 12, 14 },
		DividerTransparency = 0.90,
		CardStrokeTransparency = 0.90,
		ControlStrokeTransparency = 0.86,
		GlowTransparency = 0.90,
	},
}

local function rgb(channels)
	return Color3.fromRGB(channels[1], channels[2], channels[3])
end

function Theme.list()
	return { "Carbon", "Snow" }
end

function Theme.new(name, accent)
	local key = name
	if type(key) ~= "string" or PALETTES[key] == nil then
		if key ~= nil then
			warn("[Frequency] unknown theme '" .. tostring(key) .. "', falling back to Carbon")
		end
		key = "Carbon"
	end

	local p = PALETTES[key]
	local accentColor = rgb(p.Accent)
	if accent ~= nil and typeof(accent) == "Color3" then
		accentColor = accent
	end

	local onAccent = Util.contrastColor(accentColor)
	local textColor = rgb(p.Text)
	local status = STATUS[key]
	local errorFill = rgb(p.ErrorFill)
	local info = rgb(status.Info)

	return {
		Name = key,
		Accent = accentColor,
		OnAccent = onAccent,
		AccentPressed = accentColor:Lerp(onAccent, 0.14),

		WindowColor = rgb(p.Window),
		WindowTransparency = p.WindowTransparency,
		StrokeColor = rgb(p.Stroke),
		StrokeTransparency = p.StrokeTransparency,
		SurfaceColor = rgb(p.Surface),
		SurfaceTransparency = p.SurfaceTransparency,
		ControlColor = rgb(p.Control),
		ControlTransparency = p.ControlTransparency,
		ControlHoverTransparency = p.ControlHoverTransparency,
		ControlPressedTransparency = p.ControlPressedTransparency,
		TrackColor = rgb(p.Track),
		TrackTransparency = p.TrackTransparency,
		PopoverColor = rgb(p.Popover),
		PopoverTransparency = p.PopoverTransparency,
		PopoverStrokeTransparency = p.PopoverStrokeTransparency,
		SidebarColor = rgb(p.Sidebar),
		SidebarTransparency = p.SidebarTransparency,
		DividerColor = rgb(p.Divider),
		DividerTransparency = p.DividerTransparency,
		CardStrokeColor = rgb(p.Stroke),
		CardStrokeTransparency = p.CardStrokeTransparency,
		ControlStrokeColor = rgb(p.Stroke),
		ControlStrokeTransparency = p.ControlStrokeTransparency,
		GlowColor = info,
		GlowTransparency = p.GlowTransparency,

		TextPrimary = textColor,
		TextPrimaryTransparency = p.TextPrimaryTransparency,
		TextSecondary = textColor,
		TextSecondaryTransparency = p.TextSecondaryTransparency,
		TextMuted = textColor,
		TextMutedTransparency = p.TextMutedTransparency,
		TextPlaceholder = rgb(p.TextPlaceholder),
		DisabledText = textColor,
		DisabledTextTransparency = math.min(1, p.TextMutedTransparency + 0.25),
		DisabledControlTransparency = math.min(1, p.ControlTransparency + 0.30),
		DisabledIconTransparency = math.min(1, p.TextSecondaryTransparency + 0.30),

		Success = rgb(status.Success),
		Warning = rgb(status.Warning),
		Error = rgb(status.Error),
		Info = info,
		FocusRing = info,
		ErrorFill = errorFill,
		OnError = Util.contrastColor(errorFill),
		ScrimColor = Color3.fromRGB(0, 0, 0),
		ScrimTransparency = 0.45,

		RadiusWindow = 20,
		RadiusCard = 14,
		RadiusRow = 12,
		RadiusControl = 10,
		RadiusSmall = 8,
		RadiusPill = 999,
		FontFamily = "rbxasset://fonts/families/GothamSSm.json",
		TextTitle = 16,
		TextHeading = 13,
		TextLabel = 14,
		TextBody = 13,
		TextSmall = 12,
		TitlebarHeight = 48,
		SidebarWidth = 208,
		RowHeight = 56,
		RowCompactHeight = 44,
		SectionPadding = 10,
		SectionGap = 10,
		ElementGap = 6,
		ContentPadding = 16,
		MotionFast = 0.12,
		MotionNormal = 0.18,
	}
end

return Theme
