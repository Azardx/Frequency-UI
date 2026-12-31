-- Button row: pill-styled Row with a full-size transparent TextButton overlay.
-- Variants: Default (outlined pill), Accent (solid accent pill, OnAccent text), Danger (Error title and outline).
local Row = require("UI.Row")
local New = require("Core.New")
local Util = require("Core.Util")

local Button = {}

local function resolveStyle(theme, variant, row)
	if variant == "Accent" then
		row.Root.BackgroundColor3 = theme.Accent
		row.Root.BackgroundTransparency = 0
		row.Stroke.Color = theme.Accent
		row.Stroke.Transparency = 0
		row.Title.TextColor3 = theme.OnAccent
		row.Title.TextTransparency = 0
		if row.Desc ~= nil then
			row.Desc.TextColor3 = theme.OnAccent
			row.Desc.TextTransparency = 0
		end
		return true
	elseif variant == "Danger" then
		row.Root.BackgroundColor3 = theme.ControlColor
		row.Root.BackgroundTransparency = theme.ControlTransparency
		row.Stroke.Color = theme.ErrorFill
		row.Stroke.Transparency = 0.4
		row.Title.TextColor3 = theme.Error
		row.Title.TextTransparency = 0
		if row.Desc ~= nil then
			row.Desc.TextColor3 = theme.TextSecondary
			row.Desc.TextTransparency = theme.TextSecondaryTransparency
		end
	else
		row.Root.BackgroundColor3 = theme.ControlColor
		row.Root.BackgroundTransparency = theme.ControlTransparency
		row.Stroke.Color = theme.ControlStrokeColor
		row.Stroke.Transparency = theme.ControlStrokeTransparency
		row.Title.TextColor3 = theme.TextPrimary
		row.Title.TextTransparency = 0
		if row.Desc ~= nil then
			row.Desc.TextColor3 = theme.TextSecondary
			row.Desc.TextTransparency = theme.TextSecondaryTransparency
		end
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
		_noSeparator = true,
	})
	row.Corner.CornerRadius = UDim.new(0, config.Desc ~= nil and theme.RadiusRow or theme.RadiusPill)
	row.Title.TextXAlignment = Enum.TextXAlignment.Center
	row.Title.Position = UDim2.new(0, 12, row.Title.Position.Y.Scale, row.Title.Position.Y.Offset)
	row.Title.Size = UDim2.new(1, -24, row.Title.Size.Y.Scale, row.Title.Size.Y.Offset)
	if row.Desc ~= nil then
		row.Desc.TextXAlignment = Enum.TextXAlignment.Center
		row.Desc.Position = UDim2.new(0, 12, 0, 29)
		row.Desc.Size = UDim2.new(1, -24, 0, 16)
	end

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
	local disabled = config.Disabled == true
	local h, p, u = 0, nil, Enum.UserInputType
	local rowTween = nil
	local endedConnection = nil

	local function f()
		if destroyed or disabled then
			return
		end
		if rowTween ~= nil then
			rowTween:Cancel()
			rowTween = nil
		end
		rowTween = ctx.Motion:Tween(row.Root, theme.MotionFast, {
			BackgroundTransparency = isAccent and 0
				or p and theme.ControlPressedTransparency
				or h == 1 and theme.ControlHoverTransparency
				or theme.ControlTransparency,
			BackgroundColor3 = isAccent and (p and theme.AccentPressed or theme.Accent) or nil,
		})
	end

	local function activate()
		if destroyed or disabled then
			return
		end
		if config.Callback ~= nil then
			Util.safeCall(config.Callback)
		end
	end

	table.insert(connections, overlay.Activated:Connect(activate))
	local focusItem = ctx.Window:_AddFocus(row.Root, activate)

	local function stopPress()
		if endedConnection ~= nil then
			endedConnection:Disconnect()
			endedConnection = nil
		end
	end

	local function resetPress()
		p = nil
		stopPress()
	end

	overlay.InputBegan:Connect(function(i)
		if disabled then
			return
		end
		local k = i.UserInputType
		if not p and (k == u.MouseButton1 or k == u.Touch) then
			p = i
			if endedConnection == nil then
				endedConnection = game:GetService("UserInputService").InputEnded:Connect(function(ended)
					if not disabled and p and ended.UserInputType == p.UserInputType then
						p = nil
						stopPress()
						f()
					end
				end)
			end
			f()
		end
	end)

	overlay.MouseEnter:Connect(function()
		if disabled then
			return
		end
		h = 1
		f()
	end)

	overlay.MouseLeave:Connect(function()
		if disabled then
			return
		end
		h = 0
		resetPress()
		f()
	end)

	local function applyMuted()
		row.Root.BackgroundColor3 = theme.ControlColor
		row.Root.BackgroundTransparency = theme.DisabledControlTransparency
		row.Stroke.Color = theme.ControlStrokeColor
		row.Stroke.Transparency = theme.ControlStrokeTransparency
	end

	if disabled then
		row.SetDisabled(true)
		applyMuted()
		overlay.Active = false
		ctx.Window:_DisableFocus(focusItem, true)
	end

	local handle = {
		Instance = row.Root,
		_pill = true,
	}

	handle.GetDisabled = function()
		if destroyed then
			return false
		end
		return disabled
	end

	handle.SetDisabled = function(value)
		if destroyed then
			return
		end
		local nextValue = value == true
		if nextValue == disabled then
			return
		end
		disabled = nextValue
		if disabled then
			h = 0
			resetPress()
			if rowTween ~= nil then
				rowTween:Cancel()
				rowTween = nil
			end
			row.SetDisabled(true)
			applyMuted()
			overlay.Active = false
			ctx.Window:_DisableFocus(focusItem, true)
		else
			row.SetDisabled(false)
			resolveStyle(theme, config.Variant, row)
			overlay.Active = true
			ctx.Window:_DisableFocus(focusItem, false)
			f()
		end
	end

	handle.Destroy = function()
		if destroyed then
			return
		end
		destroyed = true
		stopPress()
		for index = 1, #connections do
			connections[index]:Disconnect()
		end
		table.clear(connections)
		ctx.Window:_RemoveFocus(focusItem)
		overlay:Destroy()
		row.Destroy()
	end

	return handle
end

return Button
