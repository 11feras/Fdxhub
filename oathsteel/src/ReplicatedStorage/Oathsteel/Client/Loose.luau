-- OATHSTEEL loose things: barrels, crates, jars and lamps that burst when a blade or a body goes through them,
-- the boards and shards that fly, bounce, tumble and come to rest, and the prints of feet in the snow. All of it
-- lives on this screen only and never stops anybody. The bodies are moved here, not by the engine, so they fall
-- the same way on every map: the floor is asked from Shared.Field.
local V3, CF, A, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local ZERO, UP = V3(), V3(0, 1, 0)
local G, STEP = -62, 1 / 60
local abs, max, min, clamp = math.abs, math.max, math.min, math.clamp
local M = Enum.Material
local rgb = Color3.fromRGB

local Air = require(script.Parent.Air)
local Loose = {}
Loose.__index = Loose

local function part(parent, props)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	for k, v in props do p[k] = v end
	p.Parent = parent
	return p
end

-- height(x, z): the floor there, nil over an abyss. wall(x, z, R): Field.hold. fx: Effects. tell(kind, pos):
-- something to hear
function Loose.new(parent, height, wall, fx, tell)
	local folder = Instance.new("Folder")
	folder.Name = "Loose"
	folder.Parent = parent
	return setmetatable({ folder = folder, height = height, wall = wall, fx = fx, tell = tell or function() end, props = {}, hung = {}, bits = {}, spare = {}, prints = {}, pi = 0, t = 0, most = 84, rng = Random.new(9) }, Loose)
end

