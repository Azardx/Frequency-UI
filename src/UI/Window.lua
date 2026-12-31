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

	local logoBadge = New("Frame", {
		Name = "LogoBadge",
		Size = UDim2.fromOffset(28, 28),
		Position = UDim2.new(0, 10, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = theme.Accent,
		BackgroundTransparency = 0.92,
		BorderSizePixel = 0,
		ZIndex = 1,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusSmall),
		}),
		New("UIStroke", {
			Color = theme.Accent,
			Transparency = 0.80,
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
	local sheen = New("Frame", {
		Name = "Sheen",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = theme.GlowColor,
		BackgroundTransparency = theme.GlowTransparency,
		BorderSizePixel = 0,
		ZIndex = 1,
	}, {
		New("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.48, 0.65),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})

	local topGlow = New("Frame", {
		Name = "TopGlow",
		Position = UDim2.new(0, theme.RadiusWindow, 0, 0),
		Size = UDim2.new(1, -(theme.RadiusWindow * 2), 0, 2),
		BackgroundColor3 = theme.Accent,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, {
		New("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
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
		sheen,
		topGlow,
		titlebar,
		titlebarDivider,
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
		SelectedTab = nil,
		CapturingKey = false,
		OpenButton = nil,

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
		closeButton.BackgroundTransparency = theme.ControlTransparency
	end))
	window:_Track(closeButton.MouseLeave:Connect(function()
		closeButton.BackgroundTransparency = 1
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

	window:_ApplyFit(true)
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
	if center then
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
	KeyCapture.cancelScope(1, self)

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
