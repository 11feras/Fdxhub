-- OATHSTEEL land: everything made of terrain: the sea of fire with its mountains around the Causeway, and the
-- snow, rock, grass and water under the other maps. A client lays the land of the map it plays on; in a test
-- in Studio the server lays it too, because some Studios draw the terrain of the server in every window.
--
-- Solid terrain ends half a cell (2 studs) outside the box it was filled with, on every side; water does not.
-- So all heights here are the heights that are seen, solid() lowers what it fills, and drops are cut wider.
local Shared = script.Parent.Parent.Shared
local Maps = require(Shared.Maps)
local V3, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local M = Enum.Material
local rgb = Color3.fromRGB
local HALF = 2

local Land = {}

-- the terrain with the calls used here; everything but water lands where it is seen
local function solid()
	local T = workspace.Terrain
	local down = CF(0, -HALF, 0)
	local S = { T = T }
	function S:box(at, size, m) T:FillBlock(m == M.Water and at or down * at, size, m) end
	function S:disc(at, h, r, m) T:FillCylinder(m == M.Water and at or down * at, h, r, m) end
	function S:ball(p, r, m) T:FillBall(p - V3(0, HALF, 0), r, m) end
	function S:colours(list) for m, c in list do T:SetMaterialColor(m, c) end end
	return S
end

local function peaks(S, rng, near, far, high, rock, cap, base)
	for i = 1, 26 do
		local a = i / 26 * math.pi * 2 + rng:NextNumber(-0.08, 0.08)
		local d, h = rng:NextNumber(near, far), rng:NextNumber(high * 0.45, high)
		local wide = h * rng:NextNumber(0.5, 0.68)
		local lx, lz = rng:NextNumber(-1, 1) * wide * 0.3, rng:NextNumber(-1, 1) * wide * 0.3
		for k = 0, 11 do
			local u = k / 12
			local jag = rng:NextNumber(0.86, 1.14)
			S:disc(CF(math.cos(a) * d + lx * u, base + h * (u + 0.04), math.sin(a) * d + lz * u) * A(rng:NextNumber(-0.2, 0.2), 0, rng:NextNumber(-0.2, 0.2)), h / 9, math.max(4, wide * (1 - u) * jag), u > 0.42 and cap or rock)
		end
	end
end
-- a plate with drops cut through it. low: how far it lies below the feet, where a floor is laid over it
local function plate(S, hx, hz, top, under, deep, solids, low)
	low = low or 0
	S:box(CF(0, -deep / 2 - 1, 0), V3(hx * 2, deep - 2, hz * 2), under)
	S:box(CF(0, -1 - low / 2, 0), V3(hx * 2, 2 - low, hz * 2), top)
	for _, s in solids do
		if s.pit then S:box(CF(s.x, -deep / 2 + 5, s.z) * A(0, s.a or 0, 0), V3((s.hx + HALF) * 2, deep + 12, (s.hz + HALF) * 2), M.Air) end
	end
end
-- a strip of another ground, trodden by many feet: its edges wander a little
local function path(S, rng, m, x1, z1, x2, z2, w)
	local d = math.sqrt((x2 - x1) ^ 2 + (z2 - z1) ^ 2)
	S:box(CF((x1 + x2) / 2, -1, (z1 + z2) / 2) * A(0, math.atan2(x2 - x1, z2 - z1), 0), V3(w - 3, 2, d), m)
	for i = 0, d, 7 do
		local k = i / d
		S:disc(CF(x1 + (x2 - x1) * k + rng:NextNumber(-1.4, 1.4), -1, z1 + (z2 - z1) * k + rng:NextNumber(-1.4, 1.4)), 2, w / 2 + rng:NextNumber(-1.6, 0.9), m)
	end
end
-- the ground gives way under a round floor of real stone
local function bed(S, r) S:disc(CF(0, 1.2, 0), 3.6, r, M.Air) end

local LAND = {}
function LAND.Frosthold(S, g, field, rng, paved)
	S:colours({ [M.Snow] = rgb(214, 222, 234), [M.Rock] = rgb(92, 96, 110), [M.Ground] = rgb(120, 104, 92), [M.Glacier] = rgb(140, 178, 206), [M.Ice] = rgb(150, 190, 214) })
	S:box(CF(0, -76, 0), V3(760, 12, 760), M.Ice)
	plate(S, g.hx + 22, g.hz + 22, M.Snow, M.Rock, 72, g.solids)
	-- where many feet have walked the earth shows through
	local function way(...) path(S, rng, M.Ground, ...) end
	if field then
		for _, k in { 1, -1 } do
			way(0, 90 * k, 0, 0, 9) way(-73 * k, 88 * k, -72 * k, 20 * k, 8) way(-72 * k, 4 * k, -74 * k, -40 * k, 8) way(-60 * k, 8 * k, -14 * k, 2 * k, 8) way(-40 * k, 92 * k, 40 * k, 92 * k, 10)
		end
	else
		way(0, 28, 0, -28, 9)
	end
	S:disc(CF(0, -1, 0), 2, field and 20 or 21, M.Ground)
	if paved then bed(S, 20.5) end
	-- cliffs stand around the field
	local function pile(x, z, h)
		local a = A(rng:NextNumber(-0.2, 0.2), rng:NextNumber(-0.8, 0.8), rng:NextNumber(-0.2, 0.2))
		local w = rng:NextNumber(14, 21)
		S:box(CF(x, h / 2 - 8, z) * a, V3(w, h + 16, w), M.Rock)
		S:box(CF(x, h, z) * a, V3(w, 3.6, w), M.Snow)
	end
	local out, step = 17, 11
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
			S:ball(V3(s.x, s.r * 0.25, s.z), s.r - 1, M.Rock)
			S:ball(V3(s.x + 1, s.r * 0.9, s.z - 1), s.r * 0.65, M.Rock)
			S:ball(V3(s.x + 1, s.r * 1.4, s.z - 1), s.r * 0.45, M.Snow)
		end
	end
	peaks(S, rng, 235, 320, 210, M.Rock, M.Snow, -72)
