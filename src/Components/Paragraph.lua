-- Paragraph: optional title and wrapped description stacked vertically.
local New = require("Core.New")

local Paragraph = {}

function Paragraph(ctx, config)
	config = config or {}
	local theme = ctx.Theme

	local children = {
		New("UIPadding", {
			PaddingTop = UDim.new(0, 4),
			PaddingBottom = UDim.new(0, 6),
			PaddingLeft = UDim.new(0, theme.SectionPadding),
			PaddingRight = UDim.new(0, theme.SectionPadding),
		}),
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, 2),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}

	if config.Title ~= nil then
		table.insert(children, New("TextLabel", {
			Name = "Title",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Medium),
			TextSize = theme.TextLabel,
			TextColor3 = theme.TextPrimary,
			TextTransparency = theme.TextPrimaryTransparency,
			Text = tostring(config.Title),
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			LayoutOrder = 1,
		}))
	end

	if config.Desc ~= nil then
		table.insert(children, New("TextLabel", {
			Name = "Desc",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
			TextSize = theme.TextBody,
			TextColor3 = theme.TextSecondary,
			TextTransparency = theme.TextSecondaryTransparency,
			Text = tostring(config.Desc),
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			LayoutOrder = 2,
		}))
	end

	local frame = New("Frame", {
		Name = "Paragraph",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, children)

	local handle = {
		Instance = frame,
	}

	handle.Destroy = function()
		frame:Destroy()
	end

	return handle
end

return Paragraph
