-- Search: sidebar search index scan, result rows, scroll-to and flash.
local New = require("Core.New")
local Util = require("Core.Util")

local Search = {}

local MAX_RESULTS = 40
local ROW_HEIGHT = 44
local ROW_TEXT_X = 10
local TITLE_Y = 4
local TITLE_HEIGHT = 18
local META_Y = 22
local META_HEIGHT = 14
local META_SIZE = 11
local TITLE_SIZE = 13
local NO_RESULTS_SIZE = 12
local ROW_RADIUS = 8
local FLASH_RADIUS = 12
local FLASH_TRANSPARENCY = 0.8
local FLASH_DURATION = 0.45
local SCROLL_OFFSET = 8

local Controller = {}
Controller.__index = Controller

local function lowerOrEmpty(value)
	if type(value) == "string" then
		return string.lower(value)
	end
	return ""
end

function Controller:_CreateRow(index)
	local sidebar = self._sidebar
	local window = sidebar.Window
	local theme = window.Theme
	local lowPower = window.LowPower == true

	local title = New("TextLabel", {
		Name = "Title",
		Position = UDim2.new(0, ROW_TEXT_X, 0, TITLE_Y),
		Size = UDim2.new(1, -(ROW_TEXT_X * 2), 0, TITLE_HEIGHT),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Medium),
		TextSize = TITLE_SIZE,
		TextColor3 = theme.TextPrimary,
		TextTransparency = theme.TextPrimaryTransparency,
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})

	local meta = New("TextLabel", {
		Name = "Meta",
		Position = UDim2.new(0, ROW_TEXT_X, 0, META_Y),
		Size = UDim2.new(1, -(ROW_TEXT_X * 2), 0, META_HEIGHT),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
		TextSize = META_SIZE,
		TextColor3 = theme.TextSecondary,
		TextTransparency = theme.TextSecondaryTransparency,
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})

	local button = New("TextButton", {
		Name = "Result",
		Position = UDim2.new(0, 0, 0, (index - 1) * ROW_HEIGHT),
		Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
		BackgroundColor3 = theme.ControlColor,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Visible = false,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, ROW_RADIUS),
		}),
		title,
		meta,
	})

	local record = {
		Instance = button,
		Title = title,
		Meta = meta,
		Entry = nil,
		Connections = {},
	}

	local connections = record.Connections
	connections[#connections + 1] = button.MouseEnter:Connect(function()
		if self._destroyed or lowPower or not button.Visible then
			return
		end
		button.BackgroundColor3 = theme.ControlColor
		button.BackgroundTransparency = theme.ControlTransparency
	end)
	connections[#connections + 1] = button.MouseLeave:Connect(function()
		if self._destroyed or lowPower then
			return
		end
		button.BackgroundTransparency = 1
	end)
	connections[#connections + 1] = button.Activated:Connect(function()
		if self._destroyed then
			return
		end
		local entry = record.Entry
		if entry ~= nil then
			self:_Activate(entry)
		end
	end)

	button.Parent = sidebar.Results
	return record
end

function Controller:_GetRow(index)
	if index < 1 or index > MAX_RESULTS then
		return nil
	end
	local record = self._rows[index]
	if record ~= nil then
		return record
	end
	local sidebar = self._sidebar
	if self._destroyed or sidebar == nil or sidebar.Results == nil or sidebar.Results.Parent == nil then
		return nil
	end
	record = self:_CreateRow(index)
	self._rows[index] = record
	if index > self._rowCount then
		self._rowCount = index
	end
	return record
end

function Controller:_EnsureNoResults()
	if self._noResults ~= nil and self._noResults.Parent ~= nil then
		return self._noResults
	end
	local sidebar = self._sidebar
	if sidebar == nil or sidebar.Results == nil or sidebar.Results.Parent == nil then
		return nil
	end
	local window = sidebar.Window
	local theme = window.Theme
	local label = New("TextLabel", {
		Name = "NoResults",
		Position = UDim2.new(0, ROW_TEXT_X, 0, TITLE_Y),
		Size = UDim2.new(1, -(ROW_TEXT_X * 2), 0, 28),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
		TextSize = NO_RESULTS_SIZE,
		TextColor3 = theme.TextSecondary,
		TextTransparency = theme.TextSecondaryTransparency,
		Text = "No results",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		Visible = false,
	})
	label.Parent = sidebar.Results
	self._noResults = label
	return label
end

function Controller:_ClearRows()
	for index = 1, self._rowCount do
		local record = self._rows[index]
		if record ~= nil then
			record.Entry = nil
			record.Instance.Visible = false
			record.Instance.BackgroundTransparency = 1
		end
	end
end

