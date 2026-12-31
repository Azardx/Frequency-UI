-- Locale: small, optional translation registry. Lookup falls back from the
-- active language to English and then to the supplied default string.
local Locale = {}

local DEFAULT = "en"
local languages = {
	en = {
		search = "Search…",
	select = "Select…",
	selectedCount = "%d selected",
		navigation = "Navigation",
		selectAll = "Select all",
		clear = "Clear",
		noResults = "No results",
		invalidValue = "Invalid value",
		paletteTitle = "Command palette",
		palettePlaceholder = "Type a command or search…",
		paletteEmpty = "Nothing matches",
		paletteCommands = "Commands",
		paletteTabs = "Tabs",
		paletteComponents = "Components",
		contextEmpty = "No actions",
		notificationsTitle = "Notifications",
		notificationsEmpty = "No notifications",
		notificationsClear = "Clear all",
	},
}

local active = DEFAULT

function Locale.register(code, strings)
	if type(code) ~= "string" or code == "" or type(strings) ~= "table" then
		return false
	end
	local target = languages[code]
	if target == nil then
		target = {}
		languages[code] = target
	end
	for key, value in pairs(strings) do
		if type(key) == "string" and type(value) == "string" then
			target[key] = value
		end
	end
	return true
end

function Locale.set(code)
	if type(code) ~= "string" or languages[code] == nil then
		return false
	end
	active = code
	return true
end

function Locale.get()
	return active
end

function Locale.list()
	local names = {}
	for code in pairs(languages) do
		names[#names + 1] = code
	end
	table.sort(names)
	return names
end

function Locale.t(key, fallback)
	if type(key) ~= "string" then
		return fallback
	end
	local current = languages[active]
	local value = current ~= nil and current[key] or nil
	if type(value) ~= "string" then
		local base = languages[DEFAULT]
		value = base ~= nil and base[key] or nil
	end
	if type(value) ~= "string" then
		value = fallback
	end
	if value == nil then
		value = key
	end
	return value
end

return Locale
