-- Sidebar: search field, tab list and search results container.
local New = require("Core.New")
local Icons = require("Core.Icons")
local Search = require("UI.Search")

local Sidebar = {}
Sidebar.__index = Sidebar

local MARGIN = 8
local SEARCH_HEIGHT = 34
local SEARCH_ICON_SIZE = 14
local SEARCH_ICON_X = 10
local SEARCH_TEXT_X = 30
local SEARCH_TEXT_RIGHT = 8
local DECK_HEADER_TOP = 52
local DECK_HEADER_HEIGHT = 14
local TAB_LIST_TOP = 74
local TAB_LIST_GAP = 4

function Sidebar.new(window)
	local theme = window.Theme

	local sIcon = New("ImageLabel", {
		Name = "Icon",
		Size = UDim2.fromOffset(SEARCH_ICON_SIZE, SEARCH_ICON_SIZE),
		Position = UDim2.new(0, SEARCH_ICON_X, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Image = Icons.resolve("search") or "",
		ImageColor3 = theme.TextSecondary,
		ImageTransparency = theme.TextSecondaryTransparency,
		ScaleType = Enum.ScaleType.Fit,
	})

	local sBox = New("TextBox", {
		Name = "SearchBox",
		Position = UDim2.new(0, SEARCH_TEXT_X, 0, 0),
		Size = UDim2.new(1, -(SEARCH_TEXT_X + SEARCH_TEXT_RIGHT), 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClearTextOnFocus = false,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
		TextSize = theme.TextBody,
		TextColor3 = theme.TextPrimary,
		TextTransparency = theme.TextPrimaryTransparency,
		PlaceholderText = "Search…",
		PlaceholderColor3 = theme.TextPlaceholder,
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
	})

	local sField = New("Frame", {
		Name = "Search",
		Position = UDim2.new(0, MARGIN, 0, MARGIN),
		Size = UDim2.new(1, -(MARGIN * 2), 0, SEARCH_HEIGHT),
		BackgroundColor3 = theme.ControlColor,
		BackgroundTransparency = theme.ControlTransparency,
		BorderSizePixel = 0,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusControl),
		}),
		New("UIStroke", {
			Color = theme.ControlStrokeColor,
			Transparency = theme.ControlStrokeTransparency,
			Thickness = 1,
		}),
		sIcon,
		sBox,
	})

	local wBars = {}
	local wHeights = { 22, 48, 32, 64, 38, 52 }
	for barIndex = 1, 6 do
		wBars[barIndex] = New("Frame", {
			Size = UDim2.fromOffset(9, wHeights[barIndex]),
			Position = UDim2.new(0.5, -44 + (barIndex - 1) * 16, 1, -18 - wHeights[barIndex]),
			BackgroundColor3 = barIndex % 2 == 0 and theme.GlowColor or theme.Accent,
			BackgroundTransparency = 0.82,
			BorderSizePixel = 0,
		})
	end
	local watermark = New("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, 96),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, wBars)

	local mBars = {}
	local mHeights = { 3, 6, 4, 8 }
	for barIndex = 1, #mHeights do
		mBars[barIndex] = New("Frame", {
			Size = UDim2.fromOffset(2, mHeights[barIndex]),
			Position = UDim2.new(0, (barIndex - 1) * 3, 1, 0),
			AnchorPoint = Vector2.new(0, 1),
			BackgroundColor3 = theme.Accent,
			BackgroundTransparency = 0.1,
			BorderSizePixel = 0,
		})
	end
	local deck = New("Frame", {
		Name = "DeckHeader",
		Position = UDim2.new(0, MARGIN, 0, DECK_HEADER_TOP),
		Size = UDim2.new(1, -(MARGIN * 2), 0, DECK_HEADER_HEIGHT),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, {
		New("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 4, 0.5, 0),
			Size = UDim2.fromOffset(11, 10),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
		}, mBars),
		New("TextLabel", {
			Position = UDim2.new(0, 20, 0, 0),
			Size = UDim2.new(0, 60, 1, 0),
			BackgroundTransparency = 1,
			FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Medium),
			TextSize = 10,
			TextColor3 = theme.Accent,
			TextTransparency = 0.25,
			Text = "CHANNELS",
			TextXAlignment = Enum.TextXAlignment.Left,
		}),
		New("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 86, 0.5, 0),
			Size = UDim2.new(1, -90, 0, 1),
			BackgroundColor3 = theme.DividerColor,
			BackgroundTransparency = theme.DividerTransparency,
			BorderSizePixel = 0,
		}),
	})

	local size = UDim2.new(1, -(MARGIN * 2), 1, -(TAB_LIST_TOP + MARGIN))
	local pos = UDim2.new(0, MARGIN, 0, TAB_LIST_TOP)

	local tabList = New("Frame", {
		Name = "TabList",
		Position = pos,
		Size = size,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, {
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, TAB_LIST_GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	local results = New("ScrollingFrame", {
		Name = "Results",
		Position = pos,
		Size = size,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = theme.TextSecondary,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		Active = true,
	})

	local instance = New("Frame", {
		Name = "Sidebar",
		Position = UDim2.new(0, 0, 0, 0),
		Size = UDim2.new(0, theme.SidebarWidth, 1, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = theme.SidebarTransparency,
		BorderSizePixel = 0,
		ZIndex = 1,
		Parent = window.Body,
	}, {
		New("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, theme.SidebarColor:Lerp(theme.Accent, 0.2)),
				ColorSequenceKeypoint.new(1, theme.SidebarColor),
			}),
		}),
		New("Frame", {
			Name = "LiveEdge",
			Size = UDim2.new(1, 0, 0, 2),
			BackgroundColor3 = theme.Accent,
			BackgroundTransparency = 0.5,
			BorderSizePixel = 0,
			ZIndex = 2,
		}),
		New("Frame", {
			Name = "Divider",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 0, 0, 0),
			Size = UDim2.new(0, 1, 1, 0),
			BackgroundColor3 = theme.DividerColor,
			BackgroundTransparency = theme.DividerTransparency,
			BorderSizePixel = 0,
			ZIndex = 2,
		}),
		watermark,
		sField,
		deck,
		tabList,
		results,
	})

	local sidebar = setmetatable({
		Instance = instance,
		Window = window,
		SearchContainer = sField,
		SearchBox = sBox,
		SearchIcon = sIcon,
		DeckHeader = deck,
		TabList = tabList,
		Results = results,
		Tabs = {},
		_theme = theme,
		_destroyed = false,
	}, Sidebar)
	sidebar._search = Search.attach(sidebar)
	return sidebar
