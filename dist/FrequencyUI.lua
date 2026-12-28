local __modules = {}
local __cache = {}
local __loaded = {}

local function __require(name)
	if __loaded[name] then
		return __cache[name]
	end
	local loader = __modules[name]
	if not loader then
		error("module not found: " .. name, 2)
	end
	__loaded[name] = true
	__cache[name] = loader(__require)
	return __cache[name]
end

__modules["Init"] = function(__require)
-- Init: public entry point for Frequency UI.
local Window = __require("UI.Window")
local Notify = __require("Overlays.Notify")
local Dialog = __require("Overlays.Dialog")
local Layer = __require("Overlays.Layer")
local Icons = __require("Core.Icons")
local Theme = __require("Core.Theme")
local Util = __require("Core.Util")

local Frequency = {
	Version = "1.0.0",
	windows = {},
	theme = nil,
	lowPower = false,
}

local function removeWindow(windows, target)
	local index = table.find(windows, target)
	if index ~= nil then
		table.remove(windows, index)
	end
end

function Frequency:CreateWindow(config)
	local window = Window.new(config or {})
	self.windows[#self.windows + 1] = window
	self.theme = window.Theme
	self.lowPower = window.LowPower
	window:OnDestroy(function()
		removeWindow(self.windows, window)
	end)
	return window
end

function Frequency:Notify(config)
	local theme = self.theme or Theme.new("Carbon")
	return Notify.show(config, theme, self.lowPower)
end

function Frequency:Dialog(config)
	local theme = self.theme or Theme.new("Carbon")
	return Dialog.show(config, theme, self.lowPower)
end

function Frequency:RegisterIcons(map)
	Icons.register(map)
end

function Frequency:Destroy()
	local windows = {}
	for index = 1, #self.windows do
		windows[index] = self.windows[index]
	end
	table.clear(self.windows)
	for index = 1, #windows do
		local window = windows[index]
		if window ~= nil and type(window.Destroy) == "function" then
			Util.safeCall(window.Destroy, window)
		end
	end
	Layer.destroy()
	self.theme = nil
	self.lowPower = false
end

return Frequency
end

__modules["UI.Window"] = function(__require)
-- Window: ScreenGui, panel with corner brackets, titlebar, drag, viewport fit,
-- open/close lifecycle, tabs/sidebar, flags/config persistence and destroy.
local Signal = __require("Core.Signal")
local Util = __require("Core.Util")
local Theme = __require("Core.Theme")
local Store = __require("Core.Store")
local Config = __require("Core.Config")
local Motion = __require("Core.Motion")
local New = __require("Core.New")
local Host = __require("Core.Host")
local Icons = __require("Core.Icons")
local OpenButton = __require("UI.OpenButton")
local Overlay = __require("UI.Overlay")
local Sidebar = __require("UI.Sidebar")
local Tab = __require("UI.Tab")

local Window = {}
Window.__index = Window

local PERSIST_DELAY = 0.4
local VIEWPORT_MARGIN = 32
local EDGE_MARGIN = 8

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
	end
	local lowPower = config.LowPower == true
	local themeName = config.Theme
	if themeName == nil then
		themeName = "Carbon"
	end
	local theme = Theme.new(themeName, config.Accent)
	local motion = Motion.new(lowPower)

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
			ImageColor3 = theme.TextPrimary,
			ImageTransparency = theme.TextPrimaryTransparency,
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
		BackgroundTransparency = 1,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
		TextSize = theme.TextSmall,
		TextColor3 = theme.TextSecondary,
		TextTransparency = theme.TextSecondaryTransparency,
		Text = tostring(version),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 2,
	})

	local closeButton = New("TextButton", {
		Name = "CloseButton",
		Size = UDim2.fromOffset(28, 28),
		Position = UDim2.new(1, -10, 0, 10),
		AnchorPoint = Vector2.new(1, 0),
		BackgroundColor3 = theme.ControlColor,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 3,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusSmall),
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

	local titlebar = New("Frame", {
		Name = "Titlebar",
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(1, 0, 0, titlebarHeight),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 1,
	}, {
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

	-- Corner brackets sit 2 px outside the panel and scale with it.
	local bracketSpecs = {
		{
			Name = "BracketTL",
			AnchorPoint = Vector2.new(0, 0),
			Position = UDim2.fromOffset(-2, -2),
			BarAnchor = Vector2.new(0, 0),
			BarPosition = UDim2.fromScale(0, 0),
		},
		{
			Name = "BracketTR",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, 2, 0, -2),
			BarAnchor = Vector2.new(1, 0),
			BarPosition = UDim2.fromScale(1, 0),
		},
		{
			Name = "BracketBL",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, -2, 1, 2),
			BarAnchor = Vector2.new(0, 1),
			BarPosition = UDim2.fromScale(0, 1),
		},
		{
			Name = "BracketBR",
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, 2, 1, 2),
			BarAnchor = Vector2.new(1, 1),
			BarPosition = UDim2.fromScale(1, 1),
		},
	}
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
		body,
		overlayFrame,
	}
	for index = 1, #bracketSpecs do
		local spec = bracketSpecs[index]
		panelChildren[#panelChildren + 1] = New("Frame", {
			Name = spec.Name,
			Size = UDim2.fromOffset(14, 14),
			AnchorPoint = spec.AnchorPoint,
			Position = spec.Position,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ZIndex = 10,
		}, {
			New("Frame", {
				Name = "Horizontal",
				Size = UDim2.fromOffset(14, 2),
				AnchorPoint = spec.BarAnchor,
				Position = spec.BarPosition,
				BackgroundColor3 = theme.TextPrimary,
				BackgroundTransparency = 0.1,
				BorderSizePixel = 0,
				ZIndex = 10,
			}),
			New("Frame", {
				Name = "Vertical",
				Size = UDim2.fromOffset(2, 14),
				AnchorPoint = spec.BarAnchor,
				Position = spec.BarPosition,
				BackgroundColor3 = theme.TextPrimary,
				BackgroundTransparency = 0.1,
				BorderSizePixel = 0,
				ZIndex = 10,
			}),
		})
	end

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
		SelectedTab = nil,
		CapturingKey = false,
		OpenButton = nil,

		_open = false,
		_destroyed = false,
		_baseFit = 1,
		_closeToken = 0,
		_tween = nil,
		_tweenConn = nil,
		_connections = {},
		_drag = nil,
		_dragConnections = {},
		_persistGeneration = 0,
		_persistDirty = false,
		_storeConn = nil,
		_closeButton = closeButton,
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
		closeButton.BackgroundTransparency = theme.ControlTransparency
	end))
	window:_Track(closeButton.MouseLeave:Connect(function()
		closeButton.BackgroundTransparency = 1
	end))
	window:_Track(closeButton.Activated:Connect(function()
		window:Close()
	end))

	window:_Track(dragArea.InputBegan:Connect(function(input)
		window:_BeginDrag(input)
	end))

	window:_Track(uis.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then
			return
		end
		if window._destroyed or window.CapturingKey then
			return
		end
		local currentKey = window.ToggleKey
		if currentKey == false or currentKey == nil then
			return
		end
		if input.KeyCode ~= currentKey then
			return
		end
		window:Toggle()
	end))

	local camera = workspace.CurrentCamera
	if camera ~= nil then
		window:_Track(camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			window:_ApplyFit(false)
		end))
	end

	if cfg ~= nil then
		window._storeConn = store:OnChanged(function()
			if window._destroyed then
				return
			end
			cfg:SetFlags(store:All())
			window:_SchedulePersist()
		end)
	end

	window:_ApplyFit(true)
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

