-- OATHSTEEL haptics: short vibrations on phones and gamepads. Devices without a motor ignore them.
local Haptics = {}
local KIND = { tap = "UIClick", hit = "GameplayCollision", big = "GameplayExplosion" }
local made, parent = {}, nil

function Haptics.start(p) parent = p table.clear(made) end
function Haptics.play(kind)
	if not parent then return end
	local e = made[kind]
	if e == nil then
		local ok, i = pcall(function()
			local x = Instance.new("HapticEffect")
			x.Type = Enum.HapticEffectType[KIND[kind]]
			x.Parent = parent
			return x
		end)
		e = ok and i or false
		made[kind] = e
	end
	if e then pcall(function() e:Play() end) end
end

return Haptics
