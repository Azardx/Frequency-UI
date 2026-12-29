-- tests/KeyCapture.test.luau
local Test = require("Test")
local KeyCapture = require("Core.KeyCapture")

local function makeWindow()
	return { CapturingKey = false }
end

Test.case("key capture owns a single global record and finish restores window flag", function()
	local window = makeWindow()
	local canceled = 0
	local record = KeyCapture.start(window, nil, function()
		canceled += 1
	end)
	Test.equal(KeyCapture.current(), record)
	Test.equal(window.CapturingKey, true)
	Test.equal(canceled, 0)
	Test.truthy(KeyCapture.finish(record))
	Test.equal(KeyCapture.current(), nil)
	Test.equal(window.CapturingKey, false)
	Test.equal(canceled, 0)
	Test.falsy(KeyCapture.finish(record))
end)

Test.case("starting another capture transfers ownership and cancels previous without commit", function()
	local firstWindow = makeWindow()
	local secondWindow = makeWindow()
	local firstSection = {}
	local secondSection = {}
	local firstCanceled = 0
	local secondCanceled = 0
	local commits = 0
	local first = KeyCapture.start(firstWindow, firstSection, function()
		firstCanceled += 1
	end)
	local second = KeyCapture.start(secondWindow, secondSection, function()
		secondCanceled += 1
	end)
	Test.equal(firstCanceled, 1)
	Test.equal(secondCanceled, 0)
	Test.equal(commits, 0)
	Test.equal(KeyCapture.current(), second)
	Test.equal(firstWindow.CapturingKey, false)
	Test.equal(secondWindow.CapturingKey, true)
	Test.falsy(KeyCapture.finish(first))
	Test.equal(KeyCapture.current(), second)
	Test.equal(secondWindow.CapturingKey, true)
	Test.equal(firstCanceled, 1)
	Test.truthy(KeyCapture.cancel(second))
	Test.equal(secondCanceled, 1)
	Test.equal(KeyCapture.current(), nil)
	Test.equal(secondWindow.CapturingKey, false)
end)

Test.case("same-window transfer keeps owner flag and stale cleanup cannot release new owner", function()
	local window = makeWindow()
	local firstCanceled = 0
	local first = KeyCapture.start(window, nil, function()
		firstCanceled += 1
	end)
	local second = KeyCapture.start(window, nil, function() end)
	Test.equal(firstCanceled, 1)
	Test.equal(window.CapturingKey, true)
	Test.equal(KeyCapture.current(), second)
	Test.falsy(KeyCapture.finish(first))
	Test.falsy(KeyCapture.cancel(first))
	Test.equal(firstCanceled, 1)
	Test.equal(KeyCapture.current(), second)
	Test.equal(window.CapturingKey, true)
	Test.truthy(KeyCapture.finish(second))
	Test.equal(window.CapturingKey, false)
	Test.falsy(KeyCapture.finish(second))
end)

Test.case("cancelWindow cancels only the matching window and calls no commit callback", function()
	local firstWindow = makeWindow()
	local secondWindow = makeWindow()
	local canceled = 0
	local commits = 0
	KeyCapture.start(firstWindow, nil, function()
		canceled += 1
	end)
	Test.truthy(KeyCapture.cancelScope(1, firstWindow))
	Test.equal(canceled, 1)
	Test.equal(commits, 0)
	Test.equal(KeyCapture.current(), nil)
	Test.equal(firstWindow.CapturingKey, false)
	Test.falsy(KeyCapture.cancelScope(1, firstWindow))
	KeyCapture.start(secondWindow, nil, function() end)
	Test.falsy(KeyCapture.cancelScope(1, firstWindow))
	Test.equal(KeyCapture.current()[1], secondWindow)
	Test.equal(secondWindow.CapturingKey, true)
	Test.truthy(KeyCapture.cancelScope(1, secondWindow))
	Test.equal(KeyCapture.current(), nil)
end)

Test.case("cancelSection cancels only that section and leaves other captures alone", function()
	local window = makeWindow()
	local firstSection = {}
	local secondSection = {}
	local canceled = 0
	local record = KeyCapture.start(window, firstSection, function()
		canceled += 1
	end)
	Test.falsy(KeyCapture.cancelScope(2, secondSection))
	Test.equal(KeyCapture.current(), record)
	Test.equal(canceled, 0)
	Test.truthy(KeyCapture.cancelScope(2, firstSection))
	Test.equal(canceled, 1)
	Test.equal(KeyCapture.current(), nil)
	Test.equal(window.CapturingKey, false)
	Test.falsy(KeyCapture.cancelScope(2, firstSection))
end)

Test.case("suppression applies while capture is active and to the input that ended it without consuming", function()
	local window = makeWindow()
	local input = {}
	local otherInput = {}
	local record = KeyCapture.start(window, nil, function() end)
	Test.truthy(KeyCapture.isSuppressed(input))
	Test.truthy(KeyCapture.isSuppressed(otherInput))
	KeyCapture.consumeInput(input)
	Test.truthy(KeyCapture.finish(record))
	Test.truthy(KeyCapture.isSuppressed(input))
	Test.truthy(KeyCapture.isSuppressed(input))
	Test.falsy(KeyCapture.isSuppressed(otherInput))
	KeyCapture.releaseInput(input)
	Test.falsy(KeyCapture.isSuppressed(input))
	Test.falsy(KeyCapture.isSuppressed(otherInput))
end)

Test.case("input suppression ignores nil and only clears the requested input", function()
	local first = {}
	local second = {}
	KeyCapture.consumeInput(first)
	KeyCapture.consumeInput(second)
	Test.truthy(KeyCapture.isSuppressed(first))
	KeyCapture.releaseInput(first)
	Test.falsy(KeyCapture.isSuppressed(first))
	Test.truthy(KeyCapture.isSuppressed(second))
	KeyCapture.releaseInput(second)
	Test.falsy(KeyCapture.isSuppressed(second))
	KeyCapture.consumeInput(nil)
	KeyCapture.releaseInput(nil)
	Test.falsy(KeyCapture.isSuppressed(nil))
end)
