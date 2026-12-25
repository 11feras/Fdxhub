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

-- The castle of a siege (Breach), the only ground that is not the same from both ends: team 1 comes from +z with the
-- ram, breaks the gate at z = 40, crosses the yard, breaks the gate at z = -44 and finds the commander behind it.
-- w: the piece its walls are built of, h: their height; more: what else stands around
local function castle(w, h, rim, more)
	local function both(list)
		local out = {}
		for _, s in list do
			out[#out + 1] = s
			local t = table.clone(s)
			if s.x then
				t.x, t.a = -s.x, s.a and -s.a
				if s.x ~= 0 then out[#out + 1] = t end
			else
				t[1] = -s[1]
				if s[1] ~= 0 then out[#out + 1] = t end
			end
		end
		return out
	end
	local solids = both({
		-- the outer wall has a small way in at both ends, the inner one has none
		wall(w, -60, 40, -50, 40, h), wall(w, -42, 40, -8, 40, h),
		wall(w, -60, -44, -8, -44, h),
	})
	for _, s in both(more.pairs or {}) do solids[#solids + 1] = s end
	for _, s in more.single or {} do solids[#solids + 1] = s end
	for i, z in { 40, -44 } do
		local g = box("Gate", 0, z, 8, 1, h)
		g.door = tostring(i)
		solids[#solids + 1] = g
	end
	local ram = box("Ram", 0, 100, 2.2, 5.5, 4.4) -- low: blades reach over it
	ram.ride = "ram"
	solids[#solids + 1] = ram
	return {
		hx = 60, hz = 128, rim = rim, siege = true, zones = {}, gate = 108, solids = solids,
		track = 100, docks = { 48, -36 }, pour = { 47, -37 },
		winches = { { x = 13, z = 34 }, { x = 21, z = -38 } },
		posts = { { x = 31, z = 63, r = 8.5 }, { x = 33, z = -6, r = 8.5 } },
		ballistas = { { x = -25, z = -26, phase = 2 }, { x = 27, z = -66, phase = 3 } },
		guardian = { x = -33, z = 2 }, throne = { x = 0, z = -104 },
		-- where a team arrives in each of the three parts of the battle
		spawns = { { -15, 116 }, { -5, 118 }, { 5, 118 }, { 15, 116 } },
		camps = {
			{ { { -15, 116 }, { -5, 118 }, { 5, 118 }, { 15, 116 } }, { { -15, 66 }, { -9, 68 }, { 9, 68 }, { 15, 66 } }, { { -14, -18 }, { -9, -14 }, { 9, -14 }, { 14, -18 } } },
			{ { { -46, -30 }, { 46, -30 }, { -40, -34 }, { 40, -34 } }, { { -46, -30 }, { 46, -30 }, { -40, -34 }, { 40, -34 } }, { { -46, -118 }, { 46, -118 }, { -38, -120 }, { 38, -120 } } },
		},
		rises = {},
		nodes = both({
			{ 0, 118 }, { -30, 118 }, { -12, 104 }, { -9, 84 }, { -9, 64 }, { -13, 53 }, { -54, 118 }, { -56, 62 }, { -46, 57 }, { -46, 47 }, { -46, 33 }, { -30, 56 }, { -30, 30 },
			{ -5.4, 48 }, { -5.4, 32 }, { -12, 25 }, { -14, 4 }, { -33, 14 }, { -46, 6 }, { -33, -12 }, { -46, -26 }, { -28, -36 }, { -12, -26 },
			{ -5.4, -36 }, { -5.4, -53 }, { -12, -62 }, { -30, -58 }, { -46, -66 }, { -46, -92 }, { -46, -118 }, { -20, -84 }, { 0, -88 }, { -16, -104 }, { -20, -120 }, { 0, -118 },
		}),
		-- trodden ways, for the land
		paths = { { 0, 124, 0, -110, 10 }, { -46, 56, -46, 20, 6 }, { 46, 56, 46, 20, 6 }, { -46, 56, 46, 56, 7 }, { -46, 22, 46, 22, 7 }, { -44, -112, 44, -112, 7 } },
	}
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

Maps.List[2].siege = castle("Palisade", 13, "Palisade", {
	pairs = {
		round("Tower", -17, 40, 6.5, 30), round("Tower", -17, -44, 6.5, 30),
		box("Barricade", -20, 72, 3.4, 1, 4, 0.35), round("Runestone", -22, -78, 1.7, 11), box("Barricade", -20, -8, 3.4, 1, 4, -0.3), round("Fire", -26, 112, 2.2, 3),
	},
	single = { box("Longhouse", -34, 88, 15, 13, 23), box("Longhouse", 38, 90, 15, 13, 23), box("Crates", 52, 26, 4, 2.6, 4), box("Logs", -53, -36, 4, 2.4, 4), box("Sled", 40, -84, 3.6, 2, 4, 0.5), round("Runestone", 52, -8, 1.7, 11) },
})
Maps.List[3].siege = castle("GardenWall", 11, "GardenWall", {
	pairs = {
		round("Lantern", -11, 60, 1.5, 9), round("Lantern", -21, -8, 1.5, 9), round("Lantern", -21, -78, 1.5, 9), round("Tree", -53, 14, 1.9, 24), round("Tree", -54, -78, 1.9, 24),
		box("Hedge", -22, 78, 1.8, 7, 4),
	},
	single = { box("Temple", -37, 92, 22, 12, 27), round("Pavilion", 38, 92, 7, 17), box("Hedge", 40, 112, 7, 1.8, 4), round("Rock", 53, -34, 3.4, 6), round("Rock", -20, 24, 2.6, 5) },
})
Maps.List[2].siege.commander, Maps.List[2].siege.keeper = "Floebreaker", "Portcullis"
Maps.List[3].siege.commander, Maps.List[3].siege.keeper = "Nezha", "BullKing"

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
	if modeName == "Breach" then return m.siege end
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
