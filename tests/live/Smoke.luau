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
local function invokeSignal(signal)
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
					local called, err = pcall(callback)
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

	do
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

		assert(focusSliderItem ~= nil, "slider should register for focus")
		assert(#focusWin._fItems == 10, "focus registry should contain ten visible/hidden registered items")
		assert(focusWin._fItems[1].v == tabOne.Button, "first focus item should be first tab button")
		assert(focusWin._fItems[2].v == tabTwo.Button, "second focus item should be second tab button")
		assert(focusWin._fItems[3] == openHeaderItem, "third focus item should be open section header")
		assert(focusWin._fItems[4] == focusButtonItem, "fourth focus item should be button")
		assert(focusWin._fItems[5] == focusToggleItem, "fifth focus item should be toggle")
		assert(focusWin._fItems[6] == focusSliderItem, "sixth focus item should be slider")
		assert(focusWin._fItems[7] == closedHeaderItem, "seventh focus item should be closed section header")
		assert(focusWin._fItems[8] == closedButtonItem, "eighth focus item should be hidden closed button")
		assert(focusWin._fItems[9] == tabTwoHeaderItem, "ninth focus item should be inactive tab section header")
		assert(focusWin._fItems[10] == tabTwoButtonItem, "tenth focus item should be inactive tab button")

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
		assert(pressKey(Enum.KeyCode.Tab) and focusWin._fCur == closedHeaderItem, "Tab should focus closed section header")
		assert(pressKey(Enum.KeyCode.Tab) and focusWin._fCur == tabOneItem, "Tab should wrap to first visible focus item")
		focusWin:_MoveFocus(-1)
		assert(focusWin._fCur == closedHeaderItem, "reverse focus should go to last visible item")
		focusWin:_BlurFocus()
		focusWin:_MoveFocus(-1)
		assert(focusWin._fCur == closedHeaderItem, "reverse focus from none should go to last visible item")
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
		assert(#focusWin._fItems == 10, "destroying temp controls should restore focus registry count")

		-- Destroying a focused Section header removes its focus registration and clears the ring.
		local tempSection = tabOne:Section({ Title = "Temp Section", Opened = true, Columns = 1 })
		local tempHeaderItem = focusItemFor(tempSection.Header)
		assert(tempHeaderItem ~= nil, "temporary section header should register for focus")
		assert(#focusWin._fItems == 11, "temporary section header should increase focus registry count")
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
		assert(#focusWin._fItems == 10, "destroying temp section should restore focus registry count")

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

		focusWin:Destroy()
		assert(#Frequency.windows == 0, "focus test window should be destroyed")
	end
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
