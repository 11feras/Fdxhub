-- OATHSTEEL grounds: how the maps next to the Causeway look. Shared.Maps says where every wall, drop, bridge
-- and zone is; this module puts a building on each of them, on this screen only. While such a map is open the
-- Causeway leaves the world, and it returns with the menu. Pieces of real stone and timber come from the file
-- ServerStorage.OathsteelArt.Grounds through Scenery; until it is here, or where it cannot be used, the same
-- places are filled with plain parts.
local Shared = script.Parent.Parent.Shared
local Maps = require(Shared.Maps)
local World = require(script.Parent.World)
local Scenery = require(script.Parent.Scenery)
local V3, CF, A, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local M = Enum.Material
local rgb = Color3.fromRGB
local part, disc = World.part, World.disc

local Grounds = { now = nil }
Grounds.Colour = { mine = rgb(74, 148, 236), foe = rgb(232, 78, 44), none = rgb(206, 200, 188) }

local SNOW, LOG, LOG2, PLANK = rgb(226, 234, 244), rgb(92, 68, 50), rgb(70, 52, 40), rgb(112, 86, 64)
local STONE, STONE2, IRON = rgb(118, 118, 126), rgb(84, 84, 94), rgb(58, 54, 56)
local PLASTER, RED, TILE = rgb(214, 208, 194), rgb(134, 40, 34), rgb(56, 74, 78)

---------------------------------------------------------------- building blocks
-- a sloped plane between two heights: from the eave (x = w) up to the ridge (x = 0), running along z
local function slope(c, at, w, len, low, high, thick, mat, color)
	local rise = high - low
	local s = math.sqrt(w * w + rise * rise)
	for _, k in { -1, 1 } do
		part(c, { Size = V3(s + 0.6, thick, len), CFrame = at * CF(k * w / 2, (low + high) / 2, 0) * A(0, 0, -k * math.atan2(rise, w)), Material = mat, Color = color })
	end
end
-- the triangle that closes a roof at its end
local function gable(c, at, w, low, high, thick, mat, color)
	for _, k in { -1, 1 } do
		part(c, { Shape = Enum.PartType.Wedge, Size = V3(thick, high - low, w), CFrame = at * CF(k * w / 2, (low + high) / 2, 0) * A(0, rad(-90 * k), 0), Material = mat, Color = color })
	end
end
-- a pointed roof with four sides
local function hip(c, at, hx, hz, low, high, mat, color)
	for i = 0, 3 do
		local odd = i % 2 == 1
		local w = Instance.new("CornerWedgePart")
		w.Anchored, w.CanCollide, w.CanTouch, w.CanQuery = true, false, false, false
		w.Size = odd and V3(hz, high - low, hx) or V3(hx, high - low, hz)
		w.CFrame = at * CF(0, (low + high) / 2, 0) * A(0, rad(90 * i), 0) * CF(-w.Size.X / 2, 0, w.Size.Z / 2)
		w.Material, w.Color, w.Parent = mat, color, c
	end
end
local function light(p, color, range, power)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows = color, range, power, false
	l.Parent = p
	return l
end
-- a real piece when there is one; true when it stands
local function real(c, name, at, size)
	local p = Scenery.piece(name, at, size)
	if p then p.Parent = c end
	return p ~= nil
end
-- copies of a piece `long` studs wide, side by side along a wall
local function row(c, name, at, half, long, high)
	local n = math.max(1, math.round(half * 2 / long))
	local w = half * 2 / n
	for i = 1, n do
		if not real(c.root, name, at * CF(-half + (i - 0.5) * w, 0, 0), V3(w / long, high or 1, 1)) then return false end
	end
	return true
end

---------------------------------------------------------------- the pieces, by the names used in Shared.Maps
local P = {}
function P.Palisade(c, s, at)
	if row(c, "Palisade", at, s.hx, 8, s.h / 12.6) then return end
	local n = math.max(2, math.round(s.hx * 2 / 1.5))
	for i = 1, n do
		local x = -s.hx + (i - 0.5) * s.hx * 2 / n
		local h = s.h - 1.6 + c.rng:NextNumber(-0.7, 0.7)
		disc(c.root, at * CF(x, h / 2 - 0.4, 0) * A(rad(c.rng:NextNumber(-2, 2)), 0, 0), 0.82, h, M.Wood, LOG:Lerp(LOG2, c.rng:NextNumber()))
		hip(c.root, at * CF(x, 0, 0), 0.72, 0.72, h - 0.45, h + 1.5, M.Wood, PLANK)
	end
	for _, y in { 3, 9 } do part(c.root, { Size = V3(s.hx * 2, 0.6, 0.5), CFrame = at * CF(0, y, 0.95), Material = M.Wood, Color = LOG2 }) end
