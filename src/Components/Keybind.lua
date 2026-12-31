-- Keybind row: pill button that captures the next keyboard key as a string.
-- Escape cancels, Backspace/Delete clear to nil, other keys commit KeyCode.Name.
local Row = require("UI.Row")
local State = require("Core.State")
local Util = require("Core.Util")
local New = require("Core.New")
local Layer = require("Overlays.Layer")
local KeyCapture = require("Core.KeyCapture")

local Keybind = {}

local CONTROL_WIDTH = 110

function Keybind(ctx, config, section)
	config = config or {}
	local theme = ctx.Theme
	local window = ctx.Window
	local disabled = config.Disabled == true
	local row = Row.new(ctx, {
		Title = config.Title,
		Desc = config.Desc,
		ReserveWidth = CONTROL_WIDTH,
	})
	if disabled then
		row.SetDisabled(true)
	end

	local stroke = New("UIStroke", {
		Color = theme.ControlStrokeColor,
		Thickness = 1,
		Transparency = theme.ControlStrokeTransparency,
	})

	local button = New("TextButton", {
		Name = "Keybind",
		Size = UDim2.fromOffset(CONTROL_WIDTH, 28),
		BackgroundColor3 = theme.ControlColor,
		BackgroundTransparency = disabled and theme.DisabledControlTransparency or theme.ControlTransparency,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Active = not disabled,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Medium),
		TextSize = theme.TextSmall,
		TextColor3 = disabled and theme.DisabledText or theme.TextPrimary,
		Text = "None",
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = row.Control,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusSmall),
		}),
		stroke,
	})

	local default = Util.keyName(config.Default)
	local state = State.new(ctx.Store, config.Flag, default)

	local destroyed = false
	local capturing = false
	local captureRecord = nil
	local captureConnection = nil
	local connections = {}
	local focusItem = nil

	local function refresh()
		if destroyed then
			return
		end
		if disabled then
			button.BackgroundTransparency = theme.DisabledControlTransparency
			button.TextColor3 = theme.DisabledText
			button.TextTransparency = theme.DisabledTextTransparency
		else
			button.BackgroundTransparency = theme.ControlTransparency
			button.TextColor3 = theme.TextPrimary
			button.TextTransparency = 0
		end
		if capturing then
			button.Text = "Press a key…"
			stroke.Color = theme.Accent
			stroke.Transparency = 0.2
		else
			local value = Util.keyName(state:Get())
			button.Text = value or "None"
			stroke.Color = theme.ControlStrokeColor
			stroke.Transparency = theme.ControlStrokeTransparency
		end
	end

	local function commit(newValue)
		if destroyed then
			return
		end
		if state:Set(newValue) and config.Callback ~= nil then
			Util.safeCall(config.Callback, state:Get())
		end
	end

	local function clearLocalCapture()
		capturing = false
		if captureConnection ~= nil then
			captureConnection:Disconnect()
			captureConnection = nil
		end
	end

	local function stopCapture()
		if not capturing then
			return
		end
		clearLocalCapture()
		local record = captureRecord
		captureRecord = nil
		KeyCapture.finish(record)
		refresh()
	end

	local function startCapture()
		if destroyed or disabled or capturing then
			return
		end
		capturing = true
		captureRecord = KeyCapture.start(window, section, stopCapture)
		refresh()
		local userInputService = game:GetService("UserInputService")
		captureConnection = userInputService.InputBegan:Connect(function(input)
			if destroyed or not capturing then
				return
			end
			if input == nil or input.UserInputType ~= Enum.UserInputType.Keyboard then
				return
			end
			local keyCode = input.KeyCode
			Layer.consumeEscape(input)
			if keyCode == Enum.KeyCode.Escape then
				stopCapture()
			elseif keyCode == Enum.KeyCode.Backspace or keyCode == Enum.KeyCode.Delete then
				stopCapture()
				commit(nil)
			else
				local name = Util.keyName(keyCode)
				if name == nil then
					return
				end
				stopCapture()
				commit(name)
			end
		end)
	end

	refresh()

	table.insert(connections, state:OnChanged(function()
		refresh()
	end))

	table.insert(connections, button.Activated:Connect(function()
		if destroyed or disabled then
			return
		end
		startCapture()
	end))

	focusItem = window:_AddFocus(row.Root, startCapture)
	if disabled then
		window:_DisableFocus(focusItem, true)
	end

	local handle = {
		Instance = row.Root,
	}

	handle.Get = function()
		return Util.keyName(state:Get())
	end

	handle.Set = function(value)
		if destroyed then
			return
		end
		state:Set(Util.keyName(value))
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
		button.Active = not disabled
		if disabled then
			stopCapture()
		end
		window:_DisableFocus(focusItem, disabled)
		refresh()
	end

	handle.Destroy = function()
		if destroyed then
			return
		end
		destroyed = true
		stopCapture()
		for index = 1, #connections do
			connections[index]:Disconnect()
		end
		table.clear(connections)
		window:_RemoveFocus(focusItem)
		state:Destroy()
		button:Destroy()
		row.Destroy()
	end

	return handle
end

return Keybind
