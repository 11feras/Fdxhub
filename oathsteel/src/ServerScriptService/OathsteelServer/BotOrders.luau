-- OATHSTEEL: what bots want in Dominion. One captain per team sends its bots to the zones that need
-- them; each bot then walks there, cuts through soldiers, helps friends up, uses its feats and stops to
-- fight whoever gets in the way. The fighting itself stays in BotBrain.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Oathsteel"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Feats = require(Shared.Feats)

local S, C, D = Config.State, Config.Combat, Config.Dominion
local sqrt, max, min, abs = math.sqrt, math.max, math.min, math.abs

local Orders = {}
Orders.__index = Orders

-- own: nobody is asked to go where a person of the team already stands
function Orders.new(dom, team)
	local self = setmetatable({ dom = dom, sim = dom.sim, field = dom.sim.field, team = team, think = 0.2, jobs = {}, keep = {}, bots = {} }, Orders)
	for i, z in dom.zones do self.keep[i] = self.field:near(z.x, z.z) end
	return self
end
function Orders:enlist(bot)
	bot.orders = self
	bot.side = {} -- what this bot remembers about its way
	self.bots[#self.bots + 1] = bot
end

local function gap(a, b) return sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) end

---------------------------------------------------------------- the captain
function Orders:step(dt)
	self.think = self.think - dt
	if self.think > 0 then return end
	self.think = 1.3
	local dom, sim, mine, theirs = self.dom, self.sim, self.team, 3 - self.team
	local free = {}
	for _, b in self.bots do
		local f = sim.f[b.id]
		if f and not f.dead then free[#free + 1] = { b = b, f = f } end
	end
	-- how much every zone is worth a visit right now
	local want, crowd = {}, {}
	for i, z in dom.zones do
		local foes, people = 0, 0
		for _, w in dom.order do
			if not w.f.dead then
				local d = gap(w.f, z)
				if w.team == theirs and d < z.r + 12 then foes = foes + 1 end
				if w.team == mine and d < z.r and not self:isBot(w.id) then people = people + 1 end
			end
		end
		local v = z.owner == mine and (foes > 0 and 15 or z.mid and 3 or 6) or z.owner == theirs and 13 or 14
		if z.by == theirs or z.contested and z.owner == mine then v = v + 4 end
		if z.mid then v = v - 2 end
		if dom.breaking[mine] and z.owner ~= mine then v = v + 12 end
		want[i], crowd[i] = v, people + (foes >= 2 and -1 or 0)
	end
	-- the nearest bot takes the most urgent zone; every further one is worth less there
	while #free > 0 do
		local best, bi, bz = -math.huge, nil, nil
		for k, e in free do
			for i, z in dom.zones do
				local _, _, far = self.field:way(e.f.x, e.f.z, z.x, z.z, self.keep[i])
				local n = crowd[i]
				local v = want[i] * (n <= 0 and 1 or n == 1 and 0.5 or 0.2) - far / 17.5 + (self.jobs[e.b.id] == i and 1.6 or 0)
				if v > best then best, bi, bz = v, k, i end
			end
		end
		local e = table.remove(free, bi)
		self.jobs[e.b.id] = bz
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
				local reach = (f.target == me.id and 22 or 15) + (me.target == f.id and 8 or 0)
				if self.dom.breaking[f.team] then reach = 34 end
				local s = d - (f.target == me.id and 6 or 0) - (me.target == f.id and 5 or 0)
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
	local job = self.dom.zones[self.jobs[bot.id] or 2]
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
	if me.st == S.Revive then
		sim:setMove(bot.id, 0, 0, false)
		return
	end
	self:help(bot, me, nil, 99)

	-- running for the life: to the nearest own zone, or home
	local zone = self.jobs[bot.id] or 2
	if (side.flee or 0) > 0 or me.hp < me.maxHp * 0.3 and (side.foes or 0) == 0 and bot.level >= 3 then
		local best, bd = nil, math.huge
		for i, z in dom.zones do
			if z.owner == me.team and not z.contested and gap(me, z) < bd then best, bd = i, gap(me, z) end
		end
		if best then zone = best
		elseif (side.flee or 0) > 0 then
			local s = dom.ground.spawns[1]
			self:go(bot, me, s[1] * (me.team == 1 and 1 or -1), s[2] * (me.team == 1 and 1 or -1), nil, 6)
			return
		end
	else
		local v, d = self:friend(me)
		if v then
			if self:go(bot, me, v.x, v.z, nil, 4.6) or d < 5.4 then
				sim:setMove(bot.id, 0, 0, false)
				if me.st == S.Idle then sim:press(bot.id, "gb") end
			end
			return
		end
	end

	-- soldiers in reach are points on the way
	local s, sd = self:soldier(me, dom.zones[zone].mid and 26 or 10)
	if s and me.st == S.Idle or s and me.st == S.Attack then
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

	-- the zone: walk in, then keep moving a little so nobody stands like a post
	local z = dom.zones[zone]
	side.spotT = (side.spotT or 0) - Config.Tick
	if side.zone ~= zone or side.spotT <= 0 then
		side.zone, side.spotT = zone, bot.rng:NextNumber(3, 6)
		local a, r = bot.rng:NextNumber(0, math.pi * 2), z.r * bot.rng:NextNumber(0.15, 0.65)
		side.sx, side.sz = z.x + math.cos(a) * r, z.z + math.sin(a) * r
	end
	if gap(me, z) > z.r + 4 then self:go(bot, me, z.x, z.z, self.keep[zone], 2)
	else
		local d = sqrt((side.sx - me.x) ^ 2 + (side.sz - me.z) ^ 2)
		local k = min(1, d / 6) * (d > 1.2 and 0.7 or 0)
		sim:setMove(bot.id, (side.sx - me.x) / max(d, 0.01) * k, (side.sz - me.z) / max(d, 0.01) * k, false)
	end
end

return Orders