---------------------------------------------------------------- pieces in the air
-- b: { part, h (half its size), p (its place), r (its turn), v, w (how it moves and spins), m }
local CORNERS = {}
for x = -1, 1, 2 do for y = -1, 1, 2 do for z = -1, 1, 2 do CORNERS[#CORNERS + 1] = V3(x, y, z) end end end

function Loose:throw(p, v, w, life)
	local h = p.Size / 2
	local b = { part = p, h = h, p = p.CFrame.Position, r = p.CFrame.Rotation, v = v, w = w, age = 0, life = life or 16, calm = 0, i = 1 / (max(h.Magnitude, 0.2) ^ 2 * 0.42), hits = 0 }
	local list = self.bits
	list[#list + 1] = b
	-- the oldest pieces make room
	if #list > self.most then
		for i, o in list do
			if o.age < o.life - 1.2 then
				o.age = max(o.age, o.life - 1.2)
				if #list - i < self.most then break end
			end
		end
	end
	return b
end

-- one corner meets the floor: it bounces a little, rubs, and that turns the piece
local function bump(b, r, floor)
	local v = b.v + b.w:Cross(r)
	if v.Y < 0 then
		local arm = r:Cross(UP)
		local bounce = v.Y < -5 and 0.34 or 0
		local j = -(1 + bounce) * v.Y / (1 + arm:Dot(arm) * b.i)
		b.v = b.v + UP * j
		b.w = b.w + arm * (j * b.i)
		local slip = V3(v.X, 0, v.Z)
		local s = slip.Magnitude
		if s > 0.01 then
			local dir = slip / s
			local arm2 = r:Cross(dir)
			local rub = min(s / (1 + arm2:Dot(arm2) * b.i), j * 0.62)
			b.v = b.v - dir * rub
			b.w = b.w - arm2 * (rub * b.i)
		end
		return -v.Y
	end
	return 0
end

local function move(self, b, dt)
	b.v = b.v + V3(0, G * dt, 0)
	b.p = b.p + b.v * dt
	local spin = b.w.Magnitude
	if spin > 0.01 then b.r = CFrame.fromAxisAngle(b.w / spin, spin * dt) * b.r end
	-- a wall sends it back
	local x, z, met = self.wall(b.p.X, b.p.Z, 0.25, true)
	if met == "wall" then
		local out = V3(x - b.p.X, 0, z - b.p.Z)
		if out.Magnitude > 4 then b.age = max(b.age, b.life - 1.2) -- it flew over the wall
		elseif out.Magnitude > 1e-4 then
			b.p = b.p + out
			b.v = b.v - out.Unit * min(0, b.v:Dot(out.Unit)) * 1.4
			b.w = b.w * 0.7
		end
	end
	local floor = self.height(b.p.X, b.p.Z)
	if not floor then return end -- on its way down
	local reach = abs(b.r.RightVector.Y) * b.h.X + abs(b.r.UpVector.Y) * b.h.Y + abs(b.r.LookVector.Y) * b.h.Z
	local under = floor - (b.p.Y - reach)
	if under > 0 and under < 3.5 then
		local hard = 0
		for _, c in CORNERS do
			local r = b.r * (c * b.h)
			if b.p.Y + r.Y < floor + 0.02 then hard = max(hard, bump(b, r, floor)) end
		end
		b.p = b.p + V3(0, under * 0.8, 0)
		b.v, b.w = b.v * 0.985, b.w * 0.94
		local slow = b.v.Magnitude < 3.4 and b.w.Magnitude < 5
		if slow then b.v, b.w = b.v * 0.88, b.w * 0.86 end
		if hard > 9 and b.hits < 2 and self.t > (self.hushed or 0) then
			b.hits += 1
			self.hushed = self.t + 0.07
			self.tell("knock", b.p)
		end
		-- a piece that hardly moves any more lies still and costs nothing
		if slow and b.v.Magnitude < 1.4 and b.w.Magnitude < 1.6 then
			b.calm = b.calm + dt
			if b.calm > 0.3 then b.still = true end
		else
			b.calm = 0
		end
	end
end

---------------------------------------------------------------- what can break
local WOOD, WOOD2, IRON, CLAY = rgb(112, 84, 58), rgb(82, 60, 44), rgb(62, 58, 58), rgb(148, 88, 60)
local KIND = {}
-- each: tough (blows it stands: 1 goes with a touch), r and h (how thick and high it is), make(root, cf, rng) -> parts,
-- pieces(rng) -> { offset, size, material, colour, shape } of what is left of it
KIND.Barrel = {
	tough = 2, r = 1.15, h = 2.9, sound = "wood", chips = "splinter", model = "Barrel",
	make = function(root, cf)
		local out = {}
		for i, q in { { 0.42, 1.02 }, { 1.45, 1.16 }, { 2.48, 1.02 } } do
			out[#out + 1] = part(root, { Shape = Enum.PartType.Cylinder, Size = V3(1.06, q[2] * 2, q[2] * 2), CFrame = cf * CF(0, q[1], 0) * A(0, 0, rad(90)), Material = M.Wood, Color = i == 2 and WOOD or WOOD2 })
		end
		for _, y in { 0.7, 2.2 } do out[#out + 1] = part(root, { Shape = Enum.PartType.Cylinder, Size = V3(0.2, 2.42, 2.42), CFrame = cf * CF(0, y, 0) * A(0, 0, rad(90)), Material = M.CorrodedMetal, Color = IRON }) end
		return out
	end,
	pieces = function(rng)
		local out = {}
		for i = 1, 9 do
			local a = i / 9 * math.pi * 2
			out[i] = { A(0, a, 0) * CF(0, 1.4, 1), V3(0.62, rng:NextNumber(1.7, 2.8), 0.16), M.Wood, WOOD:Lerp(WOOD2, rng:NextNumber()) }
		end
		for _, y in { 0.7, 2.2 } do out[#out + 1] = { CF(0, y, 0) * A(0, 0, rad(90)), V3(0.16, 2.1, 0.16), M.CorrodedMetal, IRON } end
		out[#out + 1] = { CF(0, 2.8, 0), V3(1.5, 0.16, 0.8), M.Wood, WOOD2 }
		return out
	end,
}
KIND.Crate = {
	tough = 2, r = 1.35, h = 2.3, sound = "wood", chips = "splinter", model = "Crate",
	make = function(root, cf)
		local out = { part(root, { Size = V3(2.2, 2.2, 2.2), CFrame = cf * CF(0, 1.12, 0), Material = M.WoodPlanks, Color = WOOD }) }
		for x = -1, 1, 2 do for z = -1, 1, 2 do out[#out + 1] = part(root, { Size = V3(0.3, 2.34, 0.3), CFrame = cf * CF(x * 1.05, 1.16, z * 1.05), Material = M.Wood, Color = WOOD2 }) end end
		return out
	end,
	pieces = function(rng)
		local out = {}
		for i = 0, 3 do
			for y = 0, 1 do out[#out + 1] = { A(0, rad(i * 90), 0) * CF(0, 0.6 + y * 1.1, 1.1), V3(rng:NextNumber(1.4, 2.2), 0.66, 0.16), M.WoodPlanks, WOOD:Lerp(WOOD2, rng:NextNumber()) } end
			out[#out + 1] = { A(0, rad(i * 90), 0) * CF(1.05, 1.1, 1.05), V3(0.26, rng:NextNumber(1.2, 2.2), 0.26), M.Wood, WOOD2 }
		end
		return out
	end,
}
KIND.Pot = {
	tough = 1, r = 0.85, h = 1.9, sound = "clay", chips = "dust", model = "Pot",
	make = function(root, cf, rng)
		local tone = CLAY:Lerp(rgb(70, 96, 110), rng:NextNumber() < 0.35 and 0.8 or rng:NextNumber(0, 0.2))
		local out = { part(root, { Shape = Enum.PartType.Ball, Size = V3(1.6, 1.6, 1.6), CFrame = cf * CF(0, 0.76, 0), Material = M.Concrete, Color = tone }) }
		for _, q in { { 0.1, 0.55, 0.24 }, { 1.56, 0.44, 0.3 }, { 1.74, 0.58, 0.12 } } do
			out[#out + 1] = part(root, { Shape = Enum.PartType.Cylinder, Size = V3(q[3], q[2] * 2, q[2] * 2), CFrame = cf * CF(0, q[1], 0) * A(0, 0, rad(90)), Material = M.Concrete, Color = tone:Lerp(Color3.new(), 0.14) })
		end
		return out
	end,
	pieces = function(rng)
		local out = {}
		for i = 1, 8 do
			out[i] = { A(0, i / 8 * math.pi * 2, rng:NextNumber(-0.4, 0.4)) * CF(0, rng:NextNumber(0.2, 1.5), 0.6), V3(rng:NextNumber(0.4, 0.85), rng:NextNumber(0.4, 0.8), 0.13), M.Concrete, CLAY:Lerp(Color3.new(), rng:NextNumber(0, 0.3)), "Wedge" }
		end
		return out
	end,
}
-- a paper lamp on a stick: it goes dark and burns away
KIND.Lamp = {
	tough = 1, r = 0.7, h = 3.4, sound = "wood", chips = "cinder", light = true,
	make = function(root, cf)
		local out = {
			part(root, { Size = V3(0.16, 3.6, 0.16), CFrame = cf * CF(0, 1.8, 0.5) * A(rad(-6), 0, 0), Material = M.Wood, Color = WOOD2 }),
			part(root, { Size = V3(0.1, 0.1, 0.9), CFrame = cf * CF(0, 3.5, 0.2), Material = M.Wood, Color = WOOD2 }),
			part(root, { Name = "Lamp", CastShadow = false, Shape = Enum.PartType.Cylinder, Size = V3(1, 0.8, 0.8), CFrame = cf * CF(0, 2.8, -0.15) * A(0, 0, rad(90)), Material = M.Neon, Color = rgb(255, 176, 98) }),
		}
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows, l.Parent = rgb(255, 166, 86), 13, 1.2, false, out[3]
		return out
	end,
	pieces = function(rng)
		return {
			{ CF(0, 1, 0.5), V3(0.16, 1.9, 0.16), M.Wood, WOOD2 }, { CF(0, 2.8, 0.5), V3(0.16, 1.5, 0.16), M.Wood, WOOD2 },
			{ CF(0, 2.8, 0), V3(0.7, 0.06, 0.7), M.Fabric, rgb(214, 170, 120) }, { CF(0, 2.4, 0), V3(0.5, 0.06, rng:NextNumber(0.4, 0.8)), M.Fabric, rgb(190, 130, 80) },
		}
	end,
}
-- three rails between two posts, for the edge of a yard
KIND.Fence = {
	tough = 2, r = 1.2, h = 2.6, sound = "wood", chips = "splinter", long = 2.6,
	make = function(root, cf, rng)
		local out = {}
		for x = -1, 1, 2 do out[#out + 1] = part(root, { Size = V3(0.42, 2.9, 0.42), CFrame = cf * CF(x * 2.5, 1.3, 0) * A(rad(rng:NextNumber(-5, 5)), 0, rad(rng:NextNumber(-4, 4))), Material = M.Wood, Color = WOOD2 }) end
		for _, y in { 0.9, 1.9 } do out[#out + 1] = part(root, { Size = V3(5.5, 0.34, 0.2), CFrame = cf * CF(0, y, 0.2) * A(0, 0, rad(rng:NextNumber(-3, 3))), Material = M.Wood, Color = WOOD:Lerp(WOOD2, rng:NextNumber()) }) end
		return out
	end,
	pieces = function(rng)
		local out = {}
		for i, y in { 0.9, 0.9, 1.9, 1.9 } do out[i] = { CF((i % 2 == 0 and 1 or -1) * 1.3, y, 0.2), V3(rng:NextNumber(1.8, 2.7), 0.32, 0.18), M.Wood, WOOD } end
		for x = -1, 1, 2 do out[#out + 1] = { CF(x * 2.5, 1.4, 0), V3(0.4, 2.2, 0.4), M.Wood, WOOD2 } end
		return out
	end,
}
Loose.Kinds = KIND

-- stands something up. piece(name, cf): a real model if there is one
function Loose:stand(kind, cf, piece)
	local k = KIND[kind]
	local real = k.model and piece and piece(k.model, cf)
	local parts
	if real then
		real.Parent = self.folder
		parts = { real }
	else
		parts = k.make(self.folder, cf, self.rng)
	end
	local o = { kind = k, name = kind, cf = cf, parts = parts, left = k.tough, at = cf.Position, reach = k.long or k.r }
	self.props[#self.props + 1] = o
	return o
end

-- it bursts: to is the way of the blow, power 1 for a heavy one
function Loose:smash(o, to, power)
	if o.gone then return end
	o.gone = true
	for _, p in o.parts do p:Destroy() end
	o.parts = nil
	local rng = self.rng
	to = V3(to.X, 0, to.Z)
	to = to.Magnitude > 0.01 and to.Unit or ZERO
	local mid = o.at + V3(0, o.kind.h * 0.5, 0)
	local list = o.kind.pieces(rng)
	for i, q in list do
		if self.low and i % 2 == 0 then continue end
		local c = o.cf * q[1]
		local p = part(self.folder, { Name = "Bit", Size = q[2], CFrame = c, Material = q[3], Color = q[4] })
		if q[5] then p.Shape = Enum.PartType[q[5]] end
		local out = c.Position - mid
		local v = to * (rng:NextNumber(7, 17) * (0.6 + 0.5 * power)) + out * rng:NextNumber(3, 7) + V3(0, rng:NextNumber(5, 13) * (0.7 + 0.4 * power), 0)
		self:throw(p, v, V3(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)) * rng:NextNumber(6, 17), rng:NextNumber(12, 20))
	end
	if self.fx then
		self.fx:burst(o.kind.chips, mid, to + V3(0, 0.7, 0), o.kind.chips == "dust" and 12 or 22)
		self.fx:burst("dust", o.at + V3(0, 0.4, 0), UP, 6)
	end
	self.tell(o.kind.sound, mid)
end

-- how close the way from a to b passes by the post of a prop, on the flat, and at what height
local function near(o, a, b)
	local dx, dz = b.X - a.X, b.Z - a.Z
	local l = dx * dx + dz * dz
	local t = l > 0 and clamp(((o.at.X - a.X) * dx + (o.at.Z - a.Z) * dz) / l, 0, 1) or 0
	local x, z = a.X + dx * t - o.at.X, a.Z + dz * t - o.at.Z
	local y = a.Y + (b.Y - a.Y) * t - o.at.Y
	if o.kind.long then
		-- a long one: along its own line it is wide, across it is thin
		local side = o.cf.RightVector
		local along = x * side.X + z * side.Z
		local over = max(0, abs(along) - o.kind.long)
		local off = abs(x * side.Z - z * side.X)
		return math.sqrt(over * over + off * off), y
	end
	return math.sqrt(x * x + z * z), y
end

-- a blade went from a to b (the hand and the point); to: the way it swings; power 0.5 light, 1 heavy.
-- id tells one swing from the next, so a slow blade does not count twice
function Loose:slash(a, b, to, power, id)
	for _, h in self.hung do
		local c = h.pivot.Position - V3(0, h.long, 0)
		local ab = b - a
		local t = clamp((c - a):Dot(ab) / max(ab:Dot(ab), 0.01), 0, 1)
		if h.by ~= id and (a + ab * t - c).Magnitude < 1.7 then
			h.by = id
			local way = V3(to.X, 0, to.Z)
			h.w = h.w + (way.Magnitude > 0.01 and way.Unit or V3(1, 0, 0)) * (3.2 * power + 0.8)
			self.tell(h.tone or "wood", c)
			if self.fx and h.tone == "bell" then self.fx:burst("spark", c, UP, 10) end
		end
	end
	for _, o in self.props do
		if not o.gone and o.by ~= id then
			local d, y = near(o, a, b)
			if d < (o.kind.long and 0.7 or o.kind.r + 0.25) and y > -0.6 and y < o.kind.h + 0.5 then
				o.by = id
				o.left = o.left - (power > 0.7 and 2 or 1)
				if o.left <= 0 then self:smash(o, to, power)
				else
					-- it holds once: chips fly and it jumps
					if self.fx then self.fx:burst(o.kind.chips, V3(o.at.X, a.Y, o.at.Z), to + V3(0, 0.5, 0), 8) end
					self.tell(o.kind.sound, o.at)
					o.jolt = { t = 0, to = to.Magnitude > 0 and to.Unit or ZERO }
				end
			end
		end
	end
end

-- a body at pos moving with v. A runner kicks what lies about; hard: somebody thrown, falling or dodging
function Loose:body(pos, v, hard)
	local s = v.Magnitude
	for _, o in self.props do
		if not o.gone then
			local dx, dz = o.at.X - pos.X, o.at.Z - pos.Z
			if dx * dx + dz * dz < 25 and abs(pos.Y - o.at.Y) < 4 then
				local d = near(o, pos, pos)
				if d < (o.kind.long and 0.9 or o.kind.r + (hard and 1.3 or 0.75)) then
					-- somebody who only walks breaks what is thin and shakes the rest
					if hard or o.kind.tough == 1 and s > 4 then self:smash(o, s > 0.1 and v or V3(dx, 0, dz), hard and 0.8 or 0.35)
					elseif s > 3 and not o.jolt then o.jolt = { t = 0, to = v.Unit } end
				end
			end
		end
	end
	if s > 5 then
		for _, b in self.bits do
			local d = b.p - pos
			if d.Y < 1.6 and d.Y > -1 and d.X * d.X + d.Z * d.Z < 1.7 and (b.kicked or -9) < self.t - 0.4 and b.age < b.life - 1.2 then
				b.kicked = self.t
				b.v = b.v + v * self.rng:NextNumber(0.5, 0.95) + V3(0, self.rng:NextNumber(2, 6), 0)
				b.w = b.w + V3(self.rng:NextNumber(-1, 1), self.rng:NextNumber(-1, 1), self.rng:NextNumber(-1, 1)) * s
				b.still, b.calm = nil, 0
			end
		end
	end
end

-- something heavy bursts at pos: what stands near breaks, what lies near flies
function Loose:blast(pos, reach, power)
	for _, o in self.props do
		if not o.gone then
			local d = o.at - pos
			if d.Magnitude < reach * 0.7 then self:smash(o, d, power) end
		end
	end
	for _, b in self.bits do
		local d = b.p - pos
		if d.Magnitude < reach and b.age < b.life - 1.2 then
			local k = (1 - d.Magnitude / reach) * power
			local out = V3(d.X, 0, d.Z)
			b.v = b.v + (out.Magnitude > 0.01 and out.Unit or ZERO) * (26 * k) + V3(0, 22 * k, 0)
			b.w = b.w + V3(self.rng:NextNumber(-1, 1), self.rng:NextNumber(-1, 1), self.rng:NextNumber(-1, 1)) * (20 * k)
			b.still, b.calm = nil, 0
		end
	end
	for _, h in self.hung do
		local d = h.pivot.Position - pos
		if d.Magnitude < reach * 1.6 then h.w = h.w + V3(d.X, 0, d.Z).Unit * (2.4 * power) end
	end
end

-- chips of stone or earth where something heavy came down
function Loose:chips(pos, to, n)
	if self.low then return end
	local color, mat = table.unpack(self.rubble or { rgb(96, 92, 96) })
	for _ = 1, n do
		local s = self.rng:NextNumber(0.14, 0.42)
		local p = part(self.folder, { Name = "Bit", CastShadow = false, Shape = self.rng:NextNumber() < 0.5 and Enum.PartType.Wedge or Enum.PartType.Block, Size = V3(s, s * 0.7, s * self.rng:NextNumber(0.8, 1.6)), CFrame = CF(pos) * A(self.rng:NextNumber(0, 6), self.rng:NextNumber(0, 6), 0), Material = mat or M.Slate, Color = color:Lerp(Color3.new(), self.rng:NextNumber(0, 0.25)) })
		self:throw(p, to * self.rng:NextNumber(3, 10) + V3(self.rng:NextNumber(-5, 5), self.rng:NextNumber(6, 14), self.rng:NextNumber(-5, 5)), V3(self.rng:NextNumber(-14, 14), self.rng:NextNumber(-14, 14), self.rng:NextNumber(-14, 14)), self.rng:NextNumber(4, 7))
	end
end

---------------------------------------------------------------- what hangs and swings
-- parts that hang from a point: a lantern, a bell, a sign. long: how far below the point their weight is; tone:
-- what is heard when somebody strikes it
function Loose:hang(pivot, parts, long, tone)
	local at = {}
	for i, p in parts do at[i] = pivot:ToObjectSpace(p.CFrame) end
	local h = { pivot = pivot, parts = parts, at = at, long = long, tone = tone, a = ZERO, w = ZERO, seed = pivot.X * 0.7 + pivot.Z }
	self.hung[#self.hung + 1] = h
	return h
end
local function swing(self, h, dt, eye)
	if eye and (h.pivot.Position - eye).Magnitude > 100 then return end
	-- the wind leans on it a little, all the time
	local wind = math.sin(self.t * 0.9 + h.seed) * 0.6 + math.sin(self.t * 2.3 + h.seed * 2)
	h.w = h.w + (h.a * (-34 / h.long) - h.w * 0.55 + V3(wind, 0, wind * 0.6) * 0.16) * dt
	h.a = h.a + h.w * dt
	if h.a.Magnitude > 1.1 then h.a, h.w = h.a.Unit * 1.1, h.w * -0.3 end
	local far = h.a.Magnitude
	local at = far > 1e-4 and CF(h.pivot.Position) * CFrame.fromAxisAngle(h.a:Cross(UP).Unit, -far) * h.pivot.Rotation or h.pivot
	for i, p in h.parts do p.CFrame = at * h.at[i] end
end

---------------------------------------------------------------- prints in the snow
-- soft: how the ground takes a foot, or nil where nothing stays: { colour, see-through at first, seconds }
function Loose:print(pos, yaw, left, size)
	local soft = self.soft
	if not soft or self.low then return end
	self.pi = self.pi % 56 + 1
	local q = self.prints[self.pi]
	if not q then
		-- a drawn footprint, or a plain dent where the place has no pictures
		local mark = Air.mark(self.folder, "Print")
		q = { mark = mark, part = mark and mark[1] or part(self.folder, { Name = "Print", CastShadow = false, Shape = Enum.PartType.Cylinder, Material = soft.mat or M.Snow, Color = soft.color }) }
		self.prints[self.pi] = q
	end
	size = size or 1
	local floor = self.height(pos.X, pos.Z)
	if not floor then return end
	q.t, q.life = 0, soft.life
	if q.mark then
		q.mark[2].Color3, q.mark[2].Transparency, q.clear = soft.color, 0.1, 0.1
		Air.lay(q.mark, pos.X, floor + 0.05 + self.pi * 0.0004, pos.Z, yaw + (left and 0.12 or -0.12), 0.78 * size, 1.56 * size)
		return
	end
	q.part.Size = V3(0.03, 0.62 * size, 1.25 * size)
	q.part.CFrame = CF(pos.X, floor + 0.05, pos.Z) * A(0, yaw + (left and 0.12 or -0.12), 0) * A(0, 0, rad(90))
	q.part.Transparency = soft.clear
	q.clear = soft.clear
end

----------------------------------------------------------------
function Loose:step(dt, eye)
	self.t = self.t + dt
	dt = min(dt, 0.05)
	for _, h in self.hung do swing(self, h, dt, eye) end
	self.over = min((self.over or 0) + dt, 0.08)
	local n = 0
	while self.over >= STEP do
		self.over = self.over - STEP
		n += 1
	end
	local list = self.bits
	for i = #list, 1, -1 do
		local b = list[i]
		b.age = b.age + dt
		if not b.still and n > 0 then
			for _ = 1, n do move(self, b, STEP) end
			b.part.CFrame = CF(b.p) * b.r
		end
		local left = b.life - b.age
		if left < 1.2 then b.part.Transparency = 1 - max(0, left / 1.2) end
		if left <= 0 or b.p.Y < -70 then
			b.part:Destroy()
			list[i] = list[#list]
			list[#list] = nil
		end
	end
	for _, o in self.props do
		if o.jolt and not o.gone then
			local j = o.jolt
			j.t = j.t + dt
			local k = math.exp(-9 * j.t) * math.sin(j.t * 34) * 0.12
			local tip = CF(o.at) * CFrame.fromAxisAngle(j.to.Magnitude > 0 and UP:Cross(V3(j.to.X, 0, j.to.Z) + V3(1e-3, 0, 0)).Unit or V3(1, 0, 0), k) * CF(-o.at)
			if not j.from then
				j.from = {}
				for i, p in o.parts do j.from[i] = p.CFrame end
			end
			for i, p in o.parts do p.CFrame = j.t > 0.6 and j.from[i] or tip * j.from[i] end
			if j.t > 0.6 then o.jolt = nil end
		end
	end
	for _, q in self.prints do
		if q.t < q.life then
			q.t = q.t + dt
			local seen = q.mark and q.mark[2] or q.part
			seen.Transparency = q.clear + (1 - q.clear) * clamp((q.t / q.life - 0.6) / 0.4, 0, 1)
		end
	end
end

-- everything stands again, for the next round
function Loose:mend(piece)
	for _, b in self.bits do b.part:Destroy() end
	table.clear(self.bits)
	local old = self.props
	self.props = {}
	for _, o in old do
		if o.gone then self:stand(o.name, o.cf, piece)
		else
			o.left, o.by = o.kind.tough, nil
			self.props[#self.props + 1] = o
		end
	end
end

function Loose:destroy() self.folder:Destroy() end

return Loose
