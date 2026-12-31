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
-- sim.reach(f), if there is one: the number of a thing this fighter can lay hands on, and the time it takes.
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
	f.st, f.t, f.len, f.wind, f.free = st, 0, len or 0, 0, 0
	f.seq = (f.seq + 1) % 256
	if st ~= S.Attack then f.move = nil end
	if st ~= S.Idle and st ~= S.Feint and st ~= S.Block then f.parry, f.ward = nil, 0 end
	if st == S.Idle then f.reels = 0 end
	-- a swing without a lock only borrows its target
	if st == S.Idle and f.loose then f.loose, f.target = nil, nil end
end
Sim.setState = setState

-- shaken by a blow. wind holds the moment from which a dodge is possible; own blows follow when it is over
local function shaken(f, st, len, dodge)
	setState(f, st, len)
	f.wind = dodge or len
	f.free = Config.guardBack(st, len, f.wind)
end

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
	f.edgeT, f.stoutT, f.load, f.thing = 0, 0, nil, nil
	f.wind, f.free, f.holds, f.ward, f.reels, f.calmT, f.slid = 0, 0, nil, 0, 0, 0, false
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

-- how many enemies are on this fighter: they face him and stand near
function Sim:tags(f)
	local n = 0
	for _, id in self.order do
		local o = self.f[id]
		if o.team ~= f.team and not o.dead and o.target == f.id and self:dist(f, o) < W.Reach then n = n + 1 end
	end
	return n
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
	if f.st ~= S.Attack or m == nil or f.t > f.wind + 0.1 then return false end
	return f.wrathT > 0 or m.ha ~= nil and f.t / f.wind >= m.ha
end

-- seconds until this fighter's weapon can cover a side again: 0 means now, nil that he cannot from here
function Sim:ready(f)
	if f.running or f.stance and f.stance.noblock then return nil end
	local st = f.st
	if st == S.Idle or st == S.Feint then return 0 end
	if st == S.Block or st == S.Stagger then return max(0, f.free - f.t) end
	if st == S.Recoil or st == S.Attack and f.done then return max(0, f.len - C.GuardBack - f.t) end
	return nil
end
-- is this side of v covered right now?
function Sim:covers(v, side)
	-- while the arm still rings from a blow the weapon stays where it caught it
	if v.st == S.Block and v.t < v.free then return v.holds == 0 or v.holds == side end
	if self:ready(v) ~= 0 then return false end
	if v.stance and v.stance.full then return v.stanceT >= C.GuardSwitch end
	return v.guard == side and v.guardT >= C.GuardSwitch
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
	-- The arm is already on its way to the blow: pressing again changes nothing.
	if action == "heavy" and f.parry then return end
	if action == "heavy" and self:tryParry(f) then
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
		if f.st == S.Attack and not f.done and f.fresh and f.t <= C.ZoneMerge + (f.ease or 0) and not m.zone and not f.winded then
			f.sta = min(f.maxSta, f.sta + Config.price(m))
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
	setState(o, S.Recoil, C.ShakenBy)
	setState(f, S.Recoil, C.Shaken)
	self:shove(o, f, KN.Recoil, KN.Time, true)
	self:shove(f, o, KN.Recoil, KN.Time, true)
end

-- is v in the way of the blow o has begun?
function Sim:aims(o, v)
	if o.target == v.id then return true end
	local m = o.move
	return m ~= nil and Config.wide(m, o.dir) and self:dist(o, v) <= m.range + 1.5 and (m.aoe or abs(wrap(bearing(o, v) - o.yaw)) <= math.rad(m.arc))
end
function Sim:tryParry(f)
	if f.stance and not f.stance.full then return false end
	-- also asked for while still shaken, as long as the guard is back when the blow arrives
	local ready = self:ready(f)
	if not ready then return false end
	local best, soonest = nil, math.huge
	for _, o in self:enemies(f) do
		local m = o.move
		local left = self:impactIn(o)
		if left and left < soonest and left >= ready and Config.canParry(m, left, f.ease, o.winded) and self:aims(o, f)
			and f.guard == self:need(f, o) and self:sees(f, o) then
			best, soonest = o.id, left
		end
	end
	if not best then return false end
	f.parry, f.parryT = best, soonest + 0.05
	return true
