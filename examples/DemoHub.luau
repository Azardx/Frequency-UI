local Frequency = loadstring(game:HttpGet("https://raw.githubusercontent.com/Azardx/Frequency-UI/main/dist/FrequencyUI.lua"))()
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
	Folder = "FrequencyDemo", -- habilita SaveConfig/LoadConfig na aba Config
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

local homeTab = win:Tab({ Title = "Home", Subtitle = "Overview and quick actions", Icon = "house" })
local utilitiesTab = win:Tab({ Title = "Utilities", Subtitle = "Toggles, sliders and combat helpers", Icon = "wrench" })
local configTab = win:Tab({ Title = "Config", Subtitle = "Presets, inputs and interface preferences", Icon = "settings" })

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


-- Stress Lab ----------------------------------------------------------------

local stressTab = win:Tab({ Title = "Stress Lab", Subtitle = "Performance test across every component", Icon = "activity" })

local controlsA = stressTab:Section({ Title = "Controls A", Columns = 2 })
controlsA:Toggle({ Title = "Auto Sprint", Default = false, Flag = "stress_auto_sprint", Callback = function(v) print("[Demo]", "Auto Sprint:", tostring(v)) end })
controlsA:Toggle({ Title = "Auto Farm", Default = true, Flag = "stress_auto_farm", Callback = function(v) print("[Demo]", "Auto Farm:", tostring(v)) end })
controlsA:Toggle({ Title = "Auto Collect", Default = false, Flag = "stress_auto_collect", Callback = function(v) print("[Demo]", "Auto Collect:", tostring(v)) end })
controlsA:Toggle({ Title = "Auto Sell", Default = true, Flag = "stress_auto_sell", Callback = function(v) print("[Demo]", "Auto Sell:", tostring(v)) end })
controlsA:Toggle({ Title = "Auto Buy", Default = false, Flag = "stress_auto_buy", Callback = function(v) print("[Demo]", "Auto Buy:", tostring(v)) end })
controlsA:Toggle({ Title = "Auto Upgrade", Default = false, Flag = "stress_auto_upgrade", Callback = function(v) print("[Demo]", "Auto Upgrade:", tostring(v)) end })
controlsA:Toggle({ Title = "Safe Mode", Default = true, Flag = "stress_safe_mode", Callback = function(v) print("[Demo]", "Safe Mode:", tostring(v)) end })
controlsA:Toggle({ Title = "Low Power", Default = false, Flag = "stress_low_power", Callback = function(v) print("[Demo]", "Low Power:", tostring(v)) end })
controlsA:Toggle({ Title = "Show Ping", Default = true, Flag = "stress_show_ping", Callback = function(v) print("[Demo]", "Show Ping:", tostring(v)) end })
controlsA:Toggle({ Title = "Show Time", Default = false, Flag = "stress_show_time", Callback = function(v) print("[Demo]", "Show Time:", tostring(v)) end })
controlsA:Toggle({ Title = "Auto Rejoin", Default = false, Flag = "stress_auto_rejoin", Callback = function(v) print("[Demo]", "Auto Rejoin:", tostring(v)) end })
controlsA:Toggle({ Title = "Anti AFK", Default = true, Flag = "stress_anti_afk", Callback = function(v) print("[Demo]", "Anti AFK:", tostring(v)) end })

