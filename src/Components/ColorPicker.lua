-- ColorPicker row: color swatch button with an overlay popover (SV pad, hue strip, hex input).
local Row = require("UI.Row")
local State = require("Core.State")
local Util = require("Core.Util")
local New = require("Core.New")

local POPOVER_WIDTH = 236
local CONTENT_PADDING = 8
local PAD_WIDTH = 220
local PAD_HEIGHT = 130
local PAD_RADIUS = 8
local SV_CURSOR_SIZE = 12
local SV_CURSOR_HALF = SV_CURSOR_SIZE / 2
local HUE_WIDTH = 220
local HUE_HEIGHT = 12
local HUE_RADIUS = 6
local HUE_CURSOR_WIDTH = 4
local HUE_CURSOR_HEIGHT = 16
local HUE_CURSOR_HALF = HUE_CURSOR_WIDTH / 2
local HUE_CURSOR_Y = -2
local BOTTOM_HEIGHT = 28
local PREVIEW_SIZE = 22
local HEX_WIDTH = 86
local HEX_GAP = 8
local SWATCH_SIZE = 28

local function colorToHex(color)
	local r = math.floor(Util.clamp(color.R, 0, 1) * 255 + 0.5)
	local g = math.floor(Util.clamp(color.G, 0, 1) * 255 + 0.5)
	local b = math.floor(Util.clamp(color.B, 0, 1) * 255 + 0.5)
	return string.upper(string.format("#%02x%02x%02x", r, g, b))
end

local function parseHex(text)
	if type(text) ~= "string" then
		return nil
	end
	local trimmed = Util.trim(text)
	local hex = string.match(trimmed, "^#?(%x%x%x%x%x%x)$")
	if hex == nil then
		local short = string.match(trimmed, "^#?(%x%x%x)$")
		if short == nil then
			return nil
		end
		hex = string.sub(short, 1, 1):rep(2) .. string.sub(short, 2, 2):rep(2) .. string.sub(short, 3, 3):rep(2)
	end
	local r = tonumber(string.sub(hex, 1, 2), 16)
	local g = tonumber(string.sub(hex, 3, 4), 16)
	local b = tonumber(string.sub(hex, 5, 6), 16)
	if r == nil or g == nil or b == nil then
		return nil
	end
	return Color3.fromRGB(r, g, b)
end

local function hsvToColor(h, s, v)
	if h ~= h or s ~= s or v ~= v or h == math.huge or h == -math.huge or s == math.huge or s == -math.huge or v == math.huge or v == -math.huge then
		return nil
	end
	s = Util.clamp(s, 0, 1)
	v = Util.clamp(v, 0, 1)
	local sector = (h % 360) / 60
	local chroma = v * s
	local x = chroma * (1 - math.abs(sector % 2 - 1))
	local r, g, b = 0, 0, chroma
	if sector < 1 then
		r, g, b = chroma, x, 0
	elseif sector < 2 then
		r, g, b = x, chroma, 0
	elseif sector < 3 then
		r, g, b = 0, chroma, x
	elseif sector < 4 then
		r, g, b = 0, x, chroma
	elseif sector < 5 then
		r, g, b = x, 0, chroma
	else
		r, g, b = chroma, 0, x
	end
	local m = v - chroma
	return Color3.new(r + m, g + m, b + m)
end

local function parseColor(text)
	local hex = parseHex(text)
	if hex ~= nil then
		return hex
	end
	if type(text) ~= "string" then
		return nil
	end
	local trimmed = Util.trim(text)
	local r, g, b = string.match(trimmed, "^[Rr][Gg][Bb]%s*%(%s*(%d+)%s*,%s*(%d+)%s*,%s*(%d+)%s*%)$")
	if r ~= nil then
		r, g, b = tonumber(r), tonumber(g), tonumber(b)
		if r == nil or g == nil or b == nil or r > 255 or g > 255 or b > 255 then
			return nil
		end
		return Color3.fromRGB(r, g, b)
	end
	local h, s, v = string.match(trimmed, "^[Hh][Ss][Vv]%s*%(%s*([%d%.%-]+)%s*,%s*([%d%.%-]+)%s*,%s*([%d%.%-]+)%s*%)$")
	if h ~= nil then
		return hsvToColor(tonumber(h), tonumber(s), tonumber(v))
	end
	return nil