function Window:_ApplyFit(center)
	local fit = self:_ComputeFit()
	self._baseFit = fit
	self:_CancelTween()
	self.Scale.Scale = fit
	if not self._open then
		self.Root.Visible = false
	end

	local vw, vh = self:_ViewportSize()
	if vw == nil then
		if center then
			self.Root.Position = UDim2.fromOffset(0, 0)
		end
		return
	end

	local x, y
	if center then
		local w, h = self:_BaseSize(vw, vh)
		x = (vw - w * fit) / 2
		y = (vh - h * fit) / 2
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
		if movedType ~= Enum.UserInputType.MouseMovement and movedType ~= Enum.UserInputType.Touch then
			return
		end
		local moved = inputObject.Position
		local x = drag.startX + (moved.X - drag.pointerX)
		local y = drag.startY + (moved.Y - drag.pointerY)
		x, y = self:_Clamp(x, y)
		self.Root.Position = UDim2.fromOffset(x, y)
	end)
	local ended = self._uis.InputEnded:Connect(function(inputObject)
		local endedType = inputObject.UserInputType
		if endedType == Enum.UserInputType.MouseButton1 or endedType == Enum.UserInputType.Touch then
			self:_EndDrag()
		end
	end)
	local connections = self._dragConnections
	connections[#connections + 1] = changed
	connections[#connections + 1] = ended
end

function Window:Open()
	if self._destroyed or self._open then
		return
	end
	self._open = true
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
	self._closeToken = self._closeToken + 1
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
		return tab
	end

	if self.Overlay ~= nil then
		self.Overlay:Close()
	end

	local previous = self.SelectedTab
	if previous ~= nil and previous.Scroller ~= nil then
		previous.Scroller.Visible = false
	end
	if tab.Scroller ~= nil then
		tab.Scroller.Visible = true
	end

	if self.Sidebar ~= nil then
		self.Sidebar:SetActive(tab)
	end
	self.SelectedTab = tab
	return tab
end

function Window:SetToggleKey(keyCode)
	self.ToggleKey = keyCode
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
	self._persistGeneration = self._persistGeneration + 1
	local generation = self._persistGeneration
	self._persistDirty = true
	task.delay(PERSIST_DELAY, function()
		if self._destroyed then
			return
		end
		if self._persistGeneration ~= generation then
			return
		end
		self._persistDirty = false
		self.Config:Persist()
	end)
end

function Window:_PersistNow()
	if self.Config == nil then
		return false
	end
	self._persistGeneration = self._persistGeneration + 1
	self._persistDirty = false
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

function Window:OnOpen(fn)
	return self._onOpen:Connect(fn)
end

function Window:OnClose(fn)
	return self._onClose:Connect(fn)
end

function Window:OnDestroy(fn)
	return self._onDestroy:Connect(fn)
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
	self._closeToken = self._closeToken + 1
	self:_CancelTween()
	self:_EndDrag()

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

	if self._storeConn ~= nil then
		self._storeConn:Disconnect()
		self._storeConn = nil
	end
	self._onOpen:DisconnectAll()
	self._onClose:DisconnectAll()

	if self.Config ~= nil then
		self._persistGeneration = self._persistGeneration + 1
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
end

__modules["Core.Signal"] = function(__require)
local Util = __require("Core.Util")

local Signal = {}
Signal.__index = Signal

function Signal.new()
	return setmetatable({
		_listeners = {},
	}, Signal)
end

function Signal:_remove(connection)
	local index = connection._index
	connection._index = nil
	local listeners = self._listeners
	if not index or listeners[index] ~= connection then
		return
	end
	table.remove(listeners, index)
	for position = index, #listeners do
		listeners[position]._index = position
	end
end

function Signal:_add(fn, once)
	if type(fn) ~= "function" then
		error("Signal listener must be a function", 2)
	end
	local listeners = self._listeners
	local connection = {
		Connected = true,
		_fn = fn,
		_once = once,
		_signal = self,
		_index = #listeners + 1,
	}
	listeners[connection._index] = connection

	function connection.Disconnect()
		if not connection.Connected then
			return
		end
		connection.Connected = false
		connection._fn = nil
		local signal = connection._signal
		connection._signal = nil
		if signal then
			signal:_remove(connection)
		end
	end

	return connection
end

function Signal:Connect(fn)
	return self:_add(fn, false)
end

function Signal:Once(fn)
	return self:_add(fn, true)
end

function Signal:Fire(...)
	local listeners = self._listeners
	local count = #listeners
	if count == 0 then
		return
	end
	local snapshot = table.create(count)
	for index = 1, count do
		snapshot[index] = listeners[index]
	end
	for index = 1, count do
		local connection = snapshot[index]
		if connection.Connected then
			local fn = connection._fn
			if connection._once then
				connection.Disconnect()
			end
			Util.safeCall(fn, ...)
		end
	end
end

function Signal:DisconnectAll()
	local listeners = self._listeners
	if #listeners == 0 then
		return
	end
	self._listeners = {}
	for index = 1, #listeners do
		local connection = listeners[index]
		connection.Connected = false
		connection._fn = nil
		connection._signal = nil
		connection._index = nil
	end
end

return Signal
end

__modules["Core.Util"] = function(__require)
local Util = {}

function Util.clamp(value, min, max)
	if value < min then
		return min
	elseif value > max then
		return max
	end
	return value
end

function Util.roundTo(value, decimals)
	local multiplier = 10 ^ (decimals or 3)
	return math.floor(value * multiplier + 0.5) / multiplier
end

function Util.snap(value, min, max, step)
	if step == nil or step <= 0 then
		step = 1
	end
	local clamped = Util.clamp(value, min, max)
	local steps = math.floor((clamped - min) / step + 0.5)
	local snapped = Util.clamp(min + steps * step, min, max)
	return Util.roundTo(snapped, 6)
end

local function deepEqual(a, b, seen)
	if rawequal(a, b) then
		return true
	end
	local kindA = typeof(a)
	local kindB = typeof(b)
	if kindA == "Color3" or kindB == "Color3" then
		if kindA == "Color3" and kindB == "Color3" then
			return a.R == b.R and a.G == b.G and a.B == b.B
		end
		return false
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	local mapped = seen[a]
	if mapped then
		if mapped[b] then
			return true
		end
		mapped[b] = true
	else
		seen[a] = { [b] = true }
	end
	for key, item in pairs(a) do
		if not deepEqual(item, b[key], seen) then
			return false
		end
	end
	for key in pairs(b) do
		if a[key] == nil then
			return false
		end
	end
	return true
end

function Util.deepEqual(a, b)
	return deepEqual(a, b, {})
end

function Util.copy(t)
	if type(t) ~= "table" then
		return t
	end
	local result = {}
	for key, value in pairs(t) do
		result[key] = value
	end
	return result
end

function Util.safeCall(fn, ...)
	local results = table.pack(pcall(fn, ...))
	if not results[1] then
		warn("[Frequency] " .. tostring(results[2]))
		return false
	end
	return true, table.unpack(results, 2, results.n)
end

function Util.formatNumber(value)
	if type(value) ~= "number" then
		return tostring(value)
	end
	if value ~= value or value == math.huge or value == -math.huge then
		return tostring(value)
	end
	local rounded = Util.roundTo(value, 3)
	if rounded == 0 then
		rounded = 0
	end
	if rounded == math.floor(rounded) then
		return string.format("%.0f", rounded)
	end
	local text = string.format("%.3f", rounded)
	text = string.gsub(text, "0+$", "")
	text = string.gsub(text, "%.$", "")
	return text
end

function Util.keyName(value)
	if value == nil then
		return nil
	end
	if type(value) == "string" then
		return value
	end
	if type(value) == "table" or type(value) == "userdata" then
		local ok, name = pcall(function()
			return value.Name
		end)
		if ok and name ~= nil then
			return tostring(name)
		end
	end
	return nil
end

function Util.trim(s)
	if type(s) ~= "string" then
		return s
	end
	return (string.match(s, "^%s*(.-)%s*$"))
end

function Util.contrastColor(color)
	local luminance = 0.2126 * color.R + 0.7152 * color.G + 0.0722 * color.B
	if luminance > 0.5 then
		return Color3.fromRGB(11, 12, 14)
	end
	return Color3.new(1, 1, 1)
end

return Util
end

__modules["Core.Theme"] = function(__require)
-- Carbon/Snow token tables for Frequency UI (spec section 6).
-- Pure core module: Roblox datatypes are only touched inside functions so
-- unit tests can run under luau.exe with the Shim installed.
local Util = __require("Core.Util")

local Theme = {}

local STATUS = {
	Success = { 48, 209, 88 },
	Warning = { 255, 214, 10 },
	Error = { 255, 69, 58 },
	Info = { 10, 132, 255 },
}

local PALETTES = {
	Carbon = {
		Accent = { 255, 255, 255 },
		Window = { 11, 12, 14 },
		WindowTransparency = 0.12,
		Stroke = { 255, 255, 255 },
		StrokeTransparency = 0.86,
		Surface = { 255, 255, 255 },
		SurfaceTransparency = 0.94,
		Control = { 255, 255, 255 },
		ControlTransparency = 0.93,
		ControlHoverTransparency = 0.89,
		Track = { 255, 255, 255 },
		TrackTransparency = 0.86,
		Popover = { 15, 16, 19 },
		PopoverTransparency = 0.02,
		PopoverStrokeTransparency = 0.86,
		Text = { 255, 255, 255 },
		TextPrimaryTransparency = 0,
		TextSecondaryTransparency = 0.38,
		TextMutedTransparency = 0.55,
	},
	Snow = {
		Accent = { 11, 12, 14 },
		Window = { 242, 243, 245 },
		WindowTransparency = 0.04,
		Stroke = { 11, 12, 14 },
		StrokeTransparency = 0.86,
		Surface = { 0, 0, 0 },
		SurfaceTransparency = 0.955,
		Control = { 0, 0, 0 },
		ControlTransparency = 0.94,
		ControlHoverTransparency = 0.90,
		Track = { 0, 0, 0 },
		TrackTransparency = 0.85,
		Popover = { 255, 255, 255 },
		PopoverTransparency = 0,
		PopoverStrokeTransparency = 0.86,
		Text = { 11, 12, 14 },
		TextPrimaryTransparency = 0,
		TextSecondaryTransparency = 0.38,
		TextMutedTransparency = 0.55,
	},
}

local function rgb(channels)
	return Color3.fromRGB(channels[1], channels[2], channels[3])
end

function Theme.list()
	return { "Carbon", "Snow" }
end

function Theme.new(name, accent)
	local key = name
	if type(key) ~= "string" or PALETTES[key] == nil then
		if key ~= nil then
			warn("[Frequency] unknown theme '" .. tostring(key) .. "', falling back to Carbon")
		end
		key = "Carbon"
	end

	local p = PALETTES[key]
	local accentColor = rgb(p.Accent)
	if accent ~= nil and typeof(accent) == "Color3" then
		accentColor = accent
	end

	local textColor = rgb(p.Text)

	return {
		Name = key,
		Accent = accentColor,
		OnAccent = Util.contrastColor(accentColor),

		WindowColor = rgb(p.Window),
		WindowTransparency = p.WindowTransparency,
		StrokeColor = rgb(p.Stroke),
		StrokeTransparency = p.StrokeTransparency,
		SurfaceColor = rgb(p.Surface),
		SurfaceTransparency = p.SurfaceTransparency,
		ControlColor = rgb(p.Control),
		ControlTransparency = p.ControlTransparency,
		ControlHoverTransparency = p.ControlHoverTransparency,
		TrackColor = rgb(p.Track),
		TrackTransparency = p.TrackTransparency,
		PopoverColor = rgb(p.Popover),
		PopoverTransparency = p.PopoverTransparency,
		PopoverStrokeTransparency = p.PopoverStrokeTransparency,

		TextPrimary = textColor,
		TextPrimaryTransparency = p.TextPrimaryTransparency,
		TextSecondary = textColor,
		TextSecondaryTransparency = p.TextSecondaryTransparency,
		TextMuted = textColor,
		TextMutedTransparency = p.TextMutedTransparency,

		Success = rgb(STATUS.Success),
		Warning = rgb(STATUS.Warning),
		Error = rgb(STATUS.Error),
		Info = rgb(STATUS.Info),
		ScrimColor = Color3.fromRGB(0, 0, 0),
		ScrimTransparency = 0.45,

		RadiusWindow = 20,
		RadiusCard = 14,
		RadiusRow = 12,
		RadiusControl = 10,
		RadiusSmall = 8,
		RadiusPill = 999,
		FontFamily = "rbxasset://fonts/families/GothamSSm.json",
		TextTitle = 16,
		TextHeading = 13,
		TextLabel = 14,
		TextBody = 13,
		TextSmall = 12,
		TitlebarHeight = 48,
		SidebarWidth = 208,
		RowHeight = 56,
		RowCompactHeight = 44,
		SectionPadding = 10,
		SectionGap = 10,
		ElementGap = 6,
		ContentPadding = 16,
		MotionFast = 0.12,
		MotionNormal = 0.18,
	}
end

return Theme
end

__modules["Core.Store"] = function(__require)
local Signal = __require("Core.Signal")
local Util = __require("Core.Util")

local Store = {}
Store.__index = Store

function Store.new()
	return setmetatable({
		_flags = {},
		_flagSignals = {},
		_changed = Signal.new(),
	}, Store)
end

function Store:Get(flag)
	return self._flags[flag]
end

function Store:Has(flag)
	return self._flags[flag] ~= nil
end

function Store:Set(flag, value)
	local flags = self._flags
	local current = flags[flag]
	if Util.deepEqual(current, value) then
		return false
	end
	flags[flag] = value
	local signal = self._flagSignals[flag]
	if signal ~= nil then
		signal:Fire(value, current)
	end
	self._changed:Fire(flag, value, current)
	return true
end

function Store:All()
	return Util.copy(self._flags)
end

function Store:Load(snapshot)
	if type(snapshot) ~= "table" then
		return
	end
	for flag, value in pairs(snapshot) do
		self:Set(flag, value)
	end
end

function Store:OnFlag(flag, fn)
	local signal = self._flagSignals[flag]
	if signal == nil then
		signal = Signal.new()
		self._flagSignals[flag] = signal
	end
	return signal:Connect(fn)
end

function Store:OnChanged(fn)
	return self._changed:Connect(fn)
end

function Store:Destroy()
	for _, signal in pairs(self._flagSignals) do
		signal:DisconnectAll()
	end
	self._flagSignals = {}
	self._changed:DisconnectAll()
end

return Store
end

__modules["Core.Config"] = function(__require)
local JSON = __require("Core.JSON")
local Util = __require("Core.Util")

local Config = {}
Config.__index = Config

local function isFinite(value)
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function encodeValue(value, stack)
	if typeof(value) == "Color3" then
		return { __type = "Color3", r = value.R, g = value.G, b = value.B }
	end
	if type(value) ~= "table" then
		return value
	end
	if stack[value] then
		error("cannot encode circular table", 0)
	end
	stack[value] = true
	local result = {}
	for key, item in pairs(value) do
		result[key] = encodeValue(item, stack)
	end
	stack[value] = nil
	return result
end

local function decodeValue(value)
	local kind = type(value)
	if kind == "table" then
		if value.__type == "Color3" then
			local r, g, b = value.r, value.g, value.b
			if isFinite(r) and isFinite(g) and isFinite(b)
				and r >= 0 and r <= 1 and g >= 0 and g <= 1 and b >= 0 and b <= 1 then
				return true, Color3.new(r, g, b)
			end
			return false, nil
		end
		local result = {}
		for key, item in pairs(value) do
			local ok, decoded = decodeValue(item)
			if ok then
				result[key] = decoded
			end
		end
		return true, result
	elseif kind == "number" then
		if not isFinite(value) then
			return false, nil
		end
		return true, value
	elseif kind == "string" or kind == "boolean" then
		return true, value
	end
	return false, nil
end

local function decodeRoot(root)
	local flags = {}
	local configs = {}
	if type(root) ~= "table" then
		return flags, configs
	end
	if type(root.flags) == "table" then
		for key, value in pairs(root.flags) do
			local ok, decoded = decodeValue(value)
			if ok then
				flags[key] = decoded
			end
		end
	end
	if type(root.configs) == "table" then
		for name, snapshot in pairs(root.configs) do
			if type(name) == "string" and name ~= "" and typeof(snapshot) == "table" then
				local ok, decoded = decodeValue(snapshot)
				if ok and typeof(decoded) == "table" then
					configs[name] = decoded
				end
			end
		end
	end
	return flags, configs
end

function Config.new(opts)
	if type(opts) ~= "table" then
		opts = {}
	end
	local folder = opts.folder
	local path = nil
	if type(folder) == "string" and folder ~= "" then
		path = "Frequency/" .. folder .. ".json"
	end
	local self = setmetatable({
		path = path,
		_flags = {},
		_configs = {},
		_read = type(opts.read) == "function" and opts.read or nil,
		_write = type(opts.write) == "function" and opts.write or nil,
	}, Config)
	if path ~= nil and self._read ~= nil then
		local ok, content = pcall(self._read, path)
		if ok and type(content) == "string" then
			local root = JSON.decode(content)
			if type(root) == "table" then
				self._flags, self._configs = decodeRoot(root)
			end
		end
	end
	return self
end

function Config:GetFlags()
	return Util.copy(self._flags)
end

function Config:SetFlags(flags)
	if typeof(flags) ~= "table" then
		self._flags = {}
		return
	end
	self._flags = Util.copy(flags)
end

function Config:SaveConfig(name, flags)
	if type(name) ~= "string" or name == "" then
		return false
	end
	if typeof(flags) ~= "table" then
		return false
	end
	self._configs[name] = Util.copy(flags)
	return true
end

function Config:LoadConfig(name)
	if type(name) ~= "string" or name == "" then
		return nil
	end
	local snapshot = self._configs[name]
	if typeof(snapshot) ~= "table" then
		return nil
	end
	return Util.copy(snapshot)
end

function Config:ListConfigs()
	local names = {}
	for name in pairs(self._configs) do
		names[#names + 1] = name
	end
	table.sort(names)
	return names
end

function Config:DeleteConfig(name)
	if type(name) ~= "string" or name == "" then
		return false
	end
	if self._configs[name] == nil then
		return false
	end
	self._configs[name] = nil
	return true
end

function Config:Persist()
	if self.path == nil or self._write == nil then
		return false
	end
	local encodeOk, content = pcall(JSON.encode, {
		version = 1,
		flags = encodeValue(self._flags, {}),
		configs = encodeValue(self._configs, {}),
	})
	if not encodeOk or type(content) ~= "string" then
		return false
	end
	local writeOk, written = pcall(self._write, self.path, content)
	if not writeOk or not written then
		return false
	end
	return true
end

return Config
end

__modules["Core.JSON"] = function(__require)
local JSON = {}

local MAX_DEPTH = 256
local NUMBER_FORMAT = "%.14g"

local ENCODE_ESCAPES = {
	['"'] = '\\"',
	["\\"] = "\\\\",
	["\b"] = "\\b",
	["\f"] = "\\f",
	["\n"] = "\\n",
	["\r"] = "\\r",
	["\t"] = "\\t",
}

local DECODE_ESCAPES = {
	['"'] = '"',
	["\\"] = "\\",
	["/"] = "/",
	b = "\b",
	f = "\f",
	n = "\n",
	r = "\r",
	t = "\t",
}

local function encodeError(message)
	error("JSON encode error: " .. message, 0)
end

local function encodeString(value)
	local escaped = string.gsub(value, '[%c"\\]', function(char)
		local mapped = ENCODE_ESCAPES[char]
		if mapped then
			return mapped
		end
		return string.format("\\u%04x", string.byte(char))
	end)
	return '"' .. escaped .. '"'
end

local function encodeNumber(value)
	if value ~= value or value == math.huge or value == -math.huge then
		encodeError("cannot encode non-finite number")
	end
	if value == 0 then
		return "0"
	end
	return string.format(NUMBER_FORMAT, value)
end

local encodeValue

local function encodeTable(value, pretty, indent, stack, depth)
	if stack[value] then
		encodeError("cannot encode circular table")
	end
	if depth > MAX_DEPTH then
		encodeError("table nested too deeply")
	end
	stack[value] = true

	local count = 0
	local maxIndex = 0
	local isArray = true
	for key in pairs(value) do
		count += 1
		if isArray then
			if type(key) == "number" and key >= 1 and key == math.floor(key) then
				if key > maxIndex then
					maxIndex = key
				end
			else
				isArray = false
			end
		end
	end

	local result
	if count == 0 then
		result = "{}"
	elseif isArray and maxIndex == count then
		local parts = table.create(count)
		for index = 1, count do
			parts[index] = encodeValue(value[index], pretty, indent + 1, stack, depth + 1)
		end
		if pretty then
			local innerPad = string.rep("  ", indent + 1)
			result = "[\n" .. innerPad .. table.concat(parts, ",\n" .. innerPad) .. "\n" .. string.rep("  ", indent) .. "]"
		else
			result = "[" .. table.concat(parts, ",") .. "]"
		end
	else
		local entries = {}
		local entryCount = 0
		for key in pairs(value) do
			local keyType = type(key)
			if keyType == "string" then
				entryCount += 1
				entries[entryCount] = { key = key, text = key }
			elseif keyType == "number" then
				entryCount += 1
				entries[entryCount] = { key = key, text = encodeNumber(key) }
			else
				encodeError("cannot encode table key of type " .. keyType)
			end
		end
		table.sort(entries, function(a, b)
			return a.text < b.text
		end)
		local parts = table.create(entryCount)
		if pretty then
			local innerPad = string.rep("  ", indent + 1)
			for index = 1, entryCount do
				local entry = entries[index]
				parts[index] = innerPad .. encodeString(entry.text) .. ": " .. encodeValue(value[entry.key], pretty, indent + 1, stack, depth + 1)
			end
			result = "{\n" .. table.concat(parts, ",\n") .. "\n" .. string.rep("  ", indent) .. "}"
		else
			for index = 1, entryCount do
				local entry = entries[index]
				parts[index] = encodeString(entry.text) .. ":" .. encodeValue(value[entry.key], pretty, indent + 1, stack, depth + 1)
			end
			result = "{" .. table.concat(parts, ",") .. "}"
		end
	end

	stack[value] = nil
	return result
end

encodeValue = function(value, pretty, indent, stack, depth)
	local kind = type(value)
	if kind == "string" then
		return encodeString(value)
	elseif kind == "number" then
		return encodeNumber(value)
	elseif kind == "boolean" then
		return value and "true" or "false"
	elseif kind == "table" then
		return encodeTable(value, pretty, indent, stack, depth)
	end
	encodeError("cannot encode value of type " .. kind)
end

function JSON.encode(value, pretty)
	if value == nil then
		encodeError("cannot encode nil")
	end
	return encodeValue(value, pretty and true or false, 0, {}, 0)
end

local function decodeFail(state, message)
	error(string.format("JSON decode error at position %d: %s", state.pos, message), 0)
end

local function utf8Encode(code)
	if code < 0x80 then
		return string.char(code)
	elseif code < 0x800 then
		return string.char(
			0xC0 + math.floor(code / 0x40),
			0x80 + (code % 0x40)
		)
	elseif code < 0x10000 then
		return string.char(
			0xE0 + math.floor(code / 0x1000),
			0x80 + (math.floor(code / 0x40) % 0x40),
			0x80 + (code % 0x40)
		)
	end
	return string.char(
		0xF0 + math.floor(code / 0x40000),
		0x80 + (math.floor(code / 0x1000) % 0x40),
		0x80 + (math.floor(code / 0x40) % 0x40),
		0x80 + (code % 0x40)
	)
end

local function skipWhitespace(state)
	local text = state.text
	local pos = state.pos
	local len = state.len
	while pos <= len do
		local byte = string.byte(text, pos)
		if byte == 32 or byte == 9 or byte == 10 or byte == 13 then
			pos += 1
		else
			break
		end
	end
	state.pos = pos
end

local function parseHex4(state, startPos)
	local hex = string.sub(state.text, startPos, startPos + 3)
	if not string.match(hex, "^%x%x%x%x$") then
		state.pos = startPos
		decodeFail(state, "invalid unicode escape")
	end
	return tonumber(hex, 16)
end

local function parseString(state)
	local text = state.text
	local len = state.len
	local pos = state.pos + 1
	local parts = {}
	local partCount = 0
	local chunkStart = pos
	while pos <= len do
		local byte = string.byte(text, pos)
		if byte == 34 then
			if pos > chunkStart then
				partCount += 1
				parts[partCount] = string.sub(text, chunkStart, pos - 1)
			end
			state.pos = pos + 1
			return table.concat(parts, "", 1, partCount)
		elseif byte == 92 then
			if pos > chunkStart then
				partCount += 1
				parts[partCount] = string.sub(text, chunkStart, pos - 1)
			end
			pos += 1
			if pos > len then
				state.pos = pos
				decodeFail(state, "unterminated escape sequence")
			end
			local escape = string.char(string.byte(text, pos))
			if escape == "u" then
				local code = parseHex4(state, pos + 1)
				pos += 5
				if code >= 0xD800 and code <= 0xDBFF then
					if string.sub(text, pos, pos + 1) ~= "\\u" then
						state.pos = pos
						decodeFail(state, "unpaired high surrogate")
					end
					local low = parseHex4(state, pos + 2)
					if low < 0xDC00 or low > 0xDFFF then
						state.pos = pos
						decodeFail(state, "invalid low surrogate")
					end
					pos += 6
					code = 0x10000 + (code - 0xD800) * 0x400 + (low - 0xDC00)
				elseif code >= 0xDC00 and code <= 0xDFFF then
					state.pos = pos - 5
					decodeFail(state, "unpaired low surrogate")
				end
				partCount += 1
				parts[partCount] = utf8Encode(code)
			else
				local mapped = DECODE_ESCAPES[escape]
				if not mapped then
					state.pos = pos
					decodeFail(state, "invalid escape sequence")
				end
				partCount += 1
				parts[partCount] = mapped
				pos += 1
			end
			chunkStart = pos
		elseif byte < 32 then
			state.pos = pos
			decodeFail(state, "unescaped control character in string")
		else
			pos += 1
		end
	end
	state.pos = pos
	decodeFail(state, "unterminated string")
end

local function parseNumber(state)
	local text = state.text
	local len = state.len
	local pos = state.pos
	local start = pos
	if string.byte(text, pos) == 45 then
		pos += 1
	end
	if pos > len then
		state.pos = pos
		decodeFail(state, "invalid number")
	end
	local byte = string.byte(text, pos)
	if byte == 48 then
		pos += 1
	elseif byte >= 49 and byte <= 57 then
		pos += 1
		while pos <= len do
			local digit = string.byte(text, pos)
			if digit >= 48 and digit <= 57 then
				pos += 1
			else
				break
			end
		end
	else
		state.pos = pos
		decodeFail(state, "invalid number")
	end
	if pos <= len and string.byte(text, pos) == 46 then
		pos += 1
		local digitStart = pos
		while pos <= len do
			local digit = string.byte(text, pos)
			if digit >= 48 and digit <= 57 then
				pos += 1
			else
				break
			end
		end
		if pos == digitStart then
			state.pos = pos
			decodeFail(state, "invalid number fraction")
		end
	end
	if pos <= len then
		local marker = string.byte(text, pos)
		if marker == 101 or marker == 69 then
			pos += 1
			if pos <= len then
				local sign = string.byte(text, pos)
				if sign == 43 or sign == 45 then
					pos += 1
				end
			end
			local digitStart = pos
			while pos <= len do
				local digit = string.byte(text, pos)
				if digit >= 48 and digit <= 57 then
					pos += 1
				else
					break
				end
			end
			if pos == digitStart then
				state.pos = pos
				decodeFail(state, "invalid number exponent")
			end
		end
	end
	local number = tonumber(string.sub(text, start, pos - 1))
	if number == nil then
		state.pos = start
		decodeFail(state, "invalid number")
	end
	if number ~= number or number == math.huge or number == -math.huge then
		state.pos = start
		decodeFail(state, "number out of range")
	end
	state.pos = pos
	return number
end

local parseObject, parseArray

local function parseValue(state, depth)
	if depth > MAX_DEPTH then
		decodeFail(state, "nesting too deep")
	end
	skipWhitespace(state)
	local text = state.text
	local pos = state.pos
	if pos > state.len then
		decodeFail(state, "unexpected end of input")
	end
	local byte = string.byte(text, pos)
	if byte == 123 then
		return parseObject(state, depth)
	elseif byte == 91 then
		return parseArray(state, depth)
	elseif byte == 34 then
		return parseString(state)
	elseif byte == 45 or (byte >= 48 and byte <= 57) then
		return parseNumber(state)
	elseif byte == 116 then
		if string.sub(text, pos, pos + 3) == "true" then
			state.pos = pos + 4
			return true
		end
	elseif byte == 102 then
		if string.sub(text, pos, pos + 4) == "false" then
			state.pos = pos + 5
			return false
		end
	elseif byte == 110 then
		if string.sub(text, pos, pos + 3) == "null" then
			state.pos = pos + 4
			return nil
		end
	end
	decodeFail(state, "unexpected character")
end

parseObject = function(state, depth)
	state.pos += 1
	skipWhitespace(state)
	local result = {}
	if state.pos <= state.len and string.byte(state.text, state.pos) == 125 then
		state.pos += 1
		return result
	end
	while true do
		skipWhitespace(state)
		if state.pos > state.len or string.byte(state.text, state.pos) ~= 34 then
			decodeFail(state, "expected string key")
		end
		local key = parseString(state)
		skipWhitespace(state)
		if state.pos > state.len or string.byte(state.text, state.pos) ~= 58 then
			decodeFail(state, "expected ':' after key")
		end
		state.pos += 1
		result[key] = parseValue(state, depth + 1)
		skipWhitespace(state)
		if state.pos > state.len then
			decodeFail(state, "unexpected end of input")
		end
		local byte = string.byte(state.text, state.pos)
		if byte == 44 then
			state.pos += 1
		elseif byte == 125 then
			state.pos += 1
			return result
		else
			decodeFail(state, "expected ',' or '}'")
		end
	end
end

parseArray = function(state, depth)
	state.pos += 1
	skipWhitespace(state)
	local result = {}
	local index = 1
	if state.pos <= state.len and string.byte(state.text, state.pos) == 93 then
		state.pos += 1
		return result
	end
	while true do
		local value = parseValue(state, depth + 1)
		if value ~= nil then
			result[index] = value
		end
		index += 1
		skipWhitespace(state)
		if state.pos > state.len then
			decodeFail(state, "unexpected end of input")
		end
		local byte = string.byte(state.text, state.pos)
		if byte == 44 then
			state.pos += 1
		elseif byte == 93 then
			state.pos += 1
			return result
		else
			decodeFail(state, "expected ',' or ']'")
		end
	end
end

function JSON.decode(text)
	if type(text) ~= "string" then
		return nil, "JSON decode error: expected string input"
	end
	local state = {
		text = text,
		pos = 1,
		len = #text,
	}
	local ok, result = pcall(parseValue, state, 0)
	if not ok then
		return nil, tostring(result)
	end
	skipWhitespace(state)
	if state.pos <= state.len then
		return nil, string.format("JSON decode error at position %d: trailing characters", state.pos)
	end
	return result
end

return JSON
end

__modules["Core.Motion"] = function(__require)
-- TweenService wrapper. When the window runs in LowPower mode, or a tween
-- would have no duration, properties are assigned directly.
local Motion = {}
Motion.__index = Motion

function Motion.new(lowPower)
	return setmetatable({
		LowPower = lowPower == true,
	}, Motion)
end

function Motion:Tween(instance, duration, props, easingStyle, easingDirection)
	if props == nil then
		return nil
	end
	if self.LowPower or type(duration) ~= "number" or duration <= 0 then
		for key, value in pairs(props) do
			instance[key] = value
		end
		return nil
	end
	local info = TweenInfo.new(
		duration,
		easingStyle or Enum.EasingStyle.Quad,
		easingDirection or Enum.EasingDirection.Out
	)
	local tween = game:GetService("TweenService"):Create(instance, info, props)
	tween:Play()
	return tween
end

return Motion
end

__modules["Core.New"] = function(__require)
-- Instance builder. Assigns every property except Parent, parents the
-- children, then assigns Parent last so layout runs once.
-- Roblox globals are only touched inside the function.
local function New(className, props, children)
	local instance = Instance.new(className)
	if props ~= nil then
		for key, value in pairs(props) do
			if key ~= "Parent" then
				instance[key] = value
			end
		end
	end
	if children ~= nil then
		for index = 1, #children do
			local child = children[index]
			if child ~= nil then
				child.Parent = instance
			end
		end
	end
	if props ~= nil and props.Parent ~= nil then
		instance.Parent = props.Parent
	end
	return instance
end

return New
end

__modules["Core.Host"] = function(__require)
-- Resolves the GUI container for Frequency UI: executor HUI when available,
-- then CoreGui, then the local player's PlayerGui.
local Host = {}

function Host.get()
	local ok, hui = pcall(function()
		local env = getfenv()
		local fn = env.gethui
		if type(fn) == "function" then
			return fn()
		end
		return nil
	end)
	if ok and hui ~= nil then
		return hui
	end
	local ok, coreGui = pcall(function()
		return game:GetService("CoreGui")
	end)
	if ok and coreGui ~= nil then
		return coreGui
	end
	return game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
end

return Host
end

__modules["Core.Icons"] = function(__require)
-- Curated Lucide icon map for Frequency UI.
-- Lucide (ISC License) — asset IDs from Footagesus/Icons (MIT).
-- Pure core module: no Roblox globals are touched at load or in these functions.
local Icons = {}

local BUILTIN = {
	["house"] = "rbxassetid://98755624629571",
	["settings"] = "rbxassetid://80758916183665",
	["folder"] = "rbxassetid://80846616596607",
	["search"] = "rbxassetid://121018724060431",
	["x"] = "rbxassetid://110786993356448",
	["chevron-down"] = "rbxassetid://134243273101015",
	["chevron-right"] = "rbxassetid://92473583511724",
	["chevron-up"] = "rbxassetid://122444883127455",
	["info"] = "rbxassetid://124560466474914",
	["star"] = "rbxassetid://136141469398409",
	["sparkles"] = "rbxassetid://138635884129147",
	["user"] = "rbxassetid://81589895647169",
	["users"] = "rbxassetid://115398113982385",
	["flag"] = "rbxassetid://78183383236196",
	["zap"] = "rbxassetid://130551565616516",
	["sliders-horizontal"] = "rbxassetid://85538382643347",
	["list"] = "rbxassetid://113179976918783",
	["play"] = "rbxassetid://135609604299893",
	["pause"] = "rbxassetid://74873705394436",
	["gauge"] = "rbxassetid://110273524101447",
	["shield"] = "rbxassetid://110987169760162",
	["palette"] = "rbxassetid://86350350950064",
	["terminal"] = "rbxassetid://106783148545356",
	["puzzle"] = "rbxassetid://136837798892463",
	["globe"] = "rbxassetid://114238209622913",
	["pin"] = "rbxassetid://120978111007514",
	["plus"] = "rbxassetid://111774323017047",
	["refresh-cw"] = "rbxassetid://138133190015277",
	["check"] = "rbxassetid://93898873302694",
	["circle-alert"] = "rbxassetid://83898160590116",
	["triangle-alert"] = "rbxassetid://125920361880643",
	["trash-2"] = "rbxassetid://109843431391323",
	["save"] = "rbxassetid://126116963775616",
	["upload"] = "rbxassetid://138212042425501",
	["download"] = "rbxassetid://134814648082393",
	["moon"] = "rbxassetid://83380517901735",
	["sun"] = "rbxassetid://110150589884127",
	["eye"] = "rbxassetid://100033680381365",
	["code"] = "rbxassetid://107380207681249",
	["keyboard"] = "rbxassetid://121474456068237",
	["bell"] = "rbxassetid://97392696311902",
	["activity"] = "rbxassetid://94212016861936",
	["layout-dashboard"] = "rbxassetid://139929981863901",
	["bolt"] = "rbxassetid://102881251417484",
	["clock"] = "rbxassetid://121808839832144",
	["wifi"] = "rbxassetid://104669375183960",
	["server"] = "rbxassetid://92188766517878",
	["monitor"] = "rbxassetid://72664649203050",
	["lock"] = "rbxassetid://134724289526879",
	["copy"] = "rbxassetid://78979572434545",
	["layers"] = "rbxassetid://81973586053257",
	["power"] = "rbxassetid://96479131758775",
	["log-out"] = "rbxassetid://84895399304975",
	["wrench"] = "rbxassetid://112148279212860",
	["compass"] = "rbxassetid://115123411028382",
	["box"] = "rbxassetid://101768155599700",
	["mouse-pointer-2"] = "rbxassetid://117093892862228",
	["type"] = "rbxassetid://133543553793564",
	["image"] = "rbxassetid://112751259236831",
	["gamepad-2"] = "rbxassetid://92483947987410",
	["timer"] = "rbxassetid://85473888890506",
	["volume-2"] = "rbxassetid://89344380902620",
	["music"] = "rbxassetid://113343203848535",
}

local function isRawSource(icon)
	if string.sub(icon, 1, 13) == "rbxassetid://" then
		return true
	end
	if string.sub(icon, 1, 7) == "http://" or string.sub(icon, 1, 8) == "https://" then
		return true
	end
	return false
end

function Icons.register(map)
	if type(map) ~= "table" then
		return
	end
	for name, id in pairs(map) do
		if type(name) == "string" and type(id) == "string" then
			BUILTIN[name] = id
		end
	end
end

function Icons.has(name)
	return type(name) == "string" and BUILTIN[name] ~= nil
end

function Icons.resolve(icon)
	if type(icon) ~= "string" then
		return nil
	end
	local id = BUILTIN[icon]
	if id ~= nil then
		return id
	end
	if isRawSource(icon) then
		return icon
	end
	return nil
end

return Icons
end

__modules["UI.OpenButton"] = function(__require)
-- OpenButton: draggable floating pill that toggles the window when clicked.
local New = __require("Core.New")
local Util = __require("Core.Util")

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
	if movedType ~= Enum.UserInputType.MouseMovement and movedType ~= Enum.UserInputType.Touch then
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
	if inputObject.UserInputType ~= drag.inputType then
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
end

__modules["UI.Overlay"] = function(__require)
-- Window popover manager: one popover at a time on the window's OverlayFrame,
-- with a transparent scrim for outside clicks and live repositioning.
local Util = __require("Core.Util")
local New = __require("Core.New")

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
		_destroyed = false,
	}, Overlay)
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

	content.Position = UDim2.fromOffset(x, y)
end

function Overlay:_cleanup(record)
	if record.closed then
		return
	end
	record.closed = true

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
end

function Overlay:Open(opts)
	if self._destroyed or type(opts) ~= "table" then
		return nil
	end
	self:Close()
	if self._destroyed then
		return nil
	end

	local frame = self._frame
	local anchor = opts.Anchor
	local content = opts.Content
	if frame == nil or frame.Parent == nil or anchor == nil or content == nil then
		return nil
	end

	local record = {
		anchor = anchor,
		content = content,
		width = opts.Width,
		onClose = opts.OnClose,
		connections = {},
		scrim = nil,
		closed = false,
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

	local function watch(instance, property)
		if instance == nil then
			return
		end
		local ok, signal = pcall(function()
			return instance:GetPropertyChangedSignal(property)
		end)
		if ok and signal ~= nil then
			table.insert(record.connections, signal:Connect(reposition))
		end
	end

	table.insert(record.connections, scrim.Activated:Connect(function()
		if self._current == record then
			self:Close()
		end
	end))

	content.ZIndex = CONTENT_ZINDEX
	content.AnchorPoint = Vector2.new(0, 0)
	content.Parent = frame

	watch(anchor, "AbsolutePosition")
	watch(anchor, "AbsoluteSize")
	watch(self._panel, "AbsolutePosition")
	watch(self._panel, "AbsoluteSize")

	self._current = record
	reposition()
	task.defer(function()
		if self._current == record then
			reposition()
		end
	end)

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
end

return Overlay
end

__modules["UI.Sidebar"] = function(__require)
-- Sidebar: search field, tab list and search results container.
local New = __require("Core.New")
local Icons = __require("Core.Icons")
local Search = __require("UI.Search")

local Sidebar = {}
Sidebar.__index = Sidebar

local MARGIN = 8
local SEARCH_HEIGHT = 34
local SEARCH_PADDING = 8
local SEARCH_ICON_SIZE = 14
local SEARCH_ICON_X = 10
local SEARCH_TEXT_X = 30
local SEARCH_TEXT_RIGHT = 8
local TAB_LIST_TOP = 52
local TAB_LIST_GAP = 4

function Sidebar.new(window)
	local theme = window.Theme

	local searchIcon = New("ImageLabel", {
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

	local searchBox = New("TextBox", {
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
		PlaceholderColor3 = theme.TextSecondary,
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
	})

	local searchContainer = New("Frame", {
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
		searchIcon,
		searchBox,
	})

	local listSize = UDim2.new(1, -(MARGIN * 2), 1, -(TAB_LIST_TOP + MARGIN))
	local listPosition = UDim2.new(0, MARGIN, 0, TAB_LIST_TOP)

	local tabList = New("Frame", {
		Name = "TabList",
		Position = listPosition,
		Size = listSize,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, {
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, TAB_LIST_GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	local results = New("Frame", {
		Name = "Results",
		Position = listPosition,
		Size = listSize,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
	})

	local instance = New("Frame", {
		Name = "Sidebar",
		Position = UDim2.new(0, 0, 0, 0),
		Size = UDim2.new(0, theme.SidebarWidth, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 1,
		Parent = window.Body,
	}, {
		searchContainer,
		tabList,
		results,
	})

	local sidebar = setmetatable({
		Instance = instance,
		Window = window,
		SearchContainer = searchContainer,
		SearchBox = searchBox,
		SearchIcon = searchIcon,
		TabList = tabList,
		Results = results,
		Tabs = {},
		_window = window,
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
			if active then
				button.BackgroundColor3 = theme.Accent
				button.BackgroundTransparency = 0
			else
				button.BackgroundTransparency = 1
			end
		end

		local label = tab.Label
		if label ~= nil and label.Parent ~= nil then
			if active then
				label.TextColor3 = theme.OnAccent
				label.TextTransparency = 0
			else
				label.TextColor3 = theme.TextSecondary
				label.TextTransparency = theme.TextSecondaryTransparency
			end
		end

		local icon = tab.IconLabel
		if icon ~= nil and icon.Parent ~= nil then
			if active then
				icon.ImageColor3 = theme.OnAccent
				icon.ImageTransparency = 0
			else
				icon.ImageColor3 = theme.TextSecondary
				icon.ImageTransparency = theme.TextSecondaryTransparency
			end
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
end

__modules["UI.Search"] = function(__require)
-- Search: sidebar search index scan, result rows, scroll-to and flash.
local New = __require("Core.New")
local Util = __require("Core.Util")
local Icons = __require("Core.Icons")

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

local function contains(haystack, needle)
	if type(haystack) ~= "string" then
		return false
	end
	return string.find(string.lower(haystack), needle, 1, true) ~= nil
end

function Controller:_CreateRow(index)
	local sidebar = self._sidebar
	local window = sidebar.Window or sidebar._window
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
	local window = sidebar.Window or sidebar._window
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
	local window = sidebar.Window or sidebar._window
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
					if contains(entry.Title, query)
						or contains(entry.Desc, query)
						or contains(tab.Title, query)
						or contains(section.Title, query) then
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
		Flash = flash,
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
	local window = sidebar.Window or sidebar._window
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
		searchBox.Text = ""
	end
	self:Refresh()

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
end

__modules["UI.Tab"] = function(__require)
-- Tab: sidebar tab button, scrolling page content and search-entry cleanup.
local New = __require("Core.New")
local Icons = __require("Core.Icons")
local Util = __require("Core.Util")
local Section = __require("UI.Section")

local Tab = {}
Tab.__index = Tab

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

	local content = New("Frame", {
		Name = "Content",
		Position = UDim2.new(0, 0, 0, 0),
		Size = UDim2.new(1, 0, 0, 0),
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
			PaddingLeft = UDim.new(0, theme.ContentPadding),
			PaddingRight = UDim.new(0, theme.ContentPadding),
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

	table.insert(connections, button.Activated:Connect(function()
		if destroyed then
			return
		end
		window:SelectTab(handle)
	end))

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
				windowRef.SelectedTab = nil
				if sidebar ~= nil and sidebar._destroyed ~= true and type(sidebar.SetActive) == "function" then
					sidebar:SetActive(nil)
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
end

__modules["UI.Section"] = function(__require)
-- Section: collapsible card with a 1- or 2-column body, element
-- constructors and search-entry registration.
local Components = __require("Components.Init")
local New = __require("Core.New")
local Icons = __require("Core.Icons")
local Util = __require("Core.Util")

local Section = {}
Section.__index = Section

local HEADER_HEIGHT = 28
local CHEVRON_SIZE = 16
local TITLE_X = 22
local HEADER_GAP = 4
local BODY_COLUMNS_TWO = 2

local ELEMENT_NAMES = {
	"Button",
	"Toggle",
	"Slider",
	"Dropdown",
	"Input",
	"Keybind",
	"ColorPicker",
	"ProgressBar",
	"Paragraph",
	"Divider",
	"Space",
}

function Section.new(ctx, tab, config)
	if type(config) ~= "table" then
		config = {}
	end
	local theme = ctx.Theme
	local title = config.Title
	if title == nil then
		title = ""
	end
	title = tostring(title)
	local open = config.Opened ~= false
	local columns = 1
	if config.Columns == BODY_COLUMNS_TWO then
		columns = BODY_COLUMNS_TWO
	end

	local chevron = New("ImageLabel", {
		Name = "Chevron",
		Position = UDim2.new(0, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		Size = UDim2.fromOffset(CHEVRON_SIZE, CHEVRON_SIZE),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Image = Icons.resolve(open and "chevron-down" or "chevron-right") or "",
		ImageColor3 = theme.TextSecondary,
		ImageTransparency = theme.TextSecondaryTransparency,
		ScaleType = Enum.ScaleType.Fit,
	})

	local titleLabel = New("TextLabel", {
		Name = "Title",
		Position = UDim2.new(0, TITLE_X, 0, 0),
		Size = UDim2.new(1, -TITLE_X, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Bold),
		TextSize = theme.TextHeading,
		TextColor3 = theme.TextPrimary,
		TextTransparency = theme.TextPrimaryTransparency,
		Text = title,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})

	local header = New("TextButton", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, HEADER_HEIGHT),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = 1,
	}, {
		chevron,
		titleLabel,
	})

	local bodyChildren = {}
	if columns == BODY_COLUMNS_TWO then
		bodyChildren[1] = New("UIGridLayout", {
			CellSize = UDim2.new(0.5, -3, 0, 44),
			CellPadding = UDim2.new(0, 6, 0, 6),
			FillDirectionMaxCells = BODY_COLUMNS_TWO,
			SortOrder = Enum.SortOrder.LayoutOrder,
		})
	else
		bodyChildren[1] = New("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, theme.ElementGap),
			SortOrder = Enum.SortOrder.LayoutOrder,
		})
	end

	local body = New("Frame", {
		Name = "Body",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = open,
		LayoutOrder = 2,
	}, bodyChildren)

	local instance = New("Frame", {
		Name = "Section",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = theme.SurfaceColor,
		BackgroundTransparency = theme.SurfaceTransparency,
		BorderSizePixel = 0,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusCard),
		}),
		New("UIPadding", {
			PaddingLeft = UDim.new(0, theme.SectionPadding),
			PaddingRight = UDim.new(0, theme.SectionPadding),
			PaddingTop = UDim.new(0, theme.SectionPadding),
			PaddingBottom = UDim.new(0, theme.SectionPadding),
		}),
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, HEADER_GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		header,
		body,
	})

	local handle = setmetatable({
		Window = ctx.Window,
		Tab = tab,
		Title = title,
		Open = open,
		Columns = columns,
		Instance = instance,
		Header = header,
		Chevron = chevron,
		Label = titleLabel,
		Body = body,
		Entries = {},
		_ctx = ctx,
		_nextOrder = 0,
		_elements = {},
		_destroyed = false,
	}, Section)

	local connection = header.Activated:Connect(function()
		if handle._destroyed then
			return
		end
		handle:SetOpen(not handle.Open)
	end)
	handle._connection = connection

	return handle
end

function Section:SetOpen(open)
	if self._destroyed then
		return
	end
	local nextOpen = open == true
	self.Open = nextOpen
	if self.Body ~= nil then
		self.Body.Visible = nextOpen
	end
	if self.Chevron ~= nil then
		self.Chevron.Image = Icons.resolve(nextOpen and "chevron-down" or "chevron-right") or ""
	end
	if not nextOpen then
		local window = self.Window
		if window ~= nil and window.Overlay ~= nil then
			Util.safeCall(window.Overlay.Close, window.Overlay)
		end
	end
end

function Section:IsOpen()
	return self.Open == true
end

function Section:_Add(name, config)
	if self._destroyed then
		return nil
	end
	local factory = Components[name]
	if type(factory) ~= "function" then
		return nil
	end
	if type(config) ~= "table" then
		config = {}
	end

	local title = config.Title
	local desc = config.Desc
	local effective = config
	if self.Columns == BODY_COLUMNS_TWO then
		effective = Util.copy(config)
		effective._compact = true
		effective.Desc = nil
	end

	local ok, handle = pcall(factory, self._ctx, effective)
	if not ok then
		warn("[Frequency] section element '" .. tostring(name) .. "' failed: " .. tostring(handle))
		return nil
	end
	if type(handle) ~= "table" or handle.Instance == nil then
		return nil
	end

	handle.Instance.Parent = self.Body
	self._nextOrder = self._nextOrder + 1
	handle.Instance.LayoutOrder = self._nextOrder
	self._elements[#self._elements + 1] = handle

	if type(title) == "string" then
		local window = self.Window
		if window ~= nil and type(window._AddSearchEntry) == "function" then
			local entry = {
				Title = title,
				Desc = desc,
				Tab = self.Tab,
				Section = self,
				Element = handle,
			}
			window:_AddSearchEntry(entry)
			self.Entries[#self.Entries + 1] = entry
		end
	end

	return handle
end

function Section:Destroy()
	if self._destroyed then
		return
	end
	self._destroyed = true

	if self._connection ~= nil then
		self._connection:Disconnect()
		self._connection = nil
	end

	local window = self.Window
	local entries = self.Entries
	if window ~= nil and type(window._RemoveSearchEntry) == "function" then
		for index = #entries, 1, -1 do
			local entry = entries[index]
			if entry ~= nil then
				window:_RemoveSearchEntry(entry)
			end
		end
	end
	table.clear(entries)

	local elements = self._elements
	for index = #elements, 1, -1 do
		local element = elements[index]
		if element ~= nil and type(element.Destroy) == "function" then
			Util.safeCall(element.Destroy, element)
		end
	end
	table.clear(elements)

	local tab = self.Tab
	if tab ~= nil and type(tab.Sections) == "table" then
		local position = table.find(tab.Sections, self)
		if position ~= nil then
			table.remove(tab.Sections, position)
		end
	end

	if self.Instance ~= nil then
		self.Instance:Destroy()
	end
end

for index = 1, #ELEMENT_NAMES do
	local name = ELEMENT_NAMES[index]
	Section[name] = function(self, config)
		return self:_Add(name, config or {})
	end
end

return Section
end

__modules["Components.Init"] = function(__require)
-- Component registry: maps element names to component factories.
local Components = {
	Button = __require("Components.Button"),
	Toggle = __require("Components.Toggle"),
	Slider = __require("Components.Slider"),
	Dropdown = __require("Components.Dropdown"),
	Input = __require("Components.Input"),
	Keybind = __require("Components.Keybind"),
	ColorPicker = __require("Components.ColorPicker"),
	ProgressBar = __require("Components.ProgressBar"),
	Paragraph = __require("Components.Paragraph"),
	Divider = __require("Components.Divider"),
	Space = __require("Components.Space"),
}

return Components
end

__modules["Components.Button"] = function(__require)
-- Button row: base Row with a full-size transparent TextButton overlay.
-- Variants: Default (surface hover), Accent (accent fill, OnAccent text, no hover), Danger (Error title/bar, surface hover).
local Row = __require("UI.Row")
local New = __require("Core.New")
local Util = __require("Core.Util")

local Button = {}

local function resolveStyle(theme, variant, row)
	if variant == "Accent" then
		row.Root.BackgroundColor3 = theme.Accent
		row.Root.BackgroundTransparency = 0
		row.Accent.BackgroundColor3 = theme.OnAccent
		row.Title.TextColor3 = theme.OnAccent
		row.Title.TextTransparency = 0
		if row.Desc ~= nil then
			row.Desc.TextColor3 = theme.OnAccent
			row.Desc.TextTransparency = 0
		end
		return true
	elseif variant == "Danger" then
		row.Title.TextColor3 = theme.Error
		row.Accent.BackgroundColor3 = theme.Error
	end
	return false
end

function Button(ctx, config)
	config = config or {}
	local theme = ctx.Theme
	local row = Row.new(ctx, {
		Title = config.Title,
		Desc = config.Desc,
	})

	local isAccent = resolveStyle(theme, config.Variant, row)

	local overlay = New("TextButton", {
		Name = "Overlay",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 5,
		Parent = row.Root,
	})

	local connections = {}
	local destroyed = false

	table.insert(connections, overlay.Activated:Connect(function()
		if destroyed then
			return
		end
		if config.Callback ~= nil then
			Util.safeCall(config.Callback)
		end
	end))

	if not isAccent then
		local function setHover(hovered)
			if destroyed then
				return
			end
			local target = hovered and theme.ControlHoverTransparency or theme.ControlTransparency
			if ctx.LowPower or ctx.Motion == nil then
				row.Root.BackgroundTransparency = target
			else
				ctx.Motion:Tween(row.Root, theme.MotionFast, { BackgroundTransparency = target })
			end
		end

		table.insert(connections, overlay.MouseEnter:Connect(function()
			setHover(true)
		end))
		table.insert(connections, overlay.MouseLeave:Connect(function()
			setHover(false)
		end))
	end

	local handle = {
		Instance = row.Root,
	}

	handle.Destroy = function()
		if destroyed then
			return
		end
		destroyed = true
		for index = 1, #connections do
			connections[index]:Disconnect()
		end
		table.clear(connections)
		overlay:Destroy()
		row.Destroy()
	end

	return handle
end

return Button
end

__modules["UI.Row"] = function(__require)
-- Base control row: accent bar, title/description column and a control slot.
local New = __require("Core.New")

local Row = {}

function Row.new(ctx, config)
	config = config or {}
	local theme = ctx.Theme
	local compact = config._compact == true
	local hasDesc = not compact and config.Desc ~= nil

	local height = config.Height
	if height == nil then
		if hasDesc then
			height = theme.RowHeight
		else
			height = theme.RowCompactHeight
		end
	end

	local accent = New("Frame", {
		Name = "Accent",
		Size = UDim2.fromOffset(3, 16),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		BackgroundColor3 = theme.Accent,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
	})

	local title = New("TextLabel", {
		Name = "Title",
		Size = UDim2.new(1, 0, 0, 18),
		BackgroundTransparency = 1,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Medium),
		TextSize = theme.TextLabel,
		TextColor3 = theme.TextPrimary,
		TextTransparency = theme.TextPrimaryTransparency,
		Text = tostring(config.Title or ""),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		LayoutOrder = 1,
	})

	local desc = nil
	if not compact then
		desc = New("TextLabel", {
			Name = "Desc",
			Size = UDim2.new(1, 0, 0, 16),
			BackgroundTransparency = 1,
			FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
			TextSize = theme.TextSmall,
			TextColor3 = theme.TextSecondary,
			TextTransparency = theme.TextSecondaryTransparency,
			Text = tostring(config.Desc or ""),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Visible = hasDesc,
			LayoutOrder = 2,
		})
	end

	local contentChildren = {
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, 1),
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		New("UIFlexItem", {
			FlexMode = Enum.UIFlexMode.Fill,
		}),
		title,
	}
	if desc ~= nil then
		table.insert(contentChildren, desc)
	end

	local content = New("Frame", {
		Name = "Content",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = 1,
	}, contentChildren)

	local control = New("Frame", {
		Name = "Control",
		Size = UDim2.new(0, 0, 0, 28),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = 2,
	})

	local layout = New("Frame", {
		Name = "Layout",
		Position = UDim2.new(0, 22, 0, 0),
		Size = UDim2.new(1, -32, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, {
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 8),
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		content,
		control,
	})

	local root = New("Frame", {
		Name = "Row",
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = theme.ControlColor,
		BackgroundTransparency = theme.ControlTransparency,
		BorderSizePixel = 0,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusRow),
		}),
		accent,
		layout,
	})

	local row = {
		Root = root,
		Accent = accent,
		Title = title,
		Desc = desc,
		Control = control,
	}

	row.SetTitle = function(text)
		title.Text = tostring(text or "")
	end

	row.SetDesc = function(text)
		if desc == nil then
			return
		end
		if text == nil then
			desc.Text = ""
			desc.Visible = false
		else
			desc.Text = tostring(text)
			desc.Visible = true
		end
		if config.Height == nil then
			local target = text ~= nil and theme.RowHeight or theme.RowCompactHeight
			root.Size = UDim2.new(1, 0, 0, target)
		end
	end

	row.Destroy = function()
		root:Destroy()
	end

	return row
end

return Row
end

__modules["Components.Toggle"] = function(__require)
-- Toggle row: whole row clickable, animated pill switch inside the control slot.
local Row = __require("UI.Row")
local State = __require("Core.State")
local Util = __require("Core.Util")
local New = __require("Core.New")

local Toggle = {}

local TRACK_WIDTH = 40
local TRACK_HEIGHT = 22
local KNOB_SIZE = 16
local KNOB_Y = 3
local KNOB_OFF_X = 3
local KNOB_ON_X = 21
local KNOB_DURATION = 0.12

function Toggle(ctx, config)
	config = config or {}
	local theme = ctx.Theme
	local row = Row.new(ctx, {
		Title = config.Title,
		Desc = config.Desc,
	})

	local state = State.new(ctx.Store, config.Flag, not not config.Default)

	local knob = New("Frame", {
		Name = "Knob",
		Size = UDim2.fromOffset(KNOB_SIZE, KNOB_SIZE),
		Position = UDim2.fromOffset(KNOB_OFF_X, KNOB_Y),
		BackgroundColor3 = theme.TextPrimary,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(1, 0),
		}),
	})

	local track = New("Frame", {
		Name = "Track",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(TRACK_WIDTH, TRACK_HEIGHT),
		BackgroundColor3 = theme.TrackColor,
		BackgroundTransparency = theme.TrackTransparency,
		BorderSizePixel = 0,
		Parent = row.Control,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(1, 0),
		}),
		knob,
	})

	local overlay = New("TextButton", {
		Name = "Overlay",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 5,
		Parent = row.Root,
	})

	local handle = {
		Instance = row.Root,
	}

	local connections = {}
	local destroyed = false
	local knobTween = nil

	local function apply(checked, animate)
		if destroyed then
			return
		end
		if checked then
			track.BackgroundColor3 = theme.Accent
			track.BackgroundTransparency = 0
			knob.BackgroundColor3 = theme.OnAccent
			knob.BackgroundTransparency = 0
		else
			track.BackgroundColor3 = theme.TrackColor
			track.BackgroundTransparency = theme.TrackTransparency
			knob.BackgroundColor3 = theme.TextPrimary
			knob.BackgroundTransparency = 0.25
		end
		local target
		if checked then
			target = UDim2.fromOffset(KNOB_ON_X, KNOB_Y)
		else
			target = UDim2.fromOffset(KNOB_OFF_X, KNOB_Y)
		end
		if knobTween ~= nil then
			knobTween:Cancel()
			knobTween = nil
		end
		if animate and ctx.Motion ~= nil then
			knobTween = ctx.Motion:Tween(
				knob,
				KNOB_DURATION,
				{ Position = target },
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.Out
			)
		else
			knob.Position = target
		end
	end

	apply(not not state:Get(), false)

	handle.Get = function()
		return not not state:Get()
	end

	handle.Set = function(self, value)
		if destroyed then
			return
		end
		if self ~= handle then
			value = self
		end
		state:Set(not not value)
	end

	handle.OnChanged = function(self, fn)
		if self ~= handle then
			fn = self
		end
		if destroyed then
			return {
				Connected = false,
				Disconnect = function() end,
			}
		end
		return state:OnChanged(fn)
	end

	table.insert(connections, state:OnChanged(function()
		if destroyed then
			return
		end
		apply(not not state:Get(), true)
	end))

	table.insert(connections, overlay.Activated:Connect(function()
		if destroyed then
			return
		end
		local nextValue = not handle.Get()
		if state:Set(nextValue) and config.Callback ~= nil then
			Util.safeCall(config.Callback, state:Get())
		end
	end))

	handle.Destroy = function()
		if destroyed then
			return
		end
		destroyed = true
		for index = 1, #connections do
			connections[index]:Disconnect()
		end
		table.clear(connections)
		if knobTween ~= nil then
			knobTween:Cancel()
			knobTween = nil
		end
		state:Destroy()
		row.Destroy()
	end

	return handle
end

return Toggle
end

__modules["Core.State"] = function(__require)
local Signal = __require("Core.Signal")
local Util = __require("Core.Util")

local State = {}
State.__index = State

function State.new(store, flag, default)
	local self = setmetatable({
		_store = nil,
		_flag = nil,
		_value = default,
		_storeConnection = nil,
		_changed = Signal.new(),
	}, State)
	if store ~= nil and flag ~= nil then
		self._store = store
		self._flag = flag
		self._storeConnection = store:OnFlag(flag, function(value)
			self:_apply(value)
		end)
		if store:Has(flag) then
			self._value = store:Get(flag)
		else
			store:Set(flag, default)
			self._value = store:Get(flag)
		end
	end
	return self
end

function State:_apply(value)
	if Util.deepEqual(self._value, value) then
		return
	end
	local old = self._value
	self._value = value
	self._changed:Fire(value, old)
end

function State:Get()
	return self._value
end

function State:Set(value)
	if self._store ~= nil then
		return self._store:Set(self._flag, value)
	end
	if Util.deepEqual(self._value, value) then
		return false
	end
	local old = self._value
	self._value = value
	self._changed:Fire(value, old)
	return true
end

function State:OnChanged(fn)
	return self._changed:Connect(fn)
end

function State:Destroy()
	if self._store ~= nil then
		if self._storeConnection ~= nil then
			self._storeConnection.Disconnect()
			self._storeConnection = nil
		end
		self._store = nil
		self._flag = nil
	else
		self._changed:DisconnectAll()
	end
end

return State
end

__modules["Components.Slider"] = function(__require)
-- Slider row: draggable pill track, accent fill, knob and value label.
local Row = __require("UI.Row")
local State = __require("Core.State")
local Util = __require("Core.Util")
local New = __require("Core.New")

local Slider = {}

local CONTROL_WIDTH = 190
local CONTROL_HEIGHT = 28
local TRACK_WIDTH = 140
local TRACK_HEIGHT = 6
local KNOB_SIZE = 14
local KNOB_HALF = KNOB_SIZE / 2
local KNOB_Y = 7
local LABEL_X = 146
local LABEL_WIDTH = 44

local function isFiniteNumber(value)
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function Slider(ctx, config)
	config = config or {}
	local theme = ctx.Theme
	local row = Row.new(ctx, {
		Title = config.Title,
		Desc = config.Desc,
	})

	local minValue = isFiniteNumber(config.Min) and config.Min or 0
	local maxValue = isFiniteNumber(config.Max) and config.Max or 100
	if maxValue < minValue then
		maxValue = minValue
	end
	local stepValue = isFiniteNumber(config.Step) and config.Step or 1
	local defaultRaw = isFiniteNumber(config.Default) and config.Default or minValue
	local snapDefault = Util.snap(defaultRaw, minValue, maxValue, stepValue)
	local suffix = config.Suffix
	if suffix == nil then
		suffix = ""
	else
		suffix = tostring(suffix)
	end

	local state = State.new(ctx.Store, config.Flag, snapDefault)

	local fill = New("Frame", {
		Name = "Fill",
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(0, TRACK_HEIGHT),
		BackgroundColor3 = theme.Accent,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusPill),
		}),
	})

	local track = New("Frame", {
		Name = "Track",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(TRACK_WIDTH, TRACK_HEIGHT),
		BackgroundColor3 = theme.TrackColor,
		BackgroundTransparency = theme.TrackTransparency,
		BorderSizePixel = 0,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusPill),
		}),
		fill,
	})

	local knob = New("Frame", {
		Name = "Knob",
		Size = UDim2.fromOffset(KNOB_SIZE, KNOB_SIZE),
		Position = UDim2.fromOffset(-KNOB_HALF, KNOB_Y),
		BackgroundColor3 = theme.Accent,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusPill),
		}),
	})

	local overlay = New("TextButton", {
		Name = "Overlay",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 5,
	})

	local hitArea = New("Frame", {
		Name = "HitArea",
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(TRACK_WIDTH, CONTROL_HEIGHT),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, {
		track,
		knob,
		overlay,
	})

	local label = New("TextLabel", {
		Name = "Value",
		Position = UDim2.fromOffset(LABEL_X, 0),
		Size = UDim2.fromOffset(LABEL_WIDTH, CONTROL_HEIGHT),
		BackgroundTransparency = 1,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
		TextSize = theme.TextSmall,
		TextColor3 = theme.TextSecondary,
		TextTransparency = theme.TextSecondaryTransparency,
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})

	New("Frame", {
		Name = "SliderControl",
		Size = UDim2.fromOffset(CONTROL_WIDTH, CONTROL_HEIGHT),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = row.Control,
	}, {
		hitArea,
		label,
	})

	local handle = {
		Instance = row.Root,
	}

	local connections = {}
	local dragConnections = {}
	local destroyed = false
	local dragging = false
	local activeType = nil

	local function currentValue()
		local value = state:Get()
		if isFiniteNumber(value) then
			return value
		end
		return snapDefault
	end

	local function ratioFor(value)
		if maxValue <= minValue then
			return 0
		end
		local ratio = (value - minValue) / (maxValue - minValue)
		if ratio ~= ratio then
			return 0
		end
		return Util.clamp(ratio, 0, 1)
	end

	local function apply(value)
		if destroyed then
			return
		end
		local ratio = ratioFor(value)
		local width = ratio * TRACK_WIDTH
		fill.Size = UDim2.fromOffset(width, TRACK_HEIGHT)
		knob.Position = UDim2.fromOffset(width - KNOB_HALF, KNOB_Y)
		label.Text = Util.formatNumber(value) .. suffix
	end

	local function commit(nextValue)
		if destroyed then
			return
		end
		if state:Set(nextValue) and config.Callback ~= nil then
			Util.safeCall(config.Callback, state:Get())
		end
	end

	local function stopDrag()
		dragging = false
		activeType = nil
		for index = 1, #dragConnections do
			dragConnections[index]:Disconnect()
		end
		table.clear(dragConnections)
	end

	local function updateFromPosition(positionX)
		local width = hitArea.AbsoluteSize.X
		if width <= 0 then
			return
		end
		local ratio = Util.clamp((positionX - hitArea.AbsolutePosition.X) / width, 0, 1)
		local rawValue = minValue + ratio * (maxValue - minValue)
		if maxValue <= minValue then
			rawValue = minValue
		end
		commit(Util.snap(rawValue, minValue, maxValue, stepValue))
	end

	local function startDrag(input)
		if destroyed then
			return
		end
		local inputType = input.UserInputType
		if inputType ~= Enum.UserInputType.MouseButton1 and inputType ~= Enum.UserInputType.Touch then
			return
		end
		stopDrag()
		activeType = inputType
		dragging = true
		updateFromPosition(input.Position.X)
		if destroyed or not dragging then
			stopDrag()
			return
		end
		local userInputService = game:GetService("UserInputService")
		table.insert(dragConnections, userInputService.InputChanged:Connect(function(changedInput)
			if destroyed or not dragging then
				return
			end
			local matches
			if activeType == Enum.UserInputType.MouseButton1 then
				matches = changedInput.UserInputType == Enum.UserInputType.MouseMovement
			else
				matches = activeType == Enum.UserInputType.Touch and changedInput.UserInputType == Enum.UserInputType.Touch
			end
			if matches then
				updateFromPosition(changedInput.Position.X)
			end
		end))
		table.insert(dragConnections, userInputService.InputEnded:Connect(function(endedInput)
			if destroyed then
				return
			end
			local matches
			if activeType == Enum.UserInputType.MouseButton1 then
				matches = endedInput.UserInputType == Enum.UserInputType.MouseButton1
			else
				matches = activeType == Enum.UserInputType.Touch and endedInput.UserInputType == Enum.UserInputType.Touch
			end
			if matches then
				stopDrag()
			end
		end))
	end

	apply(currentValue())

	handle.Get = function()
		return currentValue()
	end

	handle.Set = function(self, value)
		if destroyed then
			return
		end
		if self ~= handle then
			value = self
		end
		if not isFiniteNumber(value) then
			return
		end
		state:Set(Util.snap(value, minValue, maxValue, stepValue))
	end

	handle.OnChanged = function(self, fn)
		if self ~= handle then
			fn = self
		end
		if destroyed then
			return {
				Connected = false,
				Disconnect = function() end,
			}
		end
		return state:OnChanged(fn)
	end

	table.insert(connections, state:OnChanged(function()
		if destroyed then
			return
		end
		apply(currentValue())
	end))

	table.insert(connections, overlay.InputBegan:Connect(function(input)
		if destroyed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			startDrag(input)
		end
	end))

	handle.Destroy = function()
		if destroyed then
			return
		end
		destroyed = true
		stopDrag()
		for index = 1, #connections do
			connections[index]:Disconnect()
		end
		table.clear(connections)
		state:Destroy()
		row.Destroy()
	end

	return handle
end

return Slider
end

__modules["Components.Dropdown"] = function(__require)
-- Dropdown control with a single or multi select overlay list.
local New = __require("Core.New")
local State = __require("Core.State")
local Util = __require("Core.Util")
local Icons = __require("Core.Icons")
local Row = __require("UI.Row")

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
	local theme = ctx.Theme
	local multi = config.Multi == true
	local callback = config.Callback
	local lowPower = ctx.LowPower == true or (ctx.Window ~= nil and ctx.Window.LowPower == true)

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
				label.Text = tostring(count) .. " selected"
			else
				label.Text = "Select…"
			end
			return
		end
		local value = state:Get()
		if value == nil then
			label.Text = "Select…"
			return
		end
		local title = nil
		for index = 1, #items do
			if items[index].Value == value then
				title = items[index].Title
				break
			end
		end
		label.Text = title ~= nil and title or tostring(value)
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

	local function onItemActivated(item, indicator)
		if destroyed then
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
			local nextSelection = normalizeSelection(items, nextList)
			local changed = state:Set(nextSelection)
			if indicator ~= nil and not destroyed then
				indicator.Visible = isSelected(item.Value)
			end
			if changed and callback ~= nil then
				Util.safeCall(callback, currentValue())
			end
		else
			local changed = state:Set(item.Value)
			closePopover()
			if changed and callback ~= nil then
				Util.safeCall(callback, currentValue())
			end
		end
	end

	local function buildPopover()
		local totalHeight = 0
		local heights = {}
		for index = 1, #items do
			local item = items[index]
			local tall = item.Desc ~= nil or item.Icon ~= nil
			local height = tall and 46 or 34
			heights[index] = height
			totalHeight = totalHeight + height
		end

		local checkId = Icons.resolve("check")
		local rowButtons = {}
		local rowRecords = {}
		local offset = 0

		for index = 1, #items do
			local item = items[index]
			local height = heights[index]
			local hasDesc = item.Desc ~= nil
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
				Position = UDim2.fromOffset(0, offset),
				BackgroundColor3 = theme.ControlColor,
				BackgroundTransparency = theme.ControlTransparency,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Text = "",
			}, children)

			if not lowPower then
				rowButton.MouseEnter:Connect(function()
					rowButton.BackgroundTransparency = theme.ControlHoverTransparency
				end)
				rowButton.MouseLeave:Connect(function()
					rowButton.BackgroundTransparency = theme.ControlTransparency
				end)
			end
			rowButton.Activated:Connect(function()
				onItemActivated(item, indicator)
			end)

			table.insert(rowButtons, rowButton)
			rowRecords[index] = {
				Value = item.Value,
				Indicator = indicator,
			}
			offset = offset + height
		end

		local contentHeight = math.min(LIST_MAX_HEIGHT, totalHeight + 8)
		local content = New("Frame", {
			Name = "DropdownPopover",
			Size = UDim2.fromOffset(CONTROL_WIDTH, contentHeight),
			BackgroundColor3 = theme.PopoverColor,
			BackgroundTransparency = theme.PopoverTransparency,
			BorderSizePixel = 0,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, theme.RadiusCard),
			}),
			New("UIStroke", {
				Color = theme.StrokeColor,
				Transparency = theme.PopoverStrokeTransparency,
				Thickness = 1,
			}),
			New("ScrollingFrame", {
				Name = "List",
				Size = UDim2.new(1, -8, 1, -8),
				Position = UDim2.fromOffset(4, 4),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				ScrollBarThickness = 3,
				CanvasSize = UDim2.new(0, 0, 0, totalHeight),
				AutomaticCanvasSize = Enum.AutomaticSize.None,
				ScrollingDirection = Enum.ScrollingDirection.Y,
			}, rowButtons),
		})

		return content, rowRecords
	end

	local function openPopover()
		if destroyed then
			return
		end
		local overlay = ctx.Window ~= nil and ctx.Window.Overlay or nil
		if overlay == nil then
			return
		end
		local content, rows = buildPopover()
		local record = {
			Content = content,
			Rows = rows,
			Handle = nil,
			Released = false,
		}
		popover = record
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
		end
	end

	local function onButtonActivated()
		if destroyed then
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
		Text = "Select…",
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
		Text = "",
		Parent = row.Control,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusSmall),
		}),
		label,
		chevron,
	})

	if not lowPower then
		button.MouseEnter:Connect(function()
			button.BackgroundTransparency = theme.ControlHoverTransparency
		end)
		button.MouseLeave:Connect(function()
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
end

__modules["Components.Input"] = function(__require)
-- Input row: TextBox control that commits its text on FocusLost.
local Row = __require("UI.Row")
local State = __require("Core.State")
local Util = __require("Core.Util")
local New = __require("Core.New")

local Input = {}

function Input(ctx, config)
	config = config or {}
	local theme = ctx.Theme
	local row = Row.new(ctx, {
		Title = config.Title,
		Desc = config.Desc,
	})

	local box = New("TextBox", {
		Name = "Input",
		Size = UDim2.fromOffset(170, 28),
		BackgroundColor3 = theme.ControlColor,
		BackgroundTransparency = theme.ControlTransparency,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ClearTextOnFocus = false,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
		TextSize = theme.TextBody,
		TextColor3 = theme.TextPrimary,
		TextXAlignment = Enum.TextXAlignment.Left,
		PlaceholderText = tostring(config.Placeholder or ""),
		PlaceholderColor3 = theme.TextSecondary,
		Text = "",
		Parent = row.Control,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusSmall),
		}),
	})

	local default = tostring(config.Default or "")
	local state = State.new(ctx.Store, config.Flag, default)

	local destroyed = false
	local connections = {}

	local function applyValue(value)
		box.Text = tostring(value or "")
	end

	applyValue(state:Get())

	table.insert(connections, state:OnChanged(function(value)
		if destroyed then
			return
		end
		applyValue(value)
	end))

	table.insert(connections, box.FocusLost:Connect(function()
		if destroyed then
			return
		end
		local text = box.Text
		if state:Set(text) and config.Callback ~= nil then
			Util.safeCall(config.Callback, state:Get())
		end
	end))

	local handle = {
		Instance = row.Root,
	}

	handle.Get = function()
		return tostring(state:Get() or "")
	end

	handle.Set = function(value)
		if destroyed then
			return
		end
		state:Set(tostring(value or ""))
	end

	handle.OnChanged = function(fn)
		return state:OnChanged(fn)
	end

	handle.Destroy = function()
		if destroyed then
			return
		end
		destroyed = true
		for index = 1, #connections do
			connections[index]:Disconnect()
		end
		table.clear(connections)
		state:Destroy()
		box:Destroy()
		row.Destroy()
	end

	return handle
