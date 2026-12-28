local Signal = require("Core.Signal")
local Util = require("Core.Util")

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
