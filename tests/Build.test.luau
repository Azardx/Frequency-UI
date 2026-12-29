-- tests/Build.test.luau
local Test = require("Test")
local Frequency = require("Init")
local Icons = require("Core.Icons")
Test.case("init exposes version", function()
	Test.equal(Frequency.Version, "1.0.0")
end)

Test.case("Frequency entry points accept dot and colon calls", function()
	Frequency.RegisterIcons({ dx_dot_test = "rbxassetid://111" })
	Test.equal(Icons.resolve("dx_dot_test"), "rbxassetid://111")
	Frequency:RegisterIcons({ dx_dot_test = "rbxassetid://222" })
	Test.equal(Icons.resolve("dx_dot_test"), "rbxassetid://222")
end)
