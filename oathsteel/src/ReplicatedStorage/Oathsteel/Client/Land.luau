-- OATHSTEEL land: everything made of terrain: the sea of fire with its mountains around the Causeway, and the
-- snow, rock, grass and water under the other maps. A client lays the land of the map it plays on; in a test
-- in Studio the server lays it too, because some Studios draw the terrain of the server in every window.
--
-- Solid terrain ends half a cell (2 studs) outside the box it was filled with, on every side; water does not.
-- So all heights here are the heights that are seen, solid() lowers what it fills, and drops are cut wider.
local Shared = script.Parent.Parent.Shared
local Config = require(Shared.Config)
local Maps = require(Shared.Maps)
local Field = require(Shared.Field)
local V3, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local M = Enum.Material
local rgb = Color3.fromRGB
local HALF, CELL = 2, 4
local noise, abs, min, max, sqrt, huge = math.noise, math.abs, math.min, math.max, math.sqrt, math.huge

local Land = { busy = false }
local laying = 0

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

---------------------------------------------------------------- mountains
local function soft(u)
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end
-- folded noise from 0 to 1: sharp crests with valleys between them, the way water and ice cut a mountain
local function crest(x, z, seed, wide)
	local n, a, f, all = 0, 1, 1 / wide, 0
	for o = 1, 4 do
		local v = max(0, 1 - abs(noise(x * f, z * f, seed + o * 7.3)) * 2.1)
		n, all = n + v * v * a, all + a
		a, f = a * 0.42, f * 2.07
	end
	return n / all
end
-- a landscape from a field of heights, one cell of the terrain at a time, from corner to corner. Only the skin
-- is filled, so a mountain costs little. height(x, z): nil where there is nothing; look(x, z, h, steep): of what.
-- foot: how far down it goes where it ends. rest(work): told how much was done, so that nobody waits for the
-- mountains; it says true when they are no longer wanted
local function skin(S, x0, z0, x1, z1, height, look, rest, foot)
	local function at(v) return math.floor(v / CELL) end
	local ax, az, bx, bz = at(x0), at(z0), at(x1), at(z1)
	-- the heights, and twice the lowest of a place and those around it: the skin is two cells thick even where
	-- a cliff falls off, so no hole ever shows
	local top, low = {}, {}
	for i = ax - 2, bx + 2 do
		local h, l = {}, {}
		for k = az - 2, bz + 2 do
			h[k] = height((i + 0.5) * CELL, (k + 0.5) * CELL) or false
			l[k] = h[k] or foot or huge
		end
		top[i], low[i] = h, l
		if rest(bz - az) then return end
	end
	for edge = 1, 0, -1 do
		local out = {}
		for i = ax - edge, bx + edge do
			local a, b, c, l = low[i - 1], low[i], low[i + 1], {}
			for k = az - edge, bz + edge do
				l[k] = min(a[k - 1], a[k], a[k + 1], b[k - 1], b[k], b[k + 1], c[k - 1], c[k], c[k + 1])
			end
			out[i] = l
		end
		low = out
		if rest((bx - ax) * (bz - az) * 0.4) then return end
	end
	for i = ax, bx do
		local n = 0
		local a, b, c, l = top[i - 1], top[i], top[i + 1], low[i]
		for k = az, bz do
			local h = b[k]
			if h then
				local x, z = (i + 0.5) * CELL, (k + 0.5) * CELL
				local deep = h - l[k] + 7
				local steep = max(abs((a[k] or h) - h), abs((c[k] or h) - h), abs((b[k - 1] or h) - h), abs((b[k + 1] or h) - h)) / CELL
				S:box(CF(x, h - deep / 2, z), V3(CELL, deep, CELL), look(x, z, h, steep))
				n += 1
			end
		end
		if rest(n * 3) then return end
	end
end
-- how far a point lies outside a rectangle around the middle
local function outside(x, z, hx, hz)
	local dx, dz = max(0, abs(x) - hx), max(0, abs(z) - hz)
	return sqrt(dx * dx + dz * dz)
end