end
local function house(c, s, at, name, along)
	if real(c.root, name, at) then return end
	-- along: the ridge runs on z; otherwise the house is built turned by a quarter
	local hx, hz = s.hx, s.hz
	if not along then at, hx, hz = at * A(0, rad(90), 0), s.hz, s.hx end
	local wall, ridge = s.h * 0.38, s.h * 0.94
	part(c.root, { Size = V3(hx * 2, 1.4, hz * 2), CFrame = at * CF(0, 0.5, 0), Material = M.Slate, Color = STONE2 })
	for y = 1.7, wall, 1.25 do
		for _, k in { -1, 1 } do
			part(c.root, { Size = V3(1.1, 1.15, hz * 2 - 1), CFrame = at * CF(k * (hx - 1.1), y, 0), Material = M.Wood, Color = LOG })
			part(c.root, { Size = V3(hx * 2 - 1, 1.15, 1.1), CFrame = at * CF(0, y, k * (hz - 1.6)), Material = M.Wood, Color = LOG2 })
		end
	end
	for _, k in { -1, 1 } do
		gable(c.root, at * CF(0, 0, k * (hz - 1.7)), hx - 0.8, wall, ridge - 0.6, 0.8, M.WoodPlanks, PLANK)
		part(c.root, { Size = V3(4.4, wall - 0.6, 0.5), CFrame = at * CF(0, wall / 2 + 0.4, k * (hz - 0.9)), Material = M.WoodPlanks, Color = LOG2 })
		part(c.root, { Size = V3(1.6, 1.6, 0.4), CFrame = at * CF(0, wall + 3.4, k * (hz - 1.2)) * A(0, 0, rad(45)), Material = M.Neon, Color = rgb(255, 170, 90) })
		-- crossed boards over both ends of the ridge
		for _, q in { -1, 1 } do part(c.root, { Size = V3(0.7, 9, 0.5), CFrame = at * CF(q * 1.6, ridge + 0.6, k * (hz + 0.5)) * A(0, 0, rad(38 * q)), Material = M.Wood, Color = LOG2 }) end
	end
	slope(c.root, at, hx + 0.4, hz * 2 + 1.4, wall - 0.8, ridge, 0.7, M.WoodPlanks, LOG2)
	slope(c.root, at * CF(0, 0.75, 0), hx - 0.2, hz * 2 + 0.8, wall - 0.6, ridge, 0.9, M.Snow, SNOW)
end
function P.Longhouse(c, s, at) house(c, s, at, "Longhouse", false) end
function P.Hall(c, s, at) house(c, s, at, "Hall", true) end
function P.Tower(c, s, at)
	if real(c.root, "Tower", at) then return end
	disc(c.root, at * CF(0, 1, 0), s.r, 2, M.Slate, STONE2)
	disc(c.root, at * CF(0, 9, 0), s.r - 0.6, 16, M.Cobblestone, STONE)
	disc(c.root, at * CF(0, 17.6, 0), s.r + 0.9, 1.2, M.WoodPlanks, LOG2)
	for i = 0, 7 do part(c.root, { Size = V3(0.7, 6.4, 0.7), CFrame = at * A(0, rad(i * 45), 0) * CF(0, 21, s.r), Material = M.Wood, Color = LOG }) end
	for i = 0, 7 do part(c.root, { Size = V3(5.2, 2.2, 0.4), CFrame = at * A(0, rad(i * 45 + 22.5), 0) * CF(0, 19.2, s.r - 0.3), Material = M.WoodPlanks, Color = PLANK }) end
	hip(c.root, at, s.r + 1.6, s.r + 1.6, 24, s.h + 2.4, M.Snow, SNOW)
end
function P.Runestone(c, s, at)
	at = at * A(0, c.rng:NextNumber(-0.4, 0.4), 0)
	if real(c.root, "Runestone", at) then
		-- the runes glow in the cut face
		for i = 0, 5 do
			local g = at * CF(0, 2 + i * 1.12, 0.69 - i * 0.032)
			local function cut(x, y, long, turn) part(c.root, { Name = "Rune", CastShadow = false, Size = V3(0.12, long, 0.16), CFrame = g * CF(x, y, 0) * A(0, 0, rad(turn)), Material = M.Neon, Color = rgb(118, 188, 232) }) end
			cut(-0.18, 0, 0.8, 0)
			cut(0.02, 0.2, 0.46, i % 2 == 0 and -48 or 48)
			if i % 3 ~= 1 then cut(0.02, -0.12, 0.46, i % 3 == 0 and -48 or 48) end
		end
		return
	end
	part(c.root, { Size = V3(2.6, s.h - 1.4, 1.3), CFrame = at * CF(0, s.h / 2 - 1, 0) * A(rad(3), 0.4, rad(-3)), Material = M.Slate, Color = STONE2 })
	part(c.root, { Shape = Enum.PartType.Wedge, Size = V3(1.3, 1.6, 2.6), CFrame = at * CF(0, s.h - 0.9, 0) * A(0, 0.4 + rad(90), 0), Material = M.Slate, Color = STONE2 })
	for i = 1, 4 do part(c.root, { Size = V3(0.9, 0.12, 0.1), CFrame = at * A(0, 0.4, 0) * CF(0, 1.5 + i * 1.6, 0.68) * A(0, 0, rad(i * 53)), Material = M.Neon, Color = rgb(120, 190, 235) }) end
end
function P.Crates(c, s, at)
	if real(c.root, "Crates", at, V3(s.hx / 4, 1, s.hz / 2.6)) then return end
	for i, b in { { -0.45, 0, 2.6, 0.1 }, { 0.42, 0.15, 2.4, -0.2 }, { -0.1, -0.1, 2, 0.5 } } do
		part(c.root, { Size = V3(b[3] * 1.2, b[3], b[3] * 1.2), CFrame = at * CF(b[1] * s.hx, (i == 3 and 2.6 or 0) + b[3] / 2, b[2] * s.hz) * A(0, b[4], 0), Material = M.WoodPlanks, Color = i == 2 and PLANK or LOG })
	end
	disc(c.root, at * CF(s.hx * 0.75, 1.3, s.hz * 0.4), 1.05, 2.6, M.Wood, PLANK)
end
function P.Logs(c, s, at)
	if real(c.root, "Logs", at, V3(s.hx / 5, 1, s.hz / 2.4)) then return end
	for i = 0, 5 do
		local up = i >= 3 and (i == 5 and 2 or 1) or 0
		local z = up == 0 and (i - 1) * 1.45 or up == 1 and (i - 3.5) * 1.45 or 0
		disc(c.root, at * CF(0, 0.7 + up * 1.2, z) * A(0, 0, rad(90)), 0.74, s.hx * 2 - 0.5 * i, M.Wood, LOG:Lerp(PLANK, i / 7))
	end
