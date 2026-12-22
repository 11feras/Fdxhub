-- OATHSTEEL training partner: gives one drill at a time and checks it from simulation events only.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Oathsteel"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Drills = require(Shared.Drills)
local S = Config.State
local Trainer = {}
Trainer.__index = Trainer

function Trainer.new(id, playerId, report)
	return setmetatable({ id = id, player = playerId, report = report, step_ = 1, done = 0, wait = 2, clock = 0, seen = {}, rng = Random.new(id and 7 or 1), pause = 0 }, Trainer)
end

function Trainer:tell()
	self.report({ step = self.step_, count = #Drills, done = math.min(math.floor(self.done), Drills[self.step_].need), need = Drills[self.step_].need })
end

function Trainer:gain(n)
	local d = Drills[self.step_]
	local before = math.floor(self.done)
	self.done = self.done + n
	if self.done >= d.need then
		self:tell()
		if self.step_ == #Drills then
			self.finished = true
			return
		end
		self.step_, self.done, self.pause, self.wait = self.step_ + 1, 0, 1.1, 1.6
		table.clear(self.seen)
		self.grabbed = nil
		self.fresh = true
	elseif math.floor(self.done) ~= before then
		self:tell()
	end
end

-- events of this tick, seen before they are sent out
function Trainer:watch(ev)
	if self.pause > 0 or self.finished then return end
	local id, me, him = Drills[self.step_].id, self.id, self.player
	for _, e in ev do
		local k = e.e
		if k == "start" and e.id == me then self.dodged, self.counted = nil, nil end
		if k == "dodge" and e.id == him then self.dodged = true end
		if k == "held" and e.id == me then self.grabbed = true end
		local ok = false
		if id == "light" or id == "heavy" then ok = k == "hit" and e.by == him and e.kind == id
		elseif id == "gb" then ok = k == "hit" and e.by == him and self.grabbed or k == "throw" and e.id == him
		elseif id == "block" then ok = e.id == him and (k == "block" or k == "parry" or k == "superior")
		elseif id == "dodge" then 			-- slipped through it, or stepped clean out of reach; one attack counts once
			ok = not self.counted and (k == "miss" and e.on == him or k == "whiff" and e.id == me and self.dodged)
			if ok then self.counted = true end
		elseif id == "parry" or id == "break" then ok = k == id and e.id == him
		elseif id == "execute" then ok = k == "executed" and e.id == him end
		if ok then self:gain(1) end
		if self.fresh then self.fresh = nil break end
	end
end

function Trainer:step(sim, dt)
	local me, him = sim.f[self.id], sim.f[self.player]
	if not self.told then self.told = true self:tell() end
	if self.pause > 0 then
		self.pause = self.pause - dt
		if self.pause <= 0 then self:tell() end
	end
	if sim.frozen or not me or not him then return end
	local id = Drills[self.step_].id
	me.slow, me.might = 1.6, 0.4 -- slow, readable swings
	-- nobody gets hurt for real while learning
	if him.hp < him.maxHp * 0.45 then him.hp = him.maxHp end
	if him.sta < 25 then him.sta = him.maxSta end
	if id ~= "execute" then
		if me.hp < me.maxHp * 0.5 then me.hp = me.maxHp end
	elseif me.hp > 18 and not me.dead then
		me.hp = 18
	end
	if me.dead then
		-- missed the finisher window: stand up and try again
		if me.st == S.Dead then
			self.deadT = (self.deadT or 0) + dt
			if self.deadT > 3 and not him.exec and him.st ~= S.Execute then
				self.deadT = 0
				sim:reset(self.id, me.x, me.z, me.yaw)
				sim:lock(self.player, self.id)
			end
		end
		return
	end
	self.deadT = 0
	if me.target ~= him.id then sim:lock(self.id, him.id) end
	local d = sim:dist(me, him)
	local want = (id == "move" or id == "guard") and 11 or 7
	local k = math.clamp((d - want) / 3, id == "move" and 0 or -0.4, 1)
	sim:setMove(self.id, (him.x - me.x) / math.max(d, 0.01) * k, (him.z - me.z) / math.max(d, 0.01) * k, false)
	if self.pause > 0 then return end

	if id == "move" then
		if self.lastX then self:gain(math.min(1, math.sqrt((him.x - self.lastX) ^ 2 + (him.z - self.lastZ) ^ 2))) end
		self.lastX, self.lastZ = him.x, him.z
	elseif id == "guard" then
		if not self.seen[him.guard] then
			self.seen[him.guard] = true
			self:gain(1)
		end
	end
	self.wait = self.wait - dt
	if self.wait > 0 then return end
	if me.st ~= S.Idle then return end
	if id == "light" or id == "heavy" then
		-- shift the guard now and then so there is always an open side to find
		sim:setGuard(self.id, self.rng:NextInteger(1, 3))
		self.wait = 2
	elseif d < 11 and him.st == S.Idle then
		local press = id == "block" and (self.rng:NextNumber() < 0.5 and "light" or "heavy") or id == "parry" and "heavy" or id == "dodge" and "bash" or id == "break" and "gb"
		if press then
			sim:setGuard(self.id, self.rng:NextInteger(1, 3))
			if press == "bash" then sim:start(me, "Pommel") else sim:press(self.id, press) end
			self.wait = 2.4
		end
	end
end

return Trainer