end

return Input
end

__modules["Components.Keybind"] = function(__require)
-- Keybind row: pill button that captures the next keyboard key as a string.
-- Escape cancels, Backspace/Delete clear to nil, other keys commit KeyCode.Name.
local Row = __require("UI.Row")
local State = __require("Core.State")
local Util = __require("Core.Util")
local New = __require("Core.New")

local Keybind = {}

function Keybind(ctx, config)
	config = config or {}
	local theme = ctx.Theme
	local window = ctx.Window
	local row = Row.new(ctx, {
		Title = config.Title,
		Desc = config.Desc,
	})

	local stroke = New("UIStroke", {
		Color = theme.Accent,
		Thickness = 1,
		Transparency = 1,
	})

	local button = New("TextButton", {
		Name = "Keybind",
		Size = UDim2.fromOffset(110, 28),
		BackgroundColor3 = theme.ControlColor,
		BackgroundTransparency = theme.ControlTransparency,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Medium),
		TextSize = theme.TextSmall,
		TextColor3 = theme.TextPrimary,
		Text = "None",
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = row.Control,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusSmall),
		}),
		stroke,
	})

	local default = Util.keyName(config.Default)
	local state = State.new(ctx.Store, config.Flag, default)

	local destroyed = false
	local capturing = false
	local captureConnection = nil
	local connections = {}

	local function refresh()
		if destroyed then
			return
		end
		if capturing then
			button.Text = "Press a key…"
			stroke.Transparency = 0.2
		else
			local value = Util.keyName(state:Get())
			button.Text = value or "None"
			stroke.Transparency = 1
		end
	end

	local function commit(newValue)
		if destroyed then
			return
		end
		if state:Set(newValue) and config.Callback ~= nil then
			Util.safeCall(config.Callback, state:Get())
		end
	end

	local function stopCapture()
		if not capturing then
			return
		end
		capturing = false
		if captureConnection ~= nil then
			captureConnection:Disconnect()
			captureConnection = nil
		end
		if window ~= nil then
			window.CapturingKey = false
		end
		refresh()
	end

	local function startCapture()
		if destroyed or capturing then
			return
		end
		if window ~= nil and window.CapturingKey then
			return
		end
		capturing = true
		if window ~= nil then
			window.CapturingKey = true
		end
		refresh()
		local userInputService = game:GetService("UserInputService")
		captureConnection = userInputService.InputBegan:Connect(function(input)
			if destroyed or not capturing then
				return
			end
			if input == nil or input.UserInputType ~= Enum.UserInputType.Keyboard then
				return
			end
			local keyCode = input.KeyCode
			if keyCode == Enum.KeyCode.Escape then
				stopCapture()
			elseif keyCode == Enum.KeyCode.Backspace or keyCode == Enum.KeyCode.Delete then
				stopCapture()
				commit(nil)
			else
				local name = Util.keyName(keyCode)
				if name == nil then
					return
				end
				stopCapture()
				commit(name)
			end
		end)
	end

	refresh()

	table.insert(connections, state:OnChanged(function()
		refresh()
	end))

	table.insert(connections, button.Activated:Connect(function()
		if destroyed then
			return
		end
		startCapture()
	end))

	local handle = {
		Instance = row.Root,
	}

	handle.Get = function()
		return Util.keyName(state:Get())
	end

	handle.Set = function(value)
		if destroyed then
			return
		end
		state:Set(Util.keyName(value))
	end

	handle.OnChanged = function(fn)
		return state:OnChanged(fn)
	end

	handle.Destroy = function()
		if destroyed then
			return
		end
		destroyed = true
		stopCapture()
		for index = 1, #connections do
			connections[index]:Disconnect()
		end
		table.clear(connections)
		state:Destroy()
		button:Destroy()
		row.Destroy()
	end

	return handle
