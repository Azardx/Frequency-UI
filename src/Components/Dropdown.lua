-- Dropdown control with a single or multi select overlay list.
local New = require("Core.New")
local State = require("Core.State")
local Util = require("Core.Util")
local Icons = require("Core.Icons")
local Row = require("UI.Row")

local CONTROL_WIDTH = 170
local CONTROL_HEIGHT = 28
local LIST_MAX_HEIGHT = 200

local function normalizeValues(values)
	local list = {}
	if type(values) ~= "table" then
		return list
	end
	for index = 1, #values do
		local entry = values[index]
		if type(entry) == "string" then
			table.insert(list, {
				Title = entry,
				Value = entry,
			})
		elseif type(entry) == "table" then
			local value = entry.Value
			if value == nil then
				value = entry.Title
			end
			if value ~= nil then
				local title = entry.Title
				if title == nil then
					title = value
				end
				local desc = entry.Desc
				if desc ~= nil then
					desc = tostring(desc)
				end
				local icon = entry.Icon
				if type(icon) ~= "string" or icon == "" then
					icon = nil
				end
				table.insert(list, {
					Title = tostring(title),
					Desc = desc,
					Icon = icon,
					Value = value,
				})
			end
		end
	end
	return list
end

local function hasValue(list, value)
	for index = 1, #list do
		if list[index].Value == value then
			return true
		end
	end
	return false
end

local function normalizeSelection(list, selected)
	local result = {}
	if type(selected) ~= "table" then
		return result
	end
	local wanted = {}
	for index = 1, #selected do
		local value = selected[index]
		if value ~= nil and not (type(value) == "number" and value ~= value) then
			wanted[value] = true
		end
	end
	for index = 1, #list do
		local value = list[index].Value
		if wanted[value] == true then
			table.insert(result, value)
			wanted[value] = nil
		end
	end
	return result
end