local controlsB = stressTab:Section({ Title = "Controls B", Columns = 2 })
controlsB:Toggle({ Title = "ESP Boxes", Default = false, Flag = "stress_esp_boxes", Callback = function(v) print("[Demo]", "ESP Boxes:", tostring(v)) end })
controlsB:Toggle({ Title = "ESP Names", Default = true, Flag = "stress_esp_names", Callback = function(v) print("[Demo]", "ESP Names:", tostring(v)) end })
controlsB:Toggle({ Title = "ESP Health", Default = false, Flag = "stress_esp_health", Callback = function(v) print("[Demo]", "ESP Health:", tostring(v)) end })
controlsB:Toggle({ Title = "ESP Distance", Default = false, Flag = "stress_esp_distance", Callback = function(v) print("[Demo]", "ESP Distance:", tostring(v)) end })
controlsB:Toggle({ Title = "Tracers", Default = false, Flag = "stress_tracers", Callback = function(v) print("[Demo]", "Tracers:", tostring(v)) end })
controlsB:Toggle({ Title = "Chams", Default = false, Flag = "stress_chams", Callback = function(v) print("[Demo]", "Chams:", tostring(v)) end })
controlsB:Toggle({ Title = "Team Check", Default = true, Flag = "stress_team_check", Callback = function(v) print("[Demo]", "Team Check:", tostring(v)) end })
controlsB:Toggle({ Title = "Visible Only", Default = true, Flag = "stress_visible_only", Callback = function(v) print("[Demo]", "Visible Only:", tostring(v)) end })
controlsB:Toggle({ Title = "Silent Aim", Default = false, Flag = "stress_silent_aim", Callback = function(v) print("[Demo]", "Silent Aim:", tostring(v)) end })
controlsB:Toggle({ Title = "Aim Assist", Default = false, Flag = "stress_aim_assist", Callback = function(v) print("[Demo]", "Aim Assist:", tostring(v)) end })
controlsB:Toggle({ Title = "Trigger Bot", Default = false, Flag = "stress_trigger_bot", Callback = function(v) print("[Demo]", "Trigger Bot:", tostring(v)) end })
controlsB:Toggle({ Title = "No Recoil", Default = false, Flag = "stress_no_recoil", Callback = function(v) print("[Demo]", "No Recoil:", tostring(v)) end })

local slidersSection = stressTab:Section({ Title = "Sliders" })
slidersSection:Slider({ Title = "Max Distance", Min = 50, Max = 1000, Default = 300, Step = 10, Suffix = "m", Flag = "stress_max_distance", Callback = function(v) print("[Demo]", "Max Distance:", v) end })
slidersSection:Slider({ Title = "Smoothness", Min = 0, Max = 100, Default = 25, Step = 1, Suffix = "%", Flag = "stress_smoothness", Callback = function(v) print("[Demo]", "Smoothness:", v) end })
slidersSection:Slider({ Title = "Hit Chance", Min = 0, Max = 100, Default = 80, Step = 1, Suffix = "%", Flag = "stress_hit_chance", Callback = function(v) print("[Demo]", "Hit Chance:", v) end })
slidersSection:Slider({ Title = "Prediction", Min = 0, Max = 10, Default = 2, Step = 1, Flag = "stress_prediction", Callback = function(v) print("[Demo]", "Prediction:", v) end })
slidersSection:Slider({ Title = "Jump Power", Min = 50, Max = 200, Default = 50, Step = 5, Flag = "stress_jump_power", Callback = function(v) print("[Demo]", "Jump Power:", v) end })
slidersSection:Slider({ Title = "Hip Height", Min = 0, Max = 20, Default = 0, Step = 1, Flag = "stress_hip_height", Callback = function(v) print("[Demo]", "Hip Height:", v) end })
slidersSection:Slider({ Title = "Volume", Min = 0, Max = 100, Default = 50, Step = 1, Suffix = "%", Flag = "stress_volume", Callback = function(v) print("[Demo]", "Volume:", v) end })
slidersSection:Slider({ Title = "Brightness", Min = 0, Max = 200, Default = 100, Step = 5, Suffix = "%", Flag = "stress_brightness", Callback = function(v) print("[Demo]", "Brightness:", v) end })

