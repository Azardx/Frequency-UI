-- Window popover manager: one popover at a time on the window's OverlayFrame,
-- with a transparent scrim for outside clicks and live repositioning.
local Util = require("Core.Util")
local New = require("Core.New")

local Overlay = {}
Overlay.__index = Overlay

local GAP = 4
local SCRIM_ZINDEX = 41
local CONTENT_ZINDEX = 42

function Overlay.new(window)
	return setmetatable({
		_window = window,
		_panel = window.Panel,
		_scale = window.Scale,
		_frame = window.OverlayFrame,
		_current = nil,
		_items = {},
		_destroyed = false,
	}, Overlay)
end

function Overlay:_AddFocus(visual, activate, key)
	if self._destroyed then
		return nil
	end
	local item = { v = visual, a = activate, k = key }
	self._items[#self._items + 1] = item
	return item
end

function Overlay:_RemoveFocus(item)
	if item == nil then
		return
	end
	local index = table.find(self._items, item)
	if index ~= nil then
		table.remove(self._items, index)
	end
	local window = self._window
	if window ~= nil and window._fCur == item then
		window:_BlurFocus()
	end
end

function Overlay:_ClearFocus()
	local window = self._window
	if window ~= nil then
		local current = window._fCur
		if current ~= nil and table.find(self._items, current) ~= nil then
			window:_BlurFocus()
		end
	end
	table.clear(self._items)
end

function Overlay:_RestoreFocus(item)
	local window = self._window
	if item ~= nil and self._current == nil and window ~= nil and not window._destroyed and window._open and window:_IsFocusable(item) and table.find(window._fItems, item) ~= nil and window._fCur == nil then
		window:_SetFocus(item)
	end
end

function Overlay:_HandleKey(input)
	local record = self._current
	local window = self._window
	if record == nil or input == nil or window == nil or self._destroyed then
		return false
	end
	local key = input.KeyCode
	local current = window._fCur
	local isOverlayItem = current ~= nil and table.find(self._items, current) ~= nil and window:_IsFocusable(current)
	if isOverlayItem and current.k ~= nil and current.k(key, input) then
		return true
	end
	if key == Enum.KeyCode.Escape then
		self:Close()
		return true
	end
	if #self._items == 0 then
		return false
	end
	if key == Enum.KeyCode.Tab then
		local available = {}
		for index = 1, #self._items do
			local item = self._items[index]
			if window:_IsFocusable(item) then
				available[#available + 1] = item
			end
		end
		local count = #available
		if count == 0 then
			return false
		end
		local position = isOverlayItem and table.find(available, current) or nil
		local uis = window._uis
		local reverse = uis ~= nil and (uis:IsKeyDown(Enum.KeyCode.LeftShift) or uis:IsKeyDown(Enum.KeyCode.RightShift))
		local target
		if position == nil then
			target = reverse and count or 1
		else
			target = (position - 1 + (reverse and -1 or 1)) % count + 1
		end
		window:_SetFocus(available[target])
		return true
	end
	if key == Enum.KeyCode.Return or key == Enum.KeyCode.KeypadEnter or key == Enum.KeyCode.Space then
		if isOverlayItem then
			if current.a ~= nil then
				current.a()
			end
			return true
		end
		return false
	end
	return isOverlayItem
end

function Overlay:_reposition(record)
	if self._current ~= record then
		return
	end
	local panel = self._panel
	local anchor = record.anchor
	local content = record.content
	if panel == nil or panel.Parent == nil or anchor == nil or anchor.Parent == nil then
		return
	end
	if content == nil or content.Parent ~= self._frame then
		return
	end

	local scale = 1
	if self._scale ~= nil then
		local current = self._scale.Scale
		if type(current) == "number" and current > 0 then
			scale = current
		end
	end

	local panelPos = panel.AbsolutePosition
	local panelSize = panel.AbsoluteSize
	local anchorPos = anchor.AbsolutePosition
	local anchorSize = anchor.AbsoluteSize

	local panelW = panelSize.X / scale
	local panelH = panelSize.Y / scale
	local anchorX = (anchorPos.X - panelPos.X) / scale
	local anchorY = (anchorPos.Y - panelPos.Y) / scale
	local anchorW = anchorSize.X / scale
	local anchorH = anchorSize.Y / scale

	local width = record.width
	if type(width) ~= "number" then
		width = content.AbsoluteSize.X / scale
	end

	local contentH = content.AbsoluteSize.Y / scale
	if contentH <= 0 then
		contentH = content.Size.Y.Scale * panelH + content.Size.Y.Offset
	end

	local maxX = panelW - width
	if maxX < 0 then
		maxX = 0
	end
	local x = anchorX + (anchorW - width) / 2
	x = Util.clamp(x, 0, maxX)

	local y = anchorY + anchorH + GAP
	if y + contentH > panelH then
		y = anchorY - GAP - contentH
	end
	y = Util.clamp(y, 0, math.max(0, panelH - contentH))

	content.Position = UDim2.fromOffset(x, y)
end

function Overlay:_cleanup(record)
	if record.closed then
		return
	end
	record.closed = true
	self:_ClearFocus()

	local connections = record.connections
	for index = 1, #connections do
		connections[index]:Disconnect()
	end
	table.clear(connections)

	local scrim = record.scrim
	record.scrim = nil
	if scrim ~= nil then
		scrim:Destroy()
	end

	local content = record.content
	if content ~= nil and content.Parent == self._frame then
		content.Parent = nil
	end

	local onClose = record.onClose
	record.onClose = nil
	if type(onClose) == "function" then
		Util.safeCall(onClose)
	end

	local previousFocus = record.prevFocus
	record.prevFocus = nil
	self:_RestoreFocus(previousFocus)
end

function Overlay:Open(opts)
	if self._destroyed or type(opts) ~= "table" then
		return nil
	end
	self:Close()
	if self._destroyed or self._current ~= nil then
		-- Close() can run an onClose callback that opened another popover.
		-- Abort instead of overwriting the newly opened record.
		return nil
	end
	self:_ClearFocus()

	local frame = self._frame
	local anchor = opts.Anchor
	local content = opts.Content
	if frame == nil or frame.Parent == nil or anchor == nil or content == nil then
		return nil
	end

	local previousFocus = nil
	if self._window ~= nil then
		previousFocus = self._window._fCur
	end

	local record = {
		anchor = anchor,
		content = content,
		width = opts.Width,
		onClose = opts.OnClose,
		prevFocus = previousFocus,
		connections = {},
		scrim = nil,
		closed = false,
		repositionScheduled = false,
	}

	local scrim = New("TextButton", {
		Name = "PopoverScrim",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = SCRIM_ZINDEX,
		Parent = frame,
	})
	record.scrim = scrim

	local function reposition()
		Util.safeCall(self._reposition, self, record)
	end

	local function scheduleReposition()
		if record.closed or record.repositionScheduled then
			return
		end
		record.repositionScheduled = true
		task.defer(function()
			record.repositionScheduled = false
			if self._current == record and not record.closed then
				reposition()
			end
		end)
	end

	local function watch(instance, property)
		if instance == nil then
			return
		end
		local ok, signal = pcall(function()
			return instance:GetPropertyChangedSignal(property)
		end)
		if ok and signal ~= nil then
			table.insert(record.connections, signal:Connect(scheduleReposition))
		end
	end

	table.insert(record.connections, scrim.Activated:Connect(function()
		if self._current == record then
			self:Close()
		end
	end))

	content.ZIndex = CONTENT_ZINDEX
	content.AnchorPoint = Vector2.new(0, 0)
	local okParent = pcall(function()
		content.Parent = frame
	end)
	if not okParent or content.Parent ~= frame then
		record.onClose = nil
		self:_cleanup(record)
		return nil
	end

	watch(anchor, "AbsolutePosition")
	watch(anchor, "AbsoluteSize")
	watch(self._panel, "AbsolutePosition")
	watch(self._panel, "AbsoluteSize")

	self._current = record
	if self._window ~= nil then
		self._window:_BlurFocus()
	end
	reposition()
	scheduleReposition()

	local manager = self
	local handle = {
		Instance = content,
	}
	handle.Close = function()
		if manager._current == record then
			manager:Close()
		end
	end
	return handle
end

function Overlay:Close()
	local record = self._current
	if record == nil then
		return
	end
	self._current = nil
	self:_cleanup(record)
end

function Overlay:IsOpen()
	return self._current ~= nil
end

function Overlay:Destroy()
	self._destroyed = true
	self:Close()
	self:_ClearFocus()
	self._frame = nil
	self._panel = nil
	self._scale = nil
end

return Overlay
