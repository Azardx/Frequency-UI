-- Instance builder. Assigns every property except Parent, parents the
-- children, then assigns Parent last so layout runs once.
-- Roblox globals are only touched inside the function.
local function New(className, props, children)
	local instance = Instance.new(className)
	if props ~= nil then
		for key, value in pairs(props) do
			if key ~= "Parent" then
				instance[key] = value
			end
		end
	end
	if children ~= nil then
		for index = 1, #children do
			local child = children[index]
			if child ~= nil then
				child.Parent = instance
			end
		end
	end
	if props ~= nil and props.Parent ~= nil then
		instance.Parent = props.Parent
	end
	return instance
end

return New
