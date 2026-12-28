local JSON = {}

local MAX_DEPTH = 256
local NUMBER_FORMAT = "%.14g"

local ENCODE_ESCAPES = {
	['"'] = '\\"',
	["\\"] = "\\\\",
	["\b"] = "\\b",
	["\f"] = "\\f",
	["\n"] = "\\n",
	["\r"] = "\\r",
	["\t"] = "\\t",
}

local DECODE_ESCAPES = {
	['"'] = '"',
	["\\"] = "\\",
	["/"] = "/",
	b = "\b",
	f = "\f",
	n = "\n",
	r = "\r",
	t = "\t",
}

local function encodeError(message)
	error("JSON encode error: " .. message, 0)
end

local function encodeString(value)
	local escaped = string.gsub(value, '[%c"\\]', function(char)
		local mapped = ENCODE_ESCAPES[char]
		if mapped then
			return mapped
		end
		return string.format("\\u%04x", string.byte(char))
	end)
	return '"' .. escaped .. '"'
end

local function encodeNumber(value)
	if value ~= value or value == math.huge or value == -math.huge then
		encodeError("cannot encode non-finite number")
	end
	if value == 0 then
		return "0"
	end
	return string.format(NUMBER_FORMAT, value)
end

local encodeValue

local function encodeTable(value, pretty, indent, stack, depth)
	if stack[value] then
		encodeError("cannot encode circular table")
	end
	if depth > MAX_DEPTH then
		encodeError("table nested too deeply")
	end
	stack[value] = true

	local count = 0
	local maxIndex = 0
	local isArray = true
	for key in pairs(value) do
		count += 1
		if isArray then
			if type(key) == "number" and key >= 1 and key == math.floor(key) then
				if key > maxIndex then
					maxIndex = key
				end
			else
				isArray = false
			end
		end
	end

	local result
	if count == 0 then
		result = "{}"
	elseif isArray and maxIndex == count then
		local parts = table.create(count)
		for index = 1, count do
			parts[index] = encodeValue(value[index], pretty, indent + 1, stack, depth + 1)
		end
		if pretty then
			local innerPad = string.rep("  ", indent + 1)
			result = "[\n" .. innerPad .. table.concat(parts, ",\n" .. innerPad) .. "\n" .. string.rep("  ", indent) .. "]"
		else
			result = "[" .. table.concat(parts, ",") .. "]"
		end
	else
		local entries = {}
		local entryCount = 0
		for key in pairs(value) do
			local keyType = type(key)
			if keyType == "string" then
				entryCount += 1
				entries[entryCount] = { key = key, text = key }
			elseif keyType == "number" then
				entryCount += 1
				entries[entryCount] = { key = key, text = encodeNumber(key) }
			else
				encodeError("cannot encode table key of type " .. keyType)
			end
		end
		table.sort(entries, function(a, b)
			return a.text < b.text
		end)
		local parts = table.create(entryCount)
		if pretty then
			local innerPad = string.rep("  ", indent + 1)
			for index = 1, entryCount do
				local entry = entries[index]
				parts[index] = innerPad .. encodeString(entry.text) .. ": " .. encodeValue(value[entry.key], pretty, indent + 1, stack, depth + 1)
			end
			result = "{\n" .. table.concat(parts, ",\n") .. "\n" .. string.rep("  ", indent) .. "}"
		else
			for index = 1, entryCount do
				local entry = entries[index]
				parts[index] = encodeString(entry.text) .. ":" .. encodeValue(value[entry.key], pretty, indent + 1, stack, depth + 1)
			end
			result = "{" .. table.concat(parts, ",") .. "}"
		end
	end

	stack[value] = nil
	return result
end

encodeValue = function(value, pretty, indent, stack, depth)
	local kind = type(value)
	if kind == "string" then
		return encodeString(value)
	elseif kind == "number" then
		return encodeNumber(value)
	elseif kind == "boolean" then
		return value and "true" or "false"
	elseif kind == "table" then
		return encodeTable(value, pretty, indent, stack, depth)
	end
	encodeError("cannot encode value of type " .. kind)
end

function JSON.encode(value, pretty)
	if value == nil then
		encodeError("cannot encode nil")
	end
	return encodeValue(value, pretty and true or false, 0, {}, 0)
end

local function decodeFail(state, message)
	error(string.format("JSON decode error at position %d: %s", state.pos, message), 0)
