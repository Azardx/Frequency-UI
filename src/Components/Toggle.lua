-- Toggle row: whole row clickable, animated pill switch inside the control slot.
local Row = require("UI.Row")
local State = require("Core.State")
local Util = require("Core.Util")
local New = require("Core.New")

local Toggle = {}

local TRACK_WIDTH = 40
local TRACK_HEIGHT = 22
local KNOB_SIZE = 16
local KNOB_Y = 3
local KNOB_OFF_X = 3
local KNOB_ON_X = 21
local KNOB_DURATION = 0.12

function Toggle(ctx, config)
	config = config or {}
	local theme = ctx.Theme
	local disabled = config.Disabled == true
	local row = Row.new(ctx, {
		Title = config.Title,
		Desc = config.Desc,
		ReserveWidth = TRACK_WIDTH,
	})

	local state = State.new(ctx.Store, config.Flag, not not config.Default)

	local knob = New("Frame", {
		Name = "Knob",
		Size = UDim2.fromOffset(KNOB_SIZE, KNOB_SIZE),
		Position = UDim2.fromOffset(KNOB_OFF_X, KNOB_Y),
		BackgroundColor3 = theme.TextPrimary,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(1, 0),
		}),
	})

	local track = New("Frame", {
		Name = "Track",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(TRACK_WIDTH, TRACK_HEIGHT),
		BackgroundColor3 = theme.TrackColor,
		BackgroundTransparency = theme.TrackTransparency,
		BorderSizePixel = 0,
		Parent = row.Control,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(1, 0),
		}),
		New("UIStroke", {
			Color = theme.ControlStrokeColor,
			Transparency = theme.ControlStrokeTransparency,
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		knob,
	})

	local overlay = New("TextButton", {
		Name = "Overlay",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Active = not disabled,
		ZIndex = 5,
		Parent = row.Root,
	})

	local handle = {
		Instance = row.Root,
	}

	local connections = {}
	local destroyed = false
	local knobTween = nil
	local focusItem = nil
	local h, p, u = 0, nil, Enum.UserInputType
	local endedConnection = nil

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

	local function f()
		if destroyed or disabled then
			return
		end
		local transparency
		if row.Compact then
			transparency = p and theme.ControlPressedTransparency
				or h == 1 and theme.ControlHoverTransparency
				or theme.ControlTransparency
		else
			transparency = p and theme.RowPressedTransparency
				or h == 1 and theme.RowHoverTransparency
				or 1
		end
		ctx.Motion:Tween(row.Root, theme.MotionFast, {
			BackgroundTransparency = transparency,
		})
	end

	local function apply(checked, animate)
		if destroyed then
			return
		end
		if disabled then
			track.BackgroundColor3 = theme.ControlColor
			track.BackgroundTransparency = theme.DisabledControlTransparency
			knob.BackgroundColor3 = theme.DisabledText
			knob.BackgroundTransparency = theme.DisabledTextTransparency
		elseif checked then
			track.BackgroundColor3 = theme.Accent
			track.BackgroundTransparency = 0
			knob.BackgroundColor3 = theme.OnAccent
			knob.BackgroundTransparency = 0
		else
			track.BackgroundColor3 = theme.TrackColor
			track.BackgroundTransparency = theme.TrackTransparency
			knob.BackgroundColor3 = theme.TextPrimary
			knob.BackgroundTransparency = 0.25
		end
		local target
		if checked then
			target = UDim2.fromOffset(KNOB_ON_X, KNOB_Y)
		else
			target = UDim2.fromOffset(KNOB_OFF_X, KNOB_Y)
		end
		if knobTween ~= nil then
			knobTween:Cancel()
			knobTween = nil
		end
		if animate and not disabled and ctx.Motion ~= nil then
			knobTween = ctx.Motion:Tween(
				knob,
				KNOB_DURATION,
				{ Position = target },
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.Out
			)
		else
			knob.Position = target
		end
	end

	apply(not not state:Get(), false)
	if disabled then
		row.SetDisabled(true)
	end

	handle.Get = function()
		return not not state:Get()
	end

	handle.Set = function(value)
		if destroyed then
			return
		end
		state:Set(not not value)
	end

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
		disabled = value == true
		row.SetDisabled(disabled)
		overlay.Active = not disabled
		if disabled then
			h = 0
			resetPress()
		end
		ctx.Window:_DisableFocus(focusItem, disabled)
		apply(not not state:Get(), false)
		f()
	end

	handle.OnChanged = function(fn)
		if destroyed then
			return {
				Connected = false,
				Disconnect = function() end,
			}
		end
		return state:OnChanged(fn)
	end

	table.insert(connections, state:OnChanged(function()
		if destroyed then
			return
		end
		apply(not not state:Get(), true)
	end))

	local function activate()
		if destroyed or disabled then
			return
		end
		local nextValue = not handle.Get()
		if state:Set(nextValue) and config.Callback ~= nil then
			Util.safeCall(config.Callback, state:Get())
		end
	end

	table.insert(connections, overlay.Activated:Connect(activate))
	focusItem = ctx.Window:_AddFocus(row.Root, activate)
	if disabled then
		ctx.Window:_DisableFocus(focusItem, true)
	end

	overlay.InputBegan:Connect(function(i)
		if destroyed or disabled then
			return
		end
		local k = i.UserInputType
		if not p and (k == u.MouseButton1 or k == u.Touch) then
			p = i
			if endedConnection == nil then
				endedConnection = game:GetService("UserInputService").InputEnded:Connect(function(ended)
					if destroyed or disabled then
						return
					end
					if p and ended.UserInputType == p.UserInputType then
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
		if destroyed or disabled then
			return
		end
		h = 1
		f()
	end)

	overlay.MouseLeave:Connect(function()
		if destroyed or disabled then
			return
		end
		h = 0
		resetPress()
		f()
	end)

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
		if knobTween ~= nil then
			knobTween:Cancel()
			knobTween = nil
		end
		state:Destroy()
		row.Destroy()
	end

	return handle
end

return Toggle