end

---------------------------------------------------------------- actions
local function spend(f, n, pause)
	f.sta = max(0, f.sta - n)
	f.regenLock = max(f.regenLock, pause or ST.RegenDelay)
	if f.sta <= 0 then f.winded = true end
end
-- knocked to the ground without breath: he lies there for a while, and gets up with all of it back
local function floor(f)
	setState(f, S.Down, C.KnockTime)
	f.free = Config.lies(C.KnockTime)
	f.stance, f.sta, f.winded = nil, f.maxSta, false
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
	local tired = f.winded
	spend(f, Config.price(m))
	f.fresh = f.st == S.Idle -- not part of a chain
	f.slid = f.st == S.Dodge -- the step before it still counts
	-- whoever was pushed away by the blow before is followed
	f.leap = m.lunge + (f.st == S.Attack and f.landed and f.move and f.move.push or 0)
	setState(f, S.Attack)
	f.move = m
	f.dir = m.dir or f.guard
	-- from above some blows are slower and stronger than from the side, or the other way round
	local top = f.dir == 1 and m.top
	f.worth = top and top.d or m.d
	f.wind = (top and top.t or m.t) * (tired and ST.WindedSlow or 1) * (f.slow or 1)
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
	if v and v.st == S.Parried and v.reelBy == f.id and (v.reel == "heavy" or m.d <= C.PunishLight or f.buf == "light") then
		v.len = max(v.len, v.t + f.wind + 0.06)
	end
	self:emit("start", { id = f.id, move = m.index, dir = f.dir, ub = self:unblockable(f) or nil })
	return true
end
-- an attack that failed badly. free = "heavy": every answer lands, "light": only the quick ones.
-- Whoever has no breath left goes to the ground
function Sim:reel(f, by, free)
	if f.winded then
		floor(f)
		return true
	end
	setState(f, S.Parried, free == "heavy" and C.ParriedLight or C.ParriedHeavy)
	f.reel, f.reelBy = free, by.id
	return false
end

function Sim:use(f, ref)
	if ref == nil then return false end
	if type(ref) == "table" then
		if ref.stance then
			if f.sta <= 5 or f.winded then return false end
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
	local fast = f.st == S.Feint
	spend(f, ST.Grab)
	f.stance = nil
	setState(f, S.Grab)
	f.wind = fast and C.GrabFast or C.GrabTime
	f.len, f.done = f.wind + C.GrabMiss, false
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
	f.regenLock = max(f.regenLock, ST.DodgePause)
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
-- far out of reach at once, and for a long moment without a guard
function Sim:beginRoll(f)
	local mx, mz = f.dodgeX or f.mx, f.dodgeZ or f.mz
	f.dodgeX, f.dodgeZ = nil, nil
	if mx * mx + mz * mz < 0.05 then mx, mz = sin(f.yaw), cos(f.yaw) end
	local l = sqrt(mx * mx + mz * mz)
	f.dx, f.dz = mx / l, mz / l
	f.dahead = -(f.dx * sin(f.yaw) + f.dz * cos(f.yaw))
	f.dside = f.dx * cos(f.yaw) - f.dz * sin(f.yaw)
	-- away from an enemy it goes over the own shoulder; anywhere else the body turns that way first
	if f.dahead > -0.5 then f.yaw, f.dahead, f.dside = atan2(-f.dx, -f.dz), 1, 0 end
	spend(f, ST.Roll)
	f.stance = nil
	setState(f, S.Roll, C.RollTime)
	self:emit("roll", { id = f.id, back = f.dahead < 0 or nil })
end

-- Revenge: for a moment every side is parried, and who strikes into it is thrown to the ground
function Sim:beginWrath(f)
	f.wrath, f.wrathT, f.shield = 0, W.Time, max(f.shield, W.Shield)
	f.sta, f.winded = f.maxSta, false
	f.stance = nil
	setState(f, S.Wrath, W.CastTime)
	self:emit("wrath", { id = f.id })
