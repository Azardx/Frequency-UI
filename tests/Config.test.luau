-- tests/Config.test.luau
local Test = require("Test")
local Config = require("Core.Config")
local Util = require("Core.Util")

Test.case("config persists flags and named configs and reloads them", function()
	local files = {}
	local fs = { read = function(path) return files[path] end,
		write = function(path, content) files[path] = content; return true end }
	local cfg = Config.new({ folder = "Hub", read = fs.read, write = fs.write })
	Test.equal(cfg.path, "Frequency/Hub.json")
	cfg:SetFlags({ speed = 16, color = Color3.new(1, 0.5, 0.25) })
	Test.truthy(cfg:SaveConfig("pvp", { esp = true }))
	Test.truthy(cfg:Persist())
	Test.truthy(files["Frequency/Hub.json"]:find('"__type":"Color3"', 1, true) ~= nil)
	local cfg2 = Config.new({ folder = "Hub", read = fs.read, write = fs.write })
	Test.equal(cfg2:GetFlags().speed, 16)
	Test.near(cfg2:GetFlags().color.R, 1, 0.001)
	Test.deepEqual(cfg2:LoadConfig("pvp"), { esp = true })
	cfg2:SaveConfig("alpha", { a = 1 })
	Test.equal(cfg2:ListConfigs()[1], "alpha")
	Test.truthy(cfg2:DeleteConfig("pvp")); Test.equal(cfg2:LoadConfig("pvp"), nil)
end)

Test.case("config tolerates corrupt data, bad names and missing fs", function()
	local corrupt = Config.new({ folder = "Bad", read = function() return "{not json" end,
		write = function() return false end })
	Test.deepEqual(corrupt:GetFlags(), {})
	Test.falsy(corrupt:Persist())
	local inf = Config.new({ folder = "Inf", read = function() return '{"version":1,"flags":{"n":1e999}}' end })
	Test.deepEqual(inf:GetFlags(), {})
	local odd = Config.new({ folder = "Odd", read = function() return '{"version":1,"flags":{"ok":1},"configs":"nope"}' end })
	Test.equal(odd:GetFlags().ok, 1); Test.deepEqual(odd:ListConfigs(), {})
	local mem = Config.new({})
	Test.equal(mem.path, nil)
	Test.truthy(mem:SaveConfig("x", { a = 1 }))
	Test.deepEqual(mem:LoadConfig("x"), { a = 1 })
	Test.falsy(mem:Persist())
	Test.falsy(mem:SaveConfig("", {}))
	Test.falsy(mem:SaveConfig("y", "nope"))
	Test.equal(mem:LoadConfig("y"), nil)
end)

Test.case("config drops malformed values and non-table roots", function()
	local arrayRoot = Config.new({ folder = "Arr", read = function() return "[]" end })
	Test.deepEqual(arrayRoot:GetFlags(), {})
	Test.deepEqual(arrayRoot:ListConfigs(), {})
	local text = '{"version":1,"flags":{"good":1,"bad":{"__type":"Color3","r":"x","g":0,"b":0},'
		.. '"range":{"__type":"Color3","r":2,"g":0,"b":0},"nested":{"a":1,"c":{"__type":"Color3","r":0.5,"g":0,"b":1}}},'
		.. '"configs":{"ok":{"k":true},"bad":5,"empty":{},"marker":{"__type":"Color3","r":0.1,"g":0.2,"b":0.3}}}'
	local cfg = Config.new({ folder = "Mal", read = function() return text end })
	local flags = cfg:GetFlags()
	Test.equal(flags.good, 1)
	Test.equal(flags.bad, nil)
	Test.equal(flags.range, nil)
	Test.equal(flags.nested.a, 1)
	Test.near(flags.nested.c.R, 0.5, 0.001)
	Test.deepEqual(cfg:LoadConfig("ok"), { k = true })
	Test.equal(cfg:LoadConfig("bad"), nil)
	Test.equal(cfg:LoadConfig("marker"), nil)
	Test.deepEqual(cfg:LoadConfig("empty"), {})
	Test.deepEqual(cfg:ListConfigs(), { "empty", "ok" })
end)

