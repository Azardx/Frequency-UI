-- Tab: sidebar tab button, scrolling page content and search-entry cleanup.
local New = require("Core.New")
local Icons = require("Core.Icons")
local Util = require("Core.Util")
local Section = require("UI.Section")

local Tab = {}

local BUTTON_HEIGHT = 40
local ICON_SIZE = 16
local ICON_X = 12
local TITLE_X_ICON = 34
local TITLE_X_PLAIN = 14
local TITLE_RIGHT = 44
local SPECTRUM_WIDTH = 14
local SPECTRUM_HEIGHT = 12
local SPECTRUM_RIGHT = 12
local SPECTRUM_BARS = { 5, 10, 7, 12 }
local SCROLLBAR_THICKNESS = 4
local SCROLLER_BOTTOM = 16

function Tab.new(window, config)
	if type(config) ~= "table" then
		config = {}
	end
	local theme = window.Theme
	local title = config.Title
	if title == nil then
		title = ""
	end
	title = tostring(title)
	local iconSrc = config.Icon
	local id = nil
	if iconSrc ~= nil then
		id = Icons.resolve(iconSrc)
	end

	local index = #window.Tabs + 1
	local dead = false
	local conns = {}

	local icon = nil
	if id ~= nil then
		icon = New("ImageLabel", {
			Name = "Icon",
			Size = UDim2.fromOffset(ICON_SIZE, ICON_SIZE),
			Position = UDim2.new(0, ICON_X, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Image = id,
			ImageColor3 = theme.TextSecondary,
			ImageTransparency = theme.TextSecondaryTransparency,
			ScaleType = Enum.ScaleType.Fit,
		})
	end

	local titleX = TITLE_X_PLAIN
	if icon ~= nil then
		titleX = TITLE_X_ICON
	end

	local lbl = New("TextLabel", {
		Name = "Title",
		Position = UDim2.new(0, titleX, 0, 0),
		Size = UDim2.new(1, -(titleX + TITLE_RIGHT), 1, 0),
		BackgroundTransparency = 1,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Medium),
		TextSize = theme.TextLabel,
		TextColor3 = theme.TextSecondary,
		TextTransparency = theme.TextSecondaryTransparency,
		Text = title,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})

	local sBars = {}
	for barIndex = 1, #SPECTRUM_BARS do
		sBars[barIndex] = New("Frame", {
			Size = UDim2.fromOffset(2, SPECTRUM_BARS[barIndex]),
			Position = UDim2.new(0, (barIndex - 1) * 4, 1, 0),
			AnchorPoint = Vector2.new(0, 1),
			BackgroundColor3 = theme.Accent,
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
		})
	end
	local spec = New("Frame", {
		Size = UDim2.fromOffset(SPECTRUM_WIDTH, SPECTRUM_HEIGHT),
		Position = UDim2.new(1, -SPECTRUM_RIGHT, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
	}, sBars)

	local indexLabel = New("TextLabel", {
		Position = UDim2.new(1, -10, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		Size = UDim2.fromOffset(22, 16),
		BackgroundColor3 = theme.ControlColor,
		BackgroundTransparency = theme.ControlTransparency,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Medium),
		TextSize = 10,
		TextColor3 = theme.TextSecondary,
		TextTransparency = theme.TextSecondaryTransparency,
		Text = string.format("%02d", index),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusPill),
		}),
	})

	local kids = {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusRow),
		}),
	}
	if icon ~= nil then
		kids[#kids + 1] = icon
	end
	kids[#kids + 1] = lbl
	kids[#kids + 1] = indexLabel
	kids[#kids + 1] = spec

	local button = New("TextButton", {
		Name = "Button",
		Size = UDim2.new(1, 0, 0, BUTTON_HEIGHT),
		BackgroundColor3 = theme.Accent,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = index,
	}, kids)

	-- ScrollingFrame UIPadding shifts children but does not shrink scale-sized
	-- child width, so inset Content explicitly on both horizontal sides.
	local content = New("Frame", {
		Name = "Content",
		Position = UDim2.new(0, theme.ContentPadding, 0, 0),
		Size = UDim2.new(1, -(theme.ContentPadding * 2), 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, {
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, theme.ElementGap),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	local scroller = New("ScrollingFrame", {
		Name = "Scroller",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = SCROLLBAR_THICKNESS,
		ScrollBarImageColor3 = theme.TextSecondary,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Visible = false,
		Parent = window.ContentArea,
	}, {
		New("UIPadding", {
			PaddingTop = UDim.new(0, theme.ContentPadding),
			PaddingBottom = UDim.new(0, SCROLLER_BOTTOM),
		}),
		content,
	})

	local subtitle = config.Subtitle
	if subtitle ~= nil then
		subtitle = tostring(subtitle)
	end
	local headerH = subtitle ~= nil and 42 or 26
	local headerKids = {
		New("TextLabel", {
			Name = "PageTitle",
			Position = UDim2.new(0, 0, 0, 0),
			Size = UDim2.new(1, 0, 0, 26),
			BackgroundTransparency = 1,
			FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Bold),
			TextSize = theme.TextTitle + 2,
			TextColor3 = theme.TextPrimary,
			TextTransparency = theme.TextPrimaryTransparency,
			Text = title,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}),
	}
	if subtitle ~= nil then
		headerKids[2] = New("TextLabel", {
			Name = "Subtitle",
			Position = UDim2.new(0, 0, 0, 26),
			Size = UDim2.new(1, 0, 0, 16),
			BackgroundTransparency = 1,
			FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
			TextSize = theme.TextSmall,
			TextColor3 = theme.TextSecondary,
			TextTransparency = theme.TextSecondaryTransparency,
			Text = subtitle,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
	end
	local pageHeader = New("Frame", {
		Name = "PageHeader",
		Size = UDim2.new(1, 0, 0, headerH),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = -1,
		Parent = content,
	}, headerKids)

	local h = {
		Window = window,
		Title = title,
		Subtitle = subtitle,
		PageHeader = pageHeader,
		Icon = iconSrc,
		IconId = id,
		Index = index,
		LayoutOrder = index,
		Button = button,
		Label = lbl,
		IconLabel = icon,
		Spectrum = spec,
		IndexLabel = indexLabel,
		Scroller = scroller,
		Content = content,
		Active = false,
		Sections = {},
		_nextOrder = 0,
		_destroyed = false,
	}

	local low = window.LowPower == true

	table.insert(conns, button.MouseEnter:Connect(function()
		if dead or low or h.Active then
			return
		end
		button.BackgroundColor3 = theme.Accent
		button.BackgroundTransparency = theme.RowHoverTransparency
	end))

	table.insert(conns, button.MouseLeave:Connect(function()
		if dead or low or h.Active then
			return
		end
		button.BackgroundTransparency = 1
	end))

	local function activate()
		if dead then
			return
		end
		window:SelectTab(h)
	end

	table.insert(conns, button.Activated:Connect(activate))
	local fi = window:_AddFocus(button, activate)

	function h:Select()
		if dead then
			return nil
		end
		return self.Window:SelectTab(self)
	end

	function h:Section(sectionConfig)
		if dead then
			return nil
		end
		local section = Section.new(self.Window._Ctx, self, sectionConfig or {})
		local order = self._nextOrder
		self._nextOrder = order + 1
		section.LayoutOrder = order
		section.Instance.LayoutOrder = order
		section.Instance.Parent = self.Content
		self.Sections[#self.Sections + 1] = section
		return section
	end

	function h:Destroy()
		if dead then
			return
		end
		dead = true
		h._destroyed = true

		for index = 1, #conns do
			conns[index]:Disconnect()
		end
		table.clear(conns)
		window:_RemoveFocus(fi)

		local wr = h.Window
		if wr ~= nil then
			local entries = wr.SearchEntries
			if entries ~= nil then
				for entryIndex = #entries, 1, -1 do
					local entry = entries[entryIndex]
					if entry ~= nil and entry.Tab == h then
						wr:_RemoveSearchEntry(entry)
					end
				end
			end

			local tabs = wr.Tabs
			if tabs ~= nil then
				local position = table.find(tabs, h)
				if position ~= nil then
					table.remove(tabs, position)
					for tabIndex = position, #tabs do
						local tab = tabs[tabIndex]
						if tab ~= nil then
							tab.Index = tabIndex
							tab.LayoutOrder = tabIndex
							if tab.Button ~= nil then
								tab.Button.LayoutOrder = tabIndex
							end
						end
					end
				end
			end

			local sidebar = wr.Sidebar
			if sidebar ~= nil and sidebar.Tabs ~= nil then
				local sidebarPosition = table.find(sidebar.Tabs, h)
				if sidebarPosition ~= nil then
					table.remove(sidebar.Tabs, sidebarPosition)
				end
			end

			if wr.SelectedTab == h then
				-- Select a remaining tab before destroying this tab's sections/scroller
				-- so window state never points at the tab being dead.
				local nextTab = wr.Tabs and wr.Tabs[1] or nil
				if nextTab ~= nil and nextTab ~= h and type(wr.SelectTab) == "function" then
					wr:SelectTab(nextTab)
					if wr.SelectedTab == h then
						wr.SelectedTab = nil
						if sidebar ~= nil and sidebar._destroyed ~= true and type(sidebar.SetActive) == "function" then
							sidebar:SetActive(nil)
						end
					end
				else
					wr.SelectedTab = nil
					if sidebar ~= nil and sidebar._destroyed ~= true and type(sidebar.SetActive) == "function" then
						sidebar:SetActive(nil)
					end
				end
			end
		end

		local sections = h.Sections
		if sections ~= nil then
			for sectionIndex = #sections, 1, -1 do
				local section = sections[sectionIndex]
				if section ~= nil and type(section.Destroy) == "function" then
					Util.safeCall(section.Destroy, section)
				end
			end
			table.clear(sections)
		end

		if h.Button ~= nil then
			h.Button:Destroy()
		end
		if h.Scroller ~= nil then
			h.Scroller:Destroy()
		end
	end

	return h
end

return Tab