end

local function utf8Encode(code)
	if code < 0x80 then
		return string.char(code)
	elseif code < 0x800 then
		return string.char(
			0xC0 + math.floor(code / 0x40),
			0x80 + (code % 0x40)
		)
	elseif code < 0x10000 then
		return string.char(
			0xE0 + math.floor(code / 0x1000),
			0x80 + (math.floor(code / 0x40) % 0x40),
			0x80 + (code % 0x40)
		)
	end
	return string.char(
		0xF0 + math.floor(code / 0x40000),
		0x80 + (math.floor(code / 0x1000) % 0x40),
		0x80 + (math.floor(code / 0x40) % 0x40),
		0x80 + (code % 0x40)
	)
end

local function skipWhitespace(state)
	local text = state.text
	local pos = state.pos
	local len = state.len
	while pos <= len do
		local byte = string.byte(text, pos)
		if byte == 32 or byte == 9 or byte == 10 or byte == 13 then
			pos += 1
		else
			break
		end
	end
	state.pos = pos
end

local function parseHex4(state, startPos)
	local hex = string.sub(state.text, startPos, startPos + 3)
	if not string.match(hex, "^%x%x%x%x$") then
		state.pos = startPos
		decodeFail(state, "invalid unicode escape")
	end
	return tonumber(hex, 16)
end

local function parseString(state)
	local text = state.text
	local len = state.len
	local pos = state.pos + 1
	local parts = {}
	local partCount = 0
	local chunkStart = pos
	while pos <= len do
		local byte = string.byte(text, pos)
		if byte == 34 then
			if pos > chunkStart then
				partCount += 1
				parts[partCount] = string.sub(text, chunkStart, pos - 1)
			end
			state.pos = pos + 1
			return table.concat(parts, "", 1, partCount)
		elseif byte == 92 then
			if pos > chunkStart then
				partCount += 1
				parts[partCount] = string.sub(text, chunkStart, pos - 1)
			end
			pos += 1
			if pos > len then
				state.pos = pos
				decodeFail(state, "unterminated escape sequence")
			end
			local escape = string.char(string.byte(text, pos))
			if escape == "u" then
				local code = parseHex4(state, pos + 1)
				pos += 5
				if code >= 0xD800 and code <= 0xDBFF then
					if string.sub(text, pos, pos + 1) ~= "\\u" then
						state.pos = pos
						decodeFail(state, "unpaired high surrogate")
					end
					local low = parseHex4(state, pos + 2)
					if low < 0xDC00 or low > 0xDFFF then
						state.pos = pos
						decodeFail(state, "invalid low surrogate")
					end
					pos += 6
					code = 0x10000 + (code - 0xD800) * 0x400 + (low - 0xDC00)
				elseif code >= 0xDC00 and code <= 0xDFFF then
					state.pos = pos - 5
					decodeFail(state, "unpaired low surrogate")
				end
				partCount += 1
				parts[partCount] = utf8Encode(code)
			else
				local mapped = DECODE_ESCAPES[escape]
				if not mapped then
					state.pos = pos
					decodeFail(state, "invalid escape sequence")
				end
				partCount += 1
				parts[partCount] = mapped
				pos += 1
			end
			chunkStart = pos
		elseif byte < 32 then
			state.pos = pos
			decodeFail(state, "unescaped control character in string")
		else
			pos += 1
		end
	end
	state.pos = pos
	decodeFail(state, "unterminated string")
end

