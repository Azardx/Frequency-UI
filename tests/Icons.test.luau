-- tests/Icons.test.luau
local Test = require("Test")
local Icons = require("Core.Icons")
local REQUIRED = { "house", "settings", "folder", "search", "x", "chevron-down", "chevron-right",
	"chevron-up", "info", "star", "sparkles", "user", "users", "flag", "zap", "sliders-horizontal",
	"list", "play", "pause", "gauge", "shield", "palette", "terminal", "puzzle", "globe", "pin",
	"plus", "refresh-cw", "check", "circle-alert", "triangle-alert", "trash-2", "save", "upload",
	"download", "moon", "sun", "eye", "code", "keyboard", "bell", "activity", "layout-dashboard",
	"bolt", "clock", "wifi", "server", "monitor", "lock", "copy", "layers", "power", "log-out",
	"wrench", "compass", "box", "mouse-pointer-2", "type", "image", "gamepad-2", "timer",
	"volume-2", "music" }
Test.case("builtin icons resolve to valid asset ids", function()
	Test.equal(Icons.resolve("house"), "rbxassetid://98755624629571")
	Test.equal(Icons.resolve("x"), "rbxassetid://110786993356448")
	Test.equal(Icons.resolve("check"), "rbxassetid://93898873302694")
	for _, name in ipairs(REQUIRED) do
		local id = Icons.resolve(name)
		Test.truthy(id and id:match("^rbxassetid://%d+$"), "bad icon " .. name)
	end
end)
Test.case("raw assets, urls, unknown and register", function()
	Test.equal(Icons.resolve("rbxassetid://1"), "rbxassetid://1")
	Test.equal(Icons.resolve("https://example.com/a.png"), "https://example.com/a.png")
	Test.equal(Icons.resolve("does-not-exist"), nil)
	Test.equal(Icons.resolve(nil), nil)
	Icons.register({ pump = "rbxassetid://42" })
	Test.truthy(Icons.has("pump")); Test.equal(Icons.resolve("pump"), "rbxassetid://42")
end)

Test.case("spot check ids from upstream lucide source", function()
	Test.equal(Icons.resolve("search"), "rbxassetid://121018724060431")
	Test.equal(Icons.resolve("settings"), "rbxassetid://80758916183665")
	Test.equal(Icons.resolve("chevron-down"), "rbxassetid://134243273101015")
	Test.equal(Icons.resolve("chevron-right"), "rbxassetid://92473583511724")
	Test.equal(Icons.resolve("chevron-up"), "rbxassetid://122444883127455")
	Test.equal(Icons.resolve("star"), "rbxassetid://136141469398409")
end)

Test.case("has, raw schemes and invalid input never error", function()
	Icons.register({ pump = "rbxassetid://42" })
	Test.truthy(Icons.has("house"))
	Test.truthy(Icons.has("pump"))
	Test.falsy(Icons.has("does-not-exist"))
	Test.falsy(Icons.has("rbxassetid://1"))
	Test.falsy(Icons.has(nil))
	Test.equal(Icons.resolve("http://example.com/b.png"), "http://example.com/b.png")
	Test.equal(Icons.resolve("rbxassetid://0"), "rbxassetid://0")
	Test.equal(Icons.resolve(""), nil)
	Test.equal(Icons.resolve("rbxassetid://"), "rbxassetid://")
	Test.equal(Icons.resolve(123), nil)
	Test.equal(Icons.resolve({}), nil)
	Test.equal(Icons.resolve("https://"), "https://")
end)

Test.case("register overrides builtins and ignores bad entries", function()
	Icons.register({ star = "rbxassetid://555", custom = "https://cdn.example/c.png" })
	Test.equal(Icons.resolve("star"), "rbxassetid://555")
	Test.equal(Icons.resolve("custom"), "https://cdn.example/c.png")
	Test.truthy(Icons.has("star"))
	Test.truthy(Icons.has("custom"))
	Icons.register(nil)
	Icons.register("nope")
	Icons.register({ badValue = 5, badName = true, [1] = "rbxassetid://7" })
	Test.falsy(Icons.has("badValue"))
	Test.falsy(Icons.has("1"))
	Test.equal(Icons.resolve("house"), "rbxassetid://98755624629571")
	Icons.register({ star = "rbxassetid://136141469398409" })
	Test.equal(Icons.resolve("star"), "rbxassetid://136141469398409")
end)
