-- CommandPalette: lazy cross-tab command/search overlay (Ctrl+K).
local New = require("Core.New")
local Util = require("Core.Util")
local Locale = require("Core.Locale")
local Layer = require("Overlays.Layer")

local CommandPalette = {}
CommandPalette.__index = CommandPalette

local MAX_ITEMS = 40
local ROW_HEIGHT = 38
local PANEL_WIDTH = 560
local PANEL_HEIGHT = 380
local LIST_TOP = 58

local function lower(value)
	return type(value) == "string" and string.lower(value) or ""
end

function CommandPalette.new(window)
	return setmetatable({
		Window = window,
		_open = false,
		_ui = nil,
		_items = {},
		_rows = {},
		_selected = 1,
		_keyConn = nil,
		_connections = {},
		_destroyed = false,
	}, CommandPalette)
end

function CommandPalette:_Track(connection)
	if connection ~= nil then
		self._connections[#self._connections + 1] = connection
	end
	return connection
end

function CommandPalette:_Collect(query)
	local window = self.Window
	local theme = window.Theme
	local out = {}
	local needle = lower(Util.trim(query))
	local commandsLabel = Locale.t("paletteCommands", "Commands")
	local tabsLabel = Locale.t("paletteTabs", "Tabs")
	local componentsLabel = Locale.t("paletteComponents", "Components")
	local function add(title, meta, run)
		if type(title) ~= "string" or title == "" then
			return
		end
		local hay = lower(title) .. "\0" .. lower(meta)
		if needle == "" or string.find(hay, needle, 1, true) ~= nil then
			if #out < MAX_ITEMS then
				out[#out + 1] = { Title = title, Meta = meta, Run = run }
			end
		end
	end
	local commands = window.Commands
	if type(commands) == "table" then
		for index = 1, #commands do
			local command = commands[index]
			if type(command) == "table" and type(command.Run) == "function" then
				local meta = commandsLabel
				if type(command.Desc) == "string" and command.Desc ~= "" then
					meta = meta .. " · " .. command.Desc
				end
				add(command.Title, meta, command.Run)
			end
		end
	end
	local tabs = window.Tabs
	for index = 1, #tabs do
		local tab = tabs[index]
		if tab ~= nil and tab._destroyed ~= true then
			local target = tab
			add(tab.Title, tabsLabel, function()
				window:SelectTab(target)
			end)
		end
	end
	local entries = window.SearchEntries
	for index = 1, #entries do
		local entry = entries[index]
		if type(entry) == "table" and entry.Tab ~= nil and entry.Section ~= nil then
			local target = entry
			local meta = componentsLabel
			local tabTitle = type(target.Tab.Title) == "string" and target.Tab.Title or ""
			local sectionTitle = type(target.Section.Title) == "string" and target.Section.Title or ""
			if tabTitle ~= "" then
				meta = tabTitle .. " · " .. sectionTitle
			end
			add(target.Title, meta, function()
				window:SelectTab(target.Tab)
				target.Section:SetOpen(true)
				local sidebar = window.Sidebar
				if sidebar ~= nil and sidebar._search ~= nil and type(sidebar._search._Reveal) == "function" then
					Util.safeCall(sidebar._search._Reveal, sidebar._search, target)
				end
			end)
		end
	end
	local configs = window:ListConfigs()
	for index = 1, #configs do
		local name = configs[index]
		add(Locale.t("paletteLoadConfig", "Load config") .. ": " .. name, "Config", function()
			window:LoadConfig(name)
		end)
	end
	if #out == 0 then
		out[1] = { Title = Locale.t("paletteEmpty", "Nothing matches"), Meta = "", Run = nil }
	end
	return out
end

function CommandPalette:_Row(index)
	local row = self._rows[index]
	if row ~= nil then
		return row
	end
	local theme = self.Window.Theme
	if self._rowsFrame == nil or self._rowsFrame.Parent == nil then
		return nil
	end
	local title = New("TextLabel", {
		Name = "Title",
		Position = UDim2.new(0, 12, 0, 0),
		Size = UDim2.new(1, -130, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Medium),
		TextSize = 13,
		TextColor3 = theme.TextPrimary,
		TextTransparency = theme.TextPrimaryTransparency,
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 3,
	})
	local meta = New("TextLabel", {
		Name = "Meta",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.new(0, 180, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
		TextSize = 11,
		TextColor3 = theme.TextSecondary,
		TextTransparency = theme.TextSecondaryTransparency,
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 3,
	})
	local button = New("TextButton", {
		Name = "Item" .. index,
		Position = UDim2.new(0, 0, 0, (index - 1) * ROW_HEIGHT),
		Size = UDim2.new(1, 0, 0, ROW_HEIGHT - 2),
		BackgroundColor3 = theme.Accent,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 2,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, 8),
		}),
		title,
		meta,
	})
	row = { Button = button, Title = title, Meta = meta, Item = nil }
	button.Parent = self._rowsFrame
	self._rows[index] = row
	self:_Track(button.Activated:Connect(function()
		if self._selected == index then
			self:_Activate()
		else
			self._selected = index
			self:_ApplySelection()
			self:_Activate()
		end
	end))
	self:_Track(button.MouseEnter:Connect(function()
		if self._destroyed or not self._open then
			return
		end
		local current = self._items[index]
		if current ~= nil and current.Run ~= nil then
			self._selected = index
			self:_ApplySelection()
		end
	end))
	return row
