local Frequency = loadstring(game:HttpGet("https://raw.githubusercontent.com/<user>/<repo>/main/dist/FrequencyUI.lua"))()
-- DemoHub: showcase hub for Frequency UI. Every control is wired to a demo
-- callback that only logs, so nothing here errors or touches game state.

local function getSharedEnv()
	local ok, env = pcall(function()
		return getgenv()
	end)
	if ok and type(env) == "table" then
		return env
	end
	return _G
end

local function findGlobal(name)
	local okEnv, env = pcall(function()
		return getfenv()
	end)
	if okEnv and type(env) == "table" and env[name] ~= nil then
		return env[name]
	end
	local okGenv, shared = pcall(function()
		return getgenv()
	end)
	if okGenv and type(shared) == "table" and shared[name] ~= nil then
		return shared[name]
	end
	return nil
end

local function destroyDemo(state)
	if type(state) ~= "table" then
		return
	end
	local window = state.window
	if type(window) == "table" and type(window.Destroy) == "function" then
		pcall(function()
			window:Destroy()
		end)
	end
	local frequency = state.frequency
	if type(frequency) == "table" and type(frequency.Destroy) == "function" then
		pcall(function()
			frequency:Destroy()
		end)
	end
end

local env = getSharedEnv()
destroyDemo(env.__FrequencyDemo)
env.__FrequencyDemo = nil

local win = Frequency:CreateWindow({
	Title = "Frequency",
	Version = "v1.0.0",
	Theme = "Carbon",
	ToggleKey = Enum.KeyCode.RightShift,
	OpenButton = true,
	Folder = nil,
})

local demo = {
	window = win,
	frequency = Frequency,
	focus = {
		dropdown = nil,
		colorpicker = nil,
	},
	toast = nil,
	dialog = nil,
}
env.__FrequencyDemo = demo

-- Real's live-reload tears the previous run down through STATE.onCleanup.
local cleanupState = findGlobal("STATE")
if type(cleanupState) == "table" and type(cleanupState.onCleanup) == "function" then
	local function cleanup()
		if env.__FrequencyDemo ~= demo then
			return
		end
		env.__FrequencyDemo = nil
		destroyDemo(demo)
	end
	local registered = pcall(cleanupState.onCleanup, cleanup)
	if not registered then
		pcall(function()
			cleanupState:onCleanup(cleanup)
		end)
	end
end

local homeTab = win:Tab({ Title = "Home", Icon = "house" })
local utilitiesTab = win:Tab({ Title = "Utilities", Icon = "wrench" })
local configTab = win:Tab({ Title = "Config", Icon = "settings" })

-- Home ----------------------------------------------------------------------

local welcomeSection = homeTab:Section({ Title = "Welcome" })
welcomeSection:Paragraph({
	Title = "Welcome to Frequency",
	Desc = "A lightweight, dependency-free UI library for Roblox hubs. Browse the tabs to try every component: toggles, sliders, dropdowns, inputs, keybinds, color pickers, notifications and dialogs.",
})

local accountSection = homeTab:Section({ Title = "Account" })
accountSection:Button({
	Title = "Join Discord",
	Variant = "Accent",
	Callback = function()
		print("[Demo]", "Join Discord clicked")
	end,
})
accountSection:Button({
	Title = "Reload UI",
	Callback = function()
		print("[Demo]", "Reload UI clicked")
	end,
})
accountSection:ProgressBar({
	Title = "Session",
	Value = 65,
})
accountSection:Divider()
accountSection:Space({ Size = 6 })

local quickSection = homeTab:Section({ Title = "Quick Actions" })
quickSection:Dropdown({
	Title = "Preset",
	Desc = "Pick a starting configuration",
	Values = { "Balanced", "Performance", "Quality" },
	Default = "Balanced",
	Flag = "preset",
	Callback = function(value)
		print("[Demo]", "Preset:", tostring(value))
	end,
})
quickSection:Button({
	Title = "Panic",
	Desc = "Runs the demo panic handler",
	Variant = "Danger",
	Callback = function()
		print("[Demo]", "Panic pressed")
	end,
})

