-- OATHSTEEL: the whole fight as one deterministic simulation. No Roblox instances in here, so it
-- runs the same on the server, in edit mode and in unit tests. The server owns the only real copy.
local Config = require(script.Parent.Config)
local Heroes = require(script.Parent.Heroes)
local Field = require(script.Parent.Field)

local S, C, ST, W, V, KN = Config.State, Config.Combat, Config.Stamina, Config.Wrath, Config.Speed, Config.Knock
local MIRROR = Config.Mirror
local sin, cos, atan2, sqrt, min, max, abs, pi, exp = math.sin, math.cos, math.atan2, math.sqrt, math.min, math.max, math.abs, math.pi, math.exp

local Sim = {}
Sim.__index = Sim

local function wrap(a)
	return (a + pi) % (2 * pi) - pi
end
Sim.wrap = wrap

-- opts.field: the ground (see Field); or opts.radius and opts.ledges for a plain round arena.
-- opts.sight: beyond this distance nobody can be locked on. opts.revives: fallen friends can be helped up.
function Sim.new(opts)
	opts = opts or {}
	return setmetatable({
		field = opts.field or Field.new({ radius = opts.radius or Config.Arena.Radius, ledges = opts.ledges }),
		sight = opts.sight,
		revives = opts.revives,
		f = {},
		order = {},
		events = {},
		time = 0,
		frozen = false,
	}, Sim)
end

