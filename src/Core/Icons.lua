-- Curated Lucide icon map for Frequency UI.
-- Lucide (ISC License) — asset IDs from Footagesus/Icons (MIT).
-- Pure core module: no Roblox globals are touched at load or in these functions.
local Icons = {}

local PREFIX = "rbxassetid://"
local DATA = "house:98755624629571 settings:80758916183665 folder:80846616596607 search:121018724060431 x:110786993356448 chevron-down:134243273101015 chevron-right:92473583511724 chevron-up:122444883127455 info:124560466474914 star:136141469398409 sparkles:138635884129147 user:81589895647169 users:115398113982385 flag:78183383236196 zap:130551565616516 sliders-horizontal:85538382643347 list:113179976918783 play:135609604299893 pause:74873705394436 gauge:110273524101447 shield:110987169760162 palette:86350350950064 terminal:106783148545356 puzzle:136837798892463 globe:114238209622913 pin:120978111007514 plus:111774323017047 refresh-cw:138133190015277 check:93898873302694 circle-alert:83898160590116 triangle-alert:125920361880643 trash-2:109843431391323 save:126116963775616 upload:138212042425501 download:134814648082393 moon:83380517901735 sun:110150589884127 eye:100033680381365 code:107380207681249 keyboard:121474456068237 bell:97392696311902 activity:94212016861936 layout-dashboard:139929981863901 bolt:102881251417484 clock:121808839832144 wifi:104669375183960 server:92188766517878 monitor:72664649203050 lock:134724289526879 copy:78979572434545 layers:81973586053257 power:96479131758775 log-out:84895399304975 wrench:112148279212860 compass:115123411028382 box:101768155599700 mouse-pointer-2:117093892862228 type:133543553793564 image:112751259236831 gamepad-2:92483947987410 timer:85473888890506 volume-2:89344380902620 music:113343203848535"
local BUILTIN = {}
for name, id in string.gmatch(DATA, "([%w%-]+):(%d+)") do
	BUILTIN[name] = PREFIX .. id
end
local function isRawSource(icon)
	if string.sub(icon, 1, 13) == "rbxassetid://" then
		return true
	end
	if string.sub(icon, 1, 7) == "http://" or string.sub(icon, 1, 8) == "https://" then
		return true
	end
	return false
end

function Icons.register(map)
	if type(map) ~= "table" then
		return
	end
	for name, id in pairs(map) do
		if type(name) == "string" and type(id) == "string" then
			BUILTIN[name] = id
		end
	end
end

function Icons.has(name)
	return type(name) == "string" and BUILTIN[name] ~= nil
end

function Icons.resolve(icon)
	if type(icon) ~= "string" then
		return nil
	end
	local id = BUILTIN[icon]
	if id ~= nil then
		return id
	end
	if isRawSource(icon) then
		return icon
	end
	return nil
end

return Icons
