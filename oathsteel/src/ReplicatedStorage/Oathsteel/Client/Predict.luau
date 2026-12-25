-- OATHSTEEL prediction: your own fighter answers the moment you press. A private copy of the rules the
-- server runs moves it at once; snapshots then confirm it, nudge it, or take it back.
-- Pure logic, no Instances. Hits, blocks and damage are never decided here.
local Shared = script.Parent.Parent.Shared
local Config = require(Shared.Config)
local Sim = require(Shared.CombatSim)
local S, C, DT = Config.State, Config.Combat, Config.Tick
local Predict = {}
Predict.__index = Predict

-- states that only the server can put a fighter into
local TOLD = { [S.Stagger] = true, [S.Recoil] = true, [S.Parried] = true, [S.Holding] = true, [S.Held] = true, [S.Thrown] = true, [S.Execute] = true, [S.Executed] = true, [S.Dead] = true, [S.Down] = true, [S.Block] = true }

function Predict.new(heroId, team, opts)
	local sim = Sim.new(opts)
	local f = sim:add("me", heroId, team, 0, 0, 0)
	f.ease = C.Ease
	-- contact is the server's business: here a swing only comes out
	function sim.strike(s, g)
		g.done = true
		local m = g.move
		-- a guess that decides only how soon the next blow may follow
		local o = g.target and s.f[g.target]
		g.landed = o ~= nil and not o.dead and s:dist(g, o) <= m.range + 0.8 and o.st ~= S.Dodge and o.st ~= S.Roll
		if m.use then g.stacks, g.stackT = math.max(0, g.stacks - m.use), 0 end
		s:emit("swing", { id = "me", move = m.index, dir = g.dir })
	end
	function sim.tryExecute() return false end
	function sim.raise() end
	function sim.seize() return false end
	return setmetatable({ sim = sim, f = f, acc = 0, clock = 0, trail = {}, own = false, bound = false, ownAt = 0 }, Predict)
end

function Predict:reset(x, z, yaw)
	self.sim:reset("me", x, z, yaw)
	table.clear(self.trail)
	self.own, self.bound, self.seq, self.sentN, self.canExec, self.stanceBad = false, false, nil, nil, false, nil
	self.sim.events = {}
end

function Predict:guard(dir) self.sim:setGuard("me", dir) end
function Predict:move(x, z, sprint) self.sim:setMove("me", x, z, sprint) end
function Predict:lock(slot) self.sim:lock("me", slot) end

-- calling on a feat takes a moment of standing still; false when this is not the time for it
function Predict:cast()
	if not self.sim:cast(self.f) then return false end
	self.own, self.bound, self.ownAt = true, false, self.clock
	return true
end

-- n: the number this press was sent with; the server names it back once it has handled it
function Predict:press(action, n)
	self.sentN, self.sentAt = n, self.clock
	-- a finisher is started by the server alone
	if self.canExec and (action == "light" or action == "heavy") then return end
	self.sim:press("me", action)
end

-- everyone else, as we show them; `ahead` moves their attack to the moment our press would arrive
function Predict:see(slot, hero, team, x, z, row, ahead, you)
	local o = self.sim.f[slot]
	if not o then
		o = { id = slot, team = team, hero = hero, vT = 0, seq = 0, stacks = 0, dots = {} }
		self.sim.f[slot] = o
		table.insert(self.sim.order, slot)
	end
	o.x, o.z, o.yaw, o.dead, o.fell, o.executed = x, z, row.yaw, row.st == S.Dead or row.st == S.Executed, row.fell, row.executed
	o.winded = row.winded
	o.st, o.t, o.wind, o.len, o.dir, o.guard, o.stacks = row.st, row.t + ahead, row.wind, row.len, row.dir, row.guard, row.stacks
	o.move = row.move > 0 and hero.moves[hero.moveIds[row.move]] or nil
	o.done = o.move == nil or o.t >= o.wind
	o.target = row.target == you and "me" or nil
end

function Predict:adopt(row, age)
	local f = self.f
	local h = f.hero
	f.st, f.t, f.len, f.wind = row.st, row.t + age, row.len, row.wind
	f.free, f.parry, f.ward = Config.guardBack(row.st, row.len, row.wind), nil, 0
	f.seq = (f.seq + 1) % 256
	f.move = (row.st == S.Attack or row.st == S.Recoil) and row.move > 0 and h.moves[h.moveIds[row.move]] or nil
	f.dir, f.done, f.leap = math.max(1, row.dir), row.st ~= S.Attack or row.t >= row.wind, nil
	f.stance, f.stanceT = row.stance > 0 and h.stances[h.stanceIds[row.stance]] or nil, 0
	f.dead = row.st == S.Dead or row.st == S.Executed
	f.other = (row.st == S.Held or row.st == S.Holding) and (row.target > 0 and row.target or "?") or nil
	if row.st == S.Revive then f.other = (self.sim:fallen(f) or { id = "?" }).id end
	if row.st == S.Dodge then f.dx, f.dz, f.dside, f.dahead = 0, 0, 0, 0 end
	if row.st ~= S.Recoil then f.buf = nil end -- a blow of the chain may already be waiting
	f.wx, f.wz, f.vT = 0, 0, 0
	self.own, self.bound = false, true
end

