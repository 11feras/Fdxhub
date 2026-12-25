-- OATHSTEEL: the three battlefields. Every solid here is both a wall for the fight and a building on
-- the screen: p names the piece that stands there. A big field is written once for one half and turned
-- around the middle for the other, so neither side ever has the better ground.
local Config = require(script.Parent.Config)
local Maps = {}

local pi = math.pi

local function box(p, x, z, hx, hz, h, a) return { p = p, x = x, z = z, hx = hx, hz = hz, h = h, a = a or 0 } end
local function round(p, x, z, r, h) return { p = p, x = x, z = z, r = r, h = h } end
local function pit(x, z, hx, hz) return { p = "Pit", x = x, z = z, hx = hx, hz = hz, h = 0, a = 0, pit = true } end
-- a wall from one point to another
local function wall(p, x1, z1, x2, z2, h, thick)
	local dx, dz = x2 - x1, z2 - z1
	return box(p, (x1 + x2) / 2, (z1 + z2) / 2, math.sqrt(dx * dx + dz * dz) / 2, thick or 1.4, h, math.atan2(-dz, dx))
end
-- the same things again, turned by half a circle around the middle. other: what stands there instead, if it is
-- something else of the same size
local function turned(list, other)
	local out = {}
	for _, s in list do
		out[#out + 1] = s
		local t = table.clone(s)
		if s.x then
			t.x, t.z = -s.x, -s.z
			if s.a then t.a = s.a + pi end
			t.p = other and other[s.p] or s.p
			if s.x ~= 0 or s.z ~= 0 then out[#out + 1] = t end
		else
			t[1], t[2] = -s[1], -s[2]
			if s[1] ~= 0 or s[2] ~= 0 then out[#out + 1] = t end
		end
	end
	return out
end

-- where the two of a pair start: { x, z of the first team, x, z of the second }; the other half swaps them
local function couples(list)
	local out = {}
	for _, p in list do
		out[#out + 1] = p
		out[#out + 1] = { -p[3], -p[4], -p[1], -p[2] }
	end
	return out
end

-- What only some modes use lies next to the walls of the big field: pairs (Elimination), boosts (Elimination and
-- Skirmish) and the shrines of the first team (Tribute; the offerings lie where Dominion has its zones).
Maps.List = {
	{
		id = "Causeway", En = "THE CAUSEWAY", note = "A ring of old stone above a sea of fire", nation = "Crown", mood = "arena",
		-- gaps in the rim where a throw means death
		duel = { radius = 40, spawn = 11, ledges = { { -0.42, 0.42 }, { 2.72, -2.72 } } },
	},
	{
		id = "Frosthold", En = "FROSTHOLD", note = "Longhouses and bridges over a frozen gorge", nation = "Rime", mood = "frost",
		duel = {
			hx = 38, hz = 32, spawn = 11, rim = "Palisade",
			solids = {
				pit(41, 2, 9, 13), pit(-41, -7, 8, 10),
				round("Runestone", -17, 15, 1.7, 11), box("Crates", 21, -25, 4, 2.6, 4), box("Logs", -24, 26, 5, 2.4, 4),
				round("Runestone", 24, 23, 1.7, 11),
			},
		},
		field = {
			hx = 104, hz = 104, rim = "Cliff",
			zones = {
				{ id = "A", x = -72, z = 12, r = 11, En = "THE DOCK" },
				{ id = "B", x = 0, z = 0, r = 14, En = "THE BREACH" },
				{ id = "C", x = 72, z = -12, r = 11, En = "THE FORGE" },
			},
			spawns = { { -15, 92 }, { -5, 94 }, { 5, 94 }, { 15, 92 } }, gate = 78,
			solids = turned({
				-- the yard where a team arrives, with three ways out
				wall("Palisade", -104, 82, -80, 82, 13), wall("Palisade", -66, 82, -10, 82, 13), wall("Palisade", 10, 82, 64, 82, 13), wall("Palisade", 78, 82, 104, 82, 13),
				box("Longhouse", -36, 50, 15, 13, 23), box("Hall", -36, -38, 14, 20, 26, 0), round("Tower", -34, 6, 6.5, 30),
				-- the open gorge beside the dock, and the one crossed by a bridge
				pit(-103, 12, 9, 22), round("Rock", -99, -16, 6, 12), round("Rock", -99, 40, 6, 12),
				pit(-93, -51, 11, 7), pit(-61, -51, 11, 7),
				round("Rock", -88, -32, 3.6, 8), box("Crates", -55, -27, 3, 2.4, 4), round("Runestone", -58, 32, 1.6, 11), round("Runestone", -57, -8, 1.6, 11),
				box("Sled", -91, 63, 3.6, 2, 4, 0.5), box("Barricade", -17, 34, 3.4, 1, 4, 0.35), box("Logs", 15, 66, 4, 2, 4, 0.2),
				round("Fire", -34, 97, 2.2, 3), box("Dock", -87.5, 37, 3, 3, 12),
			}, { Dock = "Forge" }),
			rises = turned({ { x = -72, z = 12, r0 = 11.6, r1 = 15, h = 1.2 }, { x = -77, z = -51, hx = 5, hz = 9, a = 0, h = 1.5 } }),
			nodes = turned({
				{ 0, 92 }, { -40, 92 }, { -73, 91 }, { 40, 92 }, { 71, 91 }, { -73, 74 }, { 0, 74 }, { -40, 72 }, { 36, 72 }, { 77, 72 }, { 77, 62 }, { 77, 40 },
				{ 0, 40 }, { -15, 24 }, { 13, 22 }, { -35, 25 }, { -18, 6 }, { -36, -9 }, { -20, -14 }, { -54, 22 }, { -53, -10 }, { -72, 12 }, { -76, 34 }, { -72, 48 }, { -72, -12 }, { -70, -34 },
				{ 0, 14 }, { 0, 0 }, { 64, 26 }, { 92, 72 },
			}),
			pairs = couples({ { -72, 21, -72, 3 }, { 0, 49, 0, 31 } }),
			boosts = turned({ { id = "Edge", x = 0, z = 0 }, { id = "Heal", x = -36, z = -9 }, { id = "Stout", x = -35, z = 25 }, { id = "Speed", x = -72, z = 48 } }),
			shrines = { { id = "Edge", x = -12, z = 58 }, { id = "Wall", x = -38, z = 78.4 }, { id = "Sight", x = 37, z = 78.4 } },
		},
	},
	{
		id = "Moongarden", En = "MOON GARDEN", note = "Temples, still water and a long way down", nation = "Jade", mood = "moon",
		duel = {
			hx = 26, hz = 44, spawn = 11, rim = "Railing",
			solids = {
				pit(-30, 11, 7, 13), pit(30, -11, 7, 13),
				round("Lantern", 15, 29, 1.5, 9), round("Lantern", -15, -29, 1.5, 9), round("Lantern", -15, 34, 1.5, 9), round("Lantern", 15, -34, 1.5, 9),
			},
		},
		field = {
			hx = 100, hz = 102, rim = "GardenWall",
			zones = {
				{ id = "A", x = -66, z = -4, r = 11, En = "THE OLD TREE" },
				{ id = "B", x = 0, z = 0, r = 14, En = "THE MOON COURT" },
				{ id = "C", x = 66, z = 4, r = 11, En = "THE BELL" },
			},
			spawns = { { -15, 90 }, { -5, 92 }, { 5, 92 }, { 15, 90 } }, gate = 76,
			solids = turned({
				wall("GardenWall", -100, 80, -60, 80, 11), wall("GardenWall", -46, 80, -12, 80, 11), wall("GardenWall", 12, 80, 46, 80, 11), wall("GardenWall", 60, 80, 100, 80, 11),
				box("Temple", -60, 52, 22, 12, 27, 0),
				-- the walled garden of the old tree: a moon gate to the court, one to the pond, a path along the cliff
				wall("GardenWall", -38, 41, -38, 15, 11), wall("GardenWall", -38, -1, -38, -44, 11), wall("GardenWall", -92, -44, -74, -44, 11), wall("GardenWall", -60, -44, -38, -44, 11),
				pit(-101, 12, 9, 50), round("Rock", -98, -45, 6, 9),
				round("Elder", -84, 22, 1.9, 24), round("Rock", -46, -34, 3.4, 6), round("Lantern", -48, 30, 1.5, 9), round("Lantern", -83, -30, 1.5, 9),
				round("Pavilion", -30, -62, 7, 17), box("Pond", -68, -66, 11, 6, 1), round("Tree", -91, -56, 1.9, 24), round("Tree", -50, -51, 1.9, 24),
				round("Lantern", -18, 19, 1.5, 9), round("Lantern", -18, -19, 1.5, 9), box("Hedge", -23, 45, 7, 1.8, 4), box("Hedge", -26, -38, 1.8, 7, 4),
			}, { Elder = "Bell" }),
			rises = turned({ { x = -66, z = -4, r0 = 11.6, r1 = 15, h = 1.2 } }),
			nodes = turned({
				{ 0, 91 }, { -30, 90 }, { -53, 90 }, { 30, 90 }, { 53, 90 }, { -53, 72 }, { 0, 72 }, { -30, 72 }, { 53, 72 }, { 46, 62 }, { 86, 72 }, { 84, 54 }, { 67, 54 }, { 67, 38 }, { 52, 54 },
				{ -87, 72 }, { -87, 52 }, { -86, 36 }, { -66, 30 }, { -66, 12 }, { -50, 7 }, { -30, 7 }, { -66, -4 }, { -66, -22 }, { -67, -37 }, { -86, -8 }, { -50, -20 },
				{ 0, 52 }, { -28, 27 }, { 0, 26 }, { 0, 0 }, { 32, 26 }, { 14, 60 }, { 33, 46 },
			}),
			pairs = couples({ { -66, 5, -66, -13 }, { 0, 53, 0, 35 } }),
			boosts = turned({ { id = "Edge", x = 0, z = 0 }, { id = "Heal", x = -30, z = 7 }, { id = "Stout", x = -28, z = 27 }, { id = "Speed", x = -67, z = -37 } }),
			shrines = { { id = "Edge", x = -9, z = 53 }, { id = "Wall", x = -29, z = 76.4 }, { id = "Sight", x = 29, z = 76.4 } },
		},
	},
}

Maps.ById = {}
for i, m in Maps.List do
	Maps.ById[m.id] = m
	m.index = i
end

-- the ground for a mode: the big field for every battle of four against four, the small place for everything else
local altars = {}
function Maps.ground(id, modeName)
	local m = Maps.ById[id] or Maps.List[1]
	if not Config.Big[modeName] then return m.duel end
	if modeName ~= "Tribute" or not m.field then return m.field end
	-- nobody walks through a shrine
	if not altars[m.id] then
		local g = table.clone(m.field)
		g.solids = table.clone(g.solids)
		for k = 1, -1, -2 do
			for _, q in g.shrines do table.insert(g.solids, { p = "Shrine", x = q.x * k, z = q.z * k, r = 1.5, h = 4.5, a = k == 1 and 0 or pi }) end
		end
		altars[m.id] = g
	end
	return altars[m.id]
end
function Maps.fits(id, modeName)
	return Maps.ById[id] ~= nil and Maps.ground(id, modeName) ~= nil
end
-- all maps on which a mode can be played
function Maps.of(modeName)
	local out = {}
	for _, m in Maps.List do
		if Maps.fits(m.id, modeName) then out[#out + 1] = m.id end
	end
	return out
end

return Maps