end
-- from standing, out of an own blow that is over, or while still shaken
function Sim:canWrath(f)
	local st = f.st
	return f.wrath >= W.Max and f.wrathT <= 0 and (st == S.Idle or st == S.Feint or st == S.Block or st == S.Stagger or st == S.Recoil
		or st == S.Parried or st == S.Dodge or st == S.Attack and f.done)
end

-- f gets hold of v: v can throw the hand off for a moment, unless he was caught while off balance
function Sim:hold(f, v, caught)
	v.stance = nil
	local time = C.HoldTime + min(f.lag or 0, 0.15)
	setState(v, S.Held, time)
	setState(f, S.Holding, time)
	f.other, v.other = v.id, f.id
	v.vT, v.wx, v.wz, v.caught = 0, 0, 0, caught
	self:emit("held", { id = v.id, by = f.id, caught = caught })
end
-- the hand of a guardbreak arrives
function Sim:grasp(f)
	local v = f.target and self.f[f.target]
	if not (v and not v.dead and self:dist(f, v) <= C.GrabRange and self:sees(f, v) and abs(wrap(bearing(f, v) - f.yaw)) < 0.9) then return end
	local st = v.st
	if st == S.Grab and not v.done then
		-- both reached out at once
		setState(f, S.Recoil, C.Shaken)
		setState(v, S.Recoil, C.Shaken)
		self:emit("break", { id = v.id, by = f.id })
		return
	end
	if st == S.Dodge and v.dodgedT >= C.DodgeIFrom - (v.ease or 0) and v.dodgedT <= C.DodgeITo + (v.ease or 0) then return end
	local young = st == S.Attack and not v.done and v.wrathT <= 0
		and v.t <= (v.winded and C.GrabWinded or v.move.k == "heavy" and not v.move.zone and C.GrabHeavy or C.GrabLight)
	-- in the middle of something nobody can throw the hand off
	local caught = st == S.Dodge or st == S.Roll or st == S.Grab or st == S.Attack and (v.done or young)
	if caught or st == S.Idle or st == S.Feint or st == S.Recoil or st == S.Parried or st == S.Cast or st == S.Revive or st == S.Take then
		local early = not caught and (v.buf == "gb" or v.buf == "bash")
		self:hold(f, v, caught or nil)
		if early then self:shake(v) end
	elseif st == S.Attack or st == S.Stagger or st == S.Block or st == S.Wrath then
		setState(f, S.Recoil, C.GrabBounce)
		self:emit("bounce", { id = f.id, on = v.id })
	end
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
-- an enemy we face stands so near that the hand is meant for him
local function pressed(self, f)
	local o = f.target and self.f[f.target]
	return o ~= nil and not o.dead and self:dist(f, o) <= C.GrabRange
end
-- a grab means helping up when a friend lies here and no enemy stands in reach
function Sim:beginHelp(f)
	local v = self.revives and self:fallen(f)
	if not v or pressed(self, f) then return false end
	f.stance, f.other = nil, v.id
	f.yaw = bearing(f, v)
	setState(f, S.Revive, C.ReviveTime * (f.medic and 0.6 or 1))
	self:emit("help", { id = f.id, on = v.id })
	return true
end
-- or lifting what lies here, or laying down what he carries. self.reach(f) names it and how long that takes
function Sim:beginTake(f)
	if not self.reach or pressed(self, f) then return false end
	local n, time = self.reach(f)
	if not n then return false end
	f.stance, f.thing = nil, n
	setState(f, S.Take, time)
	self:emit("take", { id = f.id, n = n })
	return true
end
function Sim:raise(v, by)
	v.dead, v.executed, v.fell, v.exec = false, false, false, nil
	v.hp = math.floor(v.maxHp * (by and by.medic and 0.75 or C.ReviveHealth))
	v.sta, v.winded, v.safeT = v.maxSta, false, 1.2
	v.vT, v.wx, v.wz = 0, 0, 0
	table.clear(v.blame)
	setState(v, S.Down, C.RiseTime)
	v.t, v.free = C.RiseFrom, 0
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

