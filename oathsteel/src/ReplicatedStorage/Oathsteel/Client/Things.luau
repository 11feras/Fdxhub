-- OATHSTEEL things: what lies on a big field and can be taken. Boosts turn over a stone plinth, offerings are gilded
-- caskets that somebody carries home on the back, and the bowl on a shrine burns while an offering lies in it.
-- Whoever the enemy may see through walls gets an outline here. It only draws; War and its modes decide.
local World = require(script.Parent.World)
local V3, CF, A, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local M = Enum.Material
local rgb = Color3.fromRGB
local part, disc = World.part, World.disc
local Things = {}
Things.__index = Things

local GOLD, DARK, STONE = rgb(226, 176, 84), rgb(66, 40, 34), rgb(112, 112, 122)
Things.Tone = { Edge = rgb(255, 104, 62), Heal = rgb(108, 224, 128), Stout = rgb(106, 170, 255), Speed = rgb(250, 214, 96), Wall = rgb(106, 170, 255), Sight = rgb(196, 138, 255) }
local FAR = CF(0, -300, 0)

-- a body: parts with their place on it, moved together
local function piece(parent, props, at)
	props.CastShadow = props.CastShadow or false
	return { part(parent, props), at }
end
local function gem(root, id)
	local tone, list = Things.Tone[id], {}
	local function add(props, at) props.Name = "Boost" list[#list + 1] = piece(root, props, at) end
	local glass = { Material = M.Neon, Color = tone }
	local function neon(size, at, shape) add({ Size = size, Material = glass.Material, Color = glass.Color, Shape = shape }, at) end
	if id == "Edge" then
		add({ Size = V3(0.34, 2.3, 0.12), Material = M.Metal, Color = rgb(206, 210, 220), CastShadow = true }, CF(0, 0.5, 0))
		neon(V3(0.1, 2.1, 0.15), CF(0, 0.5, 0))
		add({ Size = V3(1.2, 0.2, 0.26), Material = M.Metal, Color = GOLD }, CF(0, -0.72, 0))
		add({ Size = V3(0.2, 0.7, 0.2), Material = M.Leather, Color = DARK }, CF(0, -1.14, 0))
		add({ Size = V3(1, 1, 1) * 0.36, Shape = Enum.PartType.Ball, Material = M.Metal, Color = GOLD }, CF(0, -1.56, 0))
	elseif id == "Heal" then
		add({ Size = V3(1, 1, 1) * 1.5, Shape = Enum.PartType.Ball, Material = M.Glass, Color = tone, Transparency = 0.45 }, CF(0, -0.2, 0))
		neon(V3(1, 1, 1) * 1.05, CF(0, -0.26, 0), Enum.PartType.Ball)
		add({ Size = V3(0.7, 0.55, 0.55), Shape = Enum.PartType.Cylinder, Material = M.Glass, Color = tone, Transparency = 0.35 }, CF(0, 0.7, 0) * A(0, 0, rad(90)))
		add({ Size = V3(0.3, 0.62, 0.62), Shape = Enum.PartType.Cylinder, Material = M.Wood, Color = DARK }, CF(0, 1.08, 0) * A(0, 0, rad(90)))
	elseif id == "Speed" then
		for _, k in { -1, 1 } do
			for i = 0, 2 do
				add({ Size = V3(0.12, 0.42, 1.5 - i * 0.28), Shape = Enum.PartType.Wedge, Material = M.Metal, Color = GOLD, CastShadow = i == 0 }, CF(k * (0.4 + i * 0.12), 0.5 - i * 0.42, 0.1) * A(rad(-24 + i * 14), rad(90 + 78 * k), 0))
			end
		end
		neon(V3(1, 1, 1) * 0.7, CF(), Enum.PartType.Ball)
	else
		add({ Size = V3(0.22, 1.9, 1.9), Shape = Enum.PartType.Cylinder, Material = M.Metal, Color = rgb(150, 156, 170), CastShadow = true }, A(0, rad(90), 0))
		neon(V3(0.26, 1.35, 1.35), A(0, rad(90), 0), Enum.PartType.Cylinder)
		add({ Size = V3(0.32, 1.1, 1.1), Shape = Enum.PartType.Cylinder, Material = M.Metal, Color = rgb(112, 118, 134) }, A(0, rad(90), 0))
		add({ Size = V3(1, 1, 1) * 0.6, Shape = Enum.PartType.Ball, Material = M.Metal, Color = GOLD }, CF())
	end
	return list
end
local function casket(root)
	local list = {}
	local function add(props, at) props.Name = "Offering" list[#list + 1] = piece(root, props, at) end
	add({ Size = V3(1.9, 1, 1.15), Material = M.Wood, Color = DARK, CastShadow = true }, CF())
	add({ Size = V3(1.9, 1.15, 1.15), Shape = Enum.PartType.Cylinder, Material = M.Wood, Color = DARK, CastShadow = true }, CF(0, 0.46, 0))
	for _, x in { -0.8, 0, 0.8 } do
		add({ Size = V3(0.16, 1.06, 1.24), Material = M.Metal, Color = GOLD }, CF(x, 0, 0))
		add({ Size = V3(0.16, 1.26, 1.26), Shape = Enum.PartType.Cylinder, Material = M.Metal, Color = GOLD }, CF(x, 0.46, 0))
	end
	add({ Size = V3(1.98, 0.14, 1.24), Material = M.Metal, Color = GOLD }, CF(0, 0.44, 0))
	add({ Size = V3(1.98, 0.14, 1.24), Material = M.Metal, Color = GOLD }, CF(0, -0.46, 0))
	add({ Size = V3(0.42, 0.46, 0.14), Material = M.Neon, Color = rgb(255, 206, 120) }, CF(0, 0.3, -0.62))
	return list
end
local function lamp(parent, tone, range, power)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows, l.Parent = tone, range, power, false, parent
	return l
end

-- the ram: a tree trunk with an iron head that hangs in a roofed cart. Its middle is the origin, it looks to -z
local function ram(root)
	local list, log = {}, {}
	local WOOD, WOOD2, IRON, HIDE = rgb(108, 82, 60), rgb(72, 54, 42), rgb(74, 72, 76), rgb(104, 84, 66)
	local function add(to, props, at) props.Name = "Ram" props.CastShadow = true to[#to + 1] = piece(root, props, at) end
	local function wheel(x, z)
		add(list, { Size = V3(0.5, 2.9, 2.9), Shape = Enum.PartType.Cylinder, Material = M.Wood, Color = WOOD2 }, CF(x, 1.45, z))
		add(list, { Size = V3(0.6, 0.8, 0.8), Shape = Enum.PartType.Cylinder, Material = M.Metal, Color = IRON }, CF(x, 1.45, z))
		add(list, { Size = V3(0.56, 2.7, 0.3), Material = M.CorrodedMetal, Color = IRON }, CF(x, 1.45, z) * A(rad(38), 0, 0))
		add(list, { Size = V3(0.56, 2.7, 0.3), Material = M.CorrodedMetal, Color = IRON }, CF(x, 1.45, z) * A(rad(-52), 0, 0))
	end
	for _, k in { -1, 1 } do
		add(list, { Size = V3(0.6, 0.7, 11), Material = M.Wood, Color = WOOD }, CF(k * 1.7, 1.9, 0))
		for _, z in { -4.6, 0, 4.6 } do
			add(list, { Size = V3(0.55, 6, 0.55), Material = M.Wood, Color = WOOD }, CF(k * 1.35, 4.8, z) * A(0, 0, rad(k * 9)))
			add(list, { Size = V3(0.16, 3.2, 0.16), Material = M.Metal, Color = IRON }, CF(k * 0.6, 5.7, z) * A(0, 0, rad(k * 12)))
		end
		for _, z in { -3.7, 3.7 } do wheel(k * 2.15, z) end
		-- a roof of hides keeps the arrows off
		add(list, { Size = V3(3.1, 0.35, 11.6), Material = M.Leather, Color = HIDE }, CF(k * 1.15, 8.1, 0) * A(0, 0, rad(-k * 38)))
		add(list, { Size = V3(3.2, 0.4, 0.45), Material = M.Wood, Color = WOOD2 }, CF(k * 1.15, 8.2, -5.7) * A(0, 0, rad(-k * 38)))
		add(list, { Size = V3(3.2, 0.4, 0.45), Material = M.Wood, Color = WOOD2 }, CF(k * 1.15, 8.2, 5.7) * A(0, 0, rad(-k * 38)))
	end
	for _, z in { -4.6, 0, 4.6 } do add(list, { Size = V3(3.6, 0.6, 0.6), Material = M.Wood, Color = WOOD2 }, CF(0, 1.9, z)) end
	add(list, { Size = V3(0.6, 0.6, 12), Material = M.Wood, Color = WOOD2 }, CF(0, 9.1, 0))
	-- the trunk swings by itself
	add(log, { Size = V3(12.4, 1.7, 1.7), Shape = Enum.PartType.Cylinder, Material = M.Wood, Color = WOOD }, CF(0, 4, -0.6) * A(0, rad(90), 0))
	for _, z in { -5.4, -2, 1.8, 4.8 } do add(log, { Size = V3(0.5, 1.86, 1.86), Shape = Enum.PartType.Cylinder, Material = M.CorrodedMetal, Color = IRON }, CF(0, 4, z) * A(0, rad(90), 0)) end
	add(log, { Size = V3(1.5, 2.1, 2.1), Shape = Enum.PartType.Cylinder, Material = M.Metal, Color = IRON }, CF(0, 4, -7.1) * A(0, rad(90), 0))
	add(log, { Size = V3(1.7, 1.7, 1.7), Shape = Enum.PartType.Ball, Material = M.Metal, Color = IRON }, CF(0, 4, -7.9))
	for _, k in { -1, 1 } do
		-- horns
		add(log, { Size = V3(0.36, 1.5, 0.36), Material = M.Metal, Color = rgb(150, 140, 120) }, CF(k * 1.15, 4.6, -7.3) * A(0, 0, rad(-k * 50)))
		add(log, { Size = V3(0.3, 1.1, 0.3), Material = M.Metal, Color = rgb(150, 140, 120) }, CF(k * 1.75, 4.5, -7.6) * A(rad(40), 0, rad(k * 24)))
	end
	return list, log
end
-- a winch with its rope, and the cauldron that hangs over the way
local function cauldron(root, t, y)
	local WOOD, IRON = rgb(92, 68, 50), rgb(52, 50, 54)
	for _, k in { -1, 1 } do part(root, { Size = V3(0.4, 3.4, 0.5), CFrame = CF(t.x + k * 1.2, y + 1.6, t.z), Material = M.Wood, Color = WOOD }) end
	part(root, { Size = V3(2.8, 0.9, 0.9), Shape = Enum.PartType.Cylinder, CFrame = CF(t.x, y + 2.7, t.z), Material = M.Fabric, Color = rgb(150, 126, 92) })
	for i = 0, 1 do part(root, { Size = V3(0.18, 2.4, 0.22), CFrame = CF(t.x + 1.55, y + 2.7, t.z) * A(rad(i * 90 + 20), 0, 0), Material = M.Wood, Color = WOOD }) end
	local list = {}
	local function add(props, at) props.Name = "Cauldron" list[#list + 1] = piece(root, props, at) end
	add({ Size = V3(3.6, 3.6, 3.6), Shape = Enum.PartType.Ball, Material = M.CorrodedMetal, Color = IRON, CastShadow = true }, CF(0, -1.2, 0))
	add({ Size = V3(0.6, 4, 4), Shape = Enum.PartType.Cylinder, Material = M.Metal, Color = IRON, CastShadow = true }, CF(0, 0.1, 0) * A(0, 0, rad(90)))
	add({ Size = V3(0.3, 3.3, 3.3), Shape = Enum.PartType.Cylinder, Material = M.CrackedLava, Color = rgb(255, 128, 40) }, CF(0, 0.34, 0) * A(0, 0, rad(90)))
	return list
end
local function ballista(root)
	local list = {}
	local WOOD, IRON = rgb(100, 74, 54), rgb(70, 68, 74)
	local function add(props, at) props.Name = "Ballista" props.CastShadow = true list[#list + 1] = piece(root, props, at) end
	for i = 0, 2 do add({ Size = V3(0.4, 3.4, 0.4), Material = M.Wood, Color = WOOD }, A(0, rad(i * 120), 0) * CF(0, 1.3, 0.9) * A(rad(-32), 0, 0)) end
	add({ Size = V3(0.8, 0.7, 5.6), Material = M.Wood, Color = WOOD }, CF(0, 3, 0))
	for _, k in { -1, 1 } do
		add({ Size = V3(2.7, 0.36, 0.42), Material = M.Metal, Color = IRON }, CF(k * 1.4, 3.1, -2) * A(0, rad(-k * 20), 0))
		add({ Size = V3(0.08, 0.08, 3.5), Material = M.Fabric, Color = rgb(210, 200, 180) }, CF(k * 1.3, 3.2, -0.3) * A(0, rad(k * 50), 0))
	end
	add({ Size = V3(0.22, 0.22, 5), Material = M.Wood, Color = rgb(170, 140, 100) }, CF(0, 3.5, -0.8))
	add({ Size = V3(0.5, 0.12, 0.9), Material = M.Metal, Color = rgb(180, 184, 192) }, CF(0, 3.5, -3.4))
	return list
end

-- list: the things of this mode, kept up to date by the core; height(x, z): the floor; team: ours
function Things.new(parent, list, height, team)
	local root = Instance.new("Folder")
	root.Name = "OathThings"
	root.Parent = parent
	local self = setmetatable({ root = root, list = list, height = height, team = team, bodies = {}, rims = {}, t = 0 }, Things)
	for i, t in list do
		local y = height(t.x, t.z)
		if t.kind == "boost" then
			disc(root, CF(t.x, y + 0.14, t.z), 1.7, 0.3, M.Slate, STONE)
			disc(root, CF(t.x, y + 0.4, t.z), 1.15, 0.34, M.Slate, STONE)
			local ring = disc(root, CF(t.x, y + 0.32, t.z), 1.4, 0.1, M.Neon, Things.Tone[t.id])
			ring.CastShadow = false
			local b = gem(root, t.id)
			self.bodies[i] = { list = b, ring = ring, light = lamp(ring, Things.Tone[t.id], 13, 1.4), y = y, up = 0 }
		elseif t.kind == "offering" then
			local b = casket(root)
			self.bodies[i] = { list = b, light = lamp(b[1][1], GOLD, 14, 1.3), up = 0 }
		elseif t.kind == "shrine" then
			local tone = Things.Tone[t.id]
			local flame = part(root, { Name = "Votive", CastShadow = false, Shape = Enum.PartType.Ball, Size = V3(1, 1, 1), CFrame = CF(t.x, y + 6.2, t.z), Material = M.Neon, Color = tone, Transparency = 1 })
			self.bodies[i] = { flame = flame, light = lamp(flame, tone, 26, 0), y = y, up = 0 }
		elseif t.kind == "ram" then
			local cart, log = ram(root)
			self.bodies[i] = { list = cart, log = log, z = t.z, y = y, swing = 0, up = 1 }
		elseif t.kind == "cauldron" then
			self.bodies[i] = { list = cauldron(root, t, y), y = y, up = 1, tip = 0 }
			local over = t.pz
			self.bodies[i].over = CF(0, 12.6, over)
			-- the beam it hangs from
			part(root, { Size = V3(0.7, 0.7, 9), CFrame = CF(0, 17.6, over - 3.6), Material = M.Wood, Color = rgb(72, 54, 42) })
			for _, k in { -1, 1 } do part(root, { Size = V3(0.16, 4.4, 0.16), CFrame = CF(k * 0.9, 15.2, over) * A(0, 0, rad(k * 22)), Material = M.Metal, Color = rgb(64, 62, 66) }) end
			local drop = part(root, { Name = "Oil", CastShadow = false, Size = V3(1.6, 10, 1.6), CFrame = FAR, Material = M.Neon, Color = rgb(255, 122, 40), Transparency = 0.15 })
			self.bodies[i].drop = drop
			self.bodies[i].light = lamp(drop, rgb(255, 130, 60), 22, 0)
		elseif t.kind == "ballista" then
			self.bodies[i] = { list = ballista(root), y = y, up = 1, yaw = 0, aim = 0, kick = 0 }
		end
	end
	return self
end

---------------------------------------------------------------- the engines of a siege
-- the ram strikes, somebody has turned the winch, a crossbow has shot at x, z
function Things:strike()
	for i, o in self.list do if o.kind == "ram" then self.bodies[i].swing = 1 end end
end
function Things:pour(n) self.bodies[n].tip = 1 end
function Things:shoot(n, x, z)
	local b, o = self.bodies[n], self.list[n]
	b.aim, b.kick = math.atan2(o.x - x, o.z - z), 1
	b.yaw = b.aim
	return V3(o.x, b.y + 3.6, o.z)
end
function Things:ram(o, b, dt, put)
	b.z = math.abs(b.z - o.z) > 9 and o.z or b.z + (o.z - b.z) * (1 - math.exp(-9 * dt))
	b.swing = math.max(0, b.swing - dt * 0.9)
	-- drawn back, thrown forward, and swinging out
	local u = 1 - b.swing
	local push = b.swing > 0 and (u < 0.14 and -3.4 * math.sin(u / 0.14 * math.pi / 2) or -3.4 * math.cos((u - 0.14) * 13) * math.exp(-(u - 0.14) * 4)) or math.sin(self.t * 1.3) * 0.12
	local wreck = o.cap <= 0
	local at = CF(o.x, b.y + (o.boosted and math.sin(self.t * 21) * 0.04 or 0) - (wreck and 0.7 or 0), b.z) * A(0, 0, wreck and rad(7) or 0)
	put(b.list, at)
	put(b.log, at * CF(0, wreck and -1.8 or 0, push))
end
function Things:cauldron(o, b, dt, put)
	b.tip = math.max(0, b.tip - dt * 0.42)
	local u = 1 - b.tip
	local turn = b.tip > 0 and math.min(1, math.min(u, b.tip) * 5) or 0
	put(b.list, o.gone and b.over * CF(0, 0, 0) * A(rad(14), 0, 0) or b.over * A(rad(118 * turn), 0, math.sin(self.t * 0.9) * 0.03))
	local runs = b.tip > 0.25 and u > 0.12
	b.drop.CFrame = runs and b.over * CF(0, -6.4, 1.6) * A(0, self.t * 9, 0) or FAR
	b.drop.Size = V3(1.5 + math.sin(self.t * 24) * 0.3, 11, 1.5 + math.cos(self.t * 19) * 0.3)
	b.light.Brightness = runs and 3 or 0
end
function Things:ballista(o, b, dt, put)
	b.kick = math.max(0, b.kick - dt * 1.6)
	b.yaw = b.yaw + (b.aim - b.yaw) * (1 - math.exp(-5 * dt))
	put(b.list, CF(o.x, b.y, o.z) * A(0, b.yaw, 0) * CF(0, 0, b.kick * 0.7))
	-- no bolt lies on it until it is loaded again
	for k = #b.list - 1, #b.list do b.list[k][1].Transparency = o.boosted and 1 or 0 end
end

-- rigs: the fighters on the screen by their place in the roster; seen: whom everybody may see; you: our place
function Things:step(dt, rigs, seen, you)
	self.t = self.t + dt
	local t, parts, frames = self.t, {}, {}
	local function put(list, at) for _, p in list do parts[#parts + 1], frames[#frames + 1] = p[1], at * p[2] end end
	for i, o in self.list do
		local b = self.bodies[i]
		if not b then continue end
		if self[o.kind] then
			self[o.kind](self, o, b, dt, put)
			continue
		end
		local on = o.kind == "shrine" and o.boosted or o.kind ~= "shrine" and not o.gone
		b.up = b.up + ((on and 1 or 0) - b.up) * (1 - math.exp(-7 * dt))
		local shown = b.up > 0.02
		if o.kind == "boost" then
			b.light.Brightness = 1.4 * b.up
			b.ring.Transparency = 0.85 * (1 - b.up)
			if shown or b.was then put(b.list, shown and CF(o.x, b.y + 0.4 + 2.5 * b.up + math.sin(t * 1.8 + i) * 0.16, o.z) * A(0, t * 1.1 + i, 0) or FAR) end
		elseif o.kind == "offering" then
			local r = o.num > 0 and rigs[o.num]
			if r and on then
				-- strapped to the back of whoever carries it
				put(b.list, r.rig:bone("Chest") * CF(0, 0.35, 1.25 * r.rig.scale))
				b.x, b.z = r.pos.X, r.pos.Z
			else
				local altar = o.owner > 0
				local gx, gz = o.x, o.z
				if b.x and (b.x - gx) ^ 2 + (b.z - gz) ^ 2 > 90 then b.x = nil end
				local k = 1 - math.exp(-12 * dt)
				b.x, b.z = b.x and b.x + (gx - b.x) * k or gx, b.z and b.x and b.z + (gz - b.z) * k or gz
				if shown or b.was then
					local y = self.height(b.x, b.z)
					put(b.list, shown and CF(b.x, y + (altar and 4.75 or 0.7 + 0.9 * b.up + math.sin(t * 1.6 + i) * 0.1), b.z) * A(0, altar and 0 or t * 0.6 + i, 0) or FAR)
				end
			end
			b.light.Brightness = 1.3 * b.up
		else
			b.flame.Transparency = 1 - 0.75 * b.up
			b.flame.Size = V3(1, 1.7, 1) * (0.3 + b.up * (0.9 + 0.14 * math.sin(t * 13 + i)))
			b.light.Brightness = b.up * (2 + 0.4 * math.sin(t * 11 + i))
		end
		b.was = shown
	end
	if #parts > 0 then workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged) end
	-- whoever is seen by everybody shines through walls, for the other side only
	for i, r in rigs do
		local want = i ~= you and seen ~= nil and seen[i] == true and r.team ~= self.team and (r.last.hp or 0) > 0
		local h = self.rims[i]
		if want and not h then
			h = Instance.new("Highlight")
			h.FillColor, h.OutlineColor, h.FillTransparency, h.OutlineTransparency, h.DepthMode = rgb(232, 66, 48), rgb(255, 150, 120), 0.75, 0.1, Enum.HighlightDepthMode.AlwaysOnTop
			h.Adornee, h.Parent = r.rig.model, self.root
			self.rims[i] = h
		end
		if h then h.Enabled = want end
	end
end

function Things:destroy()
	self.root:Destroy()
end

return Things
