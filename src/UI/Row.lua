-- Base control row: title, description, control slot and hairline separator.
local New = require("Core.New")

local Row = {}

function Row.new(ctx, config)
	config = config or {}
	local theme = ctx.Theme
	local compact = config._compact == true
	local hasDesc = not compact and config.Desc ~= nil
	local pad = theme.SectionPadding

	local height = config.Height
	if height == nil then
		height = hasDesc and theme.RowHeight or theme.RowCompactHeight
	end

	local reserve = tonumber(config.ReserveWidth) or 0
	if reserve ~= reserve or reserve < 0 then
		reserve = 0
	end
	local textWidth = -(pad * 2 + reserve)

	local titleProps = {
		Name = "Title",
		BackgroundTransparency = 1,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Medium),
		TextSize = theme.TextLabel,
		TextColor3 = theme.TextPrimary,
		TextTransparency = theme.TextPrimaryTransparency,
		Text = tostring(config.Title or ""),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}
	if hasDesc then
		titleProps.Position = UDim2.new(0, pad, 0, 10)
		titleProps.Size = UDim2.new(1, textWidth, 0, 18)
	else
		titleProps.AnchorPoint = Vector2.new(0, 0.5)
		titleProps.Position = UDim2.new(0, pad, 0.5, 0)
		titleProps.Size = UDim2.new(1, textWidth, 0, 18)
	end
	local title = New("TextLabel", titleProps)

	local desc = nil
	if not compact then
		desc = New("TextLabel", {
			Name = "Desc",
			Position = UDim2.new(0, pad, 0, 29),
			Size = UDim2.new(1, textWidth, 0, 16),
			BackgroundTransparency = 1,
			FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
			TextSize = theme.TextSmall,
			TextColor3 = theme.TextSecondary,
			TextTransparency = theme.TextSecondaryTransparency,
			Text = tostring(config.Desc or ""),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
			Visible = hasDesc,
		})
	end

	local control = New("Frame", {
		Name = "Control",
		Size = UDim2.new(0, 0, 0, 28),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -pad, 0.5, 0),
	})

	local corner = New("UICorner", {
		CornerRadius = UDim.new(0, theme.RadiusRow),
	})
	local stroke = New("UIStroke", {
		Color = theme.ControlStrokeColor,
		Transparency = compact and theme.ControlStrokeTransparency or 1,
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
	local separator = nil
	if not compact and not config._noSeparator then
		separator = New("Frame", {
			Name = "Separator",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, pad, 1, 0),
			Size = UDim2.new(1, -(pad * 2), 0, 1),
			BackgroundColor3 = theme.DividerColor,
			BackgroundTransparency = theme.DividerTransparency,
			BorderSizePixel = 0,
		})
	end

	local children = { corner, stroke, title }
	if desc ~= nil then
		table.insert(children, desc)
	end
	table.insert(children, control)
	if separator ~= nil then
		table.insert(children, separator)
	end

	local root = New("Frame", {
		Name = "Row",
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = compact and theme.ControlColor or theme.Accent,
		BackgroundTransparency = compact and theme.ControlTransparency or 1,
		BorderSizePixel = 0,
	}, children)

	local row = {
		Root = root,
		Title = title,
		Desc = desc,
		Control = control,
		Corner = corner,
		Stroke = stroke,
		Separator = separator,
		Compact = compact,
	}

	row.SetDisabled = function(disabled)
		if compact then
			root.BackgroundColor3 = theme.ControlColor
			root.BackgroundTransparency = disabled and theme.DisabledControlTransparency or theme.ControlTransparency
		else
			root.BackgroundColor3 = theme.Accent
			root.BackgroundTransparency = 1
		end
		if disabled then
			title.TextColor3 = theme.DisabledText
			title.TextTransparency = theme.DisabledTextTransparency
			if desc ~= nil then
				desc.TextColor3 = theme.DisabledText
				desc.TextTransparency = theme.DisabledTextTransparency
			end
		else
			title.TextColor3 = theme.TextPrimary
			title.TextTransparency = theme.TextPrimaryTransparency
			if desc ~= nil then
				desc.TextColor3 = theme.TextSecondary
				desc.TextTransparency = theme.TextSecondaryTransparency
			end
		end
	end

	row.Destroy = function()
		root:Destroy()
	end

	return row
end

return Row
