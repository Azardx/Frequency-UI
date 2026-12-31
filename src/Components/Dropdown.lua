-- Dropdown control with a single or multi select overlay list.
local New = require("Core.New")
local State = require("Core.State")
local Util = require("Core.Util")
local Locale = require("Core.Locale")
local Icons = require("Core.Icons")
local KeyCapture = require("Core.KeyCapture")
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
	Util.checkKeys("Dropdown", config, {
		Title = true, Desc = true, Values = true, Multi = true, Default = true,
		Flag = true, Disabled = true, Callback = true, Searchable = true, Actions = true,
	})
	local theme = ctx.Theme
	local multi = config.Multi == true
	local searchable = config.Searchable == true
	local actionsEnabled = multi and config.Actions ~= false
	local callback = config.Callback
	local lowPower = ctx.LowPower == true or (ctx.Window ~= nil and ctx.Window.LowPower == true)
	local disabled = config.Disabled == true
	local uis = game:GetService("UserInputService")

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
				label.Text = string.format(Locale.t("selectedCount", "%d selected"), count)
			else
				label.Text = Locale.t("select", "Select…")
			end
			return
		end
		local value = state:Get()
		if value == nil then
			label.Text = Locale.t("select", "Select…")
			return
		end
		local title = nil
		for index = 1, #items do
			if items[index].Value == value then
				title = items[index].Title
				break
			end
		end
		label.Text = title ~= nil and title or Locale.t("select", "Select…")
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
		if record.KeyConn ~= nil then
			record.KeyConn:Disconnect()
			record.KeyConn = nil
		end
		if record.Connections ~= nil then
			for index = 1, #record.Connections do
				record.Connections[index]:Disconnect()
			end
			table.clear(record.Connections)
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

	local function commitSelection(nextSelection, forceClose)
		local changed = state:Set(nextSelection)
		syncIndicators()
		if changed and callback ~= nil then
			Util.safeCall(callback, currentValue())
		end
		if forceClose then
			closePopover()
		end
		return changed
	end

	local function activateItem(item)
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
			commitSelection(normalizeSelection(items, nextList), false)
		else
			commitSelection(item.Value, true)
		end
	end

	local function rowsMatching(rows, query)
		local visible = {}
		if query == nil or query == "" then
			for index = 1, #rows do
				table.insert(visible, index)
			end
			return visible
		end
		local lower = string.lower(query)
		for index = 1, #rows do
			local entry = rows[index]
			if string.find(entry.TitleLower, lower, 1, true) or (entry.DescLower ~= "" and string.find(entry.DescLower, lower, 1, true)) then
				table.insert(visible, index)
			end
		end
		return visible
	end

	local function buildPopover()
		local totalHeight = 0
		local rowButtons = {}
		local rowRecords = {}

		for index = 1, #items do
			local item = items[index]
			local hasDesc = item.Desc ~= nil
			local tall = hasDesc or item.Icon ~= nil
			local height = tall and 46 or 34

			local checkId = Icons.resolve("check")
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
				Position = UDim2.fromOffset(0, totalHeight),
				BackgroundColor3 = theme.ControlColor,
				BackgroundTransparency = theme.ControlTransparency,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Text = "",
			}, children)

			local entry = {
				Button = rowButton,
				Indicator = indicator,
				Value = item.Value,
				Item = item,
				Height = height,
				TitleLower = string.lower(item.Title),
				DescLower = item.Desc ~= nil and string.lower(item.Desc) or "",
			}

			if not lowPower then
				rowButton.MouseEnter:Connect(function()
					if popover ~= nil and popover.ActiveIndex ~= nil then
						return
					end
					rowButton.BackgroundTransparency = theme.ControlHoverTransparency
				end)
				rowButton.MouseLeave:Connect(function()
					rowButton.BackgroundTransparency = theme.ControlTransparency
				end)
			end
			rowButton.Activated:Connect(function()
				activateItem(item)
			end)

			table.insert(rowButtons, rowButton)
			rowRecords[index] = entry
			totalHeight = totalHeight + height
		end

		local searchBox = nil
		local searchHeight = 0
		if searchable then
			searchHeight = 34
			searchBox = New("TextBox", {
				Name = "Search",
				Size = UDim2.new(1, -8, 0, 28),
				Position = UDim2.fromOffset(4, 4),
				BackgroundColor3 = theme.ControlColor,
				BackgroundTransparency = theme.ControlTransparency,
				BorderSizePixel = 0,
				ClearTextOnFocus = false,
				FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
				TextSize = theme.TextBody,
				TextColor3 = theme.TextPrimary,
				TextXAlignment = Enum.TextXAlignment.Left,
				PlaceholderText = Locale.t("search", "Search…"),
				PlaceholderColor3 = theme.TextPlaceholder,
				Text = "",
			}, {
				New("UICorner", {
					CornerRadius = UDim.new(0, theme.RadiusPill),
				}),
				New("UIPadding", {
					PaddingLeft = UDim.new(0, 10),
					PaddingRight = UDim.new(0, 10),
				}),
			})
		end

		local actionsHeight = actionsEnabled and 28 or 0
		local headerHeight = searchHeight + (actionsEnabled and (searchHeight > 0 and 4 or 0) + actionsHeight or 0)
		local listHeight = math.min(LIST_MAX_HEIGHT, totalHeight)
		local contentHeight = 8 + headerHeight + (headerHeight > 0 and 4 or 0) + listHeight

		local children = {
			New("UICorner", {
				CornerRadius = UDim.new(0, theme.RadiusCard),
			}),
			New("UIStroke", {
				Color = theme.StrokeColor,
				Transparency = theme.PopoverStrokeTransparency,
				Thickness = 1,
			}),
		}

		if searchBox ~= nil then
			table.insert(children, searchBox)
		end

		local actionButtons = {}
		if actionsEnabled then
			local actionY = 4 + (searchHeight > 0 and (searchHeight + 4) or 0)
			local actionChildren = {
				New("UIListLayout", {
					FillDirection = Enum.FillDirection.Horizontal,
					Padding = UDim.new(0, 4),
					SortOrder = Enum.SortOrder.LayoutOrder,
					VerticalAlignment = Enum.VerticalAlignment.Center,
				}),
			}
			local selectAll = New("TextButton", {
				Name = "SelectAll",
				Size = UDim2.new(0.5, -2, 1, 0),
				BackgroundColor3 = theme.ControlColor,
				BackgroundTransparency = theme.ControlTransparency,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Medium),
				TextSize = theme.TextSmall,
				TextColor3 = theme.TextSecondary,
				Text = Locale.t("selectAll", "Select all"),
			}, {
				New("UICorner", { CornerRadius = UDim.new(0, theme.RadiusPill) }),
			})
			local clear = New("TextButton", {
				Name = "Clear",
				Size = UDim2.new(0.5, -2, 1, 0),
				BackgroundColor3 = theme.ControlColor,
				BackgroundTransparency = theme.ControlTransparency,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Medium),
				TextSize = theme.TextSmall,
				TextColor3 = theme.TextSecondary,
				Text = Locale.t("clear", "Clear"),
			}, {
				New("UICorner", { CornerRadius = UDim.new(0, theme.RadiusPill) }),
			})
			table.insert(actionChildren, selectAll)
			table.insert(actionChildren, clear)
			local actionFrame = New("Frame", {
				Name = "Actions",
				Size = UDim2.new(1, -8, 0, 24),
				Position = UDim2.fromOffset(4, actionY),
				BackgroundTransparency = 1,
			}, actionChildren)
			table.insert(children, actionFrame)
			actionButtons = { SelectAll = selectAll, Clear = clear, Frame = actionFrame }
		end

		local list = New("ScrollingFrame", {
			Name = "List",
			Size = UDim2.new(1, -8, 0, listHeight),
			Position = UDim2.fromOffset(4, 4 + headerHeight + (headerHeight > 0 and 4 or 0)),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 3,
			CanvasSize = UDim2.new(0, 0, 0, totalHeight),
			AutomaticCanvasSize = Enum.AutomaticSize.None,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			ClipsDescendants = true,
		}, rowButtons)

		table.insert(children, list)

		local content = New("Frame", {
			Name = "DropdownPopover",
			Size = UDim2.fromOffset(CONTROL_WIDTH, contentHeight),
			BackgroundColor3 = theme.PopoverColor,
			BackgroundTransparency = theme.PopoverTransparency,
			BorderSizePixel = 0,
			Active = true,
		}, children)

		return content, rowRecords, searchBox, list, actionButtons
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
		local content, rows, searchBox, list, actionButtons = buildPopover()
		local record = {
			Content = content,
			Rows = rows,
			Handle = nil,
			Released = false,
			Connections = {},
			Visible = {},
			ActiveIndex = nil,
			List = list,
			InnerHeight = list.Size.Y.Offset,
		}
		popover = record

		local function updateVisible(query)
			local visible = rowsMatching(rows, query)
			record.Visible = visible
			local offset = 0
			local visibleSet = {}
			for index = 1, #visible do
				visibleSet[visible[index]] = true
			end
			for index = 1, #rows do
				local entry = rows[index]
				local shown = visibleSet[index] == true
				entry.Button.Visible = shown
				if shown then
					entry.Button.Position = UDim2.fromOffset(0, offset)
					offset = offset + entry.Height
				end
			end
			list.CanvasSize = UDim2.new(0, 0, 0, offset)
			if #visible > 0 then
				record.SetActive(1)
			else
				record.ActiveIndex = nil
			end
		end

		record.SetActive = function(position)
			if record.ActiveIndex ~= nil then
				local prev = rows[record.Visible[record.ActiveIndex]]
				if prev ~= nil then
					prev.Button.BackgroundTransparency = theme.ControlTransparency
				end
			end
			local entry = rows[record.Visible[position]]
			if entry == nil then
				record.ActiveIndex = nil
				return
			end
			record.ActiveIndex = position
			entry.Button.BackgroundTransparency = lowPower and theme.ControlTransparency or 0.84
			local y = entry.Button.Position.Y.Offset
			local top = list.CanvasPosition.Y
			local bottom = top + record.InnerHeight
			if y < top then
				list.CanvasPosition = Vector2.new(0, y)
			elseif y + entry.Height > bottom then
				list.CanvasPosition = Vector2.new(0, math.max(0, y + entry.Height - record.InnerHeight))
			end
		end

		record.Move = function(delta)
			local count = #record.Visible
			if count == 0 then
				return
			end
			local position = (record.ActiveIndex or 0) + delta
			if position < 1 then
				position = count
			elseif position > count then
				position = 1
			end
			record.SetActive(position)
		end

		record.Activate = function()
			if record.ActiveIndex == nil then
				return
			end
			local entry = rows[record.Visible[record.ActiveIndex]]
			if entry ~= nil then
				activateItem(entry.Item)
			end
		end

		if searchBox ~= nil then
			table.insert(record.Connections, searchBox:GetPropertyChangedSignal("Text"):Connect(function()
				updateVisible(searchBox.Text)
			end))
			record.SearchBox = searchBox
		end

		if actionButtons.SelectAll ~= nil then
			table.insert(record.Connections, actionButtons.SelectAll.Activated:Connect(function()
				local query = searchBox ~= nil and searchBox.Text or ""
				local nextList = {}
				local visible = rowsMatching(rows, query)
				for index = 1, #visible do
					table.insert(nextList, rows[visible[index]].Value)
				end
				commitSelection(normalizeSelection(items, nextList), false)
			end))
			table.insert(record.Connections, actionButtons.Clear.Activated:Connect(function()
				commitSelection({}, false)
			end))
		end

		updateVisible("")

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
			return
		end

		record.KeyConn = uis.InputBegan:Connect(function(input)
			if destroyed or popover ~= record or KeyCapture.isSuppressed(input) then
				return
			end
			local key = input.KeyCode
			if key == Enum.KeyCode.Up then
				record.Move(-1)
			elseif key == Enum.KeyCode.Down then
				record.Move(1)
			elseif key == Enum.KeyCode.Return or key == Enum.KeyCode.KeypadEnter then
				record.Activate()
			elseif key == Enum.KeyCode.Escape then
				closePopover()
			end
		end)

		if searchBox ~= nil then
			pcall(function()
				searchBox:CaptureFocus()
			end)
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
		Text = Locale.t("select", "Select…"),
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
			CornerRadius = UDim.new(0, theme.RadiusPill),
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
