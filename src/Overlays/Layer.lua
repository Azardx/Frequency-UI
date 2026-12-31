-- Global overlay layer: one ScreenGui shared by toasts and dialogs, plus the
-- dialog stack that drives the Escape key listener.
local KeyCapture = require("Core.KeyCapture")
local New = require("Core.New")
local Host = require("Core.Host")
local Util = require("Core.Util")

local Layer = {}

local cached = nil
local stack = {}
local connection = nil
local destroyListeners = {}

local function isAlive(instance)
	if instance == nil then
		return false
	end
	local ok, parent = pcall(function()
		return instance.Parent
	end)
	return ok and parent ~= nil
end

local function dropListener()
	if connection ~= nil then
		connection:Disconnect()
		connection = nil
	end
end

local function onInputBegan(input, _gameProcessed)
	if input == nil then
		return
	end
	if KeyCapture.isSuppressed(input) then
		return
	end
	local ok, userInputService = pcall(function()
		return game:GetService("UserInputService")
	end)
	if ok and userInputService ~= nil and userInputService:GetFocusedTextBox() ~= nil then
		return
	end
	local top = stack[#stack]
	if top == nil then
		return
	end
	if input.KeyCode == Enum.KeyCode.Escape then
		if top.Dismissible == false then
			return
		end
		if type(top.Close) == "function" then
			Util.safeCall(top.Close, top)
		end
		return
	end
	if type(top._HandleKey) == "function" then
		Util.safeCall(top._HandleKey, top, input)
	end
end

local function ensureListener()
	if connection ~= nil then
		return
	end
	local ok, userInputService = pcall(function()
		return game:GetService("UserInputService")
	end)
	if not ok or userInputService == nil then
		return
	end
	connection = userInputService.InputBegan:Connect(onInputBegan)
end

local function closePending(pending)
	for index = #pending, 1, -1 do
		local dialog = pending[index]
		if type(dialog) == "table" and type(dialog.Close) == "function" then
			Util.safeCall(dialog.Close, dialog)
		end
	end
end

function Layer.get()
	if cached ~= nil then
		if isAlive(cached) then
			return cached
		end
		cached = nil
		dropListener()
		local pending = stack
		stack = {}
		closePending(pending)
	end

	local gui = New("ScreenGui", {
		Name = "FrequencyUIOverlay",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
		DisplayOrder = 100,
		Parent = Host.get(),
	})
	cached = gui
	return gui
end

function Layer.addDestroyListener(fn)
	if type(fn) ~= "function" then
		return function() end
	end
	destroyListeners[#destroyListeners + 1] = fn
	return function()
		local index = table.find(destroyListeners, fn)
		if index ~= nil then
			table.remove(destroyListeners, index)
		end
	end
end

function Layer.destroy()
	dropListener()
	local pending = stack
	stack = {}
	closePending(pending)
	local gui = cached
	cached = nil
	if gui ~= nil then
		Util.safeCall(function()
			gui:Destroy()
		end)
	end
	local listeners = destroyListeners
	destroyListeners = {}
	for index = 1, #listeners do
		Util.safeCall(listeners[index])
	end
end

function Layer.consumeEscape(input)
	if input ~= nil then
		KeyCapture.consumeInput(input)
		task.defer(function()
			KeyCapture.releaseInput(input)
		end)
	end
end

function Layer.hasDialog()
	return #stack > 0
end

function Layer.pushDialog(dialog)
	if type(dialog) ~= "table" then
		return
	end
	if table.find(stack, dialog) ~= nil then
		return
	end
	stack[#stack + 1] = dialog
	ensureListener()
end

function Layer.popDialog(dialog)
	if dialog == nil then
		return
	end
	for index = #stack, 1, -1 do
		if stack[index] == dialog then
			table.remove(stack, index)
			break
		end
	end
	if #stack == 0 then
		dropListener()
	end
end

return Layer
