-- OATHSTEEL: Skirmish. No ground to hold: every fallen enemy is worth points, most of all to a hero who fights
-- alone, and to one who does not fall himself. At a thousand points the other team breaks for good.
local War = require(script.Parent.War)

local Sk = War.mode("Skirmish")
local D = Sk.D

Sk.lay = War.strew
function Sk:setup()
	local b = self.ground.zones[2]
	self.mid = { x = b.x, z = b.z, r = b.r }
end

-- how many enemies stood around the killer, the fallen one included, and whether a friend was there
function Sk:reward(by, w)
	local foes, friends = 1, 0
	for _, o in self.order do
		if o ~= by and o ~= w and not o.f.dead and self.sim:dist(by.f, o.f) < D.Near then
			if o.team == by.team then friends = friends + 1 else foes = foes + 1 end
		end
	end
	local pts = D.Kill + (friends == 0 and not by.f.dead and D.Alone[math.min(foes, #D.Alone)] or 0) + D.Streak[math.clamp(by.spree, 1, #D.Streak)]
	self.hold[by.team] = self.hold[by.team] + pts
	return pts
end

function Sk:rule()
	self:ripen()
	self:strain()
end
function Sk:judge()
	if not self:broken() then War.judge(self) end
end

-- the middle always has soldiers; captains and boosts are worth a way, and so is an enemy who is alone
function Sk:wants(team)
	local out = self:prey(team, 11)
	for _, j in self:gifts(9) do out[#out + 1] = j end
	local captain
	for _, s in self.soldiers do if s.captain and s.team ~= team then captain = s end end
	out[#out + 1] = { id = "mid", x = captain and captain.x or self.mid.x, z = captain and captain.z or self.mid.z, r = self.mid.r * 0.7, v = captain and 15 or 12, act = "hold", mid = true, moves = captain ~= nil }
	return out
end

return Sk
