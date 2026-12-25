-- OATHSTEEL rumble: gamepad motors with a fade, and short taps on phones. Devices without a motor
-- ignore all of it.
local HapticService = game:GetService("HapticService")
local PAD = Enum.UserInputType.Gamepad1
local Haptics = { level = 1, pad = false }
-- large motor, small motor, seconds; and the phone effect
local KIND = {
	tap = { 0, 0.35, 0.07, "UIClick" }, block = { 0.25, 0.5, 0.12, "UIClick" }, hit = { 0.55, 0.4, 0.18, "GameplayCollision" },
	big = { 1, 0.7, 0.32, "GameplayExplosion" }, parry = { 0.5, 1, 0.24, "GameplayCollision" }, cue = { 0, 0.8, 0.06, "UIClick" }, heart = { 0.35, 0, 0.12, "UIClick" },
}
local made, parent = {}, nil
local large, small, left, len = 0, 0, 0, 1

function Haptics.start(p) parent = p table.clear(made) end
local function motors(a, b)
	pcall(function()
		HapticService:SetMotor(PAD, Enum.VibrationMotor.Large, a)
		HapticService:SetMotor(PAD, Enum.VibrationMotor.Small, b)
	end)
end
function Haptics.play(kind)
	local k = KIND[kind]
	if not k or Haptics.level <= 0 then return end
	if Haptics.pad then
		-- a stronger rumble is never cut short by a weaker one
		if left <= 0 or k[1] + k[2] >= (large + small) * left / len then large, small, left, len = k[1] * Haptics.level, k[2] * Haptics.level, k[3], k[3] end
		return
	end
	if not parent then return end
	local e = made[kind]
	if e == nil then
		local ok, i = pcall(function()
			local x = Instance.new("HapticEffect")
			x.Type = Enum.HapticEffectType[k[4]]
			x.Parent = parent
			return x
		end)
		e = ok and i or false
		made[kind] = e
	end
	if e then pcall(function() e:Play() end) end
end
function Haptics.step(dt)
	if left <= 0 then return end
	left = left - dt
	local u = left > 0 and 0.35 + 0.65 * left / len or 0
	motors(large * u, small * u)
end
function Haptics.stop()
	left = 0
	motors(0, 0)
end

return Haptics