-- pillars of rock that rise from the water, green on top. list: { x, z, radius, height }
function Land.pillars(id, mode)
	if id ~= "Moongarden" then return {} end
	local rng, out = Random.new(33), {}
	local big = Config.Big[mode] ~= nil
	for ring, q in big and { { 9, 172, 200, 90, 150 }, { 15, 215, 262, 130, 215 }, { 18, 275, 330, 170, 250 } } or { { 8, 104, 132, 34, 74 }, { 14, 150, 200, 70, 130 }, { 18, 225, 310, 120, 205 } } do
		for i = 1, q[1] do
			local a = (i + ring * 0.37) / q[1] * math.pi * 2 + rng:NextNumber(-0.1, 0.1)
			local d, h = rng:NextNumber(q[2], q[3]), rng:NextNumber(q[4], q[5])
			local x, z, r = math.cos(a) * d, math.sin(a) * d, h * rng:NextNumber(0.13, 0.19) + 9
			-- the islands with the temples keep their air
			if big or abs(x) > 44 + r or abs(z) > 112 + r then out[#out + 1] = { x, z, r, h } end
		end
	end
	return out
end
local function pillar(S, q, base, rest)
	local px, pz, r, h = table.unpack(q)
	local function top(x, z)
		local dx, dz = x - px, z - pz
		local d = sqrt(dx * dx + dz * dz)
		if d < 0.1 then return base + h end
		-- grooves run down the sides
		local wide = r * (1 + 0.5 * noise(dx / d * 1.7 + px, dz / d * 1.7, pz * 0.01) + 0.1 * noise(dx / d * 4, dz / d * 4, px))
		local u = d / wide
		if u >= 1 then return nil end
		return base + h * (1 - 0.13 * u * u - 0.8 * u ^ 7) + noise(x * 0.09, z * 0.09, 3) * 9
	end
	skin(S, px - r * 1.5, pz - r * 1.5, px + r * 1.5, pz + r * 1.5, top, function(x, z, _, steep) return steep > 1.35 + noise(x * 0.06, z * 0.06, 8) and M.Rock or M.LeafyGrass end, rest, base)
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
-- how high the mountains around Frosthold are at a place. They begin right behind the fence and climb for a long
-- way; nil in the yard and over the gorge
function Land.slope(g, x, z)
	local field = g.zones ~= nil
	local far = field and 132 or 178
	local d = outside(x, z, g.hx, g.hz)
	if d < 5 then return nil end
	local h = soft((d - 4) / 15) * (9 + 15 * crest(x, z, 9, 30)) + soft((d - 10) / (far * 0.95)) * (46 + 176 * crest(x, z, 4, field and 120 or 96))
	for _, s in g.solids do
		if s.pit and abs(s.x) + s.hx > g.hx and s.x * x > 0 then
			if field then
				-- a shelf beyond the gorge: the ship lies on one, the smelter stands on the other
				if abs(x) < abs(s.x) + s.hx + HALF + 1 and abs(z - s.z) < s.hz + HALF then return nil end
				local off = max(soft((abs(z - s.z) - 21) / 12), soft((d - 46) / 26))
				h = h * off - 2.5 * (1 - off)
			else
				local mid = s.z + 11 * math.sin((d - 9) / 38) * soft(d / 60)
				local off = abs(z - mid) - s.hz - 3 - d * 0.06
				if off < 0 then return nil end
				h = -72 + (h + 72) * min(1, 0.42 + soft(off / 16))
			end
		end
	end
	return h
end
function LAND.Frosthold(S, g, field, rng, paved)
	S:colours({ [M.Snow] = rgb(214, 222, 234), [M.Rock] = rgb(92, 96, 110), [M.Ground] = rgb(120, 104, 92), [M.Glacier] = rgb(140, 178, 206), [M.Ice] = rgb(150, 190, 214) })
	S:box(CF(0, -76, 0), V3(760, 12, 760), M.Ice)
	plate(S, g.hx + 22, g.hz + 22, M.Snow, M.Rock, 72, g.solids)
	-- where many feet have walked the earth shows through
	local function way(...) path(S, rng, M.Ground, ...) end
	if g.paths then
		for _, p in g.paths do way(table.unpack(p)) end
	elseif field then
		for _, k in { 1, -1 } do
			way(0, 90 * k, 0, 0, 9) way(-73 * k, 88 * k, -72 * k, 20 * k, 8) way(-72 * k, 4 * k, -74 * k, -40 * k, 8) way(-60 * k, 8 * k, -14 * k, 2 * k, 8) way(-40 * k, 92 * k, 40 * k, 92 * k, 10)
		end
	else
		way(0, 28, 0, -28, 9)
	end
	S:disc(CF(0, -1, 0), 2, field and 20 or 21, M.Ground)
	if paved then bed(S, 20.5) end
	-- frozen puddles, and snow that the wind has blown against the walls
	local at = Field.new(g)
	for _ = 1, field and 26 or 5 do
		local x, z, r = rng:NextNumber(-1, 1) * (g.hx - 8), rng:NextNumber(-1, 1) * (g.hz - 8), rng:NextNumber(2.6, 5)
		if not at:beside(x, z, r + 2) and x * x + z * z > 23 * 23 then S:disc(CF(x, -1, z), 2, r, M.Ice) end
	end
	skin(S, -g.hx, -g.hz, g.hx, g.hz, function(x, z)
		local d, deep = at:beside(x, z, 6)
		d = min(d or 9, g.hx - abs(x), g.hz - abs(z))
		if deep or d > 2.6 or d < -2.5 then return nil end
		local h = (1 - max(d, 0) / 2.9) * (0.75 + 0.8 * noise(x * 0.11, z * 0.11, 5))
		return h > 0.2 and h or nil
	end, function() return M.Snow end, function() return false end)
	for _, s in g.solids do
		if s.p == "Rock" and s.r >= 5 then
			S:ball(V3(s.x, s.r * 0.25, s.z), s.r - 1, M.Rock)
			S:ball(V3(s.x + 1, s.r * 0.9, s.z - 1), s.r * 0.65, M.Rock)
			S:ball(V3(s.x + 1, s.r * 1.4, s.z - 1), s.r * 0.45, M.Snow)
		end
	end
	if not field then -- the gorge of the duel runs on between the mountains
		for _, s in g.solids do
			if s.pit then S:box(CF(s.x + (s.x < 0 and -20 or 20), -20, s.z), V3(44, 130, (s.hz + HALF) * 2), M.Air) end
		end
	end
	local far = field and 132 or 178
	S:later(function(rest)
		skin(S, -g.hx - far, -g.hz - far, g.hx + far, g.hz + far, function(x, z) return Land.slope(g, x, z) end, function(x, z, h, steep)
			return (steep > 1.5 + 0.8 * noise(x * 0.05, z * 0.05, 2) or h < -6) and M.Rock or M.Snow
		end, rest, -74)
	end)
end
function LAND.Moongarden(S, g, field, rng, paved)
	S:colours({ [M.LeafyGrass] = rgb(84, 104, 76), [M.Rock] = rgb(84, 88, 98), [M.Pavement] = rgb(124, 126, 132), [M.Limestone] = rgb(146, 146, 150), [M.Ground] = rgb(74, 74, 58) })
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
		for _, p in g.paths or {} do way(table.unpack(p)) end
		for _, k in g.paths and {} or { 1, -1 } do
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
		-- moss and bare earth between the paths
		local at = Field.new(g)
		for _ = 1, 44 do
			local x, z, r = rng:NextNumber(-1, 1) * (g.hx - 5), rng:NextNumber(-1, 1) * (g.hz - 5), rng:NextNumber(2.4, 5.5)
			if not at:beside(x, z, r + 1.5) and x * x + z * z > 24 * 24 then S:disc(CF(x, -1, z), 2, r, M.Ground) end
		end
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
	end
	for _, q in Land.pillars("Moongarden", field and "Dominion" or "Duel") do
		S:later(function(rest) pillar(S, q, field and -80 or -24, rest) end)
	end
end

-- lava far below and mountains around
function LAND.Causeway(S)
	S:box(CF(0, -72, 0), V3(720, 14, 720), M.CrackedLava)
	-- a crown of black mountains; one of them is the fire they all came from
	local vx, vz = -196, -262
	S:later(function(rest)
		skin(S, -348, -348, 348, 348, function(x, z)
			local d = sqrt(x * x + z * z)
			if d < 246 or d > 348 then return nil end
			local h = soft((d - 246) / 74) * (30 + 180 * crest(x, z, 2, 128))
			local v = sqrt((x - vx) ^ 2 + (z - vz) ^ 2)
			local cone = 236 - 2.5 * v + 0.0068 * v * v + noise(x * 0.06, z * 0.06, 4) * 13
			if v < 150 and cone > h then h = v < 17 and 188 or cone end
			return h > 3 and h - 72 or nil
		end, function(x, z, h, steep)
			local v = sqrt((x - vx) ^ 2 + (z - vz) ^ 2)
			-- streams of fire find their way down its side
			if v < 17 or v < 128 and abs(noise((x - vx) / v * 2.6, (z - vz) / v * 2.6, v * 0.006)) < 0.05 then return M.CrackedLava end
			return (steep > 1.2 or h > 6) and M.Rock or M.Basalt
		end, rest)
	end)
	S:colours({ [M.CrackedLava] = rgb(255, 92, 28), [M.Rock] = rgb(74, 66, 72), [M.Basalt] = rgb(48, 42, 48) })
end

-- lays the land of a map in the place of what was there. paved: the round and square floors of real stone are
-- put on top of it by Grounds
function Land.lay(id, mode, paved)
	if not LAND[id] then id = "Causeway" end
	local S = solid()
	S.T:Clear()
	laying += 1
	local mine, far = laying, {}
	function S:later(fn) far[#far + 1] = fn end
	local g = Maps.ground(id, mode)
	LAND[id](S, g, g.zones ~= nil, Random.new(12), paved)
	if not S.T:FindFirstChildOfClass("Clouds") then Instance.new("Clouds").Parent = S.T end
	-- the ground under the feet is there at once, the mountains grow during the next moments
	Land.busy = true
	task.spawn(function()
		local done = 0
		local function rest(work)
			done += work
			if done > 3600 then
				done = 0
				task.wait()
			end
			return laying ~= mine
		end
		for _, fn in far do
			fn(rest)
			if laying ~= mine then return end
		end
		Land.busy = false
	end)
end

return Land