end
function LAND.Moongarden(S, g, field, rng, paved)
	S:colours({ [M.LeafyGrass] = rgb(70, 94, 64), [M.Rock] = rgb(84, 88, 98), [M.Pavement] = rgb(124, 126, 132), [M.Limestone] = rgb(146, 146, 150) })
	local T = S.T
	T.WaterColor, T.WaterReflectance, T.WaterTransparency, T.WaterWaveSize, T.WaterWaveSpeed = rgb(22, 48, 62), 1, 0.4, 0.06, 5
	if field then
		S:box(CF(0, -78, 0), V3(760, 12, 760), M.Water)
		-- plain grass would grow long blades that hide the feet
		plate(S, g.hx + 14, g.hz + 16, M.LeafyGrass, M.Rock, 76, g.solids)
		-- the garden ends at the cliff on both sides
		for _, s in g.solids do
			if s.pit then
				local side = s.x < 0 and -1 or 1
				S:box(CF(s.x + side * 24, -20, s.z), V3((s.hx + HALF) * 2 + 30, 130, (s.hz + HALF) * 2), M.Air)
				S:box(CF(s.x + side * 24, -78, s.z), V3((s.hx + HALF) * 2 + 30, 12, (s.hz + HALF) * 2), M.Water)
			end
		end
		local function way(...) path(S, rng, M.Pavement, ...) end
		for _, k in { 1, -1 } do
			way(0, 98 * k, 0, 0, 10) way(-90 * k, 90 * k, 90 * k, 90 * k, 11) way(-53 * k, 90 * k, -53 * k, 70 * k, 9) way(-87 * k, 72 * k, -86 * k, 32 * k, 8) way(-66 * k, 30 * k, -66 * k, -40 * k, 9) way(-60 * k, 7 * k, -14 * k, 6 * k, 9) way(53 * k, 90 * k, 53 * k, 40 * k, 9)
		end
		S:disc(CF(0, -1, 0), 2, 19, M.Limestone)
		if paved then bed(S, 20.5) end
		for _, s in g.solids do
			if s.p == "Rock" and s.r >= 5 then
				S:ball(V3(s.x, s.r * 0.2, s.z), s.r - 1, M.Rock)
				S:ball(V3(s.x - 1, s.r * 0.8, s.z + 1), s.r * 0.6, M.Rock)
			end
		end
		peaks(S, rng, 230, 320, 190, M.Rock, M.Rock, -76)
	else
		-- a terrace in the middle of the lake
		S:box(CF(0, -22, 0), V3(760, 20, 760), M.Water)
		local more = paved and -1.4 or 0
		if paved then S:colours({ [M.Limestone] = rgb(48, 48, 56) }) end -- seen only through the joints of the floor
		plate(S, g.hx + more, g.hz + more, M.Limestone, M.Rock, 40, g.solids, paved and 0.8)
		for _, s in g.solids do
			if s.pit then S:box(CF(s.x, -22, s.z), V3((s.hx + HALF) * 2, 20, (s.hz + HALF) * 2), M.Water) end
		end
		for _, k in { 1, -1 } do -- an island behind each end
			S:box(CF(0, -13, 88 * k), V3(76, 18, 44), M.Rock)
			S:box(CF(0, -5, 88 * k), V3(72, 6, 40), M.LeafyGrass)
		end
		for i = 1, 14 do
			local a = i / 14 * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
			local d = rng:NextNumber(74, 110)
			S:ball(V3(math.cos(a) * d, -13, math.sin(a) * d), rng:NextNumber(4, 9), M.Rock)
		end
		peaks(S, rng, 200, 300, 190, M.Rock, M.Rock, -20)
	end
end

-- lava far below and mountains around
function LAND.Causeway(S)
	local rng = Random.new(78)
	S:box(CF(0, -72, 0), V3(620, 14, 620), M.CrackedLava)
	for i = 1, 34 do
		local a = i / 34 * math.pi * 2 + rng:NextNumber(-0.05, 0.05)
		local d, h = rng:NextNumber(290, 350), rng:NextNumber(70, 170)
		local base = rng:NextNumber(52, 74)
		for k = 0, 9 do
			local u = k / 9
			local jx, jz = rng:NextNumber(-1, 1) * 7 * (1 - u), rng:NextNumber(-1, 1) * 7 * (1 - u)
			S:disc(CF(math.cos(a) * d + jx, -70 + h * (u + 0.05), math.sin(a) * d + jz) * A(rng:NextNumber(-0.12, 0.12), 0, rng:NextNumber(-0.12, 0.12)), h / 8, math.max(4, base * (1 - u) ^ 1.25), u > 0.3 and M.Rock or M.Basalt)
		end
	end
	S:colours({ [M.CrackedLava] = rgb(255, 92, 28), [M.Rock] = rgb(74, 66, 72), [M.Basalt] = rgb(48, 42, 48) })
end

-- lays the land of a map in the place of what was there. paved: the round and square floors of real stone are
-- put on top of it by Grounds
function Land.lay(id, mode, paved)
	if not LAND[id] then id = "Causeway" end
	local S = solid()
	S.T:Clear()
	local g = Maps.ground(id, mode)
	LAND[id](S, g, g.zones ~= nil, Random.new(12), paved)
	if not S.T:FindFirstChildOfClass("Clouds") then Instance.new("Clouds").Parent = S.T end
end

return Land
