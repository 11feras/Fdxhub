-- OATHSTEEL: procedural animation. A pose says where the weapon and the feet are and how the trunk
-- turns; inverse kinematics puts arms and legs there. Every attack is a timeline whose impact key
-- sits exactly on the simulation's impact time, so what you see is what the server judges.
local Client = script.Parent
local Builder = require(Client.HeroBuilder)
local Weapons = require(Client.WeaponBuilder)
local Models = require(Client.Models)
local Ik = require(Client.Ik)
local Motion = require(Client.Motion)
local Shared = Client.Parent.Shared
local Heroes = require(Shared.Heroes)
local Config = require(Shared.Config)
local S = Config.State

local V3, CF, A, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local sin, cos, exp, clamp, pi = math.sin, math.cos, math.exp, math.clamp, math.pi
local ID = CF()

local Animator = {}
Animator.__index = Animator

-- weapon placement: grip position, blade direction, edge direction
local function W(px, py, pz, dx, dy, dz, ex, ey, ez)
	local up = V3(dx, dy, dz).Unit
	local e = V3(ex or 0, ey or 0, ez or -1)
	e = e - up * e:Dot(up)
	if e.Magnitude < 0.05 then e = V3(1, 0, 0) - up * up.X end
	local back = -e.Unit
	return CFrame.fromMatrix(V3(px, py, pz), up:Cross(back), up, back)
end

local FL, FR = V3(-0.45, 0, -0.75), V3(0.52, 0, 0.75)
local LHOME = CF(-0.75, 3.5, -0.6)
-- y hip height, tw whole body yaw, h hips, c chest, n head (degrees), w/l weapon bones, b body transform
local BASE = { y = -0.28, z = 0, tw = 0, h = V3(-2, -24, 0), c = V3(-5, 6, 0), n = V3(4, 16, 0), w = CF(0.8, 3.5, -0.8), l = LHOME, fl = FL, fr = FR, b = ID, off = 0 }

local function pose(base, o)
	local p = table.clone(base)
	for k, v in o or {} do p[k] = v end
	return p
end
-- a swung weapon travels round the body, not through it
local function round(a, b, u)
	local ra, rb = math.sqrt(a.X * a.X + a.Z * a.Z), math.sqrt(b.X * b.X + b.Z * b.Z)
	local y = a.Y + (b.Y - a.Y) * u
	if ra < 0.35 or rb < 0.35 then return V3(a.X + (b.X - a.X) * u, y, a.Z + (b.Z - a.Z) * u) end
	local from = math.atan2(a.X, -a.Z)
	local turn = (math.atan2(b.X, -b.Z) - from + pi) % (2 * pi) - pi
	local r, t = ra + (rb - ra) * u, from + turn * u
	return V3(sin(t) * r, y, -cos(t) * r)
end
local function carry(a, b, u, arc)
	local c = a:Lerp(b, u)
	return arc and CF(round(a.Position, b.Position, u)) * c.Rotation or c
end
-- u: how far the weapon is from a to b; uh and uc: the same for hips and chest, which run ahead of it in a strike
local function mix(a, b, u, uh, uc)
	uh, uc = uh or u, uc or u
	return {
		y = a.y + (b.y - a.y) * uh, z = a.z + (b.z - a.z) * uh, tw = a.tw + (b.tw - a.tw) * u, off = a.off + (b.off - a.off) * u,
		h = a.h:Lerp(b.h, uh), c = a.c:Lerp(b.c, uc), n = a.n:Lerp(b.n, uc), fl = a.fl:Lerp(b.fl, uh), fr = a.fr:Lerp(b.fr, uh),
		w = carry(a.w, b.w, u, b.arc), l = carry(a.l, b.l, u, b.arc), b = a.b:Lerp(b.b, u),
	}
end
local EASE = {
	lin = function(u) return u end,
	out = function(u) return 1 - (1 - u) ^ 3 end,
	["in"] = function(u) return u ^ 2.6 end,
	-- a blow: the hips turn first, then the shoulders, and the weapon is thrown last
	strike = function(u) return u ^ 2.6, 1 - (1 - u) ^ 2, u * u * (3 - 2 * u) end,
	io = function(u) return u * u * (3 - 2 * u) end,
}

---------------------------------------------------------------- guards (Top, Left, Right)
local function lh(x, y, z, yaw, pitch) return CF(x, y, z) * A(rad(pitch or 0), rad(yaw or 0), 0) end
local G = {
	sword2 = {
		{ w = W(0.28, 4.5, -0.8, 0.05, 0.92, 0.38, 0, 0.4, -1), c = V3(-3, -2, 0) },
		{ w = W(-0.4, 3.6, -1.05, -0.62, 0.76, -0.2, 0.3, 0, -1), c = V3(-6, 22, 0) },
		{ w = W(0.75, 3.5, -0.85, 0.52, 0.84, -0.15, -0.3, 0, -1), c = V3(-6, -8, 0) },
	},
	heavy2 = {
		{ w = W(0.3, 4.25, -0.75, 0.22, 0.75, 0.62, 0, 0.6, -0.75), c = V3(-2, -6, 0) },
		{ w = W(-0.32, 3.55, -1.0, -0.82, 0.55, 0.05, 0.3, 0, -1), c = V3(-6, 26, 0) },
		{ w = W(0.85, 3.3, -0.65, 0.78, 0.58, 0.2, -0.3, 0, -1), c = V3(-6, -12, 0) },
	},
	pole = {
		{ w = W(0.62, 4.75, 0.3, -0.3, 0.12, -0.95, 0, -1, 0), c = V3(-3, -14, 0) },
		{ w = W(0.3, 3.2, -0.3, -0.62, 0.6, -0.5, 0.4, 0, -1), c = V3(-6, 8, 0) },
		{ w = W(0.62, 3.25, -0.05, 0.12, 0.52, -0.84, -0.4, 0, -1), c = V3(-6, -14, 0) },
	},
	shield = {
		{ w = W(0.75, 4.75, -0.1, 0.05, 0.75, 0.65, 0, 0.6, -0.7), l = lh(-0.4, 4.75, -1.15, 8, 12), c = V3(-4, -4, 0) },
		{ w = W(0.7, 3.4, -0.75, -0.35, 0.85, -0.35, 0.3, 0, -1), l = lh(-0.8, 4.0, -0.95, 34), c = V3(-6, 2, 0) },
		{ w = W(1.0, 3.55, -0.35, 0.42, 0.88, -0.1, -0.3, 0, -1), l = lh(-0.2, 3.9, -1.25, -6), c = V3(-6, -16, 0) },
	},
	dual = {
		{ w = W(0.7, 4.45, -0.85, 0.1, 0.9, 0.1, 0, 0.1, -1), l = W(-0.6, 4.3, -0.95, -0.1, 0.9, 0.1, 0, 0.1, -1), c = V3(-6, 0, 0) },
		{ w = W(0.5, 3.4, -0.95, -0.1, 0.72, -0.65, 0, -0.7, -0.7), l = W(-0.95, 3.85, -0.8, -0.35, 0.8, -0.35, 0, -0.4, -0.9), c = V3(-8, 16, 0) },
		{ w = W(1.0, 3.85, -0.65, 0.35, 0.8, -0.35, 0, -0.4, -0.9), l = W(-0.45, 3.35, -1.1, 0.1, 0.72, -0.65, 0, -0.7, -0.7), c = V3(-8, -14, 0) },
	},
	sword1 = {
		{ w = W(0.5, 4.7, -0.95, -0.05, 0.25, -0.95, 0, -1, 0), l = lh(-0.7, 3.4, 0.35), c = V3(-3, -18, 0) },
		{ w = W(0.1, 3.7, -1.35, -0.3, 0.5, -0.8, 0.5, 0, -0.5), l = lh(-0.8, 3.3, 0.3), c = V3(-4, 0, 0) },
		{ w = W(0.75, 3.6, -1.2, 0.2, 0.48, -0.85, -0.5, 0, -0.5), l = lh(-0.7, 3.3, 0.35), c = V3(-4, -18, 0) },
	},
}
G.offhand = G.shield
local PISTOL_L = W(-0.8, 3.55, -0.7, 0.1, 0.55, -0.83, 0, 1, 0)

