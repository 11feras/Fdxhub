-- OATHSTEEL: bots play through the same inputs as a player (move, guard, press), so they use the
-- hero's real moveset and pay the same stamina. Strength (1 to 10) changes how fast they read the
-- player, how often they answer correctly, how much of the kit they know and how hard they press.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Oathsteel"):WaitForChild("Shared")
local Config = require(Shared.Config)

local S, C = Config.State, Config.Combat
local MIRROR = Config.Mirror

-- the values between two marks are blended, so every step from 1 to 10 is a real step.
-- special, gb and zone: how often those are chosen for an attack; read: matching the player's guard side;
-- deflect: dodging into a blow; wall: hiding behind the full guard
local MARKS = {
	{ at = 1, react = 0.80, block = 0.08, parry = 0, dodge = 0.02, break_ = 0.02, feint = 0, chain = 0.08, rate = 3.8, punish = 0.05, execute = 0.2, special = 0, gb = 0, read = 0.05, deflect = 0, zone = 0, wall = 0 },
	{ at = 3, react = 0.56, block = 0.28, parry = 0.01, dodge = 0.12, break_ = 0.12, feint = 0.01, chain = 0.26, rate = 2.6, punish = 0.2, execute = 0.45, special = 0.08, gb = 0.06, read = 0.1, deflect = 0, zone = 0.03, wall = 0.05 },
	{ at = 5, react = 0.42, block = 0.50, parry = 0.05, dodge = 0.25, break_ = 0.25, feint = 0.04, chain = 0.45, rate = 1.8, punish = 0.35, execute = 0.6, special = 0.15, gb = 0.11, read = 0.2, deflect = 0.03, zone = 0.06, wall = 0.08 },
	{ at = 7, react = 0.31, block = 0.74, parry = 0.22, dodge = 0.48, break_ = 0.52, feint = 0.15, chain = 0.68, rate = 1.1, punish = 0.68, execute = 0.85, special = 0.18, gb = 0.14, read = 0.3, deflect = 0.12, zone = 0.08, wall = 0.07 },
	{ at = 10, react = 0.20, block = 0.92, parry = 0.52, dodge = 0.80, break_ = 0.84, feint = 0.32, chain = 0.88, rate = 0.66, punish = 0.97, execute = 1, special = 0.18, gb = 0.14, read = 0.4, deflect = 0.26, zone = 0.08, wall = 0.05 },
}
local function tuned(n)
	local a, b = MARKS[1], MARKS[2]
	for i = 1, #MARKS - 1 do
		if n >= MARKS[i].at then a, b = MARKS[i], MARKS[i + 1] end
	end
	local u, out = math.clamp((n - a.at) / (b.at - a.at), 0, 1), {}
	for k, v in a do out[k] = v + (b[k] - v) * u end
	return out
end

local Bot = {}
Bot.__index = Bot

function Bot.new(id, strength, seed)
	local n = math.clamp(strength or Config.Strength.Default, 1, 10)
	return setmetatable({
		id = id,
		lv = tuned(n),
		level = n,
		rng = Random.new(seed or os.time()),
		nextAttack = 1,
		strafe = 1,
		strafeT = 0,
		seen = {},
		plan = {},
		feintAt = nil,
		dist = 9,
		idleT = 1,
	}, Bot)
end
-- the player may change this in the middle of a fight
function Bot:setStrength(n)
	self.level = math.clamp(n, 1, 10)
	self.lv = tuned(self.level)
end
-- body changes that go with a strength: weak bots wind up slowly and hit softly
function Bot.shape(f, n)
	n = math.clamp(math.round(n), 1, 10)
	f.slow, f.might = Config.Strength.Slow[n], Config.Strength.Might[n]
end

