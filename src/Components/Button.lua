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
	local disabled = config.Disabled == true
	local h, p, u = 0, nil, Enum.UserInputType
	local rowTween = nil
	local endedConnection = nil

	local function f()
		if destroyed or disabled then
			return
		end
		if rowTween ~= nil then
			rowTween:Cancel()
			rowTween = nil
		end
		rowTween = ctx.Motion:Tween(row.Root, theme.MotionFast, {
			BackgroundTransparency = p and not isAccent and theme.ControlPressedTransparency
				or isAccent and 0
				or h == 1 and theme.ControlHoverTransparency
				or theme.ControlTransparency,
			BackgroundColor3 = isAccent and (p and theme.AccentPressed or theme.Accent) or nil,
		})
	end

	local function activate()
		if destroyed or disabled then
			return
		end
		if config.Callback ~= nil then
			Util.safeCall(config.Callback)
		end
	end

	table.insert(connections, overlay.Activated:Connect(activate))
	local focusItem = ctx.Window:_AddFocus(row.Root, activate)

	local function stopPress()
		if endedConnection ~= nil then
			endedConnection:Disconnect()
			endedConnection = nil
		end
	end

	local function resetPress()
		p = nil
		stopPress()
	end

	overlay.InputBegan:Connect(function(i)
		if disabled then
			return
		end
		local k = i.UserInputType
		if not p and (k == u.MouseButton1 or k == u.Touch) then
			p = i
			if endedConnection == nil then
				endedConnection = game:GetService("UserInputService").InputEnded:Connect(function(ended)
					if not disabled and p and ended.UserInputType == p.UserInputType then
						p = nil
						stopPress()
						f()
					end
				end)
			end
			f()
		end
	end)

	overlay.MouseEnter:Connect(function()
		if disabled then
			return
		end
		h = 1
		f()
	end)

	overlay.MouseLeave:Connect(function()
		if disabled then
			return
		end
		h = 0
		resetPress()
		f()
	end)

	if disabled then
		row.SetDisabled(true)
		row.Accent.BackgroundTransparency = 1
		overlay.Active = false
		ctx.Window:_DisableFocus(focusItem, true)
	end

	local handle = {
		Instance = row.Root,
	}

	handle.GetDisabled = function()
		if destroyed then
			return false
		end
		return disabled
	end

	handle.SetDisabled = function(value)
		if destroyed then
			return
		end
		local nextValue = value == true
		if nextValue == disabled then
			return
		end
		disabled = nextValue
		if disabled then
			h = 0
			resetPress()
			if rowTween ~= nil then
				rowTween:Cancel()
				rowTween = nil
			end
			row.SetDisabled(true)
			row.Accent.BackgroundTransparency = 1
			overlay.Active = false
			ctx.Window:_DisableFocus(focusItem, true)
		else
			row.SetDisabled(false)
			resolveStyle(theme, config.Variant, row)
			row.Accent.BackgroundTransparency = 0
			overlay.Active = true
			ctx.Window:_DisableFocus(focusItem, false)
			f()
		end
	end

	handle.Destroy = function()
		if destroyed then
			return
		end
		destroyed = true
		stopPress()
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
