-- Toast notifications stacked in the top-right corner of the global layer.
local New = require("Core.New")
local Icons = require("Core.Icons")
local Util = require("Core.Util")
local Theme = require("Core.Theme")
local Layer = require("Overlays.Layer")

local Notify = {}

local MAX_TOASTS = 4
local DEFAULT_DURATION = 4
local TOAST_WIDTH = 300
local CONTAINER_MARGIN = 12
local TOAST_GAP = 8
local CARD_PADDING_TOP = 12
local CARD_PADDING_RIGHT = 8
local CARD_PADDING_BOTTOM = 10
local CARD_PADDING_LEFT = 14
local ROW_GAP = 8
local COLUMN_GAP = 2
local CLOSE_SIZE = 22
local CLOSE_ICON_SIZE = 14

local container = nil
local toasts = {}
local history = {}
local orderCounter = 0
local idCounter = 0
local HISTORY_LIMIT = 100

local function clearAll()
	for index = #toasts, 1, -1 do
		local record = toasts[index]
		if record ~= nil then
			record.closed = true
			toasts[index] = nil
			local card = record.card
			record.card = nil
			if card ~= nil then
				Util.safeCall(function()
					card:Destroy()
				end)
			end
		end
	end
	table.clear(toasts)
	table.clear(history)
	container = nil
end

Layer.addDestroyListener(clearAll)

local function toText(value)
	if type(value) == "string" then
		return value
	end
	if value == nil then
		return nil
	end
	return tostring(value)
end

local function accentFor(theme, kind)
	if kind == "Success" then
		return theme.Success
	elseif kind == "Warning" then
		return theme.Warning
	elseif kind == "Error" then
		return theme.Error
	elseif kind == "Info" then
		return theme.Info
	end
	return theme.Accent
end

local function dismiss(record)
	if record == nil or record.closed then
		return
	end
	record.closed = true
	if record.entry ~= nil then
		record.entry.Dismissed = true
	end
	local index = table.find(toasts, record)
	if index ~= nil then
		table.remove(toasts, index)
	end
	local card = record.card
	record.card = nil
	if card ~= nil then
		Util.safeCall(function()
			card:Destroy()
		end)
	end
	if #toasts == 0 and record.container ~= nil and container == record.container then
		local old = container
		container = nil
		Util.safeCall(function()
			old:Destroy()
		end)
	end
end

local function ensureContainer()
	local gui = Layer.get()
	if container ~= nil then
		local ok, parent = pcall(function()
			return container.Parent
		end)
		if ok and parent == gui then
			return container
		end
		container = nil
		toasts = {}
	end

	local frame = New("Frame", {
		Name = "FrequencyToasts",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -CONTAINER_MARGIN, 0, CONTAINER_MARGIN),
		Size = UDim2.new(0, TOAST_WIDTH, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = gui,
	}, {
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, TOAST_GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Top,
		}),
	})
	container = frame
	return frame
end

local function tweenEnter(scale, theme)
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

