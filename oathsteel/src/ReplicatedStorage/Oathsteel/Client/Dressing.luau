-- OATHSTEEL dressing: what makes a map look lived in. Torches, fires, racks, bamboo, lilies and the landmarks the
-- zones are named after: the ship and the crane of the dock, the smelter and the forge, the old tree and the bell.
-- Also where the things stand that Client.Loose lets the fighters break. All of it is only to be looked at; what
-- stops a fighter is written down in Shared.Maps.
local Maps = require(script.Parent.Parent.Shared.Maps)
local World = require(script.Parent.World)
local Scenery = require(script.Parent.Scenery)
local Air = require(script.Parent.Air)
local V3, CF, A, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local M = Enum.Material
local rgb = Color3.fromRGB
local part, disc = World.part, World.disc

local D = { swings = {}, fish = {} }

local LOG, LOG2, PLANK, SNOW = rgb(92, 68, 50), rgb(70, 52, 40), rgb(112, 86, 64), rgb(226, 234, 244)
local STONE, STONE2, IRON = rgb(118, 118, 126), rgb(84, 84, 94), rgb(58, 54, 56)
local RED, TILE, BRONZE = rgb(134, 40, 34), rgb(56, 74, 78), rgb(116, 96, 58)

-- how the ground of each map takes a step, a blow and a fall
D.Ground = {
	Causeway = { dust = { rgb(126, 112, 100), rgb(90, 82, 78) }, rubble = { rgb(104, 98, 96), M.Slate } },
	Frosthold = { dust = { rgb(232, 240, 252), rgb(190, 204, 226) }, rubble = { rgb(170, 180, 198), M.Slate }, soft = { color = rgb(172, 186, 212), clear = 0.3, life = 18, mat = M.Snow } },
	Moongarden = { dust = { rgb(118, 116, 104), rgb(74, 78, 76) }, rubble = { rgb(120, 120, 124), M.Granite } },
}

---------------------------------------------------------------- building blocks
-- a sloped plane between two heights: from the eave (x = w) up to the ridge (x = 0), running along z
function D.slope(c, at, w, len, low, high, thick, mat, color)
	local rise = high - low
	local s = math.sqrt(w * w + rise * rise)
	for _, k in { -1, 1 } do
		part(c, { Size = V3(s + 0.6, thick, len), CFrame = at * CF(k * w / 2, (low + high) / 2, 0) * A(0, 0, -k * math.atan2(rise, w)), Material = mat, Color = color })
	end
end
-- a pointed roof with four sides
function D.hip(c, at, hx, hz, low, high, mat, color)
	for i = 0, 3 do
		local odd = i % 2 == 1
		local w = Instance.new("CornerWedgePart")
		w.Anchored, w.CanCollide, w.CanTouch, w.CanQuery = true, false, false, false
		w.Size = odd and V3(hz, high - low, hx) or V3(hx, high - low, hz)
		w.CFrame = at * CF(0, (low + high) / 2, 0) * A(0, rad(90 * i), 0) * CF(-w.Size.X / 2, 0, w.Size.Z / 2)
		w.Material, w.Color, w.Parent = mat, color, c
	end
end
function D.light(p, color, range, power)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = color, range, power, false
	l.Parent = p
	return l
end
-- a real piece when there is one; true when it stands
function D.real(c, name, at, size)
	local p, leaves = Scenery.piece(name, at, size)
	if p then p.Parent = c end
	if leaves then leaves.Parent = c end
	return p ~= nil or leaves ~= nil
end
local slope, hip, light, real = D.slope, D.hip, D.light, D.real

-- a beam from one point to another
local function beam(c, a, b, w, h, mat, color)
	return part(c, { Size = V3(w, h, (b - a).Magnitude + 0.1), CFrame = CFrame.lookAt((a + b) / 2, b), Material = mat, Color = color })
end
local function ball(c, at, size, mat, color, more)
	local p = part(c, { Shape = Enum.PartType.Ball, Size = V3(1, 1, 1) * size, CFrame = at, Material = mat, Color = color })
	for k, v in more or {} do p[k] = v end
	return p
end
local function gas(p, make, ...)
	local at, e = Instance.new("Attachment"), Instance.new("ParticleEmitter")
	at.Parent, e.Parent = p, at
	at.WorldCFrame = CF(p.CFrame.Position)
	make(e, ...)