end
function P.Sled(c, s, at)
	if real(c.root, "Sled", at) then return end
	for _, k in { -1, 1 } do part(c.root, { Size = V3(s.hx * 2, 0.4, 0.4), CFrame = at * CF(0, 0.35, k * 1.2), Material = M.Wood, Color = LOG2 }) end
	part(c.root, { Size = V3(s.hx * 1.8, 0.3, 3.2), CFrame = at * CF(0, 1, 0), Material = M.WoodPlanks, Color = PLANK })
	part(c.root, { Size = V3(s.hx * 1.3, 1.8, 2.6), CFrame = at * CF(0.3, 2, 0), Material = M.Fabric, Color = rgb(108, 92, 76) })
end
function P.Barricade(c, s, at)
	if real(c.root, "Barricade", at) then return end
	for i = 0, 3 do
		for _, k in { -1, 1 } do disc(c.root, at * CF(-s.hx + 0.6 + i * (s.hx * 2 - 1.2) / 3, 1.7, 0) * A(rad(38 * k), 0, 0), 0.24, 5, M.Wood, LOG) end
	end
	disc(c.root, at * CF(0, 1.8, 0) * A(0, 0, rad(90)), 0.3, s.hx * 2, M.Wood, LOG2)
end
function P.Rock(c, s, at)
	if s.r >= 5 then return end -- the big ones are part of the land
	if real(c.root, "Rock" .. c.rng:NextInteger(1, 3), at * CF(0, s.r * 0.3, 0) * A(0, c.rng:NextNumber(0, 6), 0), V3(1, 1, 1) * s.r * 1.15) then return end
	for i = 0, 2 do part(c.root, { Size = V3(1.5, 1.2 - i * 0.2, 1.3) * s.r, CFrame = at * CF(0, s.r * (0.35 + i * 0.35), 0) * A(0.2 * i, i * 1.3, 0.15), Material = M.Slate, Color = STONE2 }) end
end
function P.Lantern(c, s, at)
	local lamp
	if not real(c.root, "Lantern", at) then
		disc(c.root, at * CF(0, 0.4, 0), 1.4, 0.8, M.Granite, STONE)
		disc(c.root, at * CF(0, 3, 0), 0.55, 4.6, M.Granite, STONE)
		part(c.root, { Size = V3(2.5, 0.5, 2.5), CFrame = at * CF(0, 5.3, 0), Material = M.Granite, Color = STONE })
		for _, x in { -1, 1 } do for _, z in { -1, 1 } do part(c.root, { Size = V3(0.3, 1.9, 0.3), CFrame = at * CF(x * 0.85, 6.4, z * 0.85), Material = M.Granite, Color = STONE }) end end
		hip(c.root, at, 1.9, 1.9, 7.3, 9, M.Granite, STONE2)
	end
	lamp = part(c.root, { Name = "Lamp", CastShadow = false, Size = V3(1.2, 1.5, 1.2), CFrame = at * CF(0, 6.4, 0), Material = M.Neon, Color = rgb(255, 196, 122) })
	light(lamp, rgb(255, 176, 96), 24, 1.7)
end
function P.Railing(c, s, at)
	if row(c, "Railing", at, s.hx, 6) then return end
	local n = math.max(1, math.round(s.hx / 3))
	for i = 0, n do part(c.root, { Size = V3(0.8, 3.4, 0.8), CFrame = at * CF(-s.hx + i * s.hx * 2 / n, 1.7, 0), Material = M.Marble, Color = PLASTER }) end
	for _, y in { 1, 2.7 } do part(c.root, { Size = V3(s.hx * 2, 0.45, 0.5), CFrame = at * CF(0, y, 0), Material = M.Marble, Color = PLASTER }) end
end
function P.GardenWall(c, s, at)
	if row(c, "GardenWall", at, s.hx, 8, s.h / 11) then
		-- a post closes each end
		for _, k in { -1, 1 } do part(c.root, { Name = "Post", Size = V3(0.9, 9.3, 1.9), CFrame = at * CF(k * (s.hx - 0.3), 4.6, 0), Material = M.Wood, Color = rgb(92, 30, 27) }) end
		return
	end
	part(c.root, { Size = V3(s.hx * 2, 1.6, 2.4), CFrame = at * CF(0, 0.8, 0), Material = M.Granite, Color = STONE2 })
	part(c.root, { Size = V3(s.hx * 2, s.h - 3, 1.5), CFrame = at * CF(0, s.h / 2, 0), Material = M.Plaster, Color = PLASTER })
	slope(c.root, at * A(0, rad(90), 0), 1.9, s.hx * 2 + 0.6, s.h - 1.8, s.h, 0.4, M.ClayRoofTiles, TILE)
	disc(c.root, at * CF(0, s.h, 0) * A(0, 0, rad(90)), 0.35, s.hx * 2 + 1, M.Slate, STONE2)
