-- Motion presets shared by Window and components. One TweenService call per
-- transition; LowPower or Disabled assigns properties directly.
local Motion = {}
Motion.__index = Motion

local PRESETS = {
	Default = { Scale = 1, Duration = 1, Disabled = false },
	Fast = { Scale = 0.5, Duration = 1, Disabled = false },
	Slow = { Scale = 1.6, Duration = 1, Disabled = false },
	Instant = { Scale = 0, Duration = 1, Disabled = true },
}

local function resolve(preset)
	if type(preset) == "string" then
		return PRESETS[preset] or PRESETS.Default
	end
	if type(preset) == "table" then
		return {
			Scale = type(preset.Scale) == "number" and preset.Scale or 1,
			Duration = type(preset.Duration) == "number" and preset.Duration or 1,
			Disabled = preset.Disabled == true,
			EasingStyle = preset.EasingStyle,
			EasingDirection = preset.EasingDirection,
		}
	end
	return PRESETS.Default
end

function Motion.preset(name, preset)
	if type(name) == "string" and type(preset) == "table" then
		PRESETS[name] = resolve(preset)
		return true
	end
	return PRESETS[name] ~= nil
end

function Motion.list()
	return { "Default", "Fast", "Slow", "Instant" }
end

function Motion.new(lowPower, preset)
	local info = resolve(preset)
	return setmetatable({
		LowPower = lowPower == true,
		Preset = type(preset) == "string" and (PRESETS[preset] ~= nil and preset or "Default") or "Default",
		Scale = info.Scale,
		DurationScale = info.Duration,
		Disabled = info.Disabled == true,
		EasingStyle = info.EasingStyle,
		EasingDirection = info.EasingDirection,
	}, Motion)
end

function Motion:SetPreset(preset)
	local info = resolve(preset)
	self.Preset = type(preset) == "string" and (PRESETS[preset] ~= nil and preset or "Default") or "Custom"
	self.Scale = info.Scale
	self.DurationScale = info.Duration
	self.Disabled = info.Disabled == true
	self.EasingStyle = info.EasingStyle
	self.EasingDirection = info.EasingDirection
	return self
end

function Motion:Tween(instance, duration, props, easingStyle, easingDirection)
	if props == nil then
		return nil
	end
	local scaled = type(duration) == "number" and duration * (self.DurationScale or 1) * (self.Scale or 1)
	if self.LowPower or self.Disabled or type(scaled) ~= "number" or scaled <= 0 then
		for key, value in pairs(props) do
			instance[key] = value
		end
		return nil
	end
	local info = TweenInfo.new(
		scaled,
		easingStyle or self.EasingStyle or Enum.EasingStyle.Quad,
		easingDirection or self.EasingDirection or Enum.EasingDirection.Out
	)
	local tween = game:GetService("TweenService"):Create(instance, info, props)
	tween:Play()
	return tween
end

return Motion
