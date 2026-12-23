-- OATHSTEEL: the rules of Dominion, next to the fight simulation and just as pure: three zones, points,
-- breaking and rallying, respawns, renown and feats, and the soldiers who fight over the middle.
-- Only the server runs this; everybody else reads it from the snapshots.
local Config = require(script.Parent.Config)
local Feats = require(script.Parent.Feats)

local D, S = Config.Dominion, Config.State
local sin, cos, sqrt, min, max, abs, floor, pi = math.sin, math.cos, math.sqrt, math.min, math.max, math.abs, math.floor, math.pi

local Dom = {}
Dom.__index = Dom
local BLAME = 12 -- seconds a blow counts as help for a kill
local FOOT = 1 / 20 -- soldiers think and walk at this pace

function Dom.new(sim, ground, seed)
	local self = setmetatable({
		sim = sim, ground = ground, rng = Random.new(seed or 1), time = 0, foot = 0, wave = 0.5,
		zones = {}, hold = { 0, 0 }, score = { 0, 0 }, breaking = { false, false },
		who = {}, order = {}, soldiers = {}, lastId = 0, marks = {}, events = {}, winner = nil,
	}, Dom)
	for i, z in ground.zones do
		self.zones[i] = { id = z.id, x = z.x, z = z.z, r = z.r, mid = z.id == "B", owner = 0, cap = 0, contested = false, boosted = false }
	end
	sim.onStrike = function(f, m, arc) return self:reap(f, m, arc) end
	return self
end

