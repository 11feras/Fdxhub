-- OATHSTEEL: the Cinder Causeway duel ring and the live menu set. build() is run once in edit mode
-- so the map is saved with the place; at run time only quality() and mood() are used. A place file made
-- outside Studio (tools/place.luau) holds the stones but no terrain: the server adds it with land().
local Lighting = game:GetService("Lighting")
local Config = require(script.Parent.Parent.Shared.Config)
local Heroes = require(script.Parent.Parent.Shared.Heroes)
local Emblems = require(script.Parent.Parent.Shared.Emblems)
local Land = require(script.Parent.Land)
local V3, CF, A, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local M = Enum.Material
local World = {}

local STONE, STONE2, DARKSTONE = Color3.fromRGB(112, 104, 98), Color3.fromRGB(92, 86, 84), Color3.fromRGB(62, 58, 60)

local function part(parent, props)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for k, v in props do p[k] = v end
	p.Parent = parent
	return p
end
local function disc(parent, cf, radius, height, mat, color)
	return part(parent, { Shape = Enum.PartType.Cylinder, Size = V3(height, radius * 2, radius * 2), CFrame = cf * A(0, 0, rad(90)), Material = mat, Color = color })
end
local function column(parent, cf, r, h, broken, rng)
	disc(parent, cf * CF(0, 0.5, 0), r * 1.45, 1, M.Slate, STONE2)
	disc(parent, cf * CF(0, 1.2, 0), r * 1.2, 0.6, M.Slate, STONE)
	disc(parent, cf * CF(0, 1.5 + h / 2, 0), r, h, M.Limestone, STONE)
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		disc(parent, cf * CF(math.cos(a) * r * 0.96, 1.5 + h / 2, math.sin(a) * r * 0.96), r * 0.17, h, M.Limestone, STONE2)
	end
	if broken then
		part(parent, { Shape = Enum.PartType.Wedge, Size = V3(r * 1.7, r * 1.4, r * 1.7), CFrame = cf * CF(0, 1.5 + h + r * 0.6, 0) * A(0, rng:NextNumber(0, 6), 0), Material = M.Limestone, Color = STONE })
	else
		disc(parent, cf * CF(0, 1.8 + h, 0), r * 1.25, 0.6, M.Slate, STONE)
		part(parent, { Size = V3(r * 3, 0.9, r * 3), CFrame = cf * CF(0, 2.5 + h, 0), Material = M.Slate, Color = STONE2 })
	end
end
local function brazier(parent, cf, size)
	size = size or 1
	local m = Instance.new("Model")
	m.Name, m.Parent = "Brazier", parent
	disc(m, cf * CF(0, 0.2 * size, 0), 0.9 * size, 0.4 * size, M.CorrodedMetal, DARKSTONE)
	disc(m, cf * CF(0, 1.7 * size, 0), 0.2 * size, 2.8 * size, M.Metal, Color3.fromRGB(58, 54, 56))
	for i = 0, 3 do disc(m, cf * CF(0, (3.0 + i * 0.22) * size, 0), (0.55 + i * 0.2) * size, 0.24 * size, M.CorrodedMetal, Color3.fromRGB(72, 62, 58)) end
	for i = 1, 6 do part(m, { Size = V3(0.14, 0.9, 0.14) * size, CFrame = cf * CF(0, 3.9 * size, 0) * A(0, i / 6 * math.pi * 2, 0) * CF(0, 0, 1.15 * size) * A(rad(14), 0, 0), Material = M.Metal, Color = Color3.fromRGB(58, 54, 56) }) end
	local coal = disc(m, cf * CF(0, 3.78 * size, 0), 1.02 * size, 0.16 * size, M.CrackedLava, Color3.fromRGB(255, 120, 40))
	coal.Name = "Coal"
	local at = Instance.new("Attachment")
	at.CFrame = A(0, 0, rad(-90))
	at.Parent = coal
	local f = Instance.new("ParticleEmitter")
	f.Name = "Flame"
	f.Texture = "rbxasset://textures/particles/fire_main.dds"
	f.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 214, 130)), ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 122, 36)), ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 24, 10)) })
	f.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.5 * size), NumberSequenceKeypoint.new(0.4, 1.9 * size), NumberSequenceKeypoint.new(1, 0.3 * size) })
	f.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.3, 0.25), NumberSequenceKeypoint.new(1, 1) })
	f.Lifetime, f.Rate, f.Speed, f.SpreadAngle = NumberRange.new(0.5, 0.95), 26, NumberRange.new(2.6 * size, 4.4 * size), Vector2.new(12, 12)
	f.Rotation, f.RotSpeed, f.LightEmission, f.LightInfluence = NumberRange.new(0, 360), NumberRange.new(-60, 60), 0.85, 0
	f.Parent = at
	local sm = Instance.new("ParticleEmitter")
	sm.Name = "Smoke"
	sm.Texture = "rbxasset://textures/particles/smoke_main.dds"
	sm.Color = ColorSequence.new(Color3.fromRGB(46, 42, 44))
	sm.Size = NumberSequence.new(1.4 * size, 4.5 * size)
	sm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.82), NumberSequenceKeypoint.new(1, 1) })
	sm.Lifetime, sm.Rate, sm.Speed, sm.SpreadAngle = NumberRange.new(2.4, 3.8), 5, NumberRange.new(3, 5), Vector2.new(9, 9)
	sm.Rotation, sm.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-20, 20)
	sm.Parent = at
	local l = Instance.new("PointLight")
	l.Name, l.Color, l.Range, l.Brightness, l.Shadows = "Fire", Color3.fromRGB(255, 142, 62), 24 * size, 2.6, false
	l.Parent = coal
	return m
