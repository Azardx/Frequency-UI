-- Section: collapsible card with a 1- or 2-column body, element
-- constructors and search-entry registration.
local Components = require("Components.Init")
local New = require("Core.New")
local Icons = require("Core.Icons")
local KeyCapture = require("Core.KeyCapture")
local Util = require("Core.Util")

local Section = {}
Section.__index = Section

local HEADER_HEIGHT = 38
local CHEVRON_SIZE = 14
local BODY_COLUMNS_TWO = 2

local function refreshSeparators(body)
	local last = nil
	for _, child in ipairs(body:GetChildren()) do
		local sep = child:FindFirstChild("Separator")
		if sep ~= nil then
			sep.Visible = true
			last = sep
		end
	end
	if last ~= nil then
		last.Visible = false
	end
end

local ELEMENT_NAMES = {
	"Button",
	"Toggle",
	"Slider",
	"Dropdown",
	"Input",
	"Keybind",
	"ColorPicker",
	"ProgressBar",
	"Paragraph",
	"Divider",
	"Space",
}

function Section.new(ctx, tab, config)
	if type(config) ~= "table" then
		config = {}
	end
	local theme = ctx.Theme
	local title = config.Title
	if title == nil then
		title = ""
	end
	title = tostring(title)
	local open = config.Opened ~= false
	local columns = 1
	if config.Columns == BODY_COLUMNS_TWO then
		columns = BODY_COLUMNS_TWO
	end

	local pad = theme.SectionPadding
	local chevron = New("ImageLabel", {
		Name = "Chevron",
		Position = UDim2.new(1, -pad, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		Size = UDim2.fromOffset(CHEVRON_SIZE, CHEVRON_SIZE),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Image = Icons.resolve(open and "chevron-down" or "chevron-right") or "",
		ImageColor3 = theme.TextSecondary,
		ImageTransparency = theme.TextSecondaryTransparency,
		ScaleType = Enum.ScaleType.Fit,
	})

	local titleLabel = New("TextLabel", {
		Name = "Title",
		Position = UDim2.new(0, pad, 0, 0),
		Size = UDim2.new(1, -(pad * 2 + CHEVRON_SIZE + 6), 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Bold),
		TextSize = theme.TextHeading + 1,
		TextColor3 = theme.TextPrimary,
		TextTransparency = theme.TextPrimaryTransparency,
		Text = title,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})

	local divider = New("Frame", {
		Name = "Divider",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, pad, 1, 0),
		Size = UDim2.new(1, -(pad * 2), 0, 1),
		BackgroundColor3 = theme.DividerColor,
		BackgroundTransparency = theme.DividerTransparency,
		BorderSizePixel = 0,
		Visible = open,
	})

	local header = New("TextButton", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, HEADER_HEIGHT),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = 1,
	}, {
		chevron,
		titleLabel,
		divider,
	})

	local bodyChildren = {}
	local listLayout = nil
	local bodyPad = nil
	if columns == BODY_COLUMNS_TWO then
		bodyChildren[1] = New("UIGridLayout", {
			CellSize = UDim2.new(0.5, -3, 0, 44),
			CellPadding = UDim2.new(0, 6, 0, 6),
			FillDirectionMaxCells = BODY_COLUMNS_TWO,
			SortOrder = Enum.SortOrder.LayoutOrder,
		})
		bodyChildren[2] = New("UIPadding", {
			PaddingLeft = UDim.new(0, 8),
			PaddingRight = UDim.new(0, 8),
			PaddingTop = UDim.new(0, 8),
			PaddingBottom = UDim.new(0, 6),
		})
	else
		listLayout = New("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, 0),
			SortOrder = Enum.SortOrder.LayoutOrder,
		})
		bodyPad = New("UIPadding", {
			PaddingBottom = UDim.new(0, 8),
		})
		bodyChildren[1] = listLayout
		bodyChildren[2] = bodyPad
	end

	local body = New("Frame", {
		Name = "Body",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = open,
		LayoutOrder = 2,
	}, bodyChildren)

	local instance = New("Frame", {
		Name = "Section",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = theme.SurfaceColor,
		BackgroundTransparency = theme.SurfaceTransparency,
		BorderSizePixel = 0,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, theme.RadiusCard),
		}),
		New("UIStroke", {
			Color = theme.CardStrokeColor,
			Transparency = theme.CardStrokeTransparency,
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, 0),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		header,
		body,
	})

	local handle = setmetatable({
		Window = ctx.Window,
		Tab = tab,
		Title = title,
		Open = open,
		Columns = columns,
		Instance = instance,
		Header = header,
		Chevron = chevron,
		Label = titleLabel,
		HeaderDivider = divider,
		Body = body,
		Entries = {},
		_ctx = ctx,
		_nextOrder = 0,
		_elements = {},
		_destroyed = false,
	}, Section)

	local function activate()
		if handle._destroyed then
			return
		end
		handle:SetOpen(not handle.Open)
	end
	local connection = header.Activated:Connect(activate)
	handle._connection = connection
	handle._focusItem = ctx.Window:_AddFocus(header, activate)

	return handle