local function pick(rng, t)
	local keys = {}
	for k in t do keys[#keys + 1] = k end
	table.sort(keys)
	return #keys > 0 and keys[rng:NextInteger(1, #keys)] or nil
end

-- can this input do anything right now? (powder for the pistol, stamina for the rest)
local function usable(me, ref)
	local m = type(ref) == "string" and me.hero.moves[ref]
	return not (m and m.use and me.stacks < m.use)
end

function Bot:chance(p)
	return self.rng:NextNumber() < p
end

function Bot:later(t, fn)
	self.plan[#self.plan + 1] = { t = t, fn = fn }
end

-- Decide once per enemy attack how to answer it, after a human-like reaction delay.
function Bot:answer(sim, me, o)
	local lv, m = self.lv, o.move
	local key = o.id .. ":" .. o.seq
	if self.seen[o.id] == key then return end
	self.seen[o.id] = key
	local left = sim:impactIn(o)
	local react = lv.react * self.rng:NextNumber(0.85, 1.25)
	local directional = m.k == "light" or m.k == "heavy"
	if left < react then
		-- too fast to read: a guess, better at higher levels
		if directional and self:chance(lv.block * 0.45) then sim:setGuard(self.id, sim:need(me, o)) end
		return
	end
	local ub = sim:unblockable(o)
	if me.stance and me.stance.noblock then
		-- no guard in this stance: strike first or step out of the way
		if not me.stance.evade and self:chance(math.max(lv.dodge, lv.block * 0.8)) then self:dodgeAt(sim, me, o, m, react) end
		return
	end
	-- two of them at once, or a moment of doubt: every side is covered until the blows are over
	if directional and not ub and me.sta > 45 and me.st == S.Idle and not me.stance then
		local crowd = 0
		for _, e in sim:enemies(me) do
			if e ~= o and e.st == S.Attack and not e.done and e.target == me.id and sim:dist(me, e) < 14 then crowd = crowd + 1 end
		end
		if self:chance(crowd > 0 and lv.block or lv.wall) then
			self:later(react, function() sim:press(self.id, "full") end)
			self:later(math.max(react, left) + self.rng:NextNumber(0.2, 0.5), function() sim:press(self.id, "open") end)
			return
		end
		if me.hero.deflect and self:chance(lv.deflect) then return self:dodgeAt(sim, me, o, m, react, true) end
	end
	if directional then
		self:later(react, function()
			if self:chance(lv.block) or ub then sim:setGuard(self.id, sim:need(me, o)) end
			local wait = (o.wind - o.t) - self.rng:NextNumber(C.ParryLate + 0.02, C.ParryEarly - 0.03)
			if self:chance(ub and lv.parry + 0.25 or lv.parry) then
				self:later(math.max(0, wait), function()
					if o.st == S.Attack and o.move == m and not o.done then sim:press(self.id, "heavy") end
				end)
			elseif ub and self:chance(lv.dodge) then
				self:dodgeAt(sim, me, o, m)
			end
		end)
	elseif self:chance(lv.dodge) then
		self:dodgeAt(sim, me, o, m, react)
	end
end

-- into: on purpose toward the blow, which is what makes a deflect
function Bot:dodgeAt(sim, me, o, m, react, into)
	-- the blow has to land inside the part of the dodge that turns it away, or that nothing touches
	local wait = math.max(react or 0, (o.wind - o.t) - self.rng:NextNumber(into and C.DeflectFrom + 0.03 or C.DodgeIFrom + 0.01, into and C.DeflectTo - 0.03 or C.DodgeITo - 0.02))
	self:later(wait, function()
		if o.st == S.Attack and o.move == m and not o.done then
			local side = self:chance(0.5) and 1 or -1
			local need = sim:need(me, o)
			if into and need ~= 1 then side = need == 3 and 1 or -1 end
			if into and need == 1 then sim:setMove(self.id, -math.sin(me.yaw), -math.cos(me.yaw), false)
			else sim:setMove(self.id, math.cos(me.yaw) * side, -math.sin(me.yaw) * side, false) end
			self.hold = 0.12
			sim:press(self.id, "dodge")
			if self:chance(into and 1 or self.lv.punish) then
				self:later(into and 0.26 or 0.3, function()
					local opts = me.hero.dodge or {}
					local act = pick(self.rng, opts)
					if act and not usable(me, opts[act]) then act = nil end
					sim:press(self.id, me.deflectT > 0 and "light" or act or "gb")
				end)
			end
		end
	end)
end

function Bot:near(sim, me)
	local n = 0
	for _, e in sim:enemies(me) do
		if sim:dist(me, e) < 12 then n = n + 1 end
	end
	return n
end
-- a friend stands where a swing all around would meet them
function Bot:crowded(sim, me)
	for _, id in sim.order do
		local v = sim.f[id]
		if v ~= me and v.team == me.team and not v.dead and sim:dist(me, v) < 11 then return true end
	end
	return false
end
-- the enemy has just missed and cannot guard for a moment: somebody caught there cannot shake off a hand
local function open(o, d)
	local rest = o.len - o.t
	return d < C.GrabRange + 2 and o.wrathT <= 0 and rest > C.GrabTime + 0.05 and (o.st == S.Attack and o.done or o.st == S.Grab and o.done or o.st == S.Roll and o.t > 0.5)
end

function Bot:attack(sim, me, o, d)
	local lv, h = self.lv, me.hero
	-- read the enemy guard and hit where it is not
	local dir = self.rng:NextInteger(1, 3)
	if self:chance(self.level / 10) and MIRROR[dir] == o.guard then dir = dir % 3 + 1 end
	sim:setGuard(self.id, dir)
	local roll = self.rng:NextNumber()
	local act
	if o.st == S.Parried and self:chance(lv.punish) then
		-- a parried light leaves time for a heavy, a parried heavy only for something quick
		act = o.reel == "heavy" and "heavy" or self:chance(0.7) and "light" or "gb"
	elseif open(o, d) and self:chance(lv.punish) then
		act = self:chance(0.7) and "gb" or "heavy"
	elseif o.st == S.Parried or o.st == S.Stagger or o.st == S.Block or o.st == S.Down then
		-- whoever is still shaken cannot be grabbed
		act = self:chance(lv.punish) and self:chance(0.5) and "heavy" or "light"
	elseif roll < lv.special then act = "special"
	elseif roll < lv.special + lv.gb then act = self.level >= 3 and self:chance(0.35) and "bash" or "gb"
	elseif me.sta > 50 and not self:crowded(sim, me) and roll < lv.special + lv.gb + lv.zone * (self:near(sim, me) > 1 and 4 or 1) then act = "zone"
	else act = self:chance(0.6) and "light" or "heavy" end
	if me.stance and not me.stance.plain then
		local open = {}
		for k, v in me.stance.open do
			if type(v) == "string" then open[k] = v end
		end
		act = pick(self.rng, open) or act
	elseif act == "special" and (me.sta < 25 or not usable(me, h.open.special)) then
		act = "light"
	end
	local reach = h.moves[act == "zone" and h.zone or act == "bash" and h.bash or type(h.open[act]) == "string" and h.open[act] or "L1"]
	if d > reach.range + reach.lunge + 1 then return end
	sim:press(self.id, act)
	if act == "heavy" and self:chance(lv.feint) then
		local softs = h.moves[h.open.heavy].soft or {}
		local soft = pick(self.rng, softs)
		if soft and not usable(me, softs[soft]) then soft = nil end
		local how = soft and self:chance(0.6) and soft or "feint"
		self:later(self.rng:NextNumber(0.16, 0.34), function() sim:press(self.id, how) end)
	end
end

function Bot:step(sim, dt)
	local me, lv = sim.f[self.id], self.lv
	if not me or me.dead or sim.frozen then
		table.clear(self.plan)
		return
	end
	for i = #self.plan, 1, -1 do
		local p = self.plan[i]
		p.t = p.t - dt
		if p.t <= 0 then
			table.remove(self.plan, i)
			p.fn()
		end
	end
	self.hold = math.max(0, (self.hold or 0) - dt)

	-- in Dominion a captain says where to go; the fighting below only starts when an enemy is near
	local o, d
	if self.orders then o, d = self.orders:foe(self, me) else o, d = sim:nearestEnemy(me) end
	if me.exec and me.st == S.Idle and not self.execTried then
		self.execTried = true
		if self:chance(self.lv.execute) then
			self:later(0.25, function() sim:press(self.id, "heavy") end)
		end
	elseif not me.exec then
		self.execTried = nil
	end
	if not o then
		if self.orders then self.orders:travel(self, me) else sim:setMove(self.id, 0, 0, false) end
		return
	end
	if self.orders then self.orders:help(self, me, o, d) end
	if me.target ~= o.id then sim:lock(self.id, o.id) end

	for _, e in sim:enemies(me) do
		if e.st == S.Attack and not e.done and e.target == me.id and sim:dist(me, e) < 34 then self:answer(sim, me, e) end
	end

	-- grabbed: try to break free once
	if me.st == S.Held and self.heldSeq ~= me.seq then
		self.heldSeq = me.seq
		if self:chance(self.lv.break_) then
			self:later(self.rng:NextNumber(0.08, C.BreakWindow - 0.05), function() sim:press(self.id, "gb") end)
		end
	elseif me.st == S.Holding and self.heldSeq ~= me.seq then
		self.heldSeq = me.seq
		-- a drop close by is the best reason to throw
		local wx, wz = sim.field:drop(me.x, me.z, C.ThrowDistance - 2)
		local over = wx ~= nil and self:chance(0.1 + 0.08 * self.level)
		local throw = over or self:chance(0.35)
		self:later(self.rng:NextNumber(0.32, 0.45), function()
			if over then
				sim:setMove(self.id, wx, wz, false)
				self.hold = 0.1
			end
			sim:press(self.id, throw and "gb" or "heavy")
		end)
	elseif (me.st == S.Attack or me.st == S.Recoil) and me.move and me.done and self.chainSeq ~= me.seq then
		self.chainSeq = me.seq
		local nxt = me.move.nxt
		if nxt and me.sta > 26 and self:chance(self.lv.chain) then
			local act = pick(self.rng, nxt)
			sim:setGuard(self.id, self.rng:NextInteger(1, 3))
			if usable(me, nxt[act]) then self:later(0.05, function() sim:press(self.id, act) end) end
		end
	elseif me.wrath >= Config.Wrath.Max and me.wrathT <= 0 and me.hp < me.maxHp * 0.6 and self:chance(0.05) then
		sim:press(self.id, "wrath")
	end

	-- footwork: circle at striking distance, back off when winded
	self.strafeT = self.strafeT - dt
	if self.strafeT <= 0 then
		self.strafeT = self.rng:NextNumber(0.9, 2.4)
		self.strafe = self.rng:NextInteger(-1, 1)
		self.dist = me.winded and 15 or self.rng:NextNumber(7, 10.5)
	end
	if self.hold <= 0 then
		local fx, fz = (o.x - me.x) / math.max(d, 0.01), (o.z - me.z) / math.max(d, 0.01)
		local close = math.clamp((d - self.dist) / 3, -1, 1)
		-- stay off the rim, the walls and the drops
		local inx, inz = sim.field:lean(me.x, me.z, sim.field.radius and sim.field.radius * 0.22 or 5)
		inx, inz = inx * 0.8, inz * 0.8
		local sx, sz = -fz * self.strafe * 0.6, fx * self.strafe * 0.6
		sim:setMove(self.id, fx * close + sx + inx, fz * close + sz + inz, d > 19 or (me.running and d > 13))
	end
	if me.running and d < 17 and d > 10 and me.st == S.Idle and me.hero.sprint and self.sprintSeq ~= me.seq and self:chance(0.12) then
		self.sprintSeq = me.seq
		sim:press(self.id, "heavy")
	end
	if me.stance and me.st == S.Idle and self.stanceSeq ~= me.seq then
		self.stanceSeq = me.seq
		self.nextAttack = math.min(self.nextAttack, self.rng:NextNumber(0.6, 1.2) * self.lv.react)
	end

	-- between blows the guard keeps moving; good fighters cover the side the player is holding
	self.idleT = self.idleT - dt
	if self.idleT <= 0 then
		self.idleT = self.rng:NextNumber(0.8, 2.6)
		if me.st == S.Idle and not sim:impactIn(o) then
			sim:setGuard(self.id, self:chance(lv.read) and MIRROR[o.guard] or self.rng:NextInteger(1, 3))
		end
	end

	self.nextAttack = self.nextAttack - dt
	local punishable = o.st == S.Parried or o.st == S.Down or open(o, d) and me.st == S.Idle and self:chance(lv.punish * 0.2)
	if me.st == S.Idle and not me.winded and d < 15 and (self.nextAttack <= 0 or (punishable and self.punishSeq ~= o.seq)) then
		local threatened = false
		for _, e in sim:enemies(me) do
			if sim:impactIn(e) and e.target == me.id then threatened = true end
		end
		if punishable then self.punishSeq = o.seq end
		if not threatened then
			self:attack(sim, me, o, d)
			self.nextAttack = self.lv.rate * self.rng:NextNumber(0.6, 1.6)
		end
	end
end

return Bot