-- Utilities -----------------------------------------------------------------

local vipSection = utilitiesTab:Section({ Title = "VIP UTILITIES", Columns = 2 })
vipSection:Toggle({
	Title = "Mic Rejoin",
	Default = true,
	Flag = "mic_rejoin",
	Callback = function(value)
		print("[Demo]", "Mic Rejoin:", tostring(value))
	end,
})
vipSection:Toggle({
	Title = "Player Scanner",
	Default = false,
	Flag = "player_scanner",
	Callback = function(value)
		print("[Demo]", "Player Scanner:", tostring(value))
	end,
})
vipSection:Toggle({
	Title = "Haki",
	Default = true,
	Flag = "haki",
	Callback = function(value)
		print("[Demo]", "Haki:", tostring(value))
	end,
})
vipSection:Toggle({
	Title = "Fling Aura",
	Default = false,
	Flag = "fling_aura",
	Callback = function(value)
		print("[Demo]", "Fling Aura:", tostring(value))
	end,
})
vipSection:Toggle({
	Title = "Anti Fling",
	Default = true,
	Flag = "anti_fling",
	Callback = function(value)
		print("[Demo]", "Anti Fling:", tostring(value))
	end,
})
vipSection:Toggle({
	Title = "Auto Parry",
	Default = false,
	Flag = "auto_parry",
	Callback = function(value)
		print("[Demo]", "Auto Parry:", tostring(value))
	end,
})
vipSection:Toggle({
	Title = "Noclip",
	Default = false,
	Flag = "noclip",
	Callback = function(value)
		print("[Demo]", "Noclip:", tostring(value))
	end,
})
vipSection:Toggle({
	Title = "Infinite Jump",
	Default = true,
	Callback = function(value)
		print("[Demo]", "Infinite Jump:", tostring(value))
	end,
})
vipSection:Toggle({
	Title = "Fast Attack",
	Default = false,
	Callback = function(value)
		print("[Demo]", "Fast Attack:", tostring(value))
	end,
})
vipSection:Toggle({
	Title = "Water Walk",
	Default = false,
	Callback = function(value)
		print("[Demo]", "Water Walk:", tostring(value))
	end,
})
vipSection:Toggle({
	Title = "Full Bright",
	Default = true,
	Callback = function(value)
		print("[Demo]", "Full Bright:", tostring(value))
	end,
})
vipSection:Toggle({
	Title = "Show FPS",
	Default = false,
	Callback = function(value)
		print("[Demo]", "Show FPS:", tostring(value))
	end,
})

