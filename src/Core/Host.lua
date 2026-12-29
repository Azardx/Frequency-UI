-- Resolves the GUI container for Frequency UI: executor HUI when available,
-- then CoreGui, then the local player's PlayerGui.
local Host = {}

function Host.get()
	local ok, hui = pcall(function()
		local env = getfenv()
		local fn = env.gethui
		if type(fn) == "function" then
			return fn()
		end
		return nil
	end)
	if ok and hui ~= nil then
		return hui
	end
	local ok, coreGui = pcall(function()
		return game:GetService("CoreGui")
	end)
	if ok and coreGui ~= nil then
		return coreGui
	end
	local okPlayerGui, playerGui = pcall(function()
		return game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui", 5)
	end)
	if okPlayerGui and playerGui ~= nil then
		return playerGui
	end
	error("Frequency UI: no GUI host available (gethui, CoreGui and PlayerGui unavailable)")
end

return Host