end
function P.Temple(c, s, at)
	if real(c.root, "Temple", at) then
		-- light behind the paper of the doors
		for _, k in { -1, 1 } do
			for i = -1, 1 do part(c.root, { Name = "Paper", CastShadow = false, Size = V3(4.8, 5.1, 0.1), CFrame = at * CF(i * 6.3, 6.6, k * (s.hz - 3.74)), Material = M.Neon, Color = rgb(222, 148, 76) }) end
		end
		return
	end
	local hx, hz = s.hx, s.hz
	part(c.root, { Size = V3(hx * 2, 2, hz * 2), CFrame = at * CF(0, 0.9, 0), Material = M.Granite, Color = STONE })
	part(c.root, { Size = V3(hx * 2 - 6, 9, hz * 2 - 6), CFrame = at * CF(0, 6, 0), Material = M.Plaster, Color = PLASTER })
	for i = 0, 6 do for _, k in { -1, 1 } do disc(c.root, at * CF(-hx + 1.6 + i * (hx * 2 - 3.2) / 6, 6, k * (hz - 1.4)), 0.62, 9, M.Wood, RED) end end
	for _, k in { -1, 1 } do for i = 1, 2 do disc(c.root, at * CF(k * (hx - 1.6), 6, -hz + 1.4 + i * (hz * 2 - 2.8) / 3), 0.62, 9, M.Wood, RED) end end
	for i = -1, 1 do part(c.root, { Size = V3(3.6, 5, 0.3), CFrame = at * CF(i * 9, 4.8, hz - 3), Material = M.Neon, Color = rgb(226, 150, 78) }) part(c.root, { Size = V3(3.6, 5, 0.3), CFrame = at * CF(i * 9, 4.8, 3 - hz), Material = M.Neon, Color = rgb(226, 150, 78) }) end
	part(c.root, { Size = V3(hx * 2 - 1, 1, hz * 2 - 1), CFrame = at * CF(0, 10.6, 0), Material = M.Wood, Color = RED })
	hip(c.root, at, hx + 1.2, hz + 1.2, 11, 18.5, M.ClayRoofTiles, TILE)
	part(c.root, { Size = V3(hx * 1.1, 5, hz * 0.9), CFrame = at * CF(0, 17.4, 0), Material = M.Plaster, Color = PLASTER })
	slope(c.root, at * A(0, rad(90), 0), hz * 0.7, hx * 1.35, 19, s.h - 0.6, 0.6, M.ClayRoofTiles, TILE)
	for _, k in { -1, 1 } do gable(c.root, at * A(0, rad(90), 0) * CF(0, 0, k * hx * 0.6), hz * 0.62, 19.2, s.h - 1, 0.5, M.Wood, RED) end
end
function P.Pavilion(c, s, at)
	if real(c.root, "Pavilion", at) then return end
	disc(c.root, at * CF(0, 0.7, 0), s.r, 1.4, M.Granite, STONE)
	for i = 0, 5 do disc(c.root, at * A(0, rad(i * 60), 0) * CF(0, 5.4, s.r - 1.6), 0.5, 8, M.Wood, RED) end
	disc(c.root, at * CF(0, 9.6, 0), s.r - 0.6, 0.7, M.Wood, RED)
	hip(c.root, at, s.r + 0.4, s.r + 0.4, 9.9, s.h, M.ClayRoofTiles, TILE)
	disc(c.root, at * CF(0, 2.6, 0), 1.6, 2.4, M.Marble, PLASTER)
end
function P.Tree(c, s, at)
	at = at * A(0, c.rng:NextNumber(0, 6), 0)
	if real(c.root, "Tree", at) then return end
	disc(c.root, at * CF(0, 5.5, 0) * A(rad(6), 0, rad(-5)), 1.2, 12, M.Wood, LOG)
	for i = 0, 5 do
		local a = rad(i * 60)
		disc(c.root, at * CF(math.cos(a) * 2.8, 13, math.sin(a) * 2.8) * A(0, -a, 0) * A(0, 0, rad(-46)), 0.45, 7.5, M.Wood, LOG)
		part(c.root, { Shape = Enum.PartType.Ball, CastShadow = i % 2 == 0, Size = V3(1, 1, 1) * (8.5 + i % 3), CFrame = CF(at.X + math.cos(a) * 5.2, 17 + i % 2 * 2.6, at.Z + math.sin(a) * 5.2), Material = M.LeafyGrass, Color = rgb(196, 108, 128):Lerp(rgb(226, 160, 172), i / 6) })
	end
end
function P.Pond(c, s, at)
	for _, k in { -1, 1 } do
		part(c.root, { Size = V3(s.hx * 2, 1.1, 0.9), CFrame = at * CF(0, 0.5, k * (s.hz - 0.45)), Material = M.Granite, Color = STONE })
		part(c.root, { Size = V3(0.9, 1.1, s.hz * 2 - 1.8), CFrame = at * CF(k * (s.hx - 0.45), 0.5, 0), Material = M.Granite, Color = STONE })
	end
	part(c.root, { Size = V3(s.hx * 2 - 1.8, 0.5, s.hz * 2 - 1.8), CFrame = at * CF(0, 0.3, 0), Material = M.Glass, Color = rgb(34, 66, 78), Reflectance = 0.35, CastShadow = false })
end
function P.Hedge(c, s, at)
	part(c.root, { Size = V3(s.hx * 2 - 0.4, s.h, s.hz * 2 - 0.4), CFrame = at * CF(0, s.h / 2 - 0.1, 0), Material = M.LeafyGrass, Color = rgb(64, 92, 62) })
	part(c.root, { Size = V3(s.hx * 2, s.h * 0.5, s.hz * 2), CFrame = at * CF(0, s.h * 0.4, 0), Material = M.LeafyGrass, Color = rgb(54, 82, 56) })
end
-- the edge of a drop, marked so nobody has to guess where it begins
function P.Pit(c, s, at)
	local hx, hz = s.hx, s.hz
	local function post(x, z)
		local w = at * CF(x, 0, z)
		if math.abs(w.X) > c.hx - 0.5 or math.abs(w.Z) > c.hz - 0.5 then return end
		if c.cold then
			disc(c.root, w * CF(0, 0.7, 0) * A(rad(c.rng:NextNumber(-12, 12)), 0, rad(c.rng:NextNumber(-12, 12))), 0.24, c.rng:NextNumber(1.6, 2.6), M.Wood, LOG2)
		else
			part(c.root, { Size = V3(1.6, 0.5, 1.6) * c.rng:NextNumber(0.75, 1.15), CFrame = w * CF(0, 0.12, 0) * A(0, c.rng:NextNumber(0, 3), 0), Material = M.Granite, Color = STONE })
		end
	end
	for x = -hx, hx, 4 do post(x, -hz + 0.2) post(x, hz - 0.2) end
	for z = -hz + 4, hz - 4, 4 do post(-hx + 0.2, z) post(hx - 0.2, z) end
end

