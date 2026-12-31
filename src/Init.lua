-- Init: public entry point for Frequency UI.
local Window = require("UI.Window")
local Notify = require("Overlays.Notify")
local Dialog = require("Overlays.Dialog")
local Layer = require("Overlays.Layer")
local Icons = require("Core.Icons")
local Theme = require("Core.Theme")
local Util = require("Core.Util")
local Locale = require("Core.Locale")

local Frequency = {
	Version = "1.0.0",
	windows = {},
	theme = nil,
	lowPower = false,
	Strict = false,
}

local function removeWindow(windows, target)
	local index = table.find(windows, target)
	if index ~= nil then
		table.remove(windows, index)
	end
end

function Frequency.CreateWindow(config)
	local window = Window.new(config or {})
	Frequency.windows[#Frequency.windows + 1] = window
	Frequency.theme = window.Theme
	Frequency.lowPower = window.LowPower
	window:OnDestroy(function()
		removeWindow(Frequency.windows, window)
	end)
	return window
end

function Frequency.Notify(config)
	local theme = Frequency.theme or Theme.new("Carbon")
	return Util.dualizeHandle(Notify.show(config, theme, Frequency.lowPower))
end

function Frequency.Dialog(config)
	local theme = Frequency.theme or Theme.new("Carbon")
	return Util.dualizeHandle(Dialog.show(config, theme, Frequency.lowPower))
end

function Frequency.RegisterIcons(map)
	Icons.register(map)
end

function Frequency.SetStrict(enabled)
	Frequency.Strict = enabled == true
	Util.strict = Frequency.Strict
end

function Frequency.SetLocale(code)
	return Locale.set(code)
end

function Frequency.RegisterLocale(code, strings)
	return Locale.register(code, strings)
end

function Frequency.GetLocale()
	return Locale.get()
end

function Frequency.GetNotifications()
	return Notify.history()
end

function Frequency.RemoveNotification(id)
	Notify.remove(id)
end

function Frequency.ClearNotifications()
	Notify.clear()
end

function Frequency.Stats()
	local stats = { Windows = #Frequency.windows, Open = 0, Tabs = 0, Components = 0, Connections = 0, Notifications = #Notify.history() }
	for index = 1, #Frequency.windows do
		local window = Frequency.windows[index]
		if window ~= nil then
			if type(window.IsOpen) == "function" and window:IsOpen() then
				stats.Open += 1
			end
			stats.Tabs += #window.Tabs
			stats.Components += window._compCount or 0
			stats.Connections += #window._connections
		end
	end
	return stats
end

function Frequency.Destroy()
	local windows = {}
	for index = 1, #Frequency.windows do
		windows[index] = Frequency.windows[index]
	end
	table.clear(Frequency.windows)
	for index = 1, #windows do
		local window = windows[index]
		if window ~= nil and type(window.Destroy) == "function" then
			Util.safeCall(window.Destroy, window)
		end
	end
	Layer.destroy()
	Frequency.theme = nil
	Frequency.lowPower = false
	Util.strict = Frequency.Strict
end

return Util.dualizeHandle(Frequency)
