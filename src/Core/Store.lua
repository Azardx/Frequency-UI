local Signal = require("Core.Signal")
local Util = require("Core.Util")

local Store = {}
Store.__index = Store

local NONE = Util.NONE

local function unwrap(raw)
	if raw == NONE then
		return nil
	end
	return raw
end

local function wrap(value)
	if value == nil then
		return NONE
	end
	return value
end

function Store.new()
	return setmetatable({
		_flags = {},
		_flagSignals = {},
		_changed = Signal.new(),
		_queue = {},
		_notifying = false,
		_destroyed = false,
	}, Store)
end

function Store:Get(flag)
	if flag == nil then
		return nil
	end
	return unwrap(self._flags[flag])
end

function Store:Has(flag)
	if flag == nil then
		return false
	end
	return self._flags[flag] ~= nil
end

function Store:_drain()
	if self._notifying then
		return
	end
	self._notifying = true
	local queue = self._queue
	local index = 1
	while index <= #queue do
		local item = queue[index]
		index = index + 1
		if not self._destroyed then
			local signal = self._flagSignals[item.flag]
			if signal ~= nil then
				signal:Fire(item.value, item.old)
			end
			self._changed:Fire(item.flag, item.value, item.old)
		end
	end
	table.clear(queue)
	self._notifying = false
end

function Store:Set(flag, value)
	if flag == nil or self._destroyed then
		return false
	end
	local flags = self._flags
	local currentRaw = flags[flag]
	local nextRaw = wrap(value)
	if rawequal(currentRaw, nextRaw) then
		return false
	end
	if currentRaw ~= NONE and nextRaw ~= NONE and Util.deepEqual(currentRaw, nextRaw) then
		return false
	end
	flags[flag] = nextRaw
	local queue = self._queue
	queue[#queue + 1] = {
		flag = flag,
		value = unwrap(nextRaw),
		old = unwrap(currentRaw),
	}
	self:_drain()
	return true
end

function Store:All()
	return Util.copy(self._flags)
end

function Store:Load(snapshot)
	if type(snapshot) ~= "table" or self._destroyed then
		return
	end
	for flag, value in pairs(snapshot) do
		self:Set(flag, unwrap(value))
	end
end

function Store:OnFlag(flag, fn)
	if flag == nil or self._destroyed then
		return {
			Connected = false,
			Disconnect = function() end,
		}
	end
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
	if self._destroyed then
		return
	end
	self._destroyed = true
	table.clear(self._queue)
	for _, signal in pairs(self._flagSignals) do
		signal:DisconnectAll()
	end
	self._flagSignals = {}
	self._changed:DisconnectAll()
end

return Store