local tuningSection = utilitiesTab:Section({ Title = "Tuning" })
tuningSection:Slider({
	Title = "FOV",
	Desc = "Camera field of view",
	Min = 70,
	Max = 120,
	Default = 80,
	Step = 1,
	Suffix = "°",
	Flag = "fov",
	Callback = function(value)
		print("[Demo]", "FOV:", value)
	end,
})
tuningSection:Slider({
	Title = "Walk Speed",
	Desc = "Character movement speed",
	Min = 16,
	Max = 200,
	Default = 16,
	Step = 1,
	Flag = "walk_speed",
	Callback = function(value)
		print("[Demo]", "Walk Speed:", value)
	end,
})
tuningSection:Input({
	Title = "Target Player",
	Desc = "Filter by player name",
	Placeholder = "Player name…",
	Flag = "target_player",
	Callback = function(value)
		print("[Demo]", "Target Player:", value)
	end,
})
tuningSection:Keybind({
	Title = "Keybind",
	Desc = "Press to capture a new key",
	Default = Enum.KeyCode.G,
	Flag = "keybind",
	Callback = function(value)
		print("[Demo]", "Keybind:", tostring(value))
	end,
})
local colorPicker = tuningSection:ColorPicker({
	Title = "Highlight Color",
	Desc = "Accent used for highlights",
	Default = Color3.fromRGB(255, 255, 255),
	Flag = "highlight_color",
	Callback = function(value)
		print("[Demo]", "Highlight Color:", tostring(value))
	end,
})
tuningSection:Dropdown({
	Title = "ESP Parts",
	Desc = "Body parts drawn by ESP",
	Values = { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" },
	Default = { "Head", "Torso" },
	Multi = true,
	Flag = "esp_parts",
	Callback = function(value)
		print("[Demo]", "ESP Parts:", table.concat(value, ", "))
	end,
})
local renderDropdown = tuningSection:Dropdown({
	Title = "Render Mode",
	Desc = "Graphics quality preset",
	Values = { "Performance", "Balanced", "Quality" },
	Default = "Balanced",
	Flag = "render_mode",
	Callback = function(value)
		print("[Demo]", "Render Mode:", tostring(value))
	end,
})
tuningSection:Paragraph({
	Title = "Tip",
	Desc = "Controls with a flag live in the window store, so loading a profile or calling SetFlag updates them without firing callbacks.",
})

demo.focus.dropdown = renderDropdown
demo.focus.colorpicker = colorPicker

-- Config --------------------------------------------------------------------

local profilesSection = configTab:Section({ Title = "Profiles" })
profilesSection:Button({
	Title = "Save Profile",
	Desc = "Stores the current flags as 'default'",
	Callback = function()
		local saved = win:SaveConfig("default")
		print("[Demo]", "Save config 'default':", saved)
	end,
})
profilesSection:Button({
	Title = "Load Profile",
	Desc = "Restores the flags from 'default'",
	Callback = function()
		local loaded = win:LoadConfig("default")
		print("[Demo]", "Load config 'default':", loaded)
	end,
})
profilesSection:Button({
	Title = "Notify success",
	Variant = "Accent",
	Callback = function()
		demo.toast = Frequency:Notify({
			Title = "Success",
			Content = "Profile saved successfully.",
			Type = "Success",
			Icon = "check",
		})
		print("[Demo]", "Notify success")
	end,
})
profilesSection:Button({
	Title = "Open dialog",
	Callback = function()
		demo.dialog = Frequency:Dialog({
			Title = "Reload UI?",
			Content = "Reloading the interface resets unsaved controls. Continue?",
			Icon = "triangle-alert",
			Buttons = {
				{
					Title = "Cancel",
					Variant = "Ghost",
					Callback = function()
						print("[Demo]", "Dialog cancelled")
					end,
				},
				{
					Title = "Confirm",
					Variant = "Accent",
					Callback = function()
						print("[Demo]", "Dialog confirmed")
					end,
				},
			},
		})
		print("[Demo]", "Dialog opened")
	end,
})

local typesSection = configTab:Section({ Title = "All Types" })
typesSection:Button({
	Title = "Info",
	Desc = "Blue info toast",
	Callback = function()
		demo.toast = Frequency:Notify({
			Title = "Info",
			Content = "This is an informational message.",
			Type = "Info",
			Icon = "info",
		})
		print("[Demo]", "Notify info")
	end,
})
typesSection:Button({
	Title = "Warning",
	Desc = "Amber warning toast",
	Callback = function()
		demo.toast = Frequency:Notify({
			Title = "Warning",
			Content = "Check your settings before continuing.",
			Type = "Warning",
			Icon = "triangle-alert",
		})
		print("[Demo]", "Notify warning")
	end,
})
typesSection:Button({
	Title = "Error",
	Desc = "Red error toast",
	Callback = function()
		demo.toast = Frequency:Notify({
			Title = "Error",
			Content = "Something went wrong. Try again.",
			Type = "Error",
			Icon = "circle-alert",
		})
		print("[Demo]", "Notify error")
	end,
})
typesSection:Button({
	Title = "Default",
	Desc = "Accent toast without a Type",
	Callback = function()
		demo.toast = Frequency:Notify({
			Title = "Default",
			Content = "Uses the theme accent color.",
			Icon = "bell",
		})
		print("[Demo]", "Notify default")
	end,
})

win:Open()
win:SelectTab(1)
print("[Demo]", "DemoHub ready")