-- one snapshot row about ourselves. age: how old it is; rtt: how long a press takes there and back
function Predict:server(row, age, rtt)
	local f, clock = self.f, self.clock
	local ahead = age + rtt -- we are this far in front of what the row shows
	self.canExec = row.exec
	f.fell, f.hasteT, f.caught = row.fell, row.haste and 1 or 0, row.caught or nil
	local waiting = self.sentN ~= nil and (row.ack - self.sentN) % 256 >= 128 and clock - self.sentAt < rtt + 0.6
	f.hp, f.shield = row.hp, row.shield
	if not waiting then
		f.stacks, f.winded = row.stacks, row.winded
		f.wrath, f.wrathT = row.raging and 0 or row.wrath, row.raging and math.max(0.1, f.wrathT) or 0
		f.sta = f.sta + (math.min(row.sta, f.maxSta) - f.sta) * 0.25
	end

	-- does our state agree with the server's?
	local move = row.st == S.Attack and (f.move and f.move.index or 0) or row.move
	if f.dead and row.st ~= S.Dead and row.st ~= S.Executed then
		self:adopt(row, age) -- helped up, or back from the yard
	elseif f.st == row.st and move == row.move and (row.st == S.Idle or math.abs(f.t - row.t - ahead) < 0.3 + rtt) then
		if self.own then self.bound = true end
		if row.st == S.Attack then f.wind, f.len = row.wind, row.len elseif row.st == S.Revive or row.st == S.Take or row.st == S.Parried then f.len = row.len end
	else
		local wrong
		local fresh = self.own and not self.bound
		if row.st == S.Idle then
			-- a press may wait in the server's buffer for a moment before it is refused for good
			if fresh then wrong = not waiting and clock - self.ownAt > rtt + 0.35
			else wrong = f.st ~= S.Idle and f.len - f.t > 0.1 end
		elseif row.st ~= S.Dead and row.st ~= S.Executed and row.len - row.t <= ahead + 0.08 then
			wrong = false -- we are simply past it already
		else
			-- what we just did from this very state is still on its way to the server
			local sent = fresh and self.from == row.st and clock - self.ownAt < rtt + 0.3
			wrong = not sent and TOLD[row.st] or not waiting and (not fresh or clock - self.ownAt > rtt + 0.2)
		end
		if wrong then self:adopt(row, age) end
	end
	local stance = f.stance and f.stance.index or 0
	if f.st == S.Idle and row.st == S.Idle and not waiting and stance ~= row.stance then
		self.stanceBad = self.stanceBad or clock
		if clock - self.stanceBad > 0.2 + ahead then
			f.stance, f.stanceT, self.stanceBad = row.stance > 0 and f.hero.stances[f.hero.stanceIds[row.stance]] or nil, 0, nil
		end
	else
		self.stanceBad = nil
	end

	-- compare places at the same moment, then close the gap a little with every snapshot
	local h, at = self.trail, clock - ahead
	local px, pz
	for i = #h, 1, -1 do
		if h[i][1] <= at then
			local a, b = h[i], h[i + 1] or h[i]
			local u = b[1] > a[1] and (at - a[1]) / (b[1] - a[1]) or 0
			px, pz = a[2] + (b[2] - a[2]) * u, a[3] + (b[3] - a[3]) * u
			break
		end
	end
	if not px then px, pz = h[1] and h[1][2] or f.x, h[1] and h[1][3] or f.z end
	local ex, ez = row.x - px, row.z - pz
	if ex * ex + ez * ez > 36 then
		f.x, f.z = row.x, row.z
		table.clear(h)
		return
	end
	local g = TOLD[f.st] and 0.45 or 0.18
	ex, ez = ex * g, ez * g
	f.x, f.z = f.x + ex, f.z + ez
	for _, p in h do p[2], p[3] = p[2] + ex, p[3] + ez end
	if not f.target then f.yaw = f.yaw + Sim.wrap(row.yaw - f.yaw) * 0.08 end
end

-- runs the rules in fixed steps; returns what our fighter just did, for sound and effects
function Predict:step(dt)
	local sim, f = self.sim, self.f
	self.acc = math.min(self.acc + dt, 0.1)
	while self.acc >= DT do
		self.acc = self.acc - DT
		self.clock = self.clock + DT
		local seq, st = f.seq, f.st
		if f.st == S.Grab and not f.done and f.t + DT >= f.wind then f.done = true end
		sim.time = self.clock
		sim:stepFighter(f, DT)
		for _, id in sim.order do
			local o = sim.f[id]
			if o ~= f and not o.dead and not f.dead then
				local dx, dz = f.x - o.x, f.z - o.z
				local d = math.sqrt(dx * dx + dz * dz)
				if d < C.Spacing and d > 0.01 then
					local p = (C.Spacing - d) / 2
					f.x, f.z = f.x + dx / d * p, f.z + dz / d * p
				end
			end
		end
		if f.seq ~= seq and f.st ~= S.Idle and (f.st ~= st or f.st == S.Attack) then self.own, self.bound, self.ownAt, self.from = true, false, self.clock, st end
		local h = self.trail
		h[#h + 1] = { self.clock, f.x, f.z }
		if #h > 60 then table.remove(h, 1) end
	end
	local e = sim.events
	sim.events = {}
	return e
end

-- the time to draw. Our swing is stretched by the round trip, so the blade arrives when the server's
-- answer does and contact never looks late.
function Predict:shown(rtt)
	local f = self.f
	if self.own and f.st == S.Attack then
		local lag = math.min(rtt, 0.2)
		return f.t < f.wind + lag and f.t * f.wind / (f.wind + lag) or f.t - lag
	end
	return f.t
end

return Predict