end

return Keybind
end

__modules["Components.ColorPicker"] = function(__require)
-- ColorPicker row: color swatch button with an overlay popover (SV pad, hue strip, hex input).
local Row = __require("UI.Row")
local State = __require("Core.State")
local Util = __require("Core.Util")
local New = __require("Core.New")

local POPOVER_WIDTH = 236
local CONTENT_PADDING = 8
local PAD_WIDTH = 220
local PAD_HEIGHT = 130
local PAD_RADIUS = 8
local SV_CURSOR_SIZE = 12
local SV_CURSOR_HALF = SV_CURSOR_SIZE / 2
local HUE_WIDTH = 220
local HUE_HEIGHT = 12
local HUE_RADIUS = 6
local HUE_CURSOR_WIDTH = 4
local HUE_CURSOR_HEIGHT = 16
local HUE_CURSOR_HALF = HUE_CURSOR_WIDTH / 2
local HUE_CURSOR_Y = -2
local BOTTOM_HEIGHT = 28
local PREVIEW_SIZE = 22
local HEX_WIDTH = 86
local HEX_GAP = 8
local SWATCH_SIZE = 28

local function colorToHex(color)
	local r = math.floor(Util.clamp(color.R, 0, 1) * 255 + 0.5)
	local g = math.floor(Util.clamp(color.G, 0, 1) * 255 + 0.5)
	local b = math.floor(Util.clamp(color.B, 0, 1) * 255 + 0.5)
	return string.upper(string.format("#%02x%02x%02x", r, g, b))
