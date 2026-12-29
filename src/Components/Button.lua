-- Button row: base Row with a full-size transparent TextButton overlay.
-- Variants: Default (surface hover), Accent (accent fill, OnAccent text, no hover), Danger (Error title, ErrorFill bar, surface hover).
local Row = require("UI.Row")
local New = require("Core.New")
local Util = require("Core.Util")

local Button = {}

local function resolveStyle(theme, variant, row)
	if variant == "Accent" then
		row.Root.BackgroundColor3 = theme.Accent
		row.Root.BackgroundTransparency = 0
		row.Accent.BackgroundColor3 = theme.OnAccent
		row.Title.TextColor3 = theme.OnAccent
		row.Title.TextTransparency = 0
		if row.Desc ~= nil then
			row.Desc.TextColor3 = theme.OnAccent
			row.Desc.TextTransparency = 0
		end
		return true
	elseif variant == "Danger" then
		row.Title.TextColor3 = theme.Error
		row.Accent.BackgroundColor3 = theme.ErrorFill
	end
	return false
end

function Button(ctx, config)
	config = config or {}
	local theme = ctx.Theme
	local row = Row.new(ctx, {
		Title = config.Title,
		Desc = config.Desc,
		ReserveWidth = 0,
	})

	local isAccent = resolveStyle(theme, config.Variant, row)

	local overlay = New("TextButton", {
		Name = "Overlay",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 5,
		Parent = row.Root,
	})

	local connections = {}
	local destroyed = false
	local h, p, u = 0, nil, Enum.UserInputType

	local function f()
		ctx.Motion:Tween(row.Root, theme.MotionFast, {
			BackgroundTransparency = p and not isAccent and theme.ControlPressedTransparency
				or isAccent and 0
				or h and theme.ControlHoverTransparency
				or theme.ControlTransparency,
			BackgroundColor3 = isAccent and (p and theme.AccentPressed or theme.Accent) or nil,
		})
	end

	local function activate()
		if destroyed then
			return
		end
		if config.Callback ~= nil then
			Util.safeCall(config.Callback)
		end
	end

	table.insert(connections, overlay.Activated:Connect(activate))
	local focusItem = ctx.Window:_AddFocus(row.Root, activate)

	overlay.InputBegan:Connect(function(i)
		local k = i.UserInputType
		if not p and (k == u.MouseButton1 or k == u.Touch) then
			p = i
			f()
		end
	end)

	overlay.MouseEnter:Connect(function()
		h = 1
		f()
	end)

	overlay.MouseLeave:Connect(function()
		h = 0
		p = nil
		f()
	end)

	table.insert(connections, game:GetService("UserInputService").InputEnded:Connect(function(i)
		if p and i.UserInputType == p.UserInputType then
			p = nil
			f()
		end
	end))

	local handle = {
		Instance = row.Root,
	}

	handle.Destroy = function()
		if destroyed then
			return
		end
		destroyed = true
		for index = 1, #connections do
			connections[index]:Disconnect()
		end
		table.clear(connections)
		ctx.Window:_RemoveFocus(focusItem)
		overlay:Destroy()
		row.Destroy()
	end

	return handle
end

return Button
