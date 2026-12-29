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

	-- Destroy mid-flight: popover, keybind capture, toast and dialog are all live.
	window:Destroy()
	assert(destroyCount == 1, "window OnDestroy should fire once")
	assert(window.CapturingKey == false, "window destroy should stop keybind capture")
	assert(window.Overlay:IsOpen() == false, "window destroy should close popover")
	assert(#Frequency.windows == 0, "window destroy should remove it from Frequency.windows")
	assert(window.Instance.Parent == nil, "window ScreenGui should be removed")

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
