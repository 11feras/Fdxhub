-- OATHSTEEL: what a body does by itself. Feet stay where they were put down, the weapon has weight, a blow
-- throws the trunk about, and a fighter without life falls the way the last blow sends them.
-- Poses are in the hero's own space (feet at zero, -Z ahead, unscaled); feet and falling bodies live in the world.
local V3, CF, A, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local clamp, pi, sqrt, exp, sin = math.clamp, math.pi, math.sqrt, math.exp, math.sin
local ZERO, UP = V3(), V3(0, 1, 0)
local FLAT = V3(1, 0, 1)

local Motion = {}

-- how much a weapon pulls at the arms that swing it
local MASS = { heavy2 = 0.34, pole = 0.26, sword2 = 0.24, shield = 0.2, offhand = 0.18, sword1 = 0.14, dual = 0.12 }

local function still() return { x = ZERO, v = ZERO } end
function Motion.new(class)
	return { mass = MASS[class] or 0.2, push = still(), bend = still(), nod = still(), drag = still(), tip = still(), lean = ZERO, look = 0, R = {}, L = {} }
end

local function short(v, most)
	return v.Magnitude > most and v.Unit * most or v
end
-- x swings back to zero: w is how stiff, z how soon it is at rest
local function swing(s, dt, w, z, most)
	s.v = s.v + (s.x * -(w * w) - s.v * (2 * z * w)) * dt
	s.x = short(s.x + s.v * dt, most)
end

---------------------------------------------------------------- blows
-- to: where the blow travels, in the hero's own space; power: 1 is a heavy hit; side: 1 turns the left
-- shoulder back, -1 the right one. guarded: the weapon takes it, the body only gives a little
function Motion.shove(m, to, power, side, guarded)
	to = to.Magnitude > 0.01 and to.Unit or V3(0, 0, 1)
	local b = guarded and 0.5 or 1
	local bend = V3(to.Z * 250, (side or 0) * 210, -to.X * 230) * (power * b)
	m.bend.v = m.bend.v + bend
	m.nod.v = m.nod.v - bend * 0.8
	m.push.v = m.push.v + (to * 5 - V3(0, 2.4, 0)) * (power * b)
	if guarded then
		m.drag.v = m.drag.v + to * (9 * power)
		m.tip.v = m.tip.v + V3(to.Z * 9, 0, -(side or 0) * 7) * power
	end
end
-- the guard goes to meet a blow. side: -1 left, 0 above, 1 right; power 1 is a parry
function Motion.meet(m, side, power, shield)
	m.catch = { t = 0, side = side, power = power, shield = shield }
end
local function met(m, p, dt)
	local c = m.catch
	c.t = c.t + dt
	if c.t > 0.5 then m.catch = nil return end
	local u = clamp((c.t - 0.1) / 0.4, 0, 1)
	local e, s = math.min(c.t / 0.045, 1) * (1 - u * u * (3 - 2 * u)) * c.power, c.side
	local to, turn = V3(s * 0.4, s == 0 and 0.42 or 0.18, -0.5) * e, A(rad(s == 0 and 14 or -14) * e, 0, rad(-s * 30) * e)
	if c.shield then
		p.l = p.l + to
		p.w = p.w - to * 0.3
	else
		p.w = CF(p.w.Position + to) * turn * p.w.Rotation
	end
	p.c, p.z = p.c + V3(-7, -s * 16, 0) * e, p.z - 0.16 * e
end

