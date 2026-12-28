-- tests/Signal.test.luau
local Test = require("Test")
local Signal = require("Core.Signal")

Test.case("signal fires listeners in order and disconnects", function()
	local s = Signal.new()
	local seen = {}
	local c1 = s:Connect(function(v) table.insert(seen, "a" .. v) end)
	s:Connect(function(v) table.insert(seen, "b" .. v) end)
	s:Fire(1)
	c1.Disconnect()
	s:Fire(2)
	Test.equal(table.concat(seen, ","), "a1,b1,b2")
	Test.falsy(c1.Connected)
end)

Test.case("signal once and error isolation", function()
	local s = Signal.new()
	local calls = 0
	s:Once(function() calls += 1 end)
	s:Connect(function() error("boom") end)
	s:Connect(function() calls += 10 end)
	s:Fire(); s:Fire()
	-- Once runs once (+1); the erroring listener is isolated, so the +10 listener runs on both fires.
	Test.equal(calls, 21)
end)

Test.case("signal passes arguments and once disconnects before calling", function()
	local s = Signal.new()
	local seen = {}
	local once
	once = s:Once(function(a, b, c)
		seen[#seen + 1] = { a, b, c, once.Connected }
	end)
	Test.truthy(once.Connected)
	s:Fire("x", 2, nil)
	Test.falsy(once.Connected)
	Test.equal(#seen, 1)
	Test.equal(seen[1][1], "x")
	Test.equal(seen[1][2], 2)
	Test.equal(seen[1][3], nil)
	Test.falsy(seen[1][4])
	local c = s:Connect(function() end)
	Test.truthy(c.Connected)
	c.Disconnect()
	c.Disconnect()
	Test.falsy(c.Connected)
end)

Test.case("signal disconnect during fire skips later listeners", function()
	local s = Signal.new()
	local seen = {}
	local c1, c2, added
	c1 = s:Connect(function()
		seen[#seen + 1] = "a"
		c1.Disconnect()
		c2.Disconnect()
		added = s:Connect(function() seen[#seen + 1] = "late" end)
	end)
	c2 = s:Connect(function() seen[#seen + 1] = "b" end)
	s:Fire()
	Test.equal(table.concat(seen, ","), "a")
	s:Fire()
	Test.equal(table.concat(seen, ","), "a,late")
	Test.truthy(added.Connected)
end)

Test.case("signal keeps registration order after middle disconnect", function()
	local s = Signal.new()
	local seen = {}
	local connections = {}
	for index = 1, 4 do
		local which = index
		connections[which] = s:Connect(function() seen[#seen + 1] = which end)
	end
	connections[2].Disconnect()
	connections[4]:Disconnect()
	s:Fire()
	Test.equal(table.concat(seen, ","), "1,3")
	Test.falsy(connections[2].Connected)
	Test.falsy(connections[4].Connected)
	Test.truthy(connections[1].Connected)
	Test.truthy(connections[3].Connected)
end)

Test.case("signal disconnect all stops notifications and allows reconnect", function()
	local s = Signal.new()
	local calls = 0
	local c1 = s:Connect(function() calls += 1 end)
	s:Once(function() calls += 100 end)
	s:DisconnectAll()
	Test.falsy(c1.Connected)
	s:Fire()
	Test.equal(calls, 0)
	s:Connect(function() calls += 1 end)
	s:Fire()
	Test.equal(calls, 1)
end)
