-- tests/Util.test.luau
local Test = require("Test")
local Util = require("Core.Util")
local Shim = require("Shim")

local DARK_TEXT = Color3.fromRGB(11, 12, 14)
local WHITE = Color3.new(1, 1, 1)

local function linearChannel(channel)
	if channel <= 0.04045 then
		return channel / 12.92
	end
	return ((channel + 0.055) / 1.055) ^ 2.4
end

local function contrastRatio(first, second)
	local function luminance(color)
		return 0.2126 * linearChannel(color.R) + 0.7152 * linearChannel(color.G) + 0.0722 * linearChannel(color.B)
	end
	local a = luminance(first)
	local b = luminance(second)
	return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05)
end

Test.case("snap and roundTo clean float drift", function()
	Test.equal(Util.roundTo(0.30000000000000004), 0.3)
	Test.equal(Util.snap(13.7, 0, 100, 5), 15)
	Test.equal(Util.snap(999, 0, 100, 5), 100)
	Test.equal(Util.snap(-4, 0, 100, 5), 0)
end)

Test.case("clamp, roundTo options and snap edge cases", function()
	Test.equal(Util.clamp(5, 0, 10), 5)
	Test.equal(Util.clamp(-1, 0, 10), 0)
	Test.equal(Util.clamp(11, 0, 10), 10)
	Test.equal(Util.roundTo(1.23456, 2), 1.23)
	Test.equal(Util.roundTo(1.23456), 1.235)
	Test.equal(Util.snap(2.53, 0, 10, 0), 3)
	Test.equal(Util.snap(0.3, 0, 1, 0.1), 0.3)
	Test.equal(Util.snap(1, 0, 1, -5), 1)
	Test.equal(Util.snap(10, 3, 10, 4), 10)
end)

Test.case("deepEqual and copy", function()
	Test.truthy(Util.deepEqual({ a = { 1, 2 } }, { a = { 1, 2 } }))
	Test.falsy(Util.deepEqual({ a = 1 }, { a = 2 }))
	local t = { x = 1 }; local c = Util.copy(t); c.x = 2
	Test.equal(t.x, 1)
end)

Test.case("deepEqual handles nesting, extra keys and nil", function()
	Test.truthy(Util.deepEqual(nil, nil))
	Test.falsy(Util.deepEqual(nil, {}))
	Test.falsy(Util.deepEqual({ 1, 2 }, { 1, 2, 3 }))
	Test.falsy(Util.deepEqual({ a = 1, b = 2 }, { a = 1 }))
	Test.falsy(Util.deepEqual({ { 1 } }, { { 2 } }))
	Test.truthy(Util.deepEqual("x", "x"))
	local t = { a = { 1 } }
	local c = Util.copy(t)
	Test.truthy(c.a == t.a)
end)

Test.case("deepEqual compares Color3 by components and rejects plain tables", function()
	local c1 = Color3.new(0.1, 0.2, 0.3)
	local c2 = Color3.new(0.1, 0.2, 0.3)
	Test.truthy(Util.deepEqual(c1, c2))
	Test.falsy(Util.deepEqual(c1, Color3.new(0.1, 0.2, 0.4)))
	Test.falsy(Util.deepEqual(Color3.new(0.1, 0.2, 0.3), Color3.new(0.1, 0.3, 0.3)))
	Test.truthy(Util.deepEqual({ color = c1 }, { color = c2 }))
	Test.falsy(Util.deepEqual({ color = c1 }, { color = Color3.new(0.1, 0.2, 0.4) }))
	Test.falsy(Util.deepEqual(c1, { R = 0.1, G = 0.2, B = 0.3 }))
	Test.falsy(Util.deepEqual({ R = 0.1, G = 0.2, B = 0.3 }, c1))
end)

Test.case("formatNumber, keyName, contrastColor", function()
	Test.equal(Util.formatNumber(10), "10")
	Test.equal(Util.formatNumber(1.5), "1.5")
	Test.equal(Util.keyName({ Name = "RightShift" }), "RightShift")
	local dark = Util.contrastColor(Color3.new(1, 1, 1))
	Test.near(dark.R, 11 / 255, 0.001)
	local light = Util.contrastColor(Color3.new(0, 0, 0))
	Test.equal(light, Color3.new(1, 1, 1))
	Test.falsy(Util.safeCall(function() error("x") end))
end)