---------------------------------------------------------------- feet
-- one foot: it stands until the body has moved on too far, then swings to where it is needed next
local function foot(f, other, want, yaw, v, dt, run, quick)
	if not f.at or (f.at - want).Magnitude > 6 then
		f.at, f.yaw, f.t, f.y = want, yaw, nil, 0
		return false
	end
	local speed = v.Magnitude
	local hold = run and 0.15 or 0.2 -- how long it will stand after landing
	if not f.t then
		local d = (want - f.at) * FLAT
		local far = d.Magnitude
		local turned = math.abs((yaw - f.yaw + pi) % (2 * pi) - pi)
		local slack = quick and 0.3 or math.max(0.3, speed * hold * 0.5)
		local ready = not other.t or other.t > (run and 0.45 or 0.8)
		-- with both feet due, the one farther behind goes first
		if (ready and (far > slack or turned > 0.62) and (other.t or far >= (other.far or 0) - 0.02)) or far > 1.7 then
			f.from, f.turn, f.t = f.at, f.yaw, 0
			f.len = quick and 0.15 or run and 0.27 or clamp(0.25 - speed * 0.008, 0.17, 0.25)
			f.high = run and 0.8 or clamp(0.14 + far * 0.12, 0.16, 0.34)
		end
		f.far = far
	end
	f.y = 0
	if f.t then
		f.t = f.t + dt / f.len
		local rest = math.max(0, 1 - f.t) * f.len
		local goal = want + short(v * (rest + hold * 0.5), 2.6)
		f.goal = f.goal and f.t > dt / f.len and f.goal:Lerp(goal, 1 - exp(-30 * dt)) or goal
		local u = clamp(f.t, 0, 1)
		local s = u * u * (3 - 2 * u)
		f.at = f.from:Lerp(f.goal, s)
		f.y = f.high * sin(pi * u)
		f.yaw = f.turn + ((yaw - f.turn + pi) % (2 * pi) - pi) * s
		if f.t >= 1 then
			f.t, f.goal, f.far, f.y = nil, nil, 0, 0
			return true
		end
	end
	return false
end

-- puts both feet of pose p on the ground of the world; true when one has just landed
function Motion.feet(m, p, cf, scale, v, dt, run, quick)
	local turn = A(0, rad(p.tw), 0)
	local out, landed = {}, false
	local face = select(2, cf:ToOrientation()) + rad(p.tw)
	local flow = cf:VectorToWorldSpace(v)
	local free = 0
	for _, s in { "R", "L" } do
		local want = s == "R" and p.fr or p.fl
		local f = m[s]
		local at = cf * (turn * (want * FLAT) * scale)
		if want.Y > 0.12 or p.b ~= CFrame.identity then
			-- raised on purpose: a kick, a knee on the ground, a body lying down
			if f.at then
				local l = turn:Inverse() * (cf:PointToObjectSpace(f.at) / scale)
				f.slip = short(V3(l.X, f.y or 0, l.Z) - want, 1.5)
			end
			f.slip = (f.slip or ZERO) * exp(-16 * dt)
			f.at, f.t, f.free = nil, nil, at
			free = free + 1
			out[s] = want + f.slip
		else
			if f.free then f.at, f.yaw, f.free, f.y = f.free, face, nil, 0 end
			if foot(f, m[s == "R" and "L" or "R"], at, face, flow, dt, run, quick) then
				landed = true
				m.down, m.downLeft = f, s == "L" -- the foot that has just touched the ground
			end
			local l = turn:Inverse() * (cf:PointToObjectSpace(f.at) / scale)
			out[s] = V3(l.X, f.y + math.max(0, want.Y), l.Z)
			out["y" .. s] = f.yaw - face
		end
	end
	-- the hips stand over the feet, not over a point on the floor
	if free == 0 then
		local e = short(((out.R - p.fr) + (out.L - p.fl)) * V3(0.5, 0, 0.5) * 0.4, 0.34)
		p.x, p.z = (p.x or 0) + e.X, p.z + e.Z
	end
	p.fr, p.fl, p.yr, p.yl = out.R, out.L, out.yR, out.yL
	return landed
end

---------------------------------------------------------------- weight
-- adds to pose p what momentum does to it. busy: an attack is under way and must land where it aims
function Motion.weigh(m, p, v, dt, busy)
	local h = math.min(dt, 1 / 30)
	if h <= 0 then return end
	local dv = m.last and v - m.last or ZERO
	m.last = v
	-- leaning into the way
	local lean = V3(clamp(v.Z * 0.75, -11, 7), 0, clamp(-v.X * 0.7, -7, 7)) * (busy and 0.4 or 1)
	m.lean = m.lean:Lerp(lean, 1 - exp(-9 * h))
	-- the weapon lags when it is set in motion and runs on when it is stopped
	local at, up = p.w.Position, p.w.UpVector
	if m.at then
		local wv, wt = short((at - m.at) / dt, 40), short(m.up:Cross(up) / dt, 26)
		if m.wv then
			local k = m.mass * (busy and 0.35 or 1)
			m.drag.v = m.drag.v - short(wv - m.wv, 14) * k - dv * (k * 0.5)
			m.tip.v = m.tip.v - short(wt - m.wt, 12) * (k * 1.5)
		end
		m.wv, m.wt = wv, wt
	end
	m.at, m.up = at, up
	if m.catch then met(m, p, dt) at = p.w.Position end
	swing(m.drag, h, 17, 0.5, 0.42)
	swing(m.tip, h, 15, 0.42, 0.4)
	swing(m.bend, h, 11.5, 0.42, 34)
	swing(m.nod, h, 14, 0.4, 30)
	swing(m.push, h, 11, 0.55, 0.6)
	local b = m.bend.x
	p.c, p.h, p.n = p.c + b + m.lean, p.h + b * 0.3 + m.lean * 0.4, p.n - b * 0.35 + m.nod.x - m.lean
	p.x, p.y, p.z = (p.x or 0) + m.push.x.X, p.y + m.push.x.Y * 0.6, p.z + m.push.x.Z
	local t = m.tip.x
	p.w = CF(at + m.drag.x) * (t.Magnitude > 0.001 and CFrame.fromAxisAngle(t.Unit, t.Magnitude) or CFrame.identity) * p.w.Rotation
	p.l = p.l + m.drag.x * 0.6