end
-- returns its moving pieces as { part, how far down (0 to 1), place under the rod }
local function banner(parent, cf, w, h, color, sign)
	local out = {}
	local function keep(p, u) out[#out + 1] = { p, u, cf:ToObjectSpace(p.CFrame) } end
	local c = Color3.fromRGB(color[1], color[2], color[3])
	local cloth = c:Lerp(Color3.new(), 0.35)
	disc(parent, cf * CF(0, 0.15, 0) * A(0, 0, rad(90)), 0.14, w + 1, M.Wood, Color3.fromRGB(70, 48, 34))
	for i = 0, 4 do
		local u = (i + 0.5) / 5
		keep(part(parent, { Size = V3(w - 0.05 * i, h / 5 + 0.05, 0.1), CFrame = cf * CF(0, -h * u, math.sin(u * 5) * 0.22) * A(math.cos(u * 5) * 0.12, 0, 0), Material = M.Fabric, Color = cloth }), u)
	end
	for _, s in { -1, 1 } do keep(part(parent, { Shape = Enum.PartType.Wedge, Size = V3(0.1, 1.4, w / 2), CFrame = cf * CF(s * w / 4, -h - 0.68, 0.1) * A(rad(180), rad(-90 * s), 0), Material = M.Fabric, Color = cloth }), 1) end
	-- the emblem hangs on the side that faces the ring
	local k = w * 0.37
	for _, s in Emblems[sign] do
		local dx, dy = (s[3] - s[1]) * k, (s[4] - s[2]) * k
		keep(part(parent, { Name = "Emblem", CastShadow = false, Size = V3(math.sqrt(dx * dx + dy * dy) + w * 0.06, w * 0.075 * s[5], 0.08), CFrame = cf * CF((s[1] + s[3]) / 2 * k, -h * 0.45 + (s[2] + s[4]) / 2 * k, 0.29) * A(0, 0, math.atan2(dy, dx)), Material = M.Metal, Color = c:Lerp(Color3.new(1, 1, 1), 0.22) }), 0.45 - (s[2] + s[4]) / 2 * k / h)
	end
	return out
end
local function tower(parent, cf, r, h)
	disc(parent, cf * CF(0, h / 2, 0), r, h, M.Slate, Color3.fromRGB(56, 52, 58))
	disc(parent, cf * CF(0, h + r * 0.3, 0), r * 1.2, r * 0.6, M.Slate, Color3.fromRGB(48, 45, 52))
	for i = 1, 8 do part(parent, { Size = V3(r * 0.42, r * 0.5, r * 0.3), CFrame = cf * CF(0, h + r * 0.8, 0) * A(0, i / 8 * math.pi * 2, 0) * CF(0, 0, r * 1.05), Material = M.Slate, Color = Color3.fromRGB(48, 45, 52) }) end
	for i = 1, 3 do part(parent, { Size = V3(r * 0.16, r * 0.5, 0.3), CFrame = cf * A(0, i * 2.1, 0) * CF(0, h * (0.35 + i * 0.16), r), Material = M.Neon, Color = Color3.fromRGB(255, 160, 80) }) end
end

World.part, World.disc, World.brazier, World.banner = part, disc, brazier, banner -- also used by Grounds

function World.isLedge(a)
	return (a >= -0.42 and a <= 0.42) or a >= 2.72 or a <= -2.72
end

function World.build(bare)
	local old = workspace:FindFirstChild("OathWorld")
	if old then old:Destroy() end
	local root = Instance.new("Folder")
	root.Name = "OathWorld"
	local ring = Instance.new("Model")
	ring.Name, ring.Parent = "Causeway", root
	local rng = Random.new(77)
	local R = Config.Arena.Radius

	-- floor: a stone drum paved with rings of cut slabs; tops stay between 0 and 0.07 so nobody floats
	disc(ring, CF(0, -6.06, 0), R + 3, 12, M.Slate, Color3.fromRGB(58, 56, 64))
	local PAVE, PAVE2, BRONZE = Color3.fromRGB(112, 112, 122), Color3.fromRGB(70, 70, 80), Color3.fromRGB(112, 86, 50)
	local function slab(r0, r1, a, wide, lift, color, mat)
		return part(ring, { Name = "Slab", CastShadow = false, Size = V3(wide, 0.6, r1 - r0), CFrame = A(0, a, 0) * CF(0, lift - 0.3, (r0 + r1) / 2), Material = mat, Color = color })
	end
	for i, d in { { 5.5, 8.4, 13 }, { 8.6, 12, 17 }, { 13, 17.4, 21 }, { 17.6, 22.4, 26 }, { 22.6, 27.8, 31 }, { 28, 33.4, 36 }, { 33.6, 39, 41 }, { 39.2, 42.9, 46 } } do
		for k = 1, d[3] do
			local a = (k + i * 0.37) / d[3] * math.pi * 2
			local worn = rng:NextNumber()
			local tone = PAVE:Lerp(PAVE2, rng:NextNumber(0, 0.75) * (i % 2 == 0 and 1 or 0.7))
			slab(d[1], d[2], a, (d[1] * 0.08 + d[2] * 0.92) * 2 * math.pi / d[3] - 0.12, worn < 0.08 and -0.03 or rng:NextNumber(0.01, 0.045), tone, worn > 0.7 and M.Limestone or M.Slate).CFrame *= A(rad(rng:NextNumber(-0.25, 0.25)), rad(rng:NextNumber(-0.6, 0.6)), 0)
		end
	end
	-- a thin bronze ring marks striking distance around the seal of the oath
	for k = 1, 44 do slab(12.32, 12.68, k / 44 * math.pi * 2, 1.82, 0.055, BRONZE, M.CorrodedMetal) end
	disc(ring, CF(0, -0.27, 0), 5.35, 0.6, M.Limestone, PAVE:Lerp(PAVE2, 0.35))
	for k = 1, 30 do slab(4.85, 5.2, k / 30 * math.pi * 2, 1.12, 0.06, BRONZE, M.CorrodedMetal) end
	for _, s in Emblems.Oath do
		local dx, dz = (s[3] - s[1]) * 3.9, (s[2] - s[4]) * 3.9
		part(ring, { Name = "Slab", CastShadow = false, Size = V3(math.sqrt(dx * dx + dz * dz) + 0.3, 0.6, 0.5 * s[5]), CFrame = CF((s[1] + s[3]) / 2 * 3.9, -0.24, -(s[2] + s[4]) / 2 * 3.9) * A(0, -math.atan2(dz, dx), 0), Material = M.CorrodedMetal, Color = BRONZE })
	end
	-- cracked stones hang over the two open sides, so the drop reads from anywhere in the ring
	for _, s in { 0, math.pi } do
		for k = -4, 4 do
			local a = s + k * 0.1
			local out = R + 3.4 + rng:NextNumber(0, 2.2)
			part(ring, { Size = V3(rng:NextNumber(2.4, 4.2), rng:NextNumber(0.8, 1.8), rng:NextNumber(3, 5)), CFrame = CF(math.cos(a) * out, -0.9 - rng:NextNumber(0, 0.7), math.sin(a) * out) * A(rad(rng:NextNumber(-14, 14)), -a + rad(rng:NextNumber(-20, 20)), rad(rng:NextNumber(-14, 14))), Material = M.Slate, Color = PAVE2:Lerp(DARKSTONE, rng:NextNumber(0, 0.7)) })
			if k % 2 == 0 then part(ring, { Size = V3(0.9, 0.5, 0.8) * rng:NextNumber(0.6, 1.3), CFrame = CF(math.cos(a) * (R + 1.4), 0.2, math.sin(a) * (R + 1.4)) * A(rng:NextNumber(0, 3), rng:NextNumber(0, 6), 0), Material = M.Slate, Color = PAVE }) end
		end
	end

	-- walls, battlements and columns; two sides are broken open over the drop
	for deg = 0, 350, 10 do
		local a = rad(deg)
		local aa = (a + math.pi) % (2 * math.pi) - math.pi
		if not World.isLedge(aa) then
			local at = CF(math.cos(a) * (R + 2.6), 0, math.sin(a) * (R + 2.6)) * A(0, -a + rad(90), 0)
			local h = rng:NextNumber(5, 7.5)
			part(ring, { Size = V3(7.8, h, 2.4), CFrame = at * CF(0, h / 2, 0), Material = M.Brick, Color = STONE2 })
			part(ring, { Size = V3(8.0, 0.7, 3), CFrame = at * CF(0, h + 0.2, 0), Material = M.Slate, Color = STONE })
			for s = -1, 1 do part(ring, { Size = V3(1.5, 1.5, 1.3), CFrame = at * CF(s * 2.6, h + 1.2, 0.5), Material = M.Slate, Color = STONE2 }) end
			if deg % 30 == 0 then column(ring, CF(math.cos(a) * (R + 3.4), 0, math.sin(a) * (R + 3.4)), 1.5, rng:NextNumber(11, 17), rng:NextNumber() < 0.45, rng) end
		elseif math.abs(deg % 180 - 0) % 20 == 0 then
			-- snapped chain posts mark the edge
			disc(ring, CF(math.cos(a) * (R + 1.2), 0.8, math.sin(a) * (R + 1.2)) * A(rad(rng:NextNumber(-14, 14)), 0, rad(rng:NextNumber(-14, 14))), 0.35, 2.2, M.CorrodedMetal, DARKSTONE)
		end
	end
	for i, deg in { 40, 65, 115, 140, 220, 245, 295, 320 } do
		local a = rad(deg)
		brazier(ring, CF(math.cos(a) * (R + 0.4), 0, math.sin(a) * (R + 0.4)), 1.25).Name = "Brazier" .. i
	end
	for i, f in Heroes.Factions do
		local a = rad(50 + i * 13.5)
		banner(ring, CF(math.cos(a) * (R + 1.2), 17, math.sin(a) * (R + 1.2)) * A(0, -a - rad(90), 0), 4, 8.5, f.color, f.id)
		local b = rad(230 + i * 13.5)
		banner(ring, CF(math.cos(b) * (R + 1.2), 17, math.sin(b) * (R + 1.2)) * A(0, -b - rad(90), 0), 4, 8.5, f.color, f.id)
	end
	for _, s in { 70, 110, 250, 290 } do
		local a = rad(s)
		part(ring, { Size = V3(30, 1.1, 1.1), CFrame = CF(math.cos(a) * (R + 2), 17.6, math.sin(a) * (R + 2)) * A(0, -a + rad(90), 0), Material = M.Wood, Color = Color3.fromRGB(66, 46, 34) })
	end
	-- broken bridge spans beyond both ledges
	for _, s in { 1, -1 } do
		for i = 1, 5 do
			part(ring, { Size = V3(6.5, 3, 15 - i), CFrame = CF(s * (R + 19 + i * 7.5), -4 - i * 0.6, 0) * A(rad(rng:NextNumber(-5, 5)), rad(rng:NextNumber(-7, 7)), rad(rng:NextNumber(-6, 6))), Material = M.Cobblestone, Color = STONE2 })
			column(ring, CF(s * (R + 19 + i * 7.5), -62, 0), 3.4, 53, false, rng)
		end
	end
	disc(ring, CF(0, -40, 0), R - 4, 58, M.Basalt, DARKSTONE)

	-- far keeps against the dusk
	for i, t in { { -150, -210, 15, 105 }, { -112, -236, 10, 78 }, { -186, -190, 9, 66 }, { 168, -178, 13, 92 }, { 205, -140, 9, 64 }, { 60, -270, 18, 126 }, { 24, -262, 9, 84 } } do
		tower(ring, CF(t[1], -40, t[2]), t[3], t[4])
	end

	-- drifting embers over the ring
	local air = part(ring, { Name = "Embers", Size = V3(R * 2, 1, R * 2), CFrame = CF(0, -1, 0), Transparency = 1 })
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Name = "rbxasset://textures/particles/sparkles_main.dds", "Drift"
	e.Color = ColorSequence.new(Color3.fromRGB(255, 176, 90), Color3.fromRGB(255, 70, 20))
	e.Size = NumberSequence.new(0.16, 0.05)
	e.Lifetime, e.Rate, e.Speed, e.SpreadAngle = NumberRange.new(4, 8), 26, NumberRange.new(1.5, 4), Vector2.new(35, 35)
	e.Acceleration, e.LightEmission, e.LightInfluence = V3(0.8, 0.5, 0.3), 1, 0
	e.Parent = air

	-- menu set: a ruined oath hall at night, one dais, two fires
	local C = Config.Stage
	local hall = Instance.new("Model")
	hall.Name, hall.Parent = "OathHall", root
	disc(hall, CF(C) * CF(0, -0.5, 0), 34, 1, M.Slate, Color3.fromRGB(70, 66, 68))
	disc(hall, CF(C) * CF(0, 0.2, 0), 6.4, 0.5, M.Slate, STONE2)
	disc(hall, CF(C) * CF(0, 0.6, 0), 5.2, 0.5, M.Limestone, STONE)
	disc(hall, CF(C) * CF(0, 0.87, 0), 4.6, 0.06, M.Metal, Color3.fromRGB(140, 104, 58))
	disc(hall, CF(C) * CF(0, 0.9, 0), 4.2, 0.06, M.Slate, DARKSTONE)
	for i = -3, 3 do
		if i ~= 0 then column(hall, CF(C) * CF(i * 7.4, 0, -13 - math.abs(i) * -1.4), 1.3, i % 2 == 0 and 9 or 16, i % 2 == 0, rng) end
	end
	part(hall, { Size = V3(56, 26, 2), CFrame = CF(C) * CF(0, 12, -24), Material = M.Brick, Color = Color3.fromRGB(58, 54, 58) })
	for _, s in { -1, 1 } do
		part(hall, { Size = V3(2, 20, 30), CFrame = CF(C) * CF(s * 28, 9, -10), Material = M.Brick, Color = Color3.fromRGB(58, 54, 58) })
		brazier(hall, CF(C) * CF(s * 7.6, 0, -3.6), 1.15)
		brazier(hall, CF(C) * CF(s * 17, 0, -11), 1.3)
	end
	for i, f in Heroes.Factions do banner(hall, CF(C) * CF((i - 3) * 8, 19, -22.6), 4.4, 10, f.color, f.id) end
	-- three lamps for the hero: warm key, soft fill and a cold rim from behind
	for _, l in { { V3(-9, 11, 13), Color3.fromRGB(255, 206, 156), 3.2, 38, true }, { V3(11, 6, 12), Color3.fromRGB(150, 170, 220), 1, 50, false }, { V3(6, 12, -9), Color3.fromRGB(130, 176, 255), 4, 44, false }, { V3(0, 15, -10), Color3.fromRGB(255, 150, 80), 3, 95, false } } do
		local lamp = part(hall, { Name = "Lamp", Size = V3(0.3, 0.3, 0.3), Transparency = 1, CFrame = CFrame.lookAt(C + l[1], l[5] == false and l[4] > 90 and C + V3(0, 8, -24) or C + V3(0, 3.6, 0)) })
		local s = Instance.new("SpotLight")
		s.Face, s.Color, s.Brightness, s.Angle, s.Range, s.Shadows = Enum.NormalId.Front, l[2], l[3], l[4], 34, l[5]
		s.Parent = lamp
	end
	root.Parent = workspace
	if not bare then World.land() end
	World.mood("arena")
	return root
end

-- lava far below and mountains around
function World.land()
	Land.lay("Causeway")
	workspace.OathWorld:SetAttribute("Land", true)
end

local function fx(class)
	local e = Lighting:FindFirstChildOfClass(class)
	if not e then
		e = Instance.new(class)
		e.Parent = Lighting
	end
	return e
end

-- the light of every place. Written as: hour, sun, exposure, ambient, outdoor, warmth of the sun, then the air
-- (density, haze, colour, decay), the clouds (cover, density, colour) and the tint of the whole picture
local MOOD = {
	arena = { 17.2, 3, 0.4, { 86, 74, 78 }, { 116, 98, 100 }, { 255, 186, 120 }, { 0.3, 1.9, { 206, 150, 120 }, { 96, 52, 58 } }, { 0.6, 0.5, { 255, 184, 146 } }, { 255, 243, 230 }, 0.16 },
	menu = { 17.6, 1.05, 0.3, { 112, 104, 124 }, { 122, 114, 134 }, { 255, 186, 120 }, { 0.3, 1.6, { 206, 150, 120 }, { 96, 52, 58 } }, { 0.6, 0.5, { 255, 184, 146 } }, { 255, 243, 230 }, 0.16 },
	-- a pale morning behind snow clouds
	frost = { 9.6, 2.1, 0.06, { 96, 104, 122 }, { 126, 136, 156 }, { 226, 234, 255 }, { 0.34, 1.7, { 196, 210, 230 }, { 112, 128, 152 } }, { 0.82, 0.6, { 226, 234, 246 } }, { 238, 245, 255 }, 0.18 },
	-- the story: white heat over sand and salt, a rosy dawn on a summit, and the last night before the fire goes out
	sand = { 14.6, 2.7, 0.22, { 108, 94, 78 }, { 146, 128, 104 }, { 255, 216, 152 }, { 0.4, 2.3, { 224, 190, 140 }, { 156, 112, 72 } }, { 0.34, 0.35, { 255, 228, 188 } }, { 255, 246, 226 }, 0.17 },
	dawn = { 6.5, 2.3, 0.34, { 92, 86, 106 }, { 122, 112, 134 }, { 255, 198, 170 }, { 0.33, 1.7, { 214, 164, 160 }, { 90, 64, 94 } }, { 0.5, 0.45, { 255, 200, 182 } }, { 252, 241, 244 }, 0.16 },
	vigil = { 19.4, 1.7, 0.5, { 82, 70, 84 }, { 100, 86, 104 }, { 226, 160, 150 }, { 0.32, 1.6, { 128, 86, 92 }, { 52, 30, 44 } }, { 0.55, 0.5, { 170, 112, 112 } }, { 250, 236, 236 }, 0.18 },
	-- a clear night with a full moon
	moon = { 20.6, 2, 0.55, { 74, 88, 120 }, { 88, 106, 146 }, { 176, 204, 255 }, { 0.3, 1.2, { 96, 124, 168 }, { 30, 42, 72 } }, { 0.42, 0.35, { 120, 142, 178 } }, { 230, 240, 255 }, 0.14 },
}
local function tint(c) return Color3.fromRGB(c[1], c[2], c[3]) end
function World.mood(kind)
	local menu = kind == "menu"
	local m = MOOD[kind] or MOOD.arena
	Lighting.ClockTime = m[1]
	Lighting.GeographicLatitude = kind == "moon" and 38 or 24
	Lighting.Brightness, Lighting.ExposureCompensation = m[2], m[3]
	Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.ColorShift_Top = tint(m[4]), tint(m[5]), tint(m[6])
	Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale = 0.75, 1
	Lighting.GlobalShadows, Lighting.ShadowSoftness = true, 0.25
	local a, air = fx("Atmosphere"), m[7]
	a.Density, a.Offset, a.Glare, a.Haze = air[1], 0.1, 0.35, air[2]
	a.Color, a.Decay = tint(air[3]), tint(air[4])
	-- low broken cloud lit from below by the sunset, snow clouds, or a few veils before the moon
	local sky = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if sky then sky.Cover, sky.Density, sky.Color = m[8][1], m[8][2], tint(m[8][3]) end
	local c = fx("ColorCorrectionEffect")
	World.low = 0
	c.Brightness, c.Contrast, c.Saturation, c.TintColor = 0.01, m[10], 0.04, tint(m[9])
	local s = fx("SunRaysEffect")
	s.Intensity, s.Spread = 0.09, 0.75
	local b = fx("BloomEffect")
	b.Intensity, b.Size, b.Threshold = 0.35, 24, 1.8 -- fire and sparks glow, white stone and snow do not
	World.kind = kind
	World.lens()
	World.frame(nil)
end

-- a soft background: always in the hall, in a fight only with the best picture
function World.lens()
	local d, q, menu = fx("DepthOfFieldEffect"), World.level or Config.Quality[Config.Look], World.kind == "menu"
	d.Enabled = q.Shadows and (menu or q.Depth)
	d.FocusDistance, d.InFocusRadius, d.NearIntensity, d.FarIntensity = 13, menu and 9 or 24, 0, menu and 0.35 or 0.2
end

-- a light behind the fighters draws a thin edge around helmets, shoulders and blades, whatever the hour is;
-- it always stands opposite the camera. eye: where the camera is, nil switches it off; me, foe: who it is for
local EDGE = { frost = { 255, 226, 198, 1.5 }, moon = { 168, 204, 255, 2.4 }, sand = { 255, 240, 214, 1.3 }, dawn = { 255, 206, 190, 1.9 }, vigil = { 255, 160, 120, 2.2 } }
local edge
function World.frame(eye, me, foe, dt)
	local q = World.level
	if not eye or not q or not q.Rim then
		if edge then edge[1].Parent = nil end
		return
	end
	if not edge then
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Transparency, p.Size = "Edge", true, false, false, false, false, 1, V3(0.2, 0.2, 0.2)
		local s = Instance.new("SpotLight")
		s.Face, s.Angle, s.Range, s.Shadows, s.Parent = Enum.NormalId.Front, 74, 30, false, p
		edge = { p, s }
	end
	local mid = foe and (me + foe) / 2 or me
	local away = V3(mid.X - eye.X, 0, mid.Z - eye.Z)
	away = away.Magnitude > 0.5 and away.Unit or V3(0, 0, -1)
	local side = V3(-away.Z, 0, away.X)
	local goal = CFrame.lookAt(mid + away * 12 + side * 4 + V3(0, 9.5, 0), mid + V3(0, 3.4, 0))
	local p, s = table.unpack(edge)
	local c = EDGE[World.kind] or { 150, 182, 255, 2 }
	s.Color, s.Brightness = Color3.fromRGB(c[1], c[2], c[3]), c[4]
	p.CFrame = p.Parent and p.CFrame:Lerp(goal, 1 - math.exp(-5 * (dt or 1))) or goal
	if not p.Parent then p.Parent = workspace end
	if q.Depth then
		local d = fx("DepthOfFieldEffect")
		d.FocusDistance = (mid - eye).Magnitude
		d.InFocusRadius = 18 + (foe and (me - foe).Magnitude / 2 or 0)
	end
end

-- colour drains a little as the player comes close to falling; v runs from 0 to 1
function World.drain(v)
	if math.abs(v - (World.low or 0)) < 0.02 then return end
	World.low = v
	fx("ColorCorrectionEffect").Saturation = 0.04 - 0.42 * v
end

function World.quality(name)
	local q = Config.Quality[name] or Config.Quality.High
	World.level = q
	local root = workspace:FindFirstChild("OathWorld")
	if root then
		for _, i in root:GetDescendants() do
			if i:IsA("ParticleEmitter") then
				local base = i:GetAttribute("Base") or i.Rate
				i:SetAttribute("Base", base)
				i.Rate = base * q.Particles
			elseif i:IsA("PointLight") then
				i.Shadows = name == "Ultra"
				local base = i:GetAttribute("Base") or i.Range
				i:SetAttribute("Base", base)
				i.Range = name == "Low" and base * 0.6 or base
			end
		end
	end
	Lighting.GlobalShadows = q.Shadows
	fx("SunRaysEffect").Enabled = name ~= "Low"
	fx("BloomEffect").Enabled = name ~= "Low"
	World.lens()
	return q
end

return World