end

function CommandPalette:_ApplySelection()
	for index = 1, self._rowCount or 0 do
		local row = self._rows[index]
		if row ~= nil then
			local active = index == self._selected and row.Item ~= nil and row.Item.Run ~= nil
			row.Button.BackgroundTransparency = active and 0.84 or 1
		end
	end
	local row = self._rows[self._selected]
	local frame = self._rowsFrame
	if frame ~= nil and row ~= nil then
		local top = (self._selected - 1) * ROW_HEIGHT
		local view = frame.AbsoluteSize.Y
		local canvas = frame.CanvasPosition.Y
		if top < canvas then
			frame.CanvasPosition = Vector2.new(0, top)
		elseif view > 0 and top + ROW_HEIGHT > canvas + view then
			frame.CanvasPosition = Vector2.new(0, top + ROW_HEIGHT - view)
		end
	end
end

function CommandPalette:_Refresh()
	if self._destroyed or not self._open then
		return
	end
	local query = self._search ~= nil and self._search.Text or ""
	self._items = self:_Collect(query)
	local count = #self._items
	for index = 1, count do
		local row = self:_Row(index)
		if row ~= nil then
			local item = self._items[index]
			row.Item = item
			row.Title.Text = item.Title
			row.Meta.Text = item.Meta
			row.Button.BackgroundTransparency = 1
			row.Button.Visible = true
		end
	end
	for index = count + 1, self._rowCount or 0 do
		local row = self._rows[index]
		if row ~= nil then
			row.Item = nil
			row.Button.Visible = false
		end
	end
	if count > (self._rowCount or 0) then
		self._rowCount = count
	end
	if self._rowsFrame ~= nil then
		self._rowsFrame.CanvasSize = UDim2.fromOffset(0, count * ROW_HEIGHT)
		self._rowsFrame.CanvasPosition = Vector2.new(0, 0)
	end
	self._selected = 1
	self:_ApplySelection()
end

function CommandPalette:_Move(direction)
	local count = #self._items
	if count == 0 then
		return
	end
	local index = self._selected
	for attempt = 1, count do
		index = ((index - 1 + direction) % count) + 1
		local item = self._items[index]
		if item ~= nil and item.Run ~= nil then
			self._selected = index
			break
		end
	end
	self:_ApplySelection()
end

function CommandPalette:_Activate()
	local item = self._items[self._selected]
	if item == nil or type(item.Run) ~= "function" then
		return
	end
	self:Close()
	Util.safeCall(item.Run)
end

