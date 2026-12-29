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
		knob,
	})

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

	local handle = {
		Instance = row.Root,
	}

	local connections = {}
	local destroyed = false
	local knobTween = nil
	local h, p, u = 0, nil, Enum.UserInputType

	local function f()
		ctx.Motion:Tween(row.Root, theme.MotionFast, {
			BackgroundTransparency = p and theme.ControlPressedTransparency
				or h and theme.ControlHoverTransparency
				or theme.ControlTransparency,
		})
	end

	local function apply(checked, animate)
		if destroyed then
			return
		end
		if checked then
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
		if animate and ctx.Motion ~= nil then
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

	handle.Get = function()
		return not not state:Get()
	end

	handle.Set = function(value)
		if destroyed then
			return
		end
		state:Set(not not value)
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
		if destroyed then
			return
		end
		local nextValue = not handle.Get()
		if state:Set(nextValue) and config.Callback ~= nil then
			Util.safeCall(config.Callback, state:Get())
		end
	end

	table.insert(connections, overlay.Activated:Connect(activate))
	local focusItem = ctx.Window:_AddFocus(row.Root, activate)

	overlay.InputBegan:Connect(function(i)
		local k = i.UserInputType
		if not p and (k == u.MouseButton1 or k == u.Touch) then
			p = i
			f()
		end
	end)

	overlay.MouseEnter:Connect(function()
		h = 1
		f()
	end)

	overlay.MouseLeave:Connect(function()
		h = 0
		p = nil
		f()
	end)

	table.insert(connections, game:GetService("UserInputService").InputEnded:Connect(function(i)
		if p and i.UserInputType == p.UserInputType then
			p = nil
			f()
		end
	end))

	handle.Destroy = function()
		if destroyed then
			return
		end
		destroyed = true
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
