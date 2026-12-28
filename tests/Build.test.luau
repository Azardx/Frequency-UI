-- tests/Build.test.luau
local Test = require("Test")
local Frequency = require("Init")
Test.case("init exposes version", function()
	Test.equal(Frequency.Version, "1.0.0")
end)
