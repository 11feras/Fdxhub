-- OATHSTEEL: what every big battle has in common, next to the fight simulation and just as pure: the places of a
-- team, falling and coming back, renown and feats, soldiers, and things that lie on the ground. Each mode (Dominion,
-- Skirmish, Elimination, Tribute, Breach) adds its own goal to it.
-- Only the server runs this; everybody else reads it from the snapshots.
local Config = require(script.Parent.Config)
local Feats = require(script.Parent.Feats)

local S = Config.State
local sin, cos, sqrt, min, max, abs, floor, pi = math.sin, math.cos, math.sqrt, math.min, math.max, math.abs, math.floor, math.pi

local War = {}
War.__index = War
local BLAME = 12 -- seconds a blow counts as help for a kill
local FOOT = 1 / 20 -- soldiers think and walk at this pace
War.CAPTAIN = 240 -- soldiers with a higher number are captains

-- a new mode: a table with its own rules in front of the common ones, and its own numbers
function War.mode(name)
	local class = setmetatable({ name = name, D = Config.Big[name] }, War)
	class.__index = class
	function class.new(sim, ground, seed) return War.begin(class, sim, ground, seed) end
	return class
end

-- things: what lies or stands on the field and has a state: { kind, id, x, z, r, owner, cap, contested, boosted, gone,
-- moves }. lay(ground) lists them as they are before anything has happened, and a player's screen asks for the same list.
-- mid: where the two armies meet; nil when there are no soldiers. extra: numbers for the screen
function War.lay(_) return {} end
function War.begin(class, sim, ground, seed)
	local self = setmetatable({
		sim = sim, ground = ground, rng = Random.new(seed or 1), time = 0, foot = 0, wave = 0.5, waves = 0,
		things = class.lay(ground), hold = { 0, 0, 0 }, score = { 0, 0 }, breaking = { false, false, false }, extra = {},
		who = {}, order = {}, soldiers = {}, lastId = 0, lastCaptain = 0, marks = {}, events = {}, winner = nil,
		turn = 0, -- goes up when a captain has to think again
	}, class)
	sim.onStrike = function(f, m, arc) return self:reap(f, m, arc) end
	sim.reach = function(f) return War.reach(self.D, self.things, f.team, f.x, f.z, f.load) end
	self:setup()
	return self
end
function War:setup() end

