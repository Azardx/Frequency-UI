-- Input row: TextBox control that commits its text on FocusLost.
local Row = require("UI.Row")
local State = require("Core.State")
local Util = require("Core.Util")
local New = require("Core.New")

local Input = {}

local CONTROL_WIDTH = 170

function Input(ctx, config)
	config = config or {}
	local theme = ctx.Theme
	local row = Row.new(ctx, {
		Title = config.Title,
		Desc = config.Desc,
		ReserveWidth = CONTROL_WIDTH,
	})

	local box = New("TextBox", {
		Name = "Input",
		Size = UDim2.fromOffset(CONTROL_WIDTH, 28),
		BackgroundColor3 = theme.ControlColor,
		BackgroundTransparency = theme.ControlTransparency,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ClearTextOnFocus = false,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
		TextSize = theme.TextBody,
		TextColor3 = theme.TextPrimary,
		TextXAlignment = Enum.TextXAlignment.Left,
		PlaceholderText = tostring(config.Placeholder or ""),
		PlaceholderColor3 = theme.TextPlaceholder,
		Text = "",
		Parent = row.Control,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusSmall),
		}),
	})

	local default = tostring(config.Default or "")
	local state = State.new(ctx.Store, config.Flag, default)

	local destroyed = false
	local connections = {}

	local function applyValue(value)
		box.Text = tostring(value or "")
	end

	applyValue(state:Get())

	table.insert(connections, state:OnChanged(function(value)
		if destroyed then
			return
		end
		applyValue(value)
	end))

	table.insert(connections, box.FocusLost:Connect(function()
		if destroyed then
			return
		end
		local text = box.Text
		if state:Set(text) and config.Callback ~= nil then
			Util.safeCall(config.Callback, state:Get())
		end
	end))

	local handle = {
		Instance = row.Root,
	}

	handle.Get = function()
		return tostring(state:Get() or "")
	end

	handle.Set = function(value)
		if destroyed then
			return
		end
		state:Set(tostring(value or ""))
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
		for index = 1, #connections do
			connections[index]:Disconnect()
		end
		table.clear(connections)
		state:Destroy()
		box:Destroy()
		row.Destroy()
	end

	return handle
end

return Input
