local Signal = require("Core.Signal")
local Util = require("Core.Util")

local State = {}
State.__index = State

function State.new(store, flag, default)
	local self = setmetatable({
		_store = nil,
		_flag = nil,
		_value = default,
		_storeConnection = nil,
		_changed = Signal.new(),
	}, State)
	if store ~= nil and flag ~= nil then
		self._store = store
		self._flag = flag
		self._storeConnection = store:OnFlag(flag, function(value)
			self:_Apply(value)
		end)
		if store:Has(flag) then
			self._value = store:Get(flag)
		else
			store:Set(flag, default)
			self._value = store:Get(flag)
		end
	end
	return self
end

function State:_Detach()
	if self._storeConnection ~= nil then
		self._storeConnection.Disconnect()
		self._storeConnection = nil
	end
	self._store = nil
	self._flag = nil
end

function State:_Apply(value)
	if Util.deepEqual(self._value, value) then
		return
	end
	local old = self._value
	self._value = value
	self._changed:Fire(value, old)
end

function State:Get()
	return self._value
end

function State:Set(value)
	local store = self._store
	if store ~= nil then
		if store._destroyed then
			self:_Detach()
		else
			return store:Set(self._flag, value)
		end
	end
	if Util.deepEqual(self._value, value) then
		return false
	end
	local old = self._value
	self._value = value
	self._changed:Fire(value, old)
	return true
end

function State:OnChanged(fn)
	return self._changed:Connect(fn)
end

function State:Destroy()
	self:_Detach()
	if self._changed ~= nil then
		self._changed:DisconnectAll()
	end
end

return State
