-- Modal dialog card with scrim, stacked on the global overlay layer.
local New = require("Core.New")
local Icons = require("Core.Icons")
local Util = require("Core.Util")
local Theme = require("Core.Theme")
local Window = require("UI.Window")
local Layer = require("Overlays.Layer")

local Dialog = {}

local CARD_WIDTH = 380
local CARD_RADIUS = 16
local CARD_PADDING = 16
local LIST_GAP = 10
local HEADER_GAP = 8
local ICON_SIZE = 18
local BUTTON_WIDTH = 92
local BUTTON_HEIGHT = 30
local BUTTON_GAP = 8
local DIALOG_BASE_ZINDEX = 10
local usedZIndexes = {}

local function allocateDialogZIndex()
	local scrimZIndex = DIALOG_BASE_ZINDEX
	while usedZIndexes[scrimZIndex] do
		scrimZIndex += 2
	end
	usedZIndexes[scrimZIndex] = true
	return scrimZIndex
end

local function releaseDialogZIndex(scrimZIndex)
	usedZIndexes[scrimZIndex] = nil
end

local function toText(value)
	if type(value) == "string" then
		return value
	end
	if value == nil then
		return nil
	end
	return tostring(value)
end

local function tweenPop(scale, theme)
	local duration = theme.MotionNormal
	if type(duration) ~= "number" or duration <= 0 then
		scale.Scale = 1
		return
	end
	local tweenService = game:GetService("TweenService")
	local info = TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local tween = tweenService:Create(scale, info, { Scale = 1 })
	tween:Play()
end