local function mirrorCF(c) -- reflect a weapon placement through the body's middle plane
	local p, u, l = c.Position, c.UpVector, c.LookVector
	return W(-p.X, p.Y, p.Z, -u.X, u.Y, u.Z, -l.X, l.Y, l.Z)
end

function Animator:guardPose(dir)
	local g = G[self.class][dir] or G[self.class][1]
	local p = pose(BASE, g)
	p.off = self.grip.off or 0
	if self.class == "offhand" then
		p.l = self.pistol and PISTOL_L or lh(-0.95, 3.75 + (dir == 1 and 0.5 or 0), -0.85)
	end
	return p
end

---------------------------------------------------------------- attacks
-- returns { {time, pose, ease}, ... }; time 0 is always the pose we came from
function Animator:attackKeys(m, dir, t, r)
	local cl, a = self.class, m.a
	local g = self:guardPose(dir)
	local two = self.grip.hands ~= 1 and self.grip.off ~= nil
	local pole = cl == "pole"
	local k = pole and 0.45 or 1 -- polearms stay close to the body, the shaft does the reaching
	local heavy = m.k ~= "light"
	local pw = heavy and 1 or 0.72
	local stepL, stepR = heavy and V3(-0.5, 0, 0.55) or V3(-0.45, 0, -1.05), heavy and V3(0.45, 0, -1.05) or V3(0.52, 0, 0.6)
	local cock, hit, fol
	local keys = {}
	local function add(time, p, e) keys[#keys + 1] = { time, p, e or "io" } end
	local function standard(slow)
		add(t * (slow or 0.5), cock, "out")
		local c2 = table.clone(cock)
		c2.c = c2.c * 1.12
		c2.y = c2.y - 0.06
		-- the step and the hips begin the blow while the shoulders are still wound up
		c2.h, c2.z = cock.h:Lerp(hit.h, 0.35), cock.z + (hit.z - cock.z) * 0.35
		if hit.fl.Y < 0.1 and hit.fr.Y < 0.1 then c2.fl, c2.fr = hit.fl, hit.fr end
		add(t * 0.78, c2, "lin")
		add(t, hit, "strike")
		add(t + 0.11, fol, "out")
		add(t + r * 0.5, fol, "lin")
		add(t + r, g, "io")
		self.through = fol
		self.back = pose(hit, { w = hit.w:Lerp(cock.w, 0.42), l = hit.l:Lerp(cock.l, 0.3), c = hit.c:Lerp(cock.c, 0.5), h = hit.h:Lerp(cock.h, 0.4), z = hit.z * 0.4, arc = hit.arc })
	end
	local useLeft = cl == "dual" and dir == 2

	if a == "swing" or a == "hook" or a == "cross" or a == "spin" or a == "sweep" then
		if dir == 1 and a == "swing" then
			cock = pose(g, { w = W(0.2, 5.3, (heavy and 0.3 or 0.1) * k, 0.05, heavy and 0.12 or 0.4, 0.9, 0, 1, -0.3), c = V3(17 * pw, -12, 0), h = V3(5, -28, 0), y = heavy and -0.12 or -0.2, n = V3(-10 * pw, 16, 0) })
			hit = pose(g, { w = W(0.05, 4.0, -1.75 * k, 0, 0.12, -1, 0, -1, 0), c = V3(-20 * pw, 10, 0), h = V3(-8, -4, 0), y = -0.5, fl = stepL, fr = stepR, z = -0.25 })
			fol = pose(g, { w = W(-0.2, 2.9, -1.3 * k, -0.12, -0.72, -0.68, 0, -0.7, 0.7), c = V3(-32 * pw, 16, 0), h = V3(-10, 0, 0), y = -0.72, fl = stepL, fr = stepR, z = -0.3 })
		else
			local s = dir == 2 and -1 or 1
			local b = heavy and 0.3 or 0.55 -- a heavy blow starts with the blade far behind the shoulder
			cock = pose(g, { w = s > 0 and W(1.05, 4.4, (heavy and 0.4 or 0.15) * k, 0.72, b, heavy and 0.85 or 0.62, -0.5, 0, -1) or W(-0.45, 4.35, (heavy and -0.35 or -0.55) * k, -0.78, b, heavy and 0.8 or 0.55, 0.5, 0, -1),
				c = V3(-2, -44 * s * pw, -6 * s), h = V3(-2, -24 - 16 * s * pw, 0), n = V3(2, 16 + 40 * s * pw, 0), y = heavy and -0.46 or -0.36, z = heavy and 0.12 or 0 })
			hit = pose(g, { w = W(0.12, 3.95, -1.72 * k, 0.05 * s, 0.08, -1, -s, -0.15, 0), c = V3(-10, 22 * s * pw, 3 * s), h = V3(-6, 8 * s, 0), n = V3(2, -14 * s, 0), y = -0.48, fl = stepL, fr = stepR, z = -0.25 })
			fol = pose(g, { w = s > 0 and W(-0.75, 3.3, -0.95 * k, -0.9, -0.32, -0.3, -0.2, -0.3, 1) or W(1.15, 3.35, -0.75 * k, 0.9, -0.3, -0.3, 0.2, -0.3, 1),
				c = V3(-13, 46 * s * pw, 6 * s), h = V3(-6, 20 * s, 0), n = V3(4, -34 * s * pw, 0), y = -0.58, fl = stepL, fr = stepR, z = -0.2 })
			hit.arc, fol.arc = true, true
			if useLeft then
				cock.w, cock.l = g.w, mirrorCF(W(1.0, 4.35, 0.15, 0.72, 0.55, 0.62, -0.5, 0, -1))
				hit.w, hit.l = W(0.75, 3.4, -0.4, 0.1, 0.7, -0.6), mirrorCF(W(0.12, 3.95, -1.72, 0.05, 0.08, -1, -1, -0.15, 0))
				fol.w, fol.l = hit.w, mirrorCF(W(-0.75, 3.3, -0.95, -0.9, -0.32, -0.3, -0.2, -0.3, 1))
			end
		end
		if a == "hook" then
			fol = pose(hit, { w = W(0.5, 3.4, -0.5 * k, 0.05, 0.3, -1, -1, 0, 0), c = V3(8, -26, 0), h = V3(4, -34, 0), y = -0.55, z = 0.1, fl = FL, fr = FR })
		elseif a == "cross" then
			cock = pose(g, { w = W(1.0, 4.9, -0.1, 0.5, 0.7, 0.5, -0.5, 0, -1), l = W(-1.0, 4.9, -0.1, -0.5, 0.7, 0.5, 0.5, 0, -1), c = V3(16, 0, 0), y = -0.15, h = V3(4, -8, 0), n = V3(-8, 6, 0) })
			hit = pose(g, { w = W(0.25, 4.0, -1.65, -0.35, 0, -0.94, -1, -0.4, 0), l = W(-0.25, 4.0, -1.65, 0.35, 0, -0.94, 1, -0.4, 0), c = V3(-24, 0, 0), h = V3(-10, -4, 0), y = -0.6, fl = stepL, fr = stepR, z = -0.35 })
			fol = pose(hit, { w = W(-0.55, 3.0, -1.1, -0.75, -0.55, -0.35, -0.3, -0.3, 1), l = W(0.55, 3.0, -1.1, 0.75, -0.55, -0.35, 0.3, -0.3, 1), c = V3(-34, 0, 0), y = -0.75 })
			if cl ~= "dual" then hit.l, cock.l, fol.l = g.l, g.l, g.l end
		elseif a == "spin" or a == "sweep" then
			local low = a == "sweep"
			local ws = low and W(0.75, 1.9, -0.95 * k, 0.75, -0.18, -0.62, -0.6, 0, -0.8) or W(0.85, 3.75, -1.0 * k, 0.62, 0.02, -0.78, -0.8, 0, -0.6)
			local ls = cl == "dual" and mirrorCF(ws) or g.l
			cock = pose(cock or g, { y = low and -1.15 or -0.45 })
			local s0 = pose(g, { w = ws, l = ls, tw = 60, y = low and -1.25 or -0.4, c = V3(low and -28 or -12, 8, 0), h = V3(-6, -10, 0), fl = V3(-0.5, 0, 0.4), fr = V3(0.5, 0, -0.5) })
			add(t * 0.42, cock, "out")
			add(t * 0.58, s0, "in")
			add(t, pose(s0, { tw = 350 }), "lin")
			add(t + 0.18, pose(s0, { tw = 420, y = low and -1.0 or -0.6 }), "out")
			add(t + r * 0.6, pose(s0, { tw = 405, y = -0.5 }), "io")
			add(t + r, pose(g, { tw = 360 }), "io")
			return keys
		end
		standard(heavy and 0.5 or 0.55)
	elseif a == "thrust" then
		local x = dir == 2 and -0.3 or 0.3
		local y = dir == 1 and 4.5 or 3.8
		cock = pose(g, { w = W(0.72, y - 0.1, pole and 0.75 or 0.45, x * -0.1, 0.03, -1, 0, -1, 0), c = V3(0, -36, 0), h = V3(0, -40, 0), n = V3(2, 58, 0), y = -0.5 })
		hit = pose(g, { w = W(0.15, y, pole and -0.95 or -1.95, x * -0.05, -0.02, -1, 0, -1, 0), c = V3(-16, 28, 0), h = V3(-8, 0, 0), n = V3(8, -16, 0), y = -0.62, z = -0.45, fl = V3(-0.4, 0, -1.6), fr = V3(0.5, 0, 0.9) })
		fol = pose(hit, { z = -0.5 })
		if two and not pole then cock.off, hit.off, fol.off = g.off, g.off, g.off end
		standard(0.55)
	elseif a == "butt" then
		cock = pose(g, { w = W(0.62, 4.0, -0.15 * k, 0.2, 0.7, 0.68, 0, 0, -1), c = V3(4, -30, 0), y = -0.4 })
		hit = pose(g, { w = W(0.0, 4.35, -1.55 * k - 0.1, 0.1, 0.45, 0.89, 0, 1, 0), c = V3(-14, 30, 0), h = V3(-6, 2, 0), y = -0.5, z = -0.3, fl = stepL, fr = stepR })
		if pole then hit.w = W(-0.15, 4.0, -0.9, 0.55, 0.4, 0.75, 0, 1, 0) hit.off = -1.0 end
		fol = pose(hit, { z = -0.15 })
		standard(0.5)
	elseif a == "slam" then
		cock = pose(g, { w = W(0.15, 5.6, 0.15 * k, 0, 0.35, 0.94, 0, 1, -0.3), l = cl == "dual" and W(-0.35, 5.5, 0.1, 0, 0.35, 0.94, 0, 1, -0.3) or g.l, c = V3(20, -6, 0), h = V3(8, -14, 0), y = -0.02, n = V3(-12, 8, 0) })
		hit = pose(g, { w = W(0.05, 3.0, -1.7 * k - 0.05, 0, -0.32, -0.95, 0, -1, 0), l = cl == "dual" and W(-0.35, 3.0, -1.7, 0, -0.32, -0.95, 0, -1, 0) or g.l, c = V3(-36, 6, 0), h = V3(-14, 0, 0), y = -0.95, z = -0.4, n = V3(22, 0, 0), fl = stepL, fr = stepR })
		fol = pose(hit, { y = -1.02 })
		standard(0.52)
	elseif a == "bash" then
		cock = pose(g, { w = W(0.8, 3.4, 0.0, 0.3, 0.9, 0.3), c = V3(4, -28, 0), h = V3(2, -34, 0), y = -0.55 })
		hit = pose(g, { w = W(0.7, 3.3, -0.35, 0.35, 0.85, 0.4), c = V3(-22, 44, -8), h = V3(-14, 24, 0), n = V3(16, -50, 0), y = -0.62, z = -0.75, fl = V3(-0.5, 0, 0.7), fr = V3(0.35, 0, -1.35) })
		fol = pose(hit, { z = -0.6 })
		standard(0.55)
	elseif a == "shieldbash" or a == "shieldslam" or a == "palm" then
		local high = a == "shieldslam"
		local lw = cl == "dual"
		cock = pose(g, { l = high and lh(-0.2, 5.5, -0.7, 0, 25) or lw and W(-0.7, 4.2, -0.2, -0.2, 0.8, 0.3) or lh(-0.7, 4.1, -0.35, 24), w = lw and W(0.7, 4.2, -0.2, 0.2, 0.8, 0.3) or W(1.0, 3.5, 0.1, 0.4, 0.9, 0.2), c = V3(high and 16 or 2, 26, 0), y = high and -0.05 or -0.45 })
		hit = pose(g, { l = high and lh(-0.1, 2.3, -1.9, 0, -58) or lw and W(-0.4, 4.3, -1.8, -0.25, 0.95, -0.1) or lh(0, 4.25, -2.0, 0), w = lw and W(0.4, 4.3, -1.8, 0.25, 0.95, -0.1) or W(1.05, 3.4, 0.1, 0.45, 0.85, 0.3), c = V3(high and -34 or -14, -24, 0), h = V3(-10, -30, 0), n = V3(10, 48, 0), y = high and -0.95 or -0.55, z = -0.55, fl = V3(-0.45, 0, -1.45), fr = V3(0.5, 0, 0.7) })
		if cl == "sword1" then hit.w = W(0.3, 4.2, -1.6, 0, 0.1, -1, 0, -1, 0) cock.w = W(0.6, 3.8, -0.3, 0, 0.2, -1, 0, -1, 0) hit.l = g.l cock.l = g.l end
		if two then hit.off = 0 cock.off = 0 end
		fol = pose(hit, { z = -0.45 })
		standard(0.55)
	elseif a == "kick" then
		cock = pose(g, { fr = V3(0.3, 1.9, -0.55), c = V3(4, 14, 0), h = V3(8, -8, 0), y = -0.15 })
		hit = pose(g, { fr = V3(0.12, 2.55, -2.35), c = V3(10, 26, 0), h = V3(22, 6, 0), n = V3(-14, -10, 0), y = -0.12, z = 0.12 })
		fol = pose(hit, { fr = V3(0.2, 1.7, -1.4) })
		standard(0.6)
	elseif a == "headbutt" then
		cock = pose(g, { c = V3(24, 0, 0), h = V3(8, -10, 0), n = V3(16, 0, 0), y = -0.4 })
		hit = pose(g, { c = V3(-46, 0, 0), h = V3(-24, 0, 0), n = V3(-26, 0, 0), y = -0.75, z = -0.8, fl = V3(-0.45, 0, 0.8), fr = V3(0.4, 0, -1.2) })
		fol = pose(hit, { n = V3(10, 0, 0), z = -0.7 })
		standard(0.5)
	elseif a == "whip" then
		cock = pose(g, { l = lh(-1.25, 5.3, 0.35, 0, -50), c = V3(6, 36, 0), n = V3(0, -20, 0) })
		hit = pose(g, { l = lh(-0.35, 4.6, -1.85, 0, 86), c = V3(-14, -26, 0), n = V3(6, 38, 0), y = -0.5, fl = V3(-0.45, 0, -1.4) })
		fol = pose(hit, { l = lh(0.4, 3.9, -1.5, 40, 60) })
		standard(0.6)
	elseif a == "throw" then
		cock = pose(g, { w = W(1.05, 5.0, 0.75, -0.05, 0.12, -1, 0, -1, 0), off = 0, l = lh(-0.6, 4.7, -1.6), c = V3(10, -42, 0), h = V3(6, -38, 0), n = V3(-4, 66, 0), y = -0.3 })
		hit = pose(g, { w = W(0.45, 4.9, -1.75, 0, 0.02, -1, 0, -1, 0), off = 0, l = lh(-1.0, 3.6, 0.2), c = V3(-20, 34, 0), h = V3(-8, 6, 0), n = V3(10, -20, 0), y = -0.5, fl = V3(-0.4, 0, -1.5), z = -0.3 })
		fol = pose(hit, { w = W(0.0, 3.4, -1.6, 0, -0.3, -1, 0, -1, 0) })
		standard(0.62)
	elseif a == "shoot" then
		cock = pose(g, { l = W(-0.4, 4.5, -1.35, 0.02, 0.35, -0.95, 0, 1, 0), w = W(1.1, 3.2, 0.2, 0.5, -0.4, 0.7), c = V3(2, -34, 0), h = V3(0, -36, 0), n = V3(0, 62, 0) })
		hit = pose(cock, { l = W(-0.32, 4.62, -1.85, 0.01, 0, -1, 0, 1, 0) })
		fol = pose(cock, { l = W(-0.36, 4.95, -1.4, 0, 0.7, -0.72, 0, 1, 0.3), c = V3(10, -28, 0) })
		add(t * 0.4, cock, "out")
		add(t * 0.6, hit, "io")
		add(t, hit, "lin")
		add(t + 0.07, fol, "out")
		add(t + r * 0.6, cock, "io")
		add(t + r, g, "io")
		return keys
	elseif a == "draw" then
		cock = pose(g, { w = W(-0.5, 3.35, -0.45, -0.3, -0.08, 0.95, 0, -1, 0), off = 0.05, c = V3(-14, 34, 0), h = V3(-6, 6, 0), n = V3(10, -28, 0), y = -0.72, fr = V3(0.45, 0, -0.9), fl = V3(-0.5, 0, 0.9) })
		hit = pose(g, { w = W(0.45, 4.05, -1.75, 0.3, 0.1, -0.95, 1, 0.2, 0), off = 0, l = lh(-0.9, 3.4, 0.35), c = V3(-10, -14, 0), h = V3(-6, -10, 0), n = V3(6, 18, 0), y = -0.7, z = -0.5, fr = V3(0.4, 0, -1.6), fl = V3(-0.5, 0, 0.9) })
		fol = pose(hit, { w = W(1.35, 4.6, -0.65, 0.75, 0.6, 0.15, 0.3, 0.3, 1), c = V3(-4, -44, 0), n = V3(2, 48, 0) })
		standard(0.4)
	else
		cock, hit, fol = g, g, g
		standard()
	end
	return keys
end

---------------------------------------------------------------- stances, reactions, set pieces
function Animator:stancePose(id, dir)
	local g = self:guardPose(dir)
	if id == "Gate" then
		return pose(g, { l = lh(0, 3.35, -1.35), w = W(0.95, 3.3, -0.2, 0.3, 0.9, 0.2), c = V3(-16, 0, 0), y = -0.85, n = V3(12, 16, 0) })
	elseif id == "HalfSword" then
		return pose(g, { w = W(0.62, 3.45, 0.0, -0.32, 0.2, -0.93, 0, -1, 0), off = 1.7, c = V3(-10, -12, 0), y = -0.5 })
	elseif id == "Sheathed" then
		return pose(g, { w = W(-0.5, 3.35, -0.45, -0.3, -0.08, 0.95, 0, -1, 0), off = 0.05, c = V3(-16, 26, 0), h = V3(-6, 0, 0), n = V3(12, -20, 0), y = -0.75, fr = V3(0.45, 0, -0.9), fl = V3(-0.5, 0, 0.95) })
	elseif id == "Open" then
		return pose(g, { w = W(0.35, 4.0, -1.0, 0, 0.12, -1, 0, -1, 0), c = V3(-12, -8, 0), y = -0.6 })
	elseif id == "Cloud" then
		return pose(g, { w = W(0.55, 5.05, 0.3, -1, 0.12, 0, 0, 0, -1), off = 1.4, fr = V3(0.3, 1.55 + sin(os.clock() * 3) * 0.06, -0.5), fl = V3(-0.1, 0, 0), y = 0.02 + sin(os.clock() * 3) * 0.05, h = V3(2, -10, -4), c = V3(-2, 0, 4), n = V3(4, 8, -6) })
	elseif id == "Full" then
		-- the plain full guard: everything the hero holds comes in front of the body, knees low
		local cl = self.class
		local p = pose(g, { y = -0.72, c = V3(-12, 0, 0), h = V3(-6, -10, 0), n = V3(10, 8, 0), fl = V3(-0.62, 0, -0.7), fr = V3(0.66, 0, 0.7) })
		if cl == "shield" then p.l, p.w = lh(-0.12, 3.75, -1.3), W(1.0, 3.5, -0.3, 0.25, 0.92, -0.3)
		elseif cl == "dual" then p.off, p.w, p.l = 0, W(0.75, 3.3, -1.15, -0.62, 0.78, -0.12), W(-0.75, 3.3, -1.25, 0.62, 0.78, -0.12)
		elseif cl == "offhand" then p.w = W(0.72, 3.25, -1.15, -0.5, 0.86, -0.1) p.l = self.pistol and W(-0.62, 3.5, -1.2, 0.45, 0.88, -0.1, 0, 0, -1) or lh(-0.45, 3.8, -1.2)
		elseif cl == "pole" then p.w = W(0.72, 3.3, -1.1, -0.42, 0.9, -0.1)
		else p.w = W(0.62, 3.25, -1.15, -0.5, 0.86, -0.1) end
		return p
	elseif id == "Shade" then
		return pose(g, { y = -1.05, c = V3(-30, 0, 0), n = V3(26, 14, 0), w = W(0.95, 3.0, 0.2, 0.3, -0.2, 0.9), l = W(-0.6, 3.1, -1.1, 0.3, 0.6, -0.7), fl = V3(-0.6, 0, -1.0), fr = V3(0.65, 0, 0.9) })
	end
	return g
end

-- a body rolled up into a ball and turned around its middle, step 1 to 6 of a whole turn
-- (RISE says how high its middle is, step by step, so it always touches the ground)
local BALL = V3(0, 1.25, -0.9)
local RISE = { back = { 1.05, 1.45, 1.04, 1.25, 1.65, 1.64 }, ahead = { 1.41, 1.79, 1.22, 1.11, 1.4, 1.24 } }
local function rolled(i, back) return CF(0, (back and RISE.back or RISE.ahead)[i], -0.35) * A(rad((i * 55 - 20) * (back and 1 or -1)), 0, 0) * CF(-BALL) end
local LIE = CF(0, 0.52, 0.6) * A(rad(86), 0, 0)
local PRONE = CF(0, 0.55, -0.6) * A(rad(-84), 0, 0)

function Animator:reactionKeys(st, s)
	local g = self:guardPose(s.guard)
	local L = math.max(s.len, 0.2)
	local dir = self.hitDir or 1
	local side = dir == 2 and 1 or dir == 3 and -1 or 0
	local loose = W(1.15, 3.2, -0.1, 0.55, 0.2, -0.7)
	if st == S.Dodge then
		local sd = self.dodgeSide or 0
		local lean = pose(g, { y = -0.75, h = V3(-6 - 6 * (1 - math.abs(sd)), -24, -20 * sd), c = V3(-14, 6, -10 * sd), n = V3(12, 16, 10 * sd), fl = V3(-0.75 + sd * 0.3, 0, -0.5), fr = V3(0.75 + sd * 0.3, 0, 0.5) })
		return { { 0.12, lean, "out" }, { 0.34, pose(lean, { y = -0.55 }), "lin" }, { L, g, "io" } }
	elseif st == S.Roll then
		-- down into a ball, once over the shoulder, and up again on one knee before the guard is back
		local wall, pole = self.class == "shield", self.class == "pole"
		local ball = pose(g, { y = -2.02, z = 0, h = V3(-24, 0, 0), c = V3(-64, 0, 0), n = V3(-50, 0, 0), off = 0,
			w = pole and W(0.95, 3.0, -0.35, 0.96, 0.12, -0.25, 0, 0, -1) or W(1.0, 3.05, -0.4, 0.9, 0.3, -0.3, 0, 0, -1), l = wall and lh(-0.7, 3.2, -0.75, 40) or lh(-0.85, 3.0, -0.8), fl = V3(-0.34, 0.72, -0.72), fr = V3(0.34, 0.66, -0.6) })
		local crouch = pose(g, { y = -1.35, h = V3(-14, -8, 0), c = V3(-40, 0, 0), n = V3(18, 6, 0), off = 0, w = W(1.15, 2.6, -0.5, 0.75, 0.35, -0.5, 0, 0, -1), l = lh(-0.95, 2.5, -0.95), fl = V3(-0.5, 0, -0.55), fr = V3(0.5, 0, 0.6) })
		local keys = { { 0.1, crouch, "out" } }
		-- the whole turn in short steps, so the body goes round on a circle
		for i, at in { 0.17, 0.25, 0.33, 0.41, 0.5, 0.6 } do keys[#keys + 1] = { at, pose(ball, { b = rolled(i, self.rollBack) }), "lin" } end
		keys[#keys + 1] = { 0.7, pose(crouch, { y = -1.6 }), "lin" }
		keys[#keys + 1] = { L * 0.68, pose(crouch, { y = -1.15, c = V3(-26, 4, 0), w = g.w:Lerp(crouch.w, 0.5) }), "io" }
		keys[#keys + 1] = { L, g, "io" }
		return keys
	elseif st == S.Stagger then
		local r = pose(g, { c = V3(side == 0 and -34 or -6, 40 * side, 14 * side), h = V3(4, -24 + 14 * side, 0), n = V3(side == 0 and -24 or -6, 30 * side, 16 * side), w = loose, off = 0, y = -0.5, z = 0.3, fr = V3(0.6, 0, 1.2) })
		return { { 0.07, r, "out" }, { L * 0.45, pose(r, { y = -0.62, c = r.c * 0.7 }), "io" }, { L, g, "io" } }
	elseif st == S.Recoil then
		local r = pose(g, { w = CF(0.25, 0.65, 0.55) * g.w.Rotation + g.w.Position, c = g.c + V3(12, -12, 0), y = -0.3, z = 0.18 })
		return { { 0.06, r, "out" }, { L * 0.5, r, "lin" }, { L, g, "io" } }
	elseif st == S.Parried then
		-- the weapon is beaten away, the body follows it, then sags before it finds its feet again
		local r = pose(g, { w = W(1.4, 5.0, 0.2, 0.75, 0.55, 0.6), off = 0, l = lh(-1.35, 4.0, 0), c = V3(20, -46, -10), h = V3(12, -42, 0), n = V3(-10, 42, 0), y = -0.45, z = 0.5, fr = V3(0.75, 0, 1.5) })
		local sag = pose(g, { w = W(1.3, 2.7, -0.5, 0.5, -0.45, -0.75), off = 0, l = lh(-1.1, 3.1, -0.3), c = V3(-20, -14, 6), h = V3(-6, -30, 0), n = V3(-6, 24, 0), y = -0.85, z = 0.3, fr = V3(0.7, 0, 1.2) })
		return { { 0.08, r, "out" }, { L * 0.34, pose(r, { y = -0.6, c = V3(10, -40, -8) }), "io" }, { L * 0.68, sag, "io" }, { L, g, "io" } }
	elseif st == S.Grab or st == S.Holding then
		-- the left arm, or the shield on it, is driven into the enemy's chest with the whole body behind it;
		-- the weapon hangs back
		local wall = self.class == "shield"
		local reach = pose(g, { l = wall and lh(-0.15, 4.2, -2.6, 4, -6) or lh(-0.1, 4.3, -3.0, 0, 60), off = 0, w = W(1.15, 3.0, 0.45, 0.45, 0.35, 0.8), c = V3(-20, -34, 0), h = V3(-14, -30, 0), n = V3(12, 56, 0), y = -0.62, z = -0.75, fl = V3(-0.4, 0, -1.75), fr = V3(0.5, 0, 1.25) })
		if st == S.Holding then
			local hold = pose(reach, { l = reach.l + V3(0, 0, 0.35), c = V3(-12, -28, 0), y = -0.52, z = -0.5 })
			return { { 0.07, reach, "out" }, { 0.3, hold, "io" }, { L, pose(hold, { y = -0.56 }), "lin" } }
		end
		local hand = s.wind and s.wind > 0 and s.wind or Config.Combat.GrabTime -- the moment it arrives
		local coil = pose(g, { l = wall and lh(-0.7, 4.1, -0.65, 26) or lh(-0.75, 4.3, -0.2), off = 0, w = W(1.05, 3.1, 0.3, 0.45, 0.6, 0.6), c = V3(-6, 24, 0), h = V3(-6, 4, 0), n = V3(4, -10, 0), y = -0.55, z = 0.1 })
		return { { hand * 0.42, coil, "out" }, { hand, reach, "in" }, { hand + 0.16, pose(reach, { y = -0.7 }), "out" }, { L * 0.86, pose(reach, { l = lh(-0.6, 4.0, -1.2), c = V3(-12, -10, 0), z = -0.3 }), "io" }, { L, g, "io" } }
	elseif st == S.Held then
		-- the shove throws both arms open and the head back; then the fighter fights for balance
		local open = pose(g, { c = V3(32, 14, -6), h = V3(12, -10, 0), n = V3(26, -6, 0), w = W(1.6, 4.7, 0.35, 0.55, 0.8, 0.3), l = lh(-1.65, 4.3, 0.1), off = 0, y = -0.42, z = 0.55, fl = V3(-0.55, 0, -0.45), fr = V3(0.65, 0, 1.35) })
		local sway = pose(open, { c = V3(16, 4, 7), h = V3(6, -16, 0), n = V3(10, 6, 0), w = W(1.45, 3.7, 0.2, 0.7, 0.35, 0.35), l = lh(-1.5, 3.6, 0.1), y = -0.6, z = 0.4 })
		return { { 0.09, open, "out" }, { 0.34, pose(open, { c = V3(24, 10, -3), y = -0.5 }), "io" }, { 0.62, sway, "io" }, { L, pose(sway, { c = V3(10, 2, -5) }), "io" } }
	elseif st == S.Thrown then
		local r = pose(g, { c = V3(26, 0, 0), h = V3(18, 0, 0), n = V3(-14, 0, 0), w = W(1.4, 4.2, 0.4, 0.8, 0.3, 0.2), l = lh(-1.4, 4.2, 0.3), off = 0, y = -0.6, fl = V3(-0.4, 0.2, -1.1), fr = V3(0.5, 0, 0.9) })
		return { { 0.1, r, "out" }, { L * 0.5, pose(r, { fl = V3(-0.4, 0, 1.0), fr = V3(0.5, 0.2, -1.0) }), "io" }, { L * 0.85, r, "io" }, { L, g, "io" } }
	elseif st == S.Down then
		local lie = pose(g, { b = LIE, y = -0.1, h = V3(), c = V3(4, 0, 0), n = V3(-10, 0, 0), w = W(1.7, 3.6, 0.2, 0.7, 0.6, 0), l = lh(-1.6, 3.4, 0.2), off = 0, fl = V3(-0.5, 0.5, -0.7), fr = V3(0.5, 0.05, 0) })
		local kneel = pose(g, { y = -1.5, c = V3(-26, 0, 0), fl = V3(-0.4, 0, -0.8), fr = V3(0.45, 0.1, 1.2) })
		return { { 0.2, lie, "in" }, { L * 0.5, lie, "lin" }, { L * 0.78, kneel, "io" }, { L, g, "io" } }
	elseif st == S.Wrath then
		local r = pose(g, { w = W(1.5, 4.6, -0.3, 0.6, 0.8, 0), l = lh(-1.5, 4.5, -0.3), off = 0, c = V3(20, 0, 0), h = V3(6, 0, 0), n = V3(22, 0, 0), y = -0.35, fl = V3(-0.8, 0, -0.3), fr = V3(0.8, 0, 0.4) })
		return { { 0.14, pose(g, { y = -0.9, c = V3(-30, 0, 0) }), "out" }, { 0.26, r, "out" }, { L, pose(r, { y = -0.3 }), "lin" } }
	elseif st == S.Revive then
		-- down on one knee, the weapon planted, the free hand pulling the friend up
		local kneel = pose(g, { y = -1.62, h = V3(-8, 0, 0), c = V3(-34, -18, 0), n = V3(-18, 10, 0), w = W(1.25, 2.1, -0.4, 0.25, 0.9, 0.2), l = lh(-0.35, 1.7, -1.7, 0, 20), off = 0, fl = V3(-0.45, 0, -1.0), fr = V3(0.5, 0.1, 1.15) })
		local pull = pose(kneel, { c = V3(-20, -26, 0), l = lh(-0.45, 2.3, -1.4, 0, 30), y = -1.45 })
		return { { 0.28, kneel, "out" }, { L * 0.4, pose(kneel, { c = V3(-38, -14, 0) }), "io" }, { L * 0.62, pull, "io" }, { L * 0.82, kneel, "io" }, { L - 0.2, pull, "in" }, { L, g, "io" } }
	elseif st == S.Take then
		-- down on one knee, both hands at the thing, and up with it at the end
		local kneel = pose(g, { y = -1.5, h = V3(-10, 0, 0), c = V3(-32, 10, 0), n = V3(-8, 0, 0), w = W(1.05, 2.0, -0.9, 0.3, -0.35, -0.85), l = lh(-0.45, 2.6, -1.7, 0, 20), off = 0, fl = V3(-0.45, 0, -1.0), fr = V3(0.5, 0.1, 1.15) })
		local work = pose(kneel, { c = V3(-26, -10, 0), l = lh(-0.25, 3.0, -1.8, 0, 30), y = -1.38 })
		local keys = { { 0.24, kneel, "out" } }
		for i = 1, math.floor((L - 0.6) / 0.4) do keys[#keys + 1] = { 0.24 + i * 0.4, i % 2 == 1 and work or kneel, "io" } end
		keys[#keys + 1] = { L - 0.16, pose(work, { y = -0.8, c = V3(-8, -6, 0) }), "in" }
		keys[#keys + 1] = { L, g, "io" }
		return keys
	elseif st == S.Cast then
		-- the free arm goes up like a commander's, then points the way
		local up = pose(g, { l = lh(-0.75, 6.4, -0.3, 0, -70), w = W(1.15, 3.2, 0.1, 0.45, 0.4, 0.75), off = 0, c = V3(12, 14, 0), h = V3(4, -8, 0), n = V3(14, 0, 0), y = -0.12 })
		local point = pose(g, { l = lh(-0.35, 4.9, -2.2, 0, 60), w = W(1.15, 3.1, 0.2, 0.45, 0.4, 0.75), off = 0, c = V3(-10, -26, 0), h = V3(-4, -20, 0), n = V3(4, 30, 0), y = -0.4, fl = V3(-0.45, 0, -1.2), fr = V3(0.5, 0, 0.9) })
		return { { L * 0.36, up, "out" }, { L * 0.62, point, "in" }, { L * 0.8, pose(point, { y = -0.44 }), "lin" }, { L, g, "io" } }
	elseif st == S.Dead then
		if self.wasExecuted then
			return { { 0.4, pose(g, { b = PRONE, y = -0.1, h = V3(), c = V3(0, 10, 0), n = V3(0, 40, 0), w = W(1.5, 4.4, -0.2, 0.6, 0.7, 0), l = lh(-1.3, 3.2, 0), off = 0, fl = V3(-0.5, 0, 0), fr = V3(0.4, 0.3, 0.3) }), "io" } }
		end
		local knees = pose(g, { y = -1.75, c = V3(-12, 14, 6), n = V3(-28, 0, 10), w = W(1.2, 1.8, -0.2, 0.5, -0.5, -0.6), l = lh(-1.0, 2.2, -0.1), off = 0, fl = V3(-0.45, 0.1, 1.0), fr = V3(0.45, 0.1, 1.1) })
		local down = pose(g, { b = LIE * A(0, rad(12), 0), y = -0.1, h = V3(), c = V3(6, 10, 0), n = V3(-6, 40, 0), w = W(1.9, 3.4, 0.3, 0.8, 0.2, 0), l = lh(-1.7, 4.1, 0.3), off = 0, fl = V3(-0.7, 0, 0), fr = V3(0.4, 0.8, -0.6) })
		if dir == 1 then return { { 0.45, knees, "in" }, { 0.85, knees, "lin" }, { 1.3, down, "in" } } end
		return { { 0.12, pose(g, { c = V3(16, 50 * side, 0), z = 0.4, y = -0.4, off = 0, w = loose }), "out" }, { 0.75, down, "in" } }
	end
	return { { math.min(0.15, L), g, "io" } }
end

-- Finishers: short scripts of named beats. T top, R right, L left, P thrust, K kick, S slam, X spin, G gun
local EXEC = {
	-- Alternate finishes for the four weapon families.
	sweep = { { 0.48, "K" }, { 1.22, "L" }, { 2.03, "X" } },
	anvil = { { 0.52, "U" }, { 1.3, "X" }, { 2.12, "S" } },
	bind = { { 0.48, "P" }, { 1.18, "U" }, { 2.02, "T" } },
	scissor = { { 0.5, "L" }, { 1.25, "K" }, { 2.08, "C" } },
	hammer = { { 0.55, "K" }, { 1.25, "R" }, { 2.1, "S" } },
	ignite = { { 0.5, "L" }, { 1.0, "P" }, { 2.0, "X" } },
	gate = { { 0.5, "B" }, { 1.1, "B" }, { 2.0, "S" } },
	thrust = { { 0.5, "R" }, { 1.1, "U" }, { 2.0, "P" } },
	cleave = { { 0.5, "L" }, { 1.0, "R" }, { 2.05, "T" } },
	dual = { { 0.4, "R" }, { 0.7, "L" }, { 1.0, "R" }, { 1.9, "C" } },
	staff = { { 0.4, "U" }, { 0.9, "X" }, { 2.0, "S" } },
	impale = { { 0.6, "P" }, { 1.2, "K" }, { 2.1, "P" } },
	iai = { { 0.9, "D" }, { 2.0, "D" } },
	spin = { { 0.5, "P" }, { 1.1, "X" }, { 2.0, "X" } },
	crush = { { 0.5, "H" }, { 1.2, "K" }, { 2.1, "S" } },
	pillar = { { 0.45, "X" }, { 1.0, "K" }, { 2.15, "S" } },
	pistol = { { 0.45, "R" }, { 1.0, "K" }, { 2.1, "G" } },
}
local BEAT = { T = { "swing", 1 }, R = { "swing", 3 }, L = { "swing", 2 }, P = { "thrust", 1 }, K = { "kick", 1 }, S = { "slam", 1 }, X = { "spin", 3 }, B = { "shieldbash", 1 }, U = { "butt", 1 }, C = { "cross", 1 }, D = { "draw", 1 }, H = { "headbutt", 1 }, G = { "shoot", 1 } }
Animator.ExecBeats = EXEC
local ALTERNATE = {
	hammer = "anvil", ignite = "sweep", gate = "bind", thrust = "sweep", cleave = "bind",
	dual = "scissor", staff = "anvil", impale = "bind", iai = "sweep", spin = "bind",
	crush = "anvil", pillar = "bind", pistol = "sweep",
}
function Animator.finish(style, alternate)
	return alternate and ALTERNATE[style] or style
end

function Animator:executeKeys(style, len)
	local keys, last = {}, 0
	for _, b in EXEC[style] or EXEC.cleave do
		local at, beat = b[1], BEAT[b[2]]
		local span = at - last
		local part = self:attackKeys({ k = "heavy", a = beat[1] }, beat[2], span, 0.5)
		for i, k in part do
			if k[1] <= span + 0.2 then
				if beat[1] == "spin" and k[2].tw >= 360 then k[2].tw = k[2].tw - 360 end
				keys[#keys + 1] = { last + k[1], k[2], k[3] }
			end
		end
		last = at + 0.2
	end
	local g = self:guardPose(1)
	keys[#keys + 1] = { len - 0.35, pose(g, { w = W(1.05, 3.2, -0.2, 0.5, -0.6, -0.5), off = 0, c = V3(4, 0, 0), y = -0.12 }), "io" }
	keys[#keys + 1] = { len, g, "io" }
	return keys
end

function Animator:executedKeys(style, len)
	local g = self:guardPose(1)
	local keys = {}
	local beats = EXEC[style] or EXEC.cleave
	for i, b in beats do
		local s = i % 2 == 0 and 1 or -1
		local lastOne = i == #beats
		local low = i >= #beats - 1
		if lastOne then
			keys[#keys + 1] = { b[1] + 0.02, pose(g, { y = -1.75, c = V3(-10, 0, 0), n = V3(10, 0, 0), w = W(1.2, 1.9, 0, 0.4, -0.5, -0.6), l = lh(-1.1, 2.1, 0), off = 0, fl = V3(-0.45, 0.1, 1.0), fr = V3(0.45, 0.1, 1.1) }), "lin" }
			keys[#keys + 1] = { b[1] + 0.45, pose(g, { b = PRONE, y = -0.1, h = V3(), c = V3(0, 10, 0), n = V3(0, 40, 0), w = W(1.5, 4.4, -0.2, 0.6, 0.7, 0), l = lh(-1.3, 3.2, 0), off = 0, fl = V3(-0.5, 0, 0), fr = V3(0.4, 0.3, 0.3) }), "in" }
		else
			local p = pose(g, { y = low and -0.9 or -0.4, c = V3(low and -36 or 16, 36 * s, 10 * s), n = V3(low and -20 or 14, 26 * s, 0), w = W(1.3, 3.0, 0.1, 0.6, -0.2, -0.5), l = lh(-1.2, 3.2, 0), off = 0, z = 0.25, fr = V3(0.6, 0, 1.2) })
			keys[#keys + 1] = { b[1] + 0.08, p, "out" }
			keys[#keys + 1] = { b[1] + 0.35, pose(p, { c = p.c * 0.6 }), "io" }
			if low then keys[#keys + 1] = { b[1] + 0.6, pose(g, { y = -1.75, c = V3(-10, 0, 0), n = V3(-20, 0, 0), w = W(1.2, 1.9, 0, 0.4, -0.5, -0.6), l = lh(-1.1, 2.1, 0), off = 0, fl = V3(-0.45, 0.1, 1.0), fr = V3(0.45, 0.1, 1.1) }), "in" } end
		end
	end
	return keys
end

---------------------------------------------------------------- rig
-- detail: true shows the hero in full detail from the start
function Animator.new(heroId, skin, parent, detail)
	local hero = Heroes.ById[heroId]
	local grip = Weapons.Grip[hero.weapon]
	local model, w, apply, extra, swap = Models.build(heroId, skin, detail)
	local dim = Models.Dim
	if not model then
		-- no real model here: the simple body, whose fists sit at the end of the forearm
		model, w, dim = Builder.build(heroId, skin), {}, Builder.Dim
		for _, b in Builder.Bones do w[b] = model.PrimaryPart[b] end
		extra = { canopy = {} }
		if hero.weapon == "umbrella" then
			for _, p in model:GetChildren() do
				local j = p:FindFirstChildOfClass("Weld")
				if j and j.Part0 and j.Part0.Name == "WeapL" then table.insert(extra.canopy, p) end
			end
		end
	end
	local self = setmetatable({
		model = model, root = model.PrimaryPart, hero = hero, grip = grip, class = grip.class, m = Motion.new(grip.class), scale = model:GetAttribute("Scale"), D = dim, w = w, apply = apply, extra = extra, swap = swap,
		pistol = hero.weapon == "cutlasspistol", seq = -1, phase = 0, cape = { 0, 0, 0 }, capeV = { 0, 0, 0 }, twists = {}, vel = V3(), freeze = 0, late = 0, bulk = (Builder.Looks[heroId].bulk or 1),
	}, Animator)
	self.cur = self:guardPose(1)
	model.Parent = parent
	self:solve(self.cur)
	return self
end

function Animator:solve(p)
	Ik.solve(self, p)
	if self.apply then self.apply() end
end

-- full detail for a fighter close to the camera, the light body for the others
function Animator:detail(on)
	if self.swap then self.swap(on) end
end

function Animator:hitstop(t)
	self.freeze = math.max(self.freeze, t)
end
-- something struck the body, or the guard: to is the way of the blow in the world, power 1 a heavy one
function Animator:shove(to, power, dir, guarded)
	Motion.shove(self.m, self.root.CFrame:VectorToObjectSpace(to), power, dir == 2 and 1 or dir == 3 and -1 or 0, guarded)
end
-- the guard catches a blow; hard: it is thrown back
function Animator:meet(dir, hard)
	Motion.meet(self.m, dir == 2 and -1 or dir == 3 and 1 or 0, hard and 1 or 0.55, self.class == "shield")
end
-- the swing under way struck a guard: the weapon springs back where it came from instead of passing through
function Animator:bounce()
	if self.st ~= S.Attack or not self.keys then return end
	for _, k in self.keys do
		if k[2] == self.through then k[2] = self.back end
	end
end
-- the blow that ends this fighter; the body falls with it, also when the news comes a moment after the fall began
function Animator:slain(to, power)
	self.blow, self.force = to, power
	local d = self.m.doll
	if d and d.age < 0.2 then Motion.knock(d, to, power * 0.6) end
end

-- s: st, t, len, wind, seq, move (hero move table), dir, guard, stance (id), running, winded, fell
function Animator:update(dt, s, cf)
	local last = self.root.CFrame
	self.root.CFrame = cf
	if dt > 0 then
		local v = cf:VectorToObjectSpace((cf.Position - last.Position) / dt)
		if v.Magnitude > 60 then v = V3() end
		self.vel = self.vel:Lerp(v, 1 - exp(-10 * dt))
	end
	-- a stop on contact: the picture stands still, then catches up with the fight instead of jumping
	if self.freeze > 0 then
		self.freeze, self.late = self.freeze - dt, math.min(self.late + dt, 0.3)
		return
	end
	if self.late > 0 then
		if s.seq ~= self.seq then self.late = math.min(self.late, 0.06) end
		s = setmetatable({ t = math.max(0, s.t - self.late) }, { __index = s })
		self.late = self.late * exp(-9 * dt) - 0.002
	end
	local v = self.vel
	local speed = V3(v.X, 0, v.Z).Magnitude

	if s.seq ~= self.seq or s.st ~= self.st or ((s.st == S.Execute or s.st == S.Executed) and self.execStyle ~= s.execStyle) then
		self.execStyle = s.execStyle
		self.seq, self.st = s.seq, s.st
		self.cur.tw = (self.cur.tw + 180) % 360 - 180
		local keys
		self.through = nil
		if s.st == S.Attack and s.move then
			keys = self:attackKeys(s.move, s.dir, s.wind, math.max(0.15, s.len - s.wind))
		elseif s.st == S.Execute then
			keys = self:executeKeys(s.execStyle or self.hero.exec, s.len)
		elseif s.st == S.Executed then
			self.wasExecuted = true
			keys = self:executedKeys(s.execStyle, s.len)
			local beats = EXEC[s.execStyle] or EXEC.cleave
			self.dropAt = beats[#beats][1] + 0.05
		elseif s.st ~= S.Idle and s.st ~= S.Feint and s.st ~= S.Block then
			keys = self:reactionKeys(s.st, s)
		end
		if keys then table.insert(keys, 1, { 0, self.cur, "lin" }) end
		self.keys = keys
		if s.st == S.Idle then self.wasExecuted, self.blow, self.force = false, nil, nil end
	end

	local m = self.m
	local over = s.st == S.Dead or s.st == S.Executed and s.t >= self.dropAt
	if over and not m.doll and dt > 0 then
		local side = self.hitDir == 2 and -0.6 or self.hitDir == 3 and 0.6 or 0
		Motion.drop(m, self, last, self.blow or cf:VectorToWorldSpace(V3(side, 0, 1)), self.force or 0.7)
	elseif not over and m.doll then
		m.doll, m.R, m.L = nil, {}, {}
	end
	if m.doll and m.doll.age > 0.3 then return self:lie(dt, cf, s.fell) end

	local target
	if self.keys then
		local keys, t = self.keys, s.t
		local n = #keys
		if t >= keys[n][1] then
			target = keys[n][2]
		else
			for i = 2, n do
				if t < keys[i][1] then
					local a, b = keys[i - 1], keys[i]
					target = mix(a[2], b[2], EASE[b[3]](clamp((t - a[1]) / math.max(0.001, b[1] - a[1]), 0, 1)))
					break
				end
			end
		end
		self.cur = target
	else
		if s.running then
			target = pose(self:guardPose(s.guard), { w = W(1.0, 3.0, 0.15, 0.4, -0.12, 0.9), l = self.class == "shield" and lh(-0.9, 3.7, -0.5, 40) or lh(-0.95, 3.3, -0.3), off = 0, h = V3(-10, 0, 0), c = V3(-18, 0, 0), n = V3(20, 0, 0), y = -0.32, fl = V3(-0.28, 0, 0), fr = V3(0.28, 0, 0) })
			if self.class == "pole" then target.w = W(0.9, 3.2, 0.2, 0.1, 0.25, -0.95) end
		elseif s.stance then
			target = self:stancePose(s.stance, s.guard)
		elseif s.show then
			target = self:showPose(s.show)
		else
			target = self:guardPose(s.guard)
			-- the blow still rings in the arms: knees low, the weapon close
			if s.st == S.Block then
				local k = clamp(1 - s.t / math.max(s.len, 0.1), 0, 1)
				target.y, target.c, target.w = target.y - 0.2 * k, target.c + V3(-6 * k, 0, 0), target.w + V3(0, 0, 0.22 * k)
			end
			if s.winded then target.c = target.c + V3(-14, 0, 0) target.y = target.y - 0.12 end
		end
		-- breathing
		local br = sin(os.clock() * (s.winded and 5 or 2.1) + self.scale * 9)
		target.y = target.y + br * 0.025
		target.c = target.c + V3(br * 1.1, 0, 0)
		target.w = target.w + V3(0, br * 0.035, 0)
		self.cur = mix(self.cur, target, 1 - exp(-(s.stance and 13 or 15) * dt))
		if math.abs(self.cur.tw) < 0.1 then self.cur.tw = 0 end
	end

	-- the pose is what the fighter wants; the ground, the weight of the weapon and the blows decide the rest
	local out = table.clone(self.cur)
	local free = s.st == S.Idle or s.st == S.Feint or s.st == S.Block
	if m.doll then
		Ik.solve(self, out)
		return self:lie(dt, cf, s.fell)
	end
	if dt > 0 then
		local zr, zl = out.fr.Z, out.fl.Z
		if Motion.feet(m, out, cf, self.scale, v, dt, s.running, not free) and speed > 1 and self.onStep then self.onStep(s.running) end
		if out.b == ID then
			-- shoulders swing against the legs, and the hips rise over the leg that carries
			local gait = clamp((out.fr.Z - zr) - (out.fl.Z - zl), -2.4, 2.4)
			out.c, out.h = out.c + V3(0, gait * (s.running and 8 or 5), 0), out.h - V3(0, gait * 4, 0)
			out.y = out.y + math.max(out.fr.Y, out.fl.Y) * (s.running and 0.2 or 0.1)
		end
		Motion.weigh(m, out, v, dt, s.st == S.Attack)
	end
	-- eyes on the enemy
	local gaze = self.eye and out.b == ID and (free and not s.running and 0.9 or s.st == S.Attack and 0.6 or s.st == S.Dodge and 0.8) or 0
	m.look = m.look + (gaze * (s.show and 0.6 or 1) - m.look) * (1 - exp(-8 * dt))
	out.look, self.look = m.look, self.eye and cf:PointToObjectSpace(self.eye) / self.scale

	-- cloak: three damped links that trail behind the movement. A back bent forward carries the first link,
	-- the others hang down from it; a back bent backwards lets the whole cloak swing free
	local now, lean = os.clock(), out.c.X + out.h.X
	local gale = clamp(-v.Z * 1.7 + math.abs(v.X) * 0.6, -4, 26)
	for i = 1, 3 do
		local goal = i == 1 and clamp(3 + gale + math.max(lean, lean * 0.4), -2, 52) or gale * 0.28 + math.min(0, lean) * 0.3 + self.capeV[i - 1] * 0.05
		goal = goal + sin(now * (1.7 + math.abs(gale) * 0.22) - i * 1.4) * (1.2 + math.abs(gale) * 0.16)
		self.capeV[i] = self.capeV[i] + ((goal - self.cape[i]) * 60 - self.capeV[i] * 9) * math.min(dt, 0.033)
		self.cape[i] = clamp(self.cape[i] + self.capeV[i] * math.min(dt, 0.033), i == 1 and -6 or -22, i == 1 and 60 or 26)
	end
	if self.extra.canopy then
		local open = s.stance == "Open" or (s.st == S.Attack and s.move and (s.move.id == "Bloom" or s.move.id == "Whirl")) or false
		if open ~= self.isOpen then
			self.isOpen = open
			for k, set in self.extra do
				for _, p in set do p.LocalTransparencyModifier = (k == "canopy") == open and 0 or 1 end
			end
		end
	end
	self:solve(out)
	if dt > 0 then Motion.note(m, self, cf, dt) end
end

-- a body without life
function Animator:lie(dt, cf, fell)
	local d = self.m.doll
	Motion.limp(self.m, self, cf, dt, not fell and cf.Y or nil)
	if self.apply then self.apply() end
	if d.hit and not d.told then
		d.told = true
		if self.onFall then self.onFall(self:bone("Chest").Position) end
	end
	if d.clang and not d.rang then
		d.rang = true
		if self.onDrop then self.onDrop(self:bone("WeapR").Position) end
	end
end

-- display poses for the menu and the victory screen
function Animator:showPose(kind)
	local g = self:guardPose(1)
	if kind == "guard" then return self:guardPose(3) end
	if kind == "victory" then
		-- the weapon goes up, the chest opens, the chin follows the blade
		local p = pose(g, { y = -0.02, h = V3(2, -14, 0), c = V3(9, -6, 0), n = V3(14, 12, 0), fl = V3(-0.55, 0, -0.35), fr = V3(0.55, 0, 0.4), off = 0, l = lh(-1.05, 3.1, -0.1) })
		if self.class == "pole" then p.w = W(1.0, 5.2, -0.2, 0.12, 1, 0.02)
		elseif self.class == "heavy2" then p.w = W(0.85, 5.1, -0.45, 0.3, 0.95, 0.1, 0, 0.1, -1)
		elseif self.class == "dual" then p.w, p.l = W(1.05, 5.3, -0.3, 0.3, 0.95, 0, 0, 0, -1), W(-1.05, 5.3, -0.3, -0.3, 0.95, 0, 0, 0, -1)
		else p.w = W(0.85, 5.4, -0.35, 0.12, 0.98, -0.08, 0, 0, -1) end
		if self.class == "shield" then p.l = lh(-0.95, 3.7, -0.65, 30)
		elseif self.class == "offhand" then p.l = self.pistol and W(-1.0, 3.2, -0.5, 0, -0.9, -0.4, 0, 0, -1) or lh(-1.1, 3.7, -0.6) end
		return p
	end
	local cl = self.class
	local p = pose(g, { y = -0.04, h = V3(0, -10, 0), c = V3(2, 4, 0), n = V3(2, 8, 0), fl = V3(-0.4, 0, -0.25), fr = V3(0.45, 0, 0.3), off = 0, l = lh(-1.0, 3.15, -0.15) })
	if cl == "pole" then p.w = W(1.15, 3.9, -0.35, 0.02, 1, 0.05)
	elseif cl == "heavy2" then p.w = W(0.75, 3.9, -0.55, 0.35, 0.72, 0.6, 0, 0.6, -0.7)
	elseif cl == "sword2" then p.w = W(0.85, 3.3, -0.75, 0.25, 0.92, -0.25)
	elseif cl == "dual" then p.w, p.l = W(1.05, 3.1, -0.3, 0.3, -0.75, -0.55, 0, 0, -1), W(-1.05, 3.1, -0.3, -0.3, -0.75, -0.55, 0, 0, -1)
	elseif cl == "sword1" then p.w = W(0.7, 3.9, -0.6, 0.35, 0.85, 0.35)
	else p.w = W(1.1, 3.15, -0.35, 0.3, -0.72, -0.6, 0, 0, -1) end
	if cl == "shield" then p.l = lh(-0.9, 3.7, -0.7, 28)
	elseif cl == "offhand" then p.l = self.pistol and W(-0.75, 4.1, -0.85, 0.05, 0.96, -0.2, 0, 0, -1) or lh(-1.1, 3.9, -0.7) end
	return p
end

-- world CFrame of a bone this frame
function Animator:bone(name)
	return self.root.CFrame * self.w[name].C0
end

function Animator:destroy()
	self.model:Destroy()
end

return Animator