Test.case("formatNumber trims, keyName, trim and contrast edges", function()
	Test.equal(Util.formatNumber(1.23456), "1.235")
	Test.equal(Util.formatNumber(2.0001), "2")
	Test.equal(Util.formatNumber(-0.5), "-0.5")
	Test.equal(Util.formatNumber(0), "0")
	Test.equal(Util.formatNumber(0.1 + 0.2), "0.3")
	Test.equal(Util.keyName("F"), "F")
	Test.equal(Util.keyName(nil), nil)
	Test.equal(Util.keyName(123), nil)
	Test.equal(Util.keyName({}), nil)
	Test.equal(Util.trim("  hi there \t\n"), "hi there")
	Test.equal(Util.trim(""), "")
	local mid = Util.contrastColor(Color3.new(0.4, 0.4, 0.4))
	Test.equal(mid, Color3.new(1, 1, 1))
	local bright = Util.contrastColor(Color3.new(0.9, 0.9, 0.9))
	Test.near(bright.R, 11 / 255, 0.001)
	Test.near(bright.G, 12 / 255, 0.001)
	Test.near(bright.B, 14 / 255, 0.001)
end)

Test.case("contrastColor uses WCAG linear luminance and picks the higher ratio", function()
	Test.equal(Util.contrastColor(Color3.fromRGB(128, 128, 128)), DARK_TEXT)
	Test.equal(Util.contrastColor(Color3.fromRGB(10, 132, 255)), DARK_TEXT)
	Test.equal(Util.contrastColor(WHITE), DARK_TEXT)
	Test.equal(Util.contrastColor(DARK_TEXT), WHITE)
	Test.equal(Util.contrastColor(Color3.fromRGB(119, 119, 119)), WHITE)
	Test.equal(Util.contrastColor(Color3.fromRGB(120, 120, 120)), DARK_TEXT)
	local samples = {
		Color3.fromRGB(128, 128, 128),
		Color3.fromRGB(10, 132, 255),
		Color3.fromRGB(119, 119, 119),
		Color3.fromRGB(120, 120, 120),
		Color3.fromRGB(255, 230, 0),
		Color3.fromRGB(20, 40, 200),
		Color3.fromRGB(0, 0, 0),
		WHITE,
		DARK_TEXT,
	}
	for _, sample in ipairs(samples) do
		local expected = WHITE
		if contrastRatio(sample, DARK_TEXT) >= contrastRatio(sample, WHITE) then
			expected = DARK_TEXT
		end
		Test.equal(Util.contrastColor(sample), expected)
	end
end)

Test.case("roundTo rounds negative halves away from zero", function()
	Test.equal(Util.roundTo(-1.25, 1), -1.3)
	Test.equal(Util.roundTo(-1.24, 1), -1.2)
	Test.equal(Util.roundTo(-0.5), -0.5)
end)

Test.case("deepCopy copies nested tables and preserves Color3 and NONE", function()
	local color = Color3.new(0.2, 0.4, 0.6)
	local src = { nested = { list = { 1, 2 } }, color = color, none = Util.NONE }
	local copy = Util.deepCopy(src)
	copy.nested.list[1] = 99
	Test.equal(src.nested.list[1], 1)
	Test.truthy(copy.nested ~= src.nested)
	Test.equal(copy.color, color)
	Test.truthy(copy.none == Util.NONE)
	Test.equal(Util.deepCopy(5), 5)
	Test.equal(Util.deepCopy("x"), "x")
	Test.equal(Util.deepCopy(nil), nil)
end)

Test.case("deepCopy preserves cycles and alias identity", function()
	local loop = { a = 1 }
	loop.self = loop
	local shared = { value = 2 }
	local src = { first = shared, second = shared, loop = loop }
	local copy = Util.deepCopy(src)
	Test.truthy(copy.loop.self == copy.loop)
	Test.truthy(copy.first == copy.second)
	Test.truthy(copy.first ~= shared)
end)

Test.case("dualizeHandle supports dot and colon calls", function()
	local handle = { Instance = {} }
	local stored = "init"
	handle.Get = function() return stored end
	handle.Set = function(value) local old = stored; stored = value; return value ~= old end
	handle.Add = function(a, b) return a + b end
	Util.dualizeHandle(handle)
	Util.dualizeHandle(handle)
	Test.equal(handle.Get(), "init")
	Test.equal(handle:Get(), "init")
	Test.truthy(handle.Set("a"))
	Test.truthy(handle:Set("b"))
	Test.equal(handle:Get(), "b")
	Test.falsy(handle:Set("b"))
	Test.equal(handle.Get(), "b")
	Test.equal(handle.Add(2, 3), 5)
	Test.equal(handle:Add(2, 3), 5)
end)

Test.case("safeCall returns values and warns on errors", function()
	local ok, sum, product = Util.safeCall(function(a, b) return a + b, a * b end, 2, 5)
	Test.truthy(ok)
	Test.equal(sum, 7)
	Test.equal(product, 10)
	local before = #Shim.warnings
	local failed, err = Util.safeCall(function() error("kaboom") end)
	Test.falsy(failed)
	Test.equal(err, nil)
	Test.equal(#Shim.warnings, before + 1)
	Test.truthy(string.find(Shim.warnings[#Shim.warnings], "[Frequency]", 1, true) ~= nil)
	Test.truthy(string.find(Shim.warnings[#Shim.warnings], "kaboom", 1, true) ~= nil)
end)
