-- OATHSTEEL grounds: how the maps next to the Causeway look. Shared.Maps says where every wall, drop, bridge
-- and zone is; this module puts a building on each of them, on this screen only. While such a map is open the
-- Causeway leaves the world, and it returns with the menu. Pieces of real stone and timber come from the file
-- ServerStorage.OathsteelArt.Grounds through Scenery; until it is here, or where it cannot be used, the same
-- places are filled with plain parts.
local Shared = script.Parent.Parent.Shared
local Config = require(Shared.Config)
local Maps = require(Shared.Maps)
local World = require(script.Parent.World)
local Scenery = require(script.Parent.Scenery)
local Land = require(script.Parent.Land)
local Dressing = require(script.Parent.Dressing)
local Air = require(script.Parent.Air)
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
local slope, hip, light, real = Dressing.slope, Dressing.hip, Dressing.light, Dressing.real
-- the triangle that closes a roof at its end
local function gable(c, at, w, low, high, thick, mat, color)
	for _, k in { -1, 1 } do
		part(c, { Shape = Enum.PartType.Wedge, Size = V3(thick, high - low, w), CFrame = at * CF(k * w / 2, (low + high) / 2, 0) * A(0, rad(-90 * k), 0), Material = mat, Color = color })
	end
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
		Dressing.ivy(c, at, s.hx, s.p ~= nil)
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
	if real(c.root, "Tree", at) then
		-- a little warm light from below, so the blossom is seen at night
		light(part(c.root, { Name = "Glow", CastShadow = false, Transparency = 1, Size = V3(0.4, 0.4, 0.4), CFrame = at * CF(1.6, 4.5, 1.6) }), rgb(255, 190, 168), 24, 0.9)
		return
	end
	disc(c.root, at * CF(0, 5.5, 0) * A(rad(6), 0, rad(-5)), 1.2, 12, M.Wood, LOG)
	for i = 0, 5 do
		local a = rad(i * 60)
		disc(c.root, at * CF(math.cos(a) * 2.8, 13, math.sin(a) * 2.8) * A(0, -a, 0) * A(0, 0, rad(-46)), 0.45, 7.5, M.Wood, LOG)
		part(c.root, { Shape = Enum.PartType.Ball, CastShadow = i % 2 == 0, Size = V3(1, 1, 1) * (8.5 + i % 3), CFrame = CF(at.X + math.cos(a) * 5.2, 17 + i % 2 * 2.6, at.Z + math.sin(a) * 5.2), Material = M.LeafyGrass, Color = rgb(196, 108, 128):Lerp(rgb(226, 160, 172), i / 6) })
	end
end
function P.Pond(c, s, at) Dressing.pond(c.root, s, at, c.rng) end
function P.Hedge(c, s, at) Dressing.hedge(c.root, s, at, c.rng) end
function P.Dock(c, s, at) Dressing.crane(c.root, at) end
function P.Forge(c, s, at) Dressing.forge(c.root, at) end
function P.Bell(c, s, at) Dressing.bell(c.root, at) end
function P.Elder(c, s, at) if not Dressing.elder(c.root, at, c.rng) then P.Tree(c, s, at) end end
-- the edge of a drop, marked so nobody has to guess where it begins
-- three steps, a carved block and a bronze bowl: here a team lays down its offerings
function P.Shrine(c, s, at)
	for i, r in { 2.5, 2.1, 1.75 } do disc(c.root, at * CF(0, i * 0.3 - 0.15, 0), r, 0.3, M.Granite, i % 2 == 0 and STONE2 or STONE) end
	part(c.root, { Size = V3(2, 2.5, 2), CFrame = at * CF(0, 2.15, 0), Material = M.Granite, Color = STONE })
	part(c.root, { Size = V3(2.5, 0.35, 2.5), CFrame = at * CF(0, 3.5, 0), Material = M.Granite, Color = STONE2 })
	disc(c.root, at * CF(0, 3.85, 0), 1.35, 0.4, M.CorrodedMetal, rgb(142, 100, 52))
	for _, x in { -1, 1 } do for _, z in { -1, 1 } do
		disc(c.root, at * CF(x * 1.95, 2.6, z * 1.95), 0.16, 5.2, M.Metal, IRON)
		part(c.root, { Name = "Lamp", CastShadow = false, Shape = Enum.PartType.Ball, Size = V3(0.5, 0.5, 0.5), CFrame = at * CF(x * 1.95, 5.3, z * 1.95), Material = M.Neon, Color = rgb(255, 190, 110) })
	end end
