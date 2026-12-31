-- Window: ScreenGui, panel with corner brackets, titlebar, drag, viewport fit,
-- open/close lifecycle, tabs/sidebar, flags/config persistence and destroy.
local Signal = require("Core.Signal")
local Util = require("Core.Util")
local Theme = require("Core.Theme")
local Store = require("Core.Store")
local Config = require("Core.Config")
local KeyCapture = require("Core.KeyCapture")
local Motion = require("Core.Motion")
local New = require("Core.New")
local Host = require("Core.Host")
local Icons = require("Core.Icons")
local OpenButton = require("UI.OpenButton")
local Overlay = require("UI.Overlay")
local Sidebar = require("UI.Sidebar")
local Tab = require("UI.Tab")
local Layer = require("Overlays.Layer")
local CommandPalette = require("UI.CommandPalette")
local ContextMenu = require("UI.ContextMenu")

local Window = {}
Window.__index = Window

local PERSIST_DELAY = 0.4
local VIEWPORT_MARGIN = 32
local EDGE_MARGIN = 8

local activeWindow = nil
local windows = {}
local activationCounter = 0
local claimedToggleInputs = setmetatable({}, { __mode = "k" })

local function isFocusable(item, root)
	if item == nil or item.d == true then
		return false
	end
	local node = item.v
	while node ~= nil do
		if node.Visible == false then
			return false
		end
		if node == root then
			return true
		end
		node = node.Parent
	end
	return false
end

local function raiseWindow(target)
	if target == nil then
		return
	end
	if target == activeWindow then
		if target.Instance ~= nil then
			target.Instance.DisplayOrder = 99
		end
		return
	end
	local previous = activeWindow
	if previous ~= nil and not previous._destroyed then
		previous:_BlurFocus()
		if previous.Instance ~= nil then
			previous.Instance.DisplayOrder = 10
		end
	end
	activeWindow = target
	activationCounter = activationCounter + 1
	target._actOrder = activationCounter
	if target.Instance ~= nil then
		target.Instance.DisplayOrder = 99
	end
end

local function selectFallbackWindow()
	local best = nil
	for index = 1, #windows do
		local candidate = windows[index]
		if not candidate._destroyed and candidate._open then
			if best == nil or (candidate._actOrder or 0) > (best._actOrder or 0) then
				best = candidate
			end
		end
	end
	activeWindow = best
	if best ~= nil and best.Instance ~= nil then
		best.Instance.DisplayOrder = 99
	end
end

local function toggleOwnerForKey(key)
	if key == false or key == nil then
		return nil
	end
	local best = nil
	local bestOrder = -math.huge
	for index = 1, #windows do
		local candidate = windows[index]
		if not candidate._destroyed and candidate.ToggleKey == key then
			if candidate == activeWindow then
				return candidate
			end
			local order = candidate._actOrder or 0
			if best == nil or order >= bestOrder then
				best = candidate
				bestOrder = order
			end
		end
	end
	return best
end

local function windowAtPosition(position)
	if position == nil then
		return nil
	end
	local best = nil
	for index = 1, #windows do
		local candidate = windows[index]
		if not candidate._destroyed and candidate._open and candidate.Root ~= nil and candidate.Instance ~= nil and candidate.Root.Visible ~= false then
			local origin = candidate.Root.AbsolutePosition
			local size = candidate.Root.AbsoluteSize
			if position.X >= origin.X and position.X <= origin.X + size.X and position.Y >= origin.Y and position.Y <= origin.Y + size.Y then
				if best == nil then
					best = candidate
				else
					local order = candidate.Instance.DisplayOrder
					local bestOrder = best.Instance.DisplayOrder
					if order > bestOrder or (order == bestOrder and (candidate._actOrder or 0) > (best._actOrder or 0)) then
						best = candidate
					end
				end
			end
		end
	end
	return best
end

local function getEnvironment()
	local ok, env = pcall(function()
		return getfenv()
	end)
	if ok and type(env) == "table" then
		return env
	end
	return nil
end

local function defaultRead(path)
	local env = getEnvironment()
	if env == nil then
		return nil
	end
	local isFile = env.isfile
	if type(isFile) ~= "function" then
		return nil
	end
	local ok, exists = pcall(isFile, path)
	if not ok or not exists then
		return nil
	end
	local readFile = env.readfile
	if type(readFile) ~= "function" then
		return nil
	end
	local readOk, data = pcall(readFile, path)
	if readOk then
		return data
	end
	return nil
end

local function defaultWrite(path, content)
	local env = getEnvironment()
	if env == nil then
		return false
	end
	local writeFile = env.writefile
	if type(writeFile) ~= "function" then
		return false
	end
	local ok = pcall(writeFile, path, content)
	return ok
end

local function resolveKeyName(value)
	if value == false or value == nil then
		return false
	end
	if type(value) == "string" then
		local ok, keyCode = pcall(function()
			return Enum.KeyCode[value]
		end)
		if ok then
			return keyCode
		end
		return false
	end
	return value
end

local function resolveToggleKey(value)
	if type(value) == "string" then
		local ok, keyCode = pcall(function()
			return Enum.KeyCode[value]
		end)
		if ok and keyCode ~= nil then
			return keyCode
		end
		warn("[Frequency] unknown ToggleKey '" .. value .. "', disabling toggle key")
		return false
	end
	return value
end