end

function Section:SetOpen(open)
	if self._destroyed then
		return
	end
	local nextOpen = open == true
	self.Open = nextOpen
	if self.Body ~= nil then
		self.Body.Visible = nextOpen
	end
	if self.HeaderDivider ~= nil then
		self.HeaderDivider.Visible = nextOpen
	end
	if self.Chevron ~= nil then
		self.Chevron.Image = Icons.resolve(nextOpen and "chevron-down" or "chevron-right") or ""
	end
	if not nextOpen then
		KeyCapture.cancelScope(2, self)
		local window = self.Window
		if window ~= nil then
			window:_ValidateFocus()
		end
		if window ~= nil and window.Overlay ~= nil then
			Util.safeCall(window.Overlay.Close, window.Overlay)
		end
	end
end

function Section:IsOpen()
	return self.Open == true
end

function Section:_Add(name, config)
	if self._destroyed then
		return nil
	end
	local factory = Components[name]
	if type(factory) ~= "function" then
		return nil
	end
	if type(config) ~= "table" then
		config = {}
	end

	local title = config.Title
	local desc = config.Desc
	local effective = config
	if self.Columns == BODY_COLUMNS_TWO then
		effective = Util.copy(config)
		effective._compact = true
		effective.Desc = nil
	end

	local ok, handle = pcall(factory, self._ctx, effective, self)
	if not ok then
		warn("[Frequency] section element '" .. tostring(name) .. "' failed: " .. tostring(handle))
		return nil
	end
	if type(handle) ~= "table" or handle.Instance == nil then
		return nil
	end
	Util.dualizeHandle(handle)

	handle.Instance.Parent = self.Body
	self._nextOrder = self._nextOrder + 1
	handle.Instance.LayoutOrder = self._nextOrder
	self._elements[#self._elements + 1] = handle
	refreshSeparators(self.Body)
	if handle._pill and listLayout ~= nil and bodyPad ~= nil then
		listLayout.Padding = UDim.new(0, self._ctx.Theme.ElementGap)
		bodyPad.PaddingTop = UDim.new(0, 8)
	end

	local window = self.Window
	if window ~= nil then
		window._compCount = (window._compCount or 0) + 1
		if type(handle.Destroy) == "function" then
			local innerDestroy = handle.Destroy
			local counted = true
			handle.Destroy = function(selfArg, ...)
				if counted then
					counted = false
					if window ~= nil then
						window._compCount = math.max(0, (window._compCount or 1) - 1)
					end
				end
				return innerDestroy(selfArg, ...)
			end
		end
	end

	if type(title) == "string" then
		if window ~= nil and type(window._AddSearchEntry) == "function" then
			local entry = {
				Title = title,
				Desc = desc,
				Tab = self.Tab,
				Section = self,
				Element = handle,
			}
			window:_AddSearchEntry(entry)
			self.Entries[#self.Entries + 1] = entry
			if type(handle.Destroy) == "function" then
				local originalDestroy = handle.Destroy
				local removed = false
				handle.Destroy = function(selfArg, ...)
					if not removed then
						removed = true
						if window ~= nil and type(window._RemoveSearchEntry) == "function" then
							window:_RemoveSearchEntry(entry)
						end
						local position = table.find(self.Entries, entry)
						if position ~= nil then
							table.remove(self.Entries, position)
						end
					end
					if originalDestroy == nil then
						return
					end
					return originalDestroy(selfArg, ...)
				end
			end
		end
	end

	return handle
end

function Section:Destroy()
	if self._destroyed then
		return
	end
	self._destroyed = true
	KeyCapture.cancelScope(2, self)

	if self._connection ~= nil then
		self._connection:Disconnect()
		self._connection = nil
	end

	local window = self.Window
	if window ~= nil then
		window:_RemoveFocus(self._focusItem)
		self._focusItem = nil
	end
	local entries = self.Entries
	if window ~= nil and type(window._RemoveSearchEntry) == "function" then
		for index = #entries, 1, -1 do
			local entry = entries[index]
			if entry ~= nil then
				window:_RemoveSearchEntry(entry)
			end
		end
	end
	table.clear(entries)

	local elements = self._elements
	for index = #elements, 1, -1 do
		local element = elements[index]
		if element ~= nil and type(element.Destroy) == "function" then
			Util.safeCall(element.Destroy, element)
		end
	end
	table.clear(elements)

	local tab = self.Tab
	if tab ~= nil and type(tab.Sections) == "table" then
		local position = table.find(tab.Sections, self)
		if position ~= nil then
			table.remove(tab.Sections, position)
		end
	end

	if self.Instance ~= nil then
		self.Instance:Destroy()
	end
end

for index = 1, #ELEMENT_NAMES do
	local name = ELEMENT_NAMES[index]
	Section[name] = function(self, config)
		return self:_Add(name, config or {})
	end
end

return Section