function Dialog.show(config, theme, lowPower)
	if type(config) ~= "table" then
		config = {}
	end
	if type(theme) ~= "table" then
		theme = Theme.new("Carbon")
	end

	local gui = Layer.get()
	local scrimZIndex = allocateDialogZIndex()
	local uis = game:GetService("UserInputService")

	local dismissible = config.Dismissible ~= false
	local closed = false
	local handle = {}
	local scrim = nil
	local card = nil
	local focusStroke = nil
	local focusEntries = {}
	local focusIndex = nil

	local restoreWindow, restoreItem = nil, nil
	if type(Window._GetActiveFocus) == "function" then
		restoreWindow, restoreItem = Window._GetActiveFocus()
		if restoreWindow ~= nil and restoreItem ~= nil then
			restoreWindow:_BlurFocus()
		end
	end

	local function close()
		if closed then
			return
		end
		closed = true
		focusIndex = nil
		if focusStroke ~= nil then
			focusStroke.Enabled = false
			if card ~= nil then
				focusStroke.Parent = card
			end
		end
		Layer.popDialog(handle)
		releaseDialogZIndex(scrimZIndex)
		local currentScrim = scrim
		scrim = nil
		if currentScrim ~= nil then
			Util.safeCall(function()
				currentScrim:Destroy()
			end)
		end
		local currentCard = card
		card = nil
		if currentCard ~= nil then
			Util.safeCall(function()
				currentCard:Destroy()
			end)
		end
		if restoreWindow ~= nil and restoreItem ~= nil and type(Window._RestoreFocus) == "function" then
			Window._RestoreFocus(restoreWindow, restoreItem)
		end
	end

	local function applyFocusRing()
		local entry = focusIndex ~= nil and focusEntries[focusIndex] or nil
		if focusStroke == nil then
			return
		end
		if entry ~= nil then
			focusStroke.Parent = entry.Button
			focusStroke.Enabled = true
		else
			focusStroke.Enabled = false
			if card ~= nil then
				focusStroke.Parent = card
			end
		end
	end

	local function moveFocus(direction)
		local count = #focusEntries
		if count == 0 then
			return false
		end
		local target
		if focusIndex == nil then
			target = direction > 0 and 1 or count
		else
			target = (focusIndex - 1 + direction) % count + 1
		end
		focusIndex = target
		applyFocusRing()
		return true
	end

	local function activateFocused()
		local entry = focusIndex ~= nil and focusEntries[focusIndex] or nil
		if entry == nil then
			return false
		end
		entry.Activate()
		return true
	end

	handle.Close = close
	handle.Dismissible = dismissible
	handle._HandleKey = function(input)
		if closed or input == nil then
			return false
		end
		local key = input.KeyCode
		if key == Enum.KeyCode.Tab then
			local reverse = uis ~= nil and (uis:IsKeyDown(Enum.KeyCode.LeftShift) or uis:IsKeyDown(Enum.KeyCode.RightShift))
			moveFocus(reverse and -1 or 1)
			return true
		elseif key == Enum.KeyCode.Return or key == Enum.KeyCode.KeypadEnter or key == Enum.KeyCode.Space then
			return activateFocused()
		end
		return false
	end

	scrim = New("TextButton", {
		Name = "DialogScrim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = theme.ScrimColor,
		BackgroundTransparency = theme.ScrimTransparency,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		ZIndex = scrimZIndex,
		Parent = gui,
	})
	scrim.Activated:Connect(function()
		if closed then
			return
		end
		if dismissible then
			close()
		end
	end)

	local title = toText(config.Title)
	if title == nil then
		title = ""
	end
	local content = toText(config.Content)
	if content == "" then
		content = nil
	end
	local iconId = nil
	if config.Icon ~= nil then
		iconId = Icons.resolve(config.Icon)
	end

	local cardChildren = {
		New("UICorner", {
			CornerRadius = UDim.new(0, CARD_RADIUS),
		}),
		New("UIStroke", {
			Color = theme.StrokeColor,
			Transparency = theme.PopoverStrokeTransparency,
			Thickness = 1,
		}),
		New("UIPadding", {
			PaddingTop = UDim.new(0, CARD_PADDING),
			PaddingRight = UDim.new(0, CARD_PADDING),
			PaddingBottom = UDim.new(0, CARD_PADDING),
			PaddingLeft = UDim.new(0, CARD_PADDING),
		}),
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, LIST_GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Left,
			VerticalAlignment = Enum.VerticalAlignment.Top,
		}),
	}

	local headerChildren = {
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, HEADER_GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Left,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}),
	}
	if iconId ~= nil then
		table.insert(headerChildren, New("ImageLabel", {
			Name = "Icon",
			Size = UDim2.fromOffset(ICON_SIZE, ICON_SIZE),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Image = iconId,
			ImageColor3 = theme.TextSecondary,
			ImageTransparency = theme.TextSecondaryTransparency,
			ScaleType = Enum.ScaleType.Fit,
			LayoutOrder = 1,
		}))
	end
	table.insert(headerChildren, New("TextLabel", {
		Name = "Title",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Bold),
		TextSize = theme.TextTitle,
		TextColor3 = theme.TextPrimary,
		TextTransparency = theme.TextPrimaryTransparency,
		Text = title,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		LayoutOrder = 2,
	}, {
		New("UIFlexItem", {
			FlexMode = Enum.UIFlexMode.Fill,
		}),
	}))

	table.insert(cardChildren, New("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = 1,
	}, headerChildren))

	if content ~= nil then
		table.insert(cardChildren, New("TextLabel", {
			Name = "Content",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
			TextSize = theme.TextBody,
			TextColor3 = theme.TextSecondary,
			TextTransparency = theme.TextSecondaryTransparency,
			Text = content,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			LayoutOrder = 2,
		}))
	end

	local specs = {}
	local buttons = config.Buttons
	if type(buttons) == "table" then
		for index = 1, #buttons do
			if type(buttons[index]) == "table" then
				table.insert(specs, buttons[index])
			end
		end
	end

	if #specs > 0 then
		local buttonRowChildren = {
			New("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0, BUTTON_GAP),
				SortOrder = Enum.SortOrder.LayoutOrder,
				HorizontalAlignment = Enum.HorizontalAlignment.Right,
				VerticalAlignment = Enum.VerticalAlignment.Center,
			}),
		}
		for index = 1, #specs do
			local spec = specs[index]
			local variant = spec.Variant
			local buttonDisabled = spec.Disabled == true
			local background, transparency, textColor, textTransparency
			if variant == "Accent" then
				background = theme.Accent
				transparency = 0
				textColor = theme.OnAccent
				textTransparency = 0
			elseif variant == "Danger" then
				background = theme.ErrorFill
				transparency = 0
				textColor = theme.OnError
				textTransparency = 0
			else
				background = theme.ControlColor
				transparency = theme.ControlTransparency
				textColor = theme.TextPrimary
				textTransparency = theme.TextPrimaryTransparency
			end
			if buttonDisabled then
				transparency = theme.DisabledControlTransparency
				textColor = theme.DisabledText
				textTransparency = theme.DisabledTextTransparency
			end

			local buttonTitle = toText(spec.Title)
			if buttonTitle == nil then
				buttonTitle = ""
			end
			local button = New("TextButton", {
				Name = "Button" .. index,
				Size = UDim2.fromOffset(BUTTON_WIDTH, BUTTON_HEIGHT),
				BackgroundColor3 = background,
				BackgroundTransparency = transparency,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Active = not buttonDisabled,
				FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Medium),
				TextSize = theme.TextHeading,
				TextColor3 = textColor,
				TextTransparency = textTransparency,
				Text = buttonTitle,
				LayoutOrder = index,
			}, {
				New("UICorner", {
					CornerRadius = UDim.new(0, theme.RadiusSmall),
				}),
			})
			local callback = spec.Callback
			local function activate()
				if closed or buttonDisabled then
					return
				end
				close()
				if callback ~= nil then
					Util.safeCall(callback)
				end
			end
			button.Activated:Connect(activate)
			if not buttonDisabled then
				focusEntries[#focusEntries + 1] = { Button = button, Activate = activate }
			end
			table.insert(buttonRowChildren, button)
		end
		table.insert(cardChildren, New("Frame", {
			Name = "Buttons",
			Size = UDim2.new(1, 0, 0, BUTTON_HEIGHT),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			LayoutOrder = 3,
		}, buttonRowChildren))
	end

	if #focusEntries > 0 then
		focusStroke = New("UIStroke", {
			Name = "FocusStroke",
			Thickness = 2,
			Color = theme.FocusRing,
			Enabled = false,
		})
		table.insert(cardChildren, focusStroke)
	end

	local scale = nil
	if lowPower ~= true then
		scale = New("UIScale", {
			Name = "EnterScale",
			Scale = 0.96,
		})
		table.insert(cardChildren, scale)
	end

	card = New("Frame", {
		Name = "DialogCard",
		Size = UDim2.new(0, CARD_WIDTH, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = theme.PopoverColor,
		BackgroundTransparency = theme.PopoverTransparency,
		BorderSizePixel = 0,
		Active = true,
		ZIndex = scrimZIndex + 1,
		Parent = gui,
	}, cardChildren)
	handle.Instance = card

	if scale ~= nil then
		Util.safeCall(tweenPop, scale, theme)
	end

	Layer.pushDialog(handle)
	return handle
end

return Dialog
