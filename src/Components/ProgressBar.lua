-- ProgressBar: optional title, pill track and accent fill proportional to Value / Max.
local New = require("Core.New")
local Util = require("Core.Util")

local ProgressBar = {}

local function isFiniteNumber(value)
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function ProgressBar(ctx, config)
	config = config or {}
	local theme = ctx.Theme

	local maxValue = config.Max
	if not isFiniteNumber(maxValue) then
		maxValue = 100
	end

	local value = config.Value
	if not isFiniteNumber(value) then
		value = 0
	end
	if maxValue <= 0 then
		value = 0
	else
		value = Util.clamp(value, 0, maxValue)
	end

	local fill = New("Frame", {
		Name = "Fill",
		Size = UDim2.new(0, 0, 1, 0),
		BackgroundColor3 = theme.Accent,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusPill),
		}),
	})

	local track = New("Frame", {
		Name = "Track",
		Size = UDim2.new(1, 0, 0, 6),
		BackgroundColor3 = theme.TrackColor,
		BackgroundTransparency = theme.TrackTransparency,
		BorderSizePixel = 0,
		LayoutOrder = 2,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusPill),
		}),
		fill,
	})

	local children = {
		New("UIPadding", {
			PaddingLeft = UDim.new(0, theme.SectionPadding),
			PaddingRight = UDim.new(0, theme.SectionPadding),
			PaddingTop = UDim.new(0, 6),
			PaddingBottom = UDim.new(0, 4),
		}),
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, 4),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	}

	if config.Title ~= nil then
		table.insert(children, New("TextLabel", {
			Name = "Title",
			Size = UDim2.new(1, 0, 0, 16),
			BackgroundTransparency = 1,
			FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Regular),
			TextSize = theme.TextSmall,
			TextColor3 = theme.TextSecondary,
			TextTransparency = theme.TextSecondaryTransparency,
			Text = tostring(config.Title),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Center,
			LayoutOrder = 1,
		}))
	end
	table.insert(children, track)

	local root = New("Frame", {
		Name = "ProgressBar",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, children)

	local destroyed = false

	local function ratio()
		if maxValue <= 0 then
			return 0
		end
		return value / maxValue
	end

	local function apply()
		fill.Size = UDim2.new(ratio(), 0, 1, 0)
	end

	apply()

	local handle = {
		Instance = root,
	}

	handle.Set = function(v)
		if destroyed then
			return
		end
		if not isFiniteNumber(v) then
			return
		end
		if maxValue <= 0 then
			value = 0
		else
			value = Util.clamp(v, 0, maxValue)
		end
		apply()
	end

	handle.Get = function()
		return value
	end

	handle.SetMax = function(m)
		if destroyed then
			return
		end
		if not isFiniteNumber(m) then
			return
		end
		maxValue = m
		if maxValue <= 0 then
			value = 0
		else
			value = Util.clamp(value, 0, maxValue)
		end
		apply()
	end

	handle.Destroy = function()
		if destroyed then
			return
		end
		destroyed = true
		root:Destroy()
	end

	return handle
end

return ProgressBar
