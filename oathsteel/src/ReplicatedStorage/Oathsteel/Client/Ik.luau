-- OATHSTEEL: puts a body into a pose. Hips and feet come first, then the weapon, then the arms that reach
-- for it. Limb bones start at the joint and run down -Y; -Z is the front, X the hero's right side.
local V3, CF, A, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local clamp, pi, sqrt = math.clamp, math.pi, math.sqrt

local Ik = {}

-- how far a fist may slide round its shaft to keep the wrist straight (right hand, left hand)
local TURN = { pole = { 1.7, 1.7 }, sword2 = { 0.55, 0.8 }, heavy2 = { 0.7, 0.9 }, sword1 = { 0.55, 1.5 }, shield = { 0.55, 0.25 }, dual = { 0.6, 0.6 }, offhand = { 0.55, 0.6 } }

local function twoBone(from, to, a, b, pole)
	local d = to - from
	local len = clamp(d.Magnitude, 0.2, (a + b) * 0.995)
	local dir = d.Magnitude > 0.001 and d.Unit or V3(0, -1, 0)
	local ca = clamp((a * a + len * len - b * b) / (2 * a * len), -1, 1)
	local perp = pole - dir * pole:Dot(dir)
	perp = perp.Magnitude > 0.01 and perp.Unit or V3(0, 0, -1)
	return from + dir * (a * ca) + perp * (a * sqrt(1 - ca * ca)), from + dir * len
end
local function across(v, axis)
	v = v - axis * v:Dot(axis)
	return v.Magnitude > 0.001 and v.Unit or nil
end
-- a limb bone at `at` running `down`, its right side as close to x as it can be
local function limb(at, down, x)
	local y = -down
	x = across(x, y) or across(V3(0.3, 0, 1), y)
	return CFrame.fromMatrix(at, x, y, x:Cross(y))
end
-- how far b is turned from a around the axis; remembered, so it never jumps by a whole turn
local function twist(self, key, a, b, axis)
	a, b = across(a, axis), across(b, axis)
	if not a or not b then return self.twists[key] or 0 end
	local t = math.atan2(axis:Dot(a:Cross(b)), a:Dot(b))
	local last = self.twists[key] or 0
	t = t + math.round((last - t) / (2 * pi)) * 2 * pi
	if t > 4.4 then t = t - 2 * pi elseif t < -4.4 then t = t + 2 * pi end
	self.twists[key] = t
	return t
end
local function turned(v, axis, angle)
	return CFrame.fromAxisAngle(axis, angle) * v
end

-- one arm from the shoulder to a fist around the shaft g; returns upper arm, forearm and hand
local function arm(self, s, sh, g, cr, turn)
	local D, x = self.D, s == "R" and 1 or -1
	local off = V3(D.Palm * x, 0, D.Grip) -- the wrist, seen from the fist
	-- elbows hang down and out; with the hands overhead they point forward, and an arm that reaches
	-- across the body keeps its elbow in front of the ribs
	local to = cr:VectorToObjectSpace(g.Position - sh)
	local high, cross = clamp(to.Y / 1.3, 0, 1), clamp((-to.X * x - 0.35) / 0.8, 0, 1)
	local pole = cr * V3((0.75 + 0.35 * cross) * x, -1 + 0.5 * high, (0.7 - 1.2 * high) * (1 - cross) - 0.35 * cross)
	local hand = g
	local el, wr = twoBone(sh, g * off, D.UArm, D.LArm, pole)
	if D.Grip > 0 then
		for _ = 1, 2 do
			local a = g:VectorToObjectSpace((el - wr).Unit) -- where the forearm comes from
			local side = sqrt(a.X * a.X + a.Z * a.Z)
			local th = math.atan2(a.X, a.Z)
			local last = self.twists["fist" .. s] or 0
			th = th + math.round((last - th) / (2 * pi)) * 2 * pi
			if math.abs(th) > 4 then th = th - 2 * pi * math.sign(th) end
			self.twists["fist" .. s] = th
			local tilt = clamp(math.asin(clamp(a.Y, -1, 1)) * 0.6, -0.62, 0.62)
			hand = g * A(0, clamp(th, -turn, turn) * math.min(1, side * 1.5), 0) * A(-tilt, 0, 0)
			el, wr = twoBone(sh, hand * off, D.UArm, D.LArm, pole)
		end
	end
	local u, l = (el - sh).Unit, (wr - el).Unit
	-- the elbow is a hinge: both bones share its axis; the rest of the turn of the hand is spread along the forearm
	local rest = across(u:Cross(cr * V3(0, 0, -1)), u) or cr.RightVector
	local hinge = u:Cross(l) + rest * 0.1
	local ux = turned(rest, u, clamp(twist(self, "arm" .. s, rest, hinge, u) * 0.7, -1.3, 1.3))
	local hx = across(hinge, l) or ux
	local lx = turned(hx, l, clamp(twist(self, "fore" .. s, hx, hand.RightVector, l) * 0.55, -1.4, 1.4))
	return limb(sh, u, ux), limb(el, l, lx), hand
end

local function rot(v) return A(0, rad(v.Y), 0) * A(rad(v.X), 0, rad(v.Z)) end

