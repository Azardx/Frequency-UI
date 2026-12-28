-- tests/JSON.test.luau
local Test = require("Test")
local JSON = require("Core.JSON")

Test.case("json roundtrip and canonical object order", function()
	Test.equal(JSON.encode({ b = 1, a = { 1, 2, "x" } }), '{"a":[1,2,"x"],"b":1}')
	Test.equal(JSON.encode({}), "{}")
	local v, err = JSON.decode('{"a":[1,true,null,"hi\\n"],"n":1.5}')
	Test.equal(err, nil)
	Test.equal(v.a[1], 1); Test.equal(v.a[2], true); Test.equal(v.n, 1.5); Test.equal(v.a[4], "hi\n")
end)

Test.case("json rejects invalid input", function()
	local v, err = JSON.decode("{oops")
	Test.equal(v, nil); Test.truthy(err)
	Test.errors(function() JSON.encode(function() end) end)
	Test.errors(function() JSON.encode(0 / 0) end)
	Test.equal(JSON.decode("null"), nil)
end)

Test.case("json encodes primitives, escapes and integer numbers", function()
	Test.equal(JSON.encode(true), "true")
	Test.equal(JSON.encode(false), "false")
	Test.equal(JSON.encode(10), "10")
	Test.equal(JSON.encode(-10), "-10")
	Test.equal(JSON.encode(1.5), "1.5")
	Test.equal(JSON.encode("hi"), '"hi"')
	Test.equal(JSON.encode('\b\f\n\r\t"\\'), '"\\b\\f\\n\\r\\t\\"\\\\"')
	Test.equal(JSON.encode("\1"), '"\\u0001"')
	Test.equal(JSON.encode("\31"), '"\\u001f"')
	local text = 'line1\n\t"quoted" \\ \1 end'
	Test.equal(JSON.decode(JSON.encode(text)), text)
end)

Test.case("json arrays, objects and null", function()
	Test.equal(JSON.encode({ 1, 2, 3 }), "[1,2,3]")
	Test.equal(JSON.encode({ x = 1, [1] = 2 }), '{"1":2,"x":1}')
	Test.equal(JSON.encode({ [1] = "a", [3] = "c" }), '{"1":"a","3":"c"}')
	Test.equal(JSON.encode({ z = { y = 1, x = 2 } }), '{"z":{"x":2,"y":1}}')
	local v = JSON.decode('{"a":null,"b":{"c":null}}')
	Test.equal(v.a, nil)
	Test.equal(v.b.c, nil)
	Test.deepEqual(JSON.decode("[]"), {})
	Test.equal(#JSON.decode("[1,2,3]"), 3)
	Test.equal(JSON.decode('"\\u0041\\u00e9"'), "A" .. string.char(0xC3, 0xA9))
	Test.equal(JSON.decode('"\\uD83D\\uDE00"'), string.char(0xF0, 0x9F, 0x98, 0x80))
end)

Test.case("json rejects non-finite, circular and trailing garbage", function()
	local v, err = JSON.decode("1e999")
	Test.equal(v, nil); Test.truthy(err)
	Test.errors(function() JSON.encode(0 / 0) end)
	Test.errors(function() JSON.encode(math.huge) end)
	Test.errors(function() JSON.encode(nil) end)
	Test.errors(function() JSON.encode({ [true] = 1 }) end)
	Test.errors(function() JSON.encode({ fn = function() end }) end)
	Test.errors(function() JSON.encode({ [1] = 1, [true] = 2 }) end)
	local circular = {}
	circular.self = circular
	Test.errors(function() JSON.encode(circular) end)
	local shared = { 1 }
	Test.equal(JSON.encode({ a = shared, b = shared }), '{"a":[1],"b":[1]}')
	local a, aerr = JSON.decode("1 2")
	Test.equal(a, nil); Test.truthy(aerr)
	local b, berr = JSON.decode("{} x")
	Test.equal(b, nil); Test.truthy(berr)
	local c, cerr = JSON.decode("")
	Test.equal(c, nil); Test.truthy(cerr)
end)

Test.case("json decode rejects malformed text", function()
	local invalid = { "[1,]", '{"a":1,}', '"unterminated', '"\\q"', "01", "+1", ".5", "1.", "tru", "[1 2]", '{"a" 1}', "'x'", '"a\nb"' }
	for _, text in ipairs(invalid) do
		local value, err = JSON.decode(text)
		Test.equal(value, nil, "expected failure for " .. text)
		Test.truthy(err, "expected error message for " .. text)
	end
	local _, err = JSON.decode(123)
	Test.truthy(err)
end)

Test.case("json pretty output roundtrips", function()
	local value = { a = { 1, 2 }, b = "x", c = true }
	local pretty = JSON.encode(value, true)
	local expected = '{\n  "a": [\n    1,\n    2\n  ],\n  "b": "x",\n  "c": true\n}'
	Test.equal(pretty, expected)
	Test.deepEqual(JSON.decode(pretty), value)
end)