function Window.new(config)
	if type(config) ~= "table" then
		config = {}
	end
	local title = config.Title
	if title == nil then
		title = "Frequency"
	end
	local version = config.Version
	if version == nil then
		version = "v1.0.0"
	end
	local size = config.Size
	if size == nil then
		size = UDim2.fromOffset(760, 520)
	end
	local toggleKey = config.ToggleKey
	if toggleKey == nil then
		toggleKey = Enum.KeyCode.RightShift
	else
		toggleKey = resolveToggleKey(toggleKey)
	end
	local lowPower = config.LowPower == true
	local themeName = config.Theme
	if themeName == nil then
		themeName = "Carbon"
	end
	local theme = Theme.new(themeName, config.Accent)
	local motion = Motion.new(lowPower, config.Motion)
	local resizable = config.Resizable == true
	local rememberBounds = config.RememberBounds == true
	local paletteEnabled = config.CommandPalette ~= nil and config.CommandPalette ~= false
	local paletteKey = Enum.KeyCode.K
	if type(config.CommandPalette) == "string" then
		paletteKey = resolveKeyName(config.CommandPalette) or paletteKey
	elseif type(config.CommandPalette) == "table" and config.CommandPalette.Key ~= nil then
		paletteKey = resolveKeyName(config.CommandPalette.Key) or paletteKey
	end

	local openButtonConfig = config.OpenButton
	if openButtonConfig == false then
		openButtonConfig = nil
	elseif type(openButtonConfig) == "table" then
		openButtonConfig = {
			Title = openButtonConfig.Title or config.Title or "Frequency",
			OnlyMobile = openButtonConfig.OnlyMobile == true,
		}
	else
		openButtonConfig = {
			Title = config.Title or "Frequency",
			OnlyMobile = false,
		}
	end

	local store = Store.new()
	local cfg = nil
	local folder = config.Folder
	if type(folder) == "string" and folder ~= "" then
		cfg = Config.new({
			folder = folder,
			read = defaultRead,
			write = defaultWrite,
		})
		store:Load(cfg:GetFlags())
	end
	if config.Undo ~= nil and config.Undo ~= false then
		store:EnableHistory(type(config.Undo) == "number" and config.Undo or nil)
		store:ClearHistory()
	end

	local screenGui = New("ScreenGui", {
		Name = "FrequencyUI",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		DisplayOrder = 10,
	})

	local root = New("Frame", {
		Name = "Root",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 0),
		Size = size,
		Visible = false,
		ZIndex = 1,
	})

	local scale = New("UIScale", {
		Name = "Scale",
		Scale = 1,
	})

	local titlebarHeight = theme.TitlebarHeight

	-- Titlebar: drag area, logo, title, version, close button.
	local dragArea = New("Frame", {
		Name = "DragArea",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Active = true,
		ZIndex = 1,
	})

	local iconId = nil
	if config.Icon ~= nil then
		iconId = Icons.resolve(config.Icon)
	end
	local logo
	if iconId ~= nil then
		logo = New("ImageLabel", {
			Name = "Logo",
			Size = UDim2.fromOffset(20, 20),
			Position = UDim2.new(0, 14, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Image = iconId,
			ImageColor3 = theme.Accent,
			ImageTransparency = 0,
			ScaleType = Enum.ScaleType.Fit,
			ZIndex = 2,
		})
	else
		local barHeights = { 6, 12, 8, 14 }
		local bars = {}
		for index = 1, 4 do
			bars[index] = New("Frame", {
				Name = "Bar" .. index,
				Size = UDim2.fromOffset(3, barHeights[index]),
				Position = UDim2.new(0, 1 + (index - 1) * 5, 1, 0),
				AnchorPoint = Vector2.new(0, 1),
				BackgroundColor3 = theme.Accent,
				BackgroundTransparency = 0,
				BorderSizePixel = 0,
			})
		end
		logo = New("Frame", {
			Name = "Logo",
			Size = UDim2.fromOffset(20, 20),
			Position = UDim2.new(0, 14, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ZIndex = 2,
		}, bars)
	end

	local titleLabel = New("TextLabel", {
		Name = "Title",
		Position = UDim2.fromOffset(44, 0),
		Size = UDim2.new(1, -160, 1, 0),
		BackgroundTransparency = 1,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Bold),
		TextSize = theme.TextTitle,
		TextColor3 = theme.TextPrimary,
		TextTransparency = theme.TextPrimaryTransparency,
		Text = tostring(title),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 2,
	})

	local versionLabel = New("TextLabel", {
		Name = "Version",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -52, 0.5, 0),
		Size = UDim2.new(0, 0, 0, 20),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = theme.ControlColor,
		BackgroundTransparency = theme.ControlTransparency,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Medium),
		TextSize = 10,
		TextColor3 = theme.Accent,
		TextTransparency = 0,
		Text = tostring(version),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 2,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusPill),
		}),
		New("UIPadding", {
			PaddingLeft = UDim.new(0, 8),
			PaddingRight = UDim.new(0, 8),
		}),
		New("UIStroke", {
			Color = theme.ControlStrokeColor,
			Transparency = theme.ControlStrokeTransparency,
			Thickness = 1,
		}),
	})

	local closeButton = New("TextButton", {
		Name = "CloseButton",
		Size = UDim2.fromOffset(28, 28),
		Position = UDim2.new(1, -10, 0, 10),
		AnchorPoint = Vector2.new(1, 0),
		BackgroundColor3 = theme.ControlColor,
		BackgroundTransparency = theme.ControlTransparency,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 3,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusPill),
		}),
		New("ImageLabel", {
			Name = "Icon",
			Size = UDim2.fromOffset(16, 16),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Image = Icons.resolve("x") or "",
			ImageColor3 = theme.TextPrimary,
			ImageTransparency = theme.TextPrimaryTransparency,
			ZIndex = 4,
		}),
	})

	local logoBadge = New("Frame", {
		Name = "LogoBadge",
		Size = UDim2.fromOffset(28, 28),
		Position = UDim2.new(0, 10, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = theme.Accent,
		BackgroundTransparency = 0.82,
		BorderSizePixel = 0,
		ZIndex = 1,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusSmall),
		}),
		New("UIStroke", {
			Color = theme.Accent,
			Transparency = 0.62,
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
	})

	local titlebar = New("Frame", {
		Name = "Titlebar",
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(1, 0, 0, titlebarHeight),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 1,
	}, {
		logoBadge,
		dragArea,
		logo,
		titleLabel,
		versionLabel,
		closeButton,
	})

	local body = New("Frame", {
		Name = "Body",
		Position = UDim2.new(0, 0, 0, titlebarHeight),
		Size = UDim2.new(1, 0, 1, -titlebarHeight),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 1,
	})

	local overlayFrame = New("Frame", {
		Name = "OverlayFrame",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 40,
	})

	local titlebarDivider = New("Frame", {
		Name = "TitlebarDivider",
		Position = UDim2.new(0, 0, 0, titlebarHeight),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = theme.DividerColor,
		BackgroundTransparency = theme.DividerTransparency,
		BorderSizePixel = 0,
		ZIndex = 2,
	})

	local panelChildren = {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusWindow),
		}),
		New("UIStroke", {
			Color = theme.StrokeColor,
			Transparency = theme.StrokeTransparency,
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		scale,
		titlebar,
		titlebarDivider,
		body,
		overlayFrame,
	}

	local panel = New("Frame", {
		Name = "Panel",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = theme.WindowColor,
		BackgroundTransparency = theme.WindowTransparency,
		BorderSizePixel = 0,
		ClipsDescendants = false,
		ZIndex = 1,
	}, panelChildren)
	panel.Parent = root

	local focusStroke = New("UIStroke", {
		Thickness = 2,
		Color = theme.FocusRing,
		Enabled = false,
		Parent = root,
	})

	local window = setmetatable({
		Instance = screenGui,
		Root = root,
		Panel = panel,
		Scale = scale,
		Titlebar = titlebar,
		Body = body,
		OverlayFrame = overlayFrame,
		Theme = theme,
		Store = store,
		Config = cfg,
		Motion = motion,
		LowPower = lowPower,
		ToggleKey = toggleKey,
		Tabs = {},
		SearchEntries = {},
		Commands = {},
		SelectedTab = nil,
		CapturingKey = false,
		OpenButton = nil,
		Resizable = resizable,
		_undoActive = config.Undo ~= nil and config.Undo ~= false,
		_palette = nil,
		_paletteEnabled = paletteEnabled,
		_paletteKey = paletteEnabled and paletteKey or nil,
		_contextMenus = {},
		_resizable = resizable,
		_rememberBounds = rememberBounds,
		_resizeHandle = nil,
		_resizeConnections = {},
		_resizeDrag = nil,
		_boundsApplied = false,
		_compCount = 0,

		_open = false,
		_destroyed = false,
		_baseFit = 1,
		_centerPending = true,
		_closeToken = 0,
		_tween = nil,
		_tweenConn = nil,
		_connections = {},
		_drag = nil,
		_dragConnections = {},
		_persistGeneration = 0,
		_persistDirty = false,
		_persistScheduled = false,
		_storeConn = nil,
		_cameraConn = nil,
		_cameraSignalConn = nil,
		_closeButton = closeButton,
		_fStroke = focusStroke,
		_fItems = {},
		_uis = nil,
		_onOpen = Signal.new(),
		_onClose = Signal.new(),
		_onDestroy = Signal.new(),
	}, Window)

	window._Ctx = {
		Window = window,
		Theme = theme,
		Store = store,
		Motion = motion,
		LowPower = lowPower,
	}

	window.Overlay = Overlay.new(window)

	window.Sidebar = Sidebar.new(window)
	window.ContentArea = New("Frame", {
		Name = "ContentArea",
		Position = UDim2.new(0, theme.SidebarWidth, 0, 0),
		Size = UDim2.new(1, -theme.SidebarWidth, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = body,
	})

	local uis = game:GetService("UserInputService")
	window._uis = uis

	root.Parent = screenGui
	screenGui.Parent = Host.get()

	if openButtonConfig ~= nil then
		window.OpenButton = OpenButton.new(window, openButtonConfig)
	end

	window:_Track(closeButton.MouseEnter:Connect(function()
		closeButton.BackgroundTransparency = theme.ControlHoverTransparency
	end))
	window:_Track(closeButton.MouseLeave:Connect(function()
		closeButton.BackgroundTransparency = theme.ControlTransparency
	end))
	window:_Track(closeButton.Activated:Connect(function()
		window:Close()
	end))
	window:_AddFocus(closeButton, function()
		window:Close()
	end, nil, true)

	window:_Track(dragArea.InputBegan:Connect(function(input)
		window:_BeginDrag(input)
	end))

	window:_Track(uis.InputBegan:Connect(function(input, gameProcessed)
		if window._destroyed then
			return
		end
		if input ~= nil and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) and not Layer.hasDialog() then
			local hit = windowAtPosition(input.Position)
			if hit ~= nil then
				raiseWindow(hit)
			end
		end
		if input ~= nil and window._paletteEnabled and window._paletteKey ~= nil and window._paletteKey ~= false and input.KeyCode == window._paletteKey and (uis:IsKeyDown(Enum.KeyCode.LeftControl) or uis:IsKeyDown(Enum.KeyCode.RightControl)) and not Layer.hasDialog() and not KeyCapture.isSuppressed(input) then
			window:OpenCommandPalette()
			return
		end
		if gameProcessed then
			return
		end
		if window._destroyed or KeyCapture.isSuppressed(input) then
			return
		end
		local currentKey = window.ToggleKey
		if currentKey ~= false and currentKey ~= nil and input.KeyCode == currentKey then
			if claimedToggleInputs[input] ~= true and toggleOwnerForKey(currentKey) == window then
				claimedToggleInputs[input] = true
				window:Toggle()
			end
		elseif activeWindow == window then
			window:_HandleFocusInput(input)
		end
	end))

	window:_BindCamera()
	window._cameraConn = window:_Track(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		if window._destroyed then
			return
		end
		window:_BindCamera()
		window:_ApplyFit(false)
	end))

	if cfg ~= nil then
		window._storeConn = store:OnChanged(function()
			if window._destroyed then
				return
			end
			window:_SchedulePersist()
		end)
	end

	window:_ApplyStoredBounds()
	if resizable then
		window:_EnsureResizeHandle()
	end
	window:_ApplyFit(not window._boundsApplied)
	windows[#windows + 1] = window
	return window
end

function Window:_Track(connection)
	if connection ~= nil then
		self._connections[#self._connections + 1] = connection
	end
	return connection
end

function Window:_ViewportSize()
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

function Window:_BaseSize(vw, vh)
	local size = self.Root.Size
	local w = size.X.Scale * vw + size.X.Offset
	local h = size.Y.Scale * vh + size.Y.Offset
	if w <= 0 then
		w = 1
	end
	if h <= 0 then
		h = 1
	end
	return w, h
end

function Window:_ComputeFit()
	local vw, vh = self:_ViewportSize()
	if vw == nil then
		return 1
	end
	local w, h = self:_BaseSize(vw, vh)
	local fit = math.min((vw - VIEWPORT_MARGIN) / w, (vh - VIEWPORT_MARGIN) / h, 1)
	return Util.clamp(fit, 0.3, 1)
end

function Window:_Clamp(x, y)
	local vw, vh = self:_ViewportSize()
	if vw == nil then
		return x, y
	end
	local w, h = self:_BaseSize(vw, vh)
	local fit = self._baseFit
	local panelW = w * fit
	local panelH = h * fit
	local maxX = math.max(EDGE_MARGIN, vw - panelW - EDGE_MARGIN)
	local maxY = math.max(EDGE_MARGIN, vh - panelH - EDGE_MARGIN)
	return Util.clamp(x, EDGE_MARGIN, maxX), Util.clamp(y, EDGE_MARGIN, maxY)
end

function Window:_CancelTween()
	if self._tweenConn ~= nil then
		self._tweenConn:Disconnect()
		self._tweenConn = nil
	end
	if self._tween ~= nil then
		local tween = self._tween
		self._tween = nil
		pcall(function()
			tween:Cancel()
		end)
	end
end

function Window:_BindCamera()
	if self._cameraSignalConn ~= nil then
		self._cameraSignalConn:Disconnect()
		self._cameraSignalConn = nil
	end
	local camera = workspace.CurrentCamera
	if camera == nil then
		return
	end
	local ok, signal = pcall(function()
		return camera:GetPropertyChangedSignal("ViewportSize")
	end)
	if not ok or signal == nil then
		return
	end
	self._cameraSignalConn = signal:Connect(function()
		if self._destroyed then
			return
		end
		self:_ApplyFit(false)
	end)
end

function Window:_ApplyFit(center)
	local fit = self:_ComputeFit()
	self._baseFit = fit
	self:_CancelTween()
	self.Scale.Scale = fit
	if not self._open then
		self.Root.Visible = false
	end

	if center ~= true and self._centerPending then
		center = true
	end

	local vw, vh = self:_ViewportSize()
	if vw == nil then
		if center then
			self.Root.Position = UDim2.fromOffset(0, 0)
		end
		return
	end

	local x, y
	if self._pendingBoundsPosition ~= nil then
		local pending = self._pendingBoundsPosition
		self._pendingBoundsPosition = nil
		x = pending.x * vw
		y = pending.y * vh
	elseif center then
		local w, h = self:_BaseSize(vw, vh)
		x = (vw - w * fit) / 2
		y = (vh - h * fit) / 2
		self._centerPending = false
	else
		local position = self.Root.Position
		x = position.X.Offset
		y = position.Y.Offset
	end
	x, y = self:_Clamp(x, y)
	self.Root.Position = UDim2.fromOffset(x, y)
end

function Window:_EndDrag()
	self._drag = nil
	local connections = self._dragConnections
	for index = #connections, 1, -1 do
		connections[index]:Disconnect()
	end
	table.clear(connections)
end

function Window:_BeginDrag(input)
	if self._destroyed then
		return
	end
	local inputType = input.UserInputType
	if inputType ~= Enum.UserInputType.MouseButton1 and inputType ~= Enum.UserInputType.Touch then
		return
	end
	local position = input.Position
	local closeButton = self._closeButton
	local closePos = closeButton.AbsolutePosition
	local closeSize = closeButton.AbsoluteSize
	if position.X >= closePos.X and position.X <= closePos.X + closeSize.X
		and position.Y >= closePos.Y and position.Y <= closePos.Y + closeSize.Y then
		return
	end

	self:_EndDrag()
	local rootPosition = self.Root.Position
	self._drag = {
		pointerType = inputType,
		pointerInput = input,
		pointerX = position.X,
		pointerY = position.Y,
		startX = rootPosition.X.Offset,
		startY = rootPosition.Y.Offset,
	}

	local changed = self._uis.InputChanged:Connect(function(inputObject)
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
		local moved = inputObject.Position
		local x = drag.startX + (moved.X - drag.pointerX)
		local y = drag.startY + (moved.Y - drag.pointerY)
		x, y = self:_Clamp(x, y)
		self.Root.Position = UDim2.fromOffset(x, y)
	end)
	local ended = self._uis.InputEnded:Connect(function(inputObject)
		local drag = self._drag
		if drag == nil then
			return
		end
		local endedType = inputObject.UserInputType
		local isMouseEnd = drag.pointerType == Enum.UserInputType.MouseButton1 and endedType == Enum.UserInputType.MouseButton1
		local isTouchEnd = drag.pointerType == Enum.UserInputType.Touch and endedType == Enum.UserInputType.Touch and inputObject == drag.pointerInput
		if isMouseEnd or isTouchEnd then
			self:_EndDrag()
			self:_SnapToEdges()
			self:_StoreBounds()
		end
	end)
	local connections = self._dragConnections
	connections[#connections + 1] = changed
	connections[#connections + 1] = ended
end

function Window:_SnapToEdges()
	if self._destroyed then
		return
	end
	local vw, vh = self:_ViewportSize()
	if vw == nil then
		return
	end
	local fit = self._baseFit or 1
	local w, h = self:_BaseSize(vw, vh)
	local panelW = w * fit
	local panelH = h * fit
	local position = self.Root.Position
	local x = position.X.Offset
	local y = position.Y.Offset
	local margin = 8
	local snap = 24
	local maxX = math.max(margin, vw - panelW - margin)
	local maxY = math.max(margin, vh - panelH - margin)
	if x <= snap then
		x = margin
	elseif x >= maxX - snap then
		x = maxX
	end
	if y <= snap then
		y = margin
	elseif y >= maxY - snap then
		y = maxY
	end
	x = Util.clamp(x, margin, maxX)
	y = Util.clamp(y, margin, maxY)
	self.Root.Position = UDim2.fromOffset(x, y)
end

function Window:_StoreBounds()
	if not self._rememberBounds or self._destroyed then
		return
	end
	local vw, vh = self:_ViewportSize()
	if vw == nil then
		return
	end
	local w, h = self:_BaseSize(vw, vh)
	local position = self.Root.Position
	local bounds = {
		x = Util.clamp(position.X.Offset / vw, 0, 1),
		y = Util.clamp(position.Y.Offset / vh, 0, 1),
		w = w,
		h = h,
	}
	self.Store:Set("_freq_bounds", bounds)
end

function Window:_ApplyStoredBounds()
	if not self._rememberBounds then
		return
	end
	local bounds = self.Store:Get("_freq_bounds")
	if type(bounds) ~= "table" then
		return
	end
	local w, h = bounds.w, bounds.h
	local x, y = bounds.x, bounds.y
	if type(w) ~= "number" or type(h) ~= "number" or type(x) ~= "number" or type(y) ~= "number" then
		return
	end
	if w ~= w or h ~= h or x ~= x or y ~= y or w < 200 or h < 160 or w > 8000 or h > 8000 then
		return
	end
	self.Root.Size = UDim2.fromOffset(w, h)
	self._boundsApplied = true
	self._centerPending = false
	self._pendingBoundsPosition = { x = Util.clamp(x, 0, 1), y = Util.clamp(y, 0, 1) }
end

function Window:_EndResize()
	self._resizeDrag = nil
	local connections = self._resizeConnections
	for index = #connections, 1, -1 do
		connections[index]:Disconnect()
	end
	table.clear(connections)
end

function Window:_BeginResize(input)
	if self._destroyed or not self._resizable then
		return
	end
	local inputType = input.UserInputType
	if inputType ~= Enum.UserInputType.MouseButton1 and inputType ~= Enum.UserInputType.Touch then
		return
	end
	local vw, vh = self:_ViewportSize()
	if vw == nil then
		return
	end
	local width, height = self:_BaseSize(vw, vh)
	self:_EndResize()
	self._resizeDrag = {
		pointerType = inputType,
		pointerInput = input,
		pointerX = input.Position.X,
		pointerY = input.Position.Y,
		startW = width,
		startH = height,
	}
	local changed = self._uis.InputChanged:Connect(function(inputObject)
		local drag = self._resizeDrag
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
		local scale = self.Scale.Scale
		if type(scale) ~= "number" or scale <= 0 then
			scale = 1
		end
		local dx = (inputObject.Position.X - drag.pointerX) / scale
		local dy = (inputObject.Position.Y - drag.pointerY) / scale
		local newW = Util.clamp(drag.startW + dx, 320, 4096)
		local newH = Util.clamp(drag.startH + dy, 220, 4096)
		self.Root.Size = UDim2.fromOffset(newW, newH)
		self:_ApplyFit(false)
	end)
	local ended = self._uis.InputEnded:Connect(function(inputObject)
		local drag = self._resizeDrag
		if drag == nil then
			return
		end
		local endedType = inputObject.UserInputType
		local isMouseEnd = drag.pointerType == Enum.UserInputType.MouseButton1 and endedType == Enum.UserInputType.MouseButton1
		local isTouchEnd = drag.pointerType == Enum.UserInputType.Touch and endedType == Enum.UserInputType.Touch and inputObject == drag.pointerInput
		if isMouseEnd or isTouchEnd then
			self:_EndResize()
			self:_StoreBounds()
		end
	end)
	local connections = self._resizeConnections
	connections[#connections + 1] = changed
	connections[#connections + 1] = ended
end

function Window:_EnsureResizeHandle()
	if self._destroyed or self._resizeHandle ~= nil then
		return
	end
	local handle = New("Frame", {
		Name = "ResizeHandle",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.fromOffset(18, 18),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Active = true,
		ZIndex = 60,
		Parent = self.Root,
	})
	self._resizeHandle = handle
	self:_Track(handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			self:_BeginResize(input)
		end
	end))
end

function Window:Open()
	if self._destroyed or self._open then
		return
	end
	self._open = true
	raiseWindow(self)
	self._closeToken = self._closeToken + 1
	self:_ApplyFit(false)

	local fit = self._baseFit
	local scale = self.Scale
	self.Root.Visible = true
	if self.LowPower then
		scale.Scale = fit
	else
		scale.Scale = fit * 0.96
		local tween = self.Motion:Tween(scale, self.Theme.MotionNormal, { Scale = fit })
		if tween ~= nil then
			self._tween = tween
			local token = self._closeToken
			self._tweenConn = tween.Completed:Connect(function()
				if self._tweenConn ~= nil then
					self._tweenConn:Disconnect()
					self._tweenConn = nil
				end
				if self._tween ~= tween then
					return
				end
				self._tween = nil
				if self._destroyed or not self._open or self._closeToken ~= token then
					return
				end
				scale.Scale = self._baseFit
			end)
		end
	end

	if self.OpenButton ~= nil then
		self.OpenButton:SetVisible(false)
	end

	self._onOpen:Fire()
end

function Window:Close()
	if self._destroyed or not self._open then
		return
	end
	self._open = false
	if self.Instance ~= nil then
		self.Instance.DisplayOrder = 10
	end
	self:_BlurFocus()
	if activeWindow == self then
		activeWindow = nil
		selectFallbackWindow()
	end
	self._closeToken = self._closeToken + 1
	self:_EndDrag()
	KeyCapture.cancelScope(1, self)
	self.Overlay:Close()
	if self._destroyed or self._open then
		return
	end
	self._onClose:Fire()
	if self._destroyed or self._open then
		return
	end

	if self.OpenButton ~= nil then
		self.OpenButton:SetVisible(true)
	end

	self:_CancelTween()
	local fit = self._baseFit
	local scale = self.Scale
	if self.LowPower then
		scale.Scale = fit
		self.Root.Visible = false
		return
	end

	local token = self._closeToken
	local tween = self.Motion:Tween(scale, self.Theme.MotionFast, { Scale = fit * 0.96 })
	if tween == nil then
		scale.Scale = fit
		self.Root.Visible = false
		return
	end
	self._tween = tween
	self._tweenConn = tween.Completed:Connect(function()
		if self._tweenConn ~= nil then
			self._tweenConn:Disconnect()
			self._tweenConn = nil
		end
		if self._tween ~= tween then
			return
		end
		self._tween = nil
		if self._destroyed or self._open or self._closeToken ~= token then
			return
		end
		self.Root.Visible = false
		scale.Scale = self._baseFit
	end)
end

function Window:Toggle()
	if self._open then
		self:Close()
	else
		self:Open()
	end
end

function Window:IsOpen()
	return self._open == true
end

function Window:Tab(config)
	if self._destroyed then
		return nil
	end
	local tab = Tab.new(self, config)
	self.Tabs[#self.Tabs + 1] = tab
	tab.Index = #self.Tabs
	tab.LayoutOrder = #self.Tabs
	if tab.Button ~= nil then
		tab.Button.LayoutOrder = #self.Tabs
	end
	if self.Sidebar ~= nil then
		self.Sidebar:AddTab(tab)
	end
	if #self.Tabs == 1 then
		self:SelectTab(tab)
	end
	return tab
end

function Window:SelectTab(target)
	if self._destroyed then
		return nil
	end
	local tab = nil
	if type(target) == "number" then
		tab = self.Tabs[target]
	elseif type(target) == "table" then
		tab = target
	end
	if tab == nil then
		return nil
	end
	if tab.Window ~= self or tab._destroyed == true then
		return nil
	end
	if self.SelectedTab == tab then
		-- Same-tab reselect is a no-op for tab state, but popovers must not linger.
		if self.Overlay ~= nil then
			self.Overlay:Close()
		end
		return tab
	end

	if self.Overlay ~= nil then
		self.Overlay:Close()
	end
	if self._destroyed then
		return nil
	end
	if tab.Window ~= self or tab._destroyed == true
		or tab.Scroller == nil or tab.Scroller.Parent == nil then
		return nil
	end
	KeyCapture.cancelScope(1, self)

	local previous = self.SelectedTab
	if previous ~= nil and previous.Scroller ~= nil then
		previous.Scroller.Visible = false
	end
	tab.Scroller.Visible = true

	if self.Sidebar ~= nil then
		self.Sidebar:SetActive(tab)
	end
	self.SelectedTab = tab
	self:_ValidateFocus()
	return tab
end

function Window:SetToggleKey(keyCode)
	self.ToggleKey = resolveToggleKey(keyCode)
end

function Window:GetFlag(name)
	return self.Store:Get(name)
end

function Window:SetFlag(name, value)
	return self.Store:Set(name, value)
end

function Window:OnFlag(name, fn)
	return self.Store:OnFlag(name, fn)
end

function Window:_SchedulePersist()
	if self.Config == nil or self._destroyed then
		return
	end
	self._persistDirty = true
	if self._persistScheduled then
		return
	end
	self._persistScheduled = true
	self._persistGeneration = self._persistGeneration + 1
	local generation = self._persistGeneration
	task.delay(PERSIST_DELAY, function()
		if self._destroyed or self._persistGeneration ~= generation then
			return
		end
		self._persistScheduled = false
		self._persistDirty = false
		self.Config:SetFlags(self.Store:All())
		self.Config:Persist()
	end)
end

function Window:_PersistNow()
	if self.Config == nil then
		return false
	end
	self._persistGeneration = self._persistGeneration + 1
	self._persistScheduled = false
	self._persistDirty = false
	self.Config:SetFlags(self.Store:All())
	return self.Config:Persist()
end

function Window:SaveConfig(name)
	if self.Config == nil then
		return false
	end
	local saved = self.Config:SaveConfig(name, self.Store:All())
	if saved then
		self:_PersistNow()
	end
	return saved
end

function Window:LoadConfig(name)
	if self.Config == nil then
		return false
	end
	local snapshot = self.Config:LoadConfig(name)
	if snapshot == nil then
		return false
	end
	self.Store:Load(snapshot)
	if self._undoActive then
		self.Store:ClearHistory()
	end
	return true
end

function Window:ListConfigs()
	if self.Config == nil then
		return {}
	end
	return self.Config:ListConfigs()
end

function Window:DeleteConfig(name)
	if self.Config == nil then
		return false
	end
	local deleted = self.Config:DeleteConfig(name)
	if deleted then
		self:_PersistNow()
	end
	return deleted
end

function Window:SetMotion(preset)
	if self._destroyed then
		return self
	end
	self.Motion:SetPreset(preset)
	return self
end

function Window:EnableUndo(limit)
	if not self._destroyed then
		self.Store:EnableHistory(limit)
	end
	return self
end

function Window:DisableUndo()
	if not self._destroyed then
		self.Store:DisableHistory()
	end
	return self
end

function Window:Undo()
	if self._destroyed then
		return false
	end
	return self.Store:Undo()
end

function Window:Redo()
	if self._destroyed then
		return false
	end
	return self.Store:Redo()
end

function Window:CanUndo()
	return not self._destroyed and self.Store:CanUndo()
end

function Window:CanRedo()
	return not self._destroyed and self.Store:CanRedo()
end

function Window:ExportConfig()
	if self._destroyed then
		return nil
	end
	local configs = {}
	if self.Config ~= nil then
		local names = self.Config:ListConfigs()
		for index = 1, #names do
			local name = names[index]
			local snapshot = self.Config:LoadConfig(name)
			if snapshot ~= nil then
				configs[name] = snapshot
			end
		end
	end
	return Config.encodeText(self.Store:All(), configs)
end

function Window:ImportConfig(text, options)
	if self._destroyed then
		return false
	end
	local flags, configs = Config.decodeText(text)
	if flags == nil then
		return false
	end
	local applyFlags = true
	local applyConfigs = true
	if type(options) == "table" then
		applyFlags = options.Flags ~= false
		applyConfigs = options.Configs ~= false
	elseif options == false then
		applyFlags = false
	end
	if applyFlags then
		self.Store:Load(flags)
		if self._undoActive then
			self.Store:ClearHistory()
		end
	end
	if applyConfigs and self.Config ~= nil then
		for name, snapshot in pairs(configs) do
			self.Config:SaveConfig(name, snapshot)
		end
		self:_PersistNow()
	end
	return true
end

function Window:RegisterCommand(config)
	if self._destroyed or type(config) ~= "table" then
		return nil
	end
	if type(config.Title) ~= "string" or config.Title == "" or type(config.Run) ~= "function" then
		return nil
	end
	local record = {
		Title = config.Title,
		Desc = type(config.Desc) == "string" and config.Desc or nil,
		Icon = config.Icon,
		Run = config.Run,
	}
	local commands = self.Commands
	commands[#commands + 1] = record
	local window = self
	return {
		Remove = function()
			local index = table.find(commands, record)
			if index ~= nil then
				table.remove(commands, index)
			end
		end,
	}
end

function Window:_EnsurePalette()
	if self._palette == nil then
		self._palette = CommandPalette.new(self)
	end
	return self._palette
end

function Window:EnableCommandPalette(key)
	if self._destroyed then
		return self
	end
	self._paletteEnabled = true
	local resolved = key ~= nil and resolveKeyName(key) or self._paletteKey or Enum.KeyCode.K
	if resolved ~= false then
		self._paletteKey = resolved
	end
	return self
end

function Window:DisableCommandPalette()
	self._paletteEnabled = false
	if self._palette ~= nil then
		self._palette:Close()
	end
	return self
end

function Window:OpenCommandPalette()
	if self._destroyed then
		return false
	end
	self:_EnsurePalette():Open()
	return true
end

function Window:CloseCommandPalette()
	if self._palette ~= nil then
		self._palette:Close()
	end
end

function Window:ToggleCommandPalette()
	if self._destroyed then
		return false
	end
	local palette = self:_EnsurePalette()
	palette:Toggle()
	return palette:IsOpen()
end

function Window:IsCommandPaletteOpen()
	return self._palette ~= nil and self._palette:IsOpen()
end

function Window:CreateContextMenu(config)
	if self._destroyed then
		return nil
	end
	local menu = ContextMenu.new(self, config)
	self._contextMenus[#self._contextMenus + 1] = menu
	local menus = self._contextMenus
	local originalDestroy = menu.Destroy
	menu.Destroy = function(handled)
		if handled ~= nil and handled ~= menu then
			return nil
		end
		local index = table.find(menus, menu)
		if index ~= nil then
			table.remove(menus, index)
		end
		return originalDestroy(menu)
	end
	return menu
end

function Window:BindContextMenu(instance, config)
	if self._destroyed or instance == nil then
		return nil
	end
	local valid = pcall(function()
		return instance.InputBegan
	end)
	if not valid then
		return nil
	end
	local menu = self:CreateContextMenu(config)
	if menu == nil then
		return nil
	end
	local connection = self:_Track(instance.InputBegan:Connect(function(input, gameProcessed)
		if self._destroyed or gameProcessed or input == nil then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			menu:Open(input.Position.X, input.Position.Y)
		end
	end))
	local handle = {
		Menu = menu,
		Open = function(x, y)
			menu:Open(x, y)
		end,
		Close = function()
			menu:Close()
		end,
		Destroy = function()
			connection:Disconnect()
			menu:Destroy()
		end,
	}
	return handle
end

function Window:SetResizable(enabled)
	if self._destroyed then
		return self
	end
	self._resizable = enabled ~= false
	self.Resizable = self._resizable
	if self._resizable then
		self:_EnsureResizeHandle()
	else
		self:_EndResize()
		if self._resizeHandle ~= nil then
			if self._resizeHandle.Parent ~= nil then
				self._resizeHandle:Destroy()
			end
			self._resizeHandle = nil
		end
	end
	return self
end

function Window:GetBounds()
	local vw, vh = self:_ViewportSize()
	if vw == nil then
		return nil
	end
	local w, h = self:_BaseSize(vw, vh)
	local position = self.Root.Position
	return position.X.Offset, position.Y.Offset, w, h
end

function Window:SetBounds(x, y, width, height)
	if self._destroyed then
		return false
	end
	local vw, vh = self:_ViewportSize()
	if vw == nil then
		return false
	end
	if type(x) ~= "number" or type(y) ~= "number" or type(width) ~= "number" or type(height) ~= "number" then
		return false
	end
	if width ~= width or height ~= height or x ~= x or y ~= y then
		return false
	end
	width = math.clamp(width, 320, 4096)
	height = math.clamp(height, 220, 4096)
	self.Root.Size = UDim2.fromOffset(width, height)
	self._centerPending = false
	self:_ApplyFit(false)
	self.Root.Position = UDim2.fromOffset(x, y)
	self:_ApplyFit(false)
	self:_StoreBounds()
	return true
end

function Window:Dock(zone)
	if self._destroyed then
		return false
	end
	local vw, vh = self:_ViewportSize()
	if vw == nil then
		return false
	end
	local key = type(zone) == "string" and string.lower(zone) or "center"
	local margin = 8
	local gap = 4
	local x, y, w, h
	if key == "left" then
		x = margin
		y = margin
		w = (vw - margin * 2 - gap) / 2
		h = vh - margin * 2
	elseif key == "right" then
		w = (vw - margin * 2 - gap) / 2
		x = vw - margin - w
		y = margin
		h = vh - margin * 2
	elseif key == "top" then
		x = margin
		y = margin
		w = vw - margin * 2
		h = (vh - margin * 2 - gap) / 2
	elseif key == "bottom" then
		x = margin
		w = vw - margin * 2
		h = (vh - margin * 2 - gap) / 2
		y = vh - margin - h
	elseif key == "full" then
		x = margin
		y = margin
		w = vw - margin * 2
		h = vh - margin * 2
	else
		w = 760
		h = 520
		x = (vw - w) / 2
		y = (vh - h) / 2
	end
	self.Root.Size = UDim2.fromOffset(math.clamp(w, 320, 4096), math.clamp(h, 220, 4096))
	self._centerPending = false
	self:_ApplyFit(false)
	self.Root.Position = UDim2.fromOffset(x, y)
	self:_ApplyFit(false)
	self:_StoreBounds()
	return true
end

function Window:OnOpen(fn)
	return self._onOpen:Connect(fn)
end

function Window:OnClose(fn)
	return self._onClose:Connect(fn)
end

function Window:OnDestroy(fn)
	return self._onDestroy:Connect(fn)
end

function Window._GetActiveFocus()
	if activeWindow ~= nil and not activeWindow._destroyed then
		return activeWindow, activeWindow._fCur
	end
	return nil, nil
end

function Window._RestoreFocus(window, item)
	if item == nil or window == nil or window._destroyed or not window._open then
		return false
	end
	if window._fCur ~= nil then
		return false
	end
	if table.find(window._fItems, item) == nil or not window:_IsFocusable(item) then
		return false
	end
	window:_SetFocus(item)
	return true
end

function Window:_AddFocus(visual, activate, key, tail)
	local item = { v = visual, a = activate, k = key, t = tail == true }
	local items = self._fItems
	items[#items + 1] = item
	return item
end

function Window:_DisableFocus(item, disabled)
	if item == nil then
		return
	end
	item.d = disabled == true
	if item.d and self._fCur == item then
		self:_BlurFocus()
	end
end

function Window:_RemoveFocus(item)
	if item == nil then
		return
	end
	local items = self._fItems
	local index = table.find(items, item)
	if index ~= nil then
		table.remove(items, index)
	end
	if self._fCur == item then
		self:_BlurFocus()
	end
end

function Window:_SetFocus(item)
	self._fCur = item
	local stroke = self._fStroke
	if stroke ~= nil and item ~= nil then
		stroke.Parent = item.v
		stroke.Enabled = true
	end
end

function Window:_BlurFocus()
	local current = self._fCur
	if current == nil then
		return
	end
	self._fCur = nil
	local stroke = self._fStroke
	if stroke ~= nil then
		stroke.Enabled = false
		stroke.Parent = self.Root
	end
end

function Window:_ValidateFocus()
	local current = self._fCur
	if current ~= nil and not isFocusable(current, self.Root) then
		self:_BlurFocus()
	end
end

function Window:_IsFocusable(item)
	return isFocusable(item, self.Root)
end

function Window:_MoveFocus(direction)
	local available = {}
	local tails = {}
	local items = self._fItems
	for index = 1, #items do
		local item = items[index]
		if isFocusable(item, self.Root) then
			if item.t then
				tails[#tails + 1] = item
			else
				available[#available + 1] = item
			end
		end
	end
	for index = 1, #tails do
		available[#available + 1] = tails[index]
	end
	local count = #available
	if count == 0 then
		self:_BlurFocus()
		return
	end
	local position = table.find(available, self._fCur)
	local target
	if position == nil then
		target = direction > 0 and 1 or count
	else
		target = (position - 1 + direction) % count + 1
	end
	self:_SetFocus(available[target])
end

function Window:_ActivateFocus()
	local item = self._fCur
	if item ~= nil and isFocusable(item, self.Root) and item.a ~= nil then
		item.a()
	end
end

function Window:_HandleFocusInput(input)
	local uis = self._uis
	if uis == nil then
		return
	end
	if uis:GetFocusedTextBox() ~= nil or Layer.hasDialog() then
		self:_BlurFocus()
		return
	end
	if self.Overlay ~= nil and self.Overlay:IsOpen() then
		if self.Overlay:_HandleKey(input) then
			return
		end
		self:_BlurFocus()
		return
	end
	local key = input.KeyCode
	local item = self._fCur
	if item ~= nil and isFocusable(item, self.Root) and item.k ~= nil and item.k(key, input) then
		return
	end
	if key == Enum.KeyCode.Escape then
		self:_BlurFocus()
		return
	end
	if key == Enum.KeyCode.Tab then
		local reverse = uis:IsKeyDown(Enum.KeyCode.LeftShift) or uis:IsKeyDown(Enum.KeyCode.RightShift)
		self:_MoveFocus(reverse and -1 or 1)
	elseif key == Enum.KeyCode.Return or key == Enum.KeyCode.KeypadEnter or key == Enum.KeyCode.Space then
		self:_ActivateFocus()
	end
end

function Window:_AddSearchEntry(entry)
	if entry == nil then
		return
	end
	self.SearchEntries[#self.SearchEntries + 1] = entry
end

function Window:_RemoveSearchEntry(entry)
	local entries = self.SearchEntries
	local index = table.find(entries, entry)
	if index ~= nil then
		table.remove(entries, index)
	end
end

function Window:Destroy()
	if self._destroyed then
		return
	end
	self._destroyed = true
	self._open = false
	local registryIndex = table.find(windows, self)
	if registryIndex ~= nil then
		table.remove(windows, registryIndex)
	end
	if self.Instance ~= nil then
		self.Instance.DisplayOrder = 10
	end
	self:_BlurFocus()
	if activeWindow == self then
		activeWindow = nil
		selectFallbackWindow()
	end
	self._closeToken = self._closeToken + 1
	self:_CancelTween()
	self:_EndDrag()
	self:_EndResize()
	KeyCapture.cancelScope(1, self)

	if self._palette ~= nil then
		Util.safeCall(self._palette.Destroy, self._palette)
		self._palette = nil
	end
	local menus = self._contextMenus
	for index = #menus, 1, -1 do
		local menu = menus[index]
		menus[index] = nil
		if menu ~= nil then
			Util.safeCall(menu.Destroy, menu)
		end
	end
	table.clear(menus)
	self.Commands = {}

	if self.Overlay ~= nil then
		Util.safeCall(self.Overlay.Destroy, self.Overlay)
	end

	local tabs = {}
	for index = 1, #self.Tabs do
		tabs[index] = self.Tabs[index]
	end
	for index = 1, #tabs do
		local tab = tabs[index]
		if tab ~= nil and type(tab.Destroy) == "function" then
			Util.safeCall(tab.Destroy, tab)
		end
	end
	self.Tabs = {}
	self.SearchEntries = {}
	self.SelectedTab = nil

	if self.Sidebar ~= nil then
		Util.safeCall(self.Sidebar.Destroy, self.Sidebar)
		self.Sidebar = nil
	end

	local openButton = self.OpenButton
	self.OpenButton = nil
	if openButton ~= nil then
		Util.safeCall(openButton.Destroy, openButton)
	end

	local connections = self._connections
	for index = #connections, 1, -1 do
		local connection = connections[index]
		connections[index] = nil
		if connection ~= nil then
			connection:Disconnect()
		end
	end
	table.clear(connections)

	if self._cameraSignalConn ~= nil then
		self._cameraSignalConn:Disconnect()
		self._cameraSignalConn = nil
	end
	self._cameraConn = nil

	if self._storeConn ~= nil then
		self._storeConn:Disconnect()
		self._storeConn = nil
	end
	self._onOpen:DisconnectAll()
	self._onClose:DisconnectAll()

	if self.Config ~= nil then
		self._persistGeneration = self._persistGeneration + 1
		self._persistScheduled = false
		if self._persistDirty then
			self._persistDirty = false
			self.Config:SetFlags(self.Store:All())
			self.Config:Persist()
		end
	end

	self.Instance:Destroy()
	self.Store:Destroy()

	self._onDestroy:Fire()
	self._onDestroy:DisconnectAll()
end

return Window
