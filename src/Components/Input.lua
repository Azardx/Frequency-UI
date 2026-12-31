-- Input row: TextBox control with optional validation committed on FocusLost.
local Row = require("UI.Row")
local State = require("Core.State")
local Util = require("Core.Util")
local Locale = require("Core.Locale")
local New = require("Core.New")

local Input = {}

local CONTROL_WIDTH = 170
local ERROR_HEIGHT = 14

local function fullPattern(pattern)
	if type(pattern) ~= "string" then
		return nil
	end
	local anchored = pattern
	if string.sub(anchored, 1, 1) ~= "^" then
		anchored = "^" .. anchored
	end
	if string.sub(anchored, -1) ~= "$" then
		anchored = anchored .. "$"
	end
	return anchored
end

function Input(ctx, config)
	config = config or {}
	Util.checkKeys("Input", config, {
		Title = true, Desc = true, Placeholder = true, Default = true, Flag = true,
		Disabled = true, Callback = true, Validate = true, Pattern = true,
		MaxLength = true, ErrorMessage = true,
	})
	local theme = ctx.Theme
	local disabled = config.Disabled == true
	local row = Row.new(ctx, {
		Title = config.Title,
		Desc = config.Desc,
		ReserveWidth = CONTROL_WIDTH,
	})

	local stroke = New("UIStroke", {
		Color = theme.ControlStrokeColor,
		Transparency = theme.ControlStrokeTransparency,
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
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
		stroke,
	})

	local errorLabel = New("TextLabel", {
		Name = "Error",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -theme.SectionPadding, 1, -2),
		Size = UDim2.new(0, CONTROL_WIDTH, 0, 12),
		BackgroundTransparency = 1,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
		TextSize = theme.TextSmall,
		TextColor3 = theme.Error,
		TextTransparency = 0,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Bottom,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = "",
		Visible = false,
		Parent = row.Root,
	})

	local pattern = fullPattern(config.Pattern)
	local maxLength = type(config.MaxLength) == "number" and config.MaxLength > 0 and math.floor(config.MaxLength) or nil
	local defaultMessage = config.ErrorMessage ~= nil and tostring(config.ErrorMessage) or Locale.t("invalidValue", "Invalid value")
	local errorMessage = nil
	local baseHeight = row.Root.Size.Y.Offset

	local default = tostring(config.Default or "")
	if maxLength ~= nil then
		default = string.sub(default, 1, maxLength)
	end
	local state = State.new(ctx.Store, config.Flag, default)

	local destroyed = false
	local connections = {}
	local focusItem = nil
	local uis = game:GetService("UserInputService")

	local function setError(message)
		errorMessage = message
		if message ~= nil then
			stroke.Color = theme.Error
			stroke.Transparency = 0.2
			box.TextColor3 = theme.Error
			errorLabel.Text = message
			errorLabel.Visible = true
			row.Root.Size = UDim2.new(1, 0, 0, baseHeight + ERROR_HEIGHT)
		else
			stroke.Color = theme.ControlStrokeColor
			stroke.Transparency = theme.ControlStrokeTransparency
			errorLabel.Text = ""
			errorLabel.Visible = false
			row.Root.Size = UDim2.new(1, 0, 0, baseHeight)
			if not disabled then
				box.TextColor3 = theme.TextPrimary
			end
		end
	end

	local function validateText(text)
		if config.Validate ~= nil then
			local ok, valid, message
			if type(config.Validate) == "function" then
				ok, valid, message = pcall(config.Validate, text)
			else
				ok, valid, message = false, false, nil
			end
			if not ok then
				return false, tostring(valid)
			end
			if not valid then
				return false, type(message) == "string" and message or defaultMessage
			end
		end
		if pattern ~= nil then
			local ok, matched = pcall(string.match, text, pattern)
			if not ok or matched == nil then
				return false, defaultMessage
			end
		end
		return true, nil
	end

	local function applyValue(value)
		local text = tostring(value or "")
		if maxLength ~= nil and #text > maxLength then
			text = string.sub(text, 1, maxLength)
		end
		box.Text = text
	end

	local function applyDisabledVisuals()
		row.SetDisabled(disabled)
		box.Active = not disabled
		box.TextEditable = not disabled
		box.BackgroundTransparency = disabled and theme.DisabledControlTransparency or theme.ControlTransparency
		box.TextColor3 = disabled and theme.DisabledText or (errorMessage ~= nil and theme.Error or theme.TextPrimary)
		box.TextTransparency = disabled and theme.DisabledTextTransparency or 0
		box.PlaceholderColor3 = disabled and theme.DisabledText or theme.TextPlaceholder
		if errorMessage ~= nil then
			stroke.Transparency = disabled and theme.DisabledControlTransparency or 0.2
		end
	end

	applyValue(state:Get())
	if disabled then
		applyDisabledVisuals()
	end

	table.insert(connections, state:OnChanged(function(value)
		if destroyed then
			return
		end
		if errorMessage ~= nil then
			setError(nil)
		end
		applyValue(value)
	end))

	table.insert(connections, box.FocusLost:Connect(function()
		if destroyed then
			return
		end
		local text = box.Text
		if maxLength ~= nil and #text > maxLength then
			text = string.sub(text, 1, maxLength)
			box.Text = text
		end
		local valid, message = validateText(text)
		if not valid then
			setError(message or defaultMessage)
			return
		end
		if errorMessage ~= nil then
			setError(nil)
		end
		if state:Set(text) and config.Callback ~= nil then
			Util.safeCall(config.Callback, state:Get())
		end
	end))

	local handle = {
		Instance = row.Root,
		Box = box,
		ErrorLabel = errorLabel,
	}

	handle.Get = function()
		return tostring(state:Get() or "")
	end

	handle.Set = function(value)
		if destroyed then
			return
		end
		local text = tostring(value or "")
		if maxLength ~= nil and #text > maxLength then
			text = string.sub(text, 1, maxLength)
		end
		state:Set(text)
	end

	handle.GetError = function()
		return errorMessage
	end

	handle.SetError = function(message)
		if destroyed then
			return
		end
		setError(message ~= nil and tostring(message) or nil)
	end

	handle.Validate = function()
		if destroyed then
			return false
		end
		local valid, message = validateText(box.Text)
		if valid then
			setError(nil)
			return true
		end
		setError(message or defaultMessage)
		return false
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
		errorLabel:Destroy()
		box:Destroy()
		row.Destroy()
	end

	return handle
end

return Input
