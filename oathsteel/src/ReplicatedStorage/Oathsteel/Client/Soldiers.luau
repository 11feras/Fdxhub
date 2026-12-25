-- OATHSTEEL soldiers: the small ranks that fight over the middle of a big field. The server says where
-- each one stands; here they get a body: kettle hat, mail, tabard in the colour of the side, round shield, spear.
-- Bodies are kept and used again, and all of them move in one call per frame.
local War = require(script.Parent.Parent.Shared.War)
local V3, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local M = Enum.Material
local rgb = Color3.fromRGB
local sin, exp, pi = math.sin, math.exp, math.pi
local Soldiers = {}
Soldiers.__index = Soldiers

local WALK, STRIKE = 1, 2
local FALL = 1.5 -- seconds a fallen one stays
local TONE = {
	mine = { rgb(48, 92, 164), rgb(34, 62, 112) }, foe = { rgb(176, 52, 36), rgb(116, 34, 26) },
}
local STEEL, MAIL, LEATHER, SKIN, WOOD, WOOL = rgb(142, 144, 154), rgb(92, 94, 102), rgb(70, 52, 40), rgb(196, 152, 122), rgb(112, 84, 60), rgb(74, 66, 60)

-- name, shape, size, place on its limb, material, colour (a number: from the colours of the side), limb
local UP = A(0, 0, pi / 2) -- a cylinder lies along x until it is turned
local BODY = {
	-- the first ones throw the shadow
	{ "Cylinder", V3(1.6, 1.46, 1.46), CF(0, 3.4, 0) * UP, M.Fabric, 1, "body" },
	{ "Cylinder", V3(1.3, 1.7, 1.7), CF(0, 2.3, 0) * UP, M.Fabric, 1, "body" },
	{ "Cylinder", V3(0.12, 1.9, 1.9), CF(0, 5.36, 0) * UP, M.Metal, STEEL, "body" },
	{ "Cylinder", V3(0.2, 2.3, 2.3), CF(-0.12, -0.95, -0.6) * A(0, pi / 2, 0), M.WoodPlanks, 1, "armL" },
	{ "Cylinder", V3(0.16, 1.78, 1.78), CF(0, 1.68, 0) * UP, M.Fabric, 2, "body" },
	{ "Cylinder", V3(0.24, 1.72, 1.72), CF(0, 2.92, 0) * UP, M.Leather, LEATHER, "body" },
	{ "Block", V3(0.3, 0.3, 0.14), CF(0.3, 2.92, -0.84) * A(0, -0.3, 0), M.Metal, STEEL, "body" },
	{ "Ball", V3(1.5, 1.5, 1.5), CF(0, 4.12, 0.02), M.DiamondPlate, MAIL, "body" },
	{ "Cylinder", V3(0.6, 0.86, 0.86), CF(0, 4.72, 0.02) * UP, M.DiamondPlate, MAIL, "body" },
	{ "Ball", V3(0.86, 0.86, 0.86), CF(0, 5.14, -0.08), M.SmoothPlastic, SKIN, "body" },
	{ "Ball", V3(1, 1, 1), CF(0, 5.14, 0.08), M.DiamondPlate, MAIL, "body" },
	{ "Ball", V3(1.14, 1.14, 1.14), CF(0, 5.4, 0.02), M.Metal, STEEL, "body" },
	{ "Cylinder", V3(1.15, 0.66, 0.66), CF(0, -0.5, 0) * UP, M.Fabric, WOOL, "legL" },
	{ "Cylinder", V3(1.15, 0.52, 0.52), CF(0, -1.42, 0.03) * UP, M.Leather, LEATHER, "legL" },
	{ "Block", V3(0.46, 0.3, 0.95), CF(0, -1.92, -0.17), M.Leather, LEATHER, "legL" },
	{ "Cylinder", V3(1.15, 0.66, 0.66), CF(0, -0.5, 0) * UP, M.Fabric, WOOL, "legR" },
	{ "Cylinder", V3(1.15, 0.52, 0.52), CF(0, -1.42, 0.03) * UP, M.Leather, LEATHER, "legR" },
	{ "Block", V3(0.46, 0.3, 0.95), CF(0, -1.92, -0.17), M.Leather, LEATHER, "legR" },
	{ "Ball", V3(0.8, 0.8, 0.8), CF(-0.08, 0, 0), M.Metal, STEEL, "armR" },
	{ "Cylinder", V3(1.1, 0.46, 0.46), CF(0, -0.55, 0) * UP, M.DiamondPlate, MAIL, "armR" },
	{ "Cylinder", V3(0.95, 0.4, 0.4), CF(0, -1.28, -0.28) * A(0.65, 0, 0) * UP, M.Leather, LEATHER, "armR" },
	{ "Ball", V3(0.42, 0.42, 0.42), CF(0, -1.62, -0.6), M.SmoothPlastic, SKIN, "armR" },
	{ "Cylinder", V3(7.4, 0.16, 0.16), CF(0, -1.62, -0.62) * A(0, pi / 2, 0), M.Wood, WOOD, "armR" },
	{ "Wedge", V3(0.1, 0.17, 0.95), CF(0, -1.535, -4.74), M.Metal, STEEL, "armR" },
	{ "Wedge", V3(0.1, 0.17, 0.95), CF(0, -1.705, -4.74) * A(0, 0, pi), M.Metal, STEEL, "armR" },
	{ "Ball", V3(0.8, 0.8, 0.8), CF(0.08, 0, 0), M.Metal, STEEL, "armL" },
	{ "Cylinder", V3(1.1, 0.46, 0.46), CF(0, -0.5, 0) * UP, M.DiamondPlate, MAIL, "armL" },
	{ "Cylinder", V3(0.14, 2.46, 2.46), CF(-0.12, -0.95, -0.6) * A(0, pi / 2, 0), M.Metal, STEEL, "armL" },
	{ "Ball", V3(0.62, 0.62, 0.62), CF(-0.12, -0.95, -0.7), M.Metal, STEEL, "armL" },
}
-- a captain is a head taller, in darker steel, with a crest and a gold band
local JOINT = { legL = CF(-0.4, 2.1, 0), legR = CF(0.4, 2.1, 0), armL = CF(-0.92, 4.28, 0), armR = CF(0.92, 4.28, 0), body = CF() }
local GOLD = rgb(214, 164, 74)
local KIND = { man = { BODY, JOINT }, captain = { {}, {} } }
do
	local list, k = KIND.captain[1], 1.24
	for i, b in BODY do list[i] = b end
	list[#list + 1] = { "Block", V3(0.18, 0.75, 1.5), CF(0, 6.05, 0.1), M.Fabric, 1, "body" }
	list[#list + 1] = { "Cylinder", V3(0.16, 1.98, 1.98), CF(0, 5.42, 0) * UP, M.Metal, GOLD, "body" }
	list[#list + 1] = { "Block", V3(1.9, 3.3, 0.12), CF(0, 3.2, 0.92) * A(0.1, 0, 0), M.Fabric, 2, "body" }
	list[#list + 1] = { "Ball", V3(1.05, 1.05, 1.05), CF(-0.1, 0.1, 0), M.Metal, GOLD, "armL" }
	list[#list + 1] = { "Ball", V3(1.05, 1.05, 1.05), CF(0.1, 0.1, 0), M.Metal, GOLD, "armR" }
	for i, b in list do list[i] = { b[1], b[2] * k, b[3].Rotation + b[3].Position * k, b[4], b[5] == STEEL and rgb(96, 98, 110) or b[5], b[6] } end
	for n, j in JOINT do KIND.captain[2][n] = CF(j.Position * k) end
end

local function build(parent, kind)
	local m = { parts = {}, frames = {}, kind = kind, body = KIND[kind][1], joint = KIND[kind][2] }
	for i, b in m.body do
		local p = Instance.new(b[1] == "Wedge" and "WedgePart" or "Part")
		if b[1] ~= "Wedge" then p.Shape = Enum.PartType[b[1]] end
		p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = "Soldier", true, false, false, false
		p.CastShadow = i <= 4
		p.Size, p.Material = b[2], b[4]
		if type(b[5]) ~= "number" then p.Color = b[5] end
		p.Parent = parent
		m.parts[i] = p
	end
	return m
end

-- height(x, z): the floor there; mine: our team
function Soldiers.new(parent, height, mine)
	local folder = Instance.new("Folder")
	folder.Name = "OathSoldiers"
	folder.Parent = parent
	return setmetatable({ folder = folder, height = height, mine = mine, men = {}, free = { man = {}, captain = {} }, fallen = {}, t = 0 }, Soldiers)
end

local function dress(m, tone)
	if m.tone == tone then return end
	m.tone = tone
	for i, b in m.body do if type(b[5]) == "number" then m.parts[i].Color = TONE[tone][b[5]] end end
end

-- list: what the last snapshot said about all of them. Returns the places of those who have just fallen
function Soldiers:feed(list)
	local gone = {}
	for _, s in list do
		local m = self.men[s.id]
		if not m or m.team ~= s.team then
			if m then self:drop(s.id) end
			local kind = s.id > War.CAPTAIN and "captain" or "man"
			m = table.remove(self.free[kind]) or build(self.folder, kind)
			m.team, m.x, m.z, m.yaw, m.swing, m.hit, m.id = s.team, s.x, s.z, s.yaw, s.id * 1.7, 9, s.id
			dress(m, s.team == self.mine and "mine" or "foe")
			self.men[s.id] = m
		end
		if s.st == STRIKE and m.st ~= STRIKE then m.hit = 0 end
		m.gx, m.gz, m.gyaw, m.st, m.seen = s.x, s.z, s.yaw, s.st, true
	end
	for id, m in self.men do
		if m.seen then m.seen = false
		else
			gone[#gone + 1] = V3(m.x, self.height(m.x, m.z) + 3, m.z)
			self:drop(id)
		end
	end
	return gone
end
function Soldiers:drop(id)
	local m = self.men[id]
	self.men[id] = nil
	m.fall, m.way = 0, (id % 2 == 0 and 1 or -1)
	self.fallen[#self.fallen + 1] = m
end

local function place(m, at, legs, arm, guard)
	local list, frames, JOINT = m.parts, m.frames, m.joint
	local limb = {
		body = at, legL = at * JOINT.legL * A(legs, 0, 0), legR = at * JOINT.legR * A(-legs, 0, 0),
		armR = at * JOINT.armR * CF(0, 0, -arm) * A(0.18, 0, 0), armL = at * JOINT.armL * A(0.35 + guard, 0, 0),
	}
	for i, b in m.body do frames[i] = limb[b[6]] * b[3] end
	return list, frames
end

function Soldiers:step(dt)
	self.t = self.t + dt
	local parts, frames = {}, {}
	local function push(m, at, legs, arm, guard)
		local l, f = place(m, at, legs, arm, guard)
		table.move(l, 1, #l, #parts + 1, parts)
		table.move(f, 1, #f, #frames + 1, frames)
	end
	local k = 1 - exp(-11 * dt)
	for _, m in self.men do
		local dx, dz = m.gx - m.x, m.gz - m.z
		m.x, m.z = m.x + dx * k, m.z + dz * k
		m.yaw = m.yaw + ((m.gyaw - m.yaw + pi) % (2 * pi) - pi) * (1 - exp(-9 * dt))
		m.hit = m.hit + dt
		local walking = m.st == WALK
		m.pace = (m.pace or 0) + ((walking and 1 or 0) - (m.pace or 0)) * k
		m.swing = m.swing + dt * 9
		local legs = sin(m.swing) * 0.62 * m.pace
		-- the spear is drawn back, then driven home
		local u = m.hit
		local arm = u < 0.12 and -u * 5 or u < 0.24 and -0.6 + (u - 0.12) * 21 or u < 0.6 and 1.9 * (1 - (u - 0.24) / 0.36) or 0
		push(m, CF(m.x, self.height(m.x, m.z) + 0.1 + math.abs(sin(m.swing)) * 0.12 * m.pace, m.z) * A(0, m.yaw, 0) * A(-0.06 - math.max(0, arm) * 0.09, 0, 0), legs, arm, sin(self.t * 2 + m.id) * 0.05)
	end
	for i = #self.fallen, 1, -1 do
		local m = self.fallen[i]
		m.fall = m.fall + dt
		if m.fall > FALL then
			table.remove(self.fallen, i)
			-- kept under the ground until somebody new needs a body
			push(m, CF(0, -300, 0), 0, 0, 0)
			table.insert(self.free[m.kind], m)
		else
			local u = math.min(1, m.fall / 0.42)
			local sink = math.max(0, m.fall - FALL + 0.4) * 3
			push(m, CF(m.x, self.height(m.x, m.z) + 0.1 + 0.55 * u - sink, m.z) * A(0, m.yaw, 0) * A(m.way * 1.5 * u * u, 0, 0.25 * m.way * u), 0.3 * u, -0.4 * u, 0.7 * u)
		end
	end
	if #parts > 0 then workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged) end
end

-- somebody of the wanted side who strikes at this moment, for a little noise of battle; nil when nobody does
function Soldiers:busy()
	for _, m in self.men do if m.hit < 0.03 then return V3(m.x, 4, m.z) end end
	return nil
end

function Soldiers:destroy()
	self.folder:Destroy()
	table.clear(self.men)
	self.free = { man = {}, captain = {} }
	table.clear(self.fallen)
end

return Soldiers