end

local ColorPicker = function(ctx, config)
	config = config or {}
	local theme = ctx.Theme
	local callback = config.Callback
	local disabled = config.Disabled == true

	local defaultColor = config.Default
	if typeof(defaultColor) ~= "Color3" then
		defaultColor = Color3.fromRGB(255, 255, 255)
	end

	local state = State.new(ctx.Store, config.Flag, defaultColor)
	local destroyed = false
	local popover = nil
	local stateConnection = nil
	local pendingColor = nil
	local button = nil
	local buttonConnection = nil

	local function currentColor(value)
		if value == nil then
			value = state:Get()
		end
		if typeof(value) == "Color3" then
			return value
		end
		return defaultColor
	end

	local initialColor = currentColor()
	local h, s, v = initialColor:ToHSV()

	local function renderOpen(color)
		local record = popover
		if record == nil or record.Released then
			return
		end
		record.SVBase.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
		record.SVCursor.Position = UDim2.fromOffset(
			s * PAD_WIDTH - SV_CURSOR_HALF,
			(1 - v) * PAD_HEIGHT - SV_CURSOR_HALF
		)
		record.HueCursor.Position = UDim2.fromOffset(
			h * HUE_WIDTH - HUE_CURSOR_HALF,
			HUE_CURSOR_Y
		)
		record.Preview.BackgroundColor3 = color
		record.HexBox.Text = colorToHex(color)
	end

	local function stopDrag(record)
		if record == nil then
			return
		end
		record.ActiveInput = nil
		record.DragInput = nil
		local connections = record.DragConnections
		if connections == nil then
			return
		end
		for index = 1, #connections do
			connections[index]:Disconnect()
		end
		table.clear(connections)
	end

	local function releasePopover(record)
		if record == nil or record.Released then
			return
		end
		record.Released = true
		stopDrag(record)
		if popover == record then
			popover = nil
		end
		record.Handle = nil
		record.SVBase = nil
		record.SVCursor = nil
		record.HueCursor = nil
		record.Preview = nil
		record.HexBox = nil
		record.SVHit = nil
		record.HueHit = nil
		local content = record.Content
		record.Content = nil
		if content ~= nil then
			content:Destroy()
		end
	end

	local function closePopover()
		local record = popover
		if record == nil then
			return
		end
		local overlayHandle = record.Handle
		if overlayHandle ~= nil then
			overlayHandle.Close()
		end
		if popover == record then
			releasePopover(record)
		end
	end

	local function commitHsv()
		if destroyed or disabled then
			return
		end
		local color = Color3.fromHSV(h, s, v)
		pendingColor = color
		local ok, changed = pcall(function()
			return state:Set(color)
		end)
		pendingColor = nil
		if not ok or destroyed then
			return
		end
		renderOpen(currentColor())
		if changed and callback ~= nil then
			Util.safeCall(callback, state:Get())
		end
	end

	local function updateSV(record, position)
		local hit = record ~= nil and record.SVHit or nil
		if hit == nil or hit.Parent == nil then
			return
		end
		local origin = hit.AbsolutePosition
		local size = hit.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then
			return
		end
		s = Util.clamp((position.X - origin.X) / size.X, 0, 1)
		v = Util.clamp(1 - (position.Y - origin.Y) / size.Y, 0, 1)
		commitHsv()
	end

	local function updateHue(record, position)
		local hit = record ~= nil and record.HueHit or nil
		if hit == nil or hit.Parent == nil then
			return
		end
		local origin = hit.AbsolutePosition
		local size = hit.AbsoluteSize
		if size.X <= 0 then
			return
		end
		h = Util.clamp((position.X - origin.X) / size.X, 0, 1)
		commitHsv()
	end

	local function startDrag(record, kind, input)
		if destroyed or disabled or record == nil or record.Released then
			return
		end
		local inputType = input.UserInputType
		if inputType ~= Enum.UserInputType.MouseButton1 and inputType ~= Enum.UserInputType.Touch then
			return
		end
		stopDrag(record)
		record.ActiveInput = inputType
		record.DragInput = input
		local userInputService = game:GetService("UserInputService")
		table.insert(record.DragConnections, userInputService.InputChanged:Connect(function(changedInput)
			if destroyed or record.Released or record.ActiveInput == nil then
				return
			end
			local active = record.ActiveInput
			local matches
			if active == Enum.UserInputType.MouseButton1 then
				matches = changedInput.UserInputType == Enum.UserInputType.MouseMovement
			else
				matches = active == Enum.UserInputType.Touch and changedInput == record.DragInput
			end
			if not matches then
				return
			end
			if kind == "Hue" then
				updateHue(record, changedInput.Position)
			else
				updateSV(record, changedInput.Position)
			end
		end))
		table.insert(record.DragConnections, userInputService.InputEnded:Connect(function(endedInput)
			if destroyed or record.Released then
				return
			end
			local active = record.ActiveInput
			if active == nil then
				return
			end
			local matches
			if active == Enum.UserInputType.MouseButton1 then
				matches = endedInput.UserInputType == Enum.UserInputType.MouseButton1
			else
				matches = active == Enum.UserInputType.Touch and endedInput == record.DragInput
			end
			if matches then
				stopDrag(record)
			end
		end))
		if kind == "Hue" then
			updateHue(record, input.Position)
		else
			updateSV(record, input.Position)
		end
		if destroyed or record.Released or record.ActiveInput ~= inputType then
			stopDrag(record)
		end
	end

	local function commitHex(record)
		if destroyed or disabled or record == nil or record.Released then
			return
		end
		local box = record.HexBox
		if box == nil then
			return
		end
		local color = parseColor(box.Text)
		if color == nil then
			box.Text = colorToHex(currentColor())
			return
		end
		h, s, v = color:ToHSV()
		pendingColor = color
		local ok, changed = pcall(function()
			return state:Set(color)
		end)
		pendingColor = nil
		if not ok or destroyed then
			return
		end
		local current = currentColor()
		button.BackgroundColor3 = current
		renderOpen(current)
		if changed and callback ~= nil then
			Util.safeCall(callback, state:Get())
		end
	end

	local function buildPopover()
		local color = currentColor()

		local svBase = New("Frame", {
			Name = "Base",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromHSV(h, 1, 1),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
		})

		local whiteOverlay = New("Frame", {
			Name = "Saturation",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
		}, {
			New("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
				}),
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(1, 1),
				}),
				Rotation = 0,
			}),
		})

		local blackOverlay = New("Frame", {
			Name = "Value",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(0, 0, 0),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
		}, {
			New("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(0, 0, 0)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(0, 0, 0)),
				}),
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(1, 0),
				}),
				Rotation = 90,
			}),
		})

		local svCursor = New("Frame", {
			Name = "Cursor",
			Size = UDim2.fromOffset(SV_CURSOR_SIZE, SV_CURSOR_SIZE),
			Position = UDim2.fromOffset(
				s * PAD_WIDTH - SV_CURSOR_HALF,
				(1 - v) * PAD_HEIGHT - SV_CURSOR_HALF
			),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			ZIndex = 2,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, theme.RadiusPill),
			}),
			New("UIStroke", {
				Color = Color3.fromRGB(0, 0, 0),
				Transparency = 0.5,
				Thickness = 1.5,
			}),
		})

		local svHit = New("Frame", {
			Name = "SVHit",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Active = true,
			ZIndex = 3,
		})

		local svPad = New("Frame", {
			Name = "SVPad",
			LayoutOrder = 1,
			Size = UDim2.fromOffset(PAD_WIDTH, PAD_HEIGHT),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ClipsDescendants = true,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, PAD_RADIUS),
			}),
			svBase,
			whiteOverlay,
			blackOverlay,
			svCursor,
			svHit,
		})

		local hueCursor = New("Frame", {
			Name = "Cursor",
			Size = UDim2.fromOffset(HUE_CURSOR_WIDTH, HUE_CURSOR_HEIGHT),
			Position = UDim2.fromOffset(h * HUE_WIDTH - HUE_CURSOR_HALF, HUE_CURSOR_Y),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			ZIndex = 2,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, theme.RadiusPill),
			}),
		})

		local hueHit = New("Frame", {
			Name = "HueHit",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Active = true,
			ZIndex = 3,
		})

		local hueStrip = New("Frame", {
			Name = "HueStrip",
			LayoutOrder = 2,
			Size = UDim2.fromOffset(HUE_WIDTH, HUE_HEIGHT),
			BackgroundColor3 = Color3.fromRGB(255, 0, 0),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, HUE_RADIUS),
			}),
			New("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 0, 0)),
					ColorSequenceKeypoint.new(1 / 6, Color3.fromRGB(255, 255, 0)),
					ColorSequenceKeypoint.new(2 / 6, Color3.fromRGB(0, 255, 0)),
					ColorSequenceKeypoint.new(3 / 6, Color3.fromRGB(0, 255, 255)),
					ColorSequenceKeypoint.new(4 / 6, Color3.fromRGB(0, 0, 255)),
					ColorSequenceKeypoint.new(5 / 6, Color3.fromRGB(255, 0, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 0, 0)),
				}),
				Rotation = 0,
			}),
			hueCursor,
			hueHit,
		})

		local preview = New("Frame", {
			Name = "Preview",
			Position = UDim2.fromOffset(0, (BOTTOM_HEIGHT - PREVIEW_SIZE) / 2),
			Size = UDim2.fromOffset(PREVIEW_SIZE, PREVIEW_SIZE),
			BackgroundColor3 = color,
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, theme.RadiusPill),
			}),
			New("UIStroke", {
				Color = theme.StrokeColor,
				Transparency = 0.6,
				Thickness = 1,
			}),
		})

		local hexBox = New("TextBox", {
			Name = "Hex",
			Position = UDim2.fromOffset(PREVIEW_SIZE + HEX_GAP, 0),
			Size = UDim2.fromOffset(HEX_WIDTH, BOTTOM_HEIGHT),
			BackgroundColor3 = theme.ControlColor,
			BackgroundTransparency = theme.ControlTransparency,
			BorderSizePixel = 0,
			ClearTextOnFocus = false,
			FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
			TextSize = theme.TextSmall,
			TextColor3 = theme.TextPrimary,
			TextTransparency = theme.TextPrimaryTransparency,
			Text = colorToHex(color),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			PlaceholderText = "",
			PlaceholderColor3 = theme.TextPlaceholder,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, theme.RadiusSmall),
			}),
		})

		local bottomRow = New("Frame", {
			Name = "BottomRow",
			LayoutOrder = 3,
			Size = UDim2.fromOffset(PAD_WIDTH, BOTTOM_HEIGHT),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Active = true,
		}, {
			preview,
			hexBox,
		})

		local content = New("Frame", {
			Name = "ColorPickerPopover",
			Size = UDim2.fromOffset(POPOVER_WIDTH, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = theme.PopoverColor,
			BackgroundTransparency = theme.PopoverTransparency,
			BorderSizePixel = 0,
			Active = true,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, theme.RadiusCard),
			}),
			New("UIStroke", {
				Color = theme.StrokeColor,
				Transparency = theme.PopoverStrokeTransparency,
				Thickness = 1,
			}),
			New("UIPadding", {
				PaddingTop = UDim.new(0, CONTENT_PADDING),
				PaddingBottom = UDim.new(0, CONTENT_PADDING),
				PaddingLeft = UDim.new(0, CONTENT_PADDING),
				PaddingRight = UDim.new(0, CONTENT_PADDING),
			}),
			New("UIListLayout", {
				FillDirection = Enum.FillDirection.Vertical,
				Padding = UDim.new(0, 8),
				SortOrder = Enum.SortOrder.LayoutOrder,
				HorizontalAlignment = Enum.HorizontalAlignment.Left,
				VerticalAlignment = Enum.VerticalAlignment.Top,
			}),
			svPad,
			hueStrip,
			bottomRow,
		})

		local record = {
			Content = content,
			SVBase = svBase,
			SVCursor = svCursor,
			HueCursor = hueCursor,
			Preview = preview,
			HexBox = hexBox,
			SVHit = svHit,
			HueHit = hueHit,
			DragConnections = {},
			ActiveInput = nil,
			DragInput = nil,
			Handle = nil,
			Released = false,
		}

		svHit.InputBegan:Connect(function(input)
			if destroyed or record.Released then
				return
			end
			startDrag(record, "SV", input)
		end)
		hueHit.InputBegan:Connect(function(input)
			if destroyed or record.Released then
				return
			end
			startDrag(record, "Hue", input)
		end)
		hexBox.FocusLost:Connect(function()
			if destroyed or record.Released then
				return
			end
			local owner = record.Content
			if owner == nil or owner.Parent == nil then
				return
			end
			commitHex(record)
		end)

		return record
	end

	local function openPopover()
		if destroyed or disabled then
			return
		end
		local overlay = ctx.Window ~= nil and ctx.Window.Overlay or nil
		if overlay == nil then
			return
		end
		local record = buildPopover()
		popover = record
		local overlayHandle = overlay:Open({
			Anchor = button,
			Width = POPOVER_WIDTH,
			Content = record.Content,
			OnClose = function()
				releasePopover(record)
			end,
		})
		if overlayHandle == nil then
			releasePopover(record)
			return
		end
		record.Handle = overlayHandle
		if popover ~= record then
			overlayHandle.Close()
		end
	end

	local function onButtonActivated()
		if destroyed or disabled then
			return
		end
		if popover ~= nil then
			closePopover()
		else
			openPopover()
		end
	end

	local row = Row.new(ctx, {
		Title = config.Title,
		Desc = config.Desc,
		ReserveWidth = SWATCH_SIZE,
	})

	button = New("TextButton", {
		Name = "ColorSwatch",
		Size = UDim2.fromOffset(SWATCH_SIZE, SWATCH_SIZE),
		BackgroundColor3 = initialColor,
		BackgroundTransparency = disabled and theme.DisabledControlTransparency or 0,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Active = not disabled,
		Text = "",
		Parent = row.Control,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusSmall),
		}),
		New("UIStroke", {
			Color = theme.StrokeColor,
			Transparency = 0.6,
			Thickness = 1,
		}),
	})
	if disabled then
		row.SetDisabled(true)
	end
	buttonConnection = button.Activated:Connect(onButtonActivated)

	stateConnection = state:OnChanged(function(value)
		if destroyed then
			return
		end
		local color = currentColor(value)
		if pendingColor == nil or not Util.deepEqual(value, pendingColor) then
			h, s, v = color:ToHSV()
		end
		button.BackgroundColor3 = color
		renderOpen(color)
	end)

	local handle = {
		Instance = row.Root,
	}

	handle.Get = function()
		return currentColor()
	end

	handle.Set = function(color)
		if destroyed then
			return
		end
		if typeof(color) ~= "Color3" then
			return
		end
		state:Set(color)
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
		button.BackgroundTransparency = disabled and theme.DisabledControlTransparency or 0
		if disabled then
			closePopover()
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

	handle.Destroy = function()
		if destroyed then
			return
		end
		destroyed = true
		closePopover()
		if buttonConnection ~= nil then
			buttonConnection:Disconnect()
			buttonConnection = nil
		end
		if stateConnection ~= nil then
			stateConnection:Disconnect()
			stateConnection = nil
		end
		state:Destroy()
		row.Destroy()
	end

	return handle
end

return ColorPicker