end

---------------------------------------------------------------- falling
local STEP = 1 / 120
local G = V3(0, -62, 0)
-- how thick the body is around each point
local ROUND = { W = 0.4, HL = 0.36, HR = 0.36, PB = 0.12, SL = 0.34, SR = 0.34, BK = 0.12, N = 0.3, HD = 0.36, EL = 0.2, ER = 0.2, WL = 0.16, WR = 0.16, KL = 0.24, KR = 0.24, AL = 0.24, AR = 0.24, G1 = 0.07, T1 = 0.07, G2 = 0.07, T2 = 0.07 }
local RIGID = { { "W", "HL" }, { "W", "HR" }, { "HL", "HR" }, { "W", "PB" }, { "HL", "PB" }, { "HR", "PB" }, { "W", "SL" }, { "W", "SR" }, { "SL", "SR" }, { "W", "N" }, { "SL", "N" }, { "SR", "N" }, { "W", "BK" }, { "SL", "BK" }, { "SR", "BK" }, { "N", "BK" },
	{ "N", "HD" }, { "SL", "EL" }, { "EL", "WL" }, { "SR", "ER" }, { "ER", "WR" }, { "HL", "KL" }, { "KL", "AL" }, { "HR", "KR" }, { "KR", "AR" }, { "G1", "T1" }, { "G2", "T2" } }
-- pairs that may come only so close or so far (as a part of how far they are apart in a standing body)
local LOOSE = { { "SL", "HL", 0.62, 1.12 }, { "SR", "HR", 0.62, 1.12 }, { "SL", "HR", 0.76, 1.14 }, { "SR", "HL", 0.76, 1.14 }, { "BK", "PB", 0.7, 1.3 }, { "HD", "SL", 0.72, 1.3 }, { "HD", "SR", 0.72, 1.3 }, { "HD", "BK", 0.76, 1.25 } }
-- never closer than this (studs of a hero of size 1)
local APART = { { "SL", "WL", 1 }, { "SR", "WR", 1 }, { "HL", "AL", 1.95 }, { "HR", "AR", 1.95 }, { "KL", "KR", 0.5 }, { "AL", "AR", 0.42 }, { "WL", "W", 0.62 }, { "WR", "W", 0.62 }, { "EL", "W", 0.7 }, { "ER", "W", 0.7 }, { "EL", "N", 0.62 }, { "ER", "N", 0.62 }, { "WL", "HD", 0.55 }, { "WR", "HD", 0.55 } }

-- where the points of the body are when its bones stand as in w
local function points(rig, cf)
	local D, k, w = rig.D, rig.scale, rig.w
	local b = rig.bulk
	local function at(bone, x, y, z) return cf * (w[bone].C0 * (V3(x, y, z) * k)) end
	local q = {
		W = at("Chest", 0, 0, 0), HL = at("Hips", -D.HipX * b, -0.05, 0), HR = at("Hips", D.HipX * b, -0.05, 0), PB = at("Hips", 0, -0.05, 0.42),
		SL = at("Chest", -D.Shoulder.X * b, D.Shoulder.Y, 0), SR = at("Chest", D.Shoulder.X * b, D.Shoulder.Y, 0), BK = at("Chest", 0, 0.85, 0.45), N = at("Chest", 0, D.Neck, 0), HD = at("Head", 0, 0.62, 0),
	}
	for _, s in { "L", "R" } do
		q["E" .. s], q["W" .. s] = at("LArm" .. s, 0, 0, 0), at("LArm" .. s, 0, -D.LArm, 0)
		q["K" .. s], q["A" .. s] = at("Shin" .. s, 0, 0, 0), at("Foot" .. s, 0, 0, 0)
	end
	local g = rig.grip
	q.G1, q.T1 = at("WeapR", 0, -g.tail, 0), at("WeapR", 0, g.len, 0)
	if rig.class == "dual" then
		q.G2, q.T2 = at("WeapL", 0, -g.tail, 0), at("WeapL", 0, g.len, 0)
	elseif rig.class == "offhand" then
		q.G2, q.T2 = at("WeapL", 0, 0, 0), at("WeapL", 0, rig.pistol and 1.3 or -2.4, 0)
	end
	return q