function Controller:Refresh()
	if self._destroyed then
		return
	end
	local sidebar = self._sidebar
	if sidebar == nil then
		return
	end
	local window = sidebar.Window
	local searchBox = sidebar.SearchBox
	local tabList = sidebar.TabList
	local results = sidebar.Results
	if window == nil or searchBox == nil or tabList == nil or results == nil then
		return
	end
	if results.Parent == nil or searchBox.Parent == nil then
		return
	end

	local text = searchBox.Text
	if type(text) ~= "string" then
		text = ""
	end
	local query = string.lower(Util.trim(text))

	if query == "" then
		tabList.Visible = true
		results.Visible = false
		results.CanvasSize = UDim2.fromOffset(0, 0)
		results.CanvasPosition = Vector2.new(0, 0)
		self:_ClearRows()
		if self._noResults ~= nil then
			self._noResults.Visible = false
		end
		return
	end

	tabList.Visible = false
	results.Visible = true

	local matches = {}
	local entries = window.SearchEntries
	if type(entries) == "table" then
		for index = 1, #entries do
			if #matches >= MAX_RESULTS then
				break
			end
			local entry = entries[index]
			if type(entry) == "table" then
				local tab = entry.Tab
				local section = entry.Section
				if tab ~= nil
					and tab._destroyed ~= true
					and section ~= nil
					and section._destroyed ~= true
					and entry.Element ~= nil then
					local haystack = entry._searchText
					if haystack == nil then
						haystack = lowerOrEmpty(entry.Title)
							.. "\0" .. lowerOrEmpty(entry.Desc)
							.. "\0" .. lowerOrEmpty(tab.Title)
							.. "\0" .. lowerOrEmpty(section.Title)
						entry._searchText = haystack
					end
					if string.find(haystack, query, 1, true) ~= nil then
						matches[#matches + 1] = entry
					end
				end
			end
		end
	end

	local count = #matches
	for index = 1, count do
		local entry = matches[index]
		local record = self:_GetRow(index)
		if record ~= nil then
			local tabTitle = entry.Tab.Title
			local sectionTitle = entry.Section.Title
			if type(tabTitle) ~= "string" then
				tabTitle = ""
			end
			if type(sectionTitle) ~= "string" then
				sectionTitle = ""
			end
			record.Entry = entry
			record.Title.Text = entry.Title
			record.Meta.Text = tabTitle .. " · " .. sectionTitle
			record.Instance.BackgroundTransparency = 1
			record.Instance.Visible = true
		end
	end

	for index = count + 1, self._rowCount do
		local record = self._rows[index]
		if record ~= nil then
			record.Entry = nil
			record.Instance.Visible = false
			record.Instance.BackgroundTransparency = 1
		end
	end

	results.CanvasSize = UDim2.fromOffset(0, count * ROW_HEIGHT)
	results.CanvasPosition = Vector2.new(0, 0)
	if count == 0 then
		local label = self:_EnsureNoResults()
		if label ~= nil then
			label.Visible = true
		end
	elseif self._noResults ~= nil then
		self._noResults.Visible = false
	end
end

function Controller:Clear()
	if self._destroyed then
		return
	end
	local sidebar = self._sidebar
	if sidebar == nil then
		return
	end
	local searchBox = sidebar.SearchBox
	if searchBox ~= nil and searchBox.Parent ~= nil and searchBox.Text ~= "" then
		searchBox.Text = ""
		return
	end
	self:Refresh()
end

function Controller:_Flash(target, theme)
	if target == nil or target.Parent == nil then
		return
	end
	local zIndex = 1
	local okZ, currentZ = pcall(function()
		return target.ZIndex
	end)
	if okZ and type(currentZ) == "number" then
		zIndex = currentZ
	end

	local okFrame, flash = pcall(function()
		return New("Frame", {
			Name = "SearchFlash",
			Size = UDim2.new(1, 0, 1, 0),
			Position = UDim2.new(0, 0, 0, 0),
			BackgroundColor3 = theme.Accent,
			BackgroundTransparency = FLASH_TRANSPARENCY,
			BorderSizePixel = 0,
			Active = false,
			ZIndex = zIndex + 50,
			Parent = target,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, FLASH_RADIUS),
			}),
		})
	end)
	if not okFrame or flash == nil then
		return
	end

	local tweenService = game:GetService("TweenService")
	local okTween, tween = pcall(function()
		return tweenService:Create(
			flash,
			TweenInfo.new(FLASH_DURATION, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ BackgroundTransparency = 1 }
		)
	end)
	if not okTween or tween == nil then
		if flash.Parent ~= nil then
			flash:Destroy()
		end
		return
	end

	local record = {
		Tween = tween,
		Connection = nil,
	}
	self._flashes[flash] = record
	record.Connection = tween.Completed:Connect(function()
		if self._flashes[flash] ~= record then
			return
		end
		self._flashes[flash] = nil
		if record.Connection ~= nil then
			record.Connection:Disconnect()
			record.Connection = nil
		end
		record.Tween = nil
		if flash.Parent ~= nil then
			flash:Destroy()
		end
	end)
	tween:Play()
end

