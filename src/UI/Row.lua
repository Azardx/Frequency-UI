-- Base control row: accent bar, title/description column and a control slot.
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

	local accent = New("Frame", {
		Name = "Accent",
		Size = UDim2.fromOffset(3, 16),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		BackgroundColor3 = theme.Accent,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
	})

	local title = New("TextLabel", {
		Name = "Title",
		Size = UDim2.new(1, 0, 0, 18),
		BackgroundTransparency = 1,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Medium),
		TextSize = theme.TextLabel,
		TextColor3 = theme.TextPrimary,
		TextTransparency = theme.TextPrimaryTransparency,
		Text = tostring(config.Title or ""),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		LayoutOrder = 1,
	})

	local desc = nil
	if not compact then
		desc = New("TextLabel", {
			Name = "Desc",
			Size = UDim2.new(1, 0, 0, 16),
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
			LayoutOrder = 2,
		})
	end

	local contentChildren = {
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, 1),
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		New("UIFlexItem", {
			FlexMode = Enum.UIFlexMode.Fill,
		}),
		title,
	}
	if desc ~= nil then
		table.insert(contentChildren, desc)
	end

	local content = New("Frame", {
		Name = "Content",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = 1,
	}, contentChildren)

	local control = New("Frame", {
		Name = "Control",
		Size = UDim2.new(0, 0, 0, 28),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = 2,
	})

	local layout = New("Frame", {
		Name = "Layout",
		Position = UDim2.new(0, 22, 0, 0),
		Size = UDim2.new(1, -32, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, {
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 8),
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		content,
		control,
	})

	local root = New("Frame", {
		Name = "Row",
		Size = UDim2.new(1, 0, 0, height),
		BackgroundColor3 = theme.ControlColor,
		BackgroundTransparency = theme.ControlTransparency,
		BorderSizePixel = 0,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusRow),
		}),
		accent,
		layout,
	})

	local row = {
		Root = root,
		Accent = accent,
		Title = title,
		Desc = desc,
		Control = control,
	}

	row.SetTitle = function(text)
		title.Text = tostring(text or "")
	end

	row.SetDesc = function(text)
		if desc == nil then
			return
		end
		if text == nil then
			desc.Text = ""
			desc.Visible = false
		else
			desc.Text = tostring(text)
			desc.Visible = true
		end
		if config.Height == nil then
			local target = text ~= nil and theme.RowHeight or theme.RowCompactHeight
			root.Size = UDim2.new(1, 0, 0, target)
		end
	end

	row.Destroy = function()
		root:Destroy()
	end

	return row
end

return Row
