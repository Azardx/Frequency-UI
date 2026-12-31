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
		_history = {},
		_historyIndex = 0,
		_historyLimit = 50,
		_historyOn = false,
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

function Store:_Assign(flag, nextRaw)
	local flags = self._flags
	local currentRaw = flags[flag]
	if rawequal(currentRaw, nextRaw) then
		return false, currentRaw
	end
	if currentRaw ~= NONE and nextRaw ~= NONE and currentRaw ~= nil and nextRaw ~= nil and Util.deepEqual(currentRaw, nextRaw) then
		return false, currentRaw
	end
	flags[flag] = nextRaw
	local queue = self._queue
	queue[#queue + 1] = {
		flag = flag,
		value = unwrap(nextRaw),
		old = unwrap(currentRaw),
	}
	self:_drain()
	return true, currentRaw
end

function Store:_Record(flag, oldRaw, newRaw)
	if not self._historyOn then
		return
	end
	local history = self._history
	for index = #history, self._historyIndex + 1, -1 do
		history[index] = nil
	end
	history[#history + 1] = { flag = flag, old = oldRaw, new = newRaw }
	self._historyIndex = #history
	if #history > self._historyLimit then
		table.remove(history, 1)
		self._historyIndex = #history
	end
end

function Store:Set(flag, value)
	if flag == nil or self._destroyed then
		return false
	end
	local nextRaw = wrap(value)
	local changed, oldRaw = self:_Assign(flag, nextRaw)
	if changed then
		self:_Record(flag, oldRaw, nextRaw)
	end
	return changed
end

function Store:EnableHistory(limit)
	if type(limit) == "number" and limit == limit then
		self._historyLimit = math.clamp(math.floor(limit), 1, 500)
	end
	self._historyOn = true
	self._history = {}
	self._historyIndex = 0
	return self
end

function Store:DisableHistory()
	self._historyOn = false
	self._history = {}
	self._historyIndex = 0
end

function Store:ClearHistory()
	self._history = {}
	self._historyIndex = 0
end

function Store:CanUndo()
	return self._historyOn and self._historyIndex > 0
end

function Store:CanRedo()
	return self._historyOn and self._historyIndex < #self._history
end

function Store:Undo()
	if not self._historyOn or self._destroyed or self._historyIndex <= 0 then
		return false
	end
	local entry = self._history[self._historyIndex]
	if entry == nil then
		return false
	end
	self._historyIndex = self._historyIndex - 1
	self:_Assign(entry.flag, entry.old)
	return true
end

function Store:Redo()
	if not self._historyOn or self._destroyed or self._historyIndex >= #self._history then
		return false
	end
	self._historyIndex = self._historyIndex + 1
	local entry = self._history[self._historyIndex]
	if entry == nil then
		return false
	end
	self:_Assign(entry.flag, entry.new)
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
	table.clear(self._history)
	self._historyIndex = 0
	self._historyOn = false
	for _, signal in pairs(self._flagSignals) do
		signal:DisconnectAll()
	end
	self._flagSignals = {}
	self._changed:DisconnectAll()
end

return Store
