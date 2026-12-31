-- Live integration smoke for Frequency UI. Bundled after dist/FrequencyUI.lua,
-- so the public Frequency table is already in scope.
local env = getgenv()
if type(env) ~= "table" then
	env = _G
end

local function safeInvoke(fn)
	if type(fn) ~= "function" then
		return false
	end
	local ok, err = pcall(fn)
	if not ok then
		warn("[Frequency Smoke] cleanup: " .. tostring(err))
	end
	return ok
end

local function getExecutorFunction(name)
	local okEnv, current = pcall(getfenv)
	if okEnv and type(current) == "table" then
		local fn = current[name]
		if type(fn) == "function" then
			return fn
		end
	end
	if type(env) == "table" then
		local fn = env[name]
		if type(fn) == "function" then
			return fn
		end
	end
	local okGenv, shared = pcall(getgenv)
	if okGenv and type(shared) == "table" then
		local fn = shared[name]
		if type(fn) == "function" then
			return fn
		end
	end
	return nil
end

local function destroyPrevious(previous)
	if type(previous) ~= "table" then
		return
	end
	local previousDialog = previous.dialog
	if type(previousDialog) == "table" and type(previousDialog.Close) == "function" then
		safeInvoke(function()
			previousDialog:Close()
		end)
	end
	local previousToast = previous.toast
	if type(previousToast) == "table" and type(previousToast.Dismiss) == "function" then
		safeInvoke(function()
			previousToast:Dismiss()
		end)
	end
	local previousWindow = previous.window
	if type(previousWindow) == "table" and type(previousWindow.Destroy) == "function" then
		safeInvoke(function()
			previousWindow:Destroy()
		end)
	end
	local previousFrequency = previous.Frequency
	if type(previousFrequency) == "table" and type(previousFrequency.Destroy) == "function" then
		safeInvoke(function()
			previousFrequency:Destroy()
		end)
	end
end

destroyPrevious(env.__frequencySmoke)
env.__frequencySmoke = nil

local function sameList(a, b)
	if type(a) ~= "table" or type(b) ~= "table" or #a ~= #b then
		return false
	end
	for index = 1, #a do
		if a[index] ~= b[index] then
			return false
		end
	end
	return true
end

local function containsValue(list, value)
	if type(list) ~= "table" then
		return false
	end
	for index = 1, #list do
		if list[index] == value then
			return true
		end
	end
	return false
end

local function sameColor(a, b)
	if typeof(a) ~= "Color3" or typeof(b) ~= "Color3" then
		return false
	end
	return a.R == b.R and a.G == b.G and a.B == b.B
end

local function findControlButton(element, buttonName)
	local root = element.Instance
	if root == nil then
		return nil
	end
	local control = root:FindFirstChild("Control")
	if control == nil then
		local layout = root:FindFirstChild("Layout")
		if layout == nil then
			return nil
		end
		control = layout:FindFirstChild("Control")
	end
	if control == nil then
		return nil
	end
	return control:FindFirstChild(buttonName)
end

-- Fires a GuiButton's Activated handlers through the executor bridge when one
-- exists, falling back to a synthesized click at the button center.
local function invokeSignal(signal, ...)
	if signal == nil then
		return false
	end
	local getconnections = getExecutorFunction("getconnections")
	if getconnections ~= nil then
		local ok, connections = pcall(getconnections, signal)
		if ok and type(connections) == "table" then
			local invoked = false
			for index = 1, #connections do
				local connection = connections[index]
				local callback = nil
				local okCallback, value = pcall(function()
					return connection.Function
				end)
				if okCallback then
					callback = value
				end
				if type(callback) ~= "function" then
					local okLegacy, legacy = pcall(function()
						return connection.func
					end)
					if okLegacy then
						callback = legacy
					end
				end
				if type(callback) == "function" then
					local called, err = pcall(callback, ...)
					if called then
						invoked = true
					else
						warn("[Frequency Smoke] signal callback error: " .. tostring(err))
					end
				else
					local okFire, fire = pcall(function()
						return connection.Fire
					end)
					if okFire and type(fire) == "function" then
						local called = pcall(function()
							fire(connection)
						end)
						if called then
							invoked = true
						end
					end
				end
			end
			if invoked then
				return true
			end
		end
	end
	local firesignal = getExecutorFunction("firesignal")
	if firesignal ~= nil then
		local ok = pcall(firesignal, signal)
		if ok then
			return true
		end
	end
	return false
end

local function activateButton(button)
	if button == nil then
		return false
	end
	if invokeSignal(button.Activated) then
		return true
	end
	local position = button.AbsolutePosition
	local size = button.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		return false
	end
	local x = position.X + size.X * 0.5
	local y = position.Y + size.Y * 0.5
	local mouse1click = getExecutorFunction("mouse1click")
	if mouse1click ~= nil then
		local ok = pcall(mouse1click, x, y)
		if ok then
			task.wait(0.05)
			return true
		end
	end
	local okService, virtualInput = pcall(function()
		return game:GetService("VirtualInputManager")
	end)
	if okService and virtualInput ~= nil then
		local ok = pcall(function()
			virtualInput:SendMouseButtonEvent(x, y, 0, true, game, 0)
			virtualInput:SendMouseButtonEvent(x, y, 0, false, game, 0)
		end)
		if ok then
			task.wait(0.05)
			return true
		end
	end
	return false
end

local function pressKey(keyCode)
	local userInputService = game:GetService("UserInputService")
	local input = {
		UserInputType = Enum.UserInputType.Keyboard,
		KeyCode = keyCode,
	}
	local getconnections = getExecutorFunction("getconnections")
	if getconnections ~= nil then
		local okConnections, connections = pcall(getconnections, userInputService.InputBegan)
		if okConnections and type(connections) == "table" and #connections > 0 then
			local invoked = false
			for _, connection in ipairs(connections) do
				local callback = connection.Function or connection.func
				if type(callback) == "function" then
					local okCallback, err = pcall(callback, input, false)
					if not okCallback then
						warn("[Smoke] InputBegan callback error: " .. tostring(err))
					end
					invoked = true
				elseif type(connection.Fire) == "function" then
					pcall(connection.Fire, connection)
					invoked = true
				end
			end
			if invoked then
				task.wait(0.05)
				return true
			end
		end
	end
	local okService, virtualInput = pcall(function()
		return game:GetService("VirtualInputManager")
	end)
	if okService and virtualInput ~= nil then
		local ok = pcall(function()
			virtualInput:SendKeyEvent(true, keyCode, false, game)
			virtualInput:SendKeyEvent(false, keyCode, false, game)
		end)
		if ok then
			task.wait(0.05)
			return true
		end
	end
	return false
end

local PERSIST_FOLDER = "FrequencySmokeConfig"
local PERSIST_PATH = "Frequency/" .. PERSIST_FOLDER .. ".json"

