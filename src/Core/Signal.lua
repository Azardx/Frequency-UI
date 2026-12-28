local Util = require("Core.Util")

local Signal = {}
Signal.__index = Signal

function Signal.new()
	return setmetatable({
		_listeners = {},
	}, Signal)
end

function Signal:_remove(connection)
	local index = connection._index
	connection._index = nil
	local listeners = self._listeners
	if not index or listeners[index] ~= connection then
		return
	end
	table.remove(listeners, index)
	for position = index, #listeners do
		listeners[position]._index = position
	end
end

function Signal:_add(fn, once)
	if type(fn) ~= "function" then
		error("Signal listener must be a function", 2)
	end
	local listeners = self._listeners
	local connection = {
		Connected = true,
		_fn = fn,
		_once = once,
		_signal = self,
		_index = #listeners + 1,
	}
	listeners[connection._index] = connection

	function connection.Disconnect()
		if not connection.Connected then
			return
		end
		connection.Connected = false
		connection._fn = nil
		local signal = connection._signal
		connection._signal = nil
		if signal then
			signal:_remove(connection)
		end
	end

	return connection
end

function Signal:Connect(fn)
	return self:_add(fn, false)
end

function Signal:Once(fn)
	return self:_add(fn, true)
end

function Signal:Fire(...)
	local listeners = self._listeners
	local count = #listeners
	if count == 0 then
		return
	end
	local snapshot = table.create(count)
	for index = 1, count do
		snapshot[index] = listeners[index]
	end
	for index = 1, count do
		local connection = snapshot[index]
		if connection.Connected then
			local fn = connection._fn
			if connection._once then
				connection.Disconnect()
			end
			Util.safeCall(fn, ...)
		end
	end
end

function Signal:DisconnectAll()
	local listeners = self._listeners
	if #listeners == 0 then
		return
	end
	self._listeners = {}
	for index = 1, #listeners do
		local connection = listeners[index]
		connection.Connected = false
		connection._fn = nil
		connection._signal = nil
		connection._index = nil
	end
end

return Signal
