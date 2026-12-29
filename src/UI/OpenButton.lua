-- OpenButton: draggable floating pill that toggles the window when clicked.
local New = require("Core.New")
local Util = require("Core.Util")

local OpenButton = {}
OpenButton.__index = OpenButton

local BUTTON_HEIGHT = 44
local BUTTON_MARGIN = 16
local EDGE_MARGIN = 8
local DRAG_THRESHOLD = 4
local PADDING_LEFT = 14
local PADDING_RIGHT = 16
local ITEM_GAP = 8
local LOGO_SIZE = 16
local BAR_WIDTH = 2
local BAR_STEP = 4
local BAR_HEIGHTS = { 6, 12, 8, 14 }

local function viewportSize()
	local camera = workspace.CurrentCamera
	if camera == nil then
		return nil, nil
	end
	local viewport = camera.ViewportSize
	if viewport == nil then
		return nil, nil
	end
	local vw = viewport.X
	local vh = viewport.Y
	if type(vw) ~= "number" or type(vh) ~= "number" or vw <= 0 or vh <= 0 then
		return nil, nil
	end
	return vw, vh
end

function OpenButton.new(window, config)
	if type(config) ~= "table" then
		config = {}
	end
	local theme = window.Theme
	local title = config.Title
	if title == nil then
		title = "Frequency"
	end
	title = tostring(title)
	local onlyMobile = config.OnlyMobile == true
	local uis = game:GetService("UserInputService")

	local bars = {}
	for index = 1, 4 do
		bars[index] = New("Frame", {
			Name = "Bar" .. index,
			Size = UDim2.fromOffset(BAR_WIDTH, BAR_HEIGHTS[index]),
			Position = UDim2.new(0, 1 + (index - 1) * BAR_STEP, 1, 0),
			AnchorPoint = Vector2.new(0, 1),
			BackgroundColor3 = theme.Accent,
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
		})
	end

	local logo = New("Frame", {
		Name = "Logo",
		LayoutOrder = 1,
		Size = UDim2.fromOffset(LOGO_SIZE, LOGO_SIZE),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, bars)

	local titleLabel = New("TextLabel", {
		Name = "Title",
		LayoutOrder = 2,
		Size = UDim2.fromOffset(0, 20),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Medium),
		TextSize = theme.TextLabel,
		TextColor3 = theme.TextPrimary,
		TextTransparency = theme.TextPrimaryTransparency,
		Text = title,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
	})

	local button = New("TextButton", {
		Name = "OpenButton",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, BUTTON_MARGIN, 1, -BUTTON_MARGIN),
		Size = UDim2.new(0, 0, 0, BUTTON_HEIGHT),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = theme.PopoverColor,
		BackgroundTransparency = 0.08,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Active = true,
		Text = "",
		Visible = (not onlyMobile) or uis.TouchEnabled,
		ZIndex = 10,
		Parent = window.Instance,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusPill),
		}),
		New("UIStroke", {
			Color = theme.StrokeColor,
			Transparency = theme.PopoverStrokeTransparency,
			Thickness = 1,
		}),
		New("UIPadding", {
			PaddingLeft = UDim.new(0, PADDING_LEFT),
			PaddingRight = UDim.new(0, PADDING_RIGHT),
		}),
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Left,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, ITEM_GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		logo,
		titleLabel,
	})

	local handle = setmetatable({
		Instance = button,
		Window = window,
		_destroyed = false,
		_uis = uis,
		_onlyMobile = onlyMobile,
		_drag = nil,
		_dragConnections = {},
		_connections = {},
	}, OpenButton)

	handle._connections[1] = button.InputBegan:Connect(function(input)
		handle:_BeginDrag(input)
	end)

	handle:SetVisible(not window:IsOpen())
	return handle
end

function OpenButton:SetVisible(visible)
	if self._destroyed then
		return
	end
	local button = self.Instance
	if button == nil then
		return
	end
	local show = visible == true
	if not show and self._drag ~= nil then
		-- Cancel active drag without toggling the window on release.
		self:_EndDrag()
	end
	button.Visible = show and (not self._onlyMobile or self._uis.TouchEnabled)
end