function Sim:emit(kind, data)
	data = data or {}
	data.e = kind
	self.events[#self.events + 1] = data
end

function Sim:drain()
	local e = self.events
	self.events = {}
	return e
end

local function setState(f, st, len)
	f.st, f.t, f.len = st, 0, len or 0
	f.seq = (f.seq + 1) % 256
	if st ~= S.Attack then f.move = nil end
	if st ~= S.Idle and st ~= S.Feint then f.parry = nil end
	-- a swing without a lock only borrows its target
	if st == S.Idle and f.loose then f.loose, f.target = nil, nil end
end
Sim.setState = setState

function Sim:add(id, heroId, team, x, z, yaw)
	local h = assert(Heroes.ById[heroId], "unknown hero " .. tostring(heroId))
	local f = { id = id, hero = h, team = team, seq = 0 }
	self.f[id] = f
	self.order[#self.order + 1] = id
	self:reset(id, x, z, yaw)
	return f
end

function Sim:remove(id)
	self.f[id] = nil
	local i = table.find(self.order, id)
	if i then table.remove(self.order, i) end
	for _, o in self.f do
		if o.target == id then o.target = nil end
		if o.other == id then
			o.other = nil
			if o.st == S.Held or o.st == S.Holding then setState(o, S.Idle) end
		end
	end
end

function Sim:reset(id, x, z, yaw)
	local f = self.f[id]
	local h = f.hero
	f.x, f.z, f.yaw = x, z, yaw or 0
	f.hp, f.maxHp = h.hp, h.hp
	f.sta, f.maxSta = h.st, h.st
	f.wrath, f.wrathT, f.shield = 0, 0, 0
	f.guard, f.guardT = 1, 1
	f.mx, f.mz, f.sprint = 0, 0, false
	f.target, f.other, f.move = nil, nil, nil
	f.stance, f.stanceT = nil, 0
	f.stacks = h.stack and h.stack.start or 0
	f.stackT = 0
	f.dots = {}
	f.slowT, f.ripT, f.regenLock, f.armorCd, f.deflectT, f.evadeT, f.dodgedT = 0, 0, 0, 0, 0, 0, 99
	f.winded, f.dead, f.exec = false, false, nil
	f.fell, f.executed, f.parry = false, false, nil
	f.buf, f.bufT, f.bufArg = nil, 0, nil
	f.brace, f.caught, f.dside, f.dahead = false, nil, 0, 0
	f.vx, f.vz, f.vT, f.vLen, f.soft = 0, 0, 0, 1, false
	f.wx, f.wz, f.loose = 0, 0, nil
	f.hasteT, f.weakT, f.boldT, f.safeT, f.mendT, f.mendRate, f.shieldT = 0, 0, 0, 0, 0, 0, 0
	f.hurtT, f.blame, f.pile, f.pileBy = 99, {}, 0, nil
	setState(f, S.Idle)
end

---------------------------------------------------------------- queries
function Sim:dist(a, b)
	return sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
end

local function bearing(a, b) -- yaw that makes a face b (Roblox look vector convention)
	return atan2(a.x - b.x, a.z - b.z)
end
Sim.bearing = bearing

function Sim:enemies(f)
	local out = {}
	for _, id in self.order do
		local o = self.f[id]
		if o.team ~= f.team and not o.dead then out[#out + 1] = o end
	end
	return out
end

-- nothing solid between two fighters
function Sim:sees(a, b)
	return self.field:clear(a.x, a.z, b.x, b.z)
end

function Sim:nearestEnemy(f)
	local best, bd = nil, math.huge
	for _, o in self:enemies(f) do
		local d = self:dist(f, o)
		if d < bd and (not self.sight or d < self.sight and self:sees(f, o)) then best, bd = o, d end
	end
	return best, bd
end

function Sim:lock(id, targetId)
	local f = self.f[id]
	local o = targetId and self.f[targetId]
	if not f then return end
	f.target, f.loose = (o and o.team ~= f.team and not o.dead) and targetId or nil, nil
end

-- seconds until an attack from `a` lands, or nil
function Sim:impactIn(a)
	if a.st == S.Attack and not a.done then return a.wind - a.t end
	return nil
end

-- The side v has to hold to stop this attack. The one he is locked on strikes from the mirrored side;
-- anybody else is stopped by guarding toward the side he comes from.
function Sim:need(v, f)
	if #self.order > 2 and v.target ~= f.id then
		local a = wrap(bearing(v, f) - v.yaw)
		if abs(a) > (v.target and C.FrontLocked or C.FrontFree) then return a > 0 and 2 or 3 end
		if v.target then return 1 end
	end
	return MIRROR[f.dir]
end

function Sim:unblockable(f)
	local m = f.move
	return m and (m.ub or (m.need and f.stacks >= m.need)) or false
end

function Sim:armored(f)
	local m = f.move
	return f.st == S.Attack and m ~= nil and m.ha ~= nil and f.t / f.wind >= m.ha and f.t <= f.wind + 0.1
end

---------------------------------------------------------------- input
function Sim:setMove(id, mx, mz, sprint)
	local f = self.f[id]
	if not f then return end
	local l = sqrt(mx * mx + mz * mz)
	if l > 1 then mx, mz = mx / l, mz / l end
	if sprint == nil then sprint = f.sprint end
	f.mx, f.mz, f.sprint = mx, mz, sprint and l > 0.5
end

function Sim:setGuard(id, dir)
	local f = self.f[id]
	if f and dir ~= f.guard and MIRROR[dir] then
		f.guard, f.guardT = dir, 0
	end
end

function Sim:press(id, action, arg)
	local f = self.f[id]
	-- the full guard is held, not pressed: it goes up as soon as the hands are free
	if f and action == "open" then
		f.brace = false
		if f.stance and f.stance.id == f.hero.full then f.stance = nil end
		return
	end
	if not f or f.dead or self.frozen then return end
	if action == "full" then
		f.brace = true
		return
	end
	if (action == "gb" or action == "bash") and f.st == S.Held and f.t <= self:breakTime(f) then
		self:shake(f)
		return
	end
	-- The two reliable presses may arrive between the same two server ticks.
	-- Only a chord sends "zone". Preserve a released light and its queued heavy.
	if action == "heavy" and f.st == S.Idle and f.buf == "light" and not f.exec then
		f.bufArg = "followHeavy"
		return
	end
	-- A second trigger edge in the last tick must not cancel an accepted parry.
	if action == "heavy" and f.parry and f.parryT <= C.ParryLate + 0.05 then return end
	if action == "heavy" and (f.st == S.Idle or f.st == S.Feint) and self:tryParry(f) then
		f.buf = nil
		return
	end
	if action == "dodge" then
		f.dodgeX, f.dodgeZ = f.mx, f.mz
	end
	if action == "zone" then
		if f.parry then return end
		-- the first of the two buttons has already begun its own blow: it turns into the zone attack
		local m = f.move
		if f.st == S.Attack and not f.done and f.fresh and f.t <= C.ZoneMerge + (f.ease or 0) and not m.zone then
			f.sta = min(f.maxSta, f.sta + (m.cost or m.k == "light" and ST.Light or ST.Heavy))
			setState(f, S.Idle)
		end
	end
	f.buf, f.bufArg, f.bufT = action, arg, C.BufferTime
end

-- how long a held fighter may still answer with a guardbreak of their own
function Sim:breakTime(f)
	if f.caught then return -1 end
	return C.BreakWindow + (f.ease or 0) + (f.lag or 0)
end
-- the held fighter throws the hand off; both stand apart again
function Sim:shake(f)
	local o = f.other and self.f[f.other]
	if not o then return end
	self:emit("break", { id = f.id, by = o.id })
	o.other, f.other = nil, nil
	setState(o, S.Recoil, 0.4)
	setState(f, S.Recoil, 0.3)
	self:shove(o, f, KN.Recoil, KN.Time, true)
	self:shove(f, o, KN.Recoil, KN.Time, true)
end

function Sim:tryParry(f)
	if f.stance and not f.stance.full then return false end
	local best, soonest = nil, math.huge
	for _, o in self:enemies(f) do
		local m = o.move
		local left = self:impactIn(o)
		if left and left < soonest and Config.canParry(m, left, f.ease) and o.target == f.id
			and f.guard == self:need(f, o) and self:sees(f, o) then
			best, soonest = o.id, left
		end
	end
	if not best then return false end
	f.parry, f.parryT = best, soonest + 0.05
	return true
end

---------------------------------------------------------------- actions
local function spend(f, n)
	f.sta = max(0, f.sta - n)
	f.regenLock = ST.RegenDelay
	if f.sta <= 0 then f.winded = true end
end

function Sim:enterStance(f, id)
	local s = f.hero.stances[id]
	f.stance, f.stanceT = s, 0
	if s.evade then f.evadeT = 0.45 end
	self:emit("stance", { id = f.id, stance = s.index })
end

function Sim:start(f, name)
	local h, m = f.hero, f.hero.moves[name]
	if m.use then
		if f.stacks < m.use then
			self:emit("dry", { id = f.id })
			f.buf = nil -- one press, one empty click
			return false
		end
	end
	spend(f, m.cost or m.k == "light" and ST.Light or ST.Heavy)
	f.fresh = f.st == S.Idle -- not part of a chain
	setState(f, S.Attack)
	f.move = m
	f.dir = m.dir or f.guard
	f.wind = m.t * (f.winded and ST.WindedSlow or 1) * (f.slow or 1)
	f.len = f.wind + m.r
	f.done, f.landed, f.lunged = false, false, 0
	f.stance, f.ripT, f.deflectT, f.exec = nil, 0, 0, nil
	if not f.target then
		local o, d = self:nearestEnemy(f)
		if o and d < 16 then f.target, f.loose = o.id, true end
	end
	-- bashes and shots can only be dodged, so a person on a slow connection gets the time back
	if m.k == "bash" or m.k == "shot" then
		local o = f.target and self.f[f.target]
		local late = o and math.min(o.lag or 0, 0.12) or 0
		f.wind, f.len = f.wind + late, f.len + late
	end
	-- whoever parried keeps the enemy off balance until the promised blow has landed
	local v = f.target and self.f[f.target]
	if v and v.st == S.Parried and v.reelBy == f.id and (v.reel == "heavy" or m.d <= C.PunishLight) then
		v.len = max(v.len, v.t + f.wind + 0.06)
	end
	self:emit("start", { id = f.id, move = m.index, dir = f.dir, ub = self:unblockable(f) or nil })
	return true
end
-- an attack that failed badly. free = "heavy": every answer lands, "light": only the quick ones
function Sim:reel(f, by, free)
	setState(f, S.Parried, free == "heavy" and C.ParriedLight or C.ParriedHeavy)
	f.reel, f.reelBy = free, by.id
end

function Sim:use(f, ref)
	if ref == nil then return false end
	if type(ref) == "table" then
		if ref.stance then
			if f.sta <= 5 then return false end
			setState(f, S.Idle)
			self:enterStance(f, ref.stance)
		else
			f.stance, f.brace = nil, false
		end
		return true
	end
	return self:start(f, ref)
end

function Sim:beginGrab(f)
	spend(f, ST.Grab)
	f.stance = nil
	setState(f, S.Grab, C.GrabTime + C.GrabRecover)
	f.done = false
	if not f.target then
		local o = self:nearestEnemy(f)
		f.target, f.loose = o and o.id, true
	end
	self:emit("grab", { id = f.id })
end

-- somebody whose next blow on f no guard stops
function Sim:menace(f)
	for _, o in self:enemies(f) do
		if o.target == f.id and self:impactIn(o) and self:unblockable(o) and self:dist(f, o) < o.move.range + o.move.lunge + 3 then return o end
	end
	return nil
end
function Sim:beginDodge(f)
	spend(f, ST.Dodge)
	f.stance = nil
	setState(f, S.Dodge, C.DodgeTime)
	local mx, mz = f.dodgeX or f.mx, f.dodgeZ or f.mz
	f.dodgeX, f.dodgeZ = nil, nil
	if mx * mx + mz * mz < 0.05 then
		mx, mz = sin(f.yaw), cos(f.yaw) -- no stick: hop back
		-- a person who forgets the stick still steps out of the way of what cannot be blocked
		local o = (f.ease or 0) > 0 and self:menace(f)
		if o then
			local side = o.dir == 3 and -1 or 1
			mx, mz = cos(f.yaw) * side, -sin(f.yaw) * side
		end
	end
	local l = sqrt(mx * mx + mz * mz)
	f.dx, f.dz = mx / l, mz / l
	-- seen from the fighter: dside >0 right, <0 left; dahead >0 forward
	f.dside = f.dx * cos(f.yaw) - f.dz * sin(f.yaw)
	f.dahead = -(f.dx * sin(f.yaw) + f.dz * cos(f.yaw))
	f.dodgedT = 0
	self:emit("dodge", { id = f.id, side = f.dside })
end

function Sim:beginWrath(f)
	f.wrath, f.wrathT, f.shield = 0, W.Time, W.Shield
	f.sta, f.winded = f.maxSta, false
	local held = f.other and self.f[f.other]
	if held then held.other = nil end
	f.other, f.stance = nil, nil
	setState(f, S.Wrath, W.CastTime)
	self:emit("wrath", { id = f.id })
	for _, o in self:enemies(f) do
		if self:dist(f, o) <= W.Blast and o.st ~= S.Executed and o.st ~= S.Execute then
			self:release(o)
			setState(o, S.Down, 0.95)
			self:shove(o, f, 5)
		end
	end
end

-- f gets hold of v: v can throw the hand off for a moment, unless he was caught while off balance
function Sim:hold(f, v, caught)
	v.stance = nil
	setState(v, S.Held, C.HoldTime)
	setState(f, S.Holding, C.HoldTime)
	f.other, v.other = v.id, f.id
	v.vT, v.wx, v.wz, v.caught = 0, 0, 0, caught
	self:emit("held", { id = v.id, by = f.id, caught = caught })
end
-- the answer to a deflect for heroes who take hold of the enemy instead of striking
function Sim:seize(f)
	local v = f.dupe and self.f[f.dupe]
	if not v or v.dead or v.st ~= S.Parried or self:dist(f, v) > C.GrabRange + 4 or not self:sees(f, v) then return false end
	f.deflectT, f.vT = 0, 0
	f.yaw = bearing(f, v)
	self:hold(f, v, true)
	return true
end
-- the nearest fallen friend who can still be helped up
function Sim:fallen(f)
	local best, bd = nil, C.ReviveRange
	for _, id in self.order do
		local o = self.f[id]
		if o.team == f.team and o ~= f and o.dead and o.st == S.Dead and not o.fell and not o.executed then
			local d = self:dist(f, o)
			if d < bd and self:sees(f, o) then best, bd = o, d end
		end
	end
	return best
end
-- a grab means helping up when a friend lies here and no enemy stands in reach
function Sim:beginHelp(f)
	local v = self.revives and self:fallen(f)
	if not v then return false end
	local o = f.target and self.f[f.target]
	if o and not o.dead and self:dist(f, o) <= C.GrabRange then return false end
	f.stance, f.other = nil, v.id
	f.yaw = bearing(f, v)
	setState(f, S.Revive, C.ReviveTime * (f.medic and 0.6 or 1))
	self:emit("help", { id = f.id, on = v.id })
	return true
end
function Sim:raise(v, by)
	v.dead, v.executed, v.fell, v.exec = false, false, false, nil
	v.hp = math.floor(v.maxHp * (by and by.medic and 0.75 or C.ReviveHealth))
	v.sta, v.winded, v.safeT = v.maxSta, false, 1.2
	v.vT, v.wx, v.wz = 0, 0, 0
	table.clear(v.blame)
	setState(v, S.Down, C.RiseTime)
	v.t = C.RiseFrom
	self:emit("revive", { id = v.id, by = by and by.id })
end
-- half a second of concentration before a feat; a blow breaks it
function Sim:cast(f)
	if f.dead or f.st ~= S.Idle then return false end
	f.stance = nil
	setState(f, S.Cast, C.CastTime)
	return true
end

function Sim:release(f)
	local o = f.other and self.f[f.other]
	if o and (o.st == S.Held or o.st == S.Holding) then setState(o, S.Idle) end
	if o then o.other = nil end
	f.other = nil
end

-- pushes o away from `from`: fast at first, then sliding to a stop. A soft shove is only the weight of a
-- blow; it never throws anyone over a ledge or into a wall.
function Sim:shove(o, from, studs, time, soft)
	local dx, dz = o.x - from.x, o.z - from.z
	local l = max(0.01, sqrt(dx * dx + dz * dz))
	time = time or 0.3
	if soft and o.vT > 0 and not o.soft then return end
	o.vx, o.vz, o.vT, o.vLen = dx / l * studs / time, dz / l * studs / time, time, time
	o.pusher, o.soft = from.id, soft
end
local function knock(self, o, from, studs)
	self:shove(o, from, studs, KN.Time, true)
end

function Sim:tryExecute(f)
	local e = f.exec
	local v = e and self.f[e.target]
	if not (v and v.st == S.Dead and self:dist(f, v) < 14) then return false end
	f.exec, f.stance = nil, nil
	f.yaw = bearing(f, v)
	setState(f, S.Execute, C.ExecuteTime)
	setState(v, S.Executed, C.ExecuteTime)
	v.x, v.z = self.field:hold(f.x - sin(f.yaw) * 4.2, f.z - cos(f.yaw) * 4.2, C.BodyRadius)
	v.yaw = wrap(f.yaw + pi)
	v.other, f.other = f.id, v.id
	-- Both finishers share the same risk, heal and duration. The server picks
	-- the style from the confirmed button, never from a client animation id.
	self:emit("execute", { id = f.id, on = v.id, alternate = f.buf == "light" or nil })
	return true
end

function Sim:act(f)
	local a = f.buf
	if not a then return end
	local h, used = f.hero, false
	-- the bash has a button of its own only from standing; anywhere else it means guardbreak
	if a == "bash" and (f.st ~= S.Idle or f.stance and not f.stance.plain) then a = "gb" end
	local canWrath = a == "wrath" and f.wrath >= W.Max and f.st ~= S.Execute and f.st ~= S.Executed and f.st ~= S.Thrown
	if canWrath then
		self:beginWrath(f)
		used = true
	elseif f.st == S.Idle then
		if (a == "light" or a == "heavy") and self:tryExecute(f) then
			used = true
		elseif a == "dodge" then
			if f.sta > 0 then self:beginDodge(f) used = true end
		elseif a == "feint" then
			f.stance, f.brace, used = nil, false, true
		elseif a == "zone" then
			if f.winded then f.buf = nil else used = self:use(f, h.zone) end
		elseif f.stance and f.stance.open[a] ~= nil then
			used = self:use(f, f.stance.open[a])
		elseif a == "gb" or a == "bash" then
			used = true
			if self:beginHelp(f) then -- a friend first
			elseif a == "bash" then used = self:use(f, h.bash)
			else self:beginGrab(f) end
		elseif f.ripT > 0 and h.riposte and h.riposte[a] then
			used = self:use(f, h.riposte[a])
		elseif f.running and (a == "heavy" or a == "light") and h.sprint then
			used = self:use(f, h.sprint)
		elseif h.open[a] then
			used = self:use(f, h.open[a])
			if not used then f.buf = nil end
		end
	elseif f.st == S.Attack then
		local m, left = f.move, f.wind - f.t
		if not f.done then
			if a == "feint" and m.feint and left > C.FeintLock then
				spend(f, ST.Feint)
				self:emit("feint", { id = f.id })
				setState(f, S.Feint, C.FeintTime)
				used = true
			elseif m.soft and m.soft[a] and left > C.FeintLock * 0.6 then
				used = self:use(f, m.soft[a])
				if used then spend(f, ST.Feint * 0.5) end
			end
		elseif f.t >= f.wind + 0.1 then
			if f.exec and (a == "light" or a == "heavy") then
				if f.t >= f.wind + 0.25 then used = self:tryExecute(f) end
			elseif m.nxt and m.nxt[a] then
				used = self:use(f, m.nxt[a])
			elseif a == "dodge" and f.t >= f.wind + 0.3 and f.sta > 0 then
				self:beginDodge(f)
				used = true
			end
		end
	elseif f.st == S.Dodge then
		if f.deflectT > 0 and h.deflect and (a == "light" or a == "heavy" or a == "gb") then
			if h.deflect == "grab" then used = self:seize(f) else used = self:start(f, h.deflect) end
		elseif a == "gb" and f.t >= C.DodgeAttackFrom and f.dahead > 0.7 then
			used = self:use(f, h.bash)
		elseif f.t >= C.DodgeAttackFrom and h.dodge and h.dodge[a] then
			used = self:use(f, h.dodge[a])
		elseif a == "gb" and f.t >= C.DodgeAttackFrom then
			self:beginGrab(f)
			used = true
		end
	elseif f.st == S.Holding then
		local v = f.other and self.f[f.other]
		if v and f.t < self:breakTime(v) then
			f.bufT = max(f.bufT, 0.05) -- the press waits until the other one had the chance to break free
		elseif v then
			if a == "gb" then
				local dx, dz = f.mx, f.mz
				if dx * dx + dz * dz < 0.05 then dx, dz = -sin(f.yaw), -cos(f.yaw) end
				local l = sqrt(dx * dx + dz * dz)
				v.vx, v.vz, v.vT, v.vLen = dx / l * C.ThrowDistance / C.ThrowTime, dz / l * C.ThrowDistance / C.ThrowTime, C.ThrowTime, C.ThrowTime
				v.pusher, v.soft = f.id, false
				f.other, v.other = nil, nil
				setState(v, S.Thrown, C.ThrowTime + 0.2)
				setState(f, S.Recoil, 0.45)
				self:emit("throw", { id = f.id, on = v.id })
				used = true
			elseif h.open[a] and type(h.open[a]) == "string" then
				f.other, v.other = nil, nil
				used = self:start(f, h.open[a])
				setState(v, S.Stagger, used and f.wind + 0.08 or 0.3)
			end
		end
	elseif f.st == S.Revive then
		if a == "dodge" and f.sta > 0 then
			f.other = nil
			self:beginDodge(f)
			used = true
		end
	elseif f.st == S.Recoil then
		-- the light was blocked: the next blow of the chain follows all the same
		if f.move and f.t >= C.RecoilChain and f.move.nxt and f.move.nxt[a] then used = self:use(f, f.move.nxt[a]) end
	elseif f.st == S.Feint and f.t > 0.12 then
		if a == "gb" then self:beginGrab(f) used = true
		elseif a == "dodge" and f.sta > 0 then self:beginDodge(f) used = true end
	end
	if used then
		local chain = a == "light" and f.bufArg == "followHeavy" and f.move and f.move.id == h.open.light
		f.buf, f.bufArg = chain and "heavy" or nil, nil
		if chain then f.bufT = C.BufferTime end
	end
end

---------------------------------------------------------------- hits
function Sim:gainWrath(f, n)
	if f.wrathT > 0 then return end
	-- the more enemies are on you, the faster it fills
	if #self.order > 2 then
		local on = 0
		for _, o in self:enemies(f) do
			if o.target == f.id and self:dist(f, o) < 16 then on = on + 1 end
		end
		n = n * (1 + W.PerEnemy * max(0, on - 1))
	end
	f.wrath = min(W.Max, f.wrath + n)
end

function Sim:hurt(v, n, by, kind)
	if v.dead or v.safeT > 0 then return 0 end
	v.hurtT = 0
	if by then v.blame[by.id] = self.time end
	if v.wrathT > 0 then n = n * W.Taken end
	if v.shield > 0 then
		local s = min(v.shield, n)
		v.shield, n = v.shield - s, n - s
	end
	if v.keep then n = min(n, max(0, v.hp - 1)) end -- in the training arena nobody falls
	v.hp = v.hp - n
	self:gainWrath(v, n * W.PerDamage)
	if v.hp <= 0 then
		v.hp, v.dead = 0, true
		v.dots, v.stance, v.shield = {}, nil, 0
		self:release(v)
		setState(v, S.Dead)
		self:emit("death", { id = v.id, by = by and by.id, kind = kind })
		if by and kind == "heavy" and not by.dead then
			by.exec = { target = v.id, till = self.time + C.ExecuteWindow }
			self:emit("canExecute", { id = by.id, on = v.id })
		end
	end
	return n
end

function Sim:stagger(v, time, down)
	self:release(v)
	v.stance = nil
	setState(v, down and S.Down or S.Stagger, time)
end

function Sim:resolve(f, v)
	local m = f.move
	if v.dead or v.safeT > 0 or v.st == S.Executed or v.st == S.Execute or v.st == S.Wrath then return end
	local directional = m.k == "light" or m.k == "heavy"
	local ub = self:unblockable(f)
	local need = self:need(v, f)

	-- 1. evasion and deflects
	-- weak bots and the training partner swing slowly, so an early dodge still beats them
	local early = max(0, (f.slow or 1) - 1) * 0.9
	if v.st == S.Dodge or (early > 0 and v.st == S.Idle and v.dodgedT <= C.DodgeITo + early) then
		local inI = v.dodgedT >= C.DodgeIFrom - (v.lag or 0) and v.dodgedT <= C.DodgeITo + early
		-- where the dodge went: 1 forward, 2 left, 3 right, 0 back
		local side = v.dside > C.SideStep and 3 or v.dside < -C.SideStep and 2 or v.dahead > 0 and 1 or 0
		-- deflect: into the blow, on the side it comes from. What cannot be blocked cannot be deflected.
		if directional and not ub and v.hero.deflect and v.st == S.Dodge and v.t >= C.DeflectFrom and v.t <= C.DeflectTo + (v.ease or 0) then
			if side == need then
				v.deflectT, v.dupe = 0.45, f.id
				self:reel(f, v, "light")
				self:emit("deflect", { id = v.id, by = f.id, dir = f.dir })
				return "deflect"
			end
		end
		-- and only a step to the side gets out of its way
		if inI and not m.ud and (side >= 2 or not ub) then
			self:emit("miss", { id = f.id, on = v.id })
			return "miss"
		end
	elseif v.evadeT > 0 and directional and not m.ud then
		v.evadeT = 0
		self:emit("miss", { id = f.id, on = v.id })
		return "miss"
	end
	if v.st == S.Thrown or (v.st == S.Down and v.t > 0.5) then return "miss" end

	-- 2. parry
	if directional and v.parry == f.id and v.parryT > 0 then
		v.parry = nil
		v.ripT = 0.75
		v.sta = min(v.maxSta, v.sta + ST.ParryGain)
		self:gainWrath(v, W.PerParry)
		spend(f, ST.ParriedLoss)
		-- a parried light gives a heavy for free, a parried heavy gives a light
		self:reel(f, v, m.k == "light" and "heavy" or "light")
		knock(self, f, v, KN.Parried)
		self:emit("parry", { id = v.id, by = f.id, dir = f.dir, heavy = m.k == "heavy" })
		return "parry"
	end

	-- 3. superior block: some attacks catch a blow from their own side
	if directional and not ub and v.st == S.Attack and v.move.sup and not v.done and v.dir == need and v.t > 0.1 then
		self:reel(f, v, "light")
		self:emit("superior", { id = v.id, by = f.id, dir = f.dir })
		return "superior"
	end

	-- 4. guard
	if directional and not ub then
		local full = v.stance and v.stance.full
		local canGuard = (v.st == S.Idle or v.st == S.Feint or (v.st == S.Recoil and v.t > 0.2)) and not (v.stance and v.stance.noblock)
		if canGuard and not v.running and (full and v.stanceT >= C.GuardSwitch or not full and (v.guard == need and v.guardT >= C.GuardSwitch)) then
			spend(v, ST.Blocked)
			self:gainWrath(v, W.PerBlock)
			if m.k == "heavy" then self:hurt(v, m.d * C.ChipHeavy, f, "chip") end
			self:emit("block", { id = v.id, by = f.id, dir = f.dir, heavy = m.k == "heavy" })
			if m.k == "light" then
				setState(f, S.Recoil, C.RecoilLight)
				f.move, f.done = m, true -- a guard stops the blow, not the chain
				knock(self, f, v, KN.Recoil)
			end
			knock(self, v, f, m.k == "heavy" and KN.BlockHeavy or KN.Block)
			if full and v.winded and not v.dead then self:stagger(v, 0.8) end
			return "block"
		end
	end

	-- 5. clean hit
	local dmg = m.d
	if m.spend and f.stacks > 0 then
		dmg = dmg + (m.per or 2) * f.stacks
		if m.healper then f.hp = min(f.maxHp, f.hp + m.healper * f.stacks) end
	end
	if f.wrathT > 0 then dmg = dmg * W.Damage end
	if f.boldT > 0 then dmg = dmg * C.Bold end
	if f.weakT > 0 then dmg = dmg * C.Weak end
	dmg = dmg * (f.might or 1)
	-- a crowd may not juggle one fighter: blows on somebody another one has already staggered do less
	if #self.order > 2 then
		local reeling = v.st == S.Stagger or v.st == S.Down or v.st == S.Held or v.st == S.Thrown
		v.pile = reeling and v.pileBy ~= f.id and v.pile + 1 or reeling and v.pile or 0
		v.pileBy = f.id
		dmg = dmg * (v.pile == 0 and 1 or v.pile == 1 and C.PileSecond or C.PileMore)
	end
	local armored = self:armored(v)
	if armored then dmg = dmg * C.ArmorTaken end
	if v.hero.passiveArmor and m.k == "light" and v.armorCd <= 0 and v.st ~= S.Stagger then
		armored = true
		v.armorCd = 6
	end
	local real = dmg > 0 and self:hurt(v, dmg, f, m.k == "light" and "light" or "heavy") or 0
	if m.gain and f.hero.stack then f.stacks = min(f.hero.stack.max, f.stacks + m.gain) end
	if m.heal then f.hp = min(f.maxHp, f.hp + real * m.heal) end
	self:emit("hit", { id = v.id, by = f.id, dir = f.dir, kind = m.k, dmg = math.floor(real + 0.5), armored = armored or nil, move = m.index })
	if v.dead then return "kill" end
	if m.bleed then v.dots[#v.dots + 1] = { left = m.bleed, rate = m.bleed / 4, by = f.id, kind = "bleed" } end
	if m.burn then v.dots[#v.dots + 1] = { left = m.burn, rate = m.burn / 3, by = f.id, kind = "burn" } end
	if m.sap then spend(v, m.sap) end
	if m.slow then v.slowT = m.slow end
	if not armored or m.down then
		if m.push then self:shove(v, f, m.push) else knock(self, v, f, m.k == "light" and KN.Light or KN.Heavy) end
		if m.pull then self:shove(v, f, -min(m.pull, max(0, self:dist(f, v) - 5)), 0.35) end
		local stun = m.stun or (m.k == "light" and C.StaggerLight or C.StaggerHeavy)
		self:stagger(v, m.down and max(stun, 1.05) or stun, m.down)
	end
	return "hit"
end

function Sim:strike(f)
	local m = f.move
	f.done = true
	if m.use then
		f.stacks = f.stacks - m.use
		f.stackT = 0
	end
	self:emit("swing", { id = f.id, move = m.index, dir = f.dir })
	local hitAny = false
	local arc = m.aoe and 180 or m.arc
	local list = self:enemies(f)
	table.sort(list, function(a, b)
		if (a.id == f.target) ~= (b.id == f.target) then return a.id == f.target end
		return self:dist(f, a) < self:dist(f, b)
	end)
	for _, v in list do
		if self:dist(f, v) <= m.range + C.BodyRadius * 0.5 and abs(wrap(bearing(f, v) - f.yaw)) <= math.rad(arc) and self:sees(f, v) then
			local r = self:resolve(f, v)
			if r and r ~= "miss" then hitAny = true end
			if f.st ~= S.Attack then break end
			if not m.aoe then break end
		end
	end
	if f.st == S.Attack then
		-- soldiers in the way of the blade
		if self.onStrike and self.onStrike(f, m, arc) then hitAny = true end
		if m.spend and hitAny then f.stacks = 0 end
		f.landed = hitAny
	end
	if not hitAny then self:emit("whiff", { id = f.id }) end
end

---------------------------------------------------------------- stepping
function Sim:bounds(f)
	if f.dead and f.fell then return end
	local thrown = f.vT > 0 and not f.soft and not f.dead
	local x, z, hit = self.field:hold(f.x, f.z, C.BodyRadius, thrown)
	if hit == "fall" then
		local by = f.pusher and self.f[f.pusher]
		if by then f.blame[by.id] = self.time end
		f.hp, f.dead = 0, true
		self:release(f)
		setState(f, S.Dead)
		f.fell = true
		self:emit("death", { id = f.id, by = by and by.id, kind = "fall" })
		return
	end
	f.x, f.z = x, z
	if hit and thrown and (f.st == S.Thrown or f.st == S.Stagger) then
		f.vT = 0
		setState(f, S.Stagger, C.WallStun)
		self:emit("wall", { id = f.id })
	end
end

function Sim:locomote(f, dt)
	local h = f.hero
	local speed = h.speed * (f.slowT > 0 and 0.6 or 1) * (f.winded and 0.8 or 1) * (f.hasteT > 0 and V.Haste or 1)
	local vx, vz = 0, 0
	f.running = false
	if f.st == S.Idle then
		local fwd = -(f.mx * sin(f.yaw) + f.mz * cos(f.yaw))
		local base = fwd > 0.5 and V.Forward or fwd < -0.5 and V.Back or V.Strafe
		if f.sprint and not f.stance and not f.winded then
			base = V.Sprint
			f.running = true
		end
		if f.stance then base = base * (f.stance.speed or 1) end
		vx, vz = f.mx * base * speed, f.mz * base * speed
	elseif f.st == S.Dodge then
		local k = max(0, 1 - f.t / (C.DodgeTime * 0.8))
		vx, vz = f.dx * V.Dodge * k * h.speed, f.dz * V.Dodge * k * h.speed
	elseif f.st == S.Attack and not f.done and f.t > f.wind * 0.35 then
		local o = f.target and self.f[f.target]
		local d = o and self:dist(f, o) or 99
		local sp = f.move.lunge / (f.wind * 0.65)
		if d > 5 then vx, vz = -sin(f.yaw) * sp, -cos(f.yaw) * sp end
	elseif f.st == S.Grab and not f.done then
		local o = f.target and self.f[f.target]
		if o and self:dist(f, o) > 4 then vx, vz = -sin(f.yaw) * 11, -cos(f.yaw) * 11 end
	end
	-- feet push off, brake and build up a sprint; other actions lose the walking speed in a step
	local gain = f.st ~= S.Idle and 14 or f.running and V.Build or vx * vx + vz * vz > f.wx * f.wx + f.wz * f.wz and V.Accel or V.Brake
	local k = 1 - exp(-gain * dt)
	if f.st == S.Idle then
		f.wx, f.wz = f.wx + (vx - f.wx) * k, f.wz + (vz - f.wz) * k
		vx, vz = f.wx, f.wz
	else
		f.wx, f.wz = f.wx * (1 - k), f.wz * (1 - k)
		vx, vz = vx + f.wx, vz + f.wz
	end
	if f.vT > 0 then
		local fade = 2 * f.vT / f.vLen
		vx, vz = vx * 0.2 + f.vx * fade, vz * 0.2 + f.vz * fade
		f.vT = f.vT - dt
	end
	f.x, f.z = f.x + vx * dt, f.z + vz * dt

	-- facing
	local want, rate
	local o = f.target and self.f[f.target]
	if o and (o.dead and o.st ~= S.Executed) then
		if f.exec == nil then f.target, o = nil, nil end
	end
	if f.running and f.mx * f.mx + f.mz * f.mz > 0.1 then
		want, rate = atan2(-f.mx, -f.mz), 11
	elseif o and (f.st == S.Idle or f.st == S.Dodge or f.st == S.Feint or f.st == S.Grab or (f.st == S.Attack and not f.done and f.wind - f.t > 0.12 and not ((f.slow or 1) > 1 and o.dodgedT < f.t))) then
		want, rate = bearing(f, o), 13
	elseif not o and f.st == S.Idle and f.mx * f.mx + f.mz * f.mz > 0.1 then
		want, rate = atan2(-f.mx, -f.mz), 9
	end
	if want then
		local d = wrap(want - f.yaw)
		local stepv = rate * dt
		f.yaw = wrap(f.yaw + max(-stepv, min(stepv, d)))
	end
end

function Sim:stepFighter(f, dt)
	f.t = f.t + dt
	f.guardT = f.guardT + dt
	-- the next blow of a chain may be asked for at any moment of the blow before it; it waits for its turn
	local m = (f.st == S.Attack or f.st == S.Recoil) and f.move
	if not (m and m.nxt and f.buf and m.nxt[f.buf] and not (m.soft and m.soft[f.buf])) then f.bufT = f.bufT - dt end
	if f.bufT <= 0 then f.buf = nil end
	f.ripT = max(0, f.ripT - dt)
	f.dodgedT = f.dodgedT + dt
	f.slowT = max(0, f.slowT - dt)
	f.armorCd = max(0, f.armorCd - dt)
	f.deflectT = max(0, f.deflectT - dt)
	f.evadeT = max(0, f.evadeT - dt)
	f.hurtT = f.hurtT + dt
	f.hasteT, f.weakT = max(0, f.hasteT - dt), max(0, f.weakT - dt)
	f.boldT, f.safeT = max(0, f.boldT - dt), max(0, f.safeT - dt)
	if f.shieldT > 0 then
		f.shieldT = f.shieldT - dt
		if f.shieldT <= 0 and f.wrathT <= 0 then f.shield = 0 end
	end
	if f.mendT > 0 and not f.dead then
		f.mendT = f.mendT - dt
		f.hp = min(f.maxHp, f.hp + f.mendRate * dt)
	end
	if self.sight and f.target then
		local o = self.f[f.target]
		if o and self:dist(f, o) > self.sight * 1.2 then f.target, f.loose = nil, nil end
	end
	if f.parry then
		f.parryT = f.parryT - dt
		if f.parryT <= 0 then f.parry = nil end
	end
	if f.wrathT > 0 then
		f.wrathT = max(0, f.wrathT - dt)
		if f.wrathT == 0 and f.shieldT <= 0 then f.shield = 0 end
	end
	if f.exec and self.time > f.exec.till then f.exec = nil end
	if f.dead then
		self:locomote(f, dt)
		self:bounds(f)
		return
	end

	-- stamina, stacks and damage over time
	f.regenLock = f.regenLock - dt
	local s = f.stance
	if s and s.drain then
		f.sta = max(0, f.sta - s.drain * dt)
		if f.sta <= 0 then f.stance, f.winded = nil, true end
	elseif f.regenLock <= 0 and not f.running then
		f.sta = min(f.maxSta, f.sta + (ST.Regen + (s and s.regen or 0)) * dt)
	elseif f.running then
		f.sta = max(1, f.sta - 4 * dt)
	end
	if f.winded and f.sta >= f.maxSta * ST.WindedUntil then f.winded = false end
	if s then
		f.stanceT = f.stanceT + dt
		if s.time and f.stanceT > s.time and f.st == S.Idle then f.stance = nil end
	end
	local sk = f.hero.stack
	if sk and sk.regen and f.stacks < sk.max then
		f.stackT = f.stackT + dt
		if f.stackT >= sk.regen then
			f.stacks, f.stackT = f.stacks + 1, 0
			self:emit("reload", { id = f.id })
		end
	end
	for i = #f.dots, 1, -1 do
		local d = f.dots[i]
		local n = min(d.left, d.rate * dt)
		d.left = d.left - n
		if d.left <= 0.001 then table.remove(f.dots, i) end
		if f.hp - n > 0 or d.kind == "bleed" or d.kind == "burn" then
			self:hurt(f, n, self.f[d.by], d.kind)
			if f.dead then return end
		end
	end

	-- state progress
	if f.st == S.Attack then
		if not f.done and f.t >= f.wind then self:strike(f) end
		if f.st == S.Attack and f.t >= f.len then
			local enter = f.move.enter
			setState(f, S.Idle)
			if enter and f.sta > 5 then self:enterStance(f, enter) end
		end
	elseif f.st == S.Grab then
		if not f.done and f.t >= C.GrabTime then
			f.done = true
			local v = f.target and self.f[f.target]
			local ok = v and not v.dead and self:dist(f, v) <= C.GrabRange and self:sees(f, v) and abs(wrap(bearing(f, v) - f.yaw)) < 0.9
			if ok and v.st == S.Grab and not v.done then
				setState(f, S.Recoil, 0.4)
				setState(v, S.Recoil, 0.4)
				self:emit("break", { id = v.id, by = f.id })
			elseif ok and (v.st == S.Idle or v.st == S.Recoil or v.st == S.Parried or v.st == S.Feint or (v.st == S.Dodge and v.t > C.DodgeITo)
				or (v.st == S.Attack and v.done)) then
				local early = v.buf == "gb" or v.buf == "bash"
				self:hold(f, v)
				if early then self:shake(v) end
			elseif ok and v.st == S.Attack and not v.done then
				setState(f, S.Recoil, 0.35) -- an attack in progress shrugs the grab off
			end
		elseif f.t >= f.len then
			setState(f, S.Idle)
		end
	elseif f.st == S.Holding or f.st == S.Held then
		if f.t >= f.len or not f.other then
			self:release(f)
			setState(f, S.Idle)
		end
	elseif f.st == S.Execute then
		if f.t >= f.len then
			local v = f.other and self.f[f.other]
			if v then
				setState(v, S.Dead)
				v.other = nil
				v.executed = true
			end
			f.other = nil
			f.hp = min(f.maxHp, f.hp + C.ExecuteHeal)
			setState(f, S.Idle)
			self:emit("executed", { id = f.id })
		end
	elseif f.st == S.Revive then
		local v = f.other and self.f[f.other]
		if not (v and v.dead and v.st == S.Dead) or f.t > 0.3 and f.mx * f.mx + f.mz * f.mz > 0.36 then
			f.other = nil
			setState(f, S.Idle)
		elseif f.t >= f.len then
			f.other = nil
			setState(f, S.Idle)
			self:raise(v, f)
		end
	elseif f.st ~= S.Idle and f.st ~= S.Executed and f.t >= f.len then
		setState(f, S.Idle)
	end

	if f.brace and f.st == S.Idle and not f.stance and not f.buf then
		if f.winded then f.brace = false
		elseif f.sta >= C.BraceSta then
			local own = f.hero.stances[f.hero.full]
			self:enterStance(f, own.id)
			if own.time then f.brace = false end -- a short stance ends by itself; it takes a new pull to repeat it
		end
	end
	self:act(f)
	self:locomote(f, dt)
	self:bounds(f)
end

function Sim:step(dt)
	self.time = self.time + dt
	if self.frozen then return end
	for _, id in self.order do
		local f = self.f[id]
		if f then self:stepFighter(f, dt) end
	end
	-- keep bodies apart
	for i = 1, #self.order do
		local a = self.f[self.order[i]]
		for j = i + 1, #self.order do
			local b = self.f[self.order[j]]
			if not a.dead and not b.dead then
				local dx, dz = b.x - a.x, b.z - a.z
				local d = sqrt(dx * dx + dz * dz)
				local need = C.Spacing
				if d < need then
					if d < 0.01 then dx, dz, d = 1, 0, 1 end
					local p = (need - d) / 2
					a.x, a.z = a.x - dx / d * p, a.z - dz / d * p
					b.x, b.z = b.x + dx / d * p, b.z + dz / d * p
				end
			end
		end
	end
end

return Sim
