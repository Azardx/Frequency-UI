local Test = {}

local cases = {}

local function describe(value, seen)
	local kind = type(value)
	if kind == "string" then
		return string.format("%q", value)
	elseif kind == "table" then
		seen = seen or {}
		if seen[value] then
			return "<cycle>"
		end
		seen[value] = true
		local parts = {}
		for key, item in pairs(value) do
			table.insert(parts, "[" .. describe(key, seen) .. "] = " .. describe(item, seen))
		end
		seen[value] = nil
		table.sort(parts)
		return "{" .. table.concat(parts, ", ") .. "}"
	end
	return tostring(value)
end

local function deepEqual(a, b, seen)
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	if rawequal(a, b) then
		return true
	end
	seen = seen or {}
	local mapped = seen[a]
	if mapped then
		if mapped[b] then
			return true
		end
	else
		mapped = {}
		seen[a] = mapped
	end
	mapped[b] = true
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

local function failure(msg, detail)
	if msg ~= nil then
		return tostring(msg) .. ": " .. detail
	end
	return detail
end

local function raise(msg)
	error(msg, 3)
end

function Test.case(name, fn)
	if type(name) ~= "string" or name == "" then
		error("Test.case requires a non-empty name", 2)
	end
	if type(fn) ~= "function" then
		error("Test.case requires a function", 2)
	end
	table.insert(cases, { name = name, fn = fn })
end

function Test.deepEqual(a, b, msg)
	if not deepEqual(a, b) then
		raise(failure(msg, "expected " .. describe(b) .. ", got " .. describe(a)))
	end
end

function Test.equal(actual, expected, msg)
	local ok
	if type(actual) == "table" and type(expected) == "table" then
		ok = deepEqual(actual, expected)
	else
		ok = actual == expected
	end
	if not ok then
		raise(failure(msg, "expected " .. describe(expected) .. ", got " .. describe(actual)))
	end
end

function Test.truthy(value, msg)
	if not value then
		raise(failure(msg, "expected truthy value, got " .. describe(value)))
	end
end

function Test.falsy(value, msg)
	if value then
		raise(failure(msg, "expected falsy value, got " .. describe(value)))
	end
end

function Test.near(a, b, eps)
	eps = eps or 1e-6
	local ok = type(a) == "number" and type(b) == "number" and (a == b or math.abs(a - b) <= eps)
	if not ok then
		raise("expected " .. describe(b) .. " within " .. tostring(eps) .. ", got " .. describe(a))
	end
end

function Test.errors(fn: () -> any, substr: string?)
	if type(fn) ~= "function" then
		error("Test.errors requires a function", 2)
	end
	local ok, err = pcall(fn)
	if ok then
		local detail = "expected function to raise an error, but it returned"
		if substr ~= nil then
			detail ..= " (expected error containing " .. describe(substr) .. ")"
		end
		raise(detail)
	end
	local message = tostring(err)
	if substr ~= nil and not string.find(message, substr, 1, true) then
		raise("expected error containing " .. describe(substr) .. ", got " .. describe(message))
	end
end

function Test.finish()
	local passed, failed = 0, 0
	local failures = {}
	for _, item in ipairs(cases) do
		local ok, err = xpcall(item.fn, function(e)
			return tostring(e)
		end)
		if ok then
			passed += 1
		else
			failed += 1
			table.insert(failures, "FAIL " .. item.name .. ": " .. err)
		end
	end
	cases = {}
	for _, line in ipairs(failures) do
		print(line)
	end
	print(string.format("%d passed, %d failed", passed, failed))
	if failed > 0 then
		error(string.format("%d test(s) failed", failed), 0)
	end
	return passed, failed
end

return Test
