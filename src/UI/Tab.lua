-- Tab: sidebar tab button, scrolling page content and search-entry cleanup.
local New = require("Core.New")
local Icons = require("Core.Icons")
local Util = require("Core.Util")
local Section = require("UI.Section")

local Tab = {}

local BUTTON_HEIGHT = 36
local ICON_SIZE = 16
local ICON_X = 10
local TITLE_X_ICON = 34
local TITLE_X_PLAIN = 12
local TITLE_RIGHT = 10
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
	local iconSource = config.Icon
	local iconId = nil
	if iconSource ~= nil then
		iconId = Icons.resolve(iconSource)
	end

	local index = #window.Tabs + 1
	local destroyed = false
	local connections = {}

	local iconLabel = nil
	if iconId ~= nil then
		iconLabel = New("ImageLabel", {
			Name = "Icon",
			Size = UDim2.fromOffset(ICON_SIZE, ICON_SIZE),
			Position = UDim2.new(0, ICON_X, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Image = iconId,
			ImageColor3 = theme.TextSecondary,
			ImageTransparency = theme.TextSecondaryTransparency,
			ScaleType = Enum.ScaleType.Fit,
		})
	end

	local titleX = TITLE_X_PLAIN
	if iconLabel ~= nil then
		titleX = TITLE_X_ICON
	end

	local titleLabel = New("TextLabel", {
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

	local buttonChildren = {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusControl),
		}),
		New("UIStroke", {
			Color = theme.ControlStrokeColor,
			Transparency = theme.ControlStrokeTransparency,
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
	}
	if iconLabel ~= nil then
		buttonChildren[#buttonChildren + 1] = iconLabel
	end
	buttonChildren[#buttonChildren + 1] = titleLabel

	local button = New("TextButton", {
		Name = "Button",
		Size = UDim2.new(1, 0, 0, BUTTON_HEIGHT),
		BackgroundColor3 = theme.ControlColor,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = index,
	}, buttonChildren)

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

	local handle = {
		Window = window,
		Title = title,
		Icon = iconSource,
		IconId = iconId,
		Index = index,
		LayoutOrder = index,
		Button = button,
		Label = titleLabel,
		IconLabel = iconLabel,
		Scroller = scroller,
		Content = content,
		Active = false,
		Sections = {},
		_nextOrder = 0,
		_destroyed = false,
	}

	local lowPower = window.LowPower == true

	table.insert(connections, button.MouseEnter:Connect(function()
		if destroyed or lowPower or handle.Active then
			return
		end
		button.BackgroundColor3 = theme.ControlColor
		button.BackgroundTransparency = theme.ControlTransparency
	end))

	table.insert(connections, button.MouseLeave:Connect(function()
		if destroyed or lowPower or handle.Active then
			return
		end
		button.BackgroundTransparency = 1
	end))

	local function activate()
		if destroyed then
			return
		end
		window:SelectTab(handle)
	end

	table.insert(connections, button.Activated:Connect(activate))
	local focusItem = window:_AddFocus(button, activate)

	function handle:Select()
		if destroyed then
			return nil
		end
		return self.Window:SelectTab(self)
	end

	function handle:Section(sectionConfig)
		if destroyed then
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

	function handle:Destroy()
		if destroyed then
			return
		end
		destroyed = true
		handle._destroyed = true

		for index = 1, #connections do
			connections[index]:Disconnect()
		end
		table.clear(connections)
		window:_RemoveFocus(focusItem)

		local windowRef = handle.Window
		if windowRef ~= nil then
			local entries = windowRef.SearchEntries
			if entries ~= nil then
				for entryIndex = #entries, 1, -1 do
					local entry = entries[entryIndex]
					if entry ~= nil and entry.Tab == handle then
						windowRef:_RemoveSearchEntry(entry)
					end
				end
			end

			local tabs = windowRef.Tabs
			if tabs ~= nil then
				local position = table.find(tabs, handle)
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

			local sidebar = windowRef.Sidebar
			if sidebar ~= nil and sidebar.Tabs ~= nil then
				local sidebarPosition = table.find(sidebar.Tabs, handle)
				if sidebarPosition ~= nil then
					table.remove(sidebar.Tabs, sidebarPosition)
				end
			end

			if windowRef.SelectedTab == handle then
				-- Select a remaining tab before destroying this tab's sections/scroller
				-- so window state never points at the tab being destroyed.
				local nextTab = windowRef.Tabs and windowRef.Tabs[1] or nil
				if nextTab ~= nil and nextTab ~= handle and type(windowRef.SelectTab) == "function" then
					windowRef:SelectTab(nextTab)
					if windowRef.SelectedTab == handle then
						windowRef.SelectedTab = nil
						if sidebar ~= nil and sidebar._destroyed ~= true and type(sidebar.SetActive) == "function" then
							sidebar:SetActive(nil)
						end
					end
				else
					windowRef.SelectedTab = nil
					if sidebar ~= nil and sidebar._destroyed ~= true and type(sidebar.SetActive) == "function" then
						sidebar:SetActive(nil)
					end
				end
			end
		end

		local sections = handle.Sections
		if sections ~= nil then
			for sectionIndex = #sections, 1, -1 do
				local section = sections[sectionIndex]
				if section ~= nil and type(section.Destroy) == "function" then
					Util.safeCall(section.Destroy, section)
				end
			end
			table.clear(sections)
		end

		if handle.Button ~= nil then
			handle.Button:Destroy()
		end
		if handle.Scroller ~= nil then
			handle.Scroller:Destroy()
		end
	end

	return handle
end

return Tab