function Dom:say(kind, data)
	data = data or {}
	data.e = kind
	self.events[#self.events + 1] = data
end
function Dom:drain()
	local e = self.events
	self.events = {}
	return e
end

-- a fighter of the simulation takes part; the order of joining picks the place in the yard
function Dom:join(id)
	local f, n = self.sim.f[id], 1
	for _, w in self.who do if w.team == f.team then n = n + 1 end end
	local w = { id = id, f = f, team = f.team, spot = n, renown = 0, level = 0, kills = 0, assists = 0, deaths = 0, culled = 0, caps = 0, raised = 0, wait = nil, feats = Feats.of(f.hero.id), ready = { 0, 0, 0, 0 } }
	self.who[id] = w
	self.order[#self.order + 1] = w
	self:place(w)
	return w
end
function Dom:place(w)
	local list, side = self.ground.spawns, w.team == 1 and 1 or -1
	local s = list[(w.spot - 1) % #list + 1]
	self.sim:reset(w.id, s[1] * side, s[2] * side, side == 1 and 0 or pi)
	w.casting = nil
end

local function near(ax, az, bx, bz, r)
	return (ax - bx) ^ 2 + (az - bz) ^ 2 <= r * r
end
function Dom:standing(team)
	local n = 0
	for _, w in self.order do if w.team == team and not w.f.dead then n = n + 1 end end
	return n
end

---------------------------------------------------------------- renown
function Dom:earn(w, n)
	w.renown = w.renown + n
	while w.level < 4 and w.renown >= D.Renown[w.level + 1] do
		w.level = w.level + 1
		if w.feats[w.level] == "Medic" then w.f.medic = true end
		self:say("level", { id = w.id, level = w.level })
	end
end
function Dom:knows(w, feat)
	for i = 1, w.level do if w.feats[i] == feat then return true end end
	return false
end

---------------------------------------------------------------- zones and points
function Dom:contest(z, dt)
	local inside, foot = { {}, {} }, { 0, 0 }
	for _, w in self.order do
		if not w.f.dead and near(w.f.x, w.f.z, z.x, z.z, z.r) then table.insert(inside[w.team], w) end
	end
	if z.mid then
		for _, s in self.soldiers do
			if near(s.x, s.z, z.x, z.z, z.r) then foot[s.team] = foot[s.team] + 1 end
		end
	end
	local a, b = #inside[1] + foot[1] > 0, #inside[2] + foot[2] > 0
	z.contested = a and b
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
	if z.owner > 0 and not z.contested then
		for _, w in inside[z.owner] do
			if not z.mid then
				z.boosted = true
				self:earn(w, D.Gain.Hold * dt)
			end
			local f = w.f
			if f.hurtT > D.HealAfter and f.hp < f.maxHp then f.hp = min(f.maxHp, f.hp + D.Heal * dt) end
		end
		if not z.mid then self.hold[z.owner] = self.hold[z.owner] + dt * (D.Rate + (z.boosted and D.Boost or 0)) end
	end
end
function Dom:owned(team)
	local n = 0
	for _, z in self.zones do if z.owner == team then n = n + 1 end end
	return n
end
function Dom:count()
	for t = 1, 2 do
		local worth = D.ZoneWorth * self:owned(t)
		self.hold[t] = min(self.hold[t], D.Goal - worth)
		self.score[t] = floor(self.hold[t] + worth + 1e-6)
	end
	for t = 1, 2 do
		local broken = self.score[3 - t] >= D.Goal
		if broken ~= self.breaking[t] then
			self.breaking[t] = broken
			self:say(broken and "breaking" or "rally", { team = t })
		end
	end
end

---------------------------------------------------------------- falling and coming back
-- reads what the simulation just told: who fell, who was finished off, who was helped up
function Dom:watch(events)
	for _, e in events do
		if e.e == "death" then
			local w = self.who[e.id]
			w.deaths, w.wait, w.casting = w.deaths + 1, D.Respawn, nil
			local by, last = e.by and self.who[e.by], -99
			local helpers = {}
			for id, at in w.f.blame do
				local h = self.who[id]
				if h and h.team ~= w.team and self.sim.time - at < BLAME then
					helpers[#helpers + 1] = h
					-- a fall or a bleeding wound belongs to whoever struck last
					if not e.by and at > last then by, last = h, at end
				end
			end
			for _, h in helpers do
				if h ~= by then
					h.assists = h.assists + 1
					self:earn(h, D.Gain.Assist)
				end
			end
			if by then
				by.kills = by.kills + 1
				self:earn(by, D.Gain.Kill)
			end
			self:say("kill", { id = w.id, by = by and by.id, kind = e.kind })
		elseif e.e == "execute" then
			local w, by = self.who[e.on], self.who[e.id]
			if w.wait then w.wait = w.wait + D.Executed end
			self:earn(by, D.Gain.Execute)
		elseif e.e == "revive" then
			local w, by = self.who[e.id], e.by and self.who[e.by]
			w.wait = nil
			if by then
				by.raised = by.raised + 1
				self:earn(by, D.Gain.Revive)
			end
		end
	end
end
function Dom:returns(w, dt)
	if not w.wait then return end
	w.wait = max(0, w.wait - dt)
	if w.wait > 0 or self.breaking[w.team] or w.f.st == S.Executed then return end
	for _, o in self.order do
		if o.f.st == S.Revive and o.f.other == w.id then return end -- a friend is already pulling us up
	end
	w.wait = nil
	self:place(w)
	w.f.safeT = 2.5
	self:say("back", { id = w.id })
end

---------------------------------------------------------------- soldiers
function Dom:muster()
	local gate, n = self.ground.gate, { 0, 0 }
	for _, s in self.soldiers do n[s.team] = n[s.team] + 1 end
	for team = 1, 2 do
		-- the side that has lost more gets more, so without heroes the line stays about where it is
		local side = team == 1 and 1 or -1
		local squad = min(D.Most - n[team], max(2, min(D.Squad + 3, D.Squad + n[3 - team] - n[team])))
		for i = 1, squad do
			self.lastId = self.lastId % 250 + 1
			local column = ((i - 1) % 4 - 1.5) * 3.4 * side
			table.insert(self.soldiers, {
				id = self.lastId, team = team, x = column, z = side * (gate + (i - 1) // 4 * 4 + self.rng:NextNumber(-1.5, 1.5)), lane = column * 1.1 + self.rng:NextNumber(-1, 1),
				yaw = side == 1 and 0 or pi, hp = D.SoldierHp, st = 0, hit = self.rng:NextNumber(0.4, 1.4), look = 0, line = self.rng:NextNumber(0.55, 0.85),
			})
		end
	end
end
function Dom:march(dt)
	local list, rng, blows = self.soldiers, self.rng, {}
	local mid = self.zones[2]
	for _, s in list do
		local side = s.team == 1 and 1 or -1
		s.look = s.look - dt
		if s.look <= 0 or s.foe and s.foe.gone then
			s.look = 0.3
			s.foe, s.hero = nil, nil
			local best = 10
			for _, o in list do
				if o.team ~= s.team then
					local d = sqrt((o.x - s.x) ^ 2 + (o.z - s.z) ^ 2)
					if d < best then best, s.foe = d, o end
				end
			end
			for _, w in self.order do
				if w.team ~= s.team and not w.f.dead then
					local d = sqrt((w.f.x - s.x) ^ 2 + (w.f.z - s.z) ^ 2)
					if d < min(best, 7) then best, s.foe, s.hero = d, nil, w end
				end
			end
		end
		local t = s.foe or s.hero and s.hero.f
		local gx, gz = s.lane, mid.z - side * mid.r * s.line -- the far half of the zone is where they stop
		if t then gx, gz = t.x, t.z end
		local dx, dz = gx - s.x, gz - s.z
		local d = sqrt(dx * dx + dz * dz)
		local reach = t and (s.hero and 4.4 or 3.6) or 0.8
		if d > 0.1 and (t or d > reach) then s.yaw = math.atan2(-dx, -dz) end
		s.hit = s.hit - dt
		if d > reach then
			local v = D.SoldierSpeed * dt
			s.x, s.z, s.st = s.x + dx / d * min(v, d), s.z + dz / d * min(v, d), 1
		else
			s.st = s.hit < 0.3 and t and 2 or 0
			if t and s.hit <= 0 then
				s.hit = rng:NextNumber(1.3, 2.1)
				blows[#blows + 1] = s
			end
		end
	end
	-- all blows land together, so nobody wins by standing first in the list
	for _, s in blows do
		local t = s.hero and s.hero.f or s.foe
		if not s.hero then
			t.hp = t.hp - 10
			if t.hp <= 0 then t.gone = true end
		elseif not t.dead and t.st ~= S.Executed and t.st ~= S.Execute then
			self.sim:hurt(t, D.SoldierHit, nil, "soldier")
		end
	end
	-- nobody stands inside anybody else; heroes push soldiers aside
	for i = 1, #list do
		local a = list[i]
		for j = i + 1, #list do
			local b = list[j]
			local dx, dz = b.x - a.x, b.z - a.z
			local d2 = dx * dx + dz * dz
			if d2 < 5.3 and d2 > 1e-4 then
				local d = sqrt(d2)
				local p = (2.3 - d) / 2
				a.x, a.z, b.x, b.z = a.x - dx / d * p, a.z - dz / d * p, b.x + dx / d * p, b.z + dz / d * p
			end
		end
		for _, w in self.order do
			local f = w.f
			if not f.dead then
				local dx, dz = a.x - f.x, a.z - f.z
				local d2 = dx * dx + dz * dz
				if d2 < 9 and d2 > 1e-4 then
					local d = sqrt(d2)
					a.x, a.z = f.x + dx / d * 3, f.z + dz / d * 3
				end
			end
		end
		a.x = max(-24, min(24, a.x))
	end
	self:bury()
end
function Dom:bury()
	for i = #self.soldiers, 1, -1 do
		if self.soldiers[i].gone then table.remove(self.soldiers, i) end
	end
end
-- soldiers fall to a hero: points for the team, renown for the hero
function Dom:fell(w, list)
	if #list == 0 then return end
	for _, s in list do s.gone = true end
	self:bury()
	self.hold[w.team] = self.hold[w.team] + D.Soldier * #list
	w.culled = w.culled + #list
	self:earn(w, D.Gain.Soldier * #list)
	if self:knows(w, "Reaper") and not w.f.dead then w.f.hp = min(w.f.maxHp, w.f.hp + 4 * #list) end
	self:say("cull", { id = w.id, n = #list })
end
-- a hero's blade passes through everybody in front of him
function Dom:reap(f, m, arc)
	local w, list = self.who[f.id], {}
	if not w then return false end
	local reach, wide = m.range + 0.8, math.rad(max(arc, 60))
	for _, s in self.soldiers do
		if s.team ~= f.team then
			local d = sqrt((s.x - f.x) ^ 2 + (s.z - f.z) ^ 2)
			if d <= reach and abs((self.sim.bearing(f, s) - f.yaw + pi) % (2 * pi) - pi) <= wide then
				s.d = d
				list[#list + 1] = s
			end
		end
	end
	table.sort(list, function(a, b) return a.d < b.d end)
	local most = m.aoe and 99 or m.k == "light" and 3 or 5
	for i = #list, most + 1, -1 do list[i] = nil end
	self:fell(w, list)
	return #list > 0
end

---------------------------------------------------------------- feats
-- n = 1 to 4. True when the hero starts to call on it
function Dom:feat(id, n)
	local w = self.who[id]
	if not w or n > w.level or w.casting or self.time < w.ready[n] then return false end
	if Feats.Kinds[w.feats[n]].passive or not self.sim:cast(w.f) then return false end
	w.casting = { n = n, at = self.time + 0.36, seq = w.f.seq }
	self:say("cast", { id = id, feat = w.feats[n] })
	return true
end
-- the place a feat is thrown at: the enemy we look at, or the ground ahead
function Dom:aim(w, ahead, most)
	local f = w.f
	local o = f.target and self.sim.f[f.target]
	if o and not o.dead then
		local d = self.sim:dist(f, o)
		if d <= most then return o.x, o.z end
		return f.x + (o.x - f.x) / d * most, f.z + (o.z - f.z) / d * most
	end
	local fx, fz = -sin(f.yaw), -cos(f.yaw)
	local u = self.sim.field:ray(f.x, f.z, f.x + fx * ahead, f.z + fz * ahead, 5)
	return f.x + fx * ahead * max(0.15, u - 0.05), f.z + fz * ahead * max(0.15, u - 0.05)
end
local fire = {}
function fire.Mend(_, w) w.f.mendT, w.f.mendRate = 3.5, 10 end
function fire.Skin(_, w) w.f.shield, w.f.shieldT = max(w.f.shield, 35), 10 end
function fire.Swift(_, w) w.f.hasteT = 12 end
function fire.Roar(self, w, k)
	for _, o in self.sim:enemies(w.f) do
		if self.sim:dist(w.f, o) <= k.r then
			o.sta = max(0, o.sta - 45)
			if o.sta <= 0 then o.winded = true end
			o.regenLock, o.weakT = Config.Stamina.RegenDelay, 8
		end
	end
end
function fire.Knife(self, w)
	local sim, f = self.sim, w.f
	local o = f.target and sim.f[f.target]
	if not o or o.dead or not sim:sees(f, o) then
		o = nil
		local best = 45
		for _, e in sim:enemies(f) do
			local d = sim:dist(f, e)
			if d < best and abs(sim.wrap(sim.bearing(f, e) - f.yaw)) < 0.7 and sim:sees(f, e) then o, best = e, d end
		end
	end
	return { on = o and o.id, at = self.time + (o and sim:dist(f, o) / 75 or 0) }
end
local function spot(ahead, most)
	return function(self, w, k)
		local x, z = self:aim(w, ahead, most)
		return { x = x, z = z, from = self.time + k.delay, till = self.time + k.delay + k.time, r = k.r }
	end
end
fire.Flask, fire.Arrows, fire.Stones = spot(13, 22), spot(20, 36), spot(20, 36)
function fire.Banner(self, w, k)
	return { x = w.f.x, z = w.f.z, from = self.time, till = self.time + k.time, r = k.r }
end

function Dom:casts(w)
	local c = w.casting
	if not c then return end
	if w.f.st ~= S.Cast or w.f.seq ~= c.seq then w.casting = nil return end
	if self.time < c.at then return end
	w.casting = nil
	local name = w.feats[c.n]
	local k = Feats.Kinds[name]
	local mark = fire[name](self, w, k)
	w.ready[c.n] = self.time + k.cd
	if mark then
		mark.feat, mark.w, mark.team, mark.tick = name, w, w.team, 0
		table.insert(self.marks, mark)
	end
	self:say("feat", { id = w.id, feat = name, n = c.n, cd = k.cd, x = mark and mark.x, z = mark and mark.z, on = mark and mark.on })
end
-- everything that lies, burns or falls on the ground
function Dom:work(m, dt)
	local sim, by = self.sim, m.w.f
	if m.feat == "Knife" then
		if self.time < m.at then return true end
		local v = m.on and sim.f[m.on]
		if v and not v.dead then
			if v.st == S.Dodge and v.dodgedT < Config.Combat.DodgeITo then self:say("struck", { id = v.id, by = by.id, dmg = 0 })
			else self:say("struck", { id = v.id, by = by.id, dmg = floor(sim:hurt(v, 24, by, "feat") + 0.5) }) end
		end
		return false
	end
	if self.time < m.from then return true end
	if m.feat == "Banner" then
		for _, w in self.order do
			local f = w.f
			if w.team == m.team and not f.dead and near(f.x, f.z, m.x, m.z, m.r) then
				f.boldT = 0.4
				f.hp = min(f.maxHp, f.hp + 2 * dt)
			end
		end
		return self.time < m.till
	end
	m.tick = m.tick - dt
	if m.tick <= 0 then
		local hit, down = 8, false
		if m.feat == "Flask" then m.tick, hit = 0.5, 4.5
		elseif m.feat == "Arrows" then m.tick, hit = 0.8, 17
		else m.tick, hit, down = 9, 52, true end
		for _, w in self.order do
			local f = w.f
			if w.team ~= m.team and not f.dead and f.st ~= S.Executed and f.st ~= S.Execute and near(f.x, f.z, m.x, m.z, m.r) then
				local n = sim:hurt(f, hit, by, "feat")
				if n > 0 then self:say("struck", { id = f.id, by = by.id, dmg = floor(n + 0.5) }) end
				if down and not f.dead and f.safeT <= 0 and f.st ~= S.Wrath then
					sim:stagger(f, 1.2, true)
					sim:shove(f, { x = m.x, z = m.z, id = by.id }, 4, 0.3, true)
				end
			end
		end
		local list = {}
		for _, s in self.soldiers do
			if s.team ~= m.team and near(s.x, s.z, m.x, m.z, m.r) then list[#list + 1] = s end
		end
		self:fell(m.w, list)
	end
	return self.time < m.till
end

---------------------------------------------------------------- one step, after the fight has moved
-- events: what the simulation reported for this step
function Dom:step(dt, events)
	if self.winner then return end
	self.time = self.time + dt
	self:watch(events)
	for _, w in self.order do
		self:casts(w)
		self:returns(w, dt)
	end
	for i = #self.marks, 1, -1 do
		if not self:work(self.marks[i], dt) then table.remove(self.marks, i) end
	end
	self.wave = self.wave - dt
	if self.wave <= 0 then
		self.wave = D.Wave
		self:muster()
	end
	self.foot = self.foot + dt
	if self.foot >= FOOT then
		self:march(self.foot)
		self.foot = 0
	end
	for _, z in self.zones do self:contest(z, dt) end
	self:count()
	-- a team that breaks and has nobody left standing has lost
	local busy = false
	for _, w in self.order do if w.f.st == S.Execute then busy = true end end
	if busy then return end
	for t = 1, 2 do
		if self.breaking[t] and self:standing(t) == 0 then
			if self:standing(3 - t) > 0 or not self.breaking[3 - t] then self.winner = 3 - t
			else self.winner = self.hold[1] == self.hold[2] and 0 or self.hold[1] > self.hold[2] and 1 or 2 end
			return
		end
	end
	if self.time >= D.TimeLimit then
		self.winner = self.score[1] == self.score[2] and 0 or self.score[1] > self.score[2] and 1 or 2
	end
end

return Dom