end

local function parseHex(text)
	if type(text) ~= "string" then
		return nil
	end
	local trimmed = Util.trim(text)
	local hex = string.match(trimmed, "^#?(%x%x%x%x%x%x)$")
	if hex == nil then
		return nil
	end
	local r = tonumber(string.sub(hex, 1, 2), 16)
	local g = tonumber(string.sub(hex, 3, 4), 16)
	local b = tonumber(string.sub(hex, 5, 6), 16)
	if r == nil or g == nil or b == nil then
		return nil
	end
	return Color3.fromRGB(r, g, b)
end

local ColorPicker = function(ctx, config)
	config = config or {}
	local theme = ctx.Theme
	local callback = config.Callback

	local defaultColor = config.Default
	if typeof(defaultColor) ~= "Color3" then
		defaultColor = Color3.fromRGB(255, 255, 255)
	end

	local state = State.new(ctx.Store, config.Flag, defaultColor)
	local destroyed = false
	local popover = nil
	local stateConnection = nil
	local pendingColor = nil
	local button = nil

	local function currentColor(value)
		if value == nil then
			value = state:Get()
		end
		if typeof(value) == "Color3" then
			return value
		end
		return defaultColor
	end

	local initialColor = currentColor()
	local h, s, v = initialColor:ToHSV()

	local function renderOpen(color)
		local record = popover
		if record == nil or record.Released then
			return
		end
		record.SVBase.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
		record.SVCursor.Position = UDim2.fromOffset(
			s * PAD_WIDTH - SV_CURSOR_HALF,
			(1 - v) * PAD_HEIGHT - SV_CURSOR_HALF
		)
		record.HueCursor.Position = UDim2.fromOffset(
			h * HUE_WIDTH - HUE_CURSOR_HALF,
			HUE_CURSOR_Y
		)
		record.Preview.BackgroundColor3 = color
		record.HexBox.Text = colorToHex(color)
	end

	local function stopDrag(record)
		if record == nil then
			return
		end
		record.ActiveInput = nil
		local connections = record.DragConnections
		if connections == nil then
			return
		end
		for index = 1, #connections do
			connections[index]:Disconnect()
		end
		table.clear(connections)
	end

	local function releasePopover(record)
		if record == nil or record.Released then
			return
		end
		record.Released = true
		stopDrag(record)
		if popover == record then
			popover = nil
		end
		record.Handle = nil
		record.SVBase = nil
		record.SVCursor = nil
		record.HueCursor = nil
		record.Preview = nil
		record.HexBox = nil
		record.SVHit = nil
		record.HueHit = nil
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

	local function commitHsv()
		if destroyed then
			return
		end
		local color = Color3.fromHSV(h, s, v)
		pendingColor = color
		local changed = state:Set(color)
		pendingColor = nil
		if destroyed then
			return
		end
		renderOpen(currentColor())
		if changed and callback ~= nil then
			Util.safeCall(callback, state:Get())
		end
	end

	local function updateSV(record, position)
		local hit = record ~= nil and record.SVHit or nil
		if hit == nil or hit.Parent == nil then
			return
		end
		local origin = hit.AbsolutePosition
		local size = hit.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then
			return
		end
		s = Util.clamp((position.X - origin.X) / size.X, 0, 1)
		v = Util.clamp(1 - (position.Y - origin.Y) / size.Y, 0, 1)
		commitHsv()
	end

	local function updateHue(record, position)
		local hit = record ~= nil and record.HueHit or nil
		if hit == nil or hit.Parent == nil then
			return
		end
		local origin = hit.AbsolutePosition
		local size = hit.AbsoluteSize
		if size.X <= 0 then
			return
		end
		h = Util.clamp((position.X - origin.X) / size.X, 0, 1)
		commitHsv()
	end

	local function startDrag(record, kind, input)
		if destroyed or record == nil or record.Released then
			return
		end
		local inputType = input.UserInputType
		if inputType ~= Enum.UserInputType.MouseButton1 and inputType ~= Enum.UserInputType.Touch then
			return
		end
		stopDrag(record)
		record.ActiveInput = inputType
		if kind == "Hue" then
			updateHue(record, input.Position)
		else
			updateSV(record, input.Position)
		end
		if destroyed or record.Released or record.ActiveInput ~= inputType then
			stopDrag(record)
			return
		end
		local userInputService = game:GetService("UserInputService")
		table.insert(record.DragConnections, userInputService.InputChanged:Connect(function(changedInput)
			if destroyed or record.Released or record.ActiveInput == nil then
				return
			end
			local active = record.ActiveInput
			local matches
			if active == Enum.UserInputType.MouseButton1 then
				matches = changedInput.UserInputType == Enum.UserInputType.MouseMovement
			else
				matches = active == Enum.UserInputType.Touch and changedInput.UserInputType == Enum.UserInputType.Touch
			end
			if not matches then
				return
			end
			if kind == "Hue" then
				updateHue(record, changedInput.Position)
			else
				updateSV(record, changedInput.Position)
			end
		end))
		table.insert(record.DragConnections, userInputService.InputEnded:Connect(function(endedInput)
			if destroyed or record.Released then
				return
			end
			local active = record.ActiveInput
			if active == nil then
				return
			end
			local matches
			if active == Enum.UserInputType.MouseButton1 then
				matches = endedInput.UserInputType == Enum.UserInputType.MouseButton1
			else
				matches = active == Enum.UserInputType.Touch and endedInput.UserInputType == Enum.UserInputType.Touch
			end
			if matches then
				stopDrag(record)
			end
		end))
	end

	local function commitHex(record)
		if destroyed or record == nil or record.Released then
			return
		end
		local box = record.HexBox
		if box == nil then
			return
		end
		local color = parseHex(box.Text)
		if color == nil then
			box.Text = colorToHex(currentColor())
			return
		end
		h, s, v = color:ToHSV()
		pendingColor = color
		local changed = state:Set(color)
		pendingColor = nil
		if destroyed then
			return
		end
		local current = currentColor()
		button.BackgroundColor3 = current
		renderOpen(current)
		if changed and callback ~= nil then
			Util.safeCall(callback, state:Get())
		end
	end

	local function buildPopover()
		local color = currentColor()

		local svBase = New("Frame", {
			Name = "Base",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromHSV(h, 1, 1),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
		})

		local whiteOverlay = New("Frame", {
			Name = "Saturation",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
		}, {
			New("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
				}),
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(1, 1),
				}),
				Rotation = 0,
			}),
		})

		local blackOverlay = New("Frame", {
			Name = "Value",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(0, 0, 0),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
		}, {
			New("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(0, 0, 0)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(0, 0, 0)),
				}),
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(1, 0),
				}),
				Rotation = 90,
			}),
		})

		local svCursor = New("Frame", {
			Name = "Cursor",
			Size = UDim2.fromOffset(SV_CURSOR_SIZE, SV_CURSOR_SIZE),
			Position = UDim2.fromOffset(
				s * PAD_WIDTH - SV_CURSOR_HALF,
				(1 - v) * PAD_HEIGHT - SV_CURSOR_HALF
			),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			ZIndex = 2,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, theme.RadiusPill),
			}),
			New("UIStroke", {
				Color = Color3.fromRGB(0, 0, 0),
				Transparency = 0.5,
				Thickness = 1.5,
			}),
		})

		local svHit = New("Frame", {
			Name = "SVHit",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Active = true,
			ZIndex = 3,
		})

		local svPad = New("Frame", {
			Name = "SVPad",
			LayoutOrder = 1,
			Size = UDim2.fromOffset(PAD_WIDTH, PAD_HEIGHT),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ClipsDescendants = true,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, PAD_RADIUS),
			}),
			svBase,
			whiteOverlay,
			blackOverlay,
			svCursor,
			svHit,
		})

		local hueCursor = New("Frame", {
			Name = "Cursor",
			Size = UDim2.fromOffset(HUE_CURSOR_WIDTH, HUE_CURSOR_HEIGHT),
			Position = UDim2.fromOffset(h * HUE_WIDTH - HUE_CURSOR_HALF, HUE_CURSOR_Y),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			ZIndex = 2,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, theme.RadiusPill),
			}),
		})

		local hueHit = New("Frame", {
			Name = "HueHit",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Active = true,
			ZIndex = 3,
		})

		local hueStrip = New("Frame", {
			Name = "HueStrip",
			LayoutOrder = 2,
			Size = UDim2.fromOffset(HUE_WIDTH, HUE_HEIGHT),
			BackgroundColor3 = Color3.fromRGB(255, 0, 0),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, HUE_RADIUS),
			}),
			New("UIGradient", {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 0, 0)),
					ColorSequenceKeypoint.new(1 / 6, Color3.fromRGB(255, 255, 0)),
					ColorSequenceKeypoint.new(2 / 6, Color3.fromRGB(0, 255, 0)),
					ColorSequenceKeypoint.new(3 / 6, Color3.fromRGB(0, 255, 255)),
					ColorSequenceKeypoint.new(4 / 6, Color3.fromRGB(0, 0, 255)),
					ColorSequenceKeypoint.new(5 / 6, Color3.fromRGB(255, 0, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 0, 0)),
				}),
				Rotation = 0,
			}),
			hueCursor,
			hueHit,
		})

		local preview = New("Frame", {
			Name = "Preview",
			Position = UDim2.fromOffset(0, (BOTTOM_HEIGHT - PREVIEW_SIZE) / 2),
			Size = UDim2.fromOffset(PREVIEW_SIZE, PREVIEW_SIZE),
			BackgroundColor3 = color,
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, theme.RadiusPill),
			}),
			New("UIStroke", {
				Color = theme.StrokeColor,
				Transparency = 0.6,
				Thickness = 1,
			}),
		})

		local hexBox = New("TextBox", {
			Name = "Hex",
			Position = UDim2.fromOffset(PREVIEW_SIZE + HEX_GAP, 0),
			Size = UDim2.fromOffset(HEX_WIDTH, BOTTOM_HEIGHT),
			BackgroundColor3 = theme.ControlColor,
			BackgroundTransparency = theme.ControlTransparency,
			BorderSizePixel = 0,
			ClearTextOnFocus = false,
			FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
			TextSize = theme.TextSmall,
			TextColor3 = theme.TextPrimary,
			TextTransparency = theme.TextPrimaryTransparency,
			Text = colorToHex(color),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			PlaceholderText = "",
			PlaceholderColor3 = theme.TextSecondary,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, theme.RadiusSmall),
			}),
		})

		local bottomRow = New("Frame", {
			Name = "BottomRow",
			LayoutOrder = 3,
			Size = UDim2.fromOffset(PAD_WIDTH, BOTTOM_HEIGHT),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
		}, {
			preview,
			hexBox,
		})

		local content = New("Frame", {
			Name = "ColorPickerPopover",
			Size = UDim2.fromOffset(POPOVER_WIDTH, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = theme.PopoverColor,
			BackgroundTransparency = theme.PopoverTransparency,
			BorderSizePixel = 0,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, theme.RadiusCard),
			}),
			New("UIStroke", {
				Color = theme.StrokeColor,
				Transparency = theme.PopoverStrokeTransparency,
				Thickness = 1,
			}),
			New("UIPadding", {
				PaddingTop = UDim.new(0, CONTENT_PADDING),
				PaddingBottom = UDim.new(0, CONTENT_PADDING),
				PaddingLeft = UDim.new(0, CONTENT_PADDING),
				PaddingRight = UDim.new(0, CONTENT_PADDING),
			}),
			New("UIListLayout", {
				FillDirection = Enum.FillDirection.Vertical,
				Padding = UDim.new(0, 8),
				SortOrder = Enum.SortOrder.LayoutOrder,
				HorizontalAlignment = Enum.HorizontalAlignment.Left,
				VerticalAlignment = Enum.VerticalAlignment.Top,
			}),
			svPad,
			hueStrip,
			bottomRow,
		})

		local record = {
			Content = content,
			SVBase = svBase,
			SVCursor = svCursor,
			HueCursor = hueCursor,
			Preview = preview,
			HexBox = hexBox,
			SVHit = svHit,
			HueHit = hueHit,
			DragConnections = {},
			ActiveInput = nil,
			Handle = nil,
			Released = false,
		}

		svHit.InputBegan:Connect(function(input)
			if destroyed or record.Released then
				return
			end
			startDrag(record, "SV", input)
		end)
		hueHit.InputBegan:Connect(function(input)
			if destroyed or record.Released then
				return
			end
			startDrag(record, "Hue", input)
		end)
		hexBox.FocusLost:Connect(function()
			if destroyed or record.Released then
				return
			end
			local owner = record.Content
			if owner == nil or owner.Parent == nil then
				return
			end
			commitHex(record)
		end)

		return record
	end

	local function openPopover()
		if destroyed then
			return
		end
		local overlay = ctx.Window ~= nil and ctx.Window.Overlay or nil
		if overlay == nil then
			return
		end
		local record = buildPopover()
		popover = record
		local overlayHandle = overlay:Open({
			Anchor = button,
			Width = POPOVER_WIDTH,
			Content = record.Content,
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
		end
	end

	local function onButtonActivated()
		if destroyed then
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
	})

	button = New("TextButton", {
		Name = "ColorSwatch",
		Size = UDim2.fromOffset(SWATCH_SIZE, SWATCH_SIZE),
		BackgroundColor3 = initialColor,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		Parent = row.Control,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusSmall),
		}),
		New("UIStroke", {
			Color = theme.StrokeColor,
			Transparency = 0.6,
			Thickness = 1,
		}),
	})
	button.Activated:Connect(onButtonActivated)

	stateConnection = state:OnChanged(function(value)
		if destroyed then
			return
		end
		local color = currentColor(value)
		if pendingColor == nil or not Util.deepEqual(value, pendingColor) then
			h, s, v = color:ToHSV()
		end
		button.BackgroundColor3 = color
		renderOpen(color)
	end)

	local handle = {
		Instance = row.Root,
	}

	handle.Get = function()
		return currentColor()
	end

	handle.Set = function(color)
		if destroyed then
			return
		end
		if typeof(color) ~= "Color3" then
			return
		end
		state:Set(color)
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

