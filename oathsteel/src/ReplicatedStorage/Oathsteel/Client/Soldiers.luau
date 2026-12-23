-- OATHSTEEL soldiers: the small ranks that fight over the middle of a Dominion field. The server says where
-- each one stands; here they get a body: kettle hat, tabard in the colour of the side, round shield, spear.
-- Bodies are kept and used again, and all of them move in one call per frame.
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
local STEEL, LEATHER, SKIN, WOOD = rgb(134, 136, 146), rgb(66, 52, 44), rgb(188, 146, 118), rgb(104, 78, 56)

-- name, shape, size, place on its limb, material, colour (a number: from the colours of the side), limb
local BODY = {
	{ "Block", V3(1.75, 1.7, 1.05), CF(0, 3.75, 0), M.DiamondPlate, STEEL, "body" },
	{ "Block", V3(1.25, 1.75, 1.14), CF(0, 3.7, 0), M.Fabric, 1, "body" },
	{ "Block", V3(1.65, 1.15, 1.1), CF(0, 2.45, 0), M.Fabric, 2, "body" },
	{ "Block", V3(1.8, 0.24, 1.2), CF(0, 2.98, 0), M.Leather, LEATHER, "body" },
	{ "Ball", V3(1.02, 1.02, 1.02), CF(0, 5.12, -0.04), M.SmoothPlastic, SKIN, "body" },
	{ "Cylinder", V3(0.13, 1.95, 1.95), CF(0, 5.42, 0) * A(0, 0, pi / 2), M.Metal, STEEL, "body" },
	{ "Ball", V3(1.22, 1.22, 1.22), CF(0, 5.45, 0), M.Metal, STEEL, "body" },
	{ "Block", V3(0.68, 2.1, 0.78), CF(0, -1.05, 0), M.Leather, LEATHER, "legL" },
	{ "Block", V3(0.68, 2.1, 0.78), CF(0, -1.05, 0), M.Leather, LEATHER, "legR" },
	{ "Block", V3(0.52, 1.65, 0.56), CF(0, -0.7, 0), M.DiamondPlate, STEEL, "armR" },
	{ "Cylinder", V3(7.4, 0.17, 0.17), CF(0, -1.45, -0.6) * A(0, pi / 2, 0), M.Wood, WOOD, "armR" },
	{ "Wedge", V3(0.12, 0.34, 0.85), CF(0, -1.45, -4.7) * A(0, pi, 0), M.Metal, STEEL, "armR" },
	{ "Cylinder", V3(0.2, 2.3, 2.3), CF(-0.12, -0.9, -0.55) * A(0, pi / 2, 0), M.Wood, 1, "armL" },
	{ "Ball", V3(0.6, 0.6, 0.6), CF(-0.12, -0.9, -0.66), M.Metal, STEEL, "armL" },
}
local JOINT = { legL = CF(-0.45, 2.1, 0), legR = CF(0.45, 2.1, 0), armL = CF(-1.05, 4.35, 0), armR = CF(1.1, 4.35, 0), body = CF() }

local function build(parent)
	local m = { parts = {}, at = {}, frames = {} }
	for i, b in BODY do
		local p = Instance.new(b[1] == "Wedge" and "WedgePart" or "Part")
		if b[1] ~= "Wedge" then p.Shape = Enum.PartType[b[1]] end
		p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = "Soldier", true, false, false, false
		p.CastShadow = i <= 3 or i == 6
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
	return setmetatable({ folder = folder, height = height, mine = mine, men = {}, free = {}, fallen = {}, t = 0 }, Soldiers)
end

local function dress(m, tone)
	if m.tone == tone then return end
	m.tone = tone
	for i, b in BODY do if type(b[5]) == "number" then m.parts[i].Color = TONE[tone][b[5]] end end
end

-- list: what the last snapshot said about all of them. Returns the places of those who have just fallen
function Soldiers:feed(list)
	local gone = {}
	for _, s in list do
		local m = self.men[s.id]
		if not m or m.team ~= s.team then
			if m then self:drop(s.id) end
			m = table.remove(self.free) or build(self.folder)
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
	local list, frames = m.parts, m.frames
	local limb = {
		body = at, legL = at * JOINT.legL * A(legs, 0, 0), legR = at * JOINT.legR * A(-legs, 0, 0),
		armR = at * JOINT.armR * CF(0, 0, -arm) * A(0.18, 0, 0), armL = at * JOINT.armL * A(0.35 + guard, 0, 0),
	}
	for i, b in BODY do frames[i] = limb[b[6]] * b[3] end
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
			self.free[#self.free + 1] = m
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
	table.clear(self.free)
	table.clear(self.fallen)
end

return Soldiers
