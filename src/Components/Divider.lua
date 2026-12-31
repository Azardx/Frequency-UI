-- Divider: 1px horizontal rule using the primary text color at 0.9 transparency.
local New = require("Core.New")

local Divider = {}

function Divider(ctx, config)
	local theme = ctx.Theme

	local pad = theme.SectionPadding
	local line = New("Frame", {
		Name = "Line",
		Position = UDim2.new(0, pad, 0, 0),
		Size = UDim2.new(1, -(pad * 2), 0, 1),
		BackgroundColor3 = theme.DividerColor,
		BackgroundTransparency = theme.DividerTransparency,
		BorderSizePixel = 0,
	})
	local frame = New("Frame", {
		Name = "Divider",
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, { line })

	local handle = {
		Instance = frame,
	}

	handle.Destroy = function()
		frame:Destroy()
	end

	return handle
end

return Divider
