-- Init: public entry point for Frequency UI.
local Window = require("UI.Window")
local Notify = require("Overlays.Notify")
local Dialog = require("Overlays.Dialog")
local Layer = require("Overlays.Layer")
local Icons = require("Core.Icons")
local Theme = require("Core.Theme")
local Util = require("Core.Util")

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
end

return Util.dualizeHandle(Frequency)