-- the stick points away from the enemy
local function backwards(f)
	local mx, mz = f.dodgeX or f.mx, f.dodgeZ or f.mz
	return mx * mx + mz * mz > 0.05 and mx * sin(f.yaw) + mz * cos(f.yaw) > 0.5
end

function Sim:act(f)
	local a = f.buf
	if not a then return end
	local h, used = f.hero, false
	-- whatever is pressed while the parry is on its way comes right after it; only a step or revenge breaks it off
	if f.parry and a ~= "dodge" and a ~= "wrath" then
		f.bufT = max(f.bufT, 0.05)
		return
	end
	-- the bash has a button of its own only from standing; anywhere else it means guardbreak
	if a == "bash" and (f.st ~= S.Idle or f.stance and not f.stance.plain) then a = "gb" end
	-- without breath only plain blows, a guardbreak and a step are left
	if f.winded and (a == "zone" or a == "bash" or a == "special" or a == "feint" and f.st == S.Attack) then
		f.buf = nil
		self:emit("tired", { id = f.id })
		return
	end
	if a == "wrath" then
		if self:canWrath(f) then
			self:beginWrath(f)
			used = true
		end
	elseif f.st == S.Idle then
		if (a == "light" or a == "heavy") and self:tryExecute(f) then
			used = true
		elseif a == "dodge" then
			-- with no enemy to face the same button rolls
			if not f.target and (f.ease or 0) > 0 and not f.winded and f.mx * f.mx + f.mz * f.mz > 0.05 and not self:close(f, 14) then self:beginRoll(f)
			else self:beginDodge(f) end
			used = true
		elseif a == "feint" then
			f.stance, f.brace, used = nil, false, true
		elseif a == "zone" then
			used = self:use(f, h.zone)
		elseif f.stance and f.stance.open[a] ~= nil then
			used = self:use(f, f.stance.open[a])
		elseif a == "gb" or a == "bash" then
			used = true
			-- a friend first, then things; and full hands grab nobody by accident
			if self:beginHelp(f) or self:beginTake(f) or f.load and not pressed(self, f) then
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
			-- a person's presses reach us a tick or two apart from how they were made
			local lock = C.FeintLock - ((f.ease or 0) > 0 and 2 * Config.Tick or 0)
			if a == "feint" and m.feint and left > lock then
				spend(f, ST.Feint)
				self:emit("feint", { id = f.id })
				setState(f, S.Feint, C.FeintTime)
				used = true
			elseif m.soft and m.soft[a] and left > lock and not f.winded then
				used = self:use(f, m.soft[a])
				if used then self:emit("morph", { id = f.id }) end
			end
		elseif f.exec and (a == "light" or a == "heavy") then
			if f.t >= f.wind + 0.25 then used = self:tryExecute(f) end
		elseif m.nxt and m.nxt[a] then
			-- a bash that met nobody has to be recovered from first
			if not f.winded and f.t >= f.wind + (Config.directional(m) and C.ChainFrom or f.landed and C.ChainBash or C.ChainMiss) then used = self:use(f, m.nxt[a]) end
		elseif a == "dodge" and f.t >= f.wind + (m.k == "light" and C.OutLight or C.OutHeavy) then
			self:beginDodge(f)
			used = true
		end
	elseif f.st == S.Block or f.st == S.Stagger then
		-- shaken: the feet are free before the arms
		if a == "dodge" and f.t >= f.wind then
			self:beginDodge(f)
			used = true
		end
	elseif f.st == S.Dodge then
		if a == "dodge" then
			if f.t <= C.RollPress and f.dahead < -0.5 and backwards(f) and not f.winded then
				self:beginRoll(f)
				used = true
			end
		elseif f.deflectT > 0 and h.deflect and (a == "light" or a == "heavy" or a == "gb") then
			if h.deflect == "grab" then used = self:seize(f) else used = self:start(f, h.deflect) end
		elseif a == "gb" and f.t >= C.DodgeAttackFrom and f.dahead > 0.7 and not f.winded then
			used = self:use(f, h.bash)
		elseif f.t >= C.DodgeAttackFrom and h.dodge and h.dodge[a] and not f.winded then
			used = self:use(f, h.dodge[a])
		elseif a == "gb" and f.t >= C.DodgeAttackFrom then
			self:beginGrab(f)
			used = true
		end
	elseif f.st == S.Grab then
		-- the hand closed on air: the feet are free a little before the guard is
		if f.done and f.t >= f.wind + C.GrabAgain then
			if a == "dodge" then self:beginDodge(f) used = true
			elseif a == "gb" then self:beginGrab(f) used = true end
		end
	elseif f.st == S.Holding then
		local v = f.other and self.f[f.other]
		if v and f.t < self:breakTime(v) then
			f.bufT = max(f.bufT, 0.05) -- the press waits until the other one had the chance to break free
		elseif v then
			if a == "gb" then
				self:throw(f, v)
				used = true
			elseif h.open[a] and type(h.open[a]) == "string" then
				f.other, v.other = nil, nil
				used = self:start(f, h.open[a])
				shaken(v, S.Stagger, used and f.wind + 0.08 or 0.3)
			end
		end
	elseif f.st == S.Revive or f.st == S.Take then
		if a == "dodge" then
			f.other = nil
			self:beginDodge(f)
			used = true
		end
	elseif f.st == S.Recoil then
		-- the light was blocked: the next blow of the chain follows all the same
		if f.move and not f.winded and f.t >= C.RecoilChain and f.move.nxt and f.move.nxt[a] then used = self:use(f, f.move.nxt[a]) end
	elseif f.st == S.Feint and f.t > 0.12 then
		if a == "gb" then self:beginGrab(f) used = true
		elseif a == "dodge" then self:beginDodge(f) used = true end
	end
	if used then
		local chain = a == "light" and f.bufArg == "followHeavy" and f.move and f.move.id == h.open.light
		f.buf, f.bufArg = chain and "heavy" or nil, nil
		if chain then f.bufT = C.BufferTime end
	end