end

-- to: where the last blow travels in the world, power 1 for a heavy one
function Motion.drop(m, rig, cf, to, power)
	local q = points(rig, cf)
	local d = { p = q, o = {}, t = 0, age = 0, rest = {}, loose = {}, apart = {}, axis = {}, k = rig.scale, calm = 0, tail = rig.grip.tail, round = table.clone(ROUND) }
	d.round.T1, d.round.T2 = rig.grip.fat or 0.07, rig.grip.fat or 0.07
	to = to.Magnitude > 0.01 and to.Unit or ZERO
	local k = rig.scale
	-- standing lengths, so a body caught in a bent pose keeps its limits
	for i, r in RIGID do if q[r[1]] and q[r[2]] then d.rest[i] = (q[r[1]] - q[r[2]]).Magnitude end end
	local D, b = rig.D, rig.bulk
	local top, wide = D.Waist + 0.05 + D.Shoulder.Y, D.Shoulder.X * b
	local span = { sqrt(top * top + (wide - D.HipX * b) ^ 2), 0, sqrt(top * top + (wide + D.HipX * b) ^ 2), 0, 1.32, sqrt(wide * wide + 0.94 ^ 2), 0, sqrt(1.35 ^ 2 + 0.45 ^ 2) }
	span[2], span[4], span[7] = span[1], span[3], span[6]
	for i, r in LOOSE do d.loose[i] = { r[1], r[2], span[i] * r[3] * k, span[i] * r[4] * k } end
	for i, r in APART do d.apart[i] = { r[1], r[2], r[3] * k } end
	local before, older = m.before or {}, m.older or {}
	for n, x in q do
		-- everything goes on moving as it did, and the blow is added where it lands
		local c = n:sub(1, 1)
		local steel = c == "G" or c == "T"
		local v = before[n] and older[n] and m.span > 0 and short((before[n] - older[n]) / m.span, steel and 7 or 16) or ZERO
		local share = (c == "S" or c == "N" or c == "B" or n == "HD") and 1 or (c == "E" or n == "WL" or n == "WR") and 0.8 or (n == "W" or c == "H" or c == "P") and 0.6 or steel and 0.3 or 0.1
		v = v + (to * 13 + V3(0, 2.5, 0)) * (power * share)
		if c == "T" then v = V3(v.X, math.min(v.Y, 2), v.Z) + V3(math.random() - 0.5, -0.4, math.random() - 0.5) * 7 end
		d.o[n] = x - v * STEP
	end
	-- a shield stays on the arm it is strapped to
	d.strap = rig.w.LArmL.C0:ToObjectSpace(rig.w.WeapL.C0)
	for _, n in { "UArmR", "LArmR", "UArmL", "LArmL", "ThighR", "ShinR", "ThighL", "ShinL" } do d.axis[n] = cf:VectorToWorldSpace(rig.w[n].C0.RightVector) end
	d.axis.WeapR, d.axis.WeapL = cf:VectorToWorldSpace(rig.w.WeapR.C0.RightVector), cf:VectorToWorldSpace(rig.w.WeapL.C0.RightVector)
	m.doll = d
	return d
end

-- another push for a body that is already falling
function Motion.knock(d, to, power)
	to = to.Magnitude > 0.01 and to.Unit or ZERO
	for n, x in d.o do
		local c = n:sub(1, 1)
		if c == "S" or c == "N" or c == "B" or c == "W" or n == "HD" then d.o[n] = x - (to * 13 + V3(0, 2, 0)) * (power * STEP) end
	end
end

