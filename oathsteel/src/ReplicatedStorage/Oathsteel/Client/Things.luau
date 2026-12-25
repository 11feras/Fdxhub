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
		end
	end
	return self
end

-- rigs: the fighters on the screen by their place in the roster; seen: whom everybody may see; you: our place
function Things:step(dt, rigs, seen, you)
	self.t = self.t + dt
	local t, parts, frames = self.t, {}, {}
	local function put(list, at) for _, p in list do parts[#parts + 1], frames[#frames + 1] = p[1], at * p[2] end end
	for i, o in self.list do
		local b = self.bodies[i]
		if not b then continue end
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
