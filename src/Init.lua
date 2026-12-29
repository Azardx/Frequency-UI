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
	return Util.dualizeHandle(Notify.show(config, theme, self.lowPower))
end

function Frequency:Dialog(config)
	local theme = self.theme or Theme.new("Carbon")
	return Util.dualizeHandle(Dialog.show(config, theme, self.lowPower))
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