function OpenButton:_EndDrag()
	self._drag = nil
	local connections = self._dragConnections
	for index = #connections, 1, -1 do
		local connection = connections[index]
		connections[index] = nil
		if connection ~= nil then
			connection:Disconnect()
		end
	end
	table.clear(connections)
end

function OpenButton:_BeginDrag(input)
	if self._destroyed or self._drag ~= nil then
		return
	end
	local inputType = input.UserInputType
	if inputType ~= Enum.UserInputType.MouseButton1 and inputType ~= Enum.UserInputType.Touch then
		return
	end
	local button = self.Instance
	if button == nil then
		return
	end
	local pointer = input.Position
	local position = button.Position
	self._drag = {
		inputType = inputType,
		pointerType = inputType,
		pointerInput = input,
		pointerX = pointer.X,
		pointerY = pointer.Y,
		startX = position.X.Offset,
		startY = position.Y.Offset,
		dragged = false,
	}

	local changed = self._uis.InputChanged:Connect(function(inputObject)
		self:_OnPointerChanged(inputObject)
	end)
	local ended = self._uis.InputEnded:Connect(function(inputObject)
		self:_OnPointerEnded(inputObject)
	end)
	local connections = self._dragConnections
	connections[#connections + 1] = changed
	connections[#connections + 1] = ended
end

function OpenButton:_OnPointerChanged(inputObject)
	local drag = self._drag
	if drag == nil or self._destroyed then
		return
	end
	local movedType = inputObject.UserInputType
	if drag.pointerType == Enum.UserInputType.MouseButton1 then
		if movedType ~= Enum.UserInputType.MouseMovement then
			return
		end
	elseif drag.pointerType == Enum.UserInputType.Touch then
		if movedType ~= Enum.UserInputType.Touch or inputObject ~= drag.pointerInput then
			return
		end
	else
		return
	end
	local button = self.Instance
	if button == nil then
		return
	end
	local vw, vh = viewportSize()
	if vw == nil then
		return
	end

	local moved = inputObject.Position
	local dx = moved.X - drag.pointerX
	local dy = moved.Y - drag.pointerY
	if not drag.dragged and (dx * dx + dy * dy) > DRAG_THRESHOLD * DRAG_THRESHOLD then
		drag.dragged = true
	end

	local x = drag.startX + dx
	local y = drag.startY + dy
	local size = button.AbsoluteSize
	local w = size.X
	local h = size.Y
	local maxX = vw - w - EDGE_MARGIN
	if maxX < EDGE_MARGIN then
		x = EDGE_MARGIN
	else
		x = Util.clamp(x, EDGE_MARGIN, maxX)
	end
	-- AnchorPoint Y is 1: y offset is the bottom edge relative to the viewport bottom.
	local minY = EDGE_MARGIN + h - vh
	local maxY = -EDGE_MARGIN
	if minY > maxY then
		y = minY
	else
		y = Util.clamp(y, minY, maxY)
	end
	button.Position = UDim2.new(0, x, 1, y)
end

function OpenButton:_OnPointerEnded(inputObject)
	local drag = self._drag
	if drag == nil or self._destroyed then
		return
	end
	local endedType = inputObject.UserInputType
	local isMouseEnd = drag.pointerType == Enum.UserInputType.MouseButton1 and endedType == Enum.UserInputType.MouseButton1
	local isTouchEnd = drag.pointerType == Enum.UserInputType.Touch and endedType == Enum.UserInputType.Touch and inputObject == drag.pointerInput
	if not (isMouseEnd or isTouchEnd) then
		return
	end
	local dragged = drag.dragged
	self:_EndDrag()
	if dragged or self._destroyed then
		return
	end
	local window = self.Window
	if window ~= nil then
		window:Toggle()
	end
end

function OpenButton:Destroy()
	if self._destroyed then
		return
	end
	self._destroyed = true
	local connections = self._connections
	for index = #connections, 1, -1 do
		local connection = connections[index]
		connections[index] = nil
		if connection ~= nil then
			connection:Disconnect()
		end
	end
	table.clear(connections)
	self:_EndDrag()
	local button = self.Instance
	if button ~= nil then
		pcall(function()
			button:Destroy()
		end)
	end
end

return OpenButton
