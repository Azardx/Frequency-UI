-- Section: collapsible card with a 1- or 2-column body, element
-- constructors and search-entry registration.
local Components = require("Components.Init")
local New = require("Core.New")
local Icons = require("Core.Icons")
local KeyCapture = require("Core.KeyCapture")
local Util = require("Core.Util")

local Section = {}
Section.__index = Section

local HEADER_HEIGHT = 28
local CHEVRON_SIZE = 16
local TITLE_X = 22
local HEADER_GAP = 4
local BODY_COLUMNS_TWO = 2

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

	local chevron = New("ImageLabel", {
		Name = "Chevron",
		Position = UDim2.new(0, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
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
		Position = UDim2.new(0, TITLE_X, 0, 0),
		Size = UDim2.new(1, -TITLE_X, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		FontFace = Font.new(theme.FontFamily, Enum.FontWeight.Bold),
		TextSize = theme.TextHeading,
		TextColor3 = theme.TextPrimary,
		TextTransparency = theme.TextPrimaryTransparency,
		Text = title,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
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
	})

	local bodyChildren = {}
	if columns == BODY_COLUMNS_TWO then
		bodyChildren[1] = New("UIGridLayout", {
			CellSize = UDim2.new(0.5, -3, 0, 44),
			CellPadding = UDim2.new(0, 6, 0, 6),
			FillDirectionMaxCells = BODY_COLUMNS_TWO,
			SortOrder = Enum.SortOrder.LayoutOrder,
		})
	else
		bodyChildren[1] = New("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, theme.ElementGap),
			SortOrder = Enum.SortOrder.LayoutOrder,
		})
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
		New("UIPadding", {
			PaddingLeft = UDim.new(0, theme.SectionPadding),
			PaddingRight = UDim.new(0, theme.SectionPadding),
			PaddingTop = UDim.new(0, theme.SectionPadding),
			PaddingBottom = UDim.new(0, theme.SectionPadding),
		}),
		New("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			Padding = UDim.new(0, HEADER_GAP),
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

	if type(title) == "string" then
		local window = self.Window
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
