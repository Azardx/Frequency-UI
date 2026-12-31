local Util = {}

-- Sentinel stored for flags that were explicitly set to nil (cleared keybinds).
Util.NONE = {}

function Util.clamp(value, min, max)
	if value < min then
		return min
	elseif value > max then
		return max
	end
	return value
end

function Util.roundTo(value, decimals)
	local multiplier = 10 ^ (decimals or 3)
	if value < 0 then
		return math.ceil(value * multiplier - 0.5) / multiplier
	end
	return math.floor(value * multiplier + 0.5) / multiplier
end

function Util.snap(value, min, max, step)
	if step == nil or step <= 0 then
		step = 1
	end
	local clamped = Util.clamp(value, min, max)
	local steps = math.floor((clamped - min) / step + 0.5)
	local snapped = Util.clamp(min + steps * step, min, max)
	return Util.roundTo(snapped, 6)
end

local function deepEqual(a, b, seen)
	if rawequal(a, b) then
		return true
	end
	local kindA = typeof(a)
	local kindB = typeof(b)
	if kindA == "Color3" or kindB == "Color3" then
		if kindA == "Color3" and kindB == "Color3" then
			return a.R == b.R and a.G == b.G and a.B == b.B
		end
		return false
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	local mapped = seen[a]
	if mapped then
		if mapped[b] then
			return true
		end
		mapped[b] = true
	else
		seen[a] = { [b] = true }
	end
	for key, item in pairs(a) do
		if not deepEqual(item, b[key], seen) then
			return false
		end
	end
	for key in pairs(b) do
		if a[key] == nil then
			return false
		end
	end
	return true
end

function Util.deepEqual(a, b)
	return deepEqual(a, b, {})
end

function Util.copy(t)
	if type(t) ~= "table" then
		return t
	end
	local result = {}
	for key, value in pairs(t) do
		result[key] = value
	end
	return result
end

function Util.deepCopy(value, seen)
	if value == Util.NONE then
		return Util.NONE
	end
	if typeof(value) == "Color3" then
		return value
	end
	if type(value) ~= "table" then
		return value
	end
	seen = seen or {}
	local existing = seen[value]
	if existing ~= nil then
		return existing
	end
	local result = {}
	seen[value] = result
	for key, item in pairs(value) do
		result[key] = Util.deepCopy(item, seen)
	end
	return result
end

local dualized = setmetatable({}, { __mode = "k" })

function Util.dualizeHandle(handle)
	if type(handle) ~= "table" or dualized[handle] then
		return handle
	end
	dualized[handle] = true
	for key, value in pairs(handle) do
		if type(value) == "function" then
			handle[key] = function(first, ...)
				if first == handle then
					return value(...)
				end
				return value(first, ...)
			end
		end
	end
	return handle
end

function Util.safeCall(fn, ...)
	local results = table.pack(pcall(fn, ...))
	if not results[1] then
		warn("[Frequency] " .. tostring(results[2]))
		return false
	end
	return true, table.unpack(results, 2, results.n)
end

function Util.formatNumber(value)
	if type(value) ~= "number" then
		return tostring(value)
	end
	if value ~= value or value == math.huge or value == -math.huge then
		return tostring(value)
	end
	local rounded = Util.roundTo(value, 3)
	if rounded == 0 then
		rounded = 0
	end
	if rounded == math.floor(rounded) then
		return string.format("%.0f", rounded)
	end
	local text = string.format("%.3f", rounded)
	text = string.gsub(text, "0+$", "")
	text = string.gsub(text, "%.$", "")
	return text
end

function Util.keyName(value)
	if value == nil then
		return nil
	end
	if type(value) == "string" then
		return value
	end
	if type(value) == "table" or type(value) == "userdata" then
		local ok, name = pcall(function()
			return value.Name
		end)
		if ok and name ~= nil then
			return tostring(name)
		end
	end
	return nil
end

function Util.trim(s)
	if type(s) ~= "string" then
		return s
	end
	return (string.match(s, "^%s*(.-)%s*$"))
end

local function linearChannel(channel)
	if channel <= 0.04045 then
		return channel / 12.92
	end
	return ((channel + 0.055) / 1.055) ^ 2.4
end

local function luminance(r, g, b)
	return 0.2126 * linearChannel(r) + 0.7152 * linearChannel(g) + 0.0722 * linearChannel(b)
end

local function contrastRatio(first, second)
	local lighter = math.max(first, second)
	local darker = math.min(first, second)
	return (lighter + 0.05) / (darker + 0.05)
end

local DARK_LUMINANCE = luminance(11 / 255, 12 / 255, 14 / 255)

function Util.contrastColor(color)
	local value = luminance(color.R, color.G, color.B)
	if contrastRatio(value, DARK_LUMINANCE) >= contrastRatio(1, value) then
		return Color3.fromRGB(11, 12, 14)
	end
	return Color3.new(1, 1, 1)
end

Util.strict = false

function Util.checkKeys(scope, config, allowed)
	if not Util.strict or type(config) ~= "table" then
		return
	end
	for key in pairs(config) do
		if allowed[key] ~= true then
			warn("[Frequency] Strict: unknown option " .. tostring(scope) .. "." .. tostring(key))
		end
	end
end

return Util