return ColorPicker
end

__modules["Components.ProgressBar"] = function(__require)
-- ProgressBar: optional title, pill track and accent fill proportional to Value / Max.
local New = __require("Core.New")
local Util = __require("Core.Util")

local ProgressBar = {}

local function isFiniteNumber(value)
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function ProgressBar(ctx, config)
	config = config or {}
	local theme = ctx.Theme

	local maxValue = config.Max
	if not isFiniteNumber(maxValue) then
		maxValue = 100
	end

	local value = config.Value
	if not isFiniteNumber(value) then
		value = 0
	end
	if maxValue <= 0 then
		value = 0
	else
		value = Util.clamp(value, 0, maxValue)
	end

	local fill = New("Frame", {
		Name = "Fill",
		Size = UDim2.new(0, 0, 1, 0),
		BackgroundColor3 = theme.Accent,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusPill),
		}),
	})

	local track = New("Frame", {
		Name = "Track",
		Size = UDim2.new(1, 0, 0, 6),
		BackgroundColor3 = theme.TrackColor,
		BackgroundTransparency = theme.TrackTransparency,
		BorderSizePixel = 0,
		LayoutOrder = 2,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusPill),
		}),
		fill,
	})

	local children = {
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, 4),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}

	if config.Title ~= nil then
		table.insert(children, New("TextLabel", {
			Name = "Title",
			Size = UDim2.new(1, 0, 0, 16),
			BackgroundTransparency = 1,
			FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
			TextSize = theme.TextSmall,
			TextColor3 = theme.TextSecondary,
			TextTransparency = theme.TextSecondaryTransparency,
			Text = tostring(config.Title),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Center,
			LayoutOrder = 1,
		}))
	end
	table.insert(children, track)

	local root = New("Frame", {
		Name = "ProgressBar",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, children)

	local destroyed = false

	local function ratio()
		if maxValue <= 0 then
			return 0
		end
		return value / maxValue
	end

	local function apply()
		fill.Size = UDim2.new(ratio(), 0, 1, 0)
	end

	apply()

	local handle = {
		Instance = root,
	}

	handle.Set = function(v)
		if destroyed then
			return
		end
		if not isFiniteNumber(v) then
			return
		end
		if maxValue <= 0 then
			value = 0
		else
			value = Util.clamp(v, 0, maxValue)
		end
		apply()
	end

	handle.Get = function()
		return value
	end

	handle.SetMax = function(m)
		if destroyed then
			return
		end
		if not isFiniteNumber(m) then
			return
		end
		maxValue = m
		if maxValue <= 0 then
			value = 0
		else
			value = Util.clamp(value, 0, maxValue)
		end
		apply()
	end

	handle.Destroy = function()
		if destroyed then
			return
		end
		destroyed = true
		root:Destroy()
	end

	return handle
end

return ProgressBar
end

__modules["Components.Paragraph"] = function(__require)
-- Paragraph: optional title and wrapped description stacked vertically.
local New = __require("Core.New")

local Paragraph = {}

function Paragraph(ctx, config)
	config = config or {}
	local theme = ctx.Theme

	local children = {
		New("UIPadding", {
			PaddingTop = UDim.new(0, 2),
			PaddingBottom = UDim.new(0, 2),
			PaddingLeft = UDim.new(0, 4),
			PaddingRight = UDim.new(0, 4),
		}),
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, 2),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}

	if config.Title ~= nil then
		table.insert(children, New("TextLabel", {
			Name = "Title",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Medium),
			TextSize = theme.TextLabel,
			TextColor3 = theme.TextPrimary,
			TextTransparency = theme.TextPrimaryTransparency,
			Text = tostring(config.Title),
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			LayoutOrder = 1,
		}))
	end

	if config.Desc ~= nil then
		table.insert(children, New("TextLabel", {
			Name = "Desc",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
			TextSize = theme.TextBody,
			TextColor3 = theme.TextSecondary,
			TextTransparency = theme.TextSecondaryTransparency,
			Text = tostring(config.Desc),
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			LayoutOrder = 2,
		}))
	end

	local frame = New("Frame", {
		Name = "Paragraph",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, children)

	local handle = {
		Instance = frame,
	}

	handle.Destroy = function()
		frame:Destroy()
	end

	return handle
end

return Paragraph
end

__modules["Components.Divider"] = function(__require)
-- Divider: 1px horizontal rule using the primary text color at 0.9 transparency.
local New = __require("Core.New")

local Divider = {}

function Divider(ctx, config)
	local theme = ctx.Theme

	local frame = New("Frame", {
		Name = "Divider",
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = theme.TextPrimary,
		BackgroundTransparency = 0.9,
		BorderSizePixel = 0,
	})

	local handle = {
		Instance = frame,
	}

	handle.Destroy = function()
		frame:Destroy()
	end

	return handle
end

return Divider
end

__modules["Components.Space"] = function(__require)
-- Space: invisible vertical spacer with a configurable pixel height.
local New = __require("Core.New")

local Space = {}

function Space(ctx, config)
	config = config or {}
	local size = config.Size
	if type(size) ~= "number" then
		size = 4
	end

	local frame = New("Frame", {
		Name = "Space",
		Size = UDim2.new(1, 0, 0, size),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	})

	local handle = {
		Instance = frame,
	}

	handle.Destroy = function()
		frame:Destroy()
	end

	return handle
end

return Space
end

__modules["Overlays.Notify"] = function(__require)
-- Toast notifications stacked in the top-right corner of the global layer.
local New = __require("Core.New")
local Icons = __require("Core.Icons")
local Util = __require("Core.Util")
local Theme = __require("Core.Theme")
local Layer = __require("Overlays.Layer")

local Notify = {}

local MAX_TOASTS = 4
local DEFAULT_DURATION = 4
local TOAST_WIDTH = 300
local CONTAINER_MARGIN = 12
local TOAST_GAP = 8
local CARD_PADDING_TOP = 12
local CARD_PADDING_RIGHT = 8
local CARD_PADDING_BOTTOM = 10
local CARD_PADDING_LEFT = 14
local ROW_GAP = 8
local COLUMN_GAP = 2
local CLOSE_SIZE = 22
local CLOSE_ICON_SIZE = 14

local container = nil
local toasts = {}
local orderCounter = 0

local function toText(value)
	if type(value) == "string" then
		return value
	end
	if value == nil then
		return nil
	end
	return tostring(value)
end

local function accentFor(theme, kind)
	if kind == "Success" then
		return theme.Success
	elseif kind == "Warning" then
		return theme.Warning
	elseif kind == "Error" then
		return theme.Error
	elseif kind == "Info" then
		return theme.Info
	end
	return theme.Accent
end

local function dismiss(record)
	if record == nil or record.closed then
		return
	end
	record.closed = true
	local index = table.find(toasts, record)
	if index ~= nil then
		table.remove(toasts, index)
	end
	local card = record.card
	record.card = nil
	if card ~= nil then
		Util.safeCall(function()
			card:Destroy()
		end)
	end
	if #toasts == 0 and record.container ~= nil and container == record.container then
		local old = container
		container = nil
		Util.safeCall(function()
			old:Destroy()
		end)
	end
end

local function ensureContainer()
	local gui = Layer.get()
	if container ~= nil then
		local ok, parent = pcall(function()
			return container.Parent
		end)
		if ok and parent == gui then
			return container
		end
		container = nil
		toasts = {}
	end

	local frame = New("Frame", {
		Name = "FrequencyToasts",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -CONTAINER_MARGIN, 0, CONTAINER_MARGIN),
		Size = UDim2.new(0, TOAST_WIDTH, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = gui,
	}, {
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, TOAST_GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Top,
		}),
	})
	container = frame
	return frame