end
local function flame(p, size, rate) gas(p, Air.fire, size, rate) end
local function smoke(p, size, color) gas(p, Air.smoke, size, color) end
-- something that Client.Loose lets swing from `top`
local function hang(top, parts, long, tone) D.swings[#D.swings + 1] = { top, parts, long, tone } end
-- the swinging things of the map that is open
function D.hung() return D.swings end
function D.clear()
	table.clear(D.swings)
	table.clear(D.fish)
end

---------------------------------------------------------------- small things
function D.torch(c, at, bright)
	disc(c, at * CF(0, 2.6, 0), 0.17, 5.4, M.Wood, LOG2)
	disc(c, at * CF(0, 5.4, 0), 0.34, 0.8, M.CorrodedMetal, IRON)
	local p = disc(c, at * CF(0, 5.9, 0), 0.26, 0.3, M.Neon, rgb(255, 150, 60))
	p.Name = "Torch"
	flame(p, 0.75, 14)
	if bright then light(p, rgb(255, 146, 66), 17, 1.7) end
end
-- spears and a shield, ready to be taken; it leans against a wall behind it
function D.rack(c, at, tone)
	for _, k in { -1, 1 } do part(c, { Size = V3(0.3, 3.6, 0.3), CFrame = at * CF(k * 2, 1.7, 0) * A(rad(-8), 0, 0), Material = M.Wood, Color = LOG2 }) end
	for _, y in { 1, 3 } do part(c, { Size = V3(4.6, 0.26, 0.26), CFrame = at * CF(0, y, 0.2 + y * 0.12), Material = M.Wood, Color = LOG }) end
	for i = 0, 3 do
		local p = at * CF(-1.6 + i * 0.72, 0, -0.5) * A(rad(9), 0, rad(i % 2 * 3 - 1))
		disc(c, p * CF(0, 3.6, 0), 0.09, 7.2, M.Wood, PLANK)
		part(c, { Size = V3(0.34, 1.1, 0.1), CFrame = p * CF(0, 7.5, 0) * A(0, 0, rad(45)), Material = M.Metal, Color = rgb(150, 154, 162) }).Size = V3(0.42, 0.42, 0.08)
	end
	local s = at * CF(1.5, 1.5, -0.7) * A(rad(-72), 0, 0)
	disc(c, s, 1.35, 0.2, M.WoodPlanks, tone or rgb(112, 44, 38))
	disc(c, s * CF(0, 0.02, 0), 1.43, 0.14, M.CorrodedMetal, IRON)
	ball(c, s * CF(0, 0.1, 0), 0.62, M.Metal, rgb(120, 116, 112))
end
function D.fire(c, at, rng)
	for i = 1, 9 do
		local a = i / 9 * math.pi * 2
		ball(c, at * CF(math.cos(a) * 1.75, 0.2, math.sin(a) * 1.75), rng:NextNumber(0.7, 1), M.Slate, STONE2)
	end
	for i = 0, 3 do disc(c, at * A(0, i * 1.6, 0) * CF(0, 0.62, 0.35) * A(rad(64), 0, 0), 0.24, 2.6, M.Wood, LOG2) end
	local coal = disc(c, at * CF(0, 0.25, 0), 1.1, 0.24, M.CrackedLava, rgb(255, 112, 36))
	coal.Name = "Campfire"
	flame(coal, 1.35, 24)
	smoke(coal, 0.7, rgb(92, 88, 90))
	light(coal, rgb(255, 146, 66), 26, 2.3)
	for i = 0, 1 do disc(c, at * A(0, 0.5 + i * 2.1, 0) * CF(0, 0.55, 4.6) * A(0, 0, rad(90)), 0.6, 4.4, M.Wood, LOG) end
end

---------------------------------------------------------------- Frosthold
-- the crane of the dock swings its load over the gorge
local function crane(c, at)
	for i = -1, 1 do part(c, { Size = V3(1.9, 0.4, 5.8), CFrame = at * CF(i * 2, 0.55, 0), Material = M.WoodPlanks, Color = i == 0 and PLANK or LOG }) end
	for _, x in { -2.4, 2.4 } do part(c, { Size = V3(0.6, 0.6, 5.9), CFrame = at * CF(x, 0.2, 0), Material = M.Wood, Color = LOG2 }) end
	part(c, { Size = V3(0.9, 12, 0.9), CFrame = at * CF(1.4, 6.4, 0), Material = M.Wood, Color = LOG2 })
	local a, b = (at * CF(3.4, 11.4, 0)).Position, (at * CF(-7.4, 14, 0)).Position
	beam(c, a, b, 0.7, 0.7, M.Wood, LOG)
	beam(c, (at * CF(1.4, 6.6, 0)).Position, (at * CF(-2.6, 12.4, 0)).Position, 0.45, 0.45, M.Wood, LOG2)
	local top = at * CF(-7, 13.6, 0)
	local load = {
		disc(c, top * CF(0, -2.8, 0), 0.07, 5.6, M.Fabric, rgb(150, 128, 92)),
		part(c, { Size = V3(2.3, 2, 2.3), CFrame = top * CF(0, -6.6, 0), Material = M.WoodPlanks, Color = PLANK }),
		part(c, { Size = V3(2.45, 0.22, 2.45), CFrame = top * CF(0, -6.1, 0), Material = M.Fabric, Color = rgb(150, 128, 92) }),
		part(c, { Size = V3(0.24, 2.15, 2.45), CFrame = top * CF(0, -6.6, 0), Material = M.Fabric, Color = rgb(150, 128, 92) }),
	}
	hang(top, load, 6.6, "wood")
	-- a coil of rope and a row of fish that dry in the wind
	disc(c, at * CF(-1.6, 1, 1.9), 0.8, 0.5, M.Fabric, rgb(150, 128, 92))
	beam(c, (at * CF(1.4, 5.4, 0.3)).Position, (at * CF(1.4, 5.4, 4)).Position, 0.2, 0.2, M.Wood, LOG2)
	for i = 1, 5 do part(c, { Size = V3(0.12, 1.3, 0.42), CFrame = at * CF(1.4, 4.6, 0.5 + i * 0.62) * A(0, 0, rad(i % 2 * 8 - 4)), Material = M.Fabric, Color = rgb(156, 150, 146) }) end
end
-- a smithy: hearth, bellows and anvil under a roof full of snow
local function forge(c, at)
	part(c, { Size = V3(5.6, 0.4, 5.6), CFrame = at * CF(0, 0.12, 0), Material = M.Cobblestone, Color = STONE2 })
	part(c, { Size = V3(2.6, 2.6, 3.6), CFrame = at * CF(-1.4, 1.4, 0), Material = M.Cobblestone, Color = STONE })
	local coal = part(c, { Name = "Hearth", Size = V3(1.9, 0.3, 2.7), CFrame = at * CF(-1.3, 2.7, 0), Material = M.CrackedLava, Color = rgb(255, 118, 40) })
	flame(coal, 0.9, 16)
	light(coal, rgb(255, 136, 56), 24, 2.6)
	part(c, { Size = V3(1.5, 12, 2.2), CFrame = at * CF(-2.2, 7, 0), Material = M.Cobblestone, Color = STONE2 })
	disc(c, at * CF(1.4, 0.8, 0.5), 0.75, 1.5, M.Wood, LOG)
	part(c, { Size = V3(0.7, 0.8, 1.2), CFrame = at * CF(1.4, 1.9, 0.5), Material = M.Metal, Color = IRON })
	part(c, { Size = V3(0.95, 0.42, 2.3), CFrame = at * CF(1.4, 2.45, 0.5), Material = M.Metal, Color = rgb(74, 74, 80) })
	part(c, { Shape = Enum.PartType.Wedge, Size = V3(0.6, 0.4, 0.9), CFrame = at * CF(1.4, 2.45, 2.05) * A(0, math.pi, math.pi), Material = M.Metal, Color = rgb(74, 74, 80) })
	for _, x in { -2.7, 2.7 } do for _, z in { -2.7, 2.7 } do part(c, { Size = V3(0.45, 8, 0.45), CFrame = at * CF(x, 4, z), Material = M.Wood, Color = LOG2 }) end end
	slope(c, at, 3.6, 7.4, 7.4, 10.2, 0.35, M.WoodPlanks, LOG2)
	slope(c, at * CF(0, 0.42, 0), 3.3, 7, 7.5, 10.2, 0.5, M.Snow, SNOW)
	-- blades that hang to cool
	for i = -1, 1 do
		local top = at * CF(2.7, 6.8, i * 1.3)
		hang(top, { disc(c, top * CF(0, -0.4, 0), 0.05, 0.8, M.Metal, IRON), part(c, { Size = V3(0.09, 2.6, 0.36), CFrame = top * CF(0, -2.1, 0), Material = M.Metal, Color = rgb(164, 168, 178) }), part(c, { Size = V3(0.14, 0.16, 1), CFrame = top * CF(0, -0.85, 0), Material = M.Metal, Color = BRONZE }) }, 2, "wood")
	end
end
D.crane, D.forge = crane, forge

-- a longship drawn up on its trestles for the winter; it lies along z
local function ship(c, at)
	local long, n = 19, 8
	local function side(k, z, j)
		local u = z / long
		local wide = 4.4 * math.max(0, 1 - u * u) ^ 0.62
		return at * V3(k * wide * (0.42 + 0.58 * (j / 4) ^ 0.6), 2.2 + j * 0.95 + u * u * (2.6 + j * 0.75), z)
	end
	for _, k in { -1, 1 } do
		for j = 0, 4 do
			for i = 0, n - 1 do
				local z0, z1 = -long + i * 2 * long / n, -long + (i + 1) * 2 * long / n
				beam(c, side(k, z0, j), side(k, z1, j), 1.15 - j * 0.18, 1.24, M.Wood, j == 4 and rgb(118, 46, 34) or (i + j) % 2 == 0 and LOG or LOG2)
			end
		end
		for i = -3, 3 do
			local p = CF(side(k, i * 3.6, 4)) * at.Rotation * A(0, 0, rad(-80 * k)) * CF(0, 0.35, 0)
			disc(c, p, 1.35, 0.24, M.WoodPlanks, i % 2 == 0 and rgb(122, 42, 34) or rgb(172, 146, 84))
			ball(c, p * CF(0, 0.15, 0), 0.6, M.Metal, IRON)
		end
		-- stem and stern rise and curl; the stem ends in a head
		local last = side(1, k * long, 4)
		last = at * V3(0, at:PointToObjectSpace(last).Y, k * long)
		for i = 1, 5 do
			local a = i / 5
			local to = at * V3(0, 9.4 + a * 6, k * (long + 2.4 * math.sin(a * 2.4)))
			beam(c, last, to, 0.6, 0.9 - a * 0.25, M.Wood, LOG2)
			last = to
		end
		if k > 0 then
			local h = CFrame.lookAt(last, last + at.LookVector * -1)
			part(c, { Size = V3(0.8, 0.9, 1.7), CFrame = h * CF(0, 0.2, -0.6), Material = M.Wood, Color = LOG })
			for _, q in { -1, 1 } do part(c, { Shape = Enum.PartType.Wedge, Size = V3(0.16, 0.9, 0.7), CFrame = h * CF(q * 0.35, 1, 0.1), Material = M.Wood, Color = rgb(172, 146, 84) }) end
		else
			ball(c, CF(last), 1.3, M.Wood, LOG)
		end
	end
	part(c, { Size = V3(0.8, 0.8, long * 2), CFrame = at * CF(0, 2, 0), Material = M.Wood, Color = LOG2 })
	for i = -2, 2 do part(c, { Size = V3(6, 0.25, 3), CFrame = at * CF(0, 4.6, i * 5), Material = M.WoodPlanks, Color = PLANK }) end
	disc(c, at * CF(0, 14, 0), 0.42, 24, M.Wood, LOG2)
	disc(c, at * CF(0, 23, 0) * A(0, 0, rad(90)), 0.28, 15, M.Wood, LOG)
	-- half a sail, torn by the storm
	for i = 0, 7 do
		local x, y = -6.4 + i * 1.8, ({ 7, 9, 10, 7.4, 10.4, 5, 8, 3.6 })[i + 1]
		part(c, { Size = V3(1.84, y, 0.14), CFrame = at * CF(x, 22.8 - y / 2, math.sin(i * 1.3) * 0.3) * A(rad(4), rad(math.cos(i * 1.3) * 10), 0), Material = M.Fabric, Color = i % 2 == 0 and rgb(134, 46, 38) or rgb(196, 184, 160) })
	end
	for _, z in { -10, 0, 10 } do for _, k in { -1, 1 } do beam(c, at * V3(k * 4.4, 0, z), at * V3(0, 2.8, z), 0.5, 0.5, M.Wood, LOG) end end
end
-- where the iron of the north is melted
local function smelter(c, at)
	for i, q in { { 8, 7 }, { 6.6, 7 }, { 5.2, 8 } } do disc(c, at * CF(0, ({ 3, 10, 17.4 })[i], 0), q[1], q[2], M.Cobblestone, i == 2 and STONE or STONE2) end
	disc(c, at * CF(0, 21.8, 0), 5.7, 1.2, M.Slate, STONE)
	local top = disc(c, at * CF(0, 22.3, 0), 4.4, 0.5, M.CrackedLava, rgb(255, 104, 34))
	top.Name = "Melt"
	flame(top, 3.4, 16)
	smoke(top, 2, rgb(70, 64, 66))
	light(top, rgb(255, 128, 50), 40, 3)
	-- the mouth glows, and what runs out of it lights the snow
	part(c, { Size = V3(1.4, 5.4, 5), CFrame = at * CF(-7.4, 2.8, 0), Material = M.Neon, Color = rgb(255, 116, 40) })
	for _, z in { -3, 3 } do part(c, { Size = V3(2.4, 6.6, 1.4), CFrame = at * CF(-7.6, 3, z), Material = M.Cobblestone, Color = STONE }) end
	part(c, { Size = V3(2.6, 1.4, 7.6), CFrame = at * CF(-7.6, 6.6, 0), Material = M.Cobblestone, Color = STONE })
	part(c, { Size = V3(9, 0.3, 1.2), CFrame = at * CF(-12, 0.25, 0), Material = M.CrackedLava, Color = rgb(255, 104, 34) })
	for i = 0, 2 do disc(c, at * CF(-13 + i * 0.4, 1, -7 + i * 1.7) * A(0, 0, rad(90)), 0.75, 6 - i, M.Wood, LOG:Lerp(LOG2, i / 3)) end
	-- a wooden stair and a crane beam
	for _, k in { -1, 1 } do beam(c, at * V3(3, 0, k * 11), at * V3(0, 15, k * 6.6), 0.6, 0.6, M.Wood, LOG2) end
	beam(c, at * V3(4, 24, 0), at * V3(-14, 25, 0), 0.9, 0.9, M.Wood, LOG2)
	local t = at * CF(-12.6, 24.6, 0)
	hang(t, { disc(c, t * CF(0, -4, 0), 0.1, 8, M.Metal, IRON), disc(c, t * CF(0, -9, 0), 1.5, 2.2, M.CorrodedMetal, IRON), disc(c, t * CF(0, -8.2, 0), 1.2, 0.8, M.CrackedLava, rgb(255, 110, 36)) }, 9, "wood")
end

---------------------------------------------------------------- Moongarden
function D.bamboo(c, at, rng, n)
	local k = rng:NextNumber(0.86, 1.08)
	if real(c, "Bamboo", at * A(0, rng:NextInteger(0, 1) * math.pi, 0), V3(k, k, k)) then return end
	for _ = 1, n do
		local p = at * CF(rng:NextNumber(-1.7, 1.7), 0, rng:NextNumber(-0.7, 0.7)) * A(rad(rng:NextNumber(-5, 5)), rng:NextNumber(0, 6), rad(rng:NextNumber(2, 7)))
		local h = rng:NextNumber(11, 18)
		local tone = rgb(92, 122, 66):Lerp(rgb(132, 140, 78), rng:NextNumber())
		disc(c, p * CF(0, h / 2, 0), 0.19, h, M.SmoothPlastic, tone)
		for i = 1, 3 do disc(c, p * CF(0, h * i * 0.24, 0), 0.23, 0.12, M.SmoothPlastic, tone:Lerp(Color3.new(), 0.35)) end
		for i = 1, 5 do
			local a = i * 2.4
			part(c, { CastShadow = i % 2 == 0, Shape = Enum.PartType.Wedge, Size = V3(0.08, 0.7, 2.6), CFrame = p * CF(0, h * (0.62 + i * 0.075), 0) * A(0, a, 0) * CF(0, 0, 1.4) * A(rad(24), 0, rad(70)), Material = M.LeafyGrass, Color = rgb(84, 116, 62) })
		end
	end
end
function D.hedge(c, s, at, rng)
	part(c, { Size = V3(s.hx * 2, 0.9, s.hz * 2), CFrame = at * CF(0, 0.4, 0), Material = M.Granite, Color = STONE })
	part(c, { Size = V3(s.hx * 2 - 0.6, 0.3, s.hz * 2 - 0.6), CFrame = at * CF(0, 0.82, 0), Material = M.Ground, Color = rgb(66, 52, 42) })
	-- the bushes stand along the longer side
	local long = math.max(s.hx, s.hz)
	local turn = s.hx < s.hz and A(0, rad(90), 0) or CF()
	if Scenery.green() then
		local n = math.round(long * 2 / 3.6)
		for i = 1, n do
			local k = rng:NextNumber(0.94, 1.1)
			real(c, "Bush", at * turn * CF(-long + (i - 0.5) * 2 * long / n, 0.8, rng:NextNumber(-0.12, 0.12)) * A(0, rng:NextInteger(0, 1) * math.pi, 0), V3(k, k, 0.94))
		end
		return
	end
	local n = math.round(long * 0.95)
	for i = 1, n do
		local x = -long + (i - 0.5) * 2 * long / n
		local big = rng:NextNumber(2.5, 3.2)
		local b = at * turn * CF(x, 1.9 + rng:NextNumber(-0.1, 0.3), rng:NextNumber(-0.2, 0.2))
		ball(c, b * A(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0), big, M.LeafyGrass, rgb(58, 88, 54):Lerp(rgb(88, 112, 62), rng:NextNumber()))
		ball(c, b * CF(rng:NextNumber(-0.7, 0.7), 1, rng:NextNumber(-0.4, 0.4)), big * 0.7, M.LeafyGrass, rgb(74, 104, 60))
		for _ = 1, 3 do
			local d = V3(rng:NextNumber(-1, 1), rng:NextNumber(0, 1), rng:NextNumber(-1, 1)).Unit
			ball(c, b * CF(d * big * 0.5), 0.34, M.SmoothPlastic, i % 3 == 0 and rgb(250, 238, 214) or rgb(236, 128, 158), { CastShadow = false })
		end
	end
end
function D.pond(c, s, at, rng)
	part(c, { Size = V3(s.hx * 2 - 0.6, 0.5, s.hz * 2 - 0.6), CFrame = at * CF(0, 0.3, 0), Material = M.Glass, Color = rgb(24, 58, 70), Reflectance = 0.3, CastShadow = false })
	-- a rim of stones that nobody has cut
	local round = 2 * (s.hx + s.hz) / 0.92
	for i = 0, round do
		local t = i / round * 4 * (s.hx + s.hz)
		local x, z
		if t < 2 * s.hx then x, z = -s.hx + t, -s.hz
		elseif t < 2 * s.hx + 2 * s.hz then x, z = s.hx, -s.hz + t - 2 * s.hx
		elseif t < 4 * s.hx + 2 * s.hz then x, z = s.hx - (t - 2 * s.hx - 2 * s.hz), s.hz
		else x, z = -s.hx, s.hz - (t - 4 * s.hx - 2 * s.hz) end
		part(c, { Size = V3(rng:NextNumber(1.5, 2.3), rng:NextNumber(0.9, 1.6), rng:NextNumber(1.2, 1.7)), CFrame = at * CF(x * 0.95, 0.35, z * 0.93) * A(rng:NextNumber(-0.2, 0.2), rng:NextNumber(0, 3), rng:NextNumber(-0.2, 0.2)), Material = M.Slate, Color = STONE:Lerp(STONE2, rng:NextNumber()) })
	end
	local green = Scenery.green()
	if green then
		for i, q in { { -0.5, 0.36 }, { 0.44, -0.30 }, { 0.02, -0.52 } } do real(c, "Lilies", at * CF(q[1] * s.hx, 0.57, q[2] * s.hz) * A(0, i * 2.2, 0), V3(1, 1, 1) * (1.05 - i * 0.08)) end
		for i, q in { { -0.93, -0.8 }, { -0.98, 0.3 }, { 0.9, 0.86 }, { 0.98, -0.35 }, { 0.3, 0.96 } } do real(c, "Reeds", at * CF(q[1] * s.hx, 0.3, q[2] * s.hz) * A(0, i * 1.7, 0), V3(0.8, rng:NextNumber(0.85, 1.15), 0.8)) end
	end
	for i = 1, green and 0 or 14 do
		local p = at * CF(rng:NextNumber(-0.8, 0.8) * s.hx, 0.58, rng:NextNumber(-0.72, 0.72) * s.hz) * A(0, rng:NextNumber(0, 6), 0)
		disc(c, p, rng:NextNumber(0.5, 0.95), 0.07, M.LeafyGrass, rgb(70, 112, 64))
		if i % 3 == 0 then
			for q = 0, 5 do part(c, { CastShadow = false, Shape = Enum.PartType.Wedge, Size = V3(0.16, 0.5, 0.42), CFrame = p * A(0, q * 1.047, 0) * CF(0, 0.28, 0.24) * A(rad(20), 0, 0), Material = M.SmoothPlastic, Color = rgb(246, 178, 200) }) end
			ball(c, p * CF(0, 0.24, 0), 0.24, M.Neon, rgb(255, 214, 120), { CastShadow = false })
		end
	end
	for i = 1, 5 do
		local tone = i % 2 == 0 and rgb(236, 232, 226) or rgb(232, 108, 44)
		D.fish[#D.fish + 1] = {
			at = at, a = i * 1.3, r = rng:NextNumber(0.35, 0.8), v = rng:NextNumber(0.16, 0.34) * (i % 2 == 0 and -1 or 1), hx = s.hx - 1.4, hz = s.hz - 1.4,
			body = part(c, { Name = "Koi", CastShadow = false, Size = V3(0.3, 0.1, 1.15), Material = M.SmoothPlastic, Color = tone }),
			tail = part(c, { Name = "Koi", CastShadow = false, Size = V3(0.14, 0.08, 0.55), Material = M.SmoothPlastic, Color = tone:Lerp(rgb(236, 232, 226), 0.4) }),
		}
	end
end
-- a red paper lantern that hangs from a beam
function D.paper(c, top, long, bright)
	local parts = { disc(c, top * CF(0, -long / 2, 0), 0.05, long, M.Fabric, rgb(60, 44, 36)) }
	local body = ball(c, top * CF(0, -long - 0.75, 0), 1.5, M.Neon, rgb(236, 74, 42), { Name = "Paper", CastShadow = false })
	parts[2] = body
	for i, y in { -0.1, -1.45 } do parts[2 + i] = disc(c, top * CF(0, -long + y, 0), 0.45, 0.2, M.Wood, rgb(44, 32, 28)) end
	parts[5] = part(c, { CastShadow = false, Size = V3(0.16, 0.9, 0.16), CFrame = top * CF(0, -long - 2, 0), Material = M.Fabric, Color = rgb(226, 170, 70) })
	if bright then light(body, rgb(255, 120, 66), 15, 1.3) end
	hang(top, parts, long + 0.8, "clay")
end
-- two posts and a beam with lanterns, across a way
function D.gate(c, at, half, high)
	for _, k in { -1, 1 } do
		disc(c, at * CF(k * half, high / 2, 0), 0.5, high, M.Wood, RED)
		disc(c, at * CF(k * half, 0.4, 0), 0.85, 0.8, M.Granite, STONE)
	end
	part(c, { Size = V3(half * 2 + 4, 0.8, 0.9), CFrame = at * CF(0, high, 0), Material = M.Wood, Color = RED })
	part(c, { Size = V3(half * 2 + 5.4, 0.45, 1.5), CFrame = at * CF(0, high + 0.6, 0), Material = M.Slate, Color = TILE })
	part(c, { Size = V3(half * 2, 0.5, 0.5), CFrame = at * CF(0, high - 2, 0), Material = M.Wood, Color = RED })
	for i, x in { -half * 0.55, 0, half * 0.55 } do D.paper(c, at * CF(x, high - 2.2, 0), 0.7, i == 2) end
end
local function bell(c, at)
	disc(c, at * CF(0, 0.3, 0), 3, 0.7, M.Granite, STONE)
	for _, x in { -1.6, 1.6 } do for _, z in { -1.6, 1.6 } do disc(c, at * CF(x, 5.6, z) * A(rad(z), 0, rad(-x)), 0.34, 10.4, M.Wood, RED) end end
	for _, y in { 9.4, 10.6 } do
		for _, k in { -1, 1 } do
			part(c, { Size = V3(4.4, 0.45, 0.45), CFrame = at * CF(0, y, k * 1.5), Material = M.Wood, Color = RED })
			part(c, { Size = V3(0.45, 0.45, 4.4), CFrame = at * CF(k * 1.5, y, 0), Material = M.Wood, Color = RED })
		end
	end
	hip(c, at, 3.7, 3.7, 10.8, 13.6, M.ClayRoofTiles, TILE)
	ball(c, at * CF(0, 13.7, 0), 0.8, M.Metal, BRONZE)
	local top = at * CF(0, 9.6, 0)
	local parts = { disc(c, top * CF(0, -0.4, 0), 0.12, 1, M.Metal, IRON) }
	for i, q in { { -1.2, 0.75, 0.7 }, { -2.1, 1.02, 1.5 }, { -3.4, 1.14, 1.4 }, { -4.2, 1.3, 0.4 } } do parts[i + 1] = disc(c, top * CF(0, q[1], 0), q[2], q[3], M.Metal, i == 4 and BRONZE:Lerp(Color3.new(1, 1, 1), 0.12) or BRONZE) end
	hang(top, parts, 3, "bell")
	-- two lanterns at its corners, so it is found in the dark
	for _, k in { -1, 1 } do D.paper(c, at * CF(k * 3.1, 11, k * 3.1), 1, true) end
end
-- the tree that was here before the walls: a rope of straw around it and wishes in its branches
local function elder(c, at, rng)
	if not real(c, "Tree", at * A(0, 2.1, 0), V3(1.42, 1.32, 1.42)) then return false end
	for i = 0, 11 do
		local p = at * A(0, i / 12 * math.pi * 2, 0) * CF(0, 5.2 + math.sin(i * 1.05) * 0.12, 2)
		disc(c, p * A(0, 0, rad(90)), 0.3, 1.2, M.Fabric, rgb(206, 178, 112))
		if i % 3 == 0 then for q = 0, 2 do part(c, { CastShadow = false, Size = V3(0.5, 0.5, 0.05), CFrame = p * CF((q % 2 - 0.5) * 0.24, -0.5 - q * 0.45, 0.3), Material = M.Fabric, Color = rgb(244, 242, 234) }) end end
	end
	for i = 1, 6 do
		local a = i * 1.05 + 0.3
		D.paper(c, CF(at.Position + V3(math.cos(a) * (6 + i % 2 * 2.6), 15.5 - i % 3, math.sin(a) * (6 + i % 2 * 2.6))), rng:NextNumber(1.6, 3), i % 3 == 0)
	end
	return true
end
D.bell, D.elder = bell, elder
-- a burner of bronze whose smoke never ends
function D.incense(c, at)
	for i = 0, 2 do disc(c, at * A(0, i * 2.1, 0) * CF(0, 0.6, 0.8), 0.17, 1.4, M.Metal, BRONZE) end
	disc(c, at * CF(0, 1.6, 0), 1.2, 1.2, M.Metal, BRONZE)
	disc(c, at * CF(0, 2.3, 0), 1.36, 0.25, M.Metal, BRONZE:Lerp(Color3.new(1, 1, 1), 0.12))
	for _, k in { -1, 1 } do part(c, { Size = V3(0.2, 1, 0.7), CFrame = at * CF(k * 1.25, 2.7, 0), Material = M.Metal, Color = BRONZE }) end
	local ash = disc(c, at * CF(0, 2.42, 0), 1.05, 0.08, M.Neon, rgb(210, 96, 48))
	smoke(ash, 0.6, rgb(190, 196, 208))
end

---------------------------------------------------------------- what grows by itself
-- Grass at the foot of the walls, straw that looks out of the snow: only where nobody walks, so it hides no feet.
-- kind: the piece; luck: how much of the ground beside a wall it takes; bare: how far from the middle the paving goes
local FOOT = { GardenWall = 0.35, Temple = 0.5, Palisade = 0.5, Longhouse = 0.4, Hall = 0.4, Hedge = 0.3, Pond = 1.3, Crates = 0.4, Logs = 0.5, Sled = 0.3 }
local ROUND = { Tree = 5, Elder = 5, Rock = 6, Lantern = 3, Runestone = 4, Tower = 9, Pavilion = 10 }
function D.wild(c, g, field, kind, luck, bare)
	if not Scenery.green() then return 0 end
	local rng, n = Random.new(23), 0
	local function put(x, z)
		if rng:NextNumber() > luck or x * x + z * z < bare * bare or math.abs(x) > g.hx or math.abs(z) > g.hz then return end
		if field:void(x, z) then return end
		local near, deep = field:beside(x, z, 0.1)
		if deep or near and near < 0.15 then return end
		for _, q in g.zones or {} do if (x - q.x) ^ 2 + (z - q.z) ^ 2 < (q.r + 1) ^ 2 then return end end
		local k = rng:NextNumber(0.75, 1.3)
		real(c.root, kind, CF(x, field:height(x, z), z) * A(0, rng:NextNumber(0, 6), 0), V3(k, k * rng:NextNumber(0.85, 1.2), k))
		n += 1
	end
	for _, s in g.solids do
		if s.pit then continue end
		if s.r then
			for i = 1, ROUND[s.p] or 0 do
				local a = i / ROUND[s.p] * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
				put(s.x + math.cos(a) * (s.r + 0.7), s.z + math.sin(a) * (s.r + 0.7))
			end
		elseif FOOT[s.p] then
			local at, off = CF(s.x, 0, s.z) * A(0, s.a, 0), FOOT[s.p] + 0.35
			for _, q in { { s.hx, s.hz, V3(1, 0, 0), V3(0, 0, 1) }, { s.hz, s.hx, V3(0, 0, 1), V3(1, 0, 0) } } do
				if q[1] < 2 then continue end
				for _, k in { -1, 1 } do
					for t = -q[1] + 1, q[1] - 1, 3.1 do
						local w = at * (q[3] * (t + rng:NextNumber(-1, 1)) + q[4] * k * (q[2] + off + rng:NextNumber(0, 0.5)))
						put(w.X, w.Z)
					end
				end
			end
		end
	end
	-- and along the edge of the map
	for _, k in { -1, 1 } do
		for t = -g.hx + 2, g.hx - 2, 3.4 do put(t + rng:NextNumber(-1, 1), k * (g.hz - 0.7)) end
		for t = -g.hz + 2, g.hz - 2, 3.4 do put(k * (g.hx - 0.7), t + rng:NextNumber(-1, 1)) end
	end
	return n
end
-- a creeper on a wall 2 * half studs long. both: seen from both sides; otherwise only from the side it faces
function D.ivy(c, at, half, both)
	if not Scenery.green() then return end
	c.vine = c.vine or Random.new(61)
	for x = -half + 4, half - 3, 8 do
		if c.vine:NextNumber() > 0.42 then continue end
		local turn = both and c.vine:NextNumber() < 0.5 and A(0, math.pi, 0) or CF()
		local k = c.vine:NextNumber(0.9, 1.35)
		real(c.root, "Ivy", at * turn * CF(x + c.vine:NextNumber(-1.6, 1.6), 1.5, 0.78), V3(k, k * c.vine:NextNumber(0.9, 1.2), 1))
	end
end

---------------------------------------------------------------- what stands on a whole map
-- c: the open map as Client.Grounds keeps it (root, rng, hx, hz, cold); field: Shared.Field
function D.put(c, id, g, field)
	local root, rng = c.root, c.rng
	local function free(x, z, r)
		local d, deep = field:beside(x, z, r)
		return not d and not deep
	end
	if id == "Frosthold" then D.wild(c, g, field, "Hay", 0.34, g.zones and 24 or 23)
	elseif g.zones then D.wild(c, g, field, "Grass", 0.62, 22) end
	if g.siege then
		for _, k in { 1, -1 } do
			-- light at both gates, on both sides of the wall, and at the small ways in
			for _, z in { 40, -44 } do for _, s in { 1, -1 } do D.torch(root, CF(9.4 * k, 0, z + s * 1.9), s > 0) end end
			for _, x in { 40.6, 51.4 } do D.torch(root, CF(x * k, 0, 42), false) end
			D.torch(root, CF(12 * k, 0, -98), true)
			D.torch(root, CF(12 * k, 0, -112), false)
			D.rack(root, CF(54 * k, 0, -44 - 2 * k) * A(0, k > 0 and 0 or math.pi, 0), rgb(150, 120, 62))
			D.rack(root, CF(30 * k, 0, 37.8) * A(0, 0, 0), rgb(56, 74, 96))
			D.rack(root, CF(24 * k, 0, 126.6) * A(0, math.pi, 0))
		end
		return
	end
	if id == "Frosthold" then
		if g.zones then
			ship(root, CF(-134, -1.6, 11) * A(0, rad(8), 0))
			smelter(root, CF(134, -2, -12))
			for _, k in { 1, -1 } do
				for _, p in { { -66.6, 80.4 }, { -79.4, 80.4 }, { 64.6, 80.4 }, { 77.4, 80.4 }, { -50.6, 36.6 }, { -21.4, 36.6 }, { -21, -24 }, { -84.4, -44 }, { -69.6, -44 }, { -84.4, -58 }, { -69.6, -58 } } do
					D.torch(root, CF(p[1] * k, 0, p[2] * k) * A(0, rng:NextNumber(0, 6), 0), math.abs(p[1]) < 60)
				end
				D.rack(root, CF(-36 * k, 0, 83.8 * k) * A(0, k > 0 and math.pi or 0, 0))
				D.rack(root, CF(50 * k, 0, 83.8 * k) * A(0, k > 0 and math.pi or 0, 0), rgb(56, 74, 96))
				D.rack(root, CF(-20.9 * k, 0, -34 * k) * A(0, k > 0 and rad(-90) or rad(90), 0), rgb(150, 120, 62))
				D.fire(root, CF(-34 * k, 0, 97 * k), rng)
			end
		else
			for _, k in { 1, -1 } do
				D.rack(root, CF(-8 * k, 0, (g.hz + 0.4) * k) * A(0, k > 0 and 0 or math.pi, 0))
				for _, x in { -5.4, 5.4 } do D.torch(root, CF(x * k, 0, (g.hz + 0.4) * k), true) end
			end
		end
	elseif g.zones then
		for _, k in { 1, -1 } do
			D.gate(root, CF(0, 0, 80 * k), 11.4, 12.5)
			D.incense(root, CF(-60 * k, 0, 69.4 * k))
			for _, p in { { -96, 76, 0 }, { -78, 77.4, 0 }, { -40.6, 34, 90 }, { -40.4, -30, 90 }, { -96, -72, 0 }, { 96, 99, 0 }, { 40, 99.4, 0 }, { -34, 99.4, 0 } } do
				if free(p[1] * k, p[2] * k, 0.4) then D.bamboo(root, CF(p[1] * k, 0, p[2] * k) * A(0, rad(p[3]), 0), rng, 6) end
			end
			-- stepping stones from the pond to the pavilion
			for i = 0, 6 do disc(root, CF((-54 + i * 2.7) * k, 0.02, (-65 + math.sin(i) * 0.8) * k), rng:NextNumber(0.9, 1.2), 0.3, M.Slate, STONE) end
		end
	else
		for _, k in { 1, -1 } do
			D.gate(root, CF(0, 0, (g.hz + 0.4) * k), 7, 11.5)
			for _, x in { -20, 20 } do D.incense(root, CF(x, 0, (g.hz + 0.2) * k)) end
		end
	end
end
-- the ring above the fire has racks along its wall
function D.ring(parent)
	for i, deg in { 52, 90, 128, 232, 270, 308 } do
		local a = rad(deg)
		D.rack(parent, CF(math.cos(a) * 40.6, 0, math.sin(a) * 40.6) * A(0, -a - rad(90), 0) * A(0, math.pi, 0), i % 2 == 0 and rgb(56, 74, 96) or nil)
	end
end

-- once a frame: the fish in the pond, while somebody is near enough to see them
function D.step(clock, eye)
	for _, f in D.fish do
		if eye and (f.at.Position - eye).Magnitude > 60 then continue end
		local a = f.a + clock * f.v
		local function at(b) return f.at * V3(math.cos(b) * f.hx * f.r, 0.53, math.sin(b) * f.hz * f.r * (0.8 + 0.2 * math.sin(b * 2 + f.a))) end
		local p, q = at(a), at(a + (f.v > 0 and 0.03 or -0.03))
		local c = CFrame.lookAt(p, q) * A(0, math.sin(clock * 6 + f.a) * 0.12, 0)
		f.body.CFrame = c
		f.tail.CFrame = c * CF(0, 0, 0.55) * A(0, math.sin(clock * 6 + f.a - 1) * 0.5, 0) * CF(0, 0, 0.24)
	end
end

---------------------------------------------------------------- what can be broken
local STOCK = { Frosthold = { "Barrel", "Crate", "Barrel", "Crate", "Barrel" }, Moongarden = { "Pot", "Pot", "Barrel", "Pot", "Lamp" }, Causeway = { "Barrel", "Pot", "Crate", "Barrel" } }
local WALLS = { Palisade = true, Longhouse = true, Hall = true, GardenWall = true, Temple = true, Crates = true, Logs = true, Sled = true }
-- list of { kind, place }: always the same for a map, in small groups along its walls and away from the ways
function D.spots(id, mode, field)
	local g, rng, out = Maps.ground(id, mode), Random.new(77), {}
	local stock = STOCK[id]
	local function group(x, z, along)
		local n = rng:NextInteger(1, 3)
		for i = 1, n do
			local px, pz = x + along.X * (i - (n + 1) / 2) * 2.7 + rng:NextNumber(-0.2, 0.2), z + along.Z * (i - (n + 1) / 2) * 2.7 + rng:NextNumber(-0.2, 0.2)
			local kind = stock[rng:NextInteger(1, #stock)]
			local near, deep = field:beside(px, pz, 1.2)
			local bad = deep or near and near < 1 or field:void(px, pz)
			for _, q in g.zones or {} do if (px - q.x) ^ 2 + (pz - q.z) ^ 2 < (q.r + 4) ^ 2 then bad = true end end
			for _, q in g.nodes or {} do if (px - q[1]) ^ 2 + (pz - q[2]) ^ 2 < 16 then bad = true end end
			for _, q in out do if (px - q[2].X) ^ 2 + (pz - q[2].Z) ^ 2 < 5.5 then bad = true end end
			if not bad then out[#out + 1] = { kind, CF(px, field:height(px, pz), pz) * A(0, rng:NextNumber(0, 6), 0) } end
		end
	end
	if g.radius then
		for i, deg in { 32, 46, 74, 104, 122, 146, 214, 228, 256, 284, 302, 326 } do
			local a = rad(deg)
			if i % 6 ~= 0 then group(math.cos(a) * (g.radius - 0.6), math.sin(a) * (g.radius - 0.6), V3(-math.sin(a), 0, math.cos(a))) end
		end
		return out
	end
	for _, s in g.solids do
		if WALLS[s.p] and not s.r then
			local at = CF(s.x, 0, s.z) * A(0, s.a, 0)
			for _, k in { -1, 1 } do
				-- along both long sides, and the short ones of a house
				for _, q in { { V3(1, 0, 0), s.hx, V3(0, 0, k), s.hz }, { V3(0, 0, 1), s.hz, V3(k, 0, 0), s.hx } } do
					if q[2] > 4 then
						for t = -q[2] + 5, q[2] - 5, 13 do
							if rng:NextNumber() < (g.zones and 0.32 or 0.5) then
								local p = at * (q[1] * (t + rng:NextNumber(-2, 2)) + q[3] * (q[4] + 1.7))
								group(p.X, p.Z, at:VectorToWorldSpace(q[1]))
							end
						end
					end
				end
			end
		end
	end
	-- and along the edge of the map
	local step, luck = g.zones and 17 or 8, g.zones and 0.35 or 0.7
	for _, k in { -1, 1 } do
		for t = -g.hx + 7, g.hx - 7, step do
			if math.abs(t) > 9 and rng:NextNumber() < luck then group(t, k * (g.hz - 0.9), V3(1, 0, 0)) end
		end
		for t = -g.hz + 7, g.hz - 7, step do
			if (id ~= "Moongarden" or not g.zones) and rng:NextNumber() < luck then group(k * (g.hx - 0.9), t, V3(0, 0, 1)) end
		end
	end
	return out
end

return D