---------------------------------------------------------------- mounds and bridges
local function rise(c, r)
	if r.r0 then
		if real(c.root, "Dais", CF(r.x, 0, r.z)) then return end
		for i = 0, 2 do disc(c.root, CF(r.x, r.h * (i + 1) / 3 - 0.9, r.z), r.r1 - (r.r1 - r.r0) * (i + 0.6) / 2.6, 1.8, i == 2 and M.Limestone or M.Slate, STONE:Lerp(STONE2, (2 - i) / 3)) end
		return
	end
	local at = CF(r.x, 0, r.z) * A(0, r.a or 0, 0)
	if real(c.root, c.cold and "BridgeWood" or "BridgeStone", at, V3(r.hx / 5, 1, r.hz / 9)) then return end
	local n = 12
	for i = 1, n do
		local z0, z1 = -r.hz + (i - 1) * 2 * r.hz / n, -r.hz + i * 2 * r.hz / n
		local y0, y1 = r.h * (1 - (z0 / r.hz) ^ 2), r.h * (1 - (z1 / r.hz) ^ 2)
		part(c.root, { Size = V3(r.hx * 2, 0.5, (z1 - z0) + 0.05), CFrame = at * CF(0, (y0 + y1) / 2 - 0.24, (z0 + z1) / 2) * A(-math.atan2(y1 - y0, z1 - z0), 0, 0), Material = M.WoodPlanks, Color = i % 2 == 0 and PLANK or LOG })
		for _, k in { -1, 1 } do
			part(c.root, { Size = V3(0.3, 0.3, z1 - z0 + 0.1), CFrame = at * CF(k * (r.hx - 0.2), (y0 + y1) / 2 + 2.6, (z0 + z1) / 2) * A(-math.atan2(y1 - y0, z1 - z0), 0, 0), Material = M.Wood, Color = LOG2 })
			if i % 3 == 1 then part(c.root, { Size = V3(0.45, 3, 0.45), CFrame = at * CF(k * (r.hx - 0.2), y0 + 1.3, z0), Material = M.Wood, Color = LOG2 }) end
		end
	end
end

---------------------------------------------------------------- the land under and around a map
local function peaks(T, rng, near, far, high, rock, cap, base)
	for i = 1, 26 do
		local a = i / 26 * math.pi * 2 + rng:NextNumber(-0.08, 0.08)
		local d, h = rng:NextNumber(near, far), rng:NextNumber(high * 0.45, high)
		local wide = h * rng:NextNumber(0.5, 0.68)
		local lx, lz = rng:NextNumber(-1, 1) * wide * 0.3, rng:NextNumber(-1, 1) * wide * 0.3
		for k = 0, 11 do
			local u = k / 12
			local jag = rng:NextNumber(0.86, 1.14)
			T:FillCylinder(CF(math.cos(a) * d + lx * u, base + h * (u + 0.04), math.sin(a) * d + lz * u) * A(rng:NextNumber(-0.2, 0.2), 0, rng:NextNumber(-0.2, 0.2)), h / 9, math.max(4, wide * (1 - u) * jag), u > 0.42 and cap or rock)
		end
	end
end
-- a plate with drops cut through it
local function plate(T, hx, hz, top, under, deep, solids, low)
	low = low or 0 -- how far the ground lies below the feet, where a floor is laid over it
	T:FillBlock(CF(0, -deep / 2 - 2, 0), V3(hx * 2, deep - 4, hz * 2), under)
	T:FillBlock(CF(0, -2 - low / 2, 0), V3(hx * 2, 4 - low, hz * 2), top)
	for _, s in solids do
		if s.pit then T:FillBlock(CF(s.x, -deep / 2 + 3, s.z) * A(0, s.a or 0, 0), V3(s.hx * 2, deep + 8, s.hz * 2), M.Air) end
	end
end
local LAND = {}
function LAND.Frosthold(T, g, field, rng)
	T:SetMaterialColor(M.Snow, rgb(222, 230, 242))
	T:SetMaterialColor(M.Rock, rgb(92, 96, 110))
	T:SetMaterialColor(M.Ground, rgb(112, 100, 92))
	T:SetMaterialColor(M.Glacier, rgb(140, 178, 206))
	T:SetMaterialColor(M.Ice, rgb(150, 190, 214))
	T:FillBlock(CF(0, -76, 0), V3(760, 12, 760), M.Ice)
	plate(T, g.hx + 22, g.hz + 22, M.Snow, M.Rock, 72, g.solids)
	-- where many feet have walked the earth shows through
	local function path(x1, z1, x2, z2, w)
		local d = math.sqrt((x2 - x1) ^ 2 + (z2 - z1) ^ 2)
		T:FillBlock(CF((x1 + x2) / 2, -2, (z1 + z2) / 2) * A(0, math.atan2(x2 - x1, z2 - z1), 0), V3(w, 4, d), M.Ground)
	end
	if field then
		for _, k in { 1, -1 } do
			path(0, 90 * k, 0, 0, 9) path(-73 * k, 88 * k, -72 * k, 20 * k, 8) path(-72 * k, 4 * k, -74 * k, -40 * k, 8) path(-60 * k, 8 * k, -14 * k, 2 * k, 8) path(-40 * k, 92 * k, 40 * k, 92 * k, 10)
		end
		T:FillCylinder(CF(0, -2, 0), 4, 15, M.Ground)
	else
		T:FillCylinder(CF(0, -2, 0), 4, 17, M.Ground)
		path(0, 26, 0, -26, 9)
	end
	-- cliffs stand around the field
	local function pile(x, z, h)
		local a = A(rng:NextNumber(-0.2, 0.2), rng:NextNumber(-0.8, 0.8), rng:NextNumber(-0.2, 0.2))
		local w = rng:NextNumber(14, 21)
		T:FillBlock(CF(x, h / 2 - 8, z) * a, V3(w, h + 16, w), M.Rock)
		T:FillBlock(CF(x, h, z) * a, V3(w, 3.6, w), M.Snow)
	end
	local out, step = field and 10.5 or 16, 11
	for _, side in { -1, 1 } do
		for t = -g.hx - 14, g.hx + 14, step do
			pile(t, side * (g.hz + out), rng:NextNumber(14, 30))
			pile(t + 5, side * (g.hz + out + 14), rng:NextNumber(30, 54))
		end
		for t = -g.hz - 14, g.hz + 14, step do
			-- the gorge of the duel stays open to both sides
			if field or math.abs(t) > 26 then
				pile(side * (g.hx + out), t, rng:NextNumber(14, 30))
				pile(side * (g.hx + out + 14), t + 5, rng:NextNumber(30, 54))
			end
		end
	end
	for _, s in g.solids do
		if s.p == "Rock" and s.r >= 5 then
			T:FillBall(V3(s.x, s.r * 0.25, s.z), s.r + 1, M.Rock)
			T:FillBall(V3(s.x + 1, s.r * 0.9, s.z - 1), s.r * 0.8, M.Rock)
			T:FillBall(V3(s.x + 1, s.r * 1.45, s.z - 1), s.r * 0.6, M.Snow)
		end
	end
	peaks(T, rng, 235, 320, 210, M.Rock, M.Snow, -72)
