-- OATHSTEEL: Dominion. Three zones earn points while they are yours, two armies meet in the middle one, and at a
-- thousand points the other team breaks: nobody of it comes back until it takes ground again.
local War = require(script.Parent.War)
local min, abs = math.min, math.abs
local near = War.near

local Dom = War.mode("Dominion")
local D = Dom.D

function Dom.lay(ground)
	local out = {}
	for i, z in ground.zones do
		out[i] = { kind = "zone", id = z.id, x = z.x, z = z.z, r = z.r, mid = z.id == "B", owner = 0, cap = 0, contested = false, boosted = false }
	end
	return out
end
function Dom:setup()
	self.zones, self.mid = self.things, self.things[2]
end

-- who stands in a zone and whose colour rises; Breach uses the same for its archers. Returns the heroes inside
function Dom:contest(z, dt)
	local inside, foot = { {}, {} }, { 0, 0 }
	for _, w in self.order do
		if inside[w.team] and not w.f.dead and near(w.f.x, w.f.z, z.x, z.z, z.r) then table.insert(inside[w.team], w) end
	end
	if z.mid then
		for _, s in self.soldiers do
			if near(s.x, s.z, z.x, z.z, z.r) then foot[s.team] = foot[s.team] + 1 end
		end
	end
	local a, b = #inside[1] + foot[1] > 0, #inside[2] + foot[2] > 0
	z.contested = a and b
	if z.contested then
		for t = 1, 2 do
			for _, w in inside[t] do self:earn(w, (z.owner == t and D.Gain.Defend or D.Gain.Contest) * dt) end
		end
	end
	local team = not z.contested and (a and 1 or b and 2) or nil
	z.by = nil
	if team and z.owner ~= team then
		local sign, heads = team == 1 and 1 or -1, #inside[team]
		local speed = heads == 0 and 0.35 or 1 + D.Extra * (min(heads, 3) - 1)
		z.by = team
		if z.cap * sign < 0 then
			-- the enemy's colour has to go first
			z.cap = z.cap + sign * dt * speed / D.Drain
			if z.cap * sign >= 0 then
				z.cap = 0
				if z.owner ~= 0 then
					self:say("lost", { zone = z.id, team = z.owner, by = team })
					z.owner = 0
				end
			end
		else
			z.cap = z.cap + sign * dt * speed / D.Capture
			if z.cap * sign >= 1 then
				z.cap, z.owner, z.by = sign, team, nil
				for _, w in inside[team] do
					w.caps = w.caps + 1
					self:earn(w, D.Gain.Zone)
				end
				self:say("taken", { zone = z.id, team = team })
			end
		end
	elseif not z.contested then
		-- left alone, the colour flows back to whoever owns the zone
		local rest = z.owner == 1 and 1 or z.owner == 2 and -1 or 0
		local step = dt / D.Capture
		z.cap = abs(rest - z.cap) <= step and rest or z.cap + (rest > z.cap and step or -step)
	end
	z.boosted = false
	return inside
end
-- what a quiet own zone gives
function Dom:yield(z, inside, dt)
	if z.owner > 0 and not z.contested then
		for _, w in inside[z.owner] do
			if not z.mid then
				z.boosted = true
				self:earn(w, D.Gain.Hold * dt)
			end
			local f = w.f
			if f.hurtT > D.HealAfter and f.hp < f.maxHp then f.hp = min(f.maxHp, f.hp + D.Heal * dt) end
		end
		self.hold[z.owner] = self.hold[z.owner] + dt * (z.mid and D.Mid or z.boosted and D.Held or D.Rate)
	end
end
function Dom:owned(team)
	local n = 0
	for _, z in self.zones do if z.owner == team then n = n + 1 end end
	return n
end

function Dom:rule(dt)
	for _, z in self.zones do self:yield(z, self:contest(z, dt), dt) end
	self:strain(function(t) return D.ZoneWorth * self:owned(t) end)
end
function Dom:judge()
	if not self:broken() then War.judge(self) end
end

-- the nearest own zone nobody fights over
function Dom:refuge(w)
	local best, bd = nil, math.huge
	for _, z in self.zones do
		local d = (z.x - w.f.x) ^ 2 + (z.z - w.f.z) ^ 2
		if z.owner == w.team and not z.contested and d < bd then best, bd = { id = z.id, x = z.x, z = z.z, r = z.r, act = "hold", mid = z.mid }, d end
	end
	return best
end
-- how much every zone is worth a visit right now
function Dom:wants(team)
	local out, theirs = {}, 3 - team
	for i, z in self.zones do
		local foes = 0
		for _, w in self.order do
			if w.team == theirs and not w.f.dead and near(w.f.x, w.f.z, z.x, z.z, z.r + 12) then foes = foes + 1 end
		end
		local v = z.owner == team and (foes > 0 and 15 or z.mid and 3 or 6) or z.owner == theirs and 13 or 14
		if z.by == theirs or z.contested and z.owner == team then v = v + 4 end
		if z.mid then v = v - 2 end
		if self.breaking[team] and z.owner ~= team then v = v + 12 end
		out[i] = { id = z.id, x = z.x, z = z.z, r = z.r, v = v, act = "hold", mid = z.mid, crowd = foes >= 2 and -1 or 0 }
	end
	return out
end

return Dom