local Dropdown = function(ctx, config)
	config = config or {}
	local theme = ctx.Theme
	local multi = config.Multi == true
	local callback = config.Callback
	local lowPower = ctx.LowPower == true or (ctx.Window ~= nil and ctx.Window.LowPower == true)
	local disabled = config.Disabled == true

	local items = normalizeValues(config.Values)

	local state
	local label
	local button
	local popover = nil
	local stateConnection = nil
	local destroyed = false

	local function isSelected(value)
		local current = state:Get()
		if multi then
			if type(current) ~= "table" then
				return false
			end
			for index = 1, #current do
				if current[index] == value then
					return true
				end
			end
			return false
		end
		return current == value
	end

	local defaultSelection
	if multi then
		local default = config.Default
		if type(default) ~= "table" then
			default = {}
		end
		defaultSelection = normalizeSelection(items, default)
	else
		local default = config.Default
		if default ~= nil and hasValue(items, default) then
			defaultSelection = default
		elseif items[1] ~= nil then
			defaultSelection = items[1].Value
		else
			defaultSelection = nil
		end
	end
	state = State.new(ctx.Store, config.Flag, defaultSelection)

	local function currentValue()
		local value = state:Get()
		if multi then
			if type(value) ~= "table" then
				return {}
			end
			return Util.copy(value)
		end
		return value
	end

	local function updateLabel()
		if label == nil then
			return
		end
		if multi then
			local selected = state:Get()
			local count = type(selected) == "table" and #selected or 0
			if count > 0 then
				label.Text = tostring(count) .. " selected"
			else
				label.Text = "Select…"
			end
			return
		end
		local value = state:Get()
		if value == nil then
			label.Text = "Select…"
			return
		end
		local title = nil
		for index = 1, #items do
			if items[index].Value == value then
				title = items[index].Title
				break
			end
		end
		label.Text = title ~= nil and title or "Select…"
	end

	local function syncIndicators()
		local record = popover
		if record == nil or record.Rows == nil then
			return
		end
		local rows = record.Rows
		for index = 1, #rows do
			local entry = rows[index]
			if entry.Indicator ~= nil then
				entry.Indicator.Visible = isSelected(entry.Value)
			end
		end
	end

	local function releasePopover(record)
		if record == nil or record.Released then
			return
		end
		record.Released = true
		if popover == record then
			popover = nil
		end
		record.Handle = nil
		record.Rows = nil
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

	local function onItemActivated(item, indicator)
		if destroyed or disabled then
			return
		end
		if multi then
			local current = state:Get()
			if type(current) ~= "table" then
				current = {}
			end
			local nextList = {}
			local removed = false
			for index = 1, #current do
				local value = current[index]
				if value == item.Value then
					removed = true
				else
					table.insert(nextList, value)
				end
			end
			if not removed then
				table.insert(nextList, item.Value)
			end
			local nextSelection = normalizeSelection(items, nextList)
			local changed = state:Set(nextSelection)
			if indicator ~= nil and not destroyed then
				indicator.Visible = isSelected(item.Value)
			end
			if changed and callback ~= nil then
				Util.safeCall(callback, currentValue())
			end
		else
			local changed = state:Set(item.Value)
			closePopover()
			if changed and callback ~= nil then
				Util.safeCall(callback, currentValue())
			end
		end
	end

	local function buildPopover()
		local totalHeight = 0
		local heights = {}
		for index = 1, #items do
			local item = items[index]
			local tall = item.Desc ~= nil or item.Icon ~= nil
			local height = tall and 46 or 34
			heights[index] = height
			totalHeight = totalHeight + height
		end

		local checkId = Icons.resolve("check")
		local rowButtons = {}
		local rowRecords = {}
		local offset = 0

		for index = 1, #items do
			local item = items[index]
			local height = heights[index]
			local hasDesc = item.Desc ~= nil
			local iconId = nil
			if item.Icon ~= nil then
				iconId = Icons.resolve(item.Icon)
			end
			local labelX = iconId ~= nil and 30 or 10
			local rightPad = checkId ~= nil and 26 or 10

			local children = {
				New("UICorner", {
					CornerRadius = UDim.new(0, theme.RadiusSmall),
				}),
			}

			if iconId ~= nil then
				local iconProps = {
					Name = "Icon",
					Size = UDim2.fromOffset(16, 16),
					BackgroundTransparency = 1,
					Image = iconId,
					ImageColor3 = theme.TextSecondary,
					ImageTransparency = theme.TextSecondaryTransparency,
				}
				if hasDesc then
					iconProps.Position = UDim2.fromOffset(8, 8)
				else
					iconProps.AnchorPoint = Vector2.new(0, 0.5)
					iconProps.Position = UDim2.new(0, 8, 0.5, 0)
				end
				table.insert(children, New("ImageLabel", iconProps))
			end

			local labelProps = {
				Name = "Label",
				BackgroundTransparency = 1,
				FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
				TextSize = theme.TextBody,
				TextColor3 = theme.TextPrimary,
				TextTransparency = theme.TextPrimaryTransparency,
				Text = item.Title,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Center,
				TextTruncate = Enum.TextTruncate.AtEnd,
			}
			if hasDesc then
				labelProps.Size = UDim2.new(1, -(labelX + rightPad), 0, 16)
				labelProps.Position = UDim2.fromOffset(labelX, 7)
			else
				labelProps.Size = UDim2.new(1, -(labelX + rightPad), 0, 18)
				labelProps.AnchorPoint = Vector2.new(0, 0.5)
				labelProps.Position = UDim2.new(0, labelX, 0.5, 0)
			end
			table.insert(children, New("TextLabel", labelProps))

			if hasDesc then
				table.insert(children, New("TextLabel", {
					Name = "Desc",
					Size = UDim2.new(1, -(labelX + rightPad), 0, 14),
					Position = UDim2.fromOffset(labelX, 25),
					BackgroundTransparency = 1,
					FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
					TextSize = 11,
					TextColor3 = theme.TextSecondary,
					TextTransparency = theme.TextSecondaryTransparency,
					Text = item.Desc,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextYAlignment = Enum.TextYAlignment.Center,
					TextTruncate = Enum.TextTruncate.AtEnd,
				}))
			end

			local indicator = nil
			if checkId ~= nil then
				indicator = New("ImageLabel", {
					Name = "Check",
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -8, 0.5, 0),
					Size = UDim2.fromOffset(14, 14),
					BackgroundTransparency = 1,
					Image = checkId,
					ImageColor3 = theme.Accent,
					Visible = isSelected(item.Value),
				})
				table.insert(children, indicator)
			end

			local rowButton = New("TextButton", {
				Name = "Item",
				Size = UDim2.new(1, 0, 0, height),
				Position = UDim2.fromOffset(0, offset),
				BackgroundColor3 = theme.ControlColor,
				BackgroundTransparency = theme.ControlTransparency,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Text = "",
			}, children)

			if not lowPower then
				rowButton.MouseEnter:Connect(function()
					rowButton.BackgroundTransparency = theme.ControlHoverTransparency
				end)
				rowButton.MouseLeave:Connect(function()
					rowButton.BackgroundTransparency = theme.ControlTransparency
				end)
			end
			rowButton.Activated:Connect(function()
				onItemActivated(item, indicator)
			end)

			table.insert(rowButtons, rowButton)
			rowRecords[index] = {
				Value = item.Value,
				Indicator = indicator,
			}
			offset = offset + height
		end

		local contentHeight = math.min(LIST_MAX_HEIGHT, totalHeight + 8)
		local content = New("Frame", {
			Name = "DropdownPopover",
			Size = UDim2.fromOffset(CONTROL_WIDTH, contentHeight),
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
			New("ScrollingFrame", {
				Name = "List",
				Size = UDim2.new(1, -8, 1, -8),
				Position = UDim2.fromOffset(4, 4),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				ScrollBarThickness = 3,
				CanvasSize = UDim2.new(0, 0, 0, totalHeight),
				AutomaticCanvasSize = Enum.AutomaticSize.None,
				ScrollingDirection = Enum.ScrollingDirection.Y,
			}, rowButtons),
		})

		return content, rowRecords
	end

	local function openPopover()
		if destroyed or disabled then
			return
		end
		if #items == 0 then
			return
		end
		local overlay = ctx.Window ~= nil and ctx.Window.Overlay or nil
		if overlay == nil then
			return
		end
		local content, rows = buildPopover()
		local record = {
			Content = content,
			Rows = rows,
			Handle = nil,
			Released = false,
		}
		popover = record
		local overlayHandle = overlay:Open({
			Anchor = button,
			Width = CONTROL_WIDTH,
			Content = content,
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
		ReserveWidth = CONTROL_WIDTH,
	})

	label = New("TextLabel", {
		Name = "Label",
		Size = UDim2.new(1, -34, 1, 0),
		Position = UDim2.fromOffset(10, 0),
		BackgroundTransparency = 1,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
		TextSize = theme.TextBody,
		TextColor3 = theme.TextPrimary,
		TextTransparency = theme.TextPrimaryTransparency,
		Text = "Select…",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})

	local chevronId = Icons.resolve("chevron-down")
	local chevron = nil
	if chevronId ~= nil then
		chevron = New("ImageLabel", {
			Name = "Chevron",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 0),
			Size = UDim2.fromOffset(14, 14),
			BackgroundTransparency = 1,
			Image = chevronId,
			ImageColor3 = theme.TextSecondary,
			ImageTransparency = theme.TextSecondaryTransparency,
		})
	end

	button = New("TextButton", {
		Name = "DropdownButton",
		Size = UDim2.fromOffset(CONTROL_WIDTH, CONTROL_HEIGHT),
		BackgroundColor3 = theme.ControlColor,
		BackgroundTransparency = theme.ControlTransparency,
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
			Color = theme.ControlStrokeColor,
			Transparency = theme.ControlStrokeTransparency,
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		label,
		chevron,
	})

	local function applyDisabledVisuals()
		row.SetDisabled(disabled)
		if disabled then
			button.BackgroundTransparency = theme.DisabledControlTransparency
			label.TextColor3 = theme.DisabledText
			label.TextTransparency = theme.DisabledTextTransparency
			if chevron ~= nil then
				chevron.ImageColor3 = theme.DisabledText
				chevron.ImageTransparency = theme.DisabledIconTransparency
			end
		else
			button.BackgroundTransparency = theme.ControlTransparency
			label.TextColor3 = theme.TextPrimary
			label.TextTransparency = theme.TextPrimaryTransparency
			if chevron ~= nil then
				chevron.ImageColor3 = theme.TextSecondary
				chevron.ImageTransparency = theme.TextSecondaryTransparency
			end
		end
	end

	applyDisabledVisuals()

	if not lowPower then
		button.MouseEnter:Connect(function()
			if destroyed or disabled then
				return
			end
			button.BackgroundTransparency = theme.ControlHoverTransparency
		end)
		button.MouseLeave:Connect(function()
			if destroyed or disabled then
				return
			end
			button.BackgroundTransparency = theme.ControlTransparency
		end)
	end
	button.Activated:Connect(onButtonActivated)

	updateLabel()
	stateConnection = state:OnChanged(function()
		updateLabel()
		syncIndicators()
	end)

	local handle = {
		Instance = row.Root,
	}

	local function applyValue(value)
		if destroyed then
			return
		end
		if multi then
			local selected = type(value) == "table" and value or {}
			state:Set(normalizeSelection(items, selected))
		elseif value ~= nil and hasValue(items, value) then
			state:Set(value)
		end
	end

	handle.Get = function()
		return currentValue()
	end

	handle.Set = applyValue

	handle.Select = applyValue

	handle.Refresh = function(values)
		if destroyed then
			return
		end
		items = normalizeValues(values)
		closePopover()
		if multi then
			local current = state:Get()
			if type(current) ~= "table" then
				current = {}
			end
			state:Set(normalizeSelection(items, current))
		else
			local current = state:Get()
			if current == nil or not hasValue(items, current) then
				local first = items[1]
				state:Set(first ~= nil and first.Value or nil)
			end
		end
		updateLabel()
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
		button.Active = not disabled
		if disabled then
			closePopover()
		end
		applyDisabledVisuals()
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
		if stateConnection ~= nil then
			stateConnection:Disconnect()
			stateConnection = nil
		end
		state:Destroy()
		row.Destroy()
	end

	return handle
end

return Dropdown
