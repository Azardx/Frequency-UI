-- Base control row: accent bar, title/description and a control slot.
local New = require("Core.New")

local Row = {}

function Row.new(ctx, config)
	config = config or {}
	local theme = ctx.Theme
	local compact = config._compact == true
	local hasDesc = not compact and config.Desc ~= nil

	local height = config.Height
	if height == nil then
		if hasDesc then
			height = theme.RowHeight
		else
			height = theme.RowCompactHeight
		end
	end

	local reserve = tonumber(config.ReserveWidth) or 0
	if reserve ~= reserve or reserve < 0 then
		reserve = 0
	end

	local accent = New("Frame", {
		Name = "Accent",
		Size = UDim2.fromOffset(3, 16),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		BackgroundColor3 = theme.Accent,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(1, 0),
		}),
	})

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
		titleProps.Position = UDim2.new(0, 22, 0, 10)
		titleProps.Size = UDim2.new(1, -(34 + reserve), 0, 18)
	else
		titleProps.AnchorPoint = Vector2.new(0, 0.5)
		titleProps.Position = UDim2.new(0, 22, 0.5, 0)
		titleProps.Size = UDim2.new(1, -(34 + reserve), 0, 18)
	end
	local title = New("TextLabel", titleProps)

	local desc = nil
	if not compact then
		desc = New("TextLabel", {
			Name = "Desc",
			Position = UDim2.new(0, 22, 0, 29),
			Size = UDim2.new(1, -(34 + reserve), 0, 16),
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
		Position = UDim2.new(1, -12, 0.5, 0),
	})

	local children = {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusRow),
		}),
		New("UIStroke", {
			Color = theme.ControlStrokeColor,
			Transparency = theme.ControlStrokeTransparency,
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		accent,
		title,
	}
	if desc ~= nil then
		table.insert(children, desc)
	end
	table.insert(children, control)

	local root = New("Frame", {
		Name = "Row",
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = theme.ControlColor,
		BackgroundTransparency = theme.ControlTransparency,
		BorderSizePixel = 0,
	}, children)

	local row = {
		Root = root,
		Accent = accent,
		Title = title,
		Desc = desc,
		Control = control,
	}

	row.SetDisabled = function(disabled)
		if disabled then
			root.BackgroundColor3 = theme.ControlColor
			root.BackgroundTransparency = theme.DisabledControlTransparency
			title.TextColor3 = theme.DisabledText
			title.TextTransparency = theme.DisabledTextTransparency
			if desc ~= nil then
				desc.TextColor3 = theme.DisabledText
				desc.TextTransparency = theme.DisabledTextTransparency
			end
		else
			root.BackgroundColor3 = theme.ControlColor
			root.BackgroundTransparency = theme.ControlTransparency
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
