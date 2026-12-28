-- Component registry: maps element names to component factories.
local Components = {
	Button = require("Components.Button"),
	Toggle = require("Components.Toggle"),
	Slider = require("Components.Slider"),
	Dropdown = require("Components.Dropdown"),
	Input = require("Components.Input"),
	Keybind = require("Components.Keybind"),
	ColorPicker = require("Components.ColorPicker"),
	ProgressBar = require("Components.ProgressBar"),
	Paragraph = require("Components.Paragraph"),
	Divider = require("Components.Divider"),
	Space = require("Components.Space"),
}

return Components