end

-- an enemy within this distance
function Sim:close(f, reach)
	local _, d = self:nearestEnemy(f)
	return d < reach
end

-- thrown where the stick points; somebody without breath, or in the hands of a raging fighter, stays on the ground
function Sim:throw(f, v)
	local dx, dz = f.mx, f.mz
	if dx * dx + dz * dz < 0.05 then dx, dz = -sin(f.yaw), -cos(f.yaw) end
	local l = sqrt(dx * dx + dz * dz)
	f.other, v.other = nil, nil
	local flat = v.winded or f.wrathT > 0
	spend(f, ST.Throw)
	if flat then floor(v) else
		spend(v, ST.Thrown)
		setState(v, S.Thrown, C.ThrowTime + 0.2)
	end
	v.vx, v.vz, v.vT, v.vLen = dx / l * C.ThrowDistance / C.ThrowTime, dz / l * C.ThrowDistance / C.ThrowTime, C.ThrowTime, C.ThrowTime
	v.pusher, v.soft = f.id, false
	setState(f, S.Recoil, 0.45)
	self:emit("throw", { id = f.id, on = v.id, flat = flat or nil })
end

---------------------------------------------------------------- hits
-- by: whose blow came at f; n: its damage; k: how much of that counts, by what became of the blow
function Sim:gainWrath(f, by, n, k)
	if f.wrathT > 0 or #self.order < 3 or not f.target or f.dead then return end
	local on = self:tags(f)
	if on < 2 or on <= self:tags(by) then return end
	f.wrath = min(W.Max, f.wrath + n * k * (1 + W.PerEnemy * (on - 2)))
end