end

function Sidebar:AddTab(tab)
	if self._destroyed or tab == nil or tab.Button == nil then
		return
	end
	if not table.find(self.Tabs, tab) then
		self.Tabs[#self.Tabs + 1] = tab
	end
	local button = tab.Button
	local order = tab.LayoutOrder or tab.Index or #self.Tabs
	button.LayoutOrder = order
	button.Parent = self.TabList
end

function Sidebar:SetActive(activeTab)
	if self._destroyed then
		return
	end
	local theme = self._theme
	for index = 1, #self.Tabs do
		local tab = self.Tabs[index]
		local active = tab == activeTab
		tab.Active = active

		local button = tab.Button
		if button ~= nil and button.Parent ~= nil then
			button.BackgroundColor3 = theme.Accent
			button.BackgroundTransparency = active and 0.84 or 1
		end

		local stroke = tab.Stroke
		if stroke ~= nil then
			stroke.Color = active and theme.Accent or theme.ControlStrokeColor
			stroke.Transparency = active and 0.6 or 1
		end

		local signal = tab.Signal
		if signal ~= nil then
			signal.BackgroundColor3 = theme.Accent
			signal.BackgroundTransparency = active and 0 or 1
		end

		local spectrum = tab.Spectrum
		if spectrum ~= nil then
			spectrum.Visible = active
		end

		local indexLabel = tab.IndexLabel
		if indexLabel ~= nil then
			indexLabel.Visible = not active
		end

		local label = tab.Label
		if label ~= nil and label.Parent ~= nil then
			label.TextColor3 = active and theme.TextPrimary or theme.TextSecondary
			label.TextTransparency = active and 0 or theme.TextSecondaryTransparency
		end

		local icon = tab.IconLabel
		if icon ~= nil and icon.Parent ~= nil then
			icon.ImageColor3 = active and theme.Accent or theme.TextSecondary
			icon.ImageTransparency = active and 0 or theme.TextSecondaryTransparency
		end
	end
end

function Sidebar:Destroy()
	if self._destroyed then
		return
	end
	self._destroyed = true
	if self._search ~= nil then
		self._search:Destroy()
		self._search = nil
	end
	table.clear(self.Tabs)
	if self.Instance ~= nil then
		self.Instance:Destroy()
	end
end

return Sidebar