end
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

-- two leaves of heavy planks under iron, in a frame of beams; the ram breaks them open
function P.Gate(c, s, at)
	local list = {}
	local function leaf(props, place)
		props.CFrame = at * place
		local p = part(c.root, props)
		list[#list + 1] = p
		return p
	end
	local wood, dark = c.cold and PLANK or rgb(112, 58, 42), c.cold and LOG2 or rgb(74, 40, 34)
	for _, k in { -1, 1 } do
		disc(c.root, at * CF(k * (s.hx + 0.3), s.h / 2 + 1, 0), 1.15, s.h + 3, M.Wood, c.cold and LOG or RED)
		local n = 5
		for i = 1, n do
			local w = (s.hx - 0.3) / n
			leaf({ Name = "GateLeaf", Size = V3(w - 0.06, s.h - 1.4 + (i % 2) * 0.3, 0.8), Material = M.WoodPlanks, Color = wood:Lerp(dark, (i * 0.37) % 0.6) }, CF(k * (0.12 + (i - 0.5) * w), s.h / 2 - 0.5, 0))
		end
		for _, y in { 1.6, s.h * 0.45, s.h - 2.6 } do
			leaf({ Name = "GateLeaf", Size = V3(s.hx - 0.5, 0.75, 1.08), Material = M.CorrodedMetal, Color = IRON }, CF(k * s.hx / 2, y, 0))
			for i = 1, 4 do leaf({ Name = "GateLeaf", Shape = Enum.PartType.Ball, Size = V3(0.42, 0.42, 1.36), Material = M.Metal, Color = IRON }, CF(k * i * s.hx / 5, y, 0)).Size = V3(0.42, 0.42, 0.42) end
		end
	end
	-- the walk over it, from which the oil is poured
	part(c.root, { Size = V3(s.hx * 2 + 4, 0.7, 5), CFrame = at * CF(0, s.h + 1.6, 0), Material = M.WoodPlanks, Color = dark })
	for _, k in { -1, 1 } do
		part(c.root, { Size = V3(s.hx * 2 + 4, 0.4, 0.4), CFrame = at * CF(0, s.h + 4.3, k * 2.3), Material = M.Wood, Color = dark })
		for x = -s.hx - 1, s.hx + 1, 3 do part(c.root, { Size = V3(0.4, 2.6, 0.4), CFrame = at * CF(x, s.h + 3.1, k * 2.3), Material = M.Wood, Color = dark }) end
	end
	c.gates = c.gates or {}
	c.gates[s.door] = { list = list, z = at.Position.Z, up = true }
end
-- the ram strikes: the leaves give way a little more every time; left = 0: they fly into the yard
function Grounds.gate(door, left, blow)
	local set = Grounds.set
	local g = set and set.c.gates and set.c.gates[door]
	if not g or not g.up then return end
	if left > 0 then
		g.kick = 1
		for i, p in g.list do if i % 3 == math.floor(left * 3) % 3 then p.CFrame = p.CFrame * A(rad(set.c.rng:NextNumber(-5, 5)), 0, rad(set.c.rng:NextNumber(-4, 4))) end end
		return
	end
	g.up = false
	for _, p in g.list do
		if not blow then p:Destroy() continue end
		p.Anchored, p.CanCollide = false, false
		p.AssemblyLinearVelocity = V3(set.c.rng:NextNumber(-14, 14), set.c.rng:NextNumber(8, 26), set.c.rng:NextNumber(-46, -16))
		p.AssemblyAngularVelocity = V3(set.c.rng:NextNumber(-7, 7), set.c.rng:NextNumber(-4, 4), set.c.rng:NextNumber(-7, 7))
		task.delay(2.6, p.Destroy, p)
	end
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
		local s, h = c.rng:NextNumber(0.8, 1.5), y(x * k, z * k)
		if not h or c.cold and h < 3 then continue end -- the gorge and the shelves beyond it stay open
		local at = CF(x * k, h - 0.6, z * k) * A(0, a * 7, 0)
		-- the trees next to the walls have every bough, those behind them only what is seen from there
		local kind = c.cold and "PineSnow" or "Pine"
		if not (Scenery.green() and (far > 21 or not c.cold) and real(c.root, kind .. "Far", at, V3(s, s, s))) and not real(c.root, kind, at, V3(s, s, s)) then
			disc(c.root, at * CF(0, 3 * s, 0), 0.5 * s, 8 * s, M.Wood, LOG2)
			for q = 0, 1 do hip(c.root, at, (4.4 - q * 1.3) * s, (4.4 - q * 1.3) * s, (4 + q * 6) * s, (14 + q * 6) * s, M.LeafyGrass, rgb(38, 56, 50)) end
		end
	end
end

---------------------------------------------------------------- zones: a ring on the ground and two standards
local function standard(c, at, letter)
	local pole = {}
	if not real(c.root, "Standard", at) then
		disc(c.root, at * CF(0, 0.4, 0), 1.1, 0.8, M.Slate, STONE2)
		disc(c.root, at * CF(0, 7.5, 0), 0.22, 14.5, M.Metal, IRON)
		disc(c.root, at * CF(0, 13.9, 0) * A(0, 0, rad(90)), 0.13, 5, M.Metal, IRON)
	end
	-- a long cloth of five strips that ends in two tails, with the letter of the zone on both sides
	for i = 1, 5 do pole[i] = { part(c.root, { Name = "Cloth", Size = V3(3.4, 1.32, 0.09), Material = M.Fabric, Color = Grounds.Colour.none }), i - 0.5, CF(), i == 1 and 0.45 or 0.12 } end
	for _, k in { -1, 1 } do pole[#pole + 1] = { part(c.root, { Name = "Cloth", Shape = Enum.PartType.Wedge, Size = V3(0.09, 1.7, 1.7), Material = M.Fabric, Color = Grounds.Colour.none }), 5.6, CF(k * 0.85, 0, 0) * A(math.pi, rad(90 * k), 0), 0.12 } end
	for _, face in { "Front", "Back" } do
		local g = Instance.new("SurfaceGui")
		g.Face, g.SizingMode, g.PixelsPerStud, g.LightInfluence = Enum.NormalId[face], Enum.SurfaceGuiSizingMode.PixelsPerStud, 40, 1
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency, t.Size, t.Text, t.TextScaled = 1, UDim2.fromScale(1, 1), letter, true
		t.Font, t.TextColor3, t.AutoLocalize = Enum.Font.Garamond, rgb(245, 238, 220), false
		pcall(function() t.FontFace = Font.new("rbxasset://fonts/families/GrenzeGotisch.json", Enum.FontWeight.Bold) end)
		t.Parent = g
		g.Parent = pole[3][1]
	end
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
		flags[i] = standard(c, CF(x, field:height(x, z.z), z.z), z.id)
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
	Air.fall(e, cold)
	e.Parent = p
	-- drifting snow, or the mist of the lake, low over the ground
	local low = part(c.root, { Name = "Mist", Size = V3(130, 1, 130), CFrame = CF(0, cold and 1 or 0, 0), Transparency = 1, CastShadow = false })
	local m = Instance.new("ParticleEmitter")
	Air.fog(m, cold)
	m.Parent = low
	return p, low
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
	local key = id .. (Config.Big[mode] and "+" .. (mode == "Dominion" and "zones" or mode == "Tribute" and "altars" or mode == "Breach" and "siege" or "") or "") .. (Scenery.stocked() and " real" or "")
	local torn = false
	for _, q in Grounds.set and Grounds.set.c.gates or {} do torn = torn or not q.up or q.kick ~= nil end
	if Grounds.now == key and not torn then return end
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
	Dressing.put(c, id, g, field)
	-- a round place of old stone in the middle, or the terrace over the lake
	local paved = real(model, (cold or g.zones) and "Court" or "Terrace", CF(0, -0.11, 0))
	if paved and cold and not g.zones then disc(model, CF(0, -0.42, 0), 3.05, 1, M.Slate, STONE) end
	local set = { c = c, model = model, field = field, cold = cold, banners = {} }
	local fires = {}
	if g.zones then
		if mode == "Dominion" then
			set.zones = {}
			for i, z in g.zones do set.zones[i] = zone(c, z, field) end
		elseif g.siege then
			-- the posts of the archers
			set.zones = {}
			for i, z in g.posts do set.zones[i] = zone(c, { id = i == 1 and "I" or "II", x = z.x, z = z.z, r = z.r }, field) end
		end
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
			local at = CF(x, 10.6, z) * A(0, k > 0 and math.pi or 0, 0)
			set.banners[#set.banners + 1] = { at = at, list = World.banner(model, at, 3.4, 6.4, color, nation) }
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
	if cold then pines(c, g, g.zones and 54 or 34, function(x, z) return Land.slope(g, x, z) end)
	else
		-- pines on top of the pillars in the lake
		for i, q in Land.pillars(id, mode) do
			for k = 0, i % 3 do
				local a, s = i * 2.1 + k * 2.4, c.rng:NextNumber(0.9, 1.6)
				local d = k == 0 and 0 or q[3] * 0.42
				real(c.root, Scenery.green() and "PineFar" or "Pine", CF(q[1] + math.cos(a) * d, (g.zones and -80 or -24) + q[4] - 2 - k * 1.5, q[2] + math.sin(a) * d) * A(0, a, 0), V3(s, s, s))
			end
		end
		if g.zones then pines(c, g, 26, function() return -4 end) end
	end
	set.weather, set.mist = weather(c, cold)
	model.Parent = world
	Land.lay(id, mode, paved)
	Grounds.now, Grounds.set = key, set
	Grounds.detail(Grounds.low)
end

function Grounds.close()
	if not Grounds.now then return end
	Grounds.set.model:Destroy()
	Dressing.clear()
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
		if Scenery.Small[i.Name] then i.Transparency = low and 1 or 0 end
		if i:IsA("PointLight") or i:IsA("ParticleEmitter") and (i.Parent == set.weather or i.Parent == set.mist or i.Name == "Smoke") then i.Enabled = not low end
	end
end

-- once a frame: the snow stays around the camera, the standards wave and show who holds the zone
function Grounds.step(dt, eye, clock)
	local set = Grounds.set
	if not set then return end
	if eye then
		set.weather.CFrame = CF(eye + V3(0, 16, 0))
		set.mist.CFrame = CF(eye.X, set.cold and 1.2 or 0.6, eye.Z)
	end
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
			-- a cloth right in front of the camera must not hide the fight
			local thin = eye and 0.85 * math.clamp((13 - (f.at.Position + V3(0, top - 2.5, 0) - eye).Magnitude) / 5, 0, 1) or 0
			local wind = clock * 2.4 + z.x
			if eye and (f.at.Position - eye).Magnitude > 120 and set.turn and (set.turn + z.x) % 4 >= 1 then continue end
			for _, q in f.cloth do
				local p, u = q[1], q[2]
				local lift = wind - u * 0.85
				p.CFrame = f.at * CF(0, top - u * 1.3, 0.5 + math.sin(lift) * 0.11 * u) * A(math.cos(lift) * 0.09 * u, math.sin(lift * 0.7) * 0.04 * u, 0) * q[3]
				p.Color = z.side:Lerp(Color3.new(), q[4])
				if p.Transparency ~= thin then p.Transparency = thin end
			end
		end
	end
	Dressing.step(clock, eye)
	-- the banners of the nation move in the same wind, one of them each frame and only where they are seen
	set.turn = (set.turn or 0) + 1
	for i, b in set.banners do
		if (set.turn + i) % 3 == 0 and (not eye or (b.at.Position - eye).Magnitude < 90) then
			for _, q in b.list do
				local lift = clock * 1.9 + b.at.X - q[2] * 3.2
				q[1].CFrame = b.at * CF(0, 0, math.sin(lift) * 0.24 * q[2]) * A(math.cos(lift) * 0.1 * q[2], 0, 0) * q[3]
			end
		end
	end
end

return Grounds
