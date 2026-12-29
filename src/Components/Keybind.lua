-- Keybind row: pill button that captures the next keyboard key as a string.
-- Escape cancels, Backspace/Delete clear to nil, other keys commit KeyCode.Name.
local Row = require("UI.Row")
local State = require("Core.State")
local Util = require("Core.Util")
local New = require("Core.New")
local Layer = require("Overlays.Layer")

local Keybind = {}

local CONTROL_WIDTH = 110

function Keybind(ctx, config)
	config = config or {}
	local theme = ctx.Theme
	local window = ctx.Window
	local row = Row.new(ctx, {
		Title = config.Title,
		Desc = config.Desc,
		ReserveWidth = CONTROL_WIDTH,
	})

	local stroke = New("UIStroke", {
		Color = theme.Accent,
		Thickness = 1,
		Transparency = 1,
	})

	local button = New("TextButton", {
		Name = "Keybind",
		Size = UDim2.fromOffset(CONTROL_WIDTH, 28),
		BackgroundColor3 = theme.ControlColor,
		BackgroundTransparency = theme.ControlTransparency,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Medium),
		TextSize = theme.TextSmall,
		TextColor3 = theme.TextPrimary,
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
	local capturePushed = false
	local captureConnection = nil
	local connections = {}

	local function refresh()
		if destroyed then
			return
		end
		if capturing then
			button.Text = "Press a key…"
			stroke.Transparency = 0.2
		else
			local value = Util.keyName(state:Get())
			button.Text = value or "None"
			stroke.Transparency = 1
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

	local function stopCapture()
		if not capturing then
			return
		end
		capturing = false
		if captureConnection ~= nil then
			captureConnection:Disconnect()
			captureConnection = nil
		end
		if capturePushed then
			capturePushed = false
			Layer.popKeyCapture()
		end
		if window ~= nil then
			window.CapturingKey = false
		end
		refresh()
	end

	local function startCapture()
		if destroyed or capturing then
			return
		end
		if window ~= nil and window.CapturingKey then
			return
		end
		capturing = true
		if window ~= nil then
			window.CapturingKey = true
		end
		Layer.pushKeyCapture()
		capturePushed = true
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
			if keyCode == Enum.KeyCode.Escape then
				stopCapture()
				Layer.consumeEscape(input)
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
		if destroyed then
			return
		end
		startCapture()
	end))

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
		state:Destroy()
		button:Destroy()
		row.Destroy()
	end

	return handle
end

return Keybind