end

local function tweenEnter(scale, theme)
	local duration = theme.MotionNormal
	if type(duration) ~= "number" or duration <= 0 then
		scale.Scale = 1
		return
	end
	local tweenService = game:GetService("TweenService")
	local info = TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local tween = tweenService:Create(scale, info, { Scale = 1 })
	tween:Play()
end

function Notify.show(config, theme, lowPower)
	if type(config) ~= "table" then
		config = {}
	end
	if type(theme) ~= "table" then
		theme = Theme.new("Carbon")
	end

	while #toasts >= MAX_TOASTS do
		dismiss(toasts[1])
	end

	local parent = ensureContainer()

	local title = toText(config.Title)
	if title == nil then
		title = ""
	end
	local content = toText(config.Content)
	if content == "" then
		content = nil
	end
	local iconId = nil
	if config.Icon ~= nil then
		iconId = Icons.resolve(config.Icon)
	end
	local duration = config.Duration
	if type(duration) ~= "number" or duration ~= duration then
		duration = DEFAULT_DURATION
	end
	local canClose = config.CanClose ~= false

	local record = {
		card = nil,
		container = parent,
		closed = false,
	}

	local children = {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusCard),
		}),
		New("UIStroke", {
			Color = theme.StrokeColor,
			Transparency = theme.PopoverStrokeTransparency,
			Thickness = 1,
		}),
		New("UIPadding", {
			PaddingTop = UDim.new(0, CARD_PADDING_TOP),
			PaddingRight = UDim.new(0, CARD_PADDING_RIGHT),
			PaddingBottom = UDim.new(0, CARD_PADDING_BOTTOM),
			PaddingLeft = UDim.new(0, CARD_PADDING_LEFT),
		}),
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, ROW_GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Left,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}),
		New("Frame", {
			Name = "Accent",
			Size = UDim2.fromOffset(3, 18),
			BackgroundColor3 = accentFor(theme, config.Type),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			LayoutOrder = 1,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, theme.RadiusPill),
			}),
		}),
	}

	if iconId ~= nil then
		table.insert(children, New("ImageLabel", {
			Name = "Icon",
			Size = UDim2.fromOffset(18, 18),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Image = iconId,
			ImageColor3 = theme.TextSecondary,
			ImageTransparency = theme.TextSecondaryTransparency,
			ScaleType = Enum.ScaleType.Fit,
			LayoutOrder = 2,
		}))
	end

	local textChildren = {
		New("UIFlexItem", {
			FlexMode = Enum.UIFlexMode.Fill,
		}),
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, COLUMN_GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Left,
			VerticalAlignment = Enum.VerticalAlignment.Top,
		}),
		New("TextLabel", {
			Name = "Title",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Bold),
			TextSize = theme.TextLabel,
			TextColor3 = theme.TextPrimary,
			TextTransparency = theme.TextPrimaryTransparency,
			Text = title,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			LayoutOrder = 1,
		}),
	}

	if content ~= nil then
		table.insert(textChildren, New("TextLabel", {
			Name = "Content",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
			TextSize = theme.TextBody,
			TextColor3 = theme.TextSecondary,
			TextTransparency = theme.TextSecondaryTransparency,
			Text = content,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			LayoutOrder = 2,
		}))
	end

	table.insert(children, New("Frame", {
		Name = "Text",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = 3,
	}, textChildren))

	if canClose then
		local closeButton = New("TextButton", {
			Name = "Close",
			Size = UDim2.fromOffset(CLOSE_SIZE, CLOSE_SIZE),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			LayoutOrder = 4,
		}, {
			New("ImageLabel", {
				Name = "Icon",
				Size = UDim2.fromOffset(CLOSE_ICON_SIZE, CLOSE_ICON_SIZE),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Image = Icons.resolve("x") or "",
				ImageColor3 = theme.TextSecondary,
				ImageTransparency = theme.TextSecondaryTransparency,
				ScaleType = Enum.ScaleType.Fit,
			}),
		})
		closeButton.Activated:Connect(function()
			dismiss(record)
		end)
		table.insert(children, closeButton)
	end

	local scale = nil
	if lowPower ~= true then
		scale = New("UIScale", {
			Name = "EnterScale",
			Scale = 0.96,
		})
		table.insert(children, scale)
	end

	orderCounter += 1
	local card = New("Frame", {
		Name = "Toast",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = theme.PopoverColor,
		BackgroundTransparency = theme.PopoverTransparency,
		BorderSizePixel = 0,
		LayoutOrder = orderCounter,
		Parent = parent,
	}, children)
	record.card = card

	if scale ~= nil then
		Util.safeCall(tweenEnter, scale, theme)
	end

	table.insert(toasts, record)

	if duration > 0 and duration < math.huge then
		task.delay(duration, function()
			dismiss(record)
		end)
	end

	local handle = {
		Instance = card,
	}
	handle.Dismiss = function()
		dismiss(record)
	end
	return handle
