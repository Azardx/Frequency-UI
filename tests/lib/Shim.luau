local Shim = {}

Shim.warnings = {}

local Color3Meta = {
	__type = "Color3",
}

local function makeColor(r, g, b)
	return setmetatable({ R = r, G = g, B = b }, Color3Meta)
end

local Color3Lib = {}

function Color3Lib.new(r, g, b)
	return makeColor(r or 0, g or 0, b or 0)
end

function Color3Lib.fromRGB(r, g, b)
	return makeColor((r or 0) / 255, (g or 0) / 255, (b or 0) / 255)
end

local function shimTypeof(value)
	local kind = type(value)
	if kind == "table" then
		local meta = getmetatable(value)
		if type(meta) == "table" and meta.__type ~= nil then
			return meta.__type
		end
	end
	return kind
end

local function shimWarn(...)
	local parts = {}
	for index = 1, select("#", ...) do
		parts[index] = tostring(select(index, ...))
	end
	table.insert(Shim.warnings, table.concat(parts, " "))
end

function Shim.install()
	Color3 = Color3Lib
	typeof = shimTypeof
	if warn == nil then
		warn = shimWarn
	end
end

return Shim
