-- OATHSTEEL camera: menu dolly, over-the-shoulder duel, free look and finisher orbit.
local V3, CF = Vector3.new, CFrame.new
local Config = require(script.Parent.Parent.Shared.Config)
local Rig = {}
Rig.__index = Rig

function Rig.new(camera)
	local self = setmetatable({
		cam = camera, mode = "menu", cf = CF(Config.Stage + V3(0, 5, 14)), fov = 45, shakeT = 0, kick = 0, yaw = 0, pitch = -0.16, t = 0, side = 1, seed = math.random() * 100,
		push = V3(), pushV = V3(),
	}, Rig)
	return self
end

function Rig:shake(p) self.shakeT = math.min(1, self.shakeT + p) end

-- a quick push in on a big moment
function Rig:punch(p) self.kick = math.min(1, self.kick + p) end

-- a blow shoves the camera the way the steel travels, and a stiff spring brings it back
function Rig:jolt(world, p)
	if world.Magnitude < 0.01 then return end
	self.pushV = self.pushV + self.cf:VectorToObjectSpace(world.Unit) * p * 26
end

function Rig:cut(mode)
	self.mode, self.t, self.snap = mode, 0, true
end

local function flat(v) return V3(v.X, 0, v.Z) end

-- c: me (Vector3), foe (Vector3?), look = Vector2 delta, ex = {a, b}, hero, heroYaw, wide (several enemies near),
-- field (Shared.Field: walls and the height of the ground), meYaw
function Rig:step(dt, c)
	self.t = self.t + dt
	local goal, fov, k = nil, 62, 11
	if self.mode == "menu" then
		local focus = Config.Stage + V3(0, 0.95, 0)
		local sway = math.sin(self.t * 0.21) * 0.1
		-- c.near: the hero select stands closer, with room for the buttons under the feet
		local near = c.near or 0
		local far = 14.5 - 0.9 * near
		local eye = focus + V3(math.sin(sway) * far, 4.6 - near * 0.7 + math.sin(self.t * 0.33) * 0.12, math.cos(sway) * far)
		goal = CFrame.lookAt(eye, focus + V3(0, 3.35 - near * 0.75, 0))
		-- c.centre: where across the screen (0 to 1) the hero stands, so the page never covers them
		local v = self.cam.ViewportSize
		goal = goal - goal.RightVector * ((c.centre or 0.5) - 0.5) * 2 * far * math.tan(math.rad(20)) * (v.X / math.max(v.Y, 1))
		fov, k = 40, 4
	elseif self.mode == "intro" and c.me and c.foe then
		-- slow pass across both fighters before the first blow
		local mid = (c.me + c.foe) / 2
		local d = flat(c.foe - c.me)
		d = d.Magnitude > 0.1 and d.Unit or V3(0, 0, -1)
		local right = V3(-d.Z, 0, d.X)
		local u = math.clamp(self.t / (self.introTime or 3.4), 0, 1)
		u = u * u * (3 - 2 * u)
		local a = math.rad(70) * (1 - u)
		local v = self.cam.ViewportSize
		local dist = (21 - 7 * u) * math.clamp(1.5 / (v.X / math.max(v.Y, 1)), 1, 1.45) -- a square screen steps back
		local eye = c.me + V3(0, 3.4 + 2.2 * (1 - u), 0) - (d * math.cos(a) + right * -math.sin(a)) * dist * (0.55 + 0.1 * u) + right * 2.4 * u
		goal = CFrame.lookAt(eye, mid + V3(0, 3.2, 0))
		fov, k = 50, 6
	elseif self.mode == "march" and c.me then
		-- from high above the yard, over the whole field, down behind our own shoulders
		local look = CFrame.Angles(0, c.meYaw or 0, 0).LookVector
		local u = math.clamp(self.t / (self.introTime or 4), 0, 1)
		u = u * u * (3 - 2 * u)
		local eye = (c.me - look * 34 + V3(0, 40, 0)):Lerp(c.me - look * 10 + V3(0, 5.4, 0), u)
		goal = CFrame.lookAt(eye, (look * -20 + V3(0, 2, 0)):Lerp(c.me + look * 16 + V3(0, 3.4, 0), u))
		self.yaw, self.pitch = c.meYaw or 0, -0.16
		fov, k = 58, 8
	elseif self.mode == "victory" and c.hero then
		-- low, slow turn around whoever is still standing
		local a = c.heroYaw + self.side * (math.rad(38) + self.t * 0.16)
		local v = self.cam.ViewportSize
		local far = (9.6 - math.min(self.t, 4) * 0.28) * math.clamp(v.Y / math.max(v.X, 1), 1, 1.4)
		local eye = c.hero + V3(-math.sin(a) * far, 2.1 + math.min(self.t, 4) * 0.2, -math.cos(a) * far)
		goal = CFrame.lookAt(eye, c.hero + V3(0, 3.7, 0))
		fov, k = 48, 3.2
	elseif self.mode == "execute" and c.ex then
		local a, b = c.ex.a, c.ex.b
		local mid = (a + b) / 2
		local d = flat(b - a)
		d = d.Magnitude > 0.1 and d.Unit or V3(0, 0, -1)
		local right = V3(-d.Z, 0, d.X)
		local ang = math.rad(62) - self.t * 0.3
		local eye = mid + (right * math.sin(ang) * self.side - d * math.cos(ang)) * (12.5 - self.t * 0.6) + V3(0, 3.1 - self.t * 0.35, 0)
		goal = CFrame.lookAt(eye, mid + V3(0, 2.9, 0))
		fov, k = 46, 7
	elseif c.me then
		if c.foe then
			local d = flat(c.foe - c.me)
			local dist = d.Magnitude
			d = dist > 0.2 and d.Unit or V3(0, 0, -1)
			local right = V3(-d.Z, 0, d.X)
			self.yaw = math.atan2(-d.X, -d.Z)
			-- Close behind the right shoulder and well to the side: our fighter stands large on the left third
			-- and both faces, both weapons and the space between them stay in the open. The eye is placed first,
			-- then turned so that our fighter ends up at `left` across the screen (0 to 1).
			local v = self.cam.ViewportSize
			local ratio = math.max(0.35, v.X / math.max(v.Y, 1))
			local w = math.clamp((ratio - 1.05) / 0.7, 0, 1)
			local near, far = math.clamp((9 - dist) / 4.8, 0, 1), math.clamp((dist - 9) / 8, 0, 1)
			local back = 6.95 - 0.3 * w + far * 1.5 + (c.wide and 2.4 or 0) + math.max(0, 1 / ratio - 1) * 4
			local side = 4.7 + 0.7 * w + near * 0.9 - far * 0.7
			fov, k = 54 - 2 * w, 12
			local eye = c.me - d * back + right * side + V3(0, 4.7 + near * 0.1 + far * 0.5, 0)
			-- a touch screen keeps its right side for the buttons
			local wide = math.tan(math.rad(fov / 2)) * ratio
			local left, most = c.touch and 0.3 or 0.35 - 0.03 * (1 - w), c.touch and 0.55 or 0.63
			local me, foe = math.atan2(side, back), math.atan2(side, back + dist)
			local turn = math.max(me - math.atan((0.5 - left) * 2 * wide), foe - math.atan((most - 0.5) * 2 * wide))
			local aim = d * math.cos(turn) - right * math.sin(turn)
			local reach = back + dist * 0.72
			goal = CFrame.lookAt(eye, eye + aim * reach + V3(0, -1.55 + near * 0.4 - far * 0.9, 0))
		else
			local l = c.look or Vector2.zero
			self.yaw = self.yaw - l.X
			self.pitch = math.clamp(self.pitch - l.Y, -0.8, 0.35)
			local r = CFrame.Angles(0, self.yaw, 0) * CFrame.Angles(self.pitch, 0, 0)
			local at = c.me + V3(0, 4.2, 0)
			goal = r + (at - r.LookVector * 11 + r.RightVector * 1.8)
			fov, k = 58, 18
		end
	end
	if goal then
		-- stay inside the wall and above the floor
		local F = c.field
		if F and not F.radius and self.mode ~= "menu" and self.mode ~= "march" then
			-- a wall between the eye and what it looks at pulls the eye in front of the wall
			local ex, p = c.ex, goal.Position
			local at = self.mode == "victory" and c.hero or self.mode == "execute" and ex and (ex.a + ex.b) / 2 or c.me
			local free = F:ray(at.X, at.Z, p.X, p.Z, 5, 0.6)
			local q = at + V3(0, 4.4, 0)
			if free < 1 then
				p = q:Lerp(p, math.max(0.2, free - 0.03))
				p = V3(p.X, math.max(p.Y, q.Y + (1 - free) * 1.6), p.Z)
				k = math.max(k, 14)
			end
			local lx, lz = F.hx + 1.5, F.hz + 1.5
			local out = math.abs(p.X) > lx or math.abs(p.Z) > lz
			p = V3(math.clamp(p.X, -lx, lx), p.Y, math.clamp(p.Z, -lz, lz))
			p = V3(p.X, math.max(p.Y, F:height(p.X, p.Z) + 1.3), p.Z)
			goal = goal.Rotation + p
			if (free < 1 or out) and (c.foe or self.mode ~= "duel") then
				goal = CFrame.lookAt(p, (self.mode == "duel" and c.me:Lerp(c.foe, 0.7) or at) + V3(0, 3, 0))
			end
		elseif self.mode ~= "menu" and self.mode ~= "march" then
			local p = goal.Position
			local r = flat(p).Magnitude
			local lim = Config.Arena.Radius + 1
			if r > lim then p = V3(p.X * lim / r, p.Y + (r - lim) * 0.35, p.Z * lim / r) end
			p = V3(p.X, math.max(p.Y, 1.2), p.Z)
			goal = goal.Rotation + p
			if c.foe and self.mode == "duel" and r > lim then goal = CFrame.lookAt(p, c.me:Lerp(c.foe, 0.7) + V3(0, 3.0, 0)) end
		end
		-- A wall can push the eye right inside a helmet. Track the fighters from
		-- above the shoulder as the available horizontal distance disappears.
		if self.mode == "duel" and c.me and c.foe then
			local reach = flat(goal.Position - c.me).Magnitude
			local close = math.clamp((7.5 - reach) / 4.5, 0, 1)
			if close > 0 then
				local delta = flat(c.foe - c.me)
				local eye = goal.Position + V3(0, close * 6.4, 0)
				local focus = c.me + delta * math.min(0.5, 5 / math.max(1, delta.Magnitude)) + V3(0, 3, 0)
				goal = goal.Rotation:Lerp(CFrame.lookAt(eye, focus).Rotation, close) + eye
				fov += 11 * close
			end
		end
		local u = self.snap and 1 or 1 - math.exp(-k * dt)
		self.snap = false
		self.cf = self.cf:Lerp(goal, u)
		self.fov = self.fov + (fov - self.fov) * u
	end
	self.kick = self.kick * math.exp(-7 * dt)
	self.shakeT = math.max(0, self.shakeT - dt * 2.4)
	local s = self.shakeT * self.shakeT
	local n = self.t * 24 + self.seed
	-- Integrate the damped spring exactly, even on a 100 ms phone frame.
	local omega = math.sqrt(420 - 13 * 13)
	local decay = math.exp(-13 * dt)
	local cosine, wave = math.cos(omega * dt), math.sin(omega * dt) / omega
	local pos, vel = self.push, self.pushV
	self.push = (pos * (cosine + 13 * wave) + vel * wave) * decay
	self.pushV = (vel * (cosine - 13 * wave) - pos * (420 * wave)) * decay
	local out = self.cf * CF(self.push)
	if s > 0.001 then
		out = out * CFrame.Angles(math.noise(n, 1) * 0.06 * s, math.noise(n, 2) * 0.06 * s, math.noise(n, 3) * 0.08 * s) * CF(math.noise(n, 4) * 0.9 * s, math.noise(n, 5) * 0.9 * s, 0)
	end
	self.cam.CFrame = out
	self.cam.Focus = CF(out.Position + out.LookVector * 14)
	self.cam.FieldOfView = self.fov - self.kick * 9
end

return Rig
