-- Curated Lucide icon map for Frequency UI.
-- Lucide (ISC License) — asset IDs from Footagesus/Icons (MIT).
-- Pure core module: no Roblox globals are touched at load or in these functions.
local Icons = {}

local BUILTIN = {
	["house"] = "rbxassetid://98755624629571",
	["settings"] = "rbxassetid://80758916183665",
	["folder"] = "rbxassetid://80846616596607",
	["search"] = "rbxassetid://121018724060431",
	["x"] = "rbxassetid://110786993356448",
	["chevron-down"] = "rbxassetid://134243273101015",
	["chevron-right"] = "rbxassetid://92473583511724",
	["chevron-up"] = "rbxassetid://122444883127455",
	["info"] = "rbxassetid://124560466474914",
	["star"] = "rbxassetid://136141469398409",
	["sparkles"] = "rbxassetid://138635884129147",
	["user"] = "rbxassetid://81589895647169",
	["users"] = "rbxassetid://115398113982385",
	["flag"] = "rbxassetid://78183383236196",
	["zap"] = "rbxassetid://130551565616516",
	["sliders-horizontal"] = "rbxassetid://85538382643347",
	["list"] = "rbxassetid://113179976918783",
	["play"] = "rbxassetid://135609604299893",
	["pause"] = "rbxassetid://74873705394436",
	["gauge"] = "rbxassetid://110273524101447",
	["shield"] = "rbxassetid://110987169760162",
	["palette"] = "rbxassetid://86350350950064",
	["terminal"] = "rbxassetid://106783148545356",
	["puzzle"] = "rbxassetid://136837798892463",
	["globe"] = "rbxassetid://114238209622913",
	["pin"] = "rbxassetid://120978111007514",
	["plus"] = "rbxassetid://111774323017047",
	["refresh-cw"] = "rbxassetid://138133190015277",
	["check"] = "rbxassetid://93898873302694",
	["circle-alert"] = "rbxassetid://83898160590116",
	["triangle-alert"] = "rbxassetid://125920361880643",
	["trash-2"] = "rbxassetid://109843431391323",
	["save"] = "rbxassetid://126116963775616",
	["upload"] = "rbxassetid://138212042425501",
	["download"] = "rbxassetid://134814648082393",
	["moon"] = "rbxassetid://83380517901735",
	["sun"] = "rbxassetid://110150589884127",
	["eye"] = "rbxassetid://100033680381365",
	["code"] = "rbxassetid://107380207681249",
	["keyboard"] = "rbxassetid://121474456068237",
	["bell"] = "rbxassetid://97392696311902",
	["activity"] = "rbxassetid://94212016861936",
	["layout-dashboard"] = "rbxassetid://139929981863901",
	["bolt"] = "rbxassetid://102881251417484",
	["clock"] = "rbxassetid://121808839832144",
	["wifi"] = "rbxassetid://104669375183960",
	["server"] = "rbxassetid://92188766517878",
	["monitor"] = "rbxassetid://72664649203050",
	["lock"] = "rbxassetid://134724289526879",
	["copy"] = "rbxassetid://78979572434545",
	["layers"] = "rbxassetid://81973586053257",
	["power"] = "rbxassetid://96479131758775",
	["log-out"] = "rbxassetid://84895399304975",
	["wrench"] = "rbxassetid://112148279212860",
	["compass"] = "rbxassetid://115123411028382",
	["box"] = "rbxassetid://101768155599700",
	["mouse-pointer-2"] = "rbxassetid://117093892862228",
	["type"] = "rbxassetid://133543553793564",
	["image"] = "rbxassetid://112751259236831",
	["gamepad-2"] = "rbxassetid://92483947987410",
	["timer"] = "rbxassetid://85473888890506",
	["volume-2"] = "rbxassetid://89344380902620",
	["music"] = "rbxassetid://113343203848535",
}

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