local function parseNumber(state)
	local text = state.text
	local len = state.len
	local pos = state.pos
	local start = pos
	if string.byte(text, pos) == 45 then
		pos += 1
	end
	if pos > len then
		state.pos = pos
		decodeFail(state, "invalid number")
	end
	local byte = string.byte(text, pos)
	if byte == 48 then
		pos += 1
	elseif byte >= 49 and byte <= 57 then
		pos += 1
		while pos <= len do
			local digit = string.byte(text, pos)
			if digit >= 48 and digit <= 57 then
				pos += 1
			else
				break
			end
		end
	else
		state.pos = pos
		decodeFail(state, "invalid number")
	end
	if pos <= len and string.byte(text, pos) == 46 then
		pos += 1
		local digitStart = pos
		while pos <= len do
			local digit = string.byte(text, pos)
			if digit >= 48 and digit <= 57 then
				pos += 1
			else
				break
			end
		end
		if pos == digitStart then
			state.pos = pos
			decodeFail(state, "invalid number fraction")
		end
	end
	if pos <= len then
		local marker = string.byte(text, pos)
		if marker == 101 or marker == 69 then
			pos += 1
			if pos <= len then
				local sign = string.byte(text, pos)
				if sign == 43 or sign == 45 then
					pos += 1
				end
			end
			local digitStart = pos
			while pos <= len do
				local digit = string.byte(text, pos)
				if digit >= 48 and digit <= 57 then
					pos += 1
				else
					break
				end
			end
			if pos == digitStart then
				state.pos = pos
				decodeFail(state, "invalid number exponent")
			end
		end
	end
	local number = tonumber(string.sub(text, start, pos - 1))
	if number == nil then
		state.pos = start
		decodeFail(state, "invalid number")
	end
	if number ~= number or number == math.huge or number == -math.huge then
		state.pos = start
		decodeFail(state, "number out of range")
	end
	state.pos = pos
	return number
end

local parseObject, parseArray

local function parseValue(state, depth)
	if depth > MAX_DEPTH then
		decodeFail(state, "nesting too deep")
	end
	skipWhitespace(state)
	local text = state.text
	local pos = state.pos
	if pos > state.len then
		decodeFail(state, "unexpected end of input")
	end
	local byte = string.byte(text, pos)
	if byte == 123 then
		return parseObject(state, depth)
	elseif byte == 91 then
		return parseArray(state, depth)
	elseif byte == 34 then
		return parseString(state)
	elseif byte == 45 or (byte >= 48 and byte <= 57) then
		return parseNumber(state)
	elseif byte == 116 then
		if string.sub(text, pos, pos + 3) == "true" then
			state.pos = pos + 4
			return true
		end
	elseif byte == 102 then
		if string.sub(text, pos, pos + 4) == "false" then
			state.pos = pos + 5
			return false
		end
	elseif byte == 110 then
		if string.sub(text, pos, pos + 3) == "null" then
			state.pos = pos + 4
			return nil
		end
	end
	decodeFail(state, "unexpected character")
end

parseObject = function(state, depth)
	state.pos += 1
	skipWhitespace(state)
	local result = {}
	if state.pos <= state.len and string.byte(state.text, state.pos) == 125 then
		state.pos += 1
		return result
	end
	while true do
		skipWhitespace(state)
		if state.pos > state.len or string.byte(state.text, state.pos) ~= 34 then
			decodeFail(state, "expected string key")
		end
		local key = parseString(state)
		skipWhitespace(state)
		if state.pos > state.len or string.byte(state.text, state.pos) ~= 58 then
			decodeFail(state, "expected ':' after key")
		end
		state.pos += 1
		result[key] = parseValue(state, depth + 1)
		skipWhitespace(state)
		if state.pos > state.len then
			decodeFail(state, "unexpected end of input")
		end
		local byte = string.byte(state.text, state.pos)
		if byte == 44 then
			state.pos += 1
		elseif byte == 125 then
			state.pos += 1
			return result
		else
			decodeFail(state, "expected ',' or '}'")
		end
	end
end

parseArray = function(state, depth)
	state.pos += 1
	skipWhitespace(state)
	local result = {}
	local index = 1
	if state.pos <= state.len and string.byte(state.text, state.pos) == 93 then
		state.pos += 1
		return result
	end
	while true do
		local value = parseValue(state, depth + 1)
		if value ~= nil then
			result[index] = value
		end
		index += 1
		skipWhitespace(state)
		if state.pos > state.len then
			decodeFail(state, "unexpected end of input")
		end
		local byte = string.byte(state.text, state.pos)
		if byte == 44 then
			state.pos += 1
		elseif byte == 93 then
			state.pos += 1
			return result
		else
			decodeFail(state, "expected ',' or ']'")
		end
	end
end

function JSON.decode(text)
	if type(text) ~= "string" then
		return nil, "JSON decode error: expected string input"
	end
	local state = {
		text = text,
		pos = 1,
		len = #text,
	}
	local ok, result = pcall(parseValue, state, 0)
	if not ok then
		return nil, tostring(result)
	end
	skipWhitespace(state)
	if state.pos <= state.len then
		return nil, string.format("JSON decode error at position %d: trailing characters", state.pos)
	end
	return result
end

return JSON