function War:say(kind, data)
	data = data or {}
	data.e = kind
	self.events[#self.events + 1] = data
end
function War:drain()
	local e = self.events
	self.events = {}
	return e
end

-- a fighter of the simulation takes part; the order of joining picks the place in the yard. role: somebody next to the
-- two teams of four (Breach)
function War:join(id, role)
	local f, n = self.sim.f[id], 1
	for _, w in self.who do if w.team == f.team then n = n + 1 end end
	local w = { id = id, role = role, f = f, team = f.team, spot = n, renown = 0, level = 0, kills = 0, assists = 0, deaths = 0, culled = 0, caps = 0, raised = 0, spree = 0, wait = nil, feats = Feats.of(f.hero.id), ready = { 0, 0, 0, 0 } }
	self.who[id] = w
	self.order[#self.order + 1] = w
	self:place(w)
	return w
end
function War:place(w)
	local list, side = self.ground.spawns, w.team == 1 and 1 or -1
	local s = list[(w.spot - 1) % #list + 1]
	self.sim:reset(w.id, s[1] * side, s[2] * side, side == 1 and 0 or pi)
	w.casting, w.spree = nil, 0
end

-- where a team is at home
function War:base(team)
	local s, k = self.ground.spawns[1], team == 1 and 1 or -1
	return s[1] * k, s[2] * k
end

local function near(ax, az, bx, bz, r)
	return (ax - bx) ^ 2 + (az - bz) ^ 2 <= r * r
end
War.near = near
function War:standing(team)
	local n = 0
	for _, w in self.order do if w.team == team and not w.f.dead then n = n + 1 end end
	return n
end
-- health of everybody who still stands, for a round that time has to decide
function War:strength(team)
	local n = 0
	for _, w in self.order do if w.team == team and not w.f.dead then n = n + w.f.hp / w.f.maxHp end end
	return n
end

---------------------------------------------------------------- renown
function War:earn(w, n)
	w.renown = w.renown + n
	while w.level < 4 and w.renown >= self.D.Renown[w.level + 1] do
		w.level = w.level + 1
		if w.feats[w.level] == "Medic" then w.f.medic = true end
		self:say("level", { id = w.id, level = w.level })
	end
end
function War:knows(w, feat)
	for i = 1, w.level do if w.feats[i] == feat then return true end end
	return false
end

---------------------------------------------------------------- things on the ground
-- how long somebody of this team needs to take hold of a thing; nil when he cannot. loaded: he carries something
function War.grip(D, t, team, loaded)
	if t.gone then return nil end
	if t.kind == "boost" then return not loaded and D.Boost.Take or nil end
	if t.kind == "offering" then
		if loaded or t.num ~= 0 or t.owner == team then return nil end -- num: who carries it
		return t.owner == 0 and D.Pick or D.Steal
	end
	if t.kind == "cauldron" then return t.owner == team and not t.boosted and D.Winch or nil end
	if t.kind == "ballista" then return not t.boosted and team < 3 and D.Load or nil end
	if t.kind == "shrine" then return loaded and t.owner == team and not t.boosted and D.Place or nil end
	return nil
end
-- the nearest thing a fighter at this place can lay hands on, and how long that takes. A player's own screen asks the same
function War.reach(D, things, team, x, z, loaded)
	local best, time, bd = nil, nil, D.Reach
	for i, t in things do
		local d = sqrt((t.x - x) ^ 2 + (t.z - z) ^ 2)
		local s = d <= bd and War.grip(D, t, team, loaded)
		if s then best, time, bd = i, s, d end
	end
	return best, time
end

-- boosts lie at their places a while after the start, and again some time after somebody took one
function War.strew(ground)
	local out = {}
	for i, b in ground.boosts do
		out[i] = { kind = "boost", id = b.id, x = b.x, z = b.z, r = 3, owner = 0, cap = 0, gone = true, at = Config.Dominion.Boost.First }
	end
	return out
end
function War:ripen()
	for i, t in self.things do
		if t.kind == "boost" and t.gone and self.time >= t.at then
			t.gone = false
			self:say("ripe", { n = i })
		end
	end
end
local gift = {}
function gift.Heal(f, B) f.hp = min(f.maxHp, f.hp + B.Heal) end
function gift.Speed(f, B) f.hasteT = B.Time end
function gift.Edge(f, B) f.edgeT = B.Time end
function gift.Stout(f, B) f.stoutT = B.Time end
-- somebody has finished lifting, laying down or robbing thing n
function War:took(w, t, n)
	if t.kind ~= "boost" or t.gone then return end
	t.gone, t.at = true, self.time + self.D.Boost.Again
	gift[t.id](w.f, self.D.Boost)
	self:say("boost", { id = w.id, n = n, kind = t.id })
end

---------------------------------------------------------------- falling and coming back
-- reads what the simulation just told: who fell, who was finished off, who was helped up, who has taken something
function War:watch(events)
	for _, e in events do
		if e.e == "death" then self:slain(e)
		elseif e.e == "execute" then
			local w = self.who[e.on]
			if w.wait then w.wait = w.wait + self.D.Executed end
		elseif e.e == "revive" then
			local w, by = self.who[e.id], e.by and self.who[e.by]
			w.wait = nil
			if by then
				by.raised = by.raised + 1
				self:earn(by, self.D.Gain.Revive)
			end
		elseif e.e == "took" then
			local t = self.things[e.n]
			if t then self:took(self.who[e.id], t, e.n) end
			self.turn = self.turn + 1
		end
		self:hear(e)
	end
end
function War:hear() end
-- how many seconds a fallen hero of this team stays away
function War:respawn(_): number return self.D.Respawn end
-- true when nobody of this team comes back
function War:shut(team) return self.breaking[team] end

function War:slain(e)
	local w = self.who[e.id]
	w.deaths, w.wait, w.casting = w.deaths + 1, self:respawn(w), nil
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
			self:earn(h, self.D.Gain.Assist)
		end
	end
	w.spree, self.turn = 0, self.turn + 1
	if by then
		by.kills, by.spree = by.kills + 1, by.spree + 1
		self:earn(by, self.D.Gain.Kill)
	end
	self:say("kill", { id = w.id, by = by and by.id, kind = e.kind, pts = by and self:reward(by, w) or nil })
end
-- the points of a kill, where a mode counts them
function War:reward() return nil end

function War:returns(w, dt)
	if not w.wait then return end
	w.wait = max(0, w.wait - dt)
	if w.wait > 0 or self:shut(w.team) or w.f.st == S.Executed then return end
	for _, o in self.order do
		if o.f.st == S.Revive and o.f.other == w.id then return end -- a friend is already pulling us up
	end
	w.wait = nil
	self:place(w)
	w.f.safeT = 2.5
	self:say("back", { id = w.id })
end

---------------------------------------------------------------- soldiers
function War:muster()
	local D = self.D
	local gate, n = self.ground.gate, { 0, 0 }
	self.waves = self.waves + 1
	local captain = D.Captain and self.waves % D.CaptainEvery == 2
	for _, s in self.soldiers do n[s.team] = n[s.team] + 1 end
	for team = 1, 2 do
		-- the side that has lost more gets more, so without heroes the line stays about where it is
		local side = team == 1 and 1 or -1
		local squad = min(D.Most - n[team], max(2, min(D.Squad + 3, D.Squad + n[3 - team] - n[team])))
		if captain then
			self.lastCaptain = self.lastCaptain % 14 + 1
			table.insert(self.soldiers, {
				id = War.CAPTAIN + self.lastCaptain, captain = true, team = team, x = 0, z = side * (gate - 3), lane = self.rng:NextNumber(-3, 3),
				yaw = side == 1 and 0 or pi, hp = D.CaptainHp, st = 0, hit = 1, look = 0, line = 0.5,
			})
		end
		for i = 1, squad do
			self.lastId = self.lastId % War.CAPTAIN + 1
			local column = ((i - 1) % 4 - 1.5) * 3.4 * side
			table.insert(self.soldiers, {
				id = self.lastId, team = team, x = column, z = side * (gate + (i - 1) // 4 * 4 + self.rng:NextNumber(-1.5, 1.5)), lane = column * 1.1 + self.rng:NextNumber(-1, 1),
				yaw = side == 1 and 0 or pi, hp = D.SoldierHp, st = 0, hit = self.rng:NextNumber(0.4, 1.4), look = 0, line = self.rng:NextNumber(0.55, 0.85),
			})
		end
	end
end
-- where a soldier walks who sees no enemy: the far half of the zone is where they stop
function War:goal(s)
	return s.lane, self.mid.z - (s.team == 1 and 1 or -1) * self.mid.r * s.line
end
function War:march(dt)
	local D, list, rng, blows = self.D, self.soldiers, self.rng, {}
	for _, s in list do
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
		local gx, gz = self:goal(s)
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
			t.hp = t.hp - (s.captain and 20 or t.captain and 4 or 10)
			if t.hp <= 0 then t.gone = true end
		elseif not t.dead and t.st ~= S.Executed and t.st ~= S.Execute then
			self.sim:hurt(t, D.SoldierHit * (s.captain and 3 or 1), nil, "soldier")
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
function War:bury()
	for i = #self.soldiers, 1, -1 do
		if self.soldiers[i].gone then table.remove(self.soldiers, i) end
	end
end
-- a hero strikes soldiers: one blow is enough, only captains stand more. hit: how much of a captain it takes
function War:fell(w, list, hit)
	local D, n, pts = self.D, 0, 0
	for _, s in list do
		if s.captain then s.hp = s.hp - hit end
		if not s.captain or s.hp <= 0 then
			s.gone, n, pts = true, n + 1, pts + (s.captain and D.Captain or D.Soldier)
		else
			self:say("clang", { id = w.id, x = s.x, z = s.z, left = s.hp / D.CaptainHp })
		end
	end
	if n == 0 then return end
	self:bury()
	self.hold[w.team] = self.hold[w.team] + pts
	w.culled = w.culled + n
	self:earn(w, D.Gain.Soldier * n)
	if self:knows(w, "Reaper") and not w.f.dead then w.f.hp = min(w.f.maxHp, w.f.hp + 4 * n) end
	self:say("cull", { id = w.id, n = n, pts = pts })
end
-- a hero's blade passes through everybody in front of him
function War:reap(f, m, arc)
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
	self:fell(w, list, m.k == "light" and 18 or 32)
	return #list > 0
end

---------------------------------------------------------------- feats
-- n = 1 to 4. True when the hero starts to call on it
function War:feat(id, n)
	local w = self.who[id]
	if not w or n > w.level or w.casting or self.time < w.ready[n] then return false end
	if Feats.Kinds[w.feats[n]].passive or not self.sim:cast(w.f) then return false end
	w.casting = { n = n, at = self.time + 0.36, seq = w.f.seq }
	self:say("cast", { id = id, feat = w.feats[n] })
	return true
end
-- the place a feat is thrown at: the enemy we look at, or the ground ahead
function War:aim(w, ahead, most)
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

function War:casts(w)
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
-- a feat has hurt somebody
function War:sting(f, n, by)
	self:say("struck", { id = f.id, by = by.id, dmg = floor(n + 0.5) })
	self:hear({ e = "struck", id = f.id })
end
-- everything that lies, burns or falls on the ground
function War:work(m, dt)
	local sim, by = self.sim, m.w.f
	if m.feat == "Knife" then
		if self.time < m.at then return true end
		local v = m.on and sim.f[m.on]
		if v and not v.dead then
			if v.st == S.Dodge and v.dodgedT < Config.Combat.DodgeITo then self:say("struck", { id = v.id, by = by.id, dmg = 0 })
			else self:sting(v, sim:hurt(v, 24, by, "feat"), by) end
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
				if n > 0 then self:sting(f, n, by) end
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
		self:fell(m.w, list, 40)
	end
	return self.time < m.till
end

---------------------------------------------------------------- one step, after the fight has moved
-- events: what the simulation reported for this step
function War:step(dt, events)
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
	if self.mid then
		self.wave = self.wave - dt
		if self.wave <= 0 then
			self.wave = self.D.Wave
			self:muster()
		end
		self.foot = self.foot + dt
		if self.foot >= FOOT then
			self:march(self.foot)
			self.foot = 0
		end
	end
	self:rule(dt)
	-- nothing is decided while somebody is being finished off
	for _, w in self.order do if w.f.st == S.Execute then return end end
	self:judge()
end
-- what the mode does in every step, and when it is over
function War:rule(_) end
function War:judge()
	if self.time >= self.D.TimeLimit then self.winner = self:ahead() end
end
-- whether the enemy knows where this hero is, wherever he stands
function War:seen() return false end
-- who has more points: 1, 2, or 0 for neither
function War:ahead()
	return self.score[1] == self.score[2] and 0 or self.score[1] > self.score[2] and 1 or 2
end

-- points: whoever reaches the goal breaks the other team. worth(team): points that are not kept for good
function War:strain(worth)
	local D = self.D
	for t = 1, 2 do
		local w = worth and worth(t) or 0
		self.hold[t] = min(self.hold[t], D.Goal - w)
		self.score[t] = floor(self.hold[t] + w + 1e-6)
	end
	for t = 1, 2 do
		local broken = self.score[3 - t] >= D.Goal
		if broken ~= self.breaking[t] then
			self.breaking[t] = broken
			self:say(broken and "breaking" or "rally", { team = t })
		end
	end
end
-- a team that breaks and has nobody left standing has lost
function War:broken()
	for t = 1, 2 do
		if self.breaking[t] and self:standing(t) == 0 then
			if self:standing(3 - t) > 0 or not self.breaking[3 - t] then self.winner = 3 - t
			else self.winner = self.hold[1] == self.hold[2] and 0 or self.hold[1] > self.hold[2] and 1 or 2 end
			return true
		end
	end
	return false
end

---------------------------------------------------------------- what the bots of a team should do
-- a list of { id, x, z, r, v (how urgent), act }. act: "hold" a place, "take" thing n, or "hunt" the fighter on.
-- moves: the place is another one every time; only: for this bot alone; crowd: how many of ours already are there
function War:wants(_) return {} end
-- the nearest place where a hurt hero gets his health back, as a job; nil when there is none
function War:refuge(w)
	local best, bd = nil, 70
	for i, t in self.things do
		local d = sqrt((t.x - w.f.x) ^ 2 + (t.z - w.f.z) ^ 2)
		if t.kind == "boost" and t.id == "Heal" and not t.gone and d < bd then best, bd = { id = "boost" .. i, x = t.x, z = t.z, r = 3, act = "take", n = i }, d end
	end
	return best
end
-- an enemy worth looking for: the nearest to the middle of our own people
function War:prey(team, v)
	local out = {}
	for _, w in self.order do
		if w.team ~= team and not w.f.dead then out[#out + 1] = { id = "hunt" .. w.id, x = w.f.x, z = w.f.z, r = 5, v = v, act = "hunt", on = w.id, moves = true } end
	end
	return out
end
-- boosts that lie ready
function War:gifts(v)
	local out = {}
	for i, t in self.things do
		if t.kind == "boost" and not t.gone then out[#out + 1] = { id = "boost" .. i, x = t.x, z = t.z, r = 3, v = v, act = "take", n = i } end
	end
	return out
end

return War