end
function LAND.Moongarden(T, g, field, rng, paved)
	T:SetMaterialColor(M.Grass, rgb(74, 96, 68))
	T:SetMaterialColor(M.LeafyGrass, rgb(68, 92, 62))
	T:SetMaterialColor(M.Rock, rgb(84, 88, 98))
	T:SetMaterialColor(M.Pavement, rgb(124, 126, 132))
	T:SetMaterialColor(M.Limestone, rgb(146, 146, 150))
	T.WaterColor, T.WaterReflectance, T.WaterTransparency, T.WaterWaveSize, T.WaterWaveSpeed = rgb(22, 48, 62), 1, 0.4, 0.06, 5
	if field then
		T:FillBlock(CF(0, -78, 0), V3(760, 12, 760), M.Water)
		plate(T, g.hx + 14, g.hz + 16, M.Grass, M.Rock, 76, g.solids)
		-- the garden ends at the cliff on both sides
		for _, s in g.solids do
			if s.pit then
				local side = s.x < 0 and -1 or 1
				T:FillBlock(CF(s.x + side * 24, -20, s.z), V3(s.hx * 2 + 30, 130, s.hz * 2), M.Air)
				T:FillBlock(CF(s.x + side * 24, -78, s.z), V3(s.hx * 2 + 30, 12, s.hz * 2), M.Water)
			end
		end
		local function path(x1, z1, x2, z2, w)
			local d = math.sqrt((x2 - x1) ^ 2 + (z2 - z1) ^ 2)
			T:FillBlock(CF((x1 + x2) / 2, -2, (z1 + z2) / 2) * A(0, math.atan2(x2 - x1, z2 - z1), 0), V3(w, 4, d), M.Pavement)
		end
		for _, k in { 1, -1 } do
			path(0, 98 * k, 0, 0, 10) path(-90 * k, 90 * k, 90 * k, 90 * k, 11) path(-53 * k, 90 * k, -53 * k, 70 * k, 9) path(-87 * k, 72 * k, -86 * k, 32 * k, 8) path(-66 * k, 30 * k, -66 * k, -40 * k, 9) path(-60 * k, 7 * k, -14 * k, 6 * k, 9) path(53 * k, 90 * k, 53 * k, 40 * k, 9)
		end
		if paved then T:FillCylinder(CF(0, 0, 0), 2, 19, M.Air) else T:FillCylinder(CF(0, -2, 0), 4, 19, M.Limestone) end
		for _, s in g.solids do
			if s.p == "Rock" and s.r >= 5 then
				T:FillBall(V3(s.x, s.r * 0.2, s.z), s.r + 1, M.Rock)
				T:FillBall(V3(s.x - 1, s.r * 0.8, s.z + 1), s.r * 0.75, M.Rock)
			end
		end
		peaks(T, rng, 230, 320, 190, M.Rock, M.Rock, -76)
	else
		-- a terrace in the middle of the lake
		T:FillBlock(CF(0, -22, 0), V3(760, 20, 760), M.Water)
		local more = paved and 0.6 or 2
		plate(T, g.hx + more, g.hz + more, M.Limestone, M.Rock, 40, g.solids, paved and 0.8)
		for _, s in g.solids do
			if s.pit then T:FillBlock(CF(s.x, -22, s.z), V3(s.hx * 2, 20, s.hz * 2), M.Water) end
		end
		for _, k in { 1, -1 } do -- an island behind each end
			T:FillBlock(CF(0, -13, 88 * k), V3(76, 18, 44), M.Rock)
			T:FillBlock(CF(0, -5, 88 * k), V3(72, 6, 40), M.Grass)
		end
		for i = 1, 14 do
			local a = i / 14 * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
			local d = rng:NextNumber(74, 110)
			T:FillBall(V3(math.cos(a) * d, -13, math.sin(a) * d), rng:NextNumber(4, 9), M.Rock)
		end
		peaks(T, rng, 200, 300, 190, M.Rock, M.Rock, -20)
	end
end

---------------------------------------------------------------- what stands at the edge
local RIM = {}
function RIM.Palisade(c, g)
	for _, side in { -1, 1 } do
		P.Palisade(c, { hx = g.hx + 1, h = 12 }, CF(0, 0, side * (g.hz + 1.2)) * A(0, side < 0 and 0 or math.pi, 0))
	end
	-- the long sides are open where the gorge begins
	for _, side in { -1, 1 } do
		local z = -g.hz
		local gap
		for _, s in g.solids do if s.pit and s.x * side > 0 then gap = s end end
		for _, w in gap and { { z, gap.z - gap.hz }, { gap.z + gap.hz, g.hz } } or { { z, g.hz } } do
			if w[2] - w[1] > 2 then P.Palisade(c, { hx = (w[2] - w[1]) / 2, h = 12 }, CF(side * (g.hx + 1.2), 0, (w[1] + w[2]) / 2) * A(0, side < 0 and math.pi / 2 or -math.pi / 2, 0)) end
		end
	end
