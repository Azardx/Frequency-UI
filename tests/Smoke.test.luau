-- tests/Smoke.test.luau
local Test = require("Test")
Test.case("harness runs", function()
	Test.equal(1 + 1, 2)
end)
