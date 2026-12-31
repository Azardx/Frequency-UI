-- Slider row: draggable pill track, accent fill, knob and value label.
local Row = require("UI.Row")
local State = require("Core.State")
local Util = require("Core.Util")
local New = require("Core.New")

local Slider = {}

local CONTROL_WIDTH = 190
local CONTROL_HEIGHT = 28
local TRACK_WIDTH = 140
local TRACK_HEIGHT = 6
local KNOB_SIZE = 14
local KNOB_HALF = KNOB_SIZE / 2
local KNOB_Y = 7
local LABEL_X = 146
local LABEL_WIDTH = 44

local function isFiniteNumber(value)
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function Slider(ctx, config)
	config = config or {}
	Util.checkKeys("Slider", config, {
		Title = true, Desc = true, Min = true, Max = true, Step = true, Default = true,
		Suffix = true, Disabled = true, Flag = true, Callback = true, Input = true,
	})
	local theme = ctx.Theme
	local disabled = config.Disabled == true
	local editable = config.Input == true
	local row = Row.new(ctx, {
		Title = config.Title,
		Desc = config.Desc,
		ReserveWidth = CONTROL_WIDTH,
	})
	if disabled then
		row.SetDisabled(true)
	end

	local minValue = isFiniteNumber(config.Min) and config.Min or 0
	local maxValue = isFiniteNumber(config.Max) and config.Max or 100
	if maxValue < minValue then
		maxValue = minValue
	end
	local stepValue = isFiniteNumber(config.Step) and config.Step or 1
	if stepValue <= 0 then
		stepValue = 1
	end
	local defaultRaw = isFiniteNumber(config.Default) and config.Default or minValue
	local snapDefault = Util.snap(defaultRaw, minValue, maxValue, stepValue)
	local suffix = config.Suffix
	if suffix == nil then
		suffix = ""
	else
		suffix = tostring(suffix)
	end

	local state = State.new(ctx.Store, config.Flag, snapDefault)

	local fill = New("Frame", {
		Name = "Fill",
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(0, TRACK_HEIGHT),
		BackgroundColor3 = theme.Accent,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusPill),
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
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusPill),
		}),
		New("UIStroke", {
			Color = theme.ControlStrokeColor,
			Transparency = theme.ControlStrokeTransparency,
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		fill,
	})

	local knob = New("Frame", {
		Name = "Knob",
		Size = UDim2.fromOffset(KNOB_SIZE, KNOB_SIZE),
		Position = UDim2.fromOffset(-KNOB_HALF, KNOB_Y),
		BackgroundColor3 = theme.Accent,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusPill),
		}),
		New("UIStroke", {
			Color = theme.ControlStrokeColor,
			Transparency = theme.ControlStrokeTransparency,
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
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
	})

	local hitArea = New("Frame", {
		Name = "HitArea",
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(TRACK_WIDTH, CONTROL_HEIGHT),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, {
		track,
		knob,
		overlay,
	})

	local labelProps = {
		Name = "Value",
		Position = UDim2.fromOffset(LABEL_X, 2),
		Size = UDim2.fromOffset(LABEL_WIDTH, 24),
		BackgroundColor3 = theme.ControlColor,
		BackgroundTransparency = disabled and theme.DisabledControlTransparency or theme.ControlTransparency,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Medium),
		TextSize = theme.TextSmall,
		TextColor3 = theme.TextSecondary,
		TextTransparency = theme.TextSecondaryTransparency,
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}
	if editable then
		labelProps.BorderSizePixel = 0
		labelProps.ClearTextOnFocus = false
		labelProps.Active = not disabled
		labelProps.TextEditable = not disabled
		labelProps.TextTruncate = Enum.TextTruncate.None
	end
	local label = New(editable and "TextBox" or "TextLabel", labelProps, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusPill),
		}),
	})

	New("Frame", {
		Name = "SliderControl",
		Size = UDim2.fromOffset(CONTROL_WIDTH, CONTROL_HEIGHT),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = row.Control,
	}, {
		hitArea,
		label,
	})

	local handle = {
		Instance = row.Root,
	}

	local connections = {}
	local dragConnections = {}
	local destroyed = false
	local dragging = false
	local activeType = nil
	local dragInput = nil

	local function currentValue()
		local value = state:Get()
		if isFiniteNumber(value) then
			return Util.snap(value, minValue, maxValue, stepValue)
		end
		return snapDefault
	end

	local function ratioFor(value)
		if maxValue <= minValue then
			return 0
		end
		local ratio = (value - minValue) / (maxValue - minValue)
		if ratio ~= ratio then
			return 0
		end
		return Util.clamp(ratio, 0, 1)
	end

	local function apply(value)
		if destroyed then
			return
		end
		local ratio = ratioFor(value)
		local width = ratio * TRACK_WIDTH
		fill.Size = UDim2.fromOffset(width, TRACK_HEIGHT)
		knob.Position = UDim2.fromOffset(width - KNOB_HALF, KNOB_Y)
		label.Text = editable and Util.formatNumber(value) or (Util.formatNumber(value) .. suffix)
		if disabled then
			fill.BackgroundColor3 = theme.DisabledText
			fill.BackgroundTransparency = theme.DisabledIconTransparency
			knob.BackgroundColor3 = theme.DisabledText
			knob.BackgroundTransparency = theme.DisabledTextTransparency
			track.BackgroundColor3 = theme.TrackColor
			track.BackgroundTransparency = theme.DisabledControlTransparency
			label.TextColor3 = theme.DisabledText
			label.TextTransparency = theme.DisabledTextTransparency
			label.BackgroundTransparency = theme.DisabledControlTransparency
			if editable then
				label.Active = false
				label.TextEditable = false
			end
		else
			fill.BackgroundColor3 = theme.Accent
			fill.BackgroundTransparency = 0
			knob.BackgroundColor3 = theme.Accent
			knob.BackgroundTransparency = 0
			track.BackgroundColor3 = theme.TrackColor
			track.BackgroundTransparency = theme.TrackTransparency
			label.TextColor3 = theme.TextSecondary
			label.TextTransparency = theme.TextSecondaryTransparency
			label.BackgroundTransparency = theme.ControlTransparency
			if editable then
				label.Active = true
				label.TextEditable = true
			end
		end
	end

	local function commit(nextValue)
		if destroyed then
			return
		end
		if state:Set(nextValue) and config.Callback ~= nil then
			Util.safeCall(config.Callback, state:Get())
		end
	end

	local function onKey(key)
		if destroyed or disabled then
			return false
		end
		local value = currentValue()
		local target
		if key == Enum.KeyCode.Left or key == Enum.KeyCode.Down then
			target = value - stepValue
		elseif key == Enum.KeyCode.Right or key == Enum.KeyCode.Up then
			target = value + stepValue
		elseif key == Enum.KeyCode.PageDown then
			target = value - stepValue * 10
		elseif key == Enum.KeyCode.PageUp then
			target = value + stepValue * 10
		elseif key == Enum.KeyCode.Home then
			target = minValue
		elseif key == Enum.KeyCode.End then
			target = maxValue
		else
			return false
		end
		commit(Util.snap(target, minValue, maxValue, stepValue))
		return true
	end

	local function stopDrag()
		dragging = false
		activeType = nil
		dragInput = nil
		for index = 1, #dragConnections do
			dragConnections[index]:Disconnect()
		end
		table.clear(dragConnections)
	end

	local function updateFromPosition(positionX)
		local width = hitArea.AbsoluteSize.X
		if width <= 0 then
			return
		end
		local ratio = Util.clamp((positionX - hitArea.AbsolutePosition.X) / width, 0, 1)
		local rawValue = minValue + ratio * (maxValue - minValue)
		if maxValue <= minValue then
			rawValue = minValue
		end
		commit(Util.snap(rawValue, minValue, maxValue, stepValue))
	end

	local function startDrag(input)
		if destroyed or disabled then
			return
		end
		local inputType = input.UserInputType
		if inputType ~= Enum.UserInputType.MouseButton1 and inputType ~= Enum.UserInputType.Touch then
			return
		end
		stopDrag()
		activeType = inputType
		dragInput = input
		dragging = true
		updateFromPosition(input.Position.X)
		if destroyed or not dragging then
			stopDrag()
			return
		end
		local userInputService = game:GetService("UserInputService")
		table.insert(dragConnections, userInputService.InputChanged:Connect(function(changedInput)
			if destroyed or not dragging then
				return
			end
			local matches
			if activeType == Enum.UserInputType.MouseButton1 then
				matches = changedInput.UserInputType == Enum.UserInputType.MouseMovement
			else
				matches = activeType == Enum.UserInputType.Touch and changedInput == dragInput
			end
			if matches then
				updateFromPosition(changedInput.Position.X)
			end
		end))
		table.insert(dragConnections, userInputService.InputEnded:Connect(function(endedInput)
			if destroyed then
				return
			end
			local matches
			if activeType == Enum.UserInputType.MouseButton1 then
				matches = endedInput.UserInputType == Enum.UserInputType.MouseButton1
			else
				matches = activeType == Enum.UserInputType.Touch and endedInput == dragInput
			end
			if matches then
				stopDrag()
			end
		end))
	end

	apply(currentValue())

	local focusItem = ctx.Window:_AddFocus(row.Root, nil, onKey)
	if disabled then
		ctx.Window:_DisableFocus(focusItem, true)
	end

	handle.Get = function()
		return currentValue()
	end

	handle.Set = function(value)
		if destroyed then
			return
		end
		if not isFiniteNumber(value) then
			return
		end
		state:Set(Util.snap(value, minValue, maxValue, stepValue))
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
		if editable then
			label.Active = not disabled
			label.TextEditable = not disabled
		end
		if disabled then
			stopDrag()
		end
		ctx.Window:_DisableFocus(focusItem, disabled)
		apply(currentValue())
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
		apply(currentValue())
	end))

	if editable then
		table.insert(connections, label.FocusLost:Connect(function()
			if destroyed or disabled then
				apply(currentValue())
				return
			end
			local text = Util.trim(tostring(label.Text or ""))
			if type(text) == "string" then
				text = string.gsub(text, ",", ".")
			end
			local parsed = tonumber(text)
			if isFiniteNumber(parsed) then
				commit(Util.snap(parsed, minValue, maxValue, stepValue))
			end
			apply(currentValue())
		end))
	end

	table.insert(connections, overlay.InputBegan:Connect(function(input)
		if destroyed or disabled then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			startDrag(input)
		end
	end))

	handle.Destroy = function()
		if destroyed then
			return
		end
		destroyed = true
		stopDrag()
		ctx.Window:_RemoveFocus(focusItem)
		for index = 1, #connections do
			connections[index]:Disconnect()
		end
		table.clear(connections)
		state:Destroy()
		label:Destroy()
		row.Destroy()
	end

	return handle
end

return Slider
