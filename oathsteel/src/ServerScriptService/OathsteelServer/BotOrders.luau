-- OATHSTEEL: what bots want in a big battle. The rules of the mode name the jobs of a team; one captain per team gives
-- every bot one of them. Each bot then walks there, cuts through soldiers, helps friends up, picks things up, uses its
-- feats and stops to fight whoever gets in the way. The fighting itself stays in BotBrain.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Oathsteel"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Feats = require(Shared.Feats)
local War = require(Shared.War)

local S, C = Config.State, Config.Combat
local sqrt, max, min, abs = math.sqrt, math.max, math.min, math.abs

local Orders = {}
Orders.__index = Orders

-- jobs: what each bot is doing, a job as War:wants lists them; keep: the ways into places that never move
function Orders.new(dom, team)
	return setmetatable({ dom = dom, sim = dom.sim, field = dom.sim.field, team = team, think = 0.2, jobs = {}, keep = {}, bots = {} }, Orders)
end
-- home: { x, z, r } for somebody who only guards one place
function Orders:enlist(bot, home)
	bot.orders, bot.home = self, home
	bot.side = {} -- what this bot remembers about its way
	self.bots[#self.bots + 1] = bot
end

local function gap(a, b) return sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) end

---------------------------------------------------------------- the captain
-- what a job is still worth when so many are already on it
local CROWD = { hold = { 0.5, 0.2 }, take = { 0.12, 0.05 }, hunt = { 0.8, 0.45 }, batter = { 0.5, 0.2 } }
function Orders:doors(job)
	if job.moves then return self.field:near(job.x, job.z) end
	self.keep[job.id] = self.keep[job.id] or self.field:near(job.x, job.z)
	return self.keep[job.id]
