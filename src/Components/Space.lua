-- Space: invisible vertical spacer with a configurable pixel height.
local New = require("Core.New")

local Space = {}

function Space(ctx, config)
	config = config or {}
	local size = config.Size
	if type(size) ~= "number" then
		size = 4
	end

	local frame = New("Frame", {
		Name = "Space",
		Size = UDim2.new(1, 0, 0, size),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	})

	local handle = {
		Instance = frame,
	}

	handle.Destroy = function()
		frame:Destroy()
	end

	return handle
end

return Space
