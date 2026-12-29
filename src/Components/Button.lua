-- Button row: base Row with a full-size transparent TextButton overlay.
-- Variants: Default (surface hover), Accent (accent fill, OnAccent text, no hover), Danger (Error title/bar, surface hover).
local Row = require("UI.Row")
local New = require("Core.New")
local Util = require("Core.Util")

local Button = {}

local function resolveStyle(theme, variant, row)
	if variant == "Accent" then
		row.Root.BackgroundColor3 = theme.Accent
		row.Root.BackgroundTransparency = 0
		row.Accent.BackgroundColor3 = theme.OnAccent
		row.Title.TextColor3 = theme.OnAccent
		row.Title.TextTransparency = 0
		if row.Desc ~= nil then
			row.Desc.TextColor3 = theme.OnAccent
			row.Desc.TextTransparency = 0
		end
		return true
	elseif variant == "Danger" then
		row.Title.TextColor3 = theme.Error
		row.Accent.BackgroundColor3 = theme.Error
	end
	return false
end

function Button(ctx, config)
	config = config or {}
	local theme = ctx.Theme
	local row = Row.new(ctx, {
		Title = config.Title,
		Desc = config.Desc,
		ReserveWidth = 0,
	})

	local isAccent = resolveStyle(theme, config.Variant, row)

	local overlay = New("TextButton", {
		Name = "Overlay",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 5,
		Parent = row.Root,
	})

	local connections = {}
	local destroyed = false

	table.insert(connections, overlay.Activated:Connect(function()
		if destroyed then
			return
		end
		if config.Callback ~= nil then
			Util.safeCall(config.Callback)
		end
	end))

	if not isAccent then
		local function setHover(hovered)
			if destroyed then
				return
			end
			local target = hovered and theme.ControlHoverTransparency or theme.ControlTransparency
			if ctx.LowPower or ctx.Motion == nil then
				row.Root.BackgroundTransparency = target
			else
				ctx.Motion:Tween(row.Root, theme.MotionFast, { BackgroundTransparency = target })
			end
		end

		table.insert(connections, overlay.MouseEnter:Connect(function()
			setHover(true)
		end))
		table.insert(connections, overlay.MouseLeave:Connect(function()
			setHover(false)
		end))
	end

	local handle = {
		Instance = row.Root,
	}

	handle.Destroy = function()
		if destroyed then
			return
		end
		destroyed = true
		for index = 1, #connections do
			connections[index]:Disconnect()
		end
		table.clear(connections)
		overlay:Destroy()
		row.Destroy()
	end

	return handle
end

return Button