local inputsSection = stressTab:Section({ Title = "Inputs & Picks" })
inputsSection:Input({ Title = "Webhook URL", Placeholder = "https://...", Flag = "stress_webhook", Callback = function(v) print("[Demo]", "Webhook URL:", v) end })
inputsSection:Input({ Title = "Custom Name", Placeholder = "Name...", Flag = "stress_custom_name", Callback = function(v) print("[Demo]", "Custom Name:", v) end })
inputsSection:Input({ Title = "Teleport Target", Placeholder = "Player name...", Flag = "stress_tp_target", Callback = function(v) print("[Demo]", "Teleport Target:", v) end })
inputsSection:Input({ Title = "Chat Message", Placeholder = "Message...", Flag = "stress_chat_message", Callback = function(v) print("[Demo]", "Chat Message:", v) end })
inputsSection:Keybind({ Title = "Fly Key", Default = Enum.KeyCode.F, Flag = "stress_fly_key", Callback = function(v) print("[Demo]", "Fly Key:", tostring(v)) end })
inputsSection:Keybind({ Title = "ESP Key", Default = Enum.KeyCode.E, Flag = "stress_esp_key", Callback = function(v) print("[Demo]", "ESP Key:", tostring(v)) end })
inputsSection:Keybind({ Title = "Aim Key", Default = Enum.KeyCode.Q, Flag = "stress_aim_key", Callback = function(v) print("[Demo]", "Aim Key:", tostring(v)) end })
inputsSection:Keybind({ Title = "Teleport Key", Default = Enum.KeyCode.T, Flag = "stress_tp_key", Callback = function(v) print("[Demo]", "Teleport Key:", tostring(v)) end })
inputsSection:Dropdown({ Title = "Target Part", Values = { "Head", "Torso", "HumanoidRootPart" }, Default = "Head", Flag = "stress_target_part", Callback = function(v) print("[Demo]", "Target Part:", tostring(v)) end })
inputsSection:Dropdown({ Title = "Sort Mode", Values = { "Distance", "Health", "Name" }, Default = "Distance", Flag = "stress_sort_mode", Callback = function(v) print("[Demo]", "Sort Mode:", tostring(v)) end })
inputsSection:Dropdown({ Title = "Theme Pick", Values = { "Carbon", "Midnight", "Aurora" }, Default = "Carbon", Flag = "stress_theme_pick", Callback = function(v) print("[Demo]", "Theme Pick:", tostring(v)) end })
inputsSection:Dropdown({ Title = "Farm Mode", Values = { "Nearest", "Highest", "Lowest" }, Default = "Nearest", Flag = "stress_farm_mode", Callback = function(v) print("[Demo]", "Farm Mode:", tostring(v)) end })
inputsSection:ColorPicker({ Title = "ESP Color", Default = Color3.fromRGB(255, 80, 80), Flag = "stress_esp_color", Callback = function(v) print("[Demo]", "ESP Color:", tostring(v)) end })
inputsSection:ColorPicker({ Title = "Tracer Color", Default = Color3.fromRGB(80, 200, 255), Flag = "stress_tracer_color", Callback = function(v) print("[Demo]", "Tracer Color:", tostring(v)) end })
inputsSection:ColorPicker({ Title = "Chams Color", Default = Color3.fromRGB(120, 255, 120), Flag = "stress_chams_color", Callback = function(v) print("[Demo]", "Chams Color:", tostring(v)) end })
inputsSection:ColorPicker({ Title = "UI Accent", Default = Color3.fromRGB(138, 180, 255), Flag = "stress_ui_accent", Callback = function(v) print("[Demo]", "UI Accent:", tostring(v)) end })

local miscSection = stressTab:Section({ Title = "Misc" })
miscSection:Button({ Title = "Reset Stats", Callback = function() print("[Demo]", "Reset Stats clicked") end })
miscSection:Button({ Title = "Copy Config", Callback = function() print("[Demo]", "Copy Config clicked") end })
miscSection:Button({ Title = "Rejoin Server", Variant = "Accent", Callback = function() print("[Demo]", "Rejoin Server clicked") end })
miscSection:Button({ Title = "Unload", Variant = "Danger", Callback = function() print("[Demo]", "Unload clicked") end })
miscSection:ProgressBar({ Title = "Health", Value = 100 })
miscSection:ProgressBar({ Title = "Stamina", Value = 75 })
miscSection:ProgressBar({ Title = "Mana", Value = 40 })
miscSection:ProgressBar({ Title = "Experience", Value = 55 })
miscSection:Paragraph({ Title = "Stress Lab", Desc = "Extra controls used to validate layout, search, and performance with many elements." })
miscSection:Paragraph({ Title = "Search Tip", Desc = "Use the sidebar search to jump to any control by title or description." })
miscSection:Paragraph({ Title = "Flags", Desc = "Stateful controls in this tab use unique flags for config save and load." })
miscSection:Paragraph({ Title = "Performance", Desc = "Keep the window open and confirm smooth scrolling and interaction." })
miscSection:Divider()
miscSection:Space({ Size = 4 })
miscSection:Divider()
miscSection:Space({ Size = 8 })

win:Open()
win:SelectTab(1)
print("[Demo]", "DemoHub ready")
