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
	local disabled = config.Disabled == true
	local row = Row.new(ctx, {
		Title = config.Title,
		Desc = config.Desc,
		ReserveWidth = CONTROL_WIDTH,
	})

	local box = New("TextBox", {
		Name = "Input",
		Size = UDim2.fromOffset(CONTROL_WIDTH, 28),
		BackgroundColor3 = theme.ControlColor,
		BackgroundTransparency = disabled and theme.DisabledControlTransparency or theme.ControlTransparency,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ClearTextOnFocus = false,
		Active = not disabled,
		TextEditable = not disabled,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
		TextSize = theme.TextBody,
		TextColor3 = disabled and theme.DisabledText or theme.TextPrimary,
		TextTransparency = disabled and theme.DisabledTextTransparency or 0,
		TextXAlignment = Enum.TextXAlignment.Left,
		PlaceholderText = tostring(config.Placeholder or ""),
		PlaceholderColor3 = disabled and theme.DisabledText or theme.TextPlaceholder,
		Text = "",
		Parent = row.Control,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusPill),
		}),
		New("UIPadding", {
			PaddingLeft = UDim.new(0, 10),
			PaddingRight = UDim.new(0, 10),
		}),
		New("UIStroke", {
			Color = theme.ControlStrokeColor,
			Transparency = theme.ControlStrokeTransparency,
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
	})

	local default = tostring(config.Default or "")
	local state = State.new(ctx.Store, config.Flag, default)

	local destroyed = false
	local connections = {}
	local focusItem = nil
	local uis = game:GetService("UserInputService")

	local function applyValue(value)
		box.Text = tostring(value or "")
	end

	local function applyDisabledVisuals()
		row.SetDisabled(disabled)
		box.Active = not disabled
		box.TextEditable = not disabled
		box.BackgroundTransparency = disabled and theme.DisabledControlTransparency or theme.ControlTransparency
		box.TextColor3 = disabled and theme.DisabledText or theme.TextPrimary
		box.TextTransparency = disabled and theme.DisabledTextTransparency or 0
		box.PlaceholderColor3 = disabled and theme.DisabledText or theme.TextPlaceholder
	end

	applyValue(state:Get())
	if disabled then
		applyDisabledVisuals()
	end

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
		applyDisabledVisuals()
		ctx.Window:_DisableFocus(focusItem, disabled)
		if disabled then
			if uis:GetFocusedTextBox() == box then
				pcall(function()
					box:ReleaseFocus()
				end)
			end
		end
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

	local function focusBox()
		if destroyed or disabled then
			return
		end
		pcall(function()
			box:CaptureFocus()
		end)
	end

	focusItem = ctx.Window:_AddFocus(row.Root, focusBox)
	if disabled then
		ctx.Window:_DisableFocus(focusItem, true)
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
		ctx.Window:_RemoveFocus(focusItem)
		state:Destroy()
		box:Destroy()
		row.Destroy()
	end

	return handle
end

return Input