function Ik.solve(self, p)
	local k, w, D = self.scale, self.w, self.D
	local function put(name, c) w[name].C0 = CF(c.Position * k) * c.Rotation end
	local B = A(0, rad(p.tw), 0) * p.b
	local lying = p.b ~= CFrame.identity
	local feet = {}
	local hips = B * CF(p.x or 0, D.Hip + p.y, p.z) * rot(p.h)
	-- the hips come down as far as both feet need to stay on the ground
	local leg = (D.Thigh + D.Shin) * 0.99
	local drop = 0
	for _, s in { "R", "L" } do
		local f = s == "R" and p.fr or p.fl
		local ankle = B * V3(f.X, D.Ankle + f.Y, f.Z)
		feet[s] = { ankle, f }
		if not lying and f.Y < 0.3 then
			local d = hips * V3(D.HipX * self.bulk * (s == "R" and 1 or -1), -0.05, 0) - ankle
			local side = d.X * d.X + d.Z * d.Z
			drop = math.max(drop, d.Y - sqrt(math.max(0.5, leg * leg - side)))
		end
	end
	if drop > 0 then hips = hips - V3(0, math.min(drop, 0.8), 0) end
	local chest = hips * CF(0, D.Waist, 0) * rot(p.c)
	local head = chest * CF(0, D.Neck, 0) * rot(p.n)
	if p.look and p.look > 0 and self.look then
		-- the eyes stay on the enemy as far as the neck allows
		local d = chest:PointToObjectSpace(self.look) - V3(0, D.Neck + 0.5, 0)
		if d.Magnitude > 0.5 then
			local yaw = clamp(math.atan2(-d.X, -d.Z), -1.15, 1.15)
			local pitch = clamp(math.atan2(d.Y, sqrt(d.X * d.X + d.Z * d.Z)), -0.6, 0.5)
			head = head:Lerp(chest * CF(0, D.Neck, 0) * A(0, yaw, 0) * A(pitch, 0, rad(p.n.Z) * 0.5), p.look)
		end
	end
	put("Hips", hips)
	put("Chest", chest)
	put("Head", head)

	local cr = chest.Rotation
	local grip, turn = self.grip, TURN[self.class] or TURN.sword2
	local reach = (D.UArm + D.LArm) * 0.985
	local lift = V3(0, D.Hip - 3.12 - math.min(drop, 0.8) * 0.5, 0)
	local place = B * CF((p.x or 0) * 0.8, p.y * 0.5, p.z * 0.8) + lift
	local wr = place * p.w
	local two = grip.off ~= nil and p.off ~= 0
	-- shoulders give a little towards the hands
	local function shoulder(x, goal)
		local sh = chest * V3(D.Shoulder.X * self.bulk * x, D.Shoulder.Y, 0)
		local d = goal - sh
		local up = clamp(cr:VectorToObjectSpace(d).Y / 1.6, 0, 1)
		return sh + cr * V3(-0.05 * x * up, 0.13 * up, 0) + d.Unit * 0.06
	end
	local shR = shoulder(1, wr.Position)
	-- a weapon out of reach is pulled in
	local offR, offL = V3(D.Palm, 0, D.Grip), V3(-D.Palm, 0, D.Grip)
	local d = wr * offR - shR
	if d.Magnitude > reach then wr = wr + d.Unit * (reach - d.Magnitude) end
	local wl, shL
	if two then
		-- the left fist slides along the shaft to where the arm can hold it
		shL = shoulder(-1, wr * V3(0, p.off, 0))
		local a, y = wr * offL - shL, wr.UpVector
		local b = a:Dot(y)
		local c = b * b - (a:Dot(a) - reach * reach * 0.98)
		local o = p.off
		if c > 0 then o = clamp(o, -b - sqrt(c), -b + sqrt(c)) else o = -b end
		local near = p.off < 0 and -0.34 or 0.34
		if (o - near) * near < 0 then o = near end
		wl = wr * CF(0, o, 0)
	else
		wl = place * p.l
		shL = shoulder(-1, wl.Position)
	end
	d = wl * offL - shL
	if d.Magnitude > reach then wl = wl + d.Unit * (reach - d.Magnitude) end
	put("WeapR", wr)
	put("WeapL", wl)
	local u, l, h = arm(self, "R", shR, wr, cr, turn[1])
	put("UArmR", u) put("LArmR", l) put("HandR", h)
	u, l, h = arm(self, "L", shL, wl, cr, turn[2])
	put("UArmL", u) put("LArmL", l) put("HandL", h)

	for s, e in feet do
		local x = s == "R" and 1 or -1
		local f = e[2]
		local hip = hips * V3(D.HipX * self.bulk * x, -0.05, 0)
		-- the foot behind turns out, the way a fighter stands; knees follow their feet
		local out = 12 + 30 * clamp(f.Z * 1.1, 0, 1) * (f.Y < 0.3 and 1 or 0)
		local flat = (B * A(0, rad(-out * x) + ((s == "R" and p.yr or p.yl) or 0), 0)).Rotation
		local ahead = (hips.Rotation * V3(0, 0, -1)):Lerp(flat * V3(0, 0, -1), 0.55)
		local knee, an = twoBone(hip, e[1], D.Thigh, D.Shin, ahead + V3(0, 0.1, 0))
		local right = ahead:Cross(B.UpVector)
		put("Thigh" .. s, limb(hip, (knee - hip).Unit, right))
		put("Shin" .. s, limb(knee, (an - knee).Unit, right))
		-- flat when planted, toes drop when lifted behind, flex when kicking
		local toe = f.Y > 0.05 and clamp(-f.Y * 26 + (f.Z < -1 and f.Y * 48 or 0), -50, 55) or 0
		put("Foot" .. s, flat * A(rad(toe), 0, 0) + an)
	end

	local c0 = chest * CF(0, 1.3, 0.42 * self.bulk)
	for i = 1, 3 do
		c0 = c0 * A(rad(-self.cape[i]), 0, 0)
		put("Cape" .. i, c0)
		c0 = c0 * CF(0, -1, 0)
	end
end

return Ik