function Sim:hurt(v, n, by, kind)
	if v.dead or v.safeT > 0 then return 0 end
	v.hurtT = 0
	if v.tough then n = n * v.tough end
	if by then v.blame[by.id] = self.time end
	if v.shield > 0 then
		local s = min(v.shield, n)
		v.shield, n = v.shield - s, n - s
	end
	if v.keep then n = min(n, max(0, v.hp - 1)) end -- in the training arena nobody falls
	v.hp = v.hp - n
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

-- time: seconds until he may strike again; dodge: until he may dodge, the same if left out
function Sim:stagger(v, time, down, dodge)
	self:release(v)
	v.stance = nil
	local n = (v.st == S.Stagger or v.st == S.Down) and v.reels or 0
	shaken(v, down and S.Down or S.Stagger, time, dodge)
	if down then v.free = Config.lies(time) end
	v.reels = n + 1
end

function Sim:resolve(f, v)
	local m = f.move
	if v.dead or v.safeT > 0 or v.st == S.Executed or v.st == S.Execute then return end
	-- struck into the blaze of a revenge that is just beginning: parried from any side, and down he goes
	if v.st == S.Wrath and v.t >= W.GuardFrom then
		floor(f)
		knock(self, f, v, KN.Parried)
		self:emit("parry", { id = v.id, by = f.id, dir = f.dir, heavy = true, flat = true })
		return "parry"
	end
	local directional = Config.directional(m)
	local ub = self:unblockable(f)
	local need = self:need(v, f)

	-- 1. evasion and deflects
	-- weak bots and the training partner swing slowly, so an early dodge still beats them
	local early = max(0, (f.slow or 1) - 1) * 0.9
	if v.st == S.Dodge or v.st == S.Attack and v.slid or (early > 0 and v.st == S.Idle and v.dodgedT <= C.DodgeITo + early) then
		local inI = v.dodgedT >= C.DodgeIFrom - (v.ease or 0) - (v.lag or 0) and v.dodgedT <= C.DodgeITo + (v.ease or 0) + early
		-- where the dodge went: 1 forward, 2 left, 3 right, 0 back
		local side = v.dside > C.SideStep and 3 or v.dside < -C.SideStep and 2 or v.dahead > 0 and 1 or 0
		-- deflect: into the blow, on the side it comes from. What cannot be blocked cannot be deflected.
		if directional and not ub and v.hero.deflect and v.st == S.Dodge and v.t >= C.DeflectFrom - (v.ease or 0) and v.t <= C.DeflectTo + (v.ease or 0) then
			if side == need then
				v.deflectT, v.dupe = 0.45, f.id
				self:gainWrath(v, f, f.worth, W.Deflect)
				self:reel(f, v, "light")
				self:emit("deflect", { id = v.id, by = f.id, dir = f.dir })
				return "deflect"
			end
		end
		-- and only a step to the side gets out of its way
		if inI and not m.ud and (side >= 2 or not ub) then
			self:gainWrath(v, f, f.worth, W.Dodge)
			self:emit("miss", { id = f.id, on = v.id })
			return "miss"
		end
	elseif v.evadeT > 0 and directional and not m.ud then
		v.evadeT = 0
		self:emit("miss", { id = f.id, on = v.id })
		return "miss"
	end
	if v.st == S.Thrown or v.st == S.Down and v.t > v.free then return "miss" end

	-- 2. parry; the weapon stays up for a moment and turns away whatever else lands on it
	if directional and (v.parry == f.id and v.parryT > 0 or v.ward > 0) then
		v.ripT = 0.75
		self:gainWrath(v, f, f.worth, W.Parry)
		-- a parried light gives a heavy for free, a parried heavy gives a light
		local flat = self:reel(f, v, m.k == "light" and "heavy" or "light")
		knock(self, f, v, KN.Parried)
		setState(v, S.Idle)
		v.parry, v.ward = nil, C.ParryHold
		self:emit("parry", { id = v.id, by = f.id, dir = f.dir, heavy = m.k == "heavy", flat = flat or nil })
		return "parry"
	end

	-- 3. superior block: some attacks catch a blow from their own side
	if directional and not ub and v.st == S.Attack and v.move.sup and not v.done and v.dir == need and v.t > 0.1 then
		self:reel(f, v, "light")
		self:emit("superior", { id = v.id, by = f.id, dir = f.dir })
		return "superior"
	end

	-- 4. guard
	if directional and not ub and self:covers(v, need) then
		local full = v.stance and v.stance.full
		self:gainWrath(v, f, f.worth, W.Block)
		if m.k == "heavy" then self:hurt(v, f.worth * C.ChipHeavy, f, "chip") end
		self:emit("block", { id = v.id, by = f.id, dir = f.dir, heavy = m.k == "heavy" })
		-- a guard stops a light blow, not the chain; a raging fighter's lights go on as if nothing was there
		if m.k == "light" and f.wrathT <= 0 then
			setState(f, S.Recoil, C.RecoilLight)
			f.move, f.done = m, true
			knock(self, f, v, KN.Recoil)
		end
		knock(self, v, f, m.k == "heavy" and KN.BlockHeavy or KN.Block)
		if v.dead then return "kill" end
		if full and v.winded then
			self:stagger(v, 0.8)
		else
			local k = C.Block[m.tier or 1]
			local side = full and 0 or v.st == S.Block and v.t < v.free and v.holds or need
			shaken(v, S.Block, k[3], k[2])
			v.holds = side
		end
		return "block"
	end

	-- 5. clean hit
	local dmg = f.worth
	if m.spend and f.stacks > 0 then
		dmg = dmg + (m.per or 2) * f.stacks
		if m.healper then f.hp = min(f.maxHp, f.hp + m.healper * f.stacks) end
	end
	if f.wrathT > 0 then dmg = dmg * W.Damage end
	if f.boldT > 0 then dmg = dmg * C.Bold end
	if f.edgeT > 0 then dmg = dmg * C.Edge end
	if v.stoutT > 0 then dmg = dmg * C.Stout end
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
	self:gainWrath(v, f, f.worth, W.Hit)
	local real = dmg > 0 and self:hurt(v, dmg, f, m.k == "light" and "light" or "heavy") or 0
	if m.gain and f.hero.stack then f.stacks = min(f.hero.stack.max, f.stacks + m.gain) end
	if m.heal then f.hp = min(f.maxHp, f.hp + real * m.heal) end
	self:emit("hit", { id = v.id, by = f.id, dir = f.dir, kind = m.k, dmg = math.floor(real + 0.5), armored = armored or nil, move = m.index })
	if v.dead then return "kill" end
	if m.bleed then v.dots[#v.dots + 1] = { left = m.bleed, rate = m.bleed / 4, by = f.id, kind = "bleed" } end
	if m.burn then v.dots[#v.dots + 1] = { left = m.burn, rate = m.burn / 3, by = f.id, kind = "burn" } end
	if m.sap then spend(v, m.sap) end
	if m.slow then v.slowT = m.slow end
	-- shaken three times without a break he stands firm until he is free again; on the ground one blow is enough
	if v.st == S.Down then
		v.free = v.t
	elseif (not armored or m.down) and not ((v.st == S.Stagger or v.st == S.Wrath) and v.reels >= C.ReelMax) then
		if m.push then self:shove(v, f, m.push) else knock(self, v, f, m.k == "light" and KN.Light or KN.Heavy) end
		if m.pull then self:shove(v, f, -min(m.pull, max(0, self:dist(f, v) - 5)), 0.35) end
		if m.down then self:stagger(v, max(m.stun or 0, 1.05), true)
		elseif m.stun then self:stagger(v, max(m.stun, C.BashStun))
		else
			local k = C.Hit[m.tier or 1]
			self:stagger(v, k[3], false, k[2])
		end
	end
	return "hit"
end

-- a wide swing that a friend walked into: it hurts a little and shakes nobody
function Sim:graze(f, v)
	if v.dead or v.safeT > 0 or v.st == S.Dodge or v.st == S.Execute or v.st == S.Executed or v.st == S.Wrath or v.st == S.Down then return end
	local real = self:hurt(v, min(f.worth * (f.might or 1) * C.Friendly, max(0, v.hp - 1)), nil, "friend")
	if real > 0 then self:emit("graze", { id = v.id, by = f.id, dmg = math.floor(real + 0.5) }) end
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
	local wide = Config.wide(m, f.dir)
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
			if not wide then break end
		end
	end
	if m.aoe and f.st == S.Attack and #self.order > 2 then
		for _, id in self.order do
			local v = self.f[id]
			if v.team == f.team and v ~= f and self:dist(f, v) <= m.range and self:sees(f, v) then self:graze(f, v) end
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
		shaken(f, S.Stagger, C.WallStun)
		self:emit("wall", { id = f.id })
	end
end

function Sim:locomote(f, dt)
	local h = f.hero
	local speed = h.speed * (f.slowT > 0 and 0.6 or 1) * (f.winded and 0.8 or 1) * (f.hasteT > 0 and V.Haste or 1) * (f.load and C.Load or 1)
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
	elseif f.st == S.Roll and f.t < C.RollMove then
		local k = 1.5 * C.RollDistance / C.RollMove * (1 - (f.t / C.RollMove) ^ 2)
		vx, vz = f.dx * k, f.dz * k
	elseif f.st == S.Attack and not f.done and f.t > f.wind * 0.35 then
		local o = f.target and self.f[f.target]
		local d = o and self:dist(f, o) or 99
		local sp = (f.leap or f.move.lunge) / (f.wind * 0.65)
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
	elseif o and (f.st == S.Idle or f.st == S.Dodge or f.st == S.Feint or f.st == S.Block or f.st == S.Wrath or f.st == S.Grab or (f.st == S.Attack and not f.done and f.wind - f.t > 0.12 and not ((f.slow or 1) > 1 and o.dodgedT < f.t))) then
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
	f.edgeT, f.stoutT = max(0, f.edgeT - dt), max(0, f.stoutT - dt)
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
	f.ward = max(0, f.ward - dt)
	if f.wrathT > 0 then
		f.wrathT = max(0, f.wrathT - dt)
		if f.wrathT == 0 and f.shieldT <= 0 then f.shield = 0 end
	elseif f.wrath > 0 and #self.order > 2 then
		-- left alone for a while the anger cools
		f.calmT = self:tags(f) > 0 and 0 or f.calmT + dt
		if f.calmT > W.Quiet then f.wrath = max(0, f.wrath - W.Drain * dt) end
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
		f.sta = min(f.maxSta, f.sta + (f.winded and ST.WindedRegen or ST.Regen + (s and s.regen or 0)) * dt)
	end
	if f.winded and f.sta >= f.maxSta then f.winded = false end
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
		if not f.done and f.t >= f.wind then
			f.done = true
			self:grasp(f)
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
	elseif f.st == S.Take then
		-- a step away ends it
		if f.t > 0.3 and f.mx * f.mx + f.mz * f.mz > 0.36 then setState(f, S.Idle)
		elseif f.t >= f.len then
			setState(f, S.Idle)
			self:emit("took", { id = f.id, n = f.thing })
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

-- v flies into o: that stops him like a wall, and an enemy of the thrower is shaken as well
function Sim:crash(v, o)
	if v.vT <= 0 or v.soft or v.pusher == o.id or o.st == S.Dodge or o.st == S.Roll or o.st == S.Execute or o.st == S.Executed or o.st == S.Down then return end
	local by = v.pusher and self.f[v.pusher]
	v.vT = 0
	shaken(v, S.Stagger, C.WallStun)
	self:emit("wall", { id = v.id, on = o.id })
	if by and by.team ~= o.team and not self:armored(o) then
		self:stagger(o, 0.8)
		self:shove(o, v, 3, 0.25, true)
	end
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
				if d < need + 0.8 then
					if a.st == S.Thrown then self:crash(a, b) elseif b.st == S.Thrown then self:crash(b, a) end
				end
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