function CommandPalette:_Build()
	local window = self.Window
	local theme = window.Theme
	local gui = Layer.get()
	self._connections = {}
	local scrim = New("TextButton", {
		Name = "PaletteScrim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = theme.ScrimColor,
		BackgroundTransparency = theme.ScrimTransparency + 0.15,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 1,
		Parent = gui,
	})
	self:_Track(scrim.Activated:Connect(function()
		self:Close()
	end))

	local search = New("TextBox", {
		Name = "Search",
		Position = UDim2.new(0, 16, 0, 12),
		Size = UDim2.new(1, -32, 0, 34),
		BackgroundColor3 = theme.ControlColor,
		BackgroundTransparency = theme.ControlTransparency,
		BorderSizePixel = 0,
		ClearTextOnFocus = false,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
		TextSize = theme.TextBody,
		TextColor3 = theme.TextPrimary,
		TextTransparency = theme.TextPrimaryTransparency,
		PlaceholderText = Locale.t("palettePlaceholder", "Type a command or search…"),
		PlaceholderColor3 = theme.TextPlaceholder,
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 4,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusPill),
		}),
		New("UIStroke", {
			Color = theme.ControlStrokeColor,
			Transparency = theme.ControlStrokeTransparency,
			Thickness = 1,
		}),
		New("UIPadding", {
			PaddingLeft = UDim.new(0, 12),
			PaddingRight = UDim.new(0, 12),
		}),
	})
	self:_Track(search:GetPropertyChangedSignal("Text"):Connect(function()
		self:_Refresh()
	end))

	local divider = New("Frame", {
		Name = "Divider",
		Position = UDim2.new(0, 12, 0, LIST_TOP - 7),
		Size = UDim2.new(1, -24, 0, 1),
		BackgroundColor3 = theme.DividerColor,
		BackgroundTransparency = theme.DividerTransparency,
		BorderSizePixel = 0,
		ZIndex = 3,
	})

	local rowsFrame = New("ScrollingFrame", {
		Name = "Results",
		Position = UDim2.new(0, 8, 0, LIST_TOP),
		Size = UDim2.new(1, -16, 1, -(LIST_TOP + 10)),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.fromOffset(0, 0),
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = theme.TextSecondary,
		ZIndex = 2,
	})

	local panel = New("Frame", {
		Name = "CommandPalette",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.new(1, -32, 0, PANEL_HEIGHT),
		BackgroundColor3 = theme.PopoverColor,
		BackgroundTransparency = theme.PopoverTransparency,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = gui,
	}, {
		New("UISizeConstraint", {
			MaxSize = Vector2.new(PANEL_WIDTH, PANEL_HEIGHT),
			MinSize = Vector2.new(260, 220),
		}),
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusWindow),
		}),
		New("UIStroke", {
			Color = theme.StrokeColor,
			Transparency = theme.PopoverStrokeTransparency,
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		search,
		divider,
		rowsFrame,
	})
	self._ui = { Scrim = scrim, Panel = panel }
	self._search = search
	self._rowsFrame = rowsFrame
	self._rows = {}
	self._rowCount = 0
	self._items = {}
end

function CommandPalette:Open()
	if self._destroyed or self._open or self.Window._destroyed then
		return
	end
	self._open = true
	self:_Build()
	self:_Refresh()
	Layer.pushDialog(self)
	local uis = game:GetService("UserInputService")
	self._keyConn = uis.InputBegan:Connect(function(input)
		if not self._open or self._destroyed or input == nil then
			return
		end
		local key = input.KeyCode
		if key == Enum.KeyCode.Escape then
			self:Close()
		elseif key == Enum.KeyCode.Up then
			self:_Move(-1)
		elseif key == Enum.KeyCode.Down then
			self:_Move(1)
		elseif key == Enum.KeyCode.Return or key == Enum.KeyCode.KeypadEnter then
			self:_Activate()
		end
	end)
	if self._search ~= nil and self._search.Parent ~= nil then
		pcall(function()
			self._search:CaptureFocus()
		end)
	end
end

function CommandPalette:Close()
	if not self._open then
		return
	end
	self._open = false
	Layer.popDialog(self)
	if self._keyConn ~= nil then
		self._keyConn:Disconnect()
		self._keyConn = nil
	end
	for index = 1, #self._connections do
		self._connections[index]:Disconnect()
	end
	table.clear(self._connections)
	if self._ui ~= nil then
		if self._ui.Scrim ~= nil and self._ui.Scrim.Parent ~= nil then
			self._ui.Scrim:Destroy()
		end
		if self._ui.Panel ~= nil and self._ui.Panel.Parent ~= nil then
			self._ui.Panel:Destroy()
		end
	end
	self._ui = nil
	self._search = nil
	self._rowsFrame = nil
	self._rows = {}
	self._rowCount = 0
	self._items = {}
end

function CommandPalette:Toggle()
	if self._open then
		self:Close()
	else
		self:Open()
	end
end

function CommandPalette:IsOpen()
	return self._open
end

function CommandPalette:Destroy()
	self:Close()
	self._destroyed = true
	self.Window = nil
end

return CommandPalette