end
function Orders:step(dt)
	self.think = self.think - dt
	if self.phase ~= self.dom.phase then self.phase, self.keep = self.dom.phase, {} end -- a gate is down: there are new ways
	if self.turn ~= self.dom.turn then self.turn, self.think = self.dom.turn, min(self.think, 0.2) end
	if self.think > 0 then return end
	self.think = 1.3
	local dom, sim, mine = self.dom, self.sim, self.team
	local free = {}
	for _, b in self.bots do
		local f = sim.f[b.id]
		if f and not f.dead and not b.home then free[#free + 1] = { b = b, f = f } end
	end
	local list, crowd = dom:wants(mine), {}
	for i, j in list do
		-- nobody is asked to go where a person of the team already is
		local people = 0
		for _, w in dom.order do
			if w.team == mine and not w.f.dead and gap(w.f, j) < (j.act == "hold" and j.r or 14) and not self:isBot(w.id) then people = people + 1 end
		end
		crowd[i] = people + (j.crowd or 0)
		j.doors = self:doors(j)
	end
	-- the nearest bot takes the most urgent job; every further one is worth less there
	while #free > 0 and #list > 0 do
		local best, bi, bz = -math.huge, 1, 1
		for k, e in free do
			local last = self.jobs[e.b.id]
			for i, j in list do
				if not j.only or j.only == e.b.id then
					local _, _, far = self.field:way(e.f.x, e.f.z, j.x, j.z, j.doors)
					local n = crowd[i]
					local v = j.v * (n <= 0 and 1 or CROWD[j.act][n] or CROWD[j.act][2]) - far / 17.5 + (last and last.id == j.id and 1.6 or 0)
					if v > best then best, bi, bz = v, k, i end
				end
			end
		end
		local e = table.remove(free, bi)
		self.jobs[e.b.id] = list[bz]
		crowd[bz] = crowd[bz] + 1
	end
end
function Orders:isBot(id)
	for _, b in self.bots do if b.id == id then return true end end
	return false
end

---------------------------------------------------------------- one bot
-- the enemy this bot should fight now, or nil to go on with its way
function Orders:foe(bot, me)
	local sim, best, bd, score = self.sim, nil, nil, math.huge
	local side = bot.side
	local eager = self.dom.mid and 15 or 24 -- where heroes are the only goal, one is worth stopping for from further away
	local foes, friends = 0, 1
	for _, w in self.dom.order do
		local f = w.f
		if f ~= me and not f.dead then
			local d = sim:dist(me, f)
			if w.team == me.team then
				if d < 18 then friends = friends + 1 end
			elseif d < 34 and sim:sees(me, f) then
				if d < 20 then foes = foes + 1 end
				-- somebody on the way is only worth stopping for when close; an attacker always is
				local reach = (f.target == me.id and 22 or eager) + (me.target == f.id and 8 or 0)
				if self.dom.breaking[f.team] then reach = 34 end
				-- a guard stays at his place; the others leave him alone unless he is what they came for
				if bot.home then reach = gap(f, bot.home) < bot.home.r and 40 or 0
				elseif w.role and self.jobs[bot.id] and self.jobs[bot.id].on ~= w.id and f.target ~= me.id then reach = 0 end
				if me.load then reach = 9 end -- whoever carries something runs as long as he can
				local s = d - (f.target == me.id and 6 or 0) - (me.target == f.id and 5 or 0)
				if self.jobs[bot.id] and self.jobs[bot.id].on == w.id then s = s - 14 end -- the one he was sent for
				if d < reach and s < score then best, bd, score = f, d, s end
			end
		end
	end
	side.foes, side.friends = foes, friends
	-- hurt and outnumbered: good fighters leave while they can
	side.flee = max(0, (side.flee or 0) - Config.Tick)
	if best and side.flee <= 0 and bot.level >= 4 and foes > friends and me.hp < me.maxHp * 0.45 and me.st == S.Idle and bd > 8 and bot:chance(0.02) then side.flee = 5 end
	if side.flee > 0 and (not best or bd > 6.5) then return nil end
	return best, bd
end

-- a fallen friend worth the walk: { fighter, distance }
function Orders:friend(me)
	local best, bd = nil, 42
	for _, w in self.dom.order do
		local f = w.f
		if w.team == me.team and w.wait and f ~= me and f.st == S.Dead and not f.fell and not f.executed then
			local d = self.sim:dist(me, f)
			local taken, danger = false, false
			for _, o in self.dom.order do
				if not o.f.dead then
					if o.team ~= me.team and gap(o.f, f) < 13 then danger = true end
					if o.f ~= me and o.f.st == S.Revive and o.f.other == f.id then taken = true end
				end
			end
			if d < bd and not taken and not danger and (self.dom.breaking[me.team] or w.wait > d / 14 + C.ReviveTime) then best, bd = f, d end
		end
	end
	return best, bd
end

function Orders:soldier(me, reach)
	local best, bd = nil, reach
	for _, s in self.dom.soldiers do
		if s.team ~= me.team then
			local d = gap(me, s)
			if d < bd then best, bd = s, d end
		end
	end
	return best, bd
end

-- walks along the way points toward a place; true when there
function Orders:go(bot, me, x, z, keep, near)
	local side = bot.side
	local d = sqrt((me.x - x) ^ 2 + (me.z - z) ^ 2)
	if d <= near then
		self.sim:setMove(bot.id, 0, 0, false)
		return true
	end
	side.wayT = (side.wayT or 0) - Config.Tick
	if side.wayT <= 0 or side.gx ~= x or side.gz ~= z then
		side.wayT, side.gx, side.gz = 0.3, x, z
		side.wx, side.wz = self.field:way(me.x, me.z, x, z, keep)
		-- not moving although it wants to: step aside for a moment
		if side.lx and sqrt((side.lx - me.x) ^ 2 + (side.lz - me.z) ^ 2) < 0.7 and me.st == S.Idle then side.dodge, side.turn = 0.7, bot:chance(0.5) and 1 or -1 end
		side.lx, side.lz = me.x, me.z
	end
	local dx, dz = side.wx - me.x, side.wz - me.z
	local l = max(0.01, sqrt(dx * dx + dz * dz))
	dx, dz = dx / l, dz / l
	if (side.dodge or 0) > 0 then
		side.dodge = side.dodge - Config.Tick
		dx, dz = dx * 0.4 - dz * side.turn, dz * 0.4 + dx * side.turn
	end
	self.sim:setMove(bot.id, dx, dz, d > 10 and me.sta > me.maxSta * 0.2)
	return false
end

-- which feat fits this moment
function Orders:help(bot, me, foe, d)
	local side = bot.side
	side.featT = (side.featT or bot.rng:NextNumber(1, 4)) - Config.Tick
	if side.featT > 0 or me.st ~= S.Idle then return end
	side.featT = bot.rng:NextNumber(1.2, 2.6)
	if not bot:chance(0.12 * bot.level) then return end
	local w = self.dom.who[bot.id]
	local job = self.jobs[bot.id]
	for n = w.level, 1, -1 do
		local kind = w.feats[n]
		if not Feats.Kinds[kind].passive and self.dom.time >= w.ready[n] then
			local use = kind == "Mend" and me.hp < me.maxHp * 0.6
				or kind == "Skin" and foe and d < 12 and me.hp < me.maxHp * 0.85
				or kind == "Swift" and not foe and job and gap(me, job) > 70
				or kind == "Knife" and foe and d > 7
				or kind == "Banner" and (foe ~= nil and (side.friends or 1) > 1 or job and gap(me, job) < job.r)
				or kind == "Roar" and foe and d < 13
				or (kind == "Flask" or kind == "Arrows" or kind == "Stones") and foe and d > 6 and foe.st ~= S.Dodge
			if use then
				if self.dom:feat(bot.id, n) then return end
			end
		end
	end
end

-- everything a bot does while no enemy hero stands in its way
function Orders:travel(bot, me)
	local sim, dom, side = self.sim, self.dom, bot.side
	if me.target then sim:lock(bot.id, nil) end
	if me.st == S.Revive or me.st == S.Take then
		sim:setMove(bot.id, 0, 0, false)
		return
	end
	self:help(bot, me, nil, 99)

	-- running for the life: to a place that heals, or home
	local job = self.jobs[bot.id]
	if bot.home then
		if self:go(bot, me, bot.home.x, bot.home.z, nil, 1.5) and me.hurtT > 6 and me.team == 3 then me.hp = min(me.maxHp, me.hp + 6 * Config.Tick) end
		return
	end
	if (side.flee or 0) > 0 or me.hp < me.maxHp * 0.3 and (side.foes or 0) == 0 and bot.level >= 3 and not me.load then
		local safe = dom:refuge(dom.who[bot.id])
		if safe then job = safe
		elseif (side.flee or 0) > 0 then
			local x, z = dom:base(me.team)
			self:go(bot, me, x, z, nil, 6)
			return
		end
	elseif not me.load then
		local v, d = self:friend(me)
		if v then
			if self:go(bot, me, v.x, v.z, nil, 4.6) or d < 5.4 then
				sim:setMove(bot.id, 0, 0, false)
				if me.st == S.Idle then sim:press(bot.id, "gb") end
			end
			return
		end
	end
	if not job then
		sim:setMove(bot.id, 0, 0, false)
		return
	end

	-- soldiers in reach are points on the way
	local s, sd
	if not me.load then s, sd = self:soldier(me, job.mid and 26 or 10) end
	if s and (me.st == S.Idle or me.st == S.Attack) then
		local dx, dz = (s.x - me.x) / max(sd, 0.01), (s.z - me.z) / max(sd, 0.01)
		local facing = abs(sim.wrap(sim.bearing(me, s) - me.yaw))
		sim:setMove(bot.id, dx, dz, sd > 14)
		side.swing = (side.swing or 0) - Config.Tick
		if sd < 7.5 and facing < 0.7 and side.swing <= 0 and me.sta > 25 then
			side.swing = max(0.5, bot.lv.react * 1.4) * bot.rng:NextNumber(0.8, 1.5)
			sim:press(bot.id, bot:chance(0.6) and "light" or "heavy")
		end
		return
	end

	if job.act == "hunt" then
		local o = sim.f[job.on]
		if not o.dead then self:go(bot, me, o.x, o.z, nil, 4) else sim:setMove(bot.id, 0, 0, false) end
		return
	end
	-- cutting the ram to pieces
	if job.act == "batter" then
		local x, z = max(job.at.x - 2, min(job.at.x + 2, me.x)), max(job.at.z - 5, min(job.at.z + 5, me.z))
		local d = sqrt((me.x - x) ^ 2 + (me.z - z) ^ 2)
		if d > 5.5 then self:go(bot, me, job.x, job.z, nil, 1)
		else
			local dx, dz = (x - me.x) / max(d, 0.01), (z - me.z) / max(d, 0.01)
			local away = abs(sim.wrap(sim.bearing(me, { x = x, z = z }) - me.yaw)) > 0.6
			sim:setMove(bot.id, dx, dz, false)
			side.swing = (side.swing or 0) - Config.Tick
			if not away and side.swing <= 0 and me.st == S.Idle and me.sta > 25 then
				side.swing = max(0.6, bot.lv.react * 1.5) * bot.rng:NextNumber(0.8, 1.4)
				sim:press(bot.id, bot:chance(0.5) and "light" or "heavy")
			end
		end
		return
	end
	-- something to pick up, to rob or to lay down
	local t = job.act == "take" and dom.things[job.n]
	if t and War.grip(dom.D, t, me.team, me.load) then
		if sim.reach(me) == job.n then
			sim:setMove(bot.id, 0, 0, false)
			if me.st == S.Idle then sim:press(bot.id, "gb") end
		else
			self:go(bot, me, job.x, job.z, not job.moves and job.doors or nil, 0.8)
		end
		return
	end

	-- a place to hold: walk in, then keep moving a little so nobody stands like a post
	side.spotT = (side.spotT or 0) - Config.Tick
	if side.zone ~= job.id or side.spotT <= 0 then
		side.zone, side.spotT = job.id, bot.rng:NextNumber(3, 6)
		local a, r = bot.rng:NextNumber(0, math.pi * 2), job.r * bot.rng:NextNumber(0.15, 0.65)
		side.sx, side.sz = math.cos(a) * r, math.sin(a) * r
	end
	if gap(me, job) > job.r + 4 then self:go(bot, me, job.x, job.z, not job.moves and job.doors or nil, 2)
	else
		local dx, dz = job.x + side.sx - me.x, job.z + side.sz - me.z
		local d = sqrt(dx * dx + dz * dz)
		local k = min(1, d / 6) * (d > 1.2 and 0.7 or 0)
		sim:setMove(bot.id, dx / max(d, 0.01) * k, dz / max(d, 0.01) * k, false)
	end
end

return Orders