end
local function around(c, g, name, h)
	for _, side in { -1, 1 } do
		P[name](c, { hx = g.hx + 1, h = h }, CF(0, 0, side * (g.hz + 1.2)) * A(0, side < 0 and 0 or math.pi, 0))
		local cuts, z = {}, -g.hz
		for _, s in g.solids do if s.pit and s.x * side > 0 and math.abs(s.x) + s.hx > g.hx then cuts[#cuts + 1] = s end end
		table.sort(cuts, function(a, b) return a.z < b.z end)
		cuts[#cuts + 1] = { z = g.hz, hz = 0 }
		for _, s in cuts do
			local to = s.z - s.hz
			if to - z > 2 then P[name](c, { hx = (to - z) / 2, h = h }, CF(side * (g.hx + 1.2), 0, (z + to) / 2) * A(0, side < 0 and math.pi / 2 or -math.pi / 2, 0)) end
			z = s.z + s.hz
		end
	end
end
function RIM.Railing(c, g) around(c, g, "Railing", 3.4) end
function RIM.GardenWall(c, g) around(c, g, "GardenWall", 11) end
function RIM.Cliff() end -- the land itself

-- trees far outside, seen over the walls
local function pines(c, g, n, y)
	for i = 1, n do
		local a = i / n * math.pi * 2 + c.rng:NextNumber(-0.1, 0.1)
		local far = c.rng:NextNumber(14, 34)
		local x, z = math.cos(a), math.sin(a)
		local k = math.min((g.hx + far) / math.max(math.abs(x), 0.01), (g.hz + far) / math.max(math.abs(z), 0.01))
		local at, s = CF(x * k, y(x * k, z * k), z * k) * A(0, a * 7, 0), c.rng:NextNumber(0.8, 1.5)
		if not real(c.root, c.cold and "PineSnow" or "Pine", at, V3(s, s, s)) then
			disc(c.root, at * CF(0, 3 * s, 0), 0.5 * s, 8 * s, M.Wood, LOG2)
			for q = 0, 1 do hip(c.root, at, (4.4 - q * 1.3) * s, (4.4 - q * 1.3) * s, (4 + q * 6) * s, (14 + q * 6) * s, M.LeafyGrass, rgb(38, 56, 50)) end
		end
	end
end

---------------------------------------------------------------- zones: a ring on the ground and two standards
local function standard(c, at)
	local pole = {}
	if not real(c.root, "Standard", at) then
		disc(c.root, at * CF(0, 0.4, 0), 1.1, 0.8, M.Slate, STONE2)
		disc(c.root, at * CF(0, 7.5, 0), 0.22, 14.5, M.Metal, IRON)
		disc(c.root, at * CF(0, 13.9, 0) * A(0, 0, rad(90)), 0.13, 5, M.Metal, IRON)
	end
	for i = 0, 3 do pole[i + 1] = part(c.root, { Name = "Cloth", Size = V3(4, 1.72, 0.1), Material = M.Fabric, Color = Grounds.Colour.none }) end
	return { at = at, cloth = pole, up = 0 }
end
local function zone(c, z, field)
	local y = field:height(z.x, z.z)
	local ring, n = {}, 40
	for i = 1, n do
		local a = i / n * math.pi * 2
		ring[i] = part(c.root, { Name = "Ring", CastShadow = false, Size = V3(z.r * 2 * math.pi / n * 0.74, 0.16, 0.42), CFrame = CF(z.x + math.cos(a) * z.r, y + 0.05, z.z + math.sin(a) * z.r) * A(0, -a + rad(90), 0), Material = M.Neon, Color = Grounds.Colour.none })
	end
	local flags = {}
	-- to the left and right of the way the teams come from, just outside the ring
	for i, side in { -1, 1 } do
		local x = z.x + side * (z.r + 1.6)
		flags[i] = standard(c, CF(x, field:height(x, z.z), z.z))
	end
	return { ring = ring, flags = flags, x = z.x, z = z.z, r = z.r, tone = Grounds.Colour.none, cap = 0 }
end

-- list: the three zones as the server describes them; mine: our team
function Grounds.zones(list, mine)
	local set = Grounds.set
	if not set or not set.zones then return end
	for i, q in list do
		local z = set.zones[i]
		if not z then continue end
		z.goal = q.owner == 0 and Grounds.Colour.none or q.owner == mine and Grounds.Colour.mine or Grounds.Colour.foe
		z.up = math.abs(q.cap)
		z.side = q.cap == 0 and Grounds.Colour.none or (q.cap > 0 and 1 or 2) == mine and Grounds.Colour.mine or Grounds.Colour.foe
		z.hot = q.contested
	end
end

---------------------------------------------------------------- opening and closing
local function weather(c, cold)
	local p = part(c.root, { Name = "Weather", Size = V3(90, 1, 90), Transparency = 1, CastShadow = false })
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/" .. (cold and "smoke_main.dds" or "sparkles_main.dds")
	e.Color = ColorSequence.new(cold and rgb(244, 248, 255) or rgb(255, 206, 214))
	e.Size = NumberSequence.new(cold and 0.22 or 0.16)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, cold and 0.25 or 0.1), NumberSequenceKeypoint.new(0.85, 0.3), NumberSequenceKeypoint.new(1, 1) })
	e.EmissionDirection, e.Lifetime, e.Speed = Enum.NormalId.Bottom, NumberRange.new(4, 6), cold and NumberRange.new(4, 8) or NumberRange.new(1.5, 3)
	e.SpreadAngle, e.Acceleration, e.Rate = Vector2.new(24, 24), cold and V3(1.6, 0, 0.8) or V3(0.7, 0, 0.3), cold and 150 or 26
	e.LightEmission, e.LightInfluence = cold and 0 or 0.7, cold and 1 or 0
	e.Parent = p
	return p
