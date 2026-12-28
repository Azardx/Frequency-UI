-- TweenService wrapper. When the window runs in LowPower mode, or a tween
-- would have no duration, properties are assigned directly.
local Motion = {}
Motion.__index = Motion

function Motion.new(lowPower)
	return setmetatable({
		LowPower = lowPower == true,
	}, Motion)
end

function Motion:Tween(instance, duration, props, easingStyle, easingDirection)
	if props == nil then
		return nil
	end
	if self.LowPower or type(duration) ~= "number" or duration <= 0 then
		for key, value in pairs(props) do
			instance[key] = value
		end
		return nil
	end
	local info = TweenInfo.new(
		duration,
		easingStyle or Enum.EasingStyle.Quad,
		easingDirection or Enum.EasingDirection.Out
	)
	local tween = game:GetService("TweenService"):Create(instance, info, props)
	tween:Play()
	return tween
end

return Motion