end

return Notify
end

__modules["Overlays.Layer"] = function(__require)
-- Global overlay layer: one ScreenGui shared by toasts and dialogs, plus the
-- dialog stack that drives the Escape key listener.
local New = __require("Core.New")
local Host = __require("Core.Host")
local Util = __require("Core.Util")

local Layer = {}

local cached = nil
local stack = {}
local connection = nil

local function isAlive(instance)
	if instance == nil then
		return false
	end
	local ok, parent = pcall(function()
		return instance.Parent
	end)
	return ok and parent ~= nil
end

local function dropListener()
	if connection ~= nil then
		connection:Disconnect()
		connection = nil
	end
end

local function onInputBegan(input, _gameProcessed)
	if input == nil or input.KeyCode ~= Enum.KeyCode.Escape then
		return
	end
	local top = stack[#stack]
	if top == nil then
		return
	end
	if top.Dismissible == false then
		return
	end
	if type(top.Close) == "function" then
		Util.safeCall(top.Close, top)
	end
end

local function ensureListener()
	if connection ~= nil then
		return
	end
	local ok, userInputService = pcall(function()
		return game:GetService("UserInputService")
	end)
	if not ok or userInputService == nil then
		return
	end
	connection = userInputService.InputBegan:Connect(onInputBegan)
end

local function closePending(pending)
	for index = #pending, 1, -1 do
		local dialog = pending[index]
		if type(dialog) == "table" and type(dialog.Close) == "function" then
			Util.safeCall(dialog.Close, dialog)
		end
	end
end

function Layer.get()
	if cached ~= nil then
		if isAlive(cached) then
			return cached
		end
		cached = nil
		dropListener()
		local pending = stack
		stack = {}
		closePending(pending)
	end

	local gui = New("ScreenGui", {
		Name = "FrequencyUIOverlay",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		DisplayOrder = 100,
		Parent = Host.get(),
	})
	cached = gui
	return gui
end

function Layer.destroy()
	dropListener()
	local pending = stack
	stack = {}
	closePending(pending)
	local gui = cached
	cached = nil
	if gui ~= nil then
		Util.safeCall(function()
			gui:Destroy()
		end)
	end
end

function Layer.pushDialog(dialog)
	if type(dialog) ~= "table" then
		return
	end
	if table.find(stack, dialog) ~= nil then
		return
	end
	stack[#stack + 1] = dialog
	ensureListener()
end

function Layer.popDialog(dialog)
	if dialog == nil then
		return
	end
	for index = #stack, 1, -1 do
		if stack[index] == dialog then
			table.remove(stack, index)
			break
		end
	end
	if #stack == 0 then
		dropListener()
	end
end

return Layer
end

__modules["Overlays.Dialog"] = function(__require)
-- Modal dialog card with scrim, stacked on the global overlay layer.
local New = __require("Core.New")
local Icons = __require("Core.Icons")
local Util = __require("Core.Util")
local Theme = __require("Core.Theme")
local Layer = __require("Overlays.Layer")

local Dialog = {}

local CARD_WIDTH = 380
local CARD_RADIUS = 16
local CARD_PADDING = 16
local LIST_GAP = 10
local HEADER_GAP = 8
local ICON_SIZE = 18
local BUTTON_WIDTH = 92
local BUTTON_HEIGHT = 30
local BUTTON_GAP = 8
local DIALOG_BASE_ZINDEX = 10
local nextDialogZIndex = DIALOG_BASE_ZINDEX

local function allocateDialogZIndex()
	local scrimZIndex = nextDialogZIndex
	nextDialogZIndex = scrimZIndex + 2
	return scrimZIndex
end

local function toText(value)
	if type(value) == "string" then
		return value
	end
	if value == nil then
		return nil
	end
	return tostring(value)
end

local function tweenPop(scale, theme)
	local duration = theme.MotionNormal
	if type(duration) ~= "number" or duration <= 0 then
		scale.Scale = 1
		return
	end
	local tweenService = game:GetService("TweenService")
	local info = TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local tween = tweenService:Create(scale, info, { Scale = 1 })
	tween:Play()
end

function Dialog.show(config, theme, lowPower)
	if type(config) ~= "table" then
		config = {}
	end
	if type(theme) ~= "table" then
		theme = Theme.new("Carbon")
	end

	local gui = Layer.get()
	local scrimZIndex = allocateDialogZIndex()

	local dismissible = config.Dismissible ~= false
	local closed = false
	local handle = {}
	local scrim = nil
	local card = nil

	local function close()
		if closed then
			return
		end
		closed = true
		Layer.popDialog(handle)
		local currentScrim = scrim
		scrim = nil
		if currentScrim ~= nil then
			Util.safeCall(function()
				currentScrim:Destroy()
			end)
		end
		local currentCard = card
		card = nil
		if currentCard ~= nil then
			Util.safeCall(function()
				currentCard:Destroy()
			end)
		end
	end

	handle.Close = close
	handle.Dismissible = dismissible

	scrim = New("TextButton", {
		Name = "DialogScrim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = theme.ScrimColor,
		BackgroundTransparency = theme.ScrimTransparency,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		ZIndex = scrimZIndex,
		Parent = gui,
	})
	scrim.Activated:Connect(function()
		if closed then
			return
		end
		if dismissible then
			close()
		end
	end)

	local title = toText(config.Title)
	if title == nil then
		title = ""
	end
	local content = toText(config.Content)
	if content == "" then
		content = nil
	end
	local iconId = nil
	if config.Icon ~= nil then
		iconId = Icons.resolve(config.Icon)
	end

	local cardChildren = {
		New("UICorner", {
			CornerRadius = UDim.new(0, CARD_RADIUS),
		}),
		New("UIStroke", {
			Color = theme.StrokeColor,
			Transparency = theme.PopoverStrokeTransparency,
			Thickness = 1,
		}),
		New("UIPadding", {
			PaddingTop = UDim.new(0, CARD_PADDING),
			PaddingRight = UDim.new(0, CARD_PADDING),
			PaddingBottom = UDim.new(0, CARD_PADDING),
			PaddingLeft = UDim.new(0, CARD_PADDING),
		}),
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, LIST_GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Left,
			VerticalAlignment = Enum.VerticalAlignment.Top,
		}),
	}

	local headerChildren = {
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, HEADER_GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Left,
			VerticalAlignment = Enum.VerticalAlignment.Center,
		}),
	}
	if iconId ~= nil then
		table.insert(headerChildren, New("ImageLabel", {
			Name = "Icon",
			Size = UDim2.fromOffset(ICON_SIZE, ICON_SIZE),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Image = iconId,
			ImageColor3 = theme.TextSecondary,
			ImageTransparency = theme.TextSecondaryTransparency,
			ScaleType = Enum.ScaleType.Fit,
			LayoutOrder = 1,
		}))
	end
	table.insert(headerChildren, New("TextLabel", {
		Name = "Title",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Bold),
		TextSize = theme.TextTitle,
		TextColor3 = theme.TextPrimary,
		TextTransparency = theme.TextPrimaryTransparency,
		Text = title,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		LayoutOrder = 2,
	}, {
		New("UIFlexItem", {
			FlexMode = Enum.UIFlexMode.Fill,
		}),
	}))

	table.insert(cardChildren, New("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = 1,
	}, headerChildren))

	if content ~= nil then
		table.insert(cardChildren, New("TextLabel", {
			Name = "Content",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
			TextSize = theme.TextBody,
			TextColor3 = theme.TextSecondary,
			TextTransparency = theme.TextSecondaryTransparency,
			Text = content,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			LayoutOrder = 2,
		}))
	end

	local specs = {}
	local buttons = config.Buttons
	if type(buttons) == "table" then
		for index = 1, #buttons do
			if type(buttons[index]) == "table" then
				table.insert(specs, buttons[index])
			end
		end
	end

	if #specs > 0 then
		local buttonRowChildren = {
			New("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0, BUTTON_GAP),
				SortOrder = Enum.SortOrder.LayoutOrder,
				HorizontalAlignment = Enum.HorizontalAlignment.Right,
				VerticalAlignment = Enum.VerticalAlignment.Center,
			}),
		}
		for index = 1, #specs do
			local spec = specs[index]
			local variant = spec.Variant
			local background, transparency, textColor, textTransparency
			if variant == "Accent" then
				background = theme.Accent
				transparency = 0
				textColor = theme.OnAccent
				textTransparency = 0
			elseif variant == "Danger" then
				background = theme.Error
				transparency = 0
				textColor = Color3.new(1, 1, 1)
				textTransparency = 0
			else
				background = theme.ControlColor
				transparency = theme.ControlTransparency
				textColor = theme.TextPrimary
				textTransparency = theme.TextPrimaryTransparency
			end

			local buttonTitle = toText(spec.Title)
			if buttonTitle == nil then
				buttonTitle = ""
			end
			local button = New("TextButton", {
				Name = "Button" .. index,
				Size = UDim2.fromOffset(BUTTON_WIDTH, BUTTON_HEIGHT),
				BackgroundColor3 = background,
				BackgroundTransparency = transparency,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Medium),
				TextSize = theme.TextHeading,
				TextColor3 = textColor,
				TextTransparency = textTransparency,
				Text = buttonTitle,
				LayoutOrder = index,
			}, {
				New("UICorner", {
					CornerRadius = UDim.new(0, theme.RadiusSmall),
				}),
			})
			local callback = spec.Callback
			button.Activated:Connect(function()
				if closed then
					return
				end
				close()
				if callback ~= nil then
					Util.safeCall(callback)
				end
			end)
			table.insert(buttonRowChildren, button)
		end
		table.insert(cardChildren, New("Frame", {
			Name = "Buttons",
			Size = UDim2.new(1, 0, 0, BUTTON_HEIGHT),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			LayoutOrder = 3,
		}, buttonRowChildren))
	end

	local scale = nil
	if lowPower ~= true then
		scale = New("UIScale", {
			Name = "EnterScale",
			Scale = 0.96,
		})
		table.insert(cardChildren, scale)
	end

	card = New("Frame", {
		Name = "DialogCard",
		Size = UDim2.new(0, CARD_WIDTH, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = theme.PopoverColor,
		BackgroundTransparency = theme.PopoverTransparency,
		BorderSizePixel = 0,
		Active = true,
		ZIndex = scrimZIndex + 1,
		Parent = gui,
	}, cardChildren)
	handle.Instance = card

	if scale ~= nil then
		Util.safeCall(tweenPop, scale, theme)
	end

	Layer.pushDialog(handle)
	return handle
end

return Dialog
end

return __require("Init")