end

local away = {}
local function veil(world)
	local sc = world:FindFirstChild("Scenery")
	for _, m in { world:FindFirstChild("Causeway"), sc and sc:FindFirstChild("ring"), sc and sc:FindFirstChild("Embers") } do
		away[#away + 1] = { m, m.Parent }
		m.Parent = nil
	end
end

-- puts up a map; quick enough for the moment behind the curtain. field: the same ground as Shared.Field
function Grounds.open(id, mode, field)
	local key = id .. (mode == "Dominion" and "+" or "") .. (Scenery.stocked() and " real" or "")
	if Grounds.now == key then return end
	Grounds.close()
	if id == "Causeway" or not Maps.ById[id] then return end
	local world = workspace:FindFirstChild("OathWorld")
	if not world then return end
	local g = Maps.ground(id, mode)
	Scenery.held = true
	veil(world)
	local model = Instance.new("Model")
	model.Name = "Ground"
	local cold = id == "Frosthold"
	local c = { root = model, rng = Random.new(41), cold = cold, hx = g.hx, hz = g.hz }
	for _, s in g.solids do
		if P[s.p] then P[s.p](c, s, CF(s.x, 0, s.z) * A(0, s.a or 0, 0)) end
	end
	for _, r in g.rises or {} do rise(c, r) end
	RIM[g.rim](c, g)
	local paved = not cold and real(model, g.zones and "Court" or "Terrace", CF(0, -0.11, 0))
	local set = { c = c, model = model, field = field, cold = cold }
	local fires = {}
	if g.zones then
		set.zones = {}
		for i, z in g.zones do set.zones[i] = zone(c, z, field) end
		for _, k in { 1, -1 } do
			for _, x in { -9, 9 } do fires[#fires + 1] = { x * k, (g.gate + 1.4) * k } end
		end
	else
		for _, x in { -1, 1 } do for _, z in { -1, 1 } do fires[#fires + 1] = { x * (g.hx - 4), z * (g.hz - 4) } end end
	end
	for _, f in fires do
		World.brazier(model, CF(f[1], 0, f[2]), 1.3)
	end
	-- banners of the nation at both gates
	local nation = Maps.ById[id].nation
	local color
	for _, f in require(Shared.Heroes).Factions do if f.id == nation then color = f.color end end
	for _, k in { 1, -1 } do
		for _, x in { -14, 14 } do
			local z = g.zones and k * (g.gate + 2.2) or k * (g.hz + 0.1)
			World.banner(model, CF(x, 10.6, z) * A(0, k > 0 and math.pi or 0, 0), 3.4, 6.4, color, nation)
		end
	end
	if not cold and not g.zones then
		-- temples on the islands around the terrace of the duel
		for _, k in { 1, -1 } do
			P.Temple(c, { hx = 22, hz = 12, h = 27 }, CF(0, -2, 90 * k))
			for _, x in { -29, 29 } do P.Tree(c, {}, CF(x, -2, (76 + x / 10) * k)) end
			for _, x in { -9, 9 } do P.Lantern(c, {}, CF(x, -2, 72 * k)) end
		end
	end
	if cold then pines(c, g, g.zones and 46 or 30, function() return g.zones and 16 or 14 end)
	elseif g.zones then pines(c, g, 26, function() return -4 end) end
	set.weather = weather(c, cold)
	model.Parent = world
	local T = workspace.Terrain
	T:Clear()
	LAND[id](T, g, g.zones ~= nil, Random.new(12), paved)
	Grounds.now, Grounds.set = key, set
	Grounds.detail(Grounds.low)
end

function Grounds.close()
	if not Grounds.now then return end
	Grounds.set.model:Destroy()
	Grounds.now, Grounds.set = nil, nil
	for _, o in away do o[1].Parent = o[2] end
	table.clear(away)
	Scenery.held = false
	World.land()
end

-- a weak device does without the weather and the light of the lamps
function Grounds.detail(low)
	Grounds.low = low
	local set = Grounds.set
	if not set then return end
	for _, i in set.model:GetDescendants() do
		if i:IsA("PointLight") or i:IsA("ParticleEmitter") and i.Parent == set.weather then i.Enabled = not low end
	end
end

-- once a frame: the snow stays around the camera, the standards wave and show who holds the zone
function Grounds.step(dt, eye, clock)
	local set = Grounds.set
	if not set then return end
	if eye then set.weather.CFrame = CF(eye + V3(0, 16, 0)) end
	for _, z in set.zones or {} do
		if not z.goal then continue end
		local k = 1 - math.exp(-6 * dt)
		if z.tone ~= z.goal or z.hot then
			z.tone = z.tone:Lerp(z.goal, k)
			local shown = z.hot and z.tone:Lerp(Color3.new(1, 1, 1), 0.35 + 0.35 * math.sin(clock * 9)) or z.tone
			for _, p in z.ring do p.Color = shown end
			z.was = z.hot
			if not z.hot and math.abs(z.tone.R - z.goal.R) + math.abs(z.tone.G - z.goal.G) + math.abs(z.tone.B - z.goal.B) < 0.02 then
				z.tone = z.goal
				for _, p in z.ring do p.Color = z.goal end
			end
		elseif z.was then
			z.was = false
			for _, p in z.ring do p.Color = z.tone end
		end
		z.cap = z.cap + (z.up - z.cap) * k
		-- the cloth climbs the pole as the zone is taken
		local top = 6.9 + 6.8 * z.cap
		for _, f in z.flags do
			for i, p in f.cloth do
				local u = i - 0.5
				p.CFrame = f.at * CF(0, top - u * 1.66, 0.5 + math.sin(clock * 2.4 - u * 0.9 + z.x) * 0.09 * u) * A(math.cos(clock * 2.4 - u * 0.9 + z.x) * 0.07 * u, 0, 0)
				p.Color = z.side
			end
		end
	end
end

return Grounds