local ok, result = xpcall(function()
	assert(type(Frequency) == "table", "Frequency bundle did not load")
	assert(Frequency.Version == "1.0.0", "unexpected Frequency.Version")
	assert(type(Frequency.windows) == "table" and #Frequency.windows == 0, "Frequency.windows should start empty")
	assert(Frequency.theme == nil, "Frequency.theme should start nil")
	assert(Frequency.lowPower == false, "Frequency.lowPower should start false")

	Frequency:RegisterIcons({ smoke_icon = "rbxassetid://98755624629571" })

	local window = Frequency:CreateWindow({
		Title = "Frequency Smoke",
		Version = "v1.0.0",
		Folder = nil,
		LowPower = false,
	})
	assert(type(window) == "table", "CreateWindow did not return a window")
	assert(#Frequency.windows == 1 and Frequency.windows[1] == window, "CreateWindow should track the window")
	assert(Frequency.theme == window.Theme, "Frequency.theme should mirror the last window theme")
	assert(Frequency.lowPower == window.LowPower, "Frequency.lowPower should mirror the last window")

	local smokeState = {
		Frequency = Frequency,
		window = window,
	}
	env.__frequencySmoke = smokeState

	-- Tabs and sections: tab 1 single column, tab 2 two-column grid.
	local tab1 = window:Tab({ Title = "Home", Icon = "house" })
	local tab2 = window:Tab({ Title = "Settings", Icon = "settings" })
	assert(tab1 ~= nil and tab2 ~= nil, "Tab creation failed")
	assert(window.SelectedTab == tab1, "first tab should be selected automatically")

	local section = tab1:Section({ Title = "Controls", Opened = true, Columns = 1 })
	local compactSection = tab2:Section({ Title = "Grid", Opened = true, Columns = 2 })
	assert(section ~= nil and compactSection ~= nil, "Section creation failed")
	assert(section.Columns == 1 and compactSection.Columns == 2, "section column counts mismatch")
	assert(section.Body:FindFirstChildOfClass("UIListLayout") ~= nil, "single-column section should use UIListLayout")
	assert(compactSection.Body:FindFirstChildOfClass("UIGridLayout") ~= nil, "two-column section should use UIGridLayout")

	-- Every component type in the single-column section.
	local buttonHits = 0
	local button = section:Button({
		Title = "Run",
		Desc = "Counts button presses",
		Variant = "Accent",
		Callback = function()
			buttonHits += 1
		end,
	})
	local toggleCallbackHits = 0
	local toggle = section:Toggle({
		Title = "Enabled",
		Desc = "Toggle flag",
		Default = false,
		Flag = "smoke_enabled",
		Callback = function()
			toggleCallbackHits += 1
		end,
	})
	local slider = section:Slider({
		Title = "Volume",
		Desc = "Slider flag",
		Min = 0,
		Max = 100,
		Step = 5,
		Default = 50,
		Flag = "smoke_volume",
		Suffix = "%",
	})
	local single = section:Dropdown({
		Title = "Single",
		Desc = "Single dropdown",
		Values = { "Alpha", "Beta", "Gamma" },
		Default = "Alpha",
		Flag = "smoke_mode",
	})
	local multi = section:Dropdown({
		Title = "Multi",
		Desc = "Multi dropdown",
		Values = { "One", "Two", "Three" },
		Default = { "One" },
		Multi = true,
		Flag = "smoke_multi",
	})
	local input = section:Input({
		Title = "Name",
		Desc = "Input flag",
		Default = "hello",
		Placeholder = "Type here",
		Flag = "smoke_name",
	})
	local keybind = section:Keybind({
		Title = "Keybind",
		Desc = "Keybind flag",
		Default = "F1",
		Flag = "smoke_key",
	})
	local colorPicker = section:ColorPicker({
		Title = "Color",
		Desc = "Color flag",
		Default = Color3.fromRGB(255, 128, 0),
		Flag = "smoke_color",
	})
	local progress = section:ProgressBar({
		Title = "Progress",
		Value = 40,
		Max = 100,
	})
	local paragraph = section:Paragraph({
		Title = "Paragraph",
		Desc = "Wrapped description text.",
	})
	local divider = section:Divider()
	local space = section:Space({ Size = 6 })

	-- Two-column section elements (compact rows).
	local compactToggle = compactSection:Toggle({
		Title = "Compact Toggle",
		Default = false,
		Flag = "smoke_compact_toggle",
	})
	local compactSlider = compactSection:Slider({
		Title = "Compact Slider",
		Min = 0,
		Max = 10,
		Step = 1,
		Default = 3,
		Flag = "smoke_compact_slider",
	})
	local compactDropdown = compactSection:Dropdown({
		Title = "Compact Dropdown",
		Values = { "Red", "Blue" },
		Default = "Red",
		Flag = "smoke_compact_mode",
	})
	local compactButton = compactSection:Button({ Title = "Compact Button", Callback = function() end })
	local compactProgress = compactSection:ProgressBar({ Title = "Compact Progress", Value = 25, Max = 50 })
	local compactParagraph = compactSection:Paragraph({ Title = "Compact Note" })
	local compactDivider = compactSection:Divider()
	local compactSpace = compactSection:Space({ Size = 4 })

	local handles = {
		button,
		toggle,
		slider,
		single,
		multi,
		input,
		keybind,
		colorPicker,
		progress,
		paragraph,
		divider,
		space,
		compactToggle,
		compactSlider,
		compactDropdown,
		compactButton,
		compactProgress,
		compactParagraph,
		compactDivider,
		compactSpace,
	}
	for index = 1, #handles do
		local handle = handles[index]
		assert(type(handle) == "table", "component handle missing at index " .. tostring(index))
		assert(handle.Instance ~= nil, "component Instance missing at index " .. tostring(index))
		assert(type(handle.Destroy) == "function", "component Destroy missing at index " .. tostring(index))
	end

	-- Section collapse/expand.
	assert(section:IsOpen() == true, "section should start open")
	section:SetOpen(false)
	assert(section:IsOpen() == false and section.Body.Visible == false, "section should collapse")
	section:SetOpen(true)
	assert(section:IsOpen() == true and section.Body.Visible == true, "section should expand")

	-- Toggle: Set/Get, flag visibility, OnChanged, no callback on Set, equal write silence.
	assert(toggle.Get() == false, "toggle default should be false")
	local toggleChanges = 0
	local toggleConn = toggle.OnChanged(function()
		toggleChanges += 1
	end)
	toggle.Set(true)
	assert(toggle.Get() == true, "toggle Set/Get roundtrip failed")
	assert(window:GetFlag("smoke_enabled") == true, "toggle flag not visible via GetFlag")
	assert(toggleChanges == 1, "toggle OnChanged should fire once")
	assert(toggleCallbackHits == 0, "programmatic Set must not invoke Toggle Callback")
	toggle.Set(true)
	assert(toggleChanges == 1, "equal toggle write must not notify")
	window:SetFlag("smoke_enabled", false)
	assert(toggle.Get() == false, "Window:SetFlag should update toggle state")
	assert(toggleChanges == 2, "Window:SetFlag should notify toggle listeners")
	toggleConn.Disconnect()
	toggle:Set(true)
	assert(toggle:Get() == true, "toggle:Set colon form failed")
	assert(window:GetFlag("smoke_missing") == nil, "unknown flag should read nil")

	-- Slider: snap and clamp.
	assert(slider.Get() == 50, "slider default should be 50")
	local sliderChanges = 0
	local sliderConn = slider.OnChanged(function()
		sliderChanges += 1
	end)
	slider.Set(75)
	assert(slider.Get() == 75, "slider Set/Get roundtrip failed")
	assert(window:GetFlag("smoke_volume") == 75, "slider flag mismatch")
	slider.Set(73)
	assert(slider.Get() == 75, "slider should snap to step 5")
	slider.Set(999)
	assert(slider.Get() == 100, "slider should clamp to max")
	assert(window:GetFlag("smoke_volume") == 100, "slider flag should track clamped value")
	assert(sliderChanges == 2, "slider OnChanged count mismatch")
	sliderConn.Disconnect()
	slider:Set(25)
	assert(slider:Get() == 25, "slider:Set colon form failed")

	-- Dropdown single and multi.
	assert(single.Get() == "Alpha", "single dropdown default mismatch")
	single.Set("Beta")
	assert(single.Get() == "Beta", "single dropdown Set/Get roundtrip failed")
	assert(window:GetFlag("smoke_mode") == "Beta", "single dropdown flag mismatch")
	assert(sameList(multi.Get(), { "One" }), "multi dropdown default mismatch")
	multi.Set({ "Three", "One" })
	assert(sameList(multi.Get(), { "One", "Three" }), "multi dropdown Set/Get roundtrip failed")
	assert(sameList(window:GetFlag("smoke_multi"), { "One", "Three" }), "multi dropdown flag mismatch")

	-- Input.
	assert(input.Get() == "hello", "input default mismatch")
	local inputChanges = 0
	local inputConn = input.OnChanged(function()
		inputChanges += 1
	end)
	input.Set("world")
	assert(input.Get() == "world", "input Set/Get roundtrip failed")
	assert(window:GetFlag("smoke_name") == "world", "input flag mismatch")
	assert(inputChanges == 1, "input OnChanged count mismatch")
	inputConn.Disconnect()

	-- Keybind.
	assert(keybind.Get() == "F1", "keybind default mismatch")
	local keyChanges = 0
	local keyConn = keybind.OnChanged(function()
		keyChanges += 1
	end)
	keybind.Set("F2")
	assert(keybind.Get() == "F2", "keybind Set/Get roundtrip failed")
	assert(window:GetFlag("smoke_key") == "F2", "keybind flag mismatch")
	keybind.Set(nil)
	assert(keybind.Get() == nil, "keybind clear should read nil")
	assert(window:GetFlag("smoke_key") == nil, "keybind clear should update flag")
	keybind.Set("F4")
	assert(keybind.Get() == "F4", "keybind second Set failed")
	assert(keyChanges == 3, "keybind OnChanged count mismatch")
	keyConn.Disconnect()

	-- ColorPicker.
	local defaultColor = colorPicker.Get()
	assert(typeof(defaultColor) == "Color3", "color picker Get should return Color3")
	local newColor = Color3.fromRGB(10, 20, 30)
	local colorChanges = 0
	local colorConn = colorPicker.OnChanged(function()
		colorChanges += 1
	end)
	colorPicker.Set(newColor)
	assert(sameColor(colorPicker.Get(), newColor), "color picker Set/Get roundtrip failed")
	assert(sameColor(window:GetFlag("smoke_color"), newColor), "color picker flag mismatch")
	assert(colorChanges == 1, "color picker OnChanged should fire once")
	colorPicker.Set(newColor)
	assert(colorChanges == 1, "equal Color3 write must not notify")
	colorConn.Disconnect()

	-- ProgressBar.
	assert(progress.Get() == 40, "progress default mismatch")
	progress.Set(80)
	assert(progress.Get() == 80, "progress Set/Get failed")
	progress.Set(500)
	assert(progress.Get() == 100, "progress should clamp to max")
	progress.SetMax(200)
	assert(progress.Get() == 100, "progress should survive SetMax")
	progress.Set(150)
	assert(progress.Get() == 150, "progress should accept values up to new max")

	-- Compact section components.
	compactToggle.Set(true)
	assert(compactToggle.Get() == true and window:GetFlag("smoke_compact_toggle") == true, "compact toggle failed")
	compactSlider.Set(7)
	assert(compactSlider.Get() == 7 and window:GetFlag("smoke_compact_slider") == 7, "compact slider failed")
	compactDropdown.Set("Blue")
	assert(compactDropdown.Get() == "Blue" and window:GetFlag("smoke_compact_mode") == "Blue", "compact dropdown failed")

	-- Open / Close / IsOpen and lifecycle signals.
	assert(window:IsOpen() == false, "window should start closed")
	local openCount = 0
	local closeCount = 0
	local destroyCount = 0
	window:OnOpen(function()
		openCount += 1
	end)
	window:OnClose(function()
		closeCount += 1
	end)
	window:OnDestroy(function()
		destroyCount += 1
	end)
	window:Open()
	assert(window:IsOpen() == true and window.Root.Visible == true, "window Open failed")
	assert(openCount == 1, "OnOpen should fire once")
	window:Open()
	assert(openCount == 1, "double Open should be ignored")
	window:Close()
	assert(window:IsOpen() == false, "window Close failed")
	assert(closeCount == 1, "OnClose should fire once")
	window:Close()
	assert(closeCount == 1, "double Close should be ignored")
	window:Open()
	assert(window:IsOpen() == true and window.Root.Visible == true, "window reopen failed")
	assert(openCount == 2, "OnOpen should fire on reopen")
	task.wait(0.05)

	-- Tab selection.
	window:SelectTab(2)
	assert(window.SelectedTab == tab2, "SelectTab(2) failed")
	assert(tab2.Scroller.Visible == true and tab1.Scroller.Visible == false, "tab scroller visibility mismatch")
	assert(tab2:Select() == tab2, "Tab:Select should return the active tab")
	window:SelectTab(1)
	assert(window.SelectedTab == tab1, "SelectTab(1) failed")
	assert(tab1.Scroller.Visible == true and tab2.Scroller.Visible == false, "tab scroller visibility mismatch")
	task.wait(0.05)

	-- Folder = nil windows keep profiles in memory only, so Save/Load are inert.
	assert(window:SaveConfig("smoke") == false, "Folder=nil window should not save profiles")
	assert(window:LoadConfig("smoke") == false, "Folder=nil window should not load profiles")
	assert(#window:ListConfigs() == 0, "Folder=nil window should list no profiles")
	assert(window:DeleteConfig("smoke") == false, "Folder=nil window should not delete profiles")

	-- Profile persistence needs a Folder; use a short-lived auxiliary window.
	local persistWindow = Frequency:CreateWindow({
		Title = "Frequency Smoke Config",
		Icon = "smoke_icon",
		Folder = PERSIST_FOLDER,
		OpenButton = false,
		ToggleKey = false,
		LowPower = true,
	})
	assert(#Frequency.windows == 2 and Frequency.windows[2] == persistWindow, "aux window should be tracked")
	local persistTitlebar = persistWindow.Panel:FindFirstChild("Titlebar")
	local persistLogo = persistTitlebar ~= nil and persistTitlebar:FindFirstChild("Logo") or nil
	assert(persistLogo ~= nil and persistLogo.ClassName == "ImageLabel", "RegisterIcons should resolve custom icon")
	local persistTab = persistWindow:Tab({ Title = "Config" })
	local persistSection = persistTab:Section({ Title = "Profiles" })
	local persistToggle = persistSection:Toggle({ Title = "Persist Toggle", Flag = "smoke_cfg_toggle", Default = false })
	local persistSlider = persistSection:Slider({ Title = "Persist Slider", Flag = "smoke_cfg_slider", Min = 0, Max = 10, Step = 1, Default = 2 })
	assert(persistToggle ~= nil and persistSlider ~= nil, "aux window elements failed")
	persistToggle.Set(true)
	persistSlider.Set(7)
	assert(persistWindow:SaveConfig("smoke_profile") == true, "SaveConfig with Folder should succeed")
	persistToggle.Set(false)
	persistSlider.Set(3)
	assert(persistToggle.Get() == false and persistSlider.Get() == 3, "aux values should change before load")
	assert(persistWindow:LoadConfig("smoke_profile") == true, "LoadConfig should restore the profile")
	assert(persistToggle.Get() == true, "LoadConfig should restore toggle")
	assert(persistSlider.Get() == 7, "LoadConfig should restore slider")
	assert(persistWindow:GetFlag("smoke_cfg_toggle") == true, "LoadConfig should restore toggle flag")
	assert(persistWindow:GetFlag("smoke_cfg_slider") == 7, "LoadConfig should restore slider flag")
	assert(containsValue(persistWindow:ListConfigs(), "smoke_profile"), "ListConfigs should include saved profile")
	assert(persistWindow:DeleteConfig("smoke_profile") == true, "DeleteConfig should remove saved profile")
	assert(not containsValue(persistWindow:ListConfigs(), "smoke_profile"), "ListConfigs should drop deleted profile")
	assert(persistWindow:DeleteConfig("smoke_profile") == false, "deleting a missing profile should return false")
	assert(persistWindow:LoadConfig("smoke_profile") == false, "loading a missing profile should return false")
	persistWindow:Destroy()
	assert(#Frequency.windows == 1 and Frequency.windows[1] == window, "aux window destroy should untrack it")
	local delfile = getExecutorFunction("delfile")
	if delfile ~= nil then
		pcall(delfile, PERSIST_PATH)
	end

	-- Button interaction.
	assert(buttonHits == 0, "button callback ran before activation")
	local buttonOverlay = button.Instance:FindFirstChild("Overlay")
	assert(buttonOverlay ~= nil, "button overlay missing")
	assert(activateButton(buttonOverlay), "could not activate button in live client")
	assert(buttonHits == 1, "button callback should run once on activation")

	-- Open a dropdown popover and leave it open.
	local dropdownButton = findControlButton(single, "DropdownButton")
	assert(dropdownButton ~= nil, "dropdown button not found")
	assert(window.Overlay:IsOpen() == false, "overlay should start closed")
	assert(activateButton(dropdownButton), "could not activate dropdown button")
	assert(window.Overlay:IsOpen() == true, "dropdown popover did not open")
	assert(window.OverlayFrame:FindFirstChild("PopoverScrim") ~= nil, "popover scrim missing")
	assert(window.OverlayFrame:FindFirstChild("DropdownPopover") ~= nil, "dropdown popover content missing")
	single.Set("Gamma")
	assert(single.Get() == "Gamma", "dropdown Set while popover open failed")
	local dropdownLabel = dropdownButton:FindFirstChild("Label")
	assert(dropdownLabel ~= nil and dropdownLabel.Text == "Gamma", "dropdown label did not refresh")
	window:SelectTab(2)
	assert(window.Overlay:IsOpen() == false, "tab switch should close the dropdown popover")
	assert(window.OverlayFrame:FindFirstChild("DropdownPopover") == nil, "tab switch should clean popover content")
	window:SelectTab(1)
	task.wait(0.05)
	assert(activateButton(dropdownButton), "could not reopen dropdown button")
	assert(window.Overlay:IsOpen() == true, "reopened dropdown popover did not open")

	-- Start keybind capture and keep it active alongside the popover.
	local keybindButton = findControlButton(keybind, "Keybind")
	assert(keybindButton ~= nil, "keybind button not found")
	assert(window.CapturingKey == false, "window should not capture keys initially")
	local captureActivated = activateButton(keybindButton)
	if not captureActivated or not window.CapturingKey then
		if not window.Overlay:IsOpen() then
			assert(activateButton(keybindButton), "could not start keybind capture")
		end
	end
	if not window.CapturingKey then
		window.Overlay:Close()
		assert(activateButton(keybindButton), "could not start keybind capture after closing popover")
	end
	assert(window.CapturingKey == true, "keybind capture did not start")
	assert(string.find(keybindButton.Text, "Press a key", 1, true) ~= nil, "keybind button did not show capture prompt")
	if not window.Overlay:IsOpen() then
		assert(activateButton(dropdownButton), "could not reopen dropdown popover while capturing")
	end
	assert(window.Overlay:IsOpen() == true, "dropdown popover should be open before destroy")
	assert(window.CapturingKey == true, "keybind capture should be active before destroy")

	-- Show a toast and a dialog on the global layer.
	local toast = Frequency:Notify({
		Title = "Smoke",
		Content = "Toast live",
		Icon = "check",
		Type = "Success",
		Duration = 0,
	})
	assert(type(toast) == "table" and toast.Instance ~= nil, "Notify did not return a toast handle")
	assert(type(toast.Dismiss) == "function", "toast handle missing Dismiss")
	local dialogClicks = 0
	local dialog = Frequency:Dialog({
		Title = "Smoke Dialog",
		Content = "Dialog live",
		Icon = "info",
		Buttons = {
			{ Title = "Cancel", Variant = "Ghost" },
			{
				Title = "Confirm",
				Variant = "Accent",
				Callback = function()
					dialogClicks += 1
				end,
			},
		},
	})
	assert(type(dialog) == "table" and dialog.Instance ~= nil, "Dialog did not return a dialog handle")
	assert(type(dialog.Close) == "function", "dialog handle missing Close")
	assert(dialogClicks == 0, "dialog callback should not run on show")
	smokeState.toast = toast
	smokeState.dialog = dialog

	-- Keybind listener was connected before the dialog: Escape cancels capture without closing the dialog.
	assert(keybind.Get() == "F4", "keybind value before escape test should be F4")
	assert(pressKey(Enum.KeyCode.Escape), "could not press Escape for capture test")
	assert(window.CapturingKey == false, "Escape should cancel keybind capture")
	assert(keybind.Get() == "F4", "Escape cancel must not change keybind value")
	assert(keybindButton.Text == "F4", "keybind button should restore current value after Escape")
	assert(dialog.Instance.Parent ~= nil, "Escape that cancels capture must not close an open dialog")
	assert(window.Overlay:IsOpen() == true, "Escape that cancels capture must not close the popover")
	local restarted = activateButton(keybindButton)
	if not restarted or not window.CapturingKey then
		window.Overlay:Close()
		assert(activateButton(keybindButton), "could not restart keybind capture before destroy")
	end
	assert(window.CapturingKey == true, "keybind capture should be active before destroy")
	assert(string.find(keybindButton.Text, "Press a key", 1, true) ~= nil, "keybind button should show capture prompt again")

	-- Destroy mid-flight: popover, keybind capture, toast and dialog are all live.
	window:Destroy()
	assert(destroyCount == 1, "window OnDestroy should fire once")
	assert(window.CapturingKey == false, "window destroy should stop keybind capture")
	assert(window.Overlay:IsOpen() == false, "window destroy should close popover")
	assert(#Frequency.windows == 0, "window destroy should remove it from Frequency.windows")
	assert(window.Instance.Parent == nil, "window ScreenGui should be removed")

	-- Capture lifecycle scenarios on separate windows.
	local aChanges = 0
	local captureA = Frequency:CreateWindow({ Title = "Capture A", OpenButton = false, ToggleKey = false, LowPower = true })
	captureA:Open()
	local aTab1 = captureA:Tab({ Title = "One", Icon = "house" })
	local aTab2 = captureA:Tab({ Title = "Two", Icon = "settings" })
	local aSection1 = aTab1:Section({ Title = "Main", Opened = true })
	local aSection2 = aTab1:Section({ Title = "Other", Opened = true })
	aTab2:Section({ Title = "Second tab", Opened = true })
	local aKeybind = aSection1:Keybind({
		Title = "Capture A",
		Default = "F1",
		Flag = "smoke_capture_a",
		Callback = function()
			aChanges += 1
		end,
	})
	local aKeybind2 = aSection2:Keybind({
		Title = "Capture A2",
		Default = "F2",
		Flag = "smoke_capture_a2",
		Callback = function()
			aChanges += 1
		end,
	})
	local aButton = findControlButton(aKeybind, "Keybind")
	local aButton2 = findControlButton(aKeybind2, "Keybind")
	assert(aButton ~= nil and aButton2 ~= nil, "capture test keybind buttons not found")

	-- Layer listener already exists: Escape cancels capture first and is consumed, keeping the dialog open.
	local escapeDialog = Frequency:Dialog({ Title = "Escape Capture", Content = "Layer first" })
	assert(type(escapeDialog) == "table" and escapeDialog.Instance ~= nil, "escape dialog did not show")
	assert(activateButton(aButton), "could not start capture A")
	assert(captureA.CapturingKey == true, "capture A did not mark CapturingKey")
	assert(pressKey(Enum.KeyCode.Escape), "could not press Escape with dialog open")
	assert(captureA.CapturingKey == false, "Escape should cancel capture A")
	assert(aKeybind.Get() == "F1" and aChanges == 0, "Escape cancel must not change value or call Callback")
	assert(aButton.Text == "F1", "keybind button should restore F1 after Escape")
	assert(escapeDialog.Instance.Parent ~= nil, "Escape cancel must not close the dialog")
	assert(pressKey(Enum.KeyCode.Escape), "could not press second Escape")
	assert(escapeDialog.Instance.Parent == nil, "Escape should close the dialog after capture is gone")

	-- Confirm key and Backspace still commit normally.
	assert(activateButton(aButton) and captureA.CapturingKey == true, "could not restart capture A for confirm")
	assert(pressKey(Enum.KeyCode.K), "could not press K")
	assert(captureA.CapturingKey == false and aKeybind.Get() == "K" and aChanges == 1, "confirm key should commit and call Callback once")
	assert(aButton.Text == "K", "confirm key should update button text")
	assert(activateButton(aButton) and captureA.CapturingKey == true, "could not start capture A for clear")
	assert(pressKey(Enum.KeyCode.Backspace), "could not press Backspace")
	assert(captureA.CapturingKey == false and aKeybind.Get() == nil and aChanges == 2, "Backspace should clear keybind value")
	assert(aButton.Text == "None", "cleared keybind should display None")

	-- Same-window transfer: a second Keybind takes over the single capture.
	assert(activateButton(aButton) and captureA.CapturingKey == true, "could not start capture A for transfer")
	assert(activateButton(aButton2), "could not click second keybind")
	assert(aChanges == 2 and aKeybind.Get() == nil, "transfer must not commit or call Callback on previous keybind")
	assert(aButton.Text == "None", "previous keybind should restore its value on transfer")
	assert(captureA.CapturingKey == true, "window should still capture after same-window transfer")
	assert(aKeybind2.Get() == "F2", "second keybind value should stay unchanged before key")
	assert(string.find(aButton2.Text, "Press a key", 1, true) ~= nil, "second keybind should show capture prompt")
	assert(pressKey(Enum.KeyCode.J), "could not press J")
	assert(aKeybind2.Get() == "J" and aChanges == 3 and captureA.CapturingKey == false, "second keybind should own the next key")
	assert(aKeybind.Get() == nil and aButton.Text == "None", "first keybind must remain untouched")

	-- Window:Close cancels active capture without committing.
	assert(activateButton(aButton) and captureA.CapturingKey == true, "could not start capture for close test")
	captureA:Close()
	assert(captureA:IsOpen() == false, "capture A should be closed")
	assert(captureA.CapturingKey == false, "Window:Close should cancel keybind capture")
	assert(aKeybind.Get() == nil and aChanges == 3 and aButton.Text == "None", "Window:Close cancel must not change value or call Callback")
	captureA:Open()

	-- Tab switch cancels active capture in that window.
	assert(activateButton(aButton) and captureA.CapturingKey == true, "could not start capture for tab switch")
	assert(captureA:SelectTab(aTab2) == aTab2, "SelectTab should return target tab")
	assert(captureA.CapturingKey == false, "SelectTab should cancel keybind capture")
	assert(aKeybind.Get() == nil and aChanges == 3 and aButton.Text == "None", "SelectTab cancel must not commit")
	assert(captureA:SelectTab(aTab1) == aTab1, "SelectTab back should return first tab")

	-- Collapsing another section must not cancel capture; collapsing the owning section must.
	assert(activateButton(aButton) and captureA.CapturingKey == true, "could not start capture for section test")
	aSection2:SetOpen(false)
	assert(captureA.CapturingKey == true, "collapsing another section must not cancel capture")
	assert(string.find(aButton.Text, "Press a key", 1, true) ~= nil, "capture prompt should remain after unrelated collapse")
	assert(aKeybind.Get() == nil and aChanges == 3, "unrelated collapse must not commit")
	aSection1:SetOpen(false)
	assert(captureA.CapturingKey == false, "collapsing owning section should cancel capture")
	assert(aKeybind.Get() == nil and aChanges == 3 and aButton.Text == "None", "section collapse cancel must not commit")
	aSection1:SetOpen(true)
	aSection2:SetOpen(true)

	-- Destroying the keybind cancels its own capture.
	assert(activateButton(aButton) and captureA.CapturingKey == true, "could not start capture for destroy keybind")
	aKeybind:Destroy()
	assert(captureA.CapturingKey == false, "keybind Destroy should cancel capture")
	assert(aChanges == 3, "keybind Destroy must not call Callback")

	-- Destroying the window cancels capture owned by it without committing.
	assert(activateButton(aButton2) and captureA.CapturingKey == true, "could not start capture A2 for window destroy")
	captureA:Destroy()
	assert(captureA.CapturingKey == false, "window Destroy should cancel capture")
	assert(aKeybind2.Get() == "J" and aChanges == 3, "window Destroy cancel must not commit")
	assert(#Frequency.windows == 0, "captureA destroy should leave no windows")

	-- Two windows: a new capture takes global ownership; unrelated window actions do not cancel it.
	local bChanges = 0
	local winB = Frequency:CreateWindow({ Title = "Capture B", OpenButton = false, ToggleKey = false, LowPower = true })
	winB:Open()
	local bTab1 = winB:Tab({ Title = "One", Icon = "house" })
	local bTab2 = winB:Tab({ Title = "Two", Icon = "settings" })
	local bSection = bTab1:Section({ Title = "Main", Opened = true })
	local bKeybind = bSection:Keybind({
		Title = "Capture B",
		Default = "F3",
		Flag = "smoke_capture_b",
		Callback = function()
			bChanges += 1
		end,
	})
	local bButton = findControlButton(bKeybind, "Keybind")
	assert(bButton ~= nil, "capture B keybind button not found")
	local cChanges = 0
	local winC = Frequency:CreateWindow({ Title = "Capture C", OpenButton = false, ToggleKey = false, LowPower = true })
	winC:Open()
	local cTab = winC:Tab({ Title = "One", Icon = "house" })
	local cSection = cTab:Section({ Title = "Main", Opened = true })
	local cKeybind = cSection:Keybind({
		Title = "Capture C",
		Default = "F4",
		Flag = "smoke_capture_c",
		Callback = function()
			cChanges += 1
		end,
	})
	local cButton = findControlButton(cKeybind, "Keybind")
	assert(cButton ~= nil, "capture C keybind button not found")
	assert(activateButton(bButton) and winB.CapturingKey == true and winC.CapturingKey == false, "capture B did not start")
	assert(activateButton(cButton) and winC.CapturingKey == true, "capture C did not start")
	assert(winB.CapturingKey == false, "transferring capture should clear previous window flag")
	assert(bButton.Text == "F3" and bKeybind.Get() == "F3", "transfer should restore previous keybind display and keep value")
	assert(bChanges == 0, "transfer must not call previous Callback")
	assert(string.find(cButton.Text, "Press a key", 1, true) ~= nil and cKeybind.Get() == "F4", "new owner should be capturing with value intact")
	assert(pressKey(Enum.KeyCode.H), "could not press H")
	assert(cKeybind.Get() == "H" and cChanges == 1 and winC.CapturingKey == false, "new owner should commit the key")
	assert(bKeybind.Get() == "F3" and bChanges == 0, "old owner must not receive the committed key")

	assert(activateButton(cButton) and winC.CapturingKey == true, "could not restart capture C")
	assert(winB:SelectTab(bTab2) == bTab2, "winB SelectTab should succeed")
	assert(winC.CapturingKey == true, "another window's tab switch must not cancel capture C")
	assert(string.find(cButton.Text, "Press a key", 1, true) ~= nil, "capture C prompt should remain after winB tab switch")
	bSection:SetOpen(false)
	assert(winC.CapturingKey == true, "another window's section collapse must not cancel capture C")
	winB:Close()
	assert(winC.CapturingKey == true, "another window's close must not cancel capture C")
	winB:Destroy()
	assert(winC.CapturingKey == true and string.find(cButton.Text, "Press a key", 1, true) ~= nil, "winB destroy must not cancel capture C")
	assert(pressKey(Enum.KeyCode.L), "could not press L")
	assert(cKeybind.Get() == "L" and cChanges == 2 and winC.CapturingKey == false, "capture C should still own the next key")
	winC:Destroy()
	assert(winC.CapturingKey == false, "winC destroy should clear window flag")
	assert(cKeybind.Get() == "L" and cChanges == 2, "winC destroy must not commit or call Callback")
	assert(#Frequency.windows == 0, "all capture test windows should be destroyed")

	-- ToggleKey is suppressed globally while a capture is active and for the event that ends it.
	local tgHitsA = 0
	local tgA = Frequency:CreateWindow({ Title = "Toggle A", OpenButton = false, ToggleKey = "RightShift", LowPower = true })
	tgA:Open()
	local tgATab1 = tgA:Tab({ Title = "One", Icon = "house" })
	local tgATab2 = tgA:Tab({ Title = "Two", Icon = "settings" })
	local tgASection = tgATab1:Section({ Title = "Main", Opened = true })
	local tgAKeybind = tgASection:Keybind({
		Title = "Toggle Capture A",
		Default = "F1",
		Flag = "smoke_toggle_a",
		Callback = function()
			tgHitsA += 1
		end,
	})
	local tgAButton = findControlButton(tgAKeybind, "Keybind")
	assert(tgAButton ~= nil, "toggle test keybind button not found")
	local tgB = Frequency:CreateWindow({ Title = "Toggle B", OpenButton = false, ToggleKey = "RightShift", LowPower = true })
	tgB:Open()
	local tgBTab = tgB:Tab({ Title = "One", Icon = "house" })
	local tgBSection = tgBTab:Section({ Title = "Main", Opened = true })
	tgBSection:Keybind({ Title = "Toggle Capture B", Default = "F2", Flag = "smoke_toggle_b" })
	assert(tgA:IsOpen() == true and tgB:IsOpen() == true, "toggle test windows should start open")

	-- Two windows with RightShift: capture in A, press RightShift; A captures it and neither window toggles.
	assert(activateButton(tgAButton) and tgA.CapturingKey == true, "could not start toggle capture in A")
	assert(pressKey(Enum.KeyCode.RightShift), "could not press RightShift for toggle scenario A")
	assert(tgA.CapturingKey == false, "RightShift should end capture A")
	assert(tgAKeybind.Get() == "RightShift" and tgHitsA == 1, "A should capture RightShift")
	assert(tgA:IsOpen() == true, "ending key must not toggle window A")
	assert(tgB:IsOpen() == true, "active capture in A must not toggle window B")

	-- After the ending event, the next RightShift toggles normally.
	tgB:SetToggleKey(false)
	assert(pressKey(Enum.KeyCode.RightShift), "could not press RightShift after capture ended")
	assert(tgA:IsOpen() == false, "ToggleKey should close A after capture ended")
	assert(pressKey(Enum.KeyCode.RightShift), "could not press RightShift to reopen A")
	assert(tgA:IsOpen() == true, "ToggleKey should reopen A")
	assert(tgB:IsOpen() == true, "disabled toggle B should stay open")

	-- Window created after capture started must not toggle on the ending RightShift.
	assert(activateButton(tgAButton) and tgA.CapturingKey == true, "could not start capture A for late window")
	local tgLate = Frequency:CreateWindow({ Title = "Toggle Late", OpenButton = false, ToggleKey = "RightShift", LowPower = true })
	tgLate:Open()
	assert(pressKey(Enum.KeyCode.RightShift), "could not press RightShift for late window scenario")
	assert(tgA.CapturingKey == false and tgLate.CapturingKey == false, "late window scenario should end capture")
	assert(tgA:IsOpen() == true and tgLate:IsOpen() == true, "late window must not toggle on ending RightShift")

	-- A different ToggleKey pressed during capture is captured by A and does not toggle B.
	tgLate:SetToggleKey("F6")
	assert(activateButton(tgAButton) and tgA.CapturingKey == true, "could not start capture A for F6 scenario")
	local tgCLate = Frequency:CreateWindow({ Title = "Toggle C Late", OpenButton = false, ToggleKey = "F6", LowPower = true })
	tgCLate:Open()
	assert(pressKey(Enum.KeyCode.F6), "could not press F6 during capture A")
	assert(tgA.CapturingKey == false and tgAKeybind.Get() == "F6" and tgHitsA == 2, "A should capture F6")
	assert(tgA:IsOpen() == true and tgLate:IsOpen() == true and tgCLate:IsOpen() == true, "F6 must not toggle any window during capture")
	tgLate:SetToggleKey(false)
	tgCLate:SetToggleKey(false)

	-- Backspace ending capture must not toggle a window whose ToggleKey is Backspace; the next Backspace does.
	assert(activateButton(tgAButton) and tgA.CapturingKey == true, "could not start capture A for Backspace scenario")
	local tgBack = Frequency:CreateWindow({ Title = "Toggle Back", OpenButton = false, ToggleKey = "Backspace", LowPower = true })
	tgBack:Open()
	local tgHitsBeforeBackspace = tgHitsA
	assert(pressKey(Enum.KeyCode.Backspace), "could not press Backspace ending capture")
	assert(tgA.CapturingKey == false and tgAKeybind.Get() == nil, "Backspace should clear keybind value")
	assert(tgHitsA == tgHitsBeforeBackspace + 1, "Backspace clearing should call Callback")
	assert(tgBack:IsOpen() == true and tgA:IsOpen() == true, "Backspace ending capture must not toggle windows")
	assert(pressKey(Enum.KeyCode.Backspace), "could not press Backspace after capture ended")
	assert(tgBack:IsOpen() == false, "next Backspace should toggle its window")

	-- After Close cancels capture, the next ToggleKey press opens the window.
	assert(tgA:IsOpen() == true, "toggle A should still be open before Close test")
	local tgHitsBeforeClose = tgHitsA
	assert(activateButton(tgAButton) and tgA.CapturingKey == true, "could not start capture A for Close cancel")
	tgA:Close()
	assert(tgA.CapturingKey == false, "Close should cancel capture")
	assert(tgAKeybind.Get() == nil and tgHitsA == tgHitsBeforeClose, "Close cancel must not commit")
	assert(pressKey(Enum.KeyCode.RightShift), "could not press RightShift after Close cancel")
	assert(tgA:IsOpen() == true, "ToggleKey should open A after Close cancel")

	-- After SelectTab cancels capture, the next ToggleKey press toggles the window.
	local tgHitsBeforeTab = tgHitsA
	assert(activateButton(tgAButton) and tgA.CapturingKey == true, "could not start capture A for SelectTab cancel")
	assert(tgA:SelectTab(tgATab2) == tgATab2, "toggle test SelectTab should succeed")
	assert(tgA.CapturingKey == false, "SelectTab should cancel capture")
	assert(tgAKeybind.Get() == nil and tgHitsA == tgHitsBeforeTab, "SelectTab cancel must not commit")
	assert(pressKey(Enum.KeyCode.RightShift), "could not press RightShift after SelectTab cancel")
	assert(tgA:IsOpen() == false, "ToggleKey should close A after SelectTab cancel")
	assert(pressKey(Enum.KeyCode.RightShift), "could not reopen A after SelectTab cancel")
	assert(tgA:IsOpen() == true, "ToggleKey should reopen A after SelectTab cancel")
	tgA:SelectTab(tgATab1)

	-- After section collapse cancels capture, the next ToggleKey press toggles the window.
	local tgHitsBeforeSection = tgHitsA
	assert(activateButton(tgAButton) and tgA.CapturingKey == true, "could not start capture A for section cancel")
	tgASection:SetOpen(false)
	assert(tgA.CapturingKey == false, "section collapse should cancel capture")
	assert(tgAKeybind.Get() == nil and tgHitsA == tgHitsBeforeSection, "section cancel must not commit")
	assert(pressKey(Enum.KeyCode.RightShift), "could not press RightShift after section cancel")
	assert(tgA:IsOpen() == false, "ToggleKey should close A after section cancel")
	tgA:Open()
	tgASection:SetOpen(true)

	tgBack:Destroy()
	tgCLate:Destroy()
	tgLate:Destroy()
	tgB:Destroy()
	tgA:Destroy()
	assert(#Frequency.windows == 0, "all toggle test windows should be destroyed")

	local function runFocusTests()
		-- Keyboard focus (PC) core.
		local userInputService = game:GetService("UserInputService")
		-- Close the main scenario dialog so Layer.hasDialog() does not suppress focus tests.
		if smokeState.dialog ~= nil then
			smokeState.dialog:Close()
		end
		local focusWin = Frequency:CreateWindow({
			Title = "Focus Smoke",
			OpenButton = false,
			ToggleKey = false,
			LowPower = true,
		})
		focusWin:Open()
		assert(focusWin:IsOpen() == true, "focus window should open")

		local tabOne = focusWin:Tab({ Title = "Focus One", Icon = "home" })
		local tabTwo = focusWin:Tab({ Title = "Focus Two", Icon = "settings" })
		local openSection = tabOne:Section({ Title = "Open Section", Opened = true, Columns = 1 })
		local buttonHits = 0
		local focusButton = openSection:Button({
			Title = "Focus Button",
			Callback = function()
				buttonHits += 1
			end,
		})
		local toggleHits = 0
		local focusToggle = openSection:Toggle({
			Title = "Focus Toggle",
			Default = false,
			Callback = function()
				toggleHits += 1
			end,
		})
		local sliderHits = 0
		local focusSlider = openSection:Slider({
			Title = "Focus Slider",
			Desc = "Keyboard slider",
			Min = 0,
			Max = 100,
			Step = 5,
			Default = 50,
			Flag = "smoke_focus_slider",
			Suffix = "%",
			Callback = function()
				sliderHits += 1
			end,
		})
		local sliderChanges = 0
		focusSlider.OnChanged(function()
			sliderChanges += 1
		end)
		local focusDropdown = openSection:Dropdown({
			Title = "Focus Dropdown",
			Values = { "Alpha", "Beta" },
			Default = "Alpha",
		})
		local focusColor = openSection:ColorPicker({
			Title = "Focus Color",
			Default = Color3.fromRGB(120, 120, 120),
		})
		local focusKeybind = openSection:Keybind({
			Title = "Focus Keybind",
			Default = "F1",
		})
		local closedSection = tabOne:Section({ Title = "Closed Section", Opened = false, Columns = 1 })
		local closedButton = closedSection:Button({ Title = "Hidden Button", Callback = function() end })
		local tabTwoSection = tabTwo:Section({ Title = "Tab Two Section", Opened = true, Columns = 1 })
		local tabTwoButton = tabTwoSection:Button({ Title = "Tab Two Button", Callback = function() end })

		local function focusItemFor(visual)
			for _, item in ipairs(focusWin._fItems) do
				if item.v == visual then
					return item
				end
			end
			return nil
		end

		local tabOneItem = focusItemFor(tabOne.Button)
		local tabTwoItem = focusItemFor(tabTwo.Button)
		local openHeaderItem = focusItemFor(openSection.Header)
		local focusButtonItem = focusItemFor(focusButton.Instance)
		local focusToggleItem = focusItemFor(focusToggle.Instance)
		local focusSliderItem = focusItemFor(focusSlider.Instance)
		local focusKeybindItem = focusItemFor(focusKeybind.Instance)
		local closedHeaderItem = focusItemFor(closedSection.Header)
		local closedButtonItem = focusItemFor(closedButton.Instance)
		local tabTwoHeaderItem = focusItemFor(tabTwoSection.Header)
		local tabTwoButtonItem = focusItemFor(tabTwoButton.Instance)

		local function findSliderVisual(handle)
			local control = handle.Instance:FindFirstChild("Control")
			local sliderControl = control ~= nil and control:FindFirstChild("SliderControl") or nil
			local hitArea = sliderControl ~= nil and sliderControl:FindFirstChild("HitArea") or nil
			local track = hitArea ~= nil and hitArea:FindFirstChild("Track") or nil
			local fill = track ~= nil and track:FindFirstChild("Fill") or nil
			local knob = hitArea ~= nil and hitArea:FindFirstChild("Knob") or nil
			local label = sliderControl ~= nil and sliderControl:FindFirstChild("Value") or nil
			return fill, knob, label
		end

		local function assertSliderSynced(handle, value, minValue, maxValue, expectedText, context)
			local fill, knob, label = findSliderVisual(handle)
			assert(fill ~= nil and knob ~= nil and label ~= nil, context .. ": slider visuals missing")
			local ratio = 0
			if maxValue > minValue then
				ratio = (value - minValue) / (maxValue - minValue)
			end
			local width = ratio * 140
			assert(math.abs(fill.Size.X.Offset - width) < 0.001, context .. ": fill width not synced")
			assert(math.abs(knob.Position.X.Offset - (width - 7)) < 0.001, context .. ": knob position not synced")
			assert(knob.Position.Y.Offset == 7, context .. ": knob height not synced")
			assert(label.Text == expectedText, context .. ": value label not synced")
		end

		local function expectSliderValue(expected, hits, changes, context)
			assert(focusSlider.Get() == expected, context .. ": value mismatch")
			assert(focusWin:GetFlag("smoke_focus_slider") == expected, context .. ": flag mismatch")
			assert(sliderHits == hits, context .. ": Callback count mismatch")
			assert(sliderChanges == changes, context .. ": OnChanged count mismatch")
			assertSliderSynced(focusSlider, expected, 0, 100, tostring(expected) .. "%", context)
		end

		local focusCloseItem = focusItemFor(focusWin._closeButton)
		assert(focusKeybindItem ~= nil, "keybind should register for focus")
		assert(focusSliderItem ~= nil, "slider should register for focus")
		assert(focusCloseItem ~= nil and focusCloseItem.t == true, "close button should register as a tail focus item")
		assert(#focusWin._fItems == 12, "focus registry should contain twelve registered items")
		assert(focusWin._fItems[1] == focusCloseItem, "first registered item should be the tail close button")
		assert(focusWin._fItems[2] == tabOneItem, "second focus item should be first tab button")
		assert(focusWin._fItems[3] == tabTwoItem, "third focus item should be second tab button")
		assert(focusWin._fItems[4] == openHeaderItem, "fourth focus item should be open section header")
		assert(focusWin._fItems[5] == focusButtonItem, "fifth focus item should be button")
		assert(focusWin._fItems[6] == focusToggleItem, "sixth focus item should be toggle")
		assert(focusWin._fItems[7] == focusSliderItem, "seventh focus item should be slider")
		assert(focusWin._fItems[8] == focusKeybindItem, "eighth focus item should be keybind")
		assert(focusWin._fItems[9] == closedHeaderItem, "ninth focus item should be closed section header")
		assert(focusWin._fItems[10] == closedButtonItem, "tenth focus item should be hidden closed button")
		assert(focusWin._fItems[11] == tabTwoHeaderItem, "eleventh focus item should be inactive tab section header")
		assert(focusWin._fItems[12] == tabTwoButtonItem, "twelfth focus item should be inactive tab button")
		-- Tab order skips hidden items and wraps.
		focusWin:_BlurFocus()
		assert(pressKey(Enum.KeyCode.Tab), "could not press Tab for focus order")
		assert(focusWin._fCur == tabOneItem, "Tab should focus first tab button")
		assert(focusWin._fStroke.Enabled == true and focusWin._fStroke.Parent == tabOne.Button, "focus ring should attach to first tab button")
		assert(pressKey(Enum.KeyCode.Tab) and focusWin._fCur == tabTwoItem, "Tab should focus second tab button")
		assert(pressKey(Enum.KeyCode.Tab) and focusWin._fCur == openHeaderItem, "Tab should focus open section header")
		assert(pressKey(Enum.KeyCode.Tab) and focusWin._fCur == focusButtonItem, "Tab should focus button")
		assert(pressKey(Enum.KeyCode.Tab) and focusWin._fCur == focusToggleItem, "Tab should focus toggle")
		assert(pressKey(Enum.KeyCode.Tab) and focusWin._fCur == focusSliderItem, "Tab should focus slider")
		assert(focusWin._fStroke.Enabled == true and focusWin._fStroke.Parent == focusSlider.Instance, "focus ring should attach to slider row")
		assert(pressKey(Enum.KeyCode.Tab) and focusWin._fCur == focusKeybindItem, "Tab should focus keybind after slider")
		assert(focusWin._fStroke.Enabled == true and focusWin._fStroke.Parent == focusKeybind.Instance, "focus ring should attach to keybind row")
		assert(pressKey(Enum.KeyCode.Tab) and focusWin._fCur == closedHeaderItem, "Tab should focus closed section header")
		assert(pressKey(Enum.KeyCode.Tab) and focusWin._fCur == focusCloseItem, "Tab should focus close button last")
		assert(focusWin._fStroke.Enabled == true and focusWin._fStroke.Parent == focusWin._closeButton, "focus ring should attach to close button")
		assert(pressKey(Enum.KeyCode.Tab) and focusWin._fCur == tabOneItem, "Tab should wrap to first visible focus item")
		focusWin:_MoveFocus(-1)
		assert(focusWin._fCur == focusCloseItem, "reverse focus should go to last visible tail item")
		focusWin:_BlurFocus()
		focusWin:_MoveFocus(-1)
		assert(focusWin._fCur == focusCloseItem, "reverse focus from none should go to last visible tail item")
		focusWin:_MoveFocus(-1)
		assert(focusWin._fCur == closedHeaderItem, "reverse focus should move to closed section header before tail")
		focusWin:_MoveFocus(-1)
		assert(focusWin._fCur == focusKeybindItem, "reverse focus should move to keybind before closed header")
		focusWin:_MoveFocus(-1)
		assert(focusWin._fCur == focusSliderItem, "reverse focus should move to slider before toggle")
		focusWin:_MoveFocus(-1)
		assert(focusWin._fCur == focusToggleItem, "reverse focus should move backward")
		focusWin:_MoveFocus(-1)
		assert(focusWin._fCur == focusButtonItem, "reverse focus should continue backward")
		focusWin:_BlurFocus()

		-- Collapsing a section clears focus inside its hidden Body.
		focusWin:_SetFocus(focusButtonItem)
		openSection:SetOpen(false)
		assert(focusWin._fCur == nil, "closing a section should blur focus inside its Body")
		assert(focusWin._fStroke.Enabled == false, "closing a section should hide focus ring")
		openSection:SetOpen(true)

		-- Switching tabs validates focus.
		focusWin:_SetFocus(focusButtonItem)
		focusWin:SelectTab(2)
		assert(focusWin._fCur == nil, "switching tabs should blur focus inside old tab")
		focusWin:_SetFocus(tabTwoItem)
		focusWin:SelectTab(2)
		assert(focusWin._fCur == tabTwoItem, "visible tab button should keep focus after tab switch")
		focusWin:SelectTab(1)
		focusWin:_BlurFocus()

		-- Enter, KeypadEnter and Space activate through the same click path.
		focusWin:_SetFocus(focusButtonItem)
		local beforeButton = buttonHits
		assert(pressKey(Enum.KeyCode.Return), "could not press Return on button")
		assert(buttonHits == beforeButton + 1, "Return should activate focused button once")
		assert(pressKey(Enum.KeyCode.KeypadEnter), "could not press KeypadEnter on button")
		assert(buttonHits == beforeButton + 2, "KeypadEnter should activate focused button once")
		assert(pressKey(Enum.KeyCode.Space), "could not press Space on button")
		assert(buttonHits == beforeButton + 3, "Space should activate focused button once")

		focusWin:_SetFocus(focusToggleItem)
		assert(pressKey(Enum.KeyCode.Return), "could not press Return on toggle")
		assert(focusToggle.Get() == true and toggleHits == 1, "Return should toggle and call Callback once")
		assert(pressKey(Enum.KeyCode.KeypadEnter), "could not press KeypadEnter on toggle")
		assert(focusToggle.Get() == false and toggleHits == 2, "KeypadEnter should toggle and call Callback once")
		assert(pressKey(Enum.KeyCode.Space), "could not press Space on toggle")
		assert(focusToggle.Get() == true and toggleHits == 3, "Space should toggle and call Callback once")

		focusWin:_SetFocus(openHeaderItem)
		assert(pressKey(Enum.KeyCode.Return), "could not press Return on section header")
		assert(openSection.Open == false, "Return should collapse focused section header")
		assert(focusWin._fCur == openHeaderItem, "header should remain focused after collapse")
		assert(pressKey(Enum.KeyCode.KeypadEnter), "could not press KeypadEnter on section header")
		assert(openSection.Open == true, "KeypadEnter should expand focused section header")
		assert(pressKey(Enum.KeyCode.Space), "could not press Space on section header")
		assert(openSection.Open == false, "Space should collapse focused section header")
		openSection:SetOpen(true)

		focusWin:_SetFocus(tabTwoItem)
		assert(pressKey(Enum.KeyCode.Return), "could not press Return on tab")
		assert(focusWin.SelectedTab == tabTwo, "Return should select focused tab")
		focusWin:_SetFocus(tabOneItem)
		assert(pressKey(Enum.KeyCode.KeypadEnter), "could not press KeypadEnter on tab")
		assert(focusWin.SelectedTab == tabOne, "KeypadEnter should select focused tab")
		focusWin:_SetFocus(tabTwoItem)
		assert(pressKey(Enum.KeyCode.Space), "could not press Space on tab")
		assert(focusWin.SelectedTab == tabTwo, "Space should select focused tab")
		focusWin:SelectTab(1)
		focusWin:_BlurFocus()

		-- Slider keyboard focus: step, page, home/end, sync, callbacks and Escape.
		focusWin:_SetFocus(focusSliderItem)
		assert(focusWin._fCur == focusSliderItem, "slider should accept focus")
		assert(focusWin._fStroke.Enabled == true and focusWin._fStroke.Parent == focusSlider.Instance, "slider focus ring should attach to row root")
		expectSliderValue(50, 0, 0, "slider initial state")

		assert(pressKey(Enum.KeyCode.Left), "could not press Left on slider")
		expectSliderValue(45, 1, 1, "Left should decrease by Step")
		assert(pressKey(Enum.KeyCode.Down), "could not press Down on slider")
		expectSliderValue(40, 2, 2, "Down should decrease by Step")
		assert(pressKey(Enum.KeyCode.Right), "could not press Right on slider")
		expectSliderValue(45, 3, 3, "Right should increase by Step")
		assert(pressKey(Enum.KeyCode.Up), "could not press Up on slider")
		expectSliderValue(50, 4, 4, "Up should increase by Step")

		-- Page keys move 10 * Step; clamp and equal writes stay silent.
		focusSlider:Set(25)
		expectSliderValue(25, 4, 5, "programmatic Set should notify OnChanged without Callback")
		assert(pressKey(Enum.KeyCode.PageUp), "could not press PageUp on slider")
		expectSliderValue(75, 5, 6, "PageUp should increase by 10 * Step")
		assert(pressKey(Enum.KeyCode.PageDown), "could not press PageDown on slider")
		expectSliderValue(25, 6, 7, "PageDown should decrease by 10 * Step")
		assert(pressKey(Enum.KeyCode.PageDown), "could not press PageDown to clamp on slider")
		expectSliderValue(0, 7, 8, "PageDown should clamp to Min")
		assert(pressKey(Enum.KeyCode.PageDown), "could not press PageDown at Min on slider")
		expectSliderValue(0, 7, 8, "PageDown at Min should be silent")
		assert(pressKey(Enum.KeyCode.PageUp), "could not press PageUp from Min on slider")
		expectSliderValue(50, 8, 9, "PageUp should increase by 10 * Step from Min")

		-- Home/End hit exact limits; repeated and out-of-range keys are silent.
		assert(pressKey(Enum.KeyCode.Home), "could not press Home on slider")
		expectSliderValue(0, 9, 10, "Home should go to Min")
		assert(pressKey(Enum.KeyCode.Home), "could not press Home at Min on slider")
		expectSliderValue(0, 9, 10, "Home at Min should be silent")
		assert(pressKey(Enum.KeyCode.Left), "could not press Left at Min on slider")
		expectSliderValue(0, 9, 10, "Left at Min should clamp silently")
		assert(pressKey(Enum.KeyCode.Down), "could not press Down at Min on slider")
		expectSliderValue(0, 9, 10, "Down at Min should clamp silently")
		assert(pressKey(Enum.KeyCode.PageDown), "could not press PageDown at Min on slider")
		expectSliderValue(0, 9, 10, "PageDown at Min should clamp silently")
		assert(pressKey(Enum.KeyCode.End), "could not press End on slider")
		expectSliderValue(100, 10, 11, "End should go to Max")
		assert(pressKey(Enum.KeyCode.End), "could not press End at Max on slider")
		expectSliderValue(100, 10, 11, "End at Max should be silent")
		assert(pressKey(Enum.KeyCode.Right), "could not press Right at Max on slider")
		expectSliderValue(100, 10, 11, "Right at Max should clamp silently")
		assert(pressKey(Enum.KeyCode.Up), "could not press Up at Max on slider")
		expectSliderValue(100, 10, 11, "Up at Max should clamp silently")
		assert(pressKey(Enum.KeyCode.PageUp), "could not press PageUp at Max on slider")
		expectSliderValue(100, 10, 11, "PageUp at Max should clamp silently")
		assert(pressKey(Enum.KeyCode.Left), "could not press Left from Max on slider")
		expectSliderValue(95, 11, 12, "Left from Max should step down")
		assert(pressKey(Enum.KeyCode.Down), "could not press Down from Max on slider")
		expectSliderValue(90, 12, 13, "Down should step down again")

		-- Raw off-grid flag values snap before stepping; next write syncs everything.
		focusWin:SetFlag("smoke_focus_slider", 23)
		assert(focusWin:GetFlag("smoke_focus_slider") == 23, "raw flag write should be visible before keyboard snap")
		assert(focusSlider.Get() == 25, "slider should display snapped value for raw flag")
		assert(sliderHits == 12 and sliderChanges == 14, "raw flag write should only notify OnChanged once")
		assertSliderSynced(focusSlider, 25, 0, 100, "25%", "snapped display for raw flag")
		assert(pressKey(Enum.KeyCode.Right), "could not press Right after raw flag write")
		expectSliderValue(30, 13, 15, "Right should snap raw value to 30")

		-- Return/KeypadEnter/Space are safe no-ops on a focused slider.
		for _, key in ipairs({ Enum.KeyCode.Return, Enum.KeyCode.KeypadEnter, Enum.KeyCode.Space }) do
			assert(pressKey(key), "could not press activation key on focused slider")
			assert(focusWin._fCur == focusSliderItem, "activation key on slider should keep focus")
			assert(focusWin._fStroke.Enabled == true and focusWin._fStroke.Parent == focusSlider.Instance, "activation key on slider should keep ring")
			expectSliderValue(30, 13, 15, "activation key on slider should be a safe no-op")
		end

		-- Slider keys only apply while the slider is the focused item.
		focusWin:_SetFocus(focusButtonItem)
		assert(pressKey(Enum.KeyCode.Right), "could not press Right while button focused")
		expectSliderValue(30, 13, 15, "slider keys should not fire while another item is focused")
		assert(focusWin._fCur == focusButtonItem, "button should keep focus after Right")

		-- Escape with slider focused clears focus/ring without closing; Escape with no focus is inert.
		focusWin:_SetFocus(focusSliderItem)
		assert(focusWin._fCur == focusSliderItem and focusWin._fStroke.Parent == focusSlider.Instance, "slider should be focused before Escape")
		assert(pressKey(Enum.KeyCode.Escape), "could not press Escape on focused slider")
		assert(focusWin._fCur == nil, "Escape should clear slider focus")
		assert(focusWin._fStroke.Enabled == false and focusWin._fStroke.Parent == focusWin.Root, "Escape should reset slider focus ring")
		assert(focusWin:IsOpen() == true and focusWin.Root.Visible == true, "Escape on slider must not close window")
		expectSliderValue(30, 13, 15, "Escape on slider must not change value or callbacks")

		focusWin:_BlurFocus()
		assert(focusWin._fCur == nil, "focus should be empty before no-focus Escape")
		assert(pressKey(Enum.KeyCode.Escape), "could not press Escape with no focus")
		assert(focusWin._fCur == nil and focusWin._fStroke.Enabled == false and focusWin._fStroke.Parent == focusWin.Root, "Escape without focus should keep ring hidden")
		assert(focusWin:IsOpen() == true and focusWin.Root.Visible == true, "Escape without focus must not close window")
		expectSliderValue(30, 13, 15, "Escape without focus must not change slider")

		-- Destroying focused controls (including Slider) clears focus and ring.
		local tempButton = openSection:Button({ Title = "Temp Button", Callback = function() end })
		local tempSlider = openSection:Slider({ Title = "Temp Slider", Min = 0, Max = 10, Step = 1, Default = 5 })
		local tempButtonVisual = tempButton.Instance
		local tempSliderVisual = tempSlider.Instance
		local tempItem = focusItemFor(tempButtonVisual)
		assert(tempItem ~= nil, "temporary button should register for focus")
		local tempSliderItem = focusItemFor(tempSliderVisual)
		assert(tempSliderItem ~= nil, "temporary slider should register for focus")
		focusWin:_SetFocus(tempSliderItem)
		assert(focusWin._fCur == tempSliderItem, "temporary slider should accept focus")
		assert(focusWin._fStroke.Enabled == true and focusWin._fStroke.Parent == tempSliderVisual, "temporary slider should receive focus ring")
		tempSlider:Destroy()
		assert(focusWin._fCur == nil, "destroying focused slider should clear focus")
		assert(focusWin._fStroke.Enabled == false and focusWin._fStroke.Parent == focusWin.Root, "destroying focused slider should reset ring to root")
		assert(focusItemFor(tempSliderVisual) == nil, "destroying slider should remove its focus registration")
		focusWin:_SetFocus(tempItem)
		assert(focusWin._fStroke.Enabled == true and focusWin._fStroke.Parent == tempButtonVisual, "temporary button should receive focus ring")
		tempButton:Destroy()
		assert(focusWin._fCur == nil, "destroying focused item should clear focus")
		assert(focusWin._fStroke.Enabled == false and focusWin._fStroke.Parent == focusWin.Root, "destroying focused item should reset ring to root")
		assert(focusItemFor(tempButtonVisual) == nil and focusItemFor(tempSliderVisual) == nil, "destroyed temp controls should leave no focus registrations")
		assert(#focusWin._fItems == 12, "destroying temp controls should restore focus registry count")

		-- Destroying a focused Section header removes its focus registration and clears the ring.
		local tempSection = tabOne:Section({ Title = "Temp Section", Opened = true, Columns = 1 })
		local tempHeaderItem = focusItemFor(tempSection.Header)
		assert(tempHeaderItem ~= nil, "temporary section header should register for focus")
		assert(#focusWin._fItems == 13, "temporary section header should increase focus registry count")
		focusWin:_SetFocus(tempHeaderItem)
		assert(focusWin._fCur == tempHeaderItem, "temporary section header should accept focus")
		assert(focusWin._fStroke.Enabled == true and focusWin._fStroke.Parent == tempSection.Header, "temporary section header should receive focus ring")
		tempSection:Destroy()
		assert(focusWin._fCur == nil, "destroying focused section header should clear focus")
		assert(focusWin._fStroke.Enabled == false and focusWin._fStroke.Parent == focusWin.Root, "destroying focused section should reset ring to root")
		assert(focusItemFor(tempSection.Header) == nil, "destroying section should remove its header focus registration")
		for _, item in ipairs(focusWin._fItems) do
			assert(item ~= tempHeaderItem, "destroyed section header item should leave focus registry")
		end
		assert(#focusWin._fItems == 12, "destroying temp section should restore focus registry count")

		-- Open overlays/popovers blur and suspend keyboard focus.
		local dropdownButton = findControlButton(focusDropdown, "DropdownButton")
		assert(dropdownButton ~= nil, "focus dropdown button not found")
		focusWin:_SetFocus(focusButtonItem)
		assert(activateButton(dropdownButton), "could not open focus dropdown")
		assert(focusWin.Overlay:IsOpen() == true, "focus dropdown popover should be open")
		assert(focusWin._fCur == nil, "opening overlay should blur focus")
		focusWin:_HandleFocusInput({ UserInputType = Enum.UserInputType.Keyboard, KeyCode = Enum.KeyCode.Tab })
		assert(focusWin._fCur == nil, "keyboard focus should be suspended while overlay is open")
		focusWin:_SetFocus(focusSliderItem)
		local overlayValue = focusSlider.Get()
		local overlayHits = sliderHits
		local overlayChanges = sliderChanges
		assert(pressKey(Enum.KeyCode.Right), "could not press Right while overlay is open")
		assert(focusWin._fCur == nil, "overlay guard should blur focused slider")
		assert(focusWin._fStroke.Enabled == false and focusWin._fStroke.Parent == focusWin.Root, "overlay guard should hide slider ring")
		expectSliderValue(overlayValue, overlayHits, overlayChanges, "overlay guard should block slider keys")
		focusWin.Overlay:Close()

		local colorButton = findControlButton(focusColor, "ColorSwatch")
		assert(colorButton ~= nil, "focus color swatch not found")
		focusWin:_SetFocus(focusButtonItem)
		assert(activateButton(colorButton), "could not open focus color picker")
		assert(focusWin.Overlay:IsOpen() == true, "focus color picker popover should be open")
		assert(focusWin._fCur == nil, "opening color picker should blur focus")
		focusWin.Overlay:Close()

		-- Overlay focus scope: AddFocus, Tab/Shift+Tab, key handlers, activation and restore.
		focusWin:_SetFocus(focusButtonItem)
		local overlayContentA = Instance.new("Frame")
		overlayContentA.Name = "OverlayFocusContent"
		 overlayContentA.Size = UDim2.fromOffset(180, 80)
		overlayContentA.BackgroundTransparency = 1
		local overlayButtonA = Instance.new("TextButton")
		overlayButtonA.Name = "OverlayA"
		overlayButtonA.Size = UDim2.fromOffset(80, 28)
		overlayButtonA.Text = "A"
		overlayButtonA.Parent = overlayContentA
		local overlayButtonB = Instance.new("TextButton")
		overlayButtonB.Name = "OverlayB"
		overlayButtonB.Size = UDim2.fromOffset(80, 28)
		overlayButtonB.Position = UDim2.fromOffset(90, 0)
		overlayButtonB.Text = "B"
		overlayButtonB.Parent = overlayContentA
		local overlayCloseFocus = "unset"
		local overlayHandle = focusWin.Overlay:Open({
			Anchor = focusButton.Instance,
			Width = 180,
			Content = overlayContentA,
			OnClose = function()
				overlayCloseFocus = focusWin._fCur
				overlayContentA:Destroy()
			end,
		})
		assert(overlayHandle ~= nil and focusWin.Overlay:IsOpen() == true, "overlay scope fixture should open")
		assert(focusWin._fCur == nil, "opening scoped overlay should blur previous focus")
		local overlayActivated = 0
		local overlayKeyHits = 0
		local overlayItemA = focusWin.Overlay:_AddFocus(overlayButtonA, function()
			overlayActivated += 1
		end, function(key)
			if key == Enum.KeyCode.Right then
				overlayKeyHits += 1
				return true
			end
			return false
		end)
		local overlayItemB = focusWin.Overlay:_AddFocus(overlayButtonB, function()
			overlayActivated += 10
		end)
		assert(overlayItemA ~= nil and overlayItemB ~= nil and #focusWin.Overlay._items == 2, "overlay focus items should register")
		assert(pressKey(Enum.KeyCode.Tab), "could not Tab into overlay item")
		assert(focusWin._fCur == overlayItemA, "Tab should focus first overlay item")
		assert(focusWin._fStroke.Enabled == true and focusWin._fStroke.Parent == overlayButtonA, "overlay focus ring should attach to overlay item")
		assert(pressKey(Enum.KeyCode.Return), "could not activate overlay item with Return")
		assert(overlayActivated == 1 and focusWin._fCur == overlayItemA, "Return should activate focused overlay item")
		assert(pressKey(Enum.KeyCode.Right), "could not press Right on overlay item")
		assert(overlayKeyHits == 1 and overlayActivated == 1, "overlay item key handler should consume key")
		assert(pressKey(Enum.KeyCode.Tab), "could not Tab to second overlay item")
		assert(focusWin._fCur == overlayItemB, "Tab should cycle to second overlay item")
		assert(pressKey(Enum.KeyCode.Space), "could not activate second overlay item with Space")
		assert(overlayActivated == 11, "Space should activate second overlay item")
		assert(pressKey(Enum.KeyCode.Escape), "could not close overlay with Escape")
		assert(focusWin.Overlay:IsOpen() == false, "Escape should close scoped overlay")
		assert(overlayCloseFocus == nil, "overlay onClose should run after focus clearing")
		assert(#focusWin.Overlay._items == 0, "overlay close should clear overlay focus items")
		assert(focusWin._fCur == focusButtonItem, "closing scoped overlay should restore previous window focus")
		assert(focusWin._fStroke.Enabled == true and focusWin._fStroke.Parent == focusButton.Instance, "restored focus ring should return to previous item")
		assert(overlayContentA.Parent == nil, "overlay onClose fixture content should be cleaned")

		-- Shift+Tab cycles overlay items backwards; Enter activates; Escape closes and restores.
		local overlayContentB = Instance.new("Frame")
		overlayContentB.Name = "OverlayReverseContent"
		overlayContentB.Size = UDim2.fromOffset(180, 80)
		overlayContentB.BackgroundTransparency = 1
		local overlayButtonC = Instance.new("TextButton")
		overlayButtonC.Name = "OverlayC"
		overlayButtonC.Size = UDim2.fromOffset(80, 28)
		overlayButtonC.Text = "C"
		overlayButtonC.Parent = overlayContentB
		local overlayButtonD = Instance.new("TextButton")
		overlayButtonD.Name = "OverlayD"
		overlayButtonD.Size = UDim2.fromOffset(80, 28)
		overlayButtonD.Position = UDim2.fromOffset(90, 0)
		overlayButtonD.Text = "D"
		overlayButtonD.Parent = overlayContentB
		focusWin:_SetFocus(focusButtonItem)
		local reverseHandle = focusWin.Overlay:Open({
			Anchor = focusButton.Instance,
			Width = 180,
			Content = overlayContentB,
			OnClose = function()
				overlayContentB:Destroy()
			end,
		})
		assert(reverseHandle ~= nil)
		local reverseActivated = 0
		local reverseC = focusWin.Overlay:_AddFocus(overlayButtonC, function()
			reverseActivated += 1
		end)
		local reverseD = focusWin.Overlay:_AddFocus(overlayButtonD, function()
			reverseActivated += 10
		end)
		local savedUis = focusWin._uis
		focusWin._uis = {
			GetFocusedTextBox = function()
				return nil
			end,
			IsKeyDown = function(_, key)
				return key == Enum.KeyCode.LeftShift
			end,
		}
		local reverseOk, reverseErr = pcall(function()
			focusWin:_HandleFocusInput({ UserInputType = Enum.UserInputType.Keyboard, KeyCode = Enum.KeyCode.Tab })
			assert(focusWin._fCur == reverseD, "Shift+Tab from none should focus last overlay item")
			focusWin:_HandleFocusInput({ UserInputType = Enum.UserInputType.Keyboard, KeyCode = Enum.KeyCode.Tab })
			assert(focusWin._fCur == reverseC, "Shift+Tab should cycle backwards in overlay")
		end)
		focusWin._uis = savedUis
		assert(reverseOk, "overlay reverse cycling failed: " .. tostring(reverseErr))
		assert(pressKey(Enum.KeyCode.KeypadEnter), "could not activate reverse overlay item")
		assert(reverseActivated == 1 and focusWin._fCur == reverseC, "KeypadEnter should activate focused overlay item")
		assert(pressKey(Enum.KeyCode.Escape), "could not close reverse overlay")
		assert(focusWin.Overlay:IsOpen() == false and focusWin._fCur == focusButtonItem, "closing reverse overlay should restore focus")
		assert(overlayContentB.Parent == nil and #focusWin.Overlay._items == 0, "reverse overlay should clear items and content")

		-- Overlay without focus items keeps the old blur+return behavior.
		local overlayContentEmpty = Instance.new("Frame")
		overlayContentEmpty.Name = "OverlayEmptyContent"
		overlayContentEmpty.Size = UDim2.fromOffset(100, 40)
		overlayContentEmpty.BackgroundTransparency = 1
		focusWin:_SetFocus(focusButtonItem)
		local emptyHandle = focusWin.Overlay:Open({
			Anchor = focusButton.Instance,
			Width = 100,
			Content = overlayContentEmpty,
			OnClose = function()
				overlayContentEmpty:Destroy()
			end,
		})
		assert(emptyHandle ~= nil and focusWin._fCur == nil, "empty overlay should open and blur focus")
		assert(pressKey(Enum.KeyCode.Tab), "could not press Tab on overlay without items")
		assert(focusWin._fCur == nil and focusWin.Overlay:IsOpen() == true, "overlay without items should keep old blur+return behavior")
		assert(pressKey(Enum.KeyCode.Escape), "could not press Escape on overlay without items")
		assert(focusWin.Overlay:IsOpen() == false, "Escape should close overlay without focus items")
		assert(focusWin._fCur == focusButtonItem, "closing empty overlay should restore saved window focus")

		-- Disabled prevFocus is not restored when overlay closes.
		local overlayContentDisabled = Instance.new("Frame")
		overlayContentDisabled.Name = "OverlayDisabledPrevContent"
		overlayContentDisabled.Size = UDim2.fromOffset(120, 40)
		overlayContentDisabled.BackgroundTransparency = 1
		local overlayButtonE = Instance.new("TextButton")
		overlayButtonE.Size = UDim2.fromOffset(80, 28)
		overlayButtonE.Text = "E"
		overlayButtonE.Parent = overlayContentDisabled
		focusWin:_SetFocus(focusButtonItem)
		local disabledPrevHandle = focusWin.Overlay:Open({
			Anchor = focusButton.Instance,
			Width = 120,
			Content = overlayContentDisabled,
			OnClose = function()
				overlayContentDisabled:Destroy()
			end,
		})
		assert(disabledPrevHandle ~= nil)
		assert(focusWin.Overlay:_AddFocus(overlayButtonE, function() end) ~= nil)
		assert(pressKey(Enum.KeyCode.Tab) and focusWin._fCur ~= nil, "overlay item should take focus before disable guard")
		focusWin:_DisableFocus(focusButtonItem, true)
		assert(pressKey(Enum.KeyCode.Escape), "could not close overlay with disabled prevFocus")
		assert(focusWin.Overlay:IsOpen() == false and focusWin._fCur == nil, "disabled prevFocus must not be restored")
		focusWin:_DisableFocus(focusButtonItem, false)
		assert(overlayContentDisabled.Parent == nil, "disabled-prev overlay content should be cleaned")

		-- Dialog blocks focus behind its scrim; Escape still closes it.
		focusWin:_SetFocus(focusButtonItem)
		local focusDialog = Frequency:Dialog({
			Title = "Focus Dialog",
			Content = "Blocking keyboard focus",
			Buttons = { { Title = "OK", Variant = "Accent" } },
		})
		assert(focusDialog.Instance.Parent ~= nil, "focus dialog should be visible")
		focusWin:_HandleFocusInput({ UserInputType = Enum.UserInputType.Keyboard, KeyCode = Enum.KeyCode.Tab })
		assert(focusWin._fCur == nil, "dialog should block keyboard focus behind it")
		focusWin:_SetFocus(focusSliderItem)
		local dialogValue = focusSlider.Get()
		local dialogHits = sliderHits
		local dialogChanges = sliderChanges
		assert(pressKey(Enum.KeyCode.Right), "could not press Right while dialog is open")
		assert(focusWin._fCur == nil, "dialog guard should blur focused slider")
		assert(focusWin._fStroke.Enabled == false and focusWin._fStroke.Parent == focusWin.Root, "dialog guard should hide slider ring")
		expectSliderValue(dialogValue, dialogHits, dialogChanges, "dialog guard should block slider keys")
		focusDialog:Close()
		local escapeDialog = Frequency:Dialog({
			Title = "Escape Focus Dialog",
			Content = "Escape closes dialog",
			Buttons = { { Title = "OK" } },
		})
		assert(escapeDialog.Instance.Parent ~= nil, "escape dialog should be visible")
		focusWin:_SetFocus(focusSliderItem)
		assert(pressKey(Enum.KeyCode.Escape), "could not press Escape on focus dialog")
		assert(escapeDialog.Instance.Parent == nil, "Escape should still close Dialog")
		assert(focusWin._fCur == nil, "Escape with dialog open should blur the focused slider")
		assert(focusWin:IsOpen() == true, "Escape closing dialog must not close the window")
		expectSliderValue(dialogValue, dialogHits, dialogChanges, "Escape closing dialog must not change slider")

		-- Dialog keyboard focus: Tab trap, disabled skip, activation and focus restore.
		focusWin:_SetFocus(focusButtonItem)
		local kbDialogCalls = { 0, 0 }
		local kbDialog = Frequency:Dialog({
			Title = "Keyboard Dialog",
			Content = "Tab cycles enabled buttons",
			Buttons = {
				{ Title = "Disabled", Disabled = true, Callback = function() kbDialogCalls[1] += 1 end },
				{ Title = "First", Callback = function() kbDialogCalls[2] += 1 end },
				{ Title = "Second", Callback = function() kbDialogCalls[2] += 10 end },
			},
		})
		assert(kbDialog ~= nil and kbDialog.Instance.Parent ~= nil, "keyboard dialog should open")
		assert(focusWin._fCur == nil and focusWin._fStroke.Enabled == false, "opening dialog should blur and hide window focus ring")
		local kbButtons = kbDialog.Instance:FindFirstChild("Buttons")
		local kbDisabled = kbButtons and kbButtons:FindFirstChild("Button1")
		local kbFirst = kbButtons and kbButtons:FindFirstChild("Button2")
		local kbSecond = kbButtons and kbButtons:FindFirstChild("Button3")
		assert(kbDisabled ~= nil and kbFirst ~= nil and kbSecond ~= nil, "keyboard dialog buttons should exist")
		assert(pressKey(Enum.KeyCode.Tab), "could not Tab into keyboard dialog")
		local kbStroke = kbDialog.Instance:FindFirstChild("FocusStroke", true)
		assert(kbStroke ~= nil and kbStroke.Enabled == true and kbStroke.Parent == kbFirst, "Tab should focus first enabled dialog button and skip disabled")
		assert(pressKey(Enum.KeyCode.Tab), "could not Tab to second dialog button")
		assert(kbStroke.Enabled == true and kbStroke.Parent == kbSecond, "Tab should advance dialog focus")
		assert(pressKey(Enum.KeyCode.Tab), "could not Tab wrap dialog focus")
		assert(kbStroke.Parent == kbFirst, "Tab should wrap dialog focus to first enabled button")
		assert(pressKey(Enum.KeyCode.Space), "could not activate dialog button with Space")
		assert(kbDialogCalls[1] == 0 and kbDialogCalls[2] == 1, "Space should activate focused dialog button once")
		assert(kbDialog.Instance.Parent == nil, "Space activation should close dialog")
		assert(focusWin._fCur == focusButtonItem and focusWin._fStroke.Parent == focusButton.Instance and focusWin._fStroke.Enabled == true, "closing keyboard dialog should restore previous window focus")

		focusWin:_SetFocus(focusSliderItem)
		local kbReturnDialog = Frequency:Dialog({
			Title = "Return Dialog",
			Buttons = { { Title = "OK", Callback = function() kbDialogCalls[2] += 100 end } },
		})
		assert(focusWin._fCur == nil, "second dialog should blur window focus")
		assert(pressKey(Enum.KeyCode.Tab), "could not Tab into Return dialog")
		assert(pressKey(Enum.KeyCode.Return), "could not activate Return dialog button")
		assert(kbDialogCalls[2] == 101 and kbReturnDialog.Instance.Parent == nil, "Return should activate focused dialog button")
		assert(focusWin._fCur == focusSliderItem and focusWin._fStroke.Parent == focusSlider.Instance, "dialog close should restore slider focus")

		-- TextBox focus isolates keyboard; Escape still clears Search.
		local searchBox = focusWin.Sidebar and focusWin.Sidebar.SearchBox
		if searchBox ~= nil then
			local captured = pcall(function()
				searchBox:CaptureFocus()
			end)
			task.wait(0.05)
			assert(captured and userInputService:GetFocusedTextBox() == searchBox, "SearchBox should accept focus for textbox guard test")
			focusWin:_SetFocus(focusButtonItem)
			assert(pressKey(Enum.KeyCode.Tab), "could not press Tab while textbox focused")
			assert(focusWin._fCur == nil, "focused TextBox should isolate keyboard focus")
			focusWin:_SetFocus(focusSliderItem)
			local textboxValue = focusSlider.Get()
			local textboxHits = sliderHits
			local textboxChanges = sliderChanges
			assert(pressKey(Enum.KeyCode.Right), "could not press Right while textbox focused")
			assert(focusWin._fCur == nil, "focused TextBox should isolate slider focus")
			assert(focusWin._fStroke.Enabled == false and focusWin._fStroke.Parent == focusWin.Root, "focused TextBox should hide slider ring")
			expectSliderValue(textboxValue, textboxHits, textboxChanges, "focused TextBox should block slider keys")
			searchBox:ReleaseFocus()
			task.wait(0.05)
			searchBox.Text = "zzz"
			searchBox:CaptureFocus()
			task.wait(0.05)
			if userInputService:GetFocusedTextBox() == searchBox then
				assert(pressKey(Enum.KeyCode.Escape), "could not press Escape while SearchBox focused")
				assert(searchBox.Text == "", "Escape should still clear SearchBox")
			end
			searchBox:ReleaseFocus()
			task.wait(0.05)
		end

		-- KeyCapture active suppresses focus navigation and activation.
		local keybindButton = findControlButton(focusKeybind, "Keybind")
		assert(keybindButton ~= nil, "focus keybind button not found")
		for _, key in ipairs({ Enum.KeyCode.Tab, Enum.KeyCode.Return, Enum.KeyCode.Space }) do
			focusWin:_SetFocus(focusButtonItem)
			local before = buttonHits
			if not focusWin.CapturingKey then
				assert(activateButton(keybindButton), "could not start keybind capture for focus guard")
			end
			assert(focusWin.CapturingKey == true, "keybind capture should be active")
			assert(pressKey(key), "could not press key during keybind capture")
			assert(focusWin._fCur == focusButtonItem, "KeyCapture should suppress focus navigation")
			assert(buttonHits == before, "KeyCapture should suppress keyboard activation")
			if focusWin.CapturingKey then
				assert(pressKey(Enum.KeyCode.Escape), "could not cancel keybind capture")
				assert(focusWin.CapturingKey == false, "Escape should cancel keybind capture")
			end
		end

		-- KeyCapture also suppresses slider navigation, focus keys and ring changes.
		focusWin:_SetFocus(focusSliderItem)
		local captureValue = focusSlider.Get()
		local captureHits = sliderHits
		local captureChanges = sliderChanges
		for _, key in ipairs({ Enum.KeyCode.Tab, Enum.KeyCode.Right, Enum.KeyCode.PageUp, Enum.KeyCode.Home }) do
			if not focusWin.CapturingKey then
				assert(activateButton(keybindButton), "could not start keybind capture for slider guard")
			end
			assert(focusWin.CapturingKey == true, "keybind capture should be active for slider guard")
			assert(pressKey(key), "could not press key during keybind capture for slider guard")
			assert(focusWin._fCur == focusSliderItem, "KeyCapture should preserve slider focus")
			assert(focusWin._fStroke.Enabled == true and focusWin._fStroke.Parent == focusSlider.Instance, "KeyCapture should preserve slider ring")
			expectSliderValue(captureValue, captureHits, captureChanges, "KeyCapture should suppress slider keys")
			if focusWin.CapturingKey then
				assert(pressKey(Enum.KeyCode.Escape), "could not cancel keybind capture after slider guard")
				assert(focusWin.CapturingKey == false, "Escape should cancel keybind capture after slider guard")
			end
		end

		-- ToggleKey has precedence over focus activation.
		focusWin:_SetFocus(focusButtonItem)
		local beforeToggleKey = buttonHits
		focusWin:SetToggleKey(Enum.KeyCode.Return)
		assert(pressKey(Enum.KeyCode.Return), "could not press ToggleKey Return")
		assert(focusWin:IsOpen() == false, "ToggleKey should close window instead of activating focused item")
		assert(focusWin._fCur == nil, "closing window should blur focus")
		assert(buttonHits == beforeToggleKey, "ToggleKey should preempt keyboard activation")
		focusWin:Open()
		focusWin:SetToggleKey(false)

		-- ToggleKey also preempts slider key adjustments and ring handling.
		focusWin:_SetFocus(focusSliderItem)
		local toggleValue = focusSlider.Get()
		local toggleHits = sliderHits
		local toggleChanges = sliderChanges
		focusWin:SetToggleKey(Enum.KeyCode.Right)
		assert(pressKey(Enum.KeyCode.Right), "could not press ToggleKey Right on focused slider")
		assert(focusWin:IsOpen() == false, "ToggleKey Right should close window instead of stepping slider")
		assert(focusWin._fCur == nil, "closing via ToggleKey should blur focused slider")
		assert(focusWin._fStroke.Enabled == false and focusWin._fStroke.Parent == focusWin.Root, "closing via ToggleKey should hide slider ring")
		expectSliderValue(toggleValue, toggleHits, toggleChanges, "ToggleKey should preempt slider key adjustment")
		focusWin:Open()
		focusWin:SetToggleKey(false)

		return {
			focusWin = focusWin,
			tabOne = tabOne,
			focusItemFor = focusItemFor,
			findSliderVisual = findSliderVisual,
			focusCloseItem = focusCloseItem,
			tabOneItem = tabOneItem,
			userInputService = userInputService,
		}
	end

	local function runDisabledTests(ctx)
		local focusWin = ctx.focusWin
		local tabOne = ctx.tabOne
		local focusItemFor = ctx.focusItemFor
		local findSliderVisual = ctx.findSliderVisual
		local focusCloseItem = ctx.focusCloseItem
		local tabOneItem = ctx.tabOneItem
		local userInputService = ctx.userInputService

		-- Disabled state across the seven controls.
		local disTheme = focusWin.Theme
		local function assertNear(actual, expected, context)
			assert(type(actual) == "number" and math.abs(actual - expected) <= 0.001, context .. " (expected " .. tostring(expected) .. ", got " .. tostring(actual) .. ")")
		end
		local disabledSection = tabOne:Section({ Title = "Disabled Section", Opened = true, Columns = 1 })
		local disButtonHits = 0
		local disButton = disabledSection:Button({
			Title = "Disabled Button",
			Desc = "Muted button",
			Disabled = true,
			Callback = function()
				disButtonHits += 1
			end,
		})
		local disToggleHits = 0
		local disToggle = disabledSection:Toggle({
			Title = "Disabled Toggle",
			Desc = "Muted toggle",
			Default = false,
			Disabled = true,
			Callback = function()
				disToggleHits += 1
			end,
		})
		local disSliderHits = 0
		local disSlider = disabledSection:Slider({
			Title = "Disabled Slider",
			Desc = "Muted slider",
			Min = 0,
			Max = 100,
			Step = 5,
			Default = 40,
			Suffix = "%",
			Disabled = true,
			Callback = function()
				disSliderHits += 1
			end,
		})
		local disInputHits = 0
		local disInput = disabledSection:Input({
			Title = "Disabled Input",
			Desc = "Muted input",
			Default = "",
			Disabled = true,
			Callback = function()
				disInputHits += 1
			end,
		})
		local disKeybindHits = 0
		local disKeybind = disabledSection:Keybind({
			Title = "Disabled Keybind",
			Desc = "Muted keybind",
			Default = "F1",
			Disabled = true,
			Callback = function()
				disKeybindHits += 1
			end,
		})
		local disDropdownHits = 0
		local disDropdown = disabledSection:Dropdown({
			Title = "Disabled Dropdown",
			Desc = "Muted dropdown",
			Values = { "Alpha", "Beta" },
			Default = "Alpha",
			Disabled = true,
			Callback = function()
				disDropdownHits += 1
			end,
		})
		local disColorHits = 0
		local disColor = disabledSection:ColorPicker({
			Title = "Disabled Color",
			Desc = "Muted color",
			Default = Color3.fromRGB(120, 120, 120),
			Disabled = true,
			Callback = function()
				disColorHits += 1
			end,
		})
		local disToggleChanges, disSliderChanges, disInputChanges, disKeybindChanges, disDropdownChanges, disColorChanges = 0, 0, 0, 0, 0, 0
		disToggle:OnChanged(function()
			disToggleChanges += 1
		end)
		disSlider:OnChanged(function()
			disSliderChanges += 1
		end)
		disInput:OnChanged(function()
			disInputChanges += 1
		end)
		disKeybind:OnChanged(function()
			disKeybindChanges += 1
		end)
		disDropdown:OnChanged(function()
			disDropdownChanges += 1
		end)
		disColor:OnChanged(function()
			disColorChanges += 1
		end)
		local disHeaderItem = focusItemFor(disabledSection.Header)
		local disButtonItem = focusItemFor(disButton.Instance)
		local disToggleItem = focusItemFor(disToggle.Instance)
		local disSliderItem = focusItemFor(disSlider.Instance)
		local disInputItem = focusItemFor(disInput.Instance)
		local disKeybindItem = focusItemFor(disKeybind.Instance)
		assert(#focusWin._fItems == 18, "disabled section should register six focus items")
		assert(focusItemFor(disDropdown.Instance) == nil and focusItemFor(disColor.Instance) == nil, "dropdown and color picker should not register focus items yet")
		for _, handle in ipairs({ disButton, disToggle, disSlider, disInput, disKeybind, disDropdown, disColor }) do
			assert(handle:GetDisabled() == true, "Disabled = true should apply initial disabled state")
		end
		assert(focusWin:_IsFocusable(disHeaderItem) == true, "disabled section header should stay focusable")
		for _, item in ipairs({ disButtonItem, disToggleItem, disSliderItem, disInputItem, disKeybindItem }) do
			assert(item ~= nil and item.d == true, "disabled control focus item should be marked disabled")
			assert(focusWin:_IsFocusable(item) == false, "disabled control focus item should leave Tab cycle")
		end
		local disButtonOverlay = disButton.Instance:FindFirstChild("Overlay")
		local disToggleOverlay = disToggle.Instance:FindFirstChild("Overlay")
		local disToggleControl = disToggle.Instance:FindFirstChild("Control")
		local disToggleTrack = disToggleControl ~= nil and disToggleControl:FindFirstChild("Track") or nil
		local disToggleKnob = disToggleTrack ~= nil and disToggleTrack:FindFirstChild("Knob") or nil
		local disSliderFill, disSliderKnob, disSliderLabel = findSliderVisual(disSlider)
		local disSliderTrack = disSliderFill.Parent
		local disSliderOverlay = disSliderKnob.Parent:FindFirstChild("Overlay")
		local disInputControl = disInput.Instance:FindFirstChild("Control")
		local disInputBox = disInputControl ~= nil and disInputControl:FindFirstChild("Input") or nil
		local disKeybindControl = disKeybind.Instance:FindFirstChild("Control")
		local disKeybindButton = disKeybindControl ~= nil and disKeybindControl:FindFirstChild("Keybind") or nil
		local disDropdownControl = disDropdown.Instance:FindFirstChild("Control")
		local disDropdownButton = disDropdownControl ~= nil and disDropdownControl:FindFirstChild("DropdownButton") or nil
		local disDropdownLabel = disDropdownButton ~= nil and disDropdownButton:FindFirstChild("Label") or nil
		local disDropdownChevron = disDropdownButton ~= nil and disDropdownButton:FindFirstChild("Chevron") or nil
		local disColorControl = disColor.Instance:FindFirstChild("Control")
		local disColorSwatch = disColorControl ~= nil and disColorControl:FindFirstChild("ColorSwatch") or nil
		assert(disButtonOverlay ~= nil and disButton.Instance:FindFirstChild("Title") ~= nil, "button visuals should exist")
		assert(disToggleOverlay ~= nil and disToggleTrack ~= nil and disToggleKnob ~= nil, "toggle visuals should exist")
		assert(disSliderFill ~= nil and disSliderKnob ~= nil and disSliderLabel ~= nil and disSliderOverlay ~= nil, "slider visuals should exist")
		assert(disInputBox ~= nil, "input box should exist")
		assert(disKeybindButton ~= nil, "keybind button should exist")
		assert(disDropdownButton ~= nil and disDropdownLabel ~= nil, "dropdown visuals should exist")
		assert(disColorSwatch ~= nil, "color swatch should exist")
		local function assertRowMuted(handle, label)
			local root = handle.Instance
			assertNear(root.BackgroundTransparency, disTheme.DisabledControlTransparency, label .. " root should be muted")
			local title = root:FindFirstChild("Title")
			local desc = root:FindFirstChild("Desc")
			assert(title ~= nil and sameColor(title.TextColor3, disTheme.DisabledText), label .. " title color should be muted")
			assertNear(title.TextTransparency, disTheme.DisabledTextTransparency, label .. " title transparency should be muted")
			assert(desc ~= nil and sameColor(desc.TextColor3, disTheme.DisabledText), label .. " desc color should be muted")
			assertNear(desc.TextTransparency, disTheme.DisabledTextTransparency, label .. " desc transparency should be muted")
		end
		local function assertRowEnabled(handle, label)
			local root = handle.Instance
			if sameColor(root.BackgroundColor3, disTheme.ControlColor) then
				assertNear(root.BackgroundTransparency, disTheme.ControlTransparency, label .. " root should be restored")
			else
				assert(sameColor(root.BackgroundColor3, disTheme.Accent) and root.BackgroundTransparency == 1, label .. " flat row should rest transparent")
			end
			local title = root:FindFirstChild("Title")
			local desc = root:FindFirstChild("Desc")
			assert(title ~= nil and sameColor(title.TextColor3, disTheme.TextPrimary), label .. " title color should be restored")
			assertNear(title.TextTransparency, disTheme.TextPrimaryTransparency, label .. " title transparency should be restored")
			assert(desc ~= nil and sameColor(desc.TextColor3, disTheme.TextSecondary), label .. " desc color should be restored")
			assertNear(desc.TextTransparency, disTheme.TextSecondaryTransparency, label .. " desc transparency should be restored")
		end
		local disHandles = {
			{ disButton, "button" },
			{ disToggle, "toggle" },
			{ disSlider, "slider" },
			{ disInput, "input" },
			{ disKeybind, "keybind" },
			{ disDropdown, "dropdown" },
			{ disColor, "color picker" },
		}
		for _, entry in ipairs(disHandles) do
			assertRowMuted(entry[1], "disabled " .. entry[2])
		end
		assert(disButtonOverlay.Active == false and math.abs(disButton.Instance.BackgroundTransparency - disTheme.DisabledControlTransparency) <= 0.001, "disabled button should hide overlay and be muted")
		assert(disToggleOverlay.Active == false, "disabled toggle overlay should be inactive")
		assert(sameColor(disToggleTrack.BackgroundColor3, disTheme.ControlColor) and math.abs(disToggleTrack.BackgroundTransparency - disTheme.DisabledControlTransparency) <= 0.001, "disabled toggle track should be muted")
		assert(sameColor(disToggleKnob.BackgroundColor3, disTheme.DisabledText) and math.abs(disToggleKnob.BackgroundTransparency - disTheme.DisabledTextTransparency) <= 0.001, "disabled toggle knob should be muted")
		assert(disSliderOverlay.Active == false, "disabled slider overlay should be inactive")
		assert(sameColor(disSliderFill.BackgroundColor3, disTheme.DisabledText) and math.abs(disSliderFill.BackgroundTransparency - disTheme.DisabledIconTransparency) <= 0.001, "disabled slider fill should be muted")
		assert(sameColor(disSliderKnob.BackgroundColor3, disTheme.DisabledText) and math.abs(disSliderKnob.BackgroundTransparency - disTheme.DisabledTextTransparency) <= 0.001, "disabled slider knob should be muted")
		assert(sameColor(disSliderTrack.BackgroundColor3, disTheme.TrackColor) and math.abs(disSliderTrack.BackgroundTransparency - disTheme.DisabledControlTransparency) <= 0.001, "disabled slider track should be muted")
		assert(sameColor(disSliderLabel.TextColor3, disTheme.DisabledText) and math.abs(disSliderLabel.TextTransparency - disTheme.DisabledTextTransparency) <= 0.001 and disSliderLabel.Text == "40%", "disabled slider label should be muted and synced")
		assert(disInputBox.Active == false and disInputBox.TextEditable == false, "disabled input box should be inactive and read-only")
		assert(sameColor(disInputBox.BackgroundColor3, disTheme.ControlColor) and math.abs(disInputBox.BackgroundTransparency - disTheme.DisabledControlTransparency) <= 0.001, "disabled input background should be muted")
		assert(sameColor(disInputBox.TextColor3, disTheme.DisabledText) and math.abs(disInputBox.TextTransparency - disTheme.DisabledTextTransparency) <= 0.001, "disabled input text should be muted")
		assert(disKeybindButton.Active == false, "disabled keybind button should be inactive")
		assert(sameColor(disKeybindButton.BackgroundColor3, disTheme.ControlColor) and math.abs(disKeybindButton.BackgroundTransparency - disTheme.DisabledControlTransparency) <= 0.001, "disabled keybind background should be muted")
		assert(sameColor(disKeybindButton.TextColor3, disTheme.DisabledText) and math.abs(disKeybindButton.TextTransparency - disTheme.DisabledTextTransparency) <= 0.001 and disKeybindButton.Text == "F1", "disabled keybind text should be muted and synced")
		assert(disDropdownButton.Active == false, "disabled dropdown button should be inactive")
		assert(sameColor(disDropdownButton.BackgroundColor3, disTheme.ControlColor) and math.abs(disDropdownButton.BackgroundTransparency - disTheme.DisabledControlTransparency) <= 0.001, "disabled dropdown background should be muted")
		assert(sameColor(disDropdownLabel.TextColor3, disTheme.DisabledText) and math.abs(disDropdownLabel.TextTransparency - disTheme.DisabledTextTransparency) <= 0.001 and disDropdownLabel.Text == "Alpha", "disabled dropdown label should be muted and synced")
		if disDropdownChevron ~= nil then
			assert(sameColor(disDropdownChevron.ImageColor3, disTheme.DisabledText) and math.abs(disDropdownChevron.ImageTransparency - disTheme.DisabledIconTransparency) <= 0.001, "disabled dropdown chevron should be muted")
		end
		assert(disColorSwatch.Active == false and math.abs(disColorSwatch.BackgroundTransparency - disTheme.DisabledControlTransparency) <= 0.001, "disabled color swatch should be muted")
		assert(sameColor(disColorSwatch.BackgroundColor3, disTheme.DisabledText) == false and sameColor(disColorSwatch.BackgroundColor3, Color3.fromRGB(120, 120, 120)), "disabled color swatch should keep its color")

		-- Disabled blocks pointer, touch and keyboard interaction.
		local blockedInput = { UserInputType = Enum.UserInputType.MouseButton1, Position = Vector3.new(0, 0, 0), KeyCode = Enum.KeyCode.Unknown }
		activateButton(disButtonOverlay)
		invokeSignal(disButtonOverlay.InputBegan, blockedInput)
		invokeSignal(disButtonOverlay.MouseEnter, blockedInput)
		invokeSignal(disButtonOverlay.MouseLeave, blockedInput)
		task.wait(0.05)
		assert(disButtonHits == 0, "disabled button should ignore clicks and hover")
		assert(math.abs(disButton.Instance.BackgroundTransparency - disTheme.DisabledControlTransparency) <= 0.001, "disabled button hover should not change background")
		activateButton(disToggleOverlay)
		invokeSignal(disToggleOverlay.InputBegan, { UserInputType = Enum.UserInputType.Touch, Position = Vector3.new(4, 4, 0), KeyCode = Enum.KeyCode.Unknown })
		invokeSignal(disToggleOverlay.MouseEnter, blockedInput)
		invokeSignal(disToggleOverlay.MouseLeave, blockedInput)
		assert(disToggle:Get() == false and disToggleHits == 0, "disabled toggle should ignore pointer, touch and hover")
		invokeSignal(disSliderOverlay.InputBegan, blockedInput)
		invokeSignal(disSliderOverlay.InputBegan, { UserInputType = Enum.UserInputType.Touch, Position = Vector3.new(10, 10, 0), KeyCode = Enum.KeyCode.Unknown })
		assert(disSlider:Get() == 40 and disSliderHits == 0 and disSliderChanges == 0, "disabled slider should ignore drag input")
		activateButton(disDropdownButton)
		assert(focusWin.Overlay:IsOpen() == false and disDropdownHits == 0, "disabled dropdown should not open popover")
		activateButton(disColorSwatch)
		assert(focusWin.Overlay:IsOpen() == false and disColorHits == 0, "disabled color picker should not open popover")
		activateButton(disKeybindButton)
		assert(focusWin.CapturingKey == false and disKeybind:Get() == "F1" and disKeybindHits == 0, "disabled keybind should not start capture")
		focusWin:_SetFocus(disButtonItem)
		assert(pressKey(Enum.KeyCode.Return), "could not press Return on disabled button")
		assert(disButtonHits == 0, "disabled button should ignore keyboard activation")
		focusWin:_BlurFocus()
		focusWin:_SetFocus(disToggleItem)
		assert(pressKey(Enum.KeyCode.Space), "could not press Space on disabled toggle")
		assert(disToggle:Get() == false and disToggleHits == 0, "disabled toggle should ignore keyboard activation")
		focusWin:_BlurFocus()
		focusWin:_SetFocus(disSliderItem)
		assert(pressKey(Enum.KeyCode.Right), "could not press Right on disabled slider")
		assert(disSlider:Get() == 40 and disSliderHits == 0, "disabled slider should ignore keyboard adjustment")
		focusWin:_BlurFocus()
		focusWin:_SetFocus(disInputItem)
		assert(pressKey(Enum.KeyCode.Return), "could not press Return on disabled input")
		task.wait(0.05)
		assert(userInputService:GetFocusedTextBox() ~= disInputBox, "disabled input should not capture TextBox focus")
		focusWin:_BlurFocus()
		focusWin:_SetFocus(disKeybindItem)
		assert(pressKey(Enum.KeyCode.Return), "could not press Return on disabled keybind")
		assert(focusWin.CapturingKey == false, "disabled keybind should ignore keyboard activation")
		focusWin:_BlurFocus()
		focusWin:_SetFocus(disHeaderItem)
		assert(pressKey(Enum.KeyCode.Tab), "could not press Tab from disabled section header")
		assert(focusWin._fCur == focusCloseItem, "Tab should skip disabled focus items and move to the tail CloseButton")
		assert(pressKey(Enum.KeyCode.Tab), "could not press Tab from CloseButton after disabled section header")
		assert(focusWin._fCur == tabOneItem, "second Tab should skip disabled focus items and wrap to the first focusable item")
		focusWin:_BlurFocus()

		-- Programmatic API keeps updating state and visuals while disabled.
		disToggle:Set(true)
		assert(disToggle:Get() == true and disToggleChanges == 1 and disToggleHits == 0, "disabled toggle should accept programmatic Set")
		assert(sameColor(disToggleTrack.BackgroundColor3, disTheme.ControlColor) and math.abs(disToggleTrack.BackgroundTransparency - disTheme.DisabledControlTransparency) <= 0.001, "disabled toggle track should stay muted after programmatic Set")
		assert(sameColor(disToggleKnob.BackgroundColor3, disTheme.DisabledText) and math.abs(disToggleKnob.BackgroundTransparency - disTheme.DisabledTextTransparency) <= 0.001, "disabled toggle knob should stay muted after programmatic Set")
		disSlider:Set(75)
		assert(disSlider:Get() == 75 and disSliderChanges == 1 and disSliderHits == 0, "disabled slider should accept programmatic Set")
		assert(disSliderLabel.Text == "75%" and math.abs(disSliderFill.Size.X.Offset - 105) < 0.01, "disabled slider UI should sync on programmatic Set")
		assert(sameColor(disSliderFill.BackgroundColor3, disTheme.DisabledText) and math.abs(disSliderFill.BackgroundTransparency - disTheme.DisabledIconTransparency) <= 0.001, "disabled slider fill should stay muted after programmatic Set")
		disInput:Set("hello")
		assert(disInput:Get() == "hello" and disInputBox.Text == "hello" and disInputChanges == 1 and disInputHits == 0, "disabled input should accept programmatic Set")
		assert(disInputBox.TextEditable == false and disInputBox.Active == false, "programmatic input Set should keep TextBox disabled")
		disKeybind:Set("F4")
		assert(disKeybind:Get() == "F4" and disKeybindButton.Text == "F4" and disKeybindChanges == 1 and disKeybindHits == 0, "disabled keybind should accept programmatic Set")
		assert(sameColor(disKeybindButton.TextColor3, disTheme.DisabledText), "programmatic keybind Set should keep muted text")
		disDropdown:Set("Beta")
		assert(disDropdown:Get() == "Beta" and disDropdownLabel.Text == "Beta" and disDropdownChanges == 1 and disDropdownHits == 0, "disabled dropdown should accept programmatic Set")
		disDropdown:Refresh({ "Gamma", "Delta" })
		assert(disDropdown:Get() == "Gamma" and disDropdownLabel.Text == "Gamma" and disDropdownChanges == 2 and disDropdownHits == 0, "disabled dropdown should accept programmatic Refresh")
		assert(sameColor(disDropdownLabel.TextColor3, disTheme.DisabledText) and math.abs(disDropdownLabel.TextTransparency - disTheme.DisabledTextTransparency) <= 0.001, "programmatic dropdown Refresh should keep muted label")
		disColor:Set(Color3.fromRGB(10, 20, 30))
		assert(disColorChanges == 1 and disColorHits == 0, "disabled color picker should accept programmatic Set")
		assert(sameColor(disColorSwatch.BackgroundColor3, disColor:Get()), "disabled color swatch should show programmatic color")
		assert(not sameColor(disColorSwatch.BackgroundColor3, Color3.fromRGB(120, 120, 120)), "disabled color swatch should change from initial color")
		assert(math.abs(disColorSwatch.BackgroundTransparency - disTheme.DisabledControlTransparency) <= 0.001, "disabled color swatch should stay muted")
		for _, entry in ipairs(disHandles) do
			assertRowMuted(entry[1], "disabled after programmatic " .. entry[2])
		end

		-- SetDisabled(false) restores visuals and preserves state.
		for _, handle in ipairs({ disButton, disToggle, disSlider, disInput, disKeybind, disDropdown, disColor }) do
			handle:SetDisabled(false)
			assert(handle:GetDisabled() == false, "SetDisabled(false) should re-enable control")
		end
		for _, entry in ipairs(disHandles) do
			assertRowEnabled(entry[1], "reenabled " .. entry[2])
		end
		assert(disButtonOverlay.Active == true and sameColor(disButton.Instance.BackgroundColor3, disTheme.ControlColor) and math.abs(disButton.Instance.BackgroundTransparency - disTheme.ControlTransparency) <= 0.001, "reenabled button should restore overlay and surface")
		assert(disToggleOverlay.Active == true, "reenabled toggle overlay should be active")
		assert(sameColor(disToggleTrack.BackgroundColor3, disTheme.Accent) and disToggleTrack.BackgroundTransparency == 0, "reenabled checked toggle track should use accent")
		assert(sameColor(disToggleKnob.BackgroundColor3, disTheme.OnAccent) and disToggleKnob.BackgroundTransparency == 0, "reenabled checked toggle knob should use OnAccent")
		assert(disSliderOverlay.Active == true, "reenabled slider overlay should be active")
		assert(sameColor(disSliderFill.BackgroundColor3, disTheme.Accent) and disSliderFill.BackgroundTransparency == 0, "reenabled slider fill should use accent")
		assert(sameColor(disSliderKnob.BackgroundColor3, disTheme.Accent) and disSliderKnob.BackgroundTransparency == 0, "reenabled slider knob should use accent")
		assert(sameColor(disSliderTrack.BackgroundColor3, disTheme.TrackColor) and math.abs(disSliderTrack.BackgroundTransparency - disTheme.TrackTransparency) <= 0.001, "reenabled slider track should be restored")
		assert(sameColor(disSliderLabel.TextColor3, disTheme.TextSecondary) and math.abs(disSliderLabel.TextTransparency - disTheme.TextSecondaryTransparency) <= 0.001 and disSliderLabel.Text == "75%", "reenabled slider label should be restored")
		assert(disInputBox.Active == true and disInputBox.TextEditable == true and disInputBox.Text == "hello", "reenabled input should restore TextBox and value")
		assert(math.abs(disInputBox.BackgroundTransparency - disTheme.ControlTransparency) <= 0.001 and sameColor(disInputBox.TextColor3, disTheme.TextPrimary) and math.abs(disInputBox.TextTransparency - disTheme.TextPrimaryTransparency) <= 0.001, "reenabled input visuals should be restored")
		assert(disKeybindButton.Active == true and disKeybindButton.Text == "F4", "reenabled keybind should restore button and value")
		assert(math.abs(disKeybindButton.BackgroundTransparency - disTheme.ControlTransparency) <= 0.001 and sameColor(disKeybindButton.TextColor3, disTheme.TextPrimary) and math.abs(disKeybindButton.TextTransparency - disTheme.TextPrimaryTransparency) <= 0.001, "reenabled keybind visuals should be restored")
		assert(disDropdownButton.Active == true and disDropdownLabel.Text == "Gamma", "reenabled dropdown should restore button and value")
		assert(math.abs(disDropdownButton.BackgroundTransparency - disTheme.ControlTransparency) <= 0.001 and sameColor(disDropdownLabel.TextColor3, disTheme.TextPrimary) and math.abs(disDropdownLabel.TextTransparency - disTheme.TextPrimaryTransparency) <= 0.001, "reenabled dropdown visuals should be restored")
		assert(disColorSwatch.Active == true and disColorSwatch.BackgroundTransparency == 0, "reenabled color swatch should be active and opaque")
		for _, item in ipairs({ disButtonItem, disToggleItem, disSliderItem, disInputItem, disKeybindItem }) do
			assert(item.d == false and focusWin:_IsFocusable(item) == true, "reenabled control focus item should return to Tab cycle")
		end

		-- Disabling a focused control blurs it and hides the focus ring.
		for _, entry in ipairs({
			{ disButton, disButtonItem, "button" },
			{ disToggle, disToggleItem, "toggle" },
			{ disSlider, disSliderItem, "slider" },
			{ disInput, disInputItem, "input" },
			{ disKeybind, disKeybindItem, "keybind" },
		}) do
			local handle = entry[1]
			local item = entry[2]
			local label = entry[3]
			focusWin:_SetFocus(item)
			assert(focusWin._fCur == item, "focus should be set on " .. label .. " before disabling")
			handle:SetDisabled(true)
			assert(focusWin._fCur == nil, "disabling focused " .. label .. " should clear focus")
			assert(focusWin._fStroke.Enabled == false and focusWin._fStroke.Parent == focusWin.Root, "disabling focused " .. label .. " should hide focus ring")
			assert(item.d == true and focusWin:_IsFocusable(item) == false, "disabled " .. label .. " focus item should not be focusable")
			handle:SetDisabled(false)
			assert(item.d == false and focusWin:_IsFocusable(item) == true, "reenabled " .. label .. " focus item should be focusable")
		end

		-- Re-enabled controls respond to pointer and keyboard again.
		activateButton(disButtonOverlay)
		assert(disButtonHits == 1, "reenabled button should fire Callback on click")
		focusWin:_SetFocus(disToggleItem)
		assert(pressKey(Enum.KeyCode.Space), "could not toggle reenabled toggle with Space")
		assert(disToggle:Get() == false and disToggleHits == 1, "reenabled toggle should toggle with Space")
		focusWin:_SetFocus(disSliderItem)
		assert(pressKey(Enum.KeyCode.Right), "could not step reenabled slider with Right")
		assert(disSlider:Get() == 80 and disSliderHits == 1 and disSliderLabel.Text == "80%", "reenabled slider should step with Right")
		activateButton(disDropdownButton)
		assert(focusWin.Overlay:IsOpen() == true, "reenabled dropdown should open popover")
		disDropdown:SetDisabled(true)
		assert(focusWin.Overlay:IsOpen() == false, "disabling dropdown should close popover")
		assert(disDropdown:Get() == "Gamma", "dropdown disabled should preserve value")
		disDropdown:SetDisabled(false)
		activateButton(disColorSwatch)
		assert(focusWin.Overlay:IsOpen() == true, "reenabled color picker should open popover")
		disColor:SetDisabled(true)
		assert(focusWin.Overlay:IsOpen() == false, "disabling color picker should close popover")
		assert(disColorSwatch.Active == false, "disabled color swatch should be inactive")
		disColor:SetDisabled(false)
		assert(disColorSwatch.Active == true, "reenabled color swatch should be active")
		focusWin:_SetFocus(disInputItem)
		local inputHitsBefore = disInputHits
		local inputChangesBefore = disInputChanges
		assert(pressKey(Enum.KeyCode.Return), "could not capture input TextBox with Return")
		task.wait(0.05)
		assert(userInputService:GetFocusedTextBox() == disInputBox, "Return on focused input should capture TextBox")
		disInputBox.Text = "typed"
		pcall(function()
			disInputBox:ReleaseFocus()
		end)
		task.wait(0.05)
		assert(disInput:Get() == "typed", "FocusLost should commit typed input text")
		assert(disInputHits == inputHitsBefore + 1 and disInputChanges == inputChangesBefore + 1, "FocusLost should commit pending text once")
		pcall(function()
			disInputBox:ReleaseFocus()
		end)
		task.wait(0.05)
		assert(disInputHits == inputHitsBefore + 1 and disInputChanges == inputChangesBefore + 1, "releasing same text should not fire extra callbacks")
		focusWin:_SetFocus(disInputItem)
		assert(pressKey(Enum.KeyCode.Space), "could not capture input TextBox with Space")
		task.wait(0.05)
		assert(userInputService:GetFocusedTextBox() == disInputBox, "Space on focused input should capture TextBox")
		disInputBox.Text = "pending"
		local pendingHits = disInputHits
		local pendingChanges = disInputChanges
		disInput:SetDisabled(true)
		task.wait(0.05)
		assert(userInputService:GetFocusedTextBox() ~= disInputBox, "disabling focused input should release TextBox")
		assert(disInput:Get() == "pending", "disabling focused input should commit pending text")
		assert(disInputHits == pendingHits + 1 and disInputChanges == pendingChanges + 1, "pending text should commit once when disabling")
		assert(disInputBox.Active == false and disInputBox.TextEditable == false, "disabled input should deactivate TextBox")
		assert(focusWin._fCur == nil, "disabling focused input should clear focus")
		disInput:SetDisabled(false)
		assert(disInputBox.Active == true and disInputBox.TextEditable == true, "reenabled input should reactivate TextBox")

		-- Keybind keyboard activation, cancel, clear and runtime disable.
		local kbHits = disKeybindHits
		focusWin:_SetFocus(disKeybindItem)
		assert(pressKey(Enum.KeyCode.Return), "could not start keybind capture with Return")
		assert(focusWin.CapturingKey == true, "Return on focused keybind should start capture")
		assert(string.find(disKeybindButton.Text, "Press a key", 1, true) == 1, "capturing keybind should show prompt")
		assert(focusWin._fCur == disKeybindItem and focusWin._fStroke.Parent == disKeybind.Instance, "focus ring should stay on capturing keybind")
		assert(pressKey(Enum.KeyCode.G), "could not press G during keybind capture")
		assert(disKeybind:Get() == "G" and disKeybindHits == kbHits + 1 and focusWin.CapturingKey == false, "G should commit keybind")
		assert(disKeybindButton.Text == "G", "keybind button should show committed key")
		assert(focusWin._fCur == disKeybindItem and focusWin._fStroke.Parent == disKeybind.Instance and focusWin._fStroke.Enabled == true, "focus ring should stay after keybind commit")
		kbHits = disKeybindHits
		assert(pressKey(Enum.KeyCode.Return), "could not restart keybind capture with Return")
		assert(focusWin.CapturingKey == true, "Return should restart keybind capture")
		assert(pressKey(Enum.KeyCode.Escape), "could not cancel keybind capture with Escape")
		assert(disKeybind:Get() == "G" and disKeybindHits == kbHits and focusWin.CapturingKey == false, "Escape should cancel keybind capture without commit")
		assert(focusWin._fCur == disKeybindItem and focusWin._fStroke.Parent == disKeybind.Instance, "focus ring should stay after keybind cancel")
		kbHits = disKeybindHits
		assert(pressKey(Enum.KeyCode.Return), "could not restart keybind capture for clear")
		assert(focusWin.CapturingKey == true, "Return should start keybind capture before clear")
		assert(pressKey(Enum.KeyCode.Backspace), "could not clear keybind with Backspace")
		assert(disKeybind:Get() == nil and disKeybindButton.Text == "None" and disKeybindHits == kbHits + 1 and focusWin.CapturingKey == false, "Backspace should clear keybind")
		assert(focusWin._fCur == disKeybindItem and focusWin._fStroke.Parent == disKeybind.Instance, "focus ring should stay after keybind clear")
		kbHits = disKeybindHits
		assert(pressKey(Enum.KeyCode.Return), "could not restart keybind capture for Delete")
		assert(focusWin.CapturingKey == true, "Return should start keybind capture before Delete")
		assert(pressKey(Enum.KeyCode.Delete), "could not press Delete during keybind capture")
		assert(disKeybind:Get() == nil and disKeybindHits == kbHits and focusWin.CapturingKey == false, "Delete on empty keybind should not fire Callback")
		assert(focusWin._fCur == disKeybindItem and focusWin._fStroke.Parent == disKeybind.Instance, "focus ring should stay after Delete clear")
		kbHits = disKeybindHits
		assert(pressKey(Enum.KeyCode.Return), "could not start keybind capture before disabling")
		assert(focusWin.CapturingKey == true, "keybind capture should be active before disable")
		disKeybind:SetDisabled(true)
		assert(focusWin.CapturingKey == false, "SetDisabled(true) during capture should cancel keybind capture")
		assert(disKeybind:Get() == nil and disKeybindHits == kbHits, "cancelled capture by disable must not commit")
		assert(focusWin._fCur == nil and focusWin._fStroke.Enabled == false, "disabling capturing keybind should blur focus")
		assert(pressKey(Enum.KeyCode.F5), "could not press F5 while keybind is disabled")
		assert(disKeybind:Get() == nil and disKeybindHits == kbHits, "disabled keybind should ignore keys")
		activateButton(disKeybindButton)
		assert(focusWin.CapturingKey == false, "disabled keybind should not start capture on click")
		focusWin:_SetFocus(disKeybindItem)
		assert(pressKey(Enum.KeyCode.Return), "could not press Return on disabled keybind")
		assert(focusWin.CapturingKey == false, "disabled keybind should not start capture via keyboard")
		focusWin:_BlurFocus()
		disKeybind:SetDisabled(false)
		focusWin:_SetFocus(disKeybindItem)
		assert(pressKey(Enum.KeyCode.Space), "could not restart keybind capture with Space")
		assert(focusWin.CapturingKey == true, "reenabled keybind should start capture with Space")
		assert(pressKey(Enum.KeyCode.Escape), "could not cancel keybind capture after re-enable")
		assert(focusWin.CapturingKey == false, "Escape should cancel keybind capture after re-enable")
		focusWin:_BlurFocus()

		-- Destroyed disabled controls become safe no-ops.
		disabledSection:Destroy()
		assert(focusWin._fCur == nil, "destroying disabled section should clear focus")
		assert(#focusWin._fItems == 12, "destroying disabled section should remove its focus items")
		for _, entry in ipairs(disHandles) do
			local handle = entry[1]
			local label = entry[2]
			assert(handle:GetDisabled() == false, "destroyed " .. label .. " GetDisabled should be false")
			local ok, err = pcall(function()
				handle:SetDisabled(true)
				assert(handle:GetDisabled() == false, "destroyed " .. label .. " should stay enabled after SetDisabled")
				handle:SetDisabled(false)
			end)
			assert(ok, "destroyed " .. label .. " SetDisabled/GetDisabled should not error: " .. tostring(err))
		end

		-- Dialog disabled buttons keep variant visuals and ignore clicks.
		local dialogCalls = { 0, 0, 0, 0 }
		local disabledDialog = Frequency:Dialog({
			Title = "Disabled Dialog",
			Content = "Disabled buttons",
			Buttons = {
				{ Title = "Accent Disabled", Variant = "Accent", Disabled = true, Callback = function() dialogCalls[1] += 1 end },
				{ Title = "Danger Disabled", Variant = "Danger", Disabled = true, Callback = function() dialogCalls[2] += 1 end },
				{ Title = "Default Disabled", Disabled = true, Callback = function() dialogCalls[3] += 1 end },
				{ Title = "Enabled", Variant = "Accent", Callback = function() dialogCalls[4] += 1 end },
			},
		})
		assert(disabledDialog ~= nil and disabledDialog.Instance ~= nil and disabledDialog.Instance.Parent ~= nil, "disabled dialog fixture should open")
		local dialogButtons = disabledDialog.Instance:FindFirstChild("Buttons")
		assert(dialogButtons ~= nil, "dialog should have Buttons frame")
		local dlgAccent = dialogButtons:FindFirstChild("Button1")
		local dlgDanger = dialogButtons:FindFirstChild("Button2")
		local dlgDefault = dialogButtons:FindFirstChild("Button3")
		local dlgEnabled = dialogButtons:FindFirstChild("Button4")
		assert(dlgAccent ~= nil and dlgDanger ~= nil and dlgDefault ~= nil and dlgEnabled ~= nil, "dialog buttons should be named Button1..Button4")
		for _, entry in ipairs({ { dlgAccent, "accent" }, { dlgDanger, "danger" }, { dlgDefault, "default" } }) do
			local button = entry[1]
			local label = entry[2]
			assert(button.Active == false, "disabled dialog " .. label .. " button should be inactive")
			assert(sameColor(button.TextColor3, disTheme.DisabledText), "disabled dialog " .. label .. " text color should be muted")
			assertNear(button.TextTransparency, disTheme.DisabledTextTransparency, "disabled dialog " .. label .. " text transparency should be muted")
			assertNear(button.BackgroundTransparency, disTheme.DisabledControlTransparency, "disabled dialog " .. label .. " background should be muted")
		end
		assert(sameColor(dlgAccent.BackgroundColor3, disTheme.Accent), "disabled accent dialog button should keep accent variant color")
		assert(sameColor(dlgDanger.BackgroundColor3, disTheme.ErrorFill), "disabled danger dialog button should keep danger variant color")
		assert(sameColor(dlgDefault.BackgroundColor3, disTheme.ControlColor), "disabled default dialog button should keep default variant color")
		activateButton(dlgAccent)
		activateButton(dlgDanger)
		activateButton(dlgDefault)
		assert(dialogCalls[1] == 0 and dialogCalls[2] == 0 and dialogCalls[3] == 0, "disabled dialog buttons should not fire Callback")
		assert(disabledDialog.Instance.Parent ~= nil, "disabled dialog buttons should not close the dialog")
		activateButton(dlgEnabled)
		assert(dialogCalls[4] == 1, "enabled dialog button should fire Callback")
		assert(disabledDialog.Instance.Parent == nil, "enabled dialog button should close the dialog")

		-- CloseButton is the last Tab item and closes with Return or Space.
		focusWin:_SetFocus(focusCloseItem)
		assert(pressKey(Enum.KeyCode.Return), "could not press Return on close button")
		assert(focusWin:IsOpen() == false, "Return on close button should close window")
		assert(focusWin._fCur == nil and focusWin._fStroke.Enabled == false and focusWin._fStroke.Parent == focusWin.Root, "Return close should clear focus and hide ring")
		focusWin:Open()
		focusWin:_SetFocus(focusCloseItem)
		assert(pressKey(Enum.KeyCode.Space), "could not press Space on close button")
		assert(focusWin:IsOpen() == false, "Space on close button should close window")
		assert(focusWin._fCur == nil, "Space close should clear focus")

		focusWin:Destroy()
		assert(#Frequency.windows == 0, "focus test window should be destroyed")
	end

	local function runMultiWindowTests()
		-- Multi-window activation, pointer raising and promotion.
		local userInputService = game:GetService("UserInputService")
		local getconnections = getExecutorFunction("getconnections")
		assert(getconnections ~= nil, "multi-window tests need getconnections")
		local camera = workspace.CurrentCamera
		local viewport = camera ~= nil and camera.ViewportSize or Vector2.new(800, 600)
		local vw = math.max(240, viewport.X)
		local vh = math.max(200, viewport.Y)
		local rootW = math.min(140, math.max(40, math.floor((vw - 140) / 2)))
		local rootH = math.min(120, math.max(60, vh - 100))

		local function findWindowItem(win, visual)
			for _, focusItem in ipairs(win._fItems) do
				if focusItem.v == visual then
					return focusItem
				end
			end
			return nil
		end
		local function makeWindow(title)
			local win = Frequency:CreateWindow({
				Title = title,
				OpenButton = false,
				ToggleKey = false,
				LowPower = true,
			})
			local tab = win:Tab({ Title = title .. " Tab" })
			local section = tab:Section({ Title = title .. " Section", Opened = true })
			local button = section:Button({ Title = title .. " Button" })
			local item = findWindowItem(win, button.Instance)
			assert(item ~= nil, title .. " button focus item should register")
			return win, button, item
		end
		local function firePointer(x, y, touch, gameProcessed)
			local okConns, connections = pcall(getconnections, userInputService.InputBegan)
			assert(okConns and type(connections) == "table" and #connections > 0, "could not read InputBegan connections for pointer test")
			local input = {
				UserInputType = touch and Enum.UserInputType.Touch or Enum.UserInputType.MouseButton1,
				Position = Vector3.new(x, y, 0),
				KeyCode = Enum.KeyCode.Unknown,
			}
			local invoked = 0
			for _, connection in ipairs(connections) do
				local callback = connection.Function or connection.func
				if type(callback) == "function" then
					local ok, err = pcall(callback, input, gameProcessed == true)
					assert(ok, "pointer InputBegan callback failed: " .. tostring(err))
					invoked += 1
				end
			end
			task.wait(0.05)
			assert(invoked > 0, "pointer input should reach InputBegan listeners")
			return invoked
		end

		local winA, buttonA, itemA = makeWindow("Multi A")
		local winB, buttonB, itemB = makeWindow("Multi B")
		assert(winA:IsOpen() == false and winB:IsOpen() == false, "multi-window fixtures should start closed")
		assert(#Frequency.windows == 2, "multi-window fixtures should be registered")

		winA:Open()
		assert(winA:IsOpen() == true and winA.Instance.DisplayOrder == 99, "winA should open active at DisplayOrder 99")
		winA:_SetFocus(itemA)
		assert(winA._fCur == itemA, "winA button should take focus")
		winB:Open()
		assert(winB:IsOpen() == true and winB.Instance.DisplayOrder == 99, "winB should become active at DisplayOrder 99")
		assert(winA.Instance.DisplayOrder == 10, "previous active winA should drop to DisplayOrder 10")
		assert(winA._fCur == nil, "opening winB should blur winA control focus")
		assert(winA._fStroke.Enabled == false and winA._fStroke.Parent == winA.Root, "opening winB should hide winA focus ring")
		assert(winB._fCur == nil, "winB should start without control focus")

		winA:Close()
		assert(winA:IsOpen() == false and winA.Instance.DisplayOrder == 10, "closing inactive winA should keep it at DisplayOrder 10")
		assert(winB:IsOpen() == true and winB.Instance.DisplayOrder == 99, "closing inactive winA should not change active winB")
		winB:_SetFocus(itemB)
		winA:Open()
		assert(winA.Instance.DisplayOrder == 99 and winB.Instance.DisplayOrder == 10, "reopening winA should activate it")
		assert(winB._fCur == nil and winB._fStroke.Enabled == false and winB._fStroke.Parent == winB.Root, "reopening winA should clear winB focus")
		assert(winA._fCur == nil, "reopened winA should start without focus")

		winA.Root.Size = UDim2.fromOffset(rootW, rootH)
		winA.Root.Position = UDim2.fromOffset(10, 10)
		winB.Root.Size = UDim2.fromOffset(rootW, rootH)
		winB.Root.Position = UDim2.fromOffset(10 + rootW + 10, 10)
		task.wait(0.1)
		local posA, sizeA = winA.Root.AbsolutePosition, winA.Root.AbsoluteSize
		local posB, sizeB = winB.Root.AbsolutePosition, winB.Root.AbsoluteSize
		assert(sizeA.X > 0 and sizeA.Y > 0 and sizeB.X > 0 and sizeB.Y > 0, "window roots should have measurable bounds")
		local cxA, cyA = posA.X + sizeA.X * 0.5, posA.Y + sizeA.Y * 0.5
		local cxB, cyB = posB.X + sizeB.X * 0.5, posB.Y + sizeB.Y * 0.5
		assert(cxB > posA.X + sizeA.X, "test windows should not overlap")

		winA:_SetFocus(itemA)
		firePointer(cxB, cyB, false, true)
		assert(winB.Instance.DisplayOrder == 99 and winA.Instance.DisplayOrder == 10, "click on winB should activate it even with gameProcessed")
		assert(winA._fCur == nil, "pointer activation should blur previous window focus")
		assert(winB._fCur == nil, "pointer activation should not move control focus")
		winB:_SetFocus(itemB)
		firePointer(cxB, cyB, false, true)
		assert(winB.Instance.DisplayOrder == 99 and winA.Instance.DisplayOrder == 10, "click on active window should keep it active")
		assert(winB._fCur == itemB, "click on active window should preserve its control focus")
		assert(winA._fCur == nil, "inactive window focus should stay empty")
		firePointer(cxA, cyA, true, true)
		assert(winA.Instance.DisplayOrder == 99 and winB.Instance.DisplayOrder == 10, "touch on winA should activate it")
		assert(winB._fCur == nil, "touch activation should blur previous window focus")
		assert(winA._fCur == nil, "touch activation should not move control focus")
		winA:_SetFocus(itemA)
		firePointer(cxA, cyA, false, true)
		assert(winA.Instance.DisplayOrder == 99 and winA._fCur == itemA, "clicking active window should preserve focus")
		local emptyX, emptyY = vw - 2, vh - 2
		local hitA = emptyX >= posA.X and emptyX <= posA.X + sizeA.X and emptyY >= posA.Y and emptyY <= posA.Y + sizeA.Y
		local hitB = emptyX >= posB.X and emptyX <= posB.X + sizeB.X and emptyY >= posB.Y and emptyY <= posB.Y + sizeB.Y
		assert(not hitA and not hitB, "empty click point should be outside both windows")
		firePointer(emptyX, emptyY, false, true)
		assert(winA.Instance.DisplayOrder == 99 and winB.Instance.DisplayOrder == 10, "empty click should not change active window")
		assert(winA._fCur == itemA, "empty click should not change control focus")

		local savedBPos = winB.Root.Position
		winB.Root.Position = winA.Root.Position
		task.wait(0.1)
		firePointer(cxA, cyA, false, true)
		assert(winA.Instance.DisplayOrder == 99 and winB.Instance.DisplayOrder == 10, "overlapping click should keep topmost active window active")
		assert(winA._fCur == itemA, "overlapping click on active window should preserve its focus")
		winB.Root.Position = savedBPos
		task.wait(0.1)

		local layerGui = nil
		local function inspectHost(host)
			if layerGui ~= nil or host == nil then
				return
			end
			local ok, found = pcall(function()
				return host:FindFirstChild("FrequencyUIOverlay")
			end)
			if ok and found ~= nil and found:IsA("ScreenGui") then
				layerGui = found
			end
		end
		local gethui = getExecutorFunction("gethui")
		if type(gethui) == "function" then
			local ok, host = pcall(gethui)
			if ok then
				inspectHost(host)
			end
		end
		pcall(function()
			inspectHost(game:GetService("CoreGui"))
		end)
		pcall(function()
			local players = game:GetService("Players")
			if players.LocalPlayer ~= nil then
				inspectHost(players.LocalPlayer:FindFirstChild("PlayerGui"))
			end
		end)
		local guardDialog = Frequency:Dialog({
			Title = "Pointer Guard",
			Content = "Blocks pointer activation",
			Buttons = { { Title = "OK", Variant = "Accent" } },
		})
		assert(guardDialog ~= nil and guardDialog.Instance ~= nil and guardDialog.Instance.Parent ~= nil, "pointer guard dialog should open")
		if layerGui ~= nil then
			assert(layerGui.DisplayOrder == 100, "overlay layer should stay at DisplayOrder 100")
			assert(layerGui.DisplayOrder > winA.Instance.DisplayOrder, "overlay layer should stay above active windows")
		end
		assert(winA._fCur == nil, "opening dialog should blur saved window focus")
		firePointer(cxB, cyB, false, true)
		assert(winA.Instance.DisplayOrder == 99 and winB.Instance.DisplayOrder == 10, "open dialog should block pointer window activation")
		assert(winA._fCur == nil, "blocked pointer activation must not restore window focus while dialog is open")
		guardDialog:Close()
		assert(guardDialog.Instance.Parent == nil, "pointer guard dialog should close")
		assert(winA._fCur == itemA and winA._fStroke.Parent == itemA.v, "closing pointer guard dialog should restore saved window focus")
		firePointer(cxB, cyB, false, true)
		assert(winB.Instance.DisplayOrder == 99 and winA.Instance.DisplayOrder == 10, "pointer activation should resume after dialog closes")
		assert(winA._fCur == nil, "activating winB after dialog should blur winA focus")

		local winC = makeWindow("Multi C")
		winB:_SetFocus(itemB)
		winC:Open()
		assert(winC.Instance.DisplayOrder == 99 and winB.Instance.DisplayOrder == 10 and winA.Instance.DisplayOrder == 10, "opening winC should deactivate winB and leave winA inactive")
		assert(winB._fCur == nil and winB._fStroke.Enabled == false and winB._fStroke.Parent == winB.Root, "opening winC should clear winB focus")
		winC:Close()
		assert(winC:IsOpen() == false and winC.Instance.DisplayOrder == 10, "closing active winC should hide it at DisplayOrder 10")
		assert(winB.Instance.DisplayOrder == 99 and winA.Instance.DisplayOrder == 10, "closing active winC should promote most recently activated open window")
		winB:Close()
		assert(winB:IsOpen() == false and winB.Instance.DisplayOrder == 10, "closing promoted winB should deactivate it")
		assert(winA.Instance.DisplayOrder == 99, "closing winB should promote remaining open winA")

		winB:Open()
		assert(winB.Instance.DisplayOrder == 99 and winA.Instance.DisplayOrder == 10, "reopening winB should activate it")
		winA:Close()
		assert(winA:IsOpen() == false and winA.Instance.DisplayOrder == 10, "closing inactive winA should keep it inactive")
		assert(winB:IsOpen() and winB.Instance.DisplayOrder == 99, "closing inactive winA should not change active winB")
		winA:Open()
		assert(winA.Instance.DisplayOrder == 99 and winB.Instance.DisplayOrder == 10, "reopening winA should activate it")
		winB:Close()
		assert(winB:IsOpen() == false and winB.Instance.DisplayOrder == 10, "closing inactive winB should keep it inactive")
		assert(winA.Instance.DisplayOrder == 99, "closing inactive winB should not change active winA")

		winA:SetToggleKey(Enum.KeyCode.F6)
		winB:Open()
		assert(winB.Instance.DisplayOrder == 99 and winA.Instance.DisplayOrder == 10 and winA:IsOpen() == true, "winB should be active while winA remains open")
		assert(pressKey(Enum.KeyCode.F6), "could not press winA ToggleKey")
		assert(winA:IsOpen() == false, "winA ToggleKey should close winA even while another window is active")
		assert(winB:IsOpen() == true and winB.Instance.DisplayOrder == 99, "winA ToggleKey should not disturb active winB")
		assert(pressKey(Enum.KeyCode.F6), "could not press winA ToggleKey again")
		assert(winA:IsOpen() == true and winA.Instance.DisplayOrder == 99 and winB.Instance.DisplayOrder == 10, "winA ToggleKey reopen should activate winA")
		winA:SetToggleKey(false)
		winA:SetToggleKey(Enum.KeyCode.F7)
		winB:SetToggleKey(Enum.KeyCode.F7)
		assert(pressKey(Enum.KeyCode.F7), "could not press colliding ToggleKey F7")
		assert(winA:IsOpen() == false and winB:IsOpen() == true, "colliding ToggleKey should toggle only the active window")
		assert(pressKey(Enum.KeyCode.F7), "could not press colliding ToggleKey F7 again")
		assert(winA:IsOpen() == false and winB:IsOpen() == false, "colliding ToggleKey should follow the active owner after promotion")
		winA:SetToggleKey(false)
		winB:SetToggleKey(false)
		winB:Open()
		winA:Open()
		assert(winA.Instance.DisplayOrder == 99 and winB.Instance.DisplayOrder == 10, "collision test should restore active window order")

		winC:Open()
		assert(winC.Instance.DisplayOrder == 99 and winA.Instance.DisplayOrder == 10 and winB.Instance.DisplayOrder == 10, "opening winC should activate it above winA and winB")
		assert(#Frequency.windows == 3, "three windows should be registered")
		winC:Destroy()
		assert(#Frequency.windows == 2, "destroying winC should unregister it")
		assert(winA.Instance.DisplayOrder == 99 and winB.Instance.DisplayOrder == 10, "destroying active winC should promote most recently activated open window")
		winB:Destroy()
		assert(#Frequency.windows == 1, "destroying inactive winB should unregister it")
		assert(winA:IsOpen() == true and winA.Instance.DisplayOrder == 99, "destroying inactive winB should leave active winA untouched")
		winA:Destroy()
		assert(#Frequency.windows == 0, "destroying last window should leave no windows")
	end

	runDisabledTests(runFocusTests())
	runMultiWindowTests()

	-- Public entry points also accept dot syntax (Frequency is a module table).
	Frequency.RegisterIcons({ smoke_dot_icon = "rbxassetid://98755624629571" })
	local dotToast = Frequency.Notify({ Title = "Dot", Duration = 0 })
	assert(type(dotToast) == "table" and dotToast.Instance ~= nil, "Frequency.Notify dot call failed")
	dotToast:Dismiss()
	local dotDialog = Frequency.Dialog({ Title = "Dot" })
	assert(type(dotDialog) == "table" and dotDialog.Instance ~= nil, "Frequency.Dialog dot call failed")
	dotDialog:Close()
	local dotWindow = Frequency.CreateWindow({ Title = "Dot", OpenButton = false, ToggleKey = false })
	assert(dotWindow ~= nil and #Frequency.windows == 1, "Frequency.CreateWindow dot call failed")
	dotWindow:Destroy()
	assert(#Frequency.windows == 0, "dot-created window should untrack on Destroy")

	-- ToggleKey accepts key names as well as Enum.KeyCode.
	local keyWindow = Frequency:CreateWindow({ Title = "Key", ToggleKey = "F", OpenButton = false })
	assert(keyWindow.ToggleKey == Enum.KeyCode.F, "string ToggleKey should resolve to Enum.KeyCode")
	keyWindow:SetToggleKey("G")
	assert(keyWindow.ToggleKey == Enum.KeyCode.G, "SetToggleKey should resolve string key names")
	keyWindow:SetToggleKey(false)
	assert(keyWindow.ToggleKey == false, "SetToggleKey(false) should disable the toggle key")
	keyWindow:Destroy()

	-- Extended features smoke: Motion, Undo/Redo, Export/Import, Input validation, Slider input, Searchable Dropdown,
	-- Command Palette, Context Menu, Resizable/Dock, Notify history, Locale, Strict and Stats.
	local featureWindow = Frequency:CreateWindow({
		Title = "Feature Window",
		Size = UDim2.fromOffset(620, 460),
		ToggleKey = false,
		OpenButton = false,
		LowPower = true,
		Motion = "Fast",
		Undo = 10,
		Resizable = true,
		CommandPalette = "K",
	})
	assert(featureWindow ~= nil and #Frequency.windows == 1, "feature window should be registered")
	featureWindow:Open()
	local featureTab = featureWindow:Tab({ Title = "Features", Subtitle = "Extended", Icon = "sliders-horizontal" })
	local featureSection = featureTab:Section({ Title = "Component features", Opened = true })
	local inputValid = featureSection:Input({
		Title = "Validated",
		Default = "123",
		Pattern = "^%d+$",
		MaxLength = 4,
		ErrorMessage = "Digits only",
		Flag = "smoke_feature_input",
		Callback = function() end,
	})
	assert(inputValid ~= nil and inputValid.Get() == "123", "validated input default failed")
	assert(inputValid.Validate() == true and inputValid.GetError() == nil, "valid input should validate")
	inputValid.Set("12")
	assert(inputValid.Validate() == true, "digits input should validate")
	local rejectedInput = featureSection:Input({
		Title = "Rejected",
		Default = "ok",
		Pattern = "^%d+$",
		ErrorMessage = "Digits only",
		Flag = "smoke_feature_input2",
	})
	assert(rejectedInput ~= nil, "second input failed")
	rejectedInput.Box.Text = "abc"
	assert(rejectedInput.Validate() == false, "invalid input should fail validation")
	assert(rejectedInput.GetError() == "Digits only", "invalid input should expose error message")
	rejectedInput.Set("7")
	assert(rejectedInput.GetError() == nil and rejectedInput.Get() == "7", "programmatic Set should clear input error")
	local numericSlider = featureSection:Slider({
		Title = "Editable slider",
		Min = 0,
		Max = 20,
		Step = 5,
		Default = 10,
		Input = true,
		Flag = "smoke_feature_slider",
	})
	assert(numericSlider ~= nil and numericSlider.Get() == 10, "editable slider default failed")
	numericSlider.Set(15)
	assert(numericSlider.Get() == 15, "editable slider Set failed")
	local searchable = featureSection:Dropdown({
		Title = "Searchable",
		Values = { "Alpha", "Beta", "Gamma" },
		Default = "Alpha",
		Searchable = true,
		Flag = "smoke_feature_dropdown",
	})
	assert(searchable ~= nil and searchable.Get() == "Alpha", "searchable dropdown default failed")
	searchable.Set("Gamma")
	assert(searchable.Get() == "Gamma", "searchable dropdown Set failed")
	local multiDropdown = featureSection:Dropdown({
		Title = "Multi actions",
		Values = { "One", "Two", "Three" },
		Multi = true,
		Default = { "One" },
		Searchable = true,
		Actions = true,
		Flag = "smoke_feature_multi",
	})
	assert(multiDropdown ~= nil, "multi dropdown failed")
	local featureToggle = featureSection:Toggle({ Title = "Undo flag", Default = false, Flag = "smoke_feature_undo" })
	assert(featureToggle ~= nil and featureToggle.Get() == false, "feature toggle failed")

	-- Motion preset and undo/redo.
	assert(featureWindow:SetMotion("Fast") == featureWindow and featureWindow.Motion.Preset == "Fast", "SetMotion failed")
	assert(featureWindow:SetMotion("Instant") == featureWindow and featureWindow.Motion.Disabled == true, "SetMotion Instant failed")
	featureWindow:SetMotion("Default")
	featureWindow:EnableUndo(10)
	featureWindow.Store:ClearHistory()
	assert(featureWindow:CanUndo() == false, "history should start empty")
	assert(featureWindow:SetFlag("smoke_feature_undo", true) == true, "SetFlag should update store")
	assert(featureWindow:CanUndo() == true, "SetFlag should record history when enabled")
	assert(featureToggle.Get() == true, "toggle should follow store update")
	assert(featureWindow:Undo() == true, "Undo should succeed")
	assert(featureWindow:GetFlag("smoke_feature_undo") == false, "Undo should restore old value")
	assert(featureWindow:CanRedo() == true, "Redo should be available")
	assert(featureWindow:Redo() == true and featureWindow:GetFlag("smoke_feature_undo") == true, "Redo should restore new value")
	featureWindow:DisableUndo()
	assert(featureWindow:CanUndo() == false, "DisableUndo should clear history")
	featureWindow:EnableUndo(5)

	-- Undo must not fire component interaction callbacks (programmatic semantics).
	featureWindow.Store:ClearHistory()
	featureWindow:SetFlag("smoke_feature_prog", 1)
	featureWindow:SetFlag("smoke_feature_prog", 2)
	assert(featureWindow:Undo() == true and featureWindow:GetFlag("smoke_feature_prog") == 1, "Undo programmatic failed")

	-- Export/Import roundtrip and invalid import.
	local exported = featureWindow:ExportConfig()
	assert(type(exported) == "string" and #exported > 2, "ExportConfig should return JSON")
	featureWindow:SetFlag("smoke_feature_export", "before")
	local exported2 = featureWindow:ExportConfig()
	featureWindow:SetFlag("smoke_feature_export", "after")
	assert(featureWindow:ImportConfig(exported2) == true, "ImportConfig should succeed")
	assert(featureWindow:GetFlag("smoke_feature_export") == "before", "ImportConfig should restore flags")
	assert(featureWindow:ImportConfig("{bad json") == false, "invalid ImportConfig should fail")
	assert(featureWindow:ImportConfig('{"version":99,"flags":{}}') == false, "unsupported version import should fail")

	-- Command palette and commands.
	local commandRuns = 0
	local commandHandle = featureWindow:RegisterCommand({
		Title = "Smoke Command",
		Desc = "Runs the smoke command",
		Run = function() commandRuns += 1 end,
	})
	assert(commandHandle ~= nil and #featureWindow.Commands == 1, "RegisterCommand failed")
	assert(featureWindow:OpenCommandPalette() == true and featureWindow:IsCommandPaletteOpen() == true, "OpenCommandPalette failed")
	assert(featureWindow:ToggleCommandPalette() == false and featureWindow:IsCommandPaletteOpen() == false, "ToggleCommandPalette close failed")
	assert(featureWindow:ToggleCommandPalette() == true and featureWindow:IsCommandPaletteOpen() == true, "ToggleCommandPalette open failed")
	featureWindow:CloseCommandPalette()
	assert(featureWindow:IsCommandPaletteOpen() == false, "CloseCommandPalette failed")
	featureWindow:DisableCommandPalette()
	featureWindow:EnableCommandPalette("J")
	assert(featureWindow:OpenCommandPalette() == true, "OpenCommandPalette after enable failed")
	featureWindow:CloseCommandPalette()
	commandHandle.Remove()
	assert(#featureWindow.Commands == 0, "command handle Remove failed")

	-- Context menu lifecycle.
	local menuRuns = 0
	local menu = featureWindow:CreateContextMenu({
		Items = {
			{ Title = "Run", Desc = "Run action", Callback = function() menuRuns += 1 end },
			{ Title = "Disabled", Disabled = true },
		},
	})
	assert(menu ~= nil, "CreateContextMenu failed")
	menu:Open(120, 120)
	assert(menu:IsOpen() == true, "context menu did not open")
	menu:Close()
	assert(menu:IsOpen() == false, "context menu did not close")
	local bound = featureWindow:BindContextMenu(featureWindow.Panel, { Items = { { Title = "Bound" } } })
	assert(bound ~= nil and bound.Menu ~= nil, "BindContextMenu failed")
	bound.Open(100, 100)
	assert(bound.Menu:IsOpen() == true, "bound context menu did not open")
	bound.Destroy()
	assert(menuRuns == 0, "context menu callback should not run on open/close")

	-- Bounds, resize and docking.
	local bx, by, bw, bh = featureWindow:GetBounds()
	assert(type(bx) == "number" and type(by) == "number" and bw > 0 and bh > 0, "GetBounds failed")
	assert(featureWindow:SetBounds(80, 60, 640, 460) == true, "SetBounds failed")
	local sx, sy, sw, sh = featureWindow:GetBounds()
	assert(sw == 640 and sh == 460, "SetBounds did not apply dimensions")
	assert(featureWindow:Dock("Left") == true, "Dock Left failed")
	local lx, ly, lw, lh = featureWindow:GetBounds()
	assert(lx <= 24 and lh > sh, "Dock Left should snap to left edge and span viewport height")
	assert(featureWindow:Dock("Full") == true, "Dock Full failed")
	assert(featureWindow:SetBounds(80, 60, 640, 460) == true, "restore bounds after dock failed")
	assert(featureWindow:SetResizable(false) == featureWindow and featureWindow.Resizable == false, "SetResizable(false) failed")
	assert(featureWindow:SetResizable(true) == featureWindow and featureWindow.Resizable == true, "SetResizable(true) failed")

	-- Notify history APIs.
	Frequency.ClearNotifications()
	local historyToast = Frequency:Notify({ Title = "History Toast", Content = "Kept in history", Duration = 0, Type = "Info" })
	local notifications = Frequency:GetNotifications()
	assert(#notifications >= 1, "Notify history should record entries")
	local historyId = notifications[#notifications].Id
	assert(type(historyId) == "number" and notifications[#notifications].Title == "History Toast", "Notify history entry invalid")
	Frequency.RemoveNotification(historyId)
	assert(#Frequency:GetNotifications() == 0, "RemoveNotification should remove entry")
	historyToast:Dismiss()
	Frequency:Notify({ Title = "Clear Toast", Duration = 0 })
	Frequency.ClearNotifications()
	assert(#Frequency:GetNotifications() == 0, "ClearNotifications failed")

	-- Locale and Strict APIs.
	assert(Frequency.GetLocale() == "en", "default locale should be en")
	assert(Frequency.RegisterLocale("pt-BR", { search = "Buscar…", navigation = "Navegação" }) == true, "RegisterLocale failed")
	assert(Frequency.SetLocale("pt-BR") == true and Frequency.GetLocale() == "pt-BR", "SetLocale failed")
	assert(Frequency.SetLocale("en") == true, "reset locale failed")
	Frequency.SetStrict(true)
	assert(Frequency.Strict == true, "SetStrict(true) failed")
	Frequency.SetStrict(false)
	assert(Frequency.Strict == false, "SetStrict(false) failed")

	-- Stats should see the window's components and connections without errors.
	Frequency.SetStrict(false)
	local stats = Frequency.Stats()
	assert(type(stats) == "table" and stats.Windows >= 1 and stats.Tabs >= 1, "Stats should count window and tabs")
	assert(stats.Components >= 6, "Stats should count created components")
	assert(type(stats.Connections) == "number" and stats.Connections > 0, "Stats should count window connections")
	assert(type(stats.Notifications) == "number", "Stats should expose notification count")

	featureWindow:Destroy()
	assert(#Frequency.windows == 0, "feature window destroy should unregister")
	assert(menu ~= nil, "context menu reference remains valid after destroy")

	Frequency:Destroy()
	assert(#Frequency.windows == 0, "Frequency:Destroy should leave windows empty")
	assert(Frequency.theme == nil, "Frequency:Destroy should reset theme")
	assert(Frequency.lowPower == false, "Frequency:Destroy should reset lowPower")
	assert(toast.Instance.Parent == nil, "Frequency:Destroy should remove the toast")
	assert(dialog.Instance.Parent == nil, "Frequency:Destroy should remove the dialog")
end, debug.traceback)

if not ok then
	local pending = env.__frequencySmoke
	env.__frequencySmoke = nil
	destroyPrevious(pending)
	error("[Frequency Smoke] " .. tostring(result), 0)
end

env.__frequencySmoke = nil
print("SMOKE OK")