function Notify.show(config, theme, lowPower)
	if type(config) ~= "table" then
		config = {}
	end
	if type(theme) ~= "table" then
		theme = Theme.new("Carbon")
	end

	while #toasts >= MAX_TOASTS do
		dismiss(toasts[1])
	end

	local parent = ensureContainer()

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
	local duration = config.Duration
	if type(duration) ~= "number" or duration ~= duration then
		duration = DEFAULT_DURATION
	end
	local canClose = config.CanClose ~= false

	local record = {
		card = nil,
		container = parent,
		closed = false,
	}

	local children = {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusCard),
		}),
		New("UIStroke", {
			Color = theme.StrokeColor,
			Transparency = theme.PopoverStrokeTransparency,
			Thickness = 1,
		}),
		New("UIPadding", {
			PaddingTop = UDim.new(0, CARD_PADDING_TOP),
			PaddingRight = UDim.new(0, CARD_PADDING_RIGHT),
			PaddingBottom = UDim.new(0, CARD_PADDING_BOTTOM),
			PaddingLeft = UDim.new(0, CARD_PADDING_LEFT),
		}),
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, ROW_GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Left,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}),
		New("Frame", {
			Name = "Accent",
			Size = UDim2.fromOffset(3, 18),
			BackgroundColor3 = accentFor(theme, config.Type),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			LayoutOrder = 1,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, theme.RadiusPill),
			}),
		}),
	}

	if iconId ~= nil then
		table.insert(children, New("ImageLabel", {
			Name = "Icon",
			Size = UDim2.fromOffset(18, 18),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Image = iconId,
			ImageColor3 = theme.TextSecondary,
			ImageTransparency = theme.TextSecondaryTransparency,
			ScaleType = Enum.ScaleType.Fit,
			LayoutOrder = 2,
		}))
	end

	local textChildren = {
		New("UIFlexItem", {
			FlexMode = Enum.UIFlexMode.Fill,
		}),
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, COLUMN_GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Left,
			VerticalAlignment = Enum.VerticalAlignment.Top,
		}),
		New("TextLabel", {
			Name = "Title",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Bold),
			TextSize = theme.TextLabel,
			TextColor3 = theme.TextPrimary,
			TextTransparency = theme.TextPrimaryTransparency,
			Text = title,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			LayoutOrder = 1,
		}),
	}

	if content ~= nil then
		table.insert(textChildren, New("TextLabel", {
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

	table.insert(children, New("Frame", {
		Name = "Text",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = 3,
	}, textChildren))

	if canClose then
		local closeButton = New("TextButton", {
			Name = "Close",
			Size = UDim2.fromOffset(CLOSE_SIZE, CLOSE_SIZE),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			LayoutOrder = 4,
		}, {
			New("ImageLabel", {
				Name = "Icon",
				Size = UDim2.fromOffset(CLOSE_ICON_SIZE, CLOSE_ICON_SIZE),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Image = Icons.resolve("x") or "",
				ImageColor3 = theme.TextSecondary,
				ImageTransparency = theme.TextSecondaryTransparency,
				ScaleType = Enum.ScaleType.Fit,
			}),
		})
		closeButton.Activated:Connect(function()
			dismiss(record)
		end)
		table.insert(children, closeButton)
	end

	local scale = nil
	if lowPower ~= true then
		scale = New("UIScale", {
			Name = "EnterScale",
			Scale = 0.96,
		})
		table.insert(children, scale)
	end

	orderCounter += 1
	idCounter += 1
	local entry = {
		Id = idCounter,
		Title = title,
		Content = content,
		Type = config.Type,
		Timestamp = os.time(),
		Dismissed = false,
	}
	record.entry = entry
	table.insert(history, entry)
	if #history > HISTORY_LIMIT then
		table.remove(history, 1)
	end
	local card = New("Frame", {
		Name = "Toast",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = theme.PopoverColor,
		BackgroundTransparency = theme.PopoverTransparency,
		BorderSizePixel = 0,
		Active = true,
		LayoutOrder = orderCounter,
		Parent = parent,
	}, children)
	record.card = card

	if scale ~= nil then
		Util.safeCall(tweenEnter, scale, theme)
	end

	table.insert(toasts, record)

	if duration > 0 and duration < math.huge then
		task.delay(duration, function()
			dismiss(record)
		end)
	end

	local handle = {
		Instance = card,
	}
	handle.Dismiss = function()
		dismiss(record)
	end
	return handle
end

function Notify.history()
	local result = {}
	for index = 1, #history do
		local entry = history[index]
		result[index] = {
			Id = entry.Id,
			Title = entry.Title,
			Content = entry.Content,
			Type = entry.Type,
			Timestamp = entry.Timestamp,
			Dismissed = entry.Dismissed,
		}
	end
	return result
end

function Notify.remove(id)
	for index = #history, 1, -1 do
		if history[index].Id == id then
			local entry = history[index]
			table.remove(history, index)
			if entry.record ~= nil then
				dismiss(entry.record)
			end
		end
	end
	for index = #toasts, 1, -1 do
		local record = toasts[index]
		if record.entry ~= nil and record.entry.Id == id then
			dismiss(record)
		end
	end
end

function Notify.clear()
	clearAll()
end

return Notify
