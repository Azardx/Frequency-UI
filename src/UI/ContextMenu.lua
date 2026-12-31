-- ContextMenu: lazy right-click menu, anchored at pointer, closed on outside click.
local New = require("Core.New")
local Util = require("Core.Util")
local Icons = require("Core.Icons")
local Layer = require("Overlays.Layer")

local ContextMenu = {}
ContextMenu.__index = ContextMenu

local WIDTH = 210
local PADDING = 6
local ROW_HEIGHT = 36
local ROW_HEIGHT_DESC = 48

local function normalizeItems(config)
	if type(config) ~= "table" then
		return {}
	end
	local source = config.Items or config
	local items = {}
	for index = 1, #source do
		local item = source[index]
		if type(item) == "table" and type(item.Title) == "string" and item.Title ~= "" then
			items[#items + 1] = {
				Title = item.Title,
				Desc = type(item.Desc) == "string" and item.Desc or nil,
				Icon = item.Icon,
				Disabled = item.Disabled == true,
				Callback = type(item.Callback) == "function" and item.Callback
					or (type(item.OnClick) == "function" and item.OnClick or nil),
			}
		end
	end
	return items
end

function ContextMenu.new(window, config)
	return setmetatable({
		Window = window,
		_items = normalizeItems(config),
		_open = false,
		_ui = nil,
		_rows = {},
		_selected = 1,
		_connections = {},
		_destroyed = false,
	}, ContextMenu)
end

function ContextMenu:_Track(connection)
	if connection ~= nil then
		self._connections[#self._connections + 1] = connection
	end
	return connection
end

function ContextMenu:_ApplySelection()
	for index = 1, #self._rows do
		local row = self._rows[index]
		if row ~= nil then
			local active = index == self._selected and not row.Item.Disabled
			row.Button.BackgroundTransparency = active and 0.86 or 1
		end
	end
end

function ContextMenu:_Move(direction)
	local count = #self._rows
	if count == 0 then
		return
	end
	local index = self._selected
	for attempt = 1, count do
		index = ((index - 1 + direction) % count) + 1
		local row = self._rows[index]
		if row ~= nil and not row.Item.Disabled then
			self._selected = index
			break
		end
	end
	self:_ApplySelection()
end

function ContextMenu:_Activate()
	local row = self._rows[self._selected]
	if row == nil or row.Item == nil or row.Item.Disabled then
		return
	end
	local callback = row.Item.Callback
	self:Close()
	if callback ~= nil then
		Util.safeCall(callback)
	end
end

function ContextMenu:_HandleKey(input)
	local key = input.KeyCode
	if key == Enum.KeyCode.Up or key == Enum.KeyCode.Down then
		self:_Move(key == Enum.KeyCode.Up and -1 or 1)
		return true
	elseif key == Enum.KeyCode.Return or key == Enum.KeyCode.KeypadEnter then
		self:_Activate()
		return true
	end
	return false
end

function ContextMenu:_Build()
	local window = self.Window
	local theme = window.Theme
	local items = self._items
	local gui = Layer.get()
	self._connections = {}
	self._rows = {}

	local height = PADDING * 2
	for index = 1, #items do
		local item = items[index]
		height += item.Desc ~= nil and ROW_HEIGHT_DESC or ROW_HEIGHT
	end

	local scrim = New("TextButton", {
		Name = "ContextScrim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = theme.ScrimColor,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 1,
		Parent = gui,
	})
	self:_Track(scrim.Activated:Connect(function()
		self:Close()
	end))

	local panel = New("Frame", {
		Name = "ContextMenu",
		Size = UDim2.fromOffset(WIDTH, height),
		BackgroundColor3 = theme.PopoverColor,
		BackgroundTransparency = theme.PopoverTransparency,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = gui,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusCard),
		}),
		New("UIStroke", {
			Color = theme.StrokeColor,
			Transparency = theme.PopoverStrokeTransparency,
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
	})

	local y = PADDING
	for index = 1, #items do
		local item = items[index]
		local rowHeight = item.Desc ~= nil and ROW_HEIGHT_DESC or ROW_HEIGHT
		local rowY = y
		local textX = 10
		local children = {}
		local iconId = item.Icon ~= nil and Icons.resolve(item.Icon) or nil
		if iconId ~= nil then
			children[#children + 1] = New("ImageLabel", {
				Name = "Icon",
				Position = UDim2.new(0, 9, 0, (rowHeight - 14) / 2),
				Size = UDim2.fromOffset(14, 14),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Image = iconId,
				ImageColor3 = item.Disabled and theme.DisabledText or theme.TextSecondary,
				ImageTransparency = item.Disabled and theme.DisabledIconTransparency or theme.TextSecondaryTransparency,
				ScaleType = Enum.ScaleType.Fit,
				ZIndex = 3,
			})
			textX = 30
		end
		local titleY = item.Desc ~= nil and 5 or 0
		children[#children + 1] = New("TextLabel", {
			Name = "Title",
			Position = UDim2.new(0, textX, 0, titleY),
			Size = UDim2.new(1, -(textX + 8), 0, item.Desc ~= nil and 18 or rowHeight),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Medium),
			TextSize = 13,
			TextColor3 = item.Disabled and theme.DisabledText or theme.TextPrimary,
			TextTransparency = item.Disabled and theme.DisabledTextTransparency or theme.TextPrimaryTransparency,
			Text = item.Title,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 3,
		})
		if item.Desc ~= nil then
			children[#children + 1] = New("TextLabel", {
				Name = "Desc",
				Position = UDim2.new(0, textX, 0, 23),
				Size = UDim2.new(1, -(textX + 8), 0, 16),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
				TextSize = 11,
				TextColor3 = item.Disabled and theme.DisabledText or theme.TextSecondary,
				TextTransparency = item.Disabled and theme.DisabledTextTransparency or theme.TextSecondaryTransparency,
				Text = item.Desc,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Center,
				TextTruncate = Enum.TextTruncate.AtEnd,
				ZIndex = 3,
			})
		end
		local button = New("TextButton", {
			Name = "Item" .. index,
			Position = UDim2.new(0, 4, 0, rowY),
			Size = UDim2.new(1, -8, 0, rowHeight),
			BackgroundColor3 = theme.Accent,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			ZIndex = 2,
			Parent = panel,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, 8),
			}),
			table.unpack(children),
		})
		local record = { Button = button, Item = item }
		self._rows[index] = record
		if not item.Disabled and item.Callback ~= nil then
			self:_Track(button.Activated:Connect(function()
				if self._selected ~= index then
					self._selected = index
				end
				self:_Activate()
			end))
		end
		self:_Track(button.MouseEnter:Connect(function()
			if not self._open or item.Disabled then
				return
			end
			self._selected = index
			self:_ApplySelection()
		end))
		y += rowHeight
	end

	self._ui = { Scrim = scrim, Panel = panel }
	self._height = height
