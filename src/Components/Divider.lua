-- Divider: 1px horizontal rule using the primary text color at 0.9 transparency.
local New = require("Core.New")

local Divider = {}

function Divider(ctx, config)
	local theme = ctx.Theme

	local frame = New("Frame", {
		Name = "Divider",
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = theme.TextPrimary,
		BackgroundTransparency = 0.9,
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

return Divider
