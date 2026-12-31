local JSON = require("Core.JSON")
local Util = require("Core.Util")

local Config = {}
Config.__index = Config
Config.VERSION = 2

local MIGRATIONS = {
	[1] = function(root)
		return root
	end,
}

local function isFinite(value)
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function encodeValue(value, stack)
	if value == Util.NONE then
		return { __type = "Nil" }
	end
	if typeof(value) == "Color3" then
		return { __type = "Color3", r = value.R, g = value.G, b = value.B }
	end
	if type(value) ~= "table" then
		return value
	end
	if stack[value] then
		error("cannot encode circular table", 0)
	end
	stack[value] = true
	local result = {}
	for key, item in pairs(value) do
		result[key] = encodeValue(item, stack)
	end
	stack[value] = nil
	return result
end

local function decodeValue(value)
	local kind = type(value)
	if kind == "table" then
		if value.__type == "Nil" then
			return true, Util.NONE
		end
		if value.__type == "Color3" then
			local r, g, b = value.r, value.g, value.b
			if isFinite(r) and isFinite(g) and isFinite(b)
				and r >= 0 and r <= 1 and g >= 0 and g <= 1 and b >= 0 and b <= 1 then
				return true, Color3.new(r, g, b)
			end
			return false, nil
		end
		local result = {}
		for key, item in pairs(value) do
			local ok, decoded = decodeValue(item)
			if ok then
				result[key] = decoded
			end
		end
		return true, result
	elseif kind == "number" then
		if not isFinite(value) then
			return false, nil
		end
		return true, value
	elseif kind == "string" or kind == "boolean" then
		return true, value
	end
	return false, nil
end

local function migrate(root)
	if type(root) ~= "table" then
		return nil
	end
	local version = root.version
	if version == nil then
		version = 1
	end
	if type(version) ~= "number" or version ~= math.floor(version) or version < 1 or version > Config.VERSION then
		return nil
	end
	while version < Config.VERSION do
		local step = MIGRATIONS[version]
		if step ~= nil then
			root = step(root) or root
		end
		version = version + 1
	end
	return root
end

local function decodeRoot(root)
	local flags = {}
	local configs = {}
	root = migrate(root)
	if root == nil then
		return flags, configs, false
	end
	if type(root.flags) == "table" then
		for key, value in pairs(root.flags) do
			local ok, decoded = decodeValue(value)
			if ok then
				flags[key] = decoded
			end
		end
	end
	if type(root.configs) == "table" then
		for name, snapshot in pairs(root.configs) do
			if type(name) == "string" and name ~= "" and typeof(snapshot) == "table" then
				local ok, decoded = decodeValue(snapshot)
				if ok and typeof(decoded) == "table" then
					configs[name] = decoded
				end
			end
		end
	end
	return flags, configs, true
end

local function encodeRoot(flags, configs)
	return JSON.encode({
		version = Config.VERSION,
		flags = encodeValue(flags or {}, {}),
		configs = encodeValue(configs or {}, {}),
	})
end

function Config.encodeText(flags, configs)
	local ok, content = pcall(encodeRoot, flags, configs)
	if ok and type(content) == "string" then
		return content
	end
	return nil
end

function Config.decodeText(text)
	if type(text) ~= "string" then
		return nil
	end
	local ok, root = pcall(JSON.decode, text)
	if not ok or type(root) ~= "table" then
		return nil
	end
	local flags, configs, valid = decodeRoot(root)
	if not valid then
		return nil
	end
	return flags, configs
end

function Config.new(opts)
	if type(opts) ~= "table" then
		opts = {}
	end
	local folder = opts.folder
	local path = nil
	if type(folder) == "string" and folder ~= "" then
		path = "Frequency/" .. folder .. ".json"
	end
	local self = setmetatable({
		path = path,
		_flags = {},
		_configs = {},
		_read = type(opts.read) == "function" and opts.read or nil,
		_write = type(opts.write) == "function" and opts.write or nil,
	}, Config)
	if path ~= nil and self._read ~= nil then
		local ok, content = pcall(self._read, path)
		if ok and type(content) == "string" then
			local decodedFlags, decodedConfigs = Config.decodeText(content)
			if decodedFlags ~= nil then
				self._flags, self._configs = decodedFlags, decodedConfigs
			end
		end
	end
	return self
end

function Config:GetFlags()
	return Util.deepCopy(self._flags)
end

function Config:SetFlags(flags)
	if typeof(flags) ~= "table" then
		self._flags = {}
		return
	end
	self._flags = Util.deepCopy(flags)
end

function Config:SaveConfig(name, flags)
	if type(name) ~= "string" or name == "" then
		return false
	end
	if typeof(flags) ~= "table" then
		return false
	end
	self._configs[name] = Util.deepCopy(flags)
	return true
end

function Config:LoadConfig(name)
	if type(name) ~= "string" or name == "" then
		return nil
	end
	local snapshot = self._configs[name]
	if typeof(snapshot) ~= "table" then
		return nil
	end
	return Util.deepCopy(snapshot)
end

function Config:ListConfigs()
	local names = {}
	for name in pairs(self._configs) do
		names[#names + 1] = name
	end
	table.sort(names)
	return names
end

function Config:DeleteConfig(name)
	if type(name) ~= "string" or name == "" then
		return false
	end
	if self._configs[name] == nil then
		return false
	end
	self._configs[name] = nil
	return true
end

function Config:Export()
	return Config.encodeText(self._flags, self._configs)
end

function Config:Import(text)
	local flags, configs = Config.decodeText(text)
	if flags == nil then
		return false
	end
	self._flags = Util.deepCopy(flags)
	self._configs = Util.deepCopy(configs)
	return true
end

function Config:Persist()
	if self.path == nil or self._write == nil then
		return false
	end
	local content = Config.encodeText(self._flags, self._configs)
	if type(content) ~= "string" then
		return false
	end
	local writeOk, written = pcall(self._write, self.path, content)
	if not writeOk or not written then
		return false
	end
	return true
end

return Config