end

function ContextMenu:Open(x, y)
	if self._destroyed or self._open or self.Window == nil or self.Window._destroyed then
		return
	end
	if #self._items == 0 then
		return
	end
	self._open = true
	self:_Build()
	local screen = workspace.CurrentCamera ~= nil and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	local vw = math.max(1, screen.X)
	local vh = math.max(1, screen.Y)
	if type(x) ~= "number" then
		x = (vw - WIDTH) / 2
	end
	if type(y) ~= "number" then
		y = (vh - self._height) / 2
	end
	x = Util.clamp(x, 8, math.max(8, vw - WIDTH - 8))
	y = Util.clamp(y, 8, math.max(8, vh - self._height - 8))
	self._ui.Panel.Position = UDim2.fromOffset(x, y)
	self._selected = 1
	for index = 1, #self._rows do
		if not self._rows[index].Item.Disabled then
			self._selected = index
			break
		end
	end
	self:_ApplySelection()
	Layer.pushDialog(self)
end

function ContextMenu:Close()
	if not self._open then
		return
	end
	self._open = false
	Layer.popDialog(self)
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
	self._rows = {}
end

function ContextMenu:SetItems(config)
	if self._destroyed then
		return
	end
	self._items = normalizeItems(config)
	if self._open then
		self:Close()
	end
end

function ContextMenu:SetOpen(open)
	if open then
		self:Open()
	else
		self:Close()
	end
end

function ContextMenu:IsOpen()
	return self._open
end

function ContextMenu:Destroy()
	self:Close()
	self._destroyed = true
	self.Window = nil
	table.clear(self._items)
end

return ContextMenu