-- arms and legs give way to the heavier trunk
local LIGHT = { W = 0.4, HL = 0.4, HR = 0.4, PB = 0.4, SL = 0.45, SR = 0.45, BK = 0.45, N = 0.45, HD = 0.8 }
local function pull(p, a, b, want, u)
	local d = p[b] - p[a]
	local l = d.Magnitude
	if l < 1e-4 then return end
	local i, j = LIGHT[a] or 1, LIGHT[b] or 1
	d = d * ((l - want) / l * u / (i + j))
	p[a], p[b] = p[a] + d * i, p[b] - d * j
end

-- what a wall can hold up
local FIRM = { "HD", "N", "W", "SL", "SR", "HL", "HR", "KL", "KR", "AL", "AR", "EL", "ER" }
local function step(d, floor, aim, hold, wall)
	local p, o, k = d.p, d.o, d.k
	for n, x in p do
		local v = (x - o[n]) * 0.996
		o[n] = x
		p[n] = x + v + G * (STEP * STEP)
	end
	if aim then
		-- the last strength of the muscles
		for n, x in aim do if p[n] and ROUND[n] and n ~= "G1" and n ~= "T1" and n ~= "G2" and n ~= "T2" then p[n] = p[n]:Lerp(x, hold) end end
	end
	for _ = 1, 7 do
		for i, r in RIGID do if d.rest[i] then pull(p, r[1], r[2], d.rest[i], 1) end end
		for _, r in d.loose do
			local l = (p[r[1]] - p[r[2]]).Magnitude
			if l < r[3] then pull(p, r[1], r[2], r[3], 0.5) elseif l > r[4] then pull(p, r[1], r[2], r[4], 0.5) end
		end
		for _, r in d.apart do
			if (p[r[1]] - p[r[2]]).Magnitude < r[3] then pull(p, r[1], r[2], r[3], 0.6) end
		end
		-- knees bend forward only, elbows backward
		local ahead = ((p.HL + p.HR) / 2 - p.PB).Unit
		local back = (p.BK - (p.SL + p.SR) / 2).Unit
		for _, s in { "L", "R" } do
			local h, kn, an = "H" .. s, "K" .. s, "A" .. s
			local e = (p[kn] - (p[h] + p[an]) / 2):Dot(ahead)
			if e < 0.06 * k then
				local f = ahead * ((0.06 * k - e) * 0.4)
				p[kn], p[h], p[an] = p[kn] + f, p[h] - f * 0.4, p[an] - f * 0.4
			end
			h, kn, an = "S" .. s, "E" .. s, "W" .. s
			e = (p[kn] - (p[h] + p[an]) / 2):Dot(back)
			if e < -0.05 * k then
				local f = back * ((-0.05 * k - e) * 0.3)
				p[kn], p[an] = p[kn] + f, p[an] - f * 0.6
			end
		end
		if floor then
			for n, x in p do
				local y = floor + d.round[n] * k
				if x.Y < y then
					-- the ground takes the speed out of what hits it and holds what lies on it
					local steel = n == "G1" or n == "T1" or n == "G2" or n == "T2"
					local slide = (x - o[n]) * FLAT * (steel and 0.05 or 0.11)
					if steel then d.clang = true elseif n == "W" or n == "BK" or n == "SL" or n == "SR" or n == "N" then d.hit = true end
					p[n] = V3(x.X, y, x.Z)
					o[n] = V3(o[n].X + slide.X, y + math.min(0, y - o[n].Y) * (steel and 0.3 or 0.06), o[n].Z + slide.Z)
				end
			end
		end
	end
	-- a body thrown against a house slides down its wall instead of sinking into it
	if wall then
		for _, n in FIRM do
			local at = p[n]
			local x, z, met = wall(at.X, at.Z, 0.3 * k)
			if met == "wall" then
				local out = V3(x - at.X, 0, z - at.Z)
				p[n] = at + out
				local v = p[n] - o[n] - out
				local face = out.Magnitude > 1e-4 and out.Unit or ZERO
				o[n] = p[n] - (v - face * math.min(0, v:Dot(face)) * 1.15) * 0.9
			end
		end
	end
end

local function across(v, axis)
	v = v - axis * v:Dot(axis)
	return v.Magnitude > 0.01 and v.Unit or nil
end
local function frame(at, up, right, spare)
	local y = up.Magnitude > 0.001 and up.Unit or UP
	local x = across(right, y) or across(spare or V3(1, 0, 0), y) or across(V3(0, 0, 1), y)
	return CFrame.fromMatrix(at, x, y, x:Cross(y))
end

