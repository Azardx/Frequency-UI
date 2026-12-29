local KeyCapture = {}

local active = nil
local consumed = setmetatable({}, { __mode = "k" })

local function clear(record)
	if record == nil or active ~= record then
		return false
	end
	active = nil
	local window = record[1]
	if window ~= nil then
		window.CapturingKey = false
	end
	return true
end

function KeyCapture.current()
	return active
end

KeyCapture.finish = clear

function KeyCapture.start(window, section, cancel)
	if active ~= nil then
		KeyCapture.cancel(active)
	end
	local record = { window, section, cancel }
	active = record
	if window ~= nil then
		window.CapturingKey = true
	end
	return record
end

function KeyCapture.cancel(record)
	if not clear(record) then
		return false
	end
	if type(record[3]) == "function" then
		record[3]()
	end
	return true
end

function KeyCapture.cancelScope(scope, target)
	local record = active
	if record ~= nil and record[scope] == target then
		return KeyCapture.cancel(record)
	end
	return false
end

function KeyCapture.consumeInput(input)
	if input ~= nil then
		consumed[input] = true
	end
end

function KeyCapture.releaseInput(input)
	if input ~= nil then
		consumed[input] = nil
	end
end

function KeyCapture.isSuppressed(input)
	if active ~= nil then
		return true
	end
	return input ~= nil and consumed[input] == true
end

return KeyCapture
