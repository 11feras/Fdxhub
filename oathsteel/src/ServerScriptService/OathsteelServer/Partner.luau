-- OATHSTEEL training arena: a partner that does exactly what it was told, again and again, through the same
-- inputs a player has. Nobody dies for long here. See Shared.Practice for what it can be told.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Oathsteel"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Practice = require(Shared.Practice)
local BotBrain = require(script.Parent.BotBrain)
local S, C, MIRROR = Config.State, Config.Combat, Config.Mirror
local SIDE = { top = 1, left = 2, right = 3 }
local MIX = { "light", "chain", "heavy", "fire", "bash", "gb", "zone" }
local Partner = {}
Partner.__index = Partner

function Partner.new(id, playerId, rules, level, seed)
	local self = setmetatable({ id = id, player = playerId, rng = Random.new(seed or 1), wait = 1.5, level = level or Config.Strength.Default, plan = {}, downT = 0, turnT = 0, seen = {}, seed = seed or 1 }, Partner)
	self:tell(rules)
	return self
end

function Partner:tell(rules)
	self.rules = Practice.clean(rules)
	self.wait = math.min(self.wait, 0.8)
	table.clear(self.plan)
	if self.rules.act == "fight" then
		self.bot = self.bot or BotBrain.new(self.id, self.level, self.seed)
	else
		self.bot = nil
	end
end
function Partner:setStrength(n)
	self.level = n
	if self.bot then self.bot:setStrength(n) end
end

function Partner:later(t, fn) self.plan[#self.plan + 1] = { t = t, fn = fn } end
-- the side the next blow comes from. Named as the player sees it on the sign: their left, their right
function Partner:pick()
	local side = SIDE[self.rules.side]
	return side and MIRROR[side] or self.rng:NextInteger(1, 3)
end
function Partner:pace()
	local _, p = Practice.find(Practice.Paces, self.rules.pace)
	return p.wait * self.rng:NextNumber(0.85, 1.2)
end

-- both stand up again where they started
function Partner:again(sim, spots)
	for id, p in spots do
		sim:reset(id, p[1], p[2], p[3])
		sim:lock(id, id == self.id and self.player or self.id)
	end
	table.clear(self.plan)
	self.wait, self.downT = 1.2, 0
end

function Partner:blow(sim, me, act)
	local id = self.id
	if act == "mix" then act = MIX[self.rng:NextInteger(1, #MIX)] end
	sim:setGuard(id, self:pick())
	if act == "light" or act == "chain" then
		sim:press(id, "light")
		self.chain = act == "chain" and 2 or 0
	elseif act == "heavy" or act == "gb" or act == "zone" or act == "bash" then
		sim:press(id, act)
	elseif act == "fire" then
		sim:start(me, "Fire") -- the last blow of the chain on its own, so it can be learned
	end
	self.wait = self:pace()
end

-- answers to the blow that is coming, as the chosen defence says
function Partner:defend(sim, me, him)
	local how = self.rules.guard
	if him.st == S.Attack and not him.done and him.move then
		local key = him.seq
		if self.seenSeq == key then return end
		self.seenSeq = key
		local m, left = him.move, sim:impactIn(him)
		local plain = m.k == "light" or m.k == "heavy"
		if how == "open" then
			if plain and sim:need(me, him) == me.guard then sim:setGuard(self.id, me.guard % 3 + 1) end
		elseif how == "block" or how == "parry" then
			if plain then sim:setGuard(self.id, sim:need(me, him)) end
		end
		local function still() return him.st == S.Attack and him.seq == key and not him.done end
		if how == "parry" and m.k == "heavy" then
			self:later(math.max(0, left - (C.ParryEarly + C.ParryLate) / 2), function()
				if still() then sim:press(self.id, "heavy") end
			end)
		elseif how == "dodge" and (m.k ~= "light" or sim:unblockable(him)) then
			self:later(math.max(0, left - (C.DodgeIFrom + C.DodgeITo) / 2), function()
				if not still() then return end
				local side = self.rng:NextNumber() < 0.5 and 1 or -1
				sim:setMove(self.id, math.cos(me.yaw) * side, -math.sin(me.yaw) * side, false)
				self.hold = 0.15
				sim:press(self.id, "dodge")
			end)
		end
	end
	if me.st == S.Held and self.heldSeq ~= me.seq then
		self.heldSeq = me.seq
		if how == "break" and not me.caught then self:later(C.BreakWindow * 0.5, function() sim:press(self.id, "gb") end) end
	end
end

function Partner:step(sim, dt, spots)
	local me, him, r = sim.f[self.id], sim.f[self.player], self.rules
	if sim.frozen or not me or not him then return end
	for _, f in { me, him } do
		f.keep = r.health -- a blow never takes the last bit of health
		if r.health and f.hurtT > 1.6 and f.hp < f.maxHp and not f.dead then f.hp = math.min(f.maxHp, f.hp + f.maxHp * dt * 1.5) end
		if r.stamina then f.sta, f.winded = f.maxSta, false end
	end
	if r.wrath and him.wrathT <= 0 then him.wrath = Config.Wrath.Max end
	if me.dead or him.dead then
		-- a fall into the depth, or a fight to the end: a breath, then everybody is back
		if not him.exec and him.st ~= S.Execute and me.st ~= S.Execute then
			self.downT = self.downT + dt
			if self.downT > 2.6 then self:again(sim, spots) end
		end
		return
	end
	self.downT = 0
	if self.bot then
		BotBrain.shape(me, self.bot.level)
		self.bot:step(sim, dt)
		return
	end
	me.slow, me.might = nil, nil
	if me.target ~= him.id then sim:lock(self.id, him.id) end
	for i = #self.plan, 1, -1 do
		local p = self.plan[i]
		p.t = p.t - dt
		if p.t <= 0 then
			table.remove(self.plan, i)
			p.fn()
		end
	end
	self:defend(sim, me, him)

	-- stands where it is, or comes close enough to strike
	self.hold = math.max(0, (self.hold or 0) - dt)
	local d = sim:dist(me, him)
	if self.hold <= 0 then
		local want = r.act == "stand" and 30 or r.act == "gb" and 5 or 7
		local k = math.clamp((d - want) / 3, r.act == "stand" and 0 or -0.3, 1)
		sim:setMove(self.id, (him.x - me.x) / math.max(d, 0.01) * k, (him.z - me.z) / math.max(d, 0.01) * k, d > 24 and r.act ~= "stand")
	end

	-- the chain goes on from another side
	if (me.st == S.Attack or me.st == S.Recoil) and me.done and (self.chain or 0) > 0 and self.chainSeq ~= me.seq then
		self.chainSeq, self.chain = me.seq, self.chain - 1
		sim:setGuard(self.id, self:pick())
		sim:press(self.id, "light")
	elseif me.st == S.Holding and self.heldSeq ~= me.seq then
		self.heldSeq = me.seq
		self:later(0.36, function() sim:press(self.id, self.rng:NextNumber() < 0.5 and "gb" or "heavy") end)
	end

	if me.st ~= S.Idle then return end
	-- at rest the guard stays on the chosen side, or wanders
	self.turnT = self.turnT - dt
	if self.turnT <= 0 then
		self.turnT = 2.2
		if him.st ~= S.Attack and (r.guard == "hold" or r.act == "stand") then sim:setGuard(self.id, self:pick()) end
	end
	self.wait = self.wait - dt
	if r.act == "stand" or self.wait > 0 or him.st ~= S.Idle and him.st ~= S.Attack then return end
	if d < (r.act == "gb" and 7.5 or 11) and not sim:impactIn(him) then self:blow(sim, me, r.act) end
end

return Partner