function Controller:_Reveal(entry)
	if self._destroyed or entry == nil then
		return
	end
	local sidebar = self._sidebar
	if sidebar == nil then
		return
	end
	local window = sidebar.Window
	if window == nil or window._destroyed then
		return
	end
	local tab = entry.Tab
	local element = entry.Element
	if tab == nil or tab._destroyed == true or element == nil then
		return
	end
	local scroller = tab.Scroller
	local target = element.Instance
	if target == nil or target.Parent == nil then
		return
	end

	if scroller ~= nil and scroller.Parent ~= nil then
		local okScroll = pcall(function()
			local y = target.AbsolutePosition.Y - scroller.AbsolutePosition.Y + scroller.CanvasPosition.Y - SCROLL_OFFSET
			local maxY = math.max(0, scroller.AbsoluteCanvasSize.Y - scroller.AbsoluteSize.Y)
			scroller.CanvasPosition = Vector2.new(0, Util.clamp(y, 0, maxY))
		end)
		if not okScroll then
			return
		end
	end

	if window.LowPower then
		return
	end
	self:_Flash(target, window.Theme or sidebar._theme)
end

function Controller:_Activate(entry)
	local sidebar = self._sidebar
	if self._destroyed or sidebar == nil or entry == nil then
		return
	end
	local searchBox = sidebar.SearchBox
	if searchBox ~= nil and searchBox.Parent ~= nil then
		if searchBox.Text == "" then
			self:Refresh()
		else
			searchBox.Text = ""
		end
	else
		self:Refresh()
	end

	local tab = entry.Tab
	if tab ~= nil and tab._destroyed ~= true and type(tab.Select) == "function" then
		Util.safeCall(tab.Select, tab)
	end
	local section = entry.Section
	if section ~= nil and section._destroyed ~= true and type(section.SetOpen) == "function" then
		Util.safeCall(section.SetOpen, section, true)
	end

	task.defer(function()
		if self._destroyed then
			return
		end
		self:_Reveal(entry)
	end)
end

function Controller:Destroy()
	if self._destroyed then
		return
	end
	self._destroyed = true

	if self._textConnection ~= nil then
		self._textConnection:Disconnect()
		self._textConnection = nil
	end
	if self._escConnection ~= nil then
		self._escConnection:Disconnect()
		self._escConnection = nil
	end

	local flashes = {}
	for flash, record in pairs(self._flashes) do
		flashes[#flashes + 1] = { Flash = flash, Record = record }
	end
	table.clear(self._flashes)
	for index = 1, #flashes do
		local item = flashes[index]
		local record = item.Record
		if record.Connection ~= nil then
			record.Connection:Disconnect()
			record.Connection = nil
		end
		if record.Tween ~= nil then
			pcall(function()
				record.Tween:Cancel()
			end)
			record.Tween = nil
		end
		if item.Flash ~= nil then
			pcall(function()
				item.Flash:Destroy()
			end)
		end
	end

	for index = 1, self._rowCount do
		local record = self._rows[index]
		if record ~= nil then
			record.Entry = nil
			local connections = record.Connections
			for connectionIndex = 1, #connections do
				connections[connectionIndex]:Disconnect()
			end
			table.clear(connections)
			if record.Instance ~= nil and record.Instance.Parent ~= nil then
				record.Instance:Destroy()
			end
			self._rows[index] = nil
		end
	end
	self._rowCount = 0

	if self._noResults ~= nil then
		if self._noResults.Parent ~= nil then
			self._noResults:Destroy()
		end
		self._noResults = nil
	end

	local sidebar = self._sidebar
	if sidebar ~= nil then
		if sidebar.TabList ~= nil and sidebar.TabList.Parent ~= nil then
			sidebar.TabList.Visible = true
		end
		if sidebar.Results ~= nil and sidebar.Results.Parent ~= nil then
			sidebar.Results.Visible = false
		end
	end
	self._sidebar = nil
end

function Search.attach(sidebar)
	if type(sidebar) ~= "table" then
		return nil
	end
	local controller = setmetatable({
		_sidebar = sidebar,
		_destroyed = false,
		_rows = {},
		_rowCount = 0,
		_noResults = nil,
		_flashes = {},
		_textConnection = nil,
		_escConnection = nil,
	}, Controller)

	local searchBox = sidebar.SearchBox
	if searchBox ~= nil then
		controller._textConnection = searchBox:GetPropertyChangedSignal("Text"):Connect(function()
			if not controller._destroyed then
				controller:Refresh()
			end
		end)
	end

	local uis = game:GetService("UserInputService")
	controller._escConnection = uis.InputBegan:Connect(function(input, gameProcessed)
		if controller._destroyed or input == nil then
			return
		end
		if input.KeyCode ~= Enum.KeyCode.Escape then
			return
		end
		local box = sidebar.SearchBox
		if box == nil or box.Parent == nil then
			return
		end
		if uis:GetFocusedTextBox() == box then
			controller:Clear()
		end
	end)

	controller:Refresh()
	return controller
end

return Search