-- moves the falling body on and puts its bones into w. floor: height of the ground, nil over an abyss
function Motion.limp(m, rig, cf, dt, floor)
	local d = m.doll
	local D, k, w, p = rig.D, rig.scale, rig.w, d.p
	d.age = d.age + dt
	if d.calm < 0.5 then
		local aim = d.age < 0.3 and points(rig, cf) or nil
		local hold = aim and 0.08 * (1 - d.age / 0.3) ^ 2 or 0
		d.t = math.min(d.t + dt, 0.06)
		local moved = 0
		while d.t >= STEP do
			d.t = d.t - STEP
			-- the hand lets go a moment later
			if d.age < 0.16 then
				local palm = p.WR + (p.WR - p.ER).Unit * (0.36 * k)
				local off = (palm - (p.G1 + (p.T1 - p.G1).Unit * (d.tail * k))) * 0.25
				p.G1, p.T1 = p.G1 + off, p.T1 + off
			end
			step(d, floor, aim, hold, rig.wall)
		end
		for n, x in p do moved = math.max(moved, (x - d.o[n]).Magnitude) end
		d.calm = (floor and d.age > 1.2 and moved < 0.004) and d.calm + dt or 0
	end
	local inv = cf:Inverse()
	local function put(name, c) w[name].C0 = inv * c end
	local mid = (p.HL + p.HR) / 2
	local up = (p.W - mid).Unit
	local hips = frame(mid, up, p.HR - p.HL)
	put("Hips", hips * CF(0, 0.05 * k, 0))
	local chest = frame(p.W, p.N - p.W, p.SR - p.SL, hips.RightVector)
	put("Chest", chest)
	put("Head", frame(p.N, p.HD - p.N, chest.RightVector))
	local function limb(name, from, to)
		local y = (p[from] - p[to]).Unit
		local x = across(d.axis[name], y) or across(chest.RightVector, y) or across(V3(0, 0, 1), y)
		d.axis[name] = x
		local c = CFrame.fromMatrix(p[from], x, y, x:Cross(y))
		put(name, c)
		return c
	end
	for _, s in { "R", "L" } do
		local x = s == "R" and 1 or -1
		limb("UArm" .. s, "S" .. s, "E" .. s)
		local fore = limb("LArm" .. s, "E" .. s, "W" .. s)
		put("Hand" .. s, fore * CF(0, -D.LArm * k, 0) * A(rad(-70), 0, 0) * CF(-D.Palm * x * k, 0, -D.Grip * k))
		limb("Thigh" .. s, "H" .. s, "K" .. s)
		local shin = limb("Shin" .. s, "K" .. s, "A" .. s)
		put("Foot" .. s, CF(p["A" .. s]) * (shin.Rotation * A(rad(-22), 0, 0)))
	end
	local function blade(name, g, t, flip)
		local y = (p[t] - p[g]).Unit * (flip and -1 or 1)
		local x = across(d.axis[name], y) or across(V3(0, 0, 1), y) or V3(1, 0, 0)
		d.axis[name] = x
		return CFrame.fromMatrix(p[g], x, y, x:Cross(y))
	end
	put("WeapR", blade("WeapR", "G1", "T1") * CF(0, d.tail * k, 0))
	if p.G2 then
		put("WeapL", blade("WeapL", "G2", "T2", rig.class == "offhand" and not rig.pistol) * CF(0, rig.class == "dual" and d.tail * k or 0, 0))
	else
		w.WeapL.C0 = w.LArmL.C0 * d.strap
	end
	-- the cloak lies on the back; past it every link sinks until it finds the floor
	local c0 = chest * CF(0, 1.3 * k, 0.42 * rig.bulk * k)
	for i = 1, 3 do
		local down = -c0.UpVector
		local axis = down:Cross(-UP)
		if floor and axis.Magnitude > 0.05 then
			local low = floor + 0.12 * k
			local now = math.asin(clamp(down.Y, -1, 1))
			local want = math.asin(clamp((low - c0.Position.Y) / k, -1, 1)) -- the slope whose end touches the floor
			local sink = clamp(now - want, -1.6, i == 1 and 0.2 or 0.75)
			c0 = CF(c0.Position) * CFrame.fromAxisAngle(axis.Unit, sink) * c0.Rotation
		end
		put("Cape" .. i, c0)
		c0 = c0 * CF(0, -k, 0)
	end
end

-- remembers where the body was, so a fall begins with the motion it had
function Motion.note(m, rig, cf, dt)
	m.older, m.before, m.span = m.before, points(rig, cf), dt
end

return Motion