Test.case("config catches fs errors and handles missing fs functions", function()
	local readErr = Config.new({ folder = "Err", read = function() error("boom") end })
	Test.deepEqual(readErr:GetFlags(), {})
	local noRead = Config.new({ folder = "NoRead" })
	Test.equal(noRead.path, "Frequency/NoRead.json")
	Test.deepEqual(noRead:GetFlags(), {})
	Test.falsy(noRead:Persist())
	local saved
	local writeOnly = Config.new({ folder = "W", write = function(path, content)
		saved = path .. "\n" .. content
		return true
	end })
	writeOnly:SetFlags({ a = 1 })
	Test.truthy(writeOnly:Persist())
	Test.truthy(saved:find('"flags":{"a":1}', 1, true) ~= nil)
	local writeErr = Config.new({ folder = "T", write = function() error("disk") end })
	Test.falsy(writeErr:Persist())
	local weird = Config.new({ folder = "N", read = 42, write = "x" })
	Test.falsy(weird:Persist())
end)

Test.case("config persist returns false on circular flags without writing", function()
	local files = {}
	local written = 0
	local cfg = Config.new({
		folder = "Cycle",
		write = function(path, content)
			written += 1
			files[path] = content
			return true
		end,
	})
	local loop = {}
	loop.self = loop
	cfg:SetFlags({ data = loop })
	Test.falsy(cfg:Persist())
	Test.equal(written, 0)
	Test.equal(files["Frequency/Cycle.json"], nil)
end)

Test.case("config deep copies nested flags and snapshots", function()
	local mem = Config.new({})
	local source = { nested = { list = { 1, 2 } } }
	mem:SetFlags(source)
	source.nested.list[1] = 99
	Test.equal(mem:GetFlags().nested.list[1], 1)
	local got = mem:GetFlags()
	got.nested.list[1] = 42
	Test.equal(mem:GetFlags().nested.list[1], 1)
	local snapSource = { nested = { value = 1 } }
	Test.truthy(mem:SaveConfig("p", snapSource))
	snapSource.nested.value = 2
	local loaded = mem:LoadConfig("p")
	Test.equal(loaded.nested.value, 1)
	loaded.nested.value = 7
	Test.equal(mem:LoadConfig("p").nested.value, 1)
end)

Test.case("config roundtrips nil tombstones", function()
	local files = {}
	local fs = {
		read = function(path) return files[path] end,
		write = function(path, content) files[path] = content; return true end,
	}
	local cfg = Config.new({ folder = "Tomb", read = fs.read, write = fs.write })
	cfg:SetFlags({ cleared = Util.NONE, kept = 1 })
	Test.truthy(cfg:Persist())
	Test.truthy(files["Frequency/Tomb.json"]:find('"__type":"Nil"', 1, true) ~= nil)
	local reread = Config.new({ folder = "Tomb", read = fs.read, write = fs.write })
	Test.truthy(reread:GetFlags().cleared == Util.NONE)
	Test.equal(reread:GetFlags().kept, 1)
	Test.truthy(reread:SaveConfig("p", { cleared = Util.NONE }))
	Test.truthy(reread:LoadConfig("p").cleared == Util.NONE)
end)

Test.case("config copies snapshots, lists sorted names and roundtrips nested Color3", function()
	local files = {}
	local cfg = Config.new({ folder = "C", write = function(path, content)
		files[path] = content
		return true
	end })
	local source = { color = Color3.new(0.25, 0.5, 0.75) }
	cfg:SetFlags(source)
	source.color = Color3.new(1, 0, 0)
	Test.near(cfg:GetFlags().color.R, 0.25, 0.001)
	local got = cfg:GetFlags()
	got.color = nil
	Test.truthy(cfg:GetFlags().color ~= nil)
	Test.truthy(cfg:SaveConfig("b", { x = 1 }))
	Test.truthy(cfg:SaveConfig("a", { c = Color3.new(0.4, 0.5, 0.6), t = { 1, 2 } }))
	Test.deepEqual(cfg:ListConfigs(), { "a", "b" })
	local loaded = cfg:LoadConfig("a")
	loaded.x = 9
	Test.equal(cfg:LoadConfig("a").x, nil)
	Test.truthy(cfg:DeleteConfig("b"))
	Test.falsy(cfg:DeleteConfig("b"))
	Test.falsy(cfg:DeleteConfig(""))
	Test.equal(cfg:LoadConfig(""), nil)
	Test.equal(cfg:LoadConfig(7), nil)
	Test.falsy(cfg:SaveConfig(7, {}))
	Test.truthy(cfg:Persist())
	local reread = Config.new({ folder = "C", read = function(path) return files[path] end })
	Test.near(reread:GetFlags().color.B, 0.75, 0.001)
	local snapshot = reread:LoadConfig("a")
	Test.near(snapshot.c.G, 0.5, 0.001)
	Test.deepEqual(snapshot.t, { 1, 2 })
end)
