-- OATHSTEEL: Breach. The attackers walk a ram through two gates and then have a handful of lives to kill the commander;
-- the defenders pour oil on it, cut it to pieces or hold out until the time is over. Archers shoot for whoever holds
-- their post, big crossbows stand ready for anybody, and the guardian of the yard makes strong whoever fells him.
local War = require(script.Parent.War)
local Dominion = require(script.Parent.Dominion)
local min, max, abs, ceil = math.min, math.max, math.abs, math.ceil
local near = War.near

local Br = War.mode("Breach")
local D = Br.D
local HALF, LONG = 2.2, 5.5 -- the ram, as in Shared.Maps

-- the ram (cap: what is left of it), two gates (cap: how strong they still are), and for both parts of the way a
-- cauldron, a post of archers and the crossbows. gone: not in this part of the battle; boosted: not ready yet
function Br.lay(ground)
	local out = {
		{ kind = "ram", id = "Ram", x = 0, z = ground.track, r = 6, owner = 1, cap = 1, moves = true },
		{ kind = "gate", id = "1", x = 0, z = 40, r = 8, owner = 2, cap = 1 },
		{ kind = "gate", id = "2", x = 0, z = -44, r = 8, owner = 2, cap = 1 },
	}
	for i, p in ground.winches do
		out[#out + 1] = { kind = "cauldron", id = "Pour", x = p.x, z = p.z, r = 3, pz = ground.pour[i], owner = 2, cap = 0, phase = i, gone = i > 1, boosted = false }
	end
	for i, p in ground.posts do
		out[#out + 1] = { kind = "zone", id = "ARCHERS", post = true, x = p.x, z = p.z, r = p.r, owner = 0, cap = 0, phase = i, gone = i > 1, contested = false }
	end
	for _, p in ground.ballistas do
		out[#out + 1] = { kind = "ballista", id = "Bolt", x = p.x, z = p.z, r = 3, owner = 0, cap = 0, phase = p.phase, gone = true, boosted = false }
	end
	return out
end
function Br:setup()
	self.ram, self.gates, self.phase, self.charge, self.tickets = self.things[1], { self.things[2], self.things[3] }, 1, 0, 0
	self.mid = { x = 0, z = 0, r = 14 }
	self.ram.hitAt, self.ram.scald = -99, 0
	self.extra = { 1, 0, 0 }
	self.later, self.shootAt = {}, D.Volley -- what happens a moment after it was set off: { at, run }
end

---------------------------------------------------------------- places
function Br:base(team)
	local s = self.ground.camps[team][self.phase][1]
	return s[1], s[2]
end
function Br:place(w)
	w.casting, w.spree = nil, 0
	if w.role then
		local p = w.role == "commander" and self.ground.throne or self.ground.guardian
		self.sim:reset(w.id, p.x, p.z, math.pi)
		for _, x in D.Guests do if x.role == w.role then w.f.tough = x.tough end end
		return
	end
	local list = self.ground.camps[w.team][self.phase]
	local s = list[(w.spot - 1) % #list + 1]
	self.sim:reset(w.id, s[1], s[2], w.team == 1 and 0 or math.pi)
end
function Br:respawn(w) return w.role == "guardian" and D.GuardianAgain or self.phase == 3 and w.team == 2 and D.Late or D.Respawn end
function Br:shut(team) return team == 1 and self.phase == 3 and self.tickets <= 0 end
function Br:returns(w, dt)
	if w.role == "commander" then return end
	local had = w.wait
	War.returns(self, w, dt)
	-- in the last yard every return of an attacker costs one life of the whole team
	if had and not w.wait and self.phase == 3 and w.team == 1 then self.tickets = max(0, self.tickets - 1) end
end
function Br:commander()
	for _, w in self.order do if w.role == "commander" then return w end end
	return nil
end
function Br:hear(e)
	if e.e ~= "death" then return end
	local w, by = self.who[e.id], e.by and self.who[e.by]
	if w.role == "guardian" and by and not by.f.dead then
		local f = by.f
		f.hp, f.shield, f.shieldT, by.fresh = f.maxHp, D.GuardianShield, D.GuardianTime, self.time + D.GuardianTime
		self:earn(by, D.GuardianGain)
		self:say("guardian", { id = by.id })
	end
end

---------------------------------------------------------------- the ram
-- how far a place is from its side
function Br:gap(x, z)
	return math.sqrt(max(0, abs(x - self.ram.x) - HALF) ^ 2 + max(0, abs(z - self.ram.z) - LONG) ^ 2)
end
function Br:wound(n)
	local ram = self.ram
	if self.phase > 2 or ram.cap <= 0 then return end
	ram.cap = max(0, ram.cap - n / D.RamHp)
end
function Br:roll(dt)
	local ram, dock = self.ram, self.ground.docks[self.phase]
	local heroes, foes, foot = 0, 0, 0
	for _, w in self.order do
		if not w.f.dead and w.team < 3 and self:gap(w.f.x, w.f.z) < D.Push then
			if w.team == 1 then heroes = heroes + 1 else foes = foes + 1 end
		end
	end
	for _, s in self.soldiers do if s.team == 1 and self:gap(s.x, s.z) < D.Push then foot = foot + 1 end end
	local fast = heroes > 0 and foot > 0 and foes == 0
	ram.boosted, ram.contested = fast, heroes + foot == 0
	if ram.z > dock then
		if heroes + foot > 0 then ram.z = max(dock, ram.z - D.RamSpeed * (fast and 2 or 1) * dt) end
		self.sim.field:shift("ram", ram.x, ram.z)
		return
	end
	if self.time < ram.scald or heroes + foot == 0 and self.time - ram.hitAt < 1.5 then return end
	self.charge = self.charge + dt / (fast and D.ChargeFast or D.Charge)
	if self.charge < 1 then return end
	self.charge = 0
	local gate, n = self.gates[self.phase], self.phase
	gate.cap = gate.cap - 1 / D.Hits
	self:say("rammed", { n = n, left = max(0, gate.cap) })
	if gate.cap < 0.02 then self:breach() end
end
function Br:breach()
	local gate, n = self.gates[self.phase], self.phase
	gate.cap, gate.gone = 0, true
	self.sim.field:unbar(gate.id)
	self.phase, self.turn = n + 1, self.turn + 1
	for _, t in self.things do if t.phase then t.gone = t.phase ~= self.phase end end
	if self.phase == 3 then
		for _, x in D.Tickets do
			if self.ram.cap >= x[1] then
				self.tickets = x[2]
				break
			end
		end
	end
	for _, w in self.order do if w.team == 1 then self:earn(w, D.Gain.Kill) end end
	self:say("breached", { n = n, lives = self.tickets })
end

---------------------------------------------------------------- engines of war
function Br:took(w, t, n)
	if t.boosted or t.gone then return end
	if t.kind == "cauldron" then
		t.boosted, t.ready = true, self.time + D.WinchAgain
		self:say("poured", { id = w.id, n = n, x = 0, z = t.pz })
		self.later[#self.later + 1] = { at = self.time + D.PourAfter, run = function() self:scald(w, t) end }
	elseif t.kind == "ballista" then
		t.boosted, t.ready = true, self.time + D.LoadAgain
		self:bolt(w, t, n)
	end
end
function Br:scald(w, t)
	if near(self.ram.x, self.ram.z, 0, t.pz, D.PourR) then
		self:wound(D.Pour)
		self.ram.scald = self.time + 4
		self:earn(w, D.Gain.Zone)
	end
	local list = {}
	for _, s in self.soldiers do if s.team ~= w.team and near(s.x, s.z, 0, t.pz, D.PourR + 1) then list[#list + 1] = s end end
	self:fell(w, list, 99)
	for _, o in self.order do
		local f = o.f
		if o.team ~= w.team and not f.dead and near(f.x, f.z, 0, t.pz, D.PourR) then
			local n = self.sim:hurt(f, D.PourHero, w.f, "feat")
			if n > 0 then self:sting(f, n, w.f) end
			if not f.dead then self.sim:stagger(f, 0.9) end
		end
	end
end
-- a crossbow finds its own aim: the hero the gunner looks at, or the nearest one it can see, or the ram
function Br:bolt(w, t, n)
	local best, bd
	for _, o in self.order do
		local f = o.f
		if o.team ~= w.team and not f.dead and f.safeT <= 0 then
			local d = math.sqrt((f.x - t.x) ^ 2 + (f.z - t.z) ^ 2) - (w.f.target == o.id and 50 or 0)
			if d < (bd or D.BoltFar) and self.sim.field:clear(t.x, t.z, f.x, f.z) then best, bd = o, d end
		end
	end
	local ram = self.ram
	local toRam = w.team == 2 and self.phase < 3 and near(ram.x, ram.z, t.x, t.z, D.BoltFar) and self.sim.field:clear(t.x, t.z, ram.x, ram.z)
	if toRam and (not best or bd > 14) then
		self:wound(D.BoltRam)
		ram.hitAt = self.time
		self:say("bolt", { id = w.id, n = n, x = ram.x, z = ram.z })
	elseif best then
		self:say("bolt", { id = w.id, n = n, x = best.f.x, z = best.f.z })
		local hit = self.sim:hurt(best.f, D.Bolt, w.f, "feat")
		if hit > 0 then self:sting(best.f, hit, w.f) end
		if not best.f.dead then self.sim:stagger(best.f, 1.1, true) end
	else
		-- nothing in sight: it stays loaded
		t.boosted = false
	end
end
-- the archers of a post shoot at the enemy hero who stands nearest to the ram, or to the commander
function Br:volley(post)
	local team, mark, bd = post.owner, nil, 40
	for _, w in self.order do
		local f = w.f
		if w.team ~= team and w.team < 3 and not w.role and not f.dead then
			local d = self:gap(f.x, f.z)
			if d < bd then mark, bd = f, d end
		end
	end
	if not mark then return end
	local x, z = mark.x, mark.z
	self:say("volley", { team = team, x = x, z = z })
	for k = 0, 2 do
		self.later[#self.later + 1] = { at = self.time + 1.2 + k * 0.8, run = function()
			for _, w in self.order do
				local f = w.f
				if w.team ~= team and w.team < 3 and not f.dead and near(f.x, f.z, x, z, D.RainR) then
					local n = self.sim:hurt(f, D.Rain, nil, "feat")
					if n > 0 then self:say("struck", { id = f.id, dmg = math.floor(n + 0.5) }) end
				end
			end
			for _, s in self.soldiers do if s.team ~= team and near(s.x, s.z, x, z, D.RainR) then s.gone = true end end
			self:bury()
		end }
	end
end

-- a defender's blade also bites the ram
function Br:reap(f, m, arc)
	local hit = War.reap(self, f, m, arc)
	if f.team ~= 2 or self.phase > 2 or self:gap(f.x, f.z) > m.range + 0.6 then return hit end
	local cx, cz = max(self.ram.x - HALF, min(self.ram.x + HALF, f.x)), max(self.ram.z - LONG, min(self.ram.z + LONG, f.z))
	if abs(self.sim.wrap(self.sim.bearing(f, { x = cx, z = cz }) - f.yaw)) > math.rad(max(arc, 70)) then return hit end
	self:wound(f.worth * (f.might or 1))
	self.ram.hitAt = self.time
	self:earn(self.who[f.id], 1)
	self:say("chipped", { id = f.id, x = cx, z = cz, left = self.ram.cap })
	return true
end

---------------------------------------------------------------- soldiers: they walk with the ram, and in the last yard both sides have some
function Br:muster()
	local n, rng = { 0, 0 }, self.rng
	for _, s in self.soldiers do n[s.team] = n[s.team] + 1 end
	for team = 1, self.phase == 3 and 2 or 1 do
		local _, from = self:base(team)
		if team == 1 then from = min(from, self.ram.z + 24) else from = -116 end
		for i = 1, min(D.Most - n[team], D.Squad) do
			self.lastId = self.lastId % War.CAPTAIN + 1
			local k = i % 2 == 0 and 1 or -1
			table.insert(self.soldiers, {
				id = self.lastId, team = team, x = k * (4 + (i - 1) // 2 * 2.6), z = from + (i - 1) // 2 * 3 + rng:NextNumber(-1, 1), lane = k * rng:NextNumber(4.6, 7), off = rng:NextNumber(-6, 6),
				yaw = team == 1 and 0 or math.pi, hp = D.SoldierHp, st = 0, hit = rng:NextNumber(0.4, 1.4), look = 0, line = 0,
			})
		end
	end
end
function Br:goal(s)
	if self.phase == 3 then return s.lane * 1.4, s.team == 1 and -72 or -80 end
	return s.lane, self.ram.z + s.off
end

---------------------------------------------------------------- one step
function Br:rule(dt)
	for i = #self.later, 1, -1 do
		local l = self.later[i]
		if self.time >= l.at then
			table.remove(self.later, i)
			l.run()
		end
	end
	if self.phase < 3 and self.ram.cap > 0 then self:roll(dt) end
	for _, t in self.things do
		if t.boosted and t.ready and self.time >= t.ready then t.boosted, t.ready = false, nil end
		if t.post and not t.gone then Dominion.contest(self, t, dt) end
	end
	self.shootAt = self.shootAt - dt
	if self.shootAt <= 0 then
		self.shootAt = D.Volley
		for _, t in self.things do if t.post and not t.gone and t.owner > 0 then self:volley(t) end end
	end
	for _, w in self.order do
		-- nobody touches the commander before the second gate is down
		if w.role == "commander" and self.phase < 3 then w.f.safeT = 1 end
		if w.fresh and self.time < w.fresh and not w.f.dead then w.f.sta, w.f.winded = w.f.maxSta, false end
	end
	local chief = self:commander()
	self.score[1] = ceil(self.ram.cap * 100)
	self.score[2] = self.phase < 3 and ceil(self.gates[self.phase].cap * 100) or chief and ceil(chief.f.hp / chief.f.maxHp * 100) or 0
	self.extra[1], self.extra[2], self.extra[3] = self.phase, self.tickets, self.charge * 100
end
function Br:judge()
	local chief = self:commander()
	if chief and chief.f.dead then self.winner = 1
	elseif self.ram.cap <= 0 or self.time >= D.TimeLimit or self:shut(1) and self:standing(1) == 0 then self.winner = 2 end
end

---------------------------------------------------------------- what the bots do
function Br:wants(team)
	local out, ram = {}, self.ram
	local function add(j) out[#out + 1] = j end
	local function foes(x, z, r)
		local n = 0
		for _, w in self.order do if w.team == 3 - team and not w.role and not w.f.dead and near(w.f.x, w.f.z, x, z, r) then n = n + 1 end end
		return n
	end
	for i, t in self.things do
		if t.gone then continue end
		if t.post then
			add({ id = "post" .. i, x = t.x, z = t.z, r = t.r, act = "hold", v = t.owner ~= team and 12 or foes(t.x, t.z, t.r + 8) > 0 and 11 or 1 })
		elseif t.kind == "ballista" and not t.boosted and foes(t.x, t.z, 55) > 0 then
			add({ id = "bolt" .. i, x = t.x, z = t.z, r = 3, act = "take", n = i, v = 7 })
		elseif t.kind == "cauldron" and team == 2 and ram.z - t.pz < 16 then
			-- one is at the winch before the ram arrives
			local ready = not t.boosted and near(ram.x, ram.z, 0, t.pz, D.PourR - 1)
			add({ id = "pour" .. i, x = t.x, z = t.z, r = 3, act = ready and "take" or "hold", n = i, v = ready and 24 or t.boosted and 2 or 10 })
		end
	end
	if self.phase == 3 then
		local p = self.ground.throne
		if team == 1 then
			local chief = self:commander()
			if chief then add({ id = "chief", x = chief.f.x, z = chief.f.z, r = 5, act = "hunt", on = chief.id, v = 16, moves = true, crowd = -2 }) end
		else add({ id = "chief", x = p.x, z = p.z + 9, r = 8, act = "hold", v = 15, crowd = -1 }) end
	elseif team == 1 then
		-- beside it, not in front of it
		for _, k in { -1, 1 } do add({ id = "ram" .. k, x = ram.x + k * 6, z = ram.z + 1, r = 4.5, act = "hold", v = 13, moves = true, mid = true }) end
	else
		for _, k in { -1, 1 } do add({ id = "ram" .. k, x = ram.x + k * 5.6, z = ram.z - 2, r = 3, act = "batter", at = ram, v = 13, moves = true }) end
	end
	for _, w in self.order do
		-- the guardian is worth it for a strong hero while things are quiet
		if w.role == "guardian" and not w.f.dead and self.phase == 2 then add({ id = "guardian", x = w.f.x, z = w.f.z, r = 5, act = "hunt", on = w.id, v = 6, moves = true }) end
	end
	for _, j in self:prey(team, 7) do if not self.who[j.on].role then add(j) end end
	return out
end

return Br
