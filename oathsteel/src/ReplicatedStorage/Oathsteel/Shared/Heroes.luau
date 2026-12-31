-- OATHSTEEL: factions, heroes and full movesets. Every hero here is original to this game,
-- except the four Jade Court heroes, who come from public-domain Chinese classics
-- (Journey to the West, Investiture of the Gods) in our own design.
--
-- Move fields: t windup, r recovery, d damage, k kind, dir fixed direction (nil = follows guard),
-- ub unblockable, ud undodgeable, ha hyper armour, sup superior block, bleed/burn total damage,
-- lunge forward travel, range reach, arc half angle, push/pull studs, stun seconds, down knockdown,
-- heal share of damage, sap stamina, aoe hits all around, gain/need/spend stacks, soft soft-feints,
-- nxt chain table, enter stance after the move, cost stamina other than usual, a animation name,
-- top { t, d } when a blow from above is slower and stronger, or quicker and weaker, than from the side.
-- tier is worked out below: how deep a blow shakes whoever it meets (Config.Combat.Hit and Block).
-- The clock every kit keeps to: a light from standing takes at least 0.5 s, inside a chain 0.4, out of a dodge
-- 0.53, a bash 0.5. Anything quicker only follows a parry or a deflect.
-- Hero fields: open from standing, dodge out of a dodge, bash out of a forward dodge (with guardbreak),
-- zone light and heavy together, full the stance of the guard held down (added for whoever has no own one),
-- riposte after a parry, sprint out of a run, deflect after dodging into a blow ("grab" seizes the enemy).
-- Balance dials per hero: hp, and power, which scales all of that hero's damage.
local Heroes = {}

local function make(m, o)
	for k, v in o or {} do m[k] = v end
	return m
end
local function L(t, d, o)
	return make({ k = "light", t = t, d = d, r = 0.7, range = 9, lunge = 3.2, arc = 55, a = "swing" }, o)
end
-- a heavy that could go on leaves its owner open for a while if he stops there; the last one of a chain does not
local function H(t, d, o)
	local m = make({ k = "heavy", t = t, d = d, range = 10, lunge = 4.6, arc = 65, a = "swing", feint = true }, o)
	m.r = m.r or m.nxt and 1 or 0.7
	return m
end
-- a zone attack: one blow all around, quick for its strength, paid for with more stamina
local function Z(t, d, o)
	return make({ k = "heavy", t = t, d = d, r = 0.8, range = 10, lunge = 4, arc = 180, aoe = true, a = "spin", feint = true, zone = true }, o)
end
local function B(t, o)
	return make({ k = "bash", t = t, d = 0, r = 0.85, range = 7.6, lunge = 5, arc = 50, a = "bash", ub = true, stun = 0.65, dir = 1 }, o)
end

Heroes.Factions = {
	{ id = "Crown", En = "ORDER OF THE ASHEN CROWN", color = { 196, 160, 92 }, blurb = "Knights of a kingdom that burned. They fight with iron, wax and bells." },
	{ id = "Rime", En = "CHILDREN OF RIME", color = { 128, 178, 204 }, blurb = "Hunters of ice and whales from the far edge of the north." },
	{ id = "Lantern", En = "CRIMSON LANTERN ISLES", color = { 206, 62, 50 }, blurb = "Duelists who guard their dead with lanterns that never go out." },
	{ id = "Jade", En = "COURT OF THE JADE SUMMIT", color = { 74, 178, 124 }, blurb = "Heroes of the old Chinese legends, led by Sun Wukong." },
	{ id = "Tide", En = "THE FREE TIDE", color = { 224, 134, 58 }, blurb = "Pirates and desert knights who kneel to no crown." },
}

local list = {}
local function hero(h) list[#list + 1] = h end

---------------------------------------------------------------- ORDER OF THE ASHEN CROWN
hero({
	id = "Bellwarden", faction = "Crown", En = "BELLWARDEN", person = "Aldric Vane", level = 2,
	role = "Heavy. Every blow rings the bell louder; a full toll cannot be blocked.", hp = 126, power = 0.945, st = 120, speed = 0.92, weapon = "bellmaul",
	stack = { max = 3, En = "TOLL" },
	zone = "Tocsin", bash = "Shoulder",
	open = { light = "L1", heavy = "H1", special = "Shoulder" }, dodge = { light = "Chime", heavy = "Vault" }, sprint = "Charge",
	riposte = { light = "Knell", heavy = "Knell" },
	moves = {
		L1 = L(0.5, 11, { gain = 1, nxt = { light = "L2", heavy = "H2", special = "Shoulder" } }),
		L2 = L(0.5, 10, { gain = 1, nxt = { heavy = "H2", special = "Shoulder" } }),
		H1 = H(0.9, 27, { top = { t = 1, d = 30 }, ha = 0.45, gain = 1, soft = { special = "Shoulder" }, nxt = { light = "L2", heavy = "H2" } }),
		H2 = H(0.95, 30, { ha = 0.4, need = 2, spend = true, a = "slam", nxt = { heavy = "Peal" }, En = "Full Toll" }),
		Peal = H(1.1, 34, { ub = true, aoe = true, a = "spin", range = 11, spend = true, r = 0.9, En = "The Peal" }),
		Shoulder = B(0.6, { gain = 1, nxt = { light = "L2", heavy = "H2" }, En = "Shoulder Toll" }),
		Vault = H(0.75, 20, { a = "slam", lunge = 7, dir = 1 }),
		Knell = H(0.55, 24, { gain = 2, a = "butt", dir = 1, En = "Death Knell" }),
		Charge = H(0.6, 22, { ha = 0.1, down = true, a = "bash", lunge = 9, dir = 1 }),
		Tocsin = Z(0.66, 20, { ha = 0.3, gain = 1, En = "Tocsin" }),
		Chime = L(0.54, 11, { gain = 1, a = "butt", lunge = 5, En = "Chime Step" }),
	},
	list = { { "Shoulder", "A shoulder charge that stops the enemy and opens a chain" }, { "H2", "With 2 tolls it cannot be blocked" }, { "Peal", "The bell spins and hits everyone around him" } },
	exec = "hammer",
})
hero({
	id = "Candlebearer", faction = "Crown", En = "CANDLEBEARER", person = "Isolde Marr", level = 2, female = true,
	role = "Hybrid. A sword in one hand, a burning censer on a chain in the other.", hp = 133, power = 0.937, st = 125, speed = 1, weapon = "swordcenser",
	zone = "Thurible", bash = "Kneeler",
	open = { light = "L1", heavy = "H1", special = "Censer" }, dodge = { light = "Wisp", heavy = "Taper", special = "Censer" }, sprint = "Pilgrim",
	deflect = "Brand",
	moves = {
		L1 = L(0.5, 10, { nxt = { light = "L2", heavy = "H2", special = "Censer" } }),
		L2 = L(0.48, 9, { ud = true, nxt = { heavy = "Halo", special = "Halo" } }),
		H1 = H(0.82, 24, { top = { t = 0.92, d = 27 }, soft = { special = "Censer", light = "L2" }, nxt = { light = "L2", heavy = "H2", special = "Halo" } }),
		H2 = H(0.86, 26, { nxt = { heavy = "Halo", special = "Halo" } }),
		Censer = { k = "shot", t = 0.7, d = 6, r = 0.6, range = 15, arc = 14, lunge = 0, a = "whip", ub = true, burn = 12, dir = 1, feint = true, nxt = { light = "L2" }, En = "Censer Cast" },
		Halo = H(1.0, 20, { ub = true, aoe = true, a = "spin", burn = 12, range = 11, r = 0.85, En = "Burning Halo" }),
		Wisp = L(0.54, 12, { burn = 5, lunge = 5 }),
		Brand = H(0.36, 14, { ub = true, burn = 16, a = "thrust", En = "Branding Wax" }),
		Pilgrim = H(0.55, 21, { a = "thrust", lunge = 9, dir = 1 }),
		Thurible = Z(0.62, 17, { burn = 5, range = 11, En = "Thurible" }),
		Taper = H(0.64, 19, { a = "thrust", lunge = 6, burn = 4, En = "Taper Thrust" }),
		Kneeler = B(0.52, { a = "kick", push = 5, nxt = { light = "L2", special = "Halo" }, En = "Kneeler" }),
	},
	list = { { "Censer", "Strikes from range and sets the enemy on fire" }, { "Halo", "A burning spin that cannot be blocked" }, { "Brand", "After a deflect: a stab that leaves a long burn" } },
	exec = "ignite",
})
hero({
	id = "Portcullis", faction = "Crown", En = "PORTCULLIS", person = "Rourke Hale", level = 1,
	role = "Tank. Carries a castle gate as a shield and can block every side.", hp = 143, power = 0.838, st = 130, speed = 0.88, weapon = "gateshield",
	zone = "Rampart", bash = "Ram", full = "Gate",
	open = { light = "L1", heavy = "H1", special = { stance = "Gate" } }, dodge = { light = "Latch", heavy = "Postern", special = "Ram" }, sprint = "Siege",
	riposte = { light = "Hinge" },
	stances = { Gate = { full = true, drain = 9, speed = 0.45, En = "SHUT GATE", open = { light = "Hinge", heavy = "Drop", special = { stance = false } } } },
	moves = {
		L1 = L(0.52, 12, { a = "thrust", nxt = { light = "L2", heavy = "H2", special = "Ram" } }),
		L2 = L(0.5, 10, { a = "thrust", nxt = { heavy = "Drop", special = "Ram" } }),
		H1 = H(0.88, 27, { top = { t = 0.98, d = 30 }, ha = 0.5, soft = { special = "Ram" }, nxt = { light = "L2", heavy = "H2", special = "Ram" } }),
		H2 = H(0.94, 27, { ha = 0.4, soft = { special = "Ram" }, enter = "Gate" }),
		Ram = B(0.56, { push = 7, stun = 0.6, a = "shieldbash", nxt = { light = "L2", heavy = "Drop" }, En = "Gate Ram" }),
		Hinge = L(0.42, 13, { a = "shieldbash", stun = 0.55, dir = 1 }),
		Drop = H(1.0, 25, { ub = true, down = true, a = "shieldslam", dir = 1, En = "Falling Gate" }),
		Siege = B(0.5, { lunge = 11, push = 11, down = true, a = "shieldbash" }),
		Rampart = Z(0.68, 18, { sup = true, En = "Rampart" }),
		Latch = L(0.54, 11, { a = "thrust", lunge = 5, En = "Latch" }),
		Postern = H(0.72, 20, { a = "shieldbash", lunge = 6, push = 5, dir = 1, En = "Postern" }),
	},
	list = { { "Gate", "Blocks every side while your stamina drains" }, { "Ram", "A shield blow that pushes the enemy away" }, { "Drop", "Slams the gate down and floors the enemy" } },
	exec = "gate",
})
hero({
	id = "Quillon", faction = "Crown", En = "QUILLON", person = "Theo Finch", level = 3,
	role = "Technician. Flips the sword and strikes with the hilt to break your rhythm.", hp = 131, power = 0.956, st = 125, speed = 1, weapon = "longsword",
	zone = "RoundParry", bash = "Pommel", deflect = "Rondel",
	open = { light = "L1", heavy = "H1", special = { stance = "HalfSword" } }, dodge = { light = "Step", heavy = "Traverse", special = "Pommel" }, sprint = "Lance",
	riposte = { light = "Bind", heavy = "Mordhau" },
	stances = { HalfSword = { speed = 0.75, time = 2.2, En = "HALF-SWORD", open = { light = "Needle", heavy = "Mordhau", gb = "Lever", special = { stance = false } } } },
	moves = {
		L1 = L(0.5, 11, { nxt = { light = "L2", heavy = "H2", special = "Pommel" } }),
		L2 = L(0.46, 11, { nxt = { heavy = "Mordhau", special = "Pommel" } }),
		H1 = H(0.8, 25, { top = { t = 0.9, d = 28 }, soft = { light = "Needle", special = "Pommel" }, nxt = { light = "L2", heavy = "H2" } }),
		H2 = H(0.84, 28, { soft = { special = "Pommel" }, enter = "HalfSword" }),
		Pommel = B(0.52, { d = 4, sap = 14, a = "butt", nxt = { light = "Needle", heavy = "Mordhau" }, En = "Pommel Jolt" }),
		Needle = L(0.44, 13, { ud = true, a = "thrust", bleed = 6, En = "Needle" }),
		Mordhau = H(1.0, 33, { ub = true, a = "slam", nxt = { light = "L2" }, En = "Reversed Hammer" }),
		Lever = B(0.6, { down = true, a = "hook", stun = 0.9, En = "Lever Throw" }),
		Bind = L(0.36, 15, { a = "thrust", sup = true }),
		Step = L(0.54, 13, { lunge = 5 }),
		Lance = H(0.55, 23, { a = "thrust", lunge = 10, dir = 1 }),
		RoundParry = Z(0.6, 17, { sup = true, En = "Round Parry" }),
		Traverse = H(0.64, 21, { lunge = 6, En = "Traverse" }),
		Rondel = L(0.3, 14, { ub = true, bleed = 8, a = "thrust", En = "Rondel" }),
	},
	list = { { "HalfSword", "Half-sword stance: three different follow-ups" }, { "Mordhau", "A blow with the reversed hilt that cannot be blocked" }, { "Lever", "A guardbreak from the stance that throws them down" } },
	exec = "thrust",
})

---------------------------------------------------------------- CHILDREN OF RIME
hero({
	id = "Floebreaker", faction = "Rime", En = "FLOEBREAKER", person = "Hroda Isvein", level = 2, female = true,
	role = "Heavy. A huge ice axe, armoured swings and blows that split the ground.", hp = 122, power = 0.942, st = 120, speed = 0.93, weapon = "iceaxe",
	zone = "Whiteout", bash = "Floe",
	open = { light = "L1", heavy = "H1", special = "Crack" }, dodge = { light = "Splinter", heavy = "Calve" }, sprint = "Avalanche",
	moves = {
		L1 = L(0.52, 12, { nxt = { light = "L2", heavy = "H2", special = "Crack" } }),
		L2 = L(0.52, 11, { a = "butt", stun = 0.5, nxt = { heavy = "Sunder", special = "Crack" } }),
		H1 = H(0.88, 28, { top = { t = 0.98, d = 31 }, ha = 0.4, soft = { light = "L2" }, nxt = { light = "L2", heavy = "H2", special = "Crack" }, En = "Glacier Swing" }),
		H2 = H(0.92, 31, { ha = 0.35, nxt = { heavy = "Sunder", special = "Crack" } }),
		Sunder = H(1.05, 36, { ub = true, ha = 0.3, a = "slam", r = 0.85, En = "Sunder" }),
		Crack = { k = "bash", t = 0.78, d = 10, r = 0.7, range = 13, arc = 40, lunge = 2, a = "slam", ub = true, stun = 0.7, slow = 2.5, dir = 1, feint = true, nxt = { light = "L2", heavy = "H2" }, En = "Ice Crack" },
		Calve = H(0.7, 22, { ud = true, lunge = 6 }),
		Avalanche = H(0.62, 25, { ub = true, lunge = 11, a = "slam", dir = 1 }),
		Whiteout = Z(0.7, 21, { ha = 0.3, slow = 1.2, En = "Whiteout" }),
		Splinter = L(0.54, 12, { a = "butt", lunge = 5, En = "Splinter" }),
		Floe = B(0.58, { a = "headbutt", push = 5, ha = 0.3, nxt = { light = "L2", heavy = "H2" }, En = "Floe Ram" }),
	},
	list = { { "Crack", "Hits the ground: a wave of ice that slows the enemy" }, { "Sunder", "Chain finisher: a split that cannot be blocked" }, { "H1", "Hyper armour: the swing lands even if you are hit" } },
	exec = "cleave",
})
hero({
	id = "Sealhunter", faction = "Rime", En = "SEALHUNTER", person = "Ulfar Kaldr", level = 2,
	role = "Berserker. Two ice picks and a chain that never has to end; the longer it runs, the harder he is to stop.", hp = 120, power = 1.173, st = 130, speed = 1.08, weapon = "picks",
	zone = "Flurry", bash = "Hook",
	open = { light = "L1", heavy = "H1", special = "Hook" }, dodge = { light = "Slip", heavy = "Rake", special = "Hook" }, sprint = "Pounce",
	deflect = "Gaff",
	moves = {
		L1 = L(0.5, 9, { nxt = { light = "L2", heavy = "H2", special = "Hook" } }),
		L2 = L(0.42, 9, { nxt = { light = "L3", heavy = "Frenzy", special = "Hook" } }),
		L3 = L(0.42, 9, { bleed = 6, nxt = { light = "L2", heavy = "H2", special = "Hook" } }),
		H1 = H(0.76, 22, { top = { t = 0.68, d = 20 }, soft = { light = "L2", special = "Hook" }, nxt = { light = "L2", heavy = "H2", special = "Hook" } }),
		H2 = H(0.78, 24, { ha = 0.4, bleed = 6, soft = { light = "L3", special = "Hook" }, nxt = { light = "L3", heavy = "Frenzy", special = "Hook" } }),
		Frenzy = H(0.95, 28, { ub = true, ha = 0.3, a = "cross", soft = { light = "L3" }, nxt = { light = "L2", heavy = "H2" }, En = "Frost Frenzy" }),
		Hook = B(0.6, { d = 5, pull = 4, a = "hook", stun = 0.6, nxt = { light = "L3", heavy = "H2" }, En = "Ice Hook" }),
		Slip = L(0.54, 11, { lunge = 6 }),
		Rake = H(0.62, 18, { bleed = 8, lunge = 6 }),
		Gaff = L(0.3, 12, { ub = true, bleed = 14, a = "cross", stun = 0.7, En = "Gaff" }),
		Pounce = H(0.52, 20, { lunge = 12, a = "cross", dir = 1, bleed = 6 }),
		Flurry = Z(0.56, 15, { bleed = 4, En = "Flurry" }),
	},
	list = { { "H2", "Every heavy inside the chain has hyper armour, can turn into a light, and the chain starts over" }, { "Frenzy", "Two crossing cuts that cannot be blocked; the chain goes on from here" }, { "Gaff", "A deflect that causes heavy bleeding" } },
	exec = "dual",
})
hero({
	id = "Runewife", faction = "Rime", En = "RUNEWIFE", person = "Sigrun Ashlock", level = 3, female = true,
	role = "Support. Carves runes with every hit, then breaks them all at once.", hp = 131, power = 1.053, st = 130, speed = 0.98, weapon = "runestaff",
	stack = { max = 4, En = "RUNES" },
	zone = "RuneRing", bash = "Gust", deflect = "Ward",
	open = { light = "L1", heavy = "H1", special = "Seal" }, dodge = { light = "Drift", heavy = "Hoarfrost", special = "Gust" }, sprint = "Omen",
	riposte = { light = "Gust", heavy = "Doom" },
	moves = {
		L1 = L(0.5, 10, { gain = 1, range = 10.5, nxt = { light = "L2", heavy = "H2", special = "Gust" }, En = "Rune Mark" }),
		L2 = L(0.48, 9, { gain = 1, a = "butt", nxt = { light = "L3", heavy = "Fimbul", special = "Gust" } }),
		L3 = L(0.5, 10, { gain = 1, a = "thrust", ud = true, nxt = { heavy = "Fimbul" } }),
		H1 = H(0.84, 23, { top = { t = 0.94, d = 26 }, gain = 1, range = 11, soft = { special = "Gust" }, nxt = { light = "L2", heavy = "H2" } }),
		H2 = H(0.88, 25, { gain = 1, range = 11, nxt = { heavy = "Fimbul", special = "Seal" } }),
		Gust = B(0.58, { push = 8, range = 9, a = "palm", nxt = { light = "L3" }, En = "Winter Gust" }),
		Seal = { k = "bash", t = 0.85, d = 8, r = 0.7, range = 12, arc = 45, lunge = 0, a = "slam", ub = true, stun = 0.6, spend = true, per = 5, healper = 4, dir = 1, feint = true, En = "Break the Runes" },
		Doom = H(0.7, 26, { gain = 2, a = "slam", dir = 1 }),
		Drift = L(0.54, 11, { gain = 1, a = "thrust", lunge = 5 }),
		Omen = H(0.58, 21, { gain = 1, a = "slam", lunge = 10, dir = 1 }),
		Fimbul = H(1.0, 28, { ub = true, gain = 1, a = "slam", range = 11, slow = 1.5, En = "Fimbul Blow" }),
		RuneRing = Z(0.64, 16, { gain = 1, range = 11, En = "Ring of Runes" }),
		Hoarfrost = H(0.66, 19, { gain = 1, a = "slam", lunge = 6, dir = 1, En = "Hoarfrost" }),
		Ward = L(0.32, 12, { ub = true, gain = 2, a = "palm", push = 6, stun = 0.7, En = "Rune Ward" }),
	},
	list = { { "L1", "Every hit carves a rune on the enemy" }, { "Seal", "Breaks the runes: more damage and healing per rune" }, { "Gust", "A gust that pushes the enemy to the edge, or away from it" } },
	exec = "staff",
})
hero({
	id = "Harpooner", faction = "Rime", En = "HARPOONER", person = "Bjarke Tand", level = 1,
	role = "Range control. A chained harpoon that drags you back to him.", hp = 131, power = 1.011, st = 120, speed = 0.96, weapon = "harpoon",
	zone = "LongHaul", bash = "Boot", deflect = "grab",
	open = { light = "L1", heavy = "H1", special = "Cast" }, dodge = { light = "Jab", heavy = "Flense", special = "Boot" }, sprint = "Breach",
	moves = {
		L1 = L(0.5, 10, { a = "thrust", range = 11.5, nxt = { light = "L2", heavy = "H2", special = "Boot" } }),
		L2 = L(0.48, 10, { a = "thrust", range = 11.5, bleed = 5, nxt = { heavy = "Leviathan", special = "Boot" } }),
		H1 = H(0.84, 25, { top = { t = 0.94, d = 28 }, range = 12, soft = { special = "Boot" }, nxt = { light = "L2", heavy = "H2" } }),
		H2 = H(0.9, 28, { range = 12, a = "thrust", bleed = 6, soft = { special = "Boot" }, nxt = { heavy = "Leviathan" }, En = "Whale Lance" }),
		Cast = { k = "shot", t = 0.85, d = 9, r = 0.75, range = 24, arc = 9, lunge = 0, a = "throw", ub = true, pull = 14, stun = 0.75, dir = 1, feint = true, nxt = { light = "L2", heavy = "H2" }, En = "Harpoon Cast" },
		Boot = B(0.52, { a = "kick", push = 5, nxt = { light = "L2" }, En = "Deck Boot" }),
		Jab = L(0.54, 12, { a = "thrust", range = 11, lunge = 4 }),
		Breach = H(0.58, 23, { a = "thrust", lunge = 11, bleed = 6, dir = 1 }),
		Leviathan = H(1.0, 31, { ub = true, a = "thrust", range = 12.5, bleed = 6, En = "Leviathan" }),
		LongHaul = Z(0.66, 18, { range = 11.5, En = "Long Haul" }),
		Flense = H(0.66, 20, { lunge = 6, bleed = 4, En = "Flense" }),
	},
	list = { { "Cast", "Throws the harpoon and reels you in" }, { "Boot", "A kick that breaks the guard and pushes" }, { "H2", "A long thrust that causes bleeding" } },
	exec = "impale",
})

---------------------------------------------------------------- CRIMSON LANTERN ISLES
hero({
	id = "EmberLantern", faction = "Lantern", En = "EMBER LANTERN", person = "Kagehira Ren", level = 3,
	role = "Draw duelist. Sheathes the blade, then cuts in a flash.", hp = 131, power = 1.045, st = 125, speed = 1.05, weapon = "katana",
	zone = "EmberRing", bash = "Geta",
	open = { light = "L1", heavy = "H1", special = { stance = "Sheathed" } }, dodge = { light = "Afterglow", heavy = "Fall", special = { stance = "Sheathed" } }, sprint = "Horizon",
	deflect = "Cinder",
	stances = { Sheathed = { speed = 0.7, time = 3, noblock = true, charge = 1.0, En = "SHEATHED", open = { light = "Flash", heavy = "Dawn", special = { stance = false } } } },
	moves = {
		L1 = L(0.5, 11, { nxt = { light = "L2", heavy = "H2", special = { stance = "Sheathed" } } }),
		L2 = L(0.44, 11, { nxt = { heavy = "Dawn", special = { stance = "Sheathed" } } }),
		H1 = H(0.78, 24, { top = { t = 0.7, d = 22 }, soft = { light = "L2" }, nxt = { light = "L2", heavy = "H2", special = { stance = "Sheathed" } } }),
		H2 = H(0.82, 27, { enter = "Sheathed" }),
		Flash = L(0.4, 13, { a = "draw", ud = true, lunge = 5, range = 10, En = "Flash Draw" }),
		Dawn = H(0.86, 32, { a = "draw", ub = true, lunge = 7, range = 11, En = "First Light" }),
		Afterglow = L(0.54, 12, { lunge = 6 }),
		Fall = H(0.66, 20, { lunge = 6 }),
		Cinder = L(0.28, 16, { a = "draw", ub = true, burn = 8, En = "Cinder" }),
		Horizon = H(0.5, 22, { a = "draw", lunge = 13 }),
		EmberRing = Z(0.58, 17, { burn = 5, En = "Ring of Embers" }),
		Geta = B(0.5, { a = "kick", push = 5, nxt = { light = "L2", special = { stance = "Sheathed" } }, En = "Geta Kick" }),
	},
	list = { { "Sheathed", "Sheathes the sword: no guard, but deadlier cuts" }, { "Dawn", "A heavy draw that cannot be blocked" }, { "Cinder", "A deflect that leaves burning embers" } },
	exec = "iai",
})
hero({
	id = "PaperCrane", faction = "Lantern", En = "PAPER CRANE", person = "Shiro Okiku", level = 3, female = true,
	role = "Trickster. A bladed umbrella: open it is a shield, closed it is a sword.", hp = 133, power = 1.072, st = 135, speed = 1.06, weapon = "umbrella",
	zone = "Pinion", bash = "Bloom", deflect = "Rib", full = "Open",
	open = { light = "L1", heavy = "H1", special = { stance = "Open" } }, dodge = { light = "Feather", heavy = "Pleat", special = "Bloom" }, sprint = "Glide",
	riposte = { light = "Feather", heavy = "Whirl" },
	stances = { Open = { full = true, drain = 14, time = 1.6, speed = 0.8, En = "OPEN CANOPY", open = { light = "Bloom", heavy = "Whirl", special = { stance = false } } } },
	moves = {
		L1 = L(0.5, 9, { a = "thrust", nxt = { light = "L2", heavy = "H2", special = "Bloom" } }),
		L2 = L(0.44, 9, { nxt = { light = "L3", heavy = "Whirl", special = "Bloom" } }),
		L3 = L(0.46, 10, { ud = true, a = "spin", nxt = { heavy = "Whirl" } }),
		H1 = H(0.78, 22, { top = { t = 0.7, d = 20 }, soft = { light = "L2", special = "Bloom" }, nxt = { light = "L2", heavy = "H2" } }),
		H2 = H(0.82, 24, { soft = { special = "Bloom" }, bleed = 6, nxt = { heavy = "Whirl" } }),
		Bloom = B(0.5, { a = "shieldbash", push = 4, sap = 10, nxt = { light = "L3", heavy = "Whirl" }, En = "Bloom" }),
		Whirl = H(0.92, 26, { ub = true, aoe = true, a = "spin", bleed = 8, range = 10, En = "Razor Whirl" }),
		Feather = L(0.54, 12, { a = "thrust", lunge = 6, bleed = 4 }),
		Glide = H(0.55, 20, { a = "slam", lunge = 12, dir = 1 }),
		Pinion = Z(0.58, 15, { bleed = 4, En = "Pinion" }),
		Pleat = H(0.62, 19, { a = "slam", lunge = 6, dir = 1, En = "Pleat" }),
		Rib = L(0.3, 12, { ub = true, bleed = 12, a = "thrust", En = "Hidden Rib" }),
	},
	list = { { "Open", "Opens the umbrella and blocks every side for a moment" }, { "Whirl", "A whirl of blades around her" }, { "Bloom", "Opens it in your face and ruins your guard" } },
	exec = "spin",
})
hero({
	id = "IronJailer", faction = "Lantern", En = "IRON JAILER", person = "Gendo Iwao", level = 2,
	role = "Grappler. A man-catcher pole that pins the enemy in place.", hp = 118, power = 0.822, st = 115, speed = 0.87, weapon = "mancatcher",
	zone = "RollCall", bash = "Yoke",
	open = { light = "L1", heavy = "H1", special = "Clamp" }, dodge = { light = "Shackle", heavy = "CellDoor", special = "Stomp" }, sprint = "Arrest",
	passiveArmor = true,
	moves = {
		L1 = L(0.54, 12, { a = "thrust", range = 11, nxt = { light = "L2", heavy = "H2", special = "Clamp" } }),
		L2 = L(0.54, 11, { nxt = { heavy = "Judgement", special = "Clamp" } }),
		H1 = H(0.92, 27, { top = { t = 1.02, d = 30 }, ha = 0.35, soft = { special = "Clamp" }, nxt = { light = "L2", heavy = "H2" } }),
		H2 = H(0.98, 32, { ha = 0.35, a = "slam", soft = { special = "Clamp" }, nxt = { heavy = "Judgement", special = "Stomp" } }),
		Clamp = { k = "grab", t = 0.75, d = 12, r = 0.95, range = 10, arc = 30, lunge = 5, a = "hook", ub = true, stun = 0.85, sap = 18, heal = 0.5, dir = 1, feint = true, nxt = { light = "L2", heavy = "Judgement" }, En = "Iron Clamp" },
		Judgement = H(0.95, 30, { ub = true, a = "slam", dir = 1, ha = 0.2, En = "Judgement" }),
		Stomp = B(0.66, { d = 6, aoe = true, range = 8, a = "kick", stun = 0.6, ha = 0.2, En = "Stomp" }),
		Arrest = B(0.55, { lunge = 11, down = true, a = "hook", ha = 0.1 }),
		RollCall = Z(0.7, 20, { ha = 0.3, range = 10.5, En = "Roll Call" }),
		Shackle = L(0.54, 12, { a = "thrust", range = 11, lunge = 4, En = "Shackle" }),
		CellDoor = H(0.74, 22, { ha = 0.3, lunge = 6, En = "Cell Door" }),
		Yoke = B(0.58, { a = "headbutt", push = 4, ha = 0.3, nxt = { light = "L2", heavy = "H2" }, En = "Yoke" }),
	},
	list = { { "Clamp", "Clamps you, heals himself and drains your stamina" }, { "Judgement", "After the clamp: one enormous blow" }, { "Stomp", "A stomp that shakes everyone around him" } },
	exec = "crush",
})
hero({
	id = "GaleReaper", faction = "Lantern", En = "GALE REAPER", person = "Hayate Suzu", level = 2, female = true,
	role = "All-rounder. A long nagamaki whose swings change direction.", hp = 140, power = 1.019, st = 125, speed = 1.02, weapon = "nagamaki",
	zone = "FullMoon", bash = "Shear", deflect = "Reap",
	open = { light = "L1", heavy = "H1", special = "Shear" }, dodge = { light = "Sidewind", heavy = "Crosswind", special = "Shear" }, sprint = "Squall",
	moves = {
		L1 = L(0.5, 11, { range = 10.5, nxt = { light = "L2", heavy = "H2", special = "Shear" } }),
		L2 = L(0.48, 11, { range = 10.5, nxt = { light = "L3", heavy = "Typhoon", special = "Shear" } }),
		L3 = L(0.5, 11, { range = 10.5, ud = true, nxt = { heavy = "Typhoon" } }),
		H1 = H(0.82, 25, { top = { t = 0.92, d = 28 }, range = 11, soft = { light = "Redirect", gb = "Shear", special = "Shear" }, nxt = { light = "L2", heavy = "H2" } }),
		H2 = H(0.86, 28, { range = 11, soft = { light = "Redirect", special = "Shear" }, nxt = { heavy = "Typhoon" } }),
		Redirect = L(0.4, 12, { range = 10.5, En = "Turning Wind" }),
		Shear = B(0.54, { a = "butt", nxt = { light = "L3", heavy = "Typhoon" }, En = "Shaft Shear" }),
		Typhoon = H(1.0, 33, { ub = true, range = 12, a = "spin", aoe = true, r = 0.85, En = "Typhoon" }),
		Sidewind = L(0.54, 13, { lunge = 5 }),
		Crosswind = H(0.66, 21, { lunge = 6, ud = true }),
		Squall = H(0.56, 23, { lunge = 12 }),
		FullMoon = Z(0.62, 18, { range = 11.5, En = "Full Moon" }),
		Reap = L(0.32, 15, { ub = true, bleed = 8, range = 10.5, a = "hook", En = "Reap" }),
	},
	list = { { "Redirect", "Turns a heavy into a light from another side" }, { "Shear", "A blow with the shaft that opens the guard" }, { "Typhoon", "Chain finisher: a storm that cannot be blocked" } },
	exec = "cleave",
})

---------------------------------------------------------------- COURT OF THE JADE SUMMIT
hero({
	id = "Wukong", faction = "Jade", En = "SUN WUKONG", person = "The Monkey King", level = 3, featured = true,
	role = "Acrobat. A magic staff that grows and shrinks, and the Cloud stance.", hp = 132, power = 1.101, st = 140, speed = 1.08, weapon = "ruyi",
	stack = { max = 5, En = "MISCHIEF" },
	zone = "RodWheel", bash = "Trip", full = "Cloud",
	open = { light = "L1", heavy = "H1", special = { stance = "Cloud" } }, dodge = { light = "Tumble", heavy = "PillarDrop", special = { stance = "Cloud" } }, sprint = "Somersault",
	deflect = "Tail", riposte = { light = "Tail", heavy = "Grow" },
	stances = { Cloud = { speed = 1.15, time = 2.4, regen = 14, noblock = true, evade = true, En = "CLOUD STANCE", open = { light = "Skip", heavy = "Grow", gb = "Trip", special = { stance = false } } } },
	moves = {
		L1 = L(0.5, 10, { gain = 1, range = 10.5, nxt = { light = "L2", heavy = "H2", special = { stance = "Cloud" } } }),
		L2 = L(0.42, 10, { gain = 1, range = 10.5, a = "butt", nxt = { light = "L3", heavy = "Grow", special = { stance = "Cloud" } } }),
		L3 = L(0.44, 10, { gain = 1, range = 10.5, a = "spin", nxt = { heavy = "Grow", special = { stance = "Cloud" } } }),
		H1 = H(0.78, 24, { top = { t = 0.7, d = 22 }, gain = 1, range = 11, soft = { light = "L2", gb = "Trip" }, nxt = { light = "L2", heavy = "H2", special = { stance = "Cloud" } } }),
		H2 = H(0.82, 25, { gain = 1, range = 11, a = "slam", enter = "Cloud" }),
		Skip = L(0.4, 11, { gain = 1, a = "thrust", range = 13, ud = true, En = "Reaching Rod" }),
		Grow = H(0.95, 27, { ub = true, a = "slam", range = 15, spend = true, per = 2, r = 0.8, big = true, En = "Pillar of the Sea" }),
		Trip = B(0.56, { a = "sweep", down = true, stun = 0.9, range = 10, En = "Sweeping Rod" }),
		Tail = L(0.32, 14, { gain = 2, a = "spin", ub = true, stun = 0.6 }),
		Tumble = L(0.54, 11, { gain = 1, lunge = 6, a = "spin" }),
		PillarDrop = H(0.7, 20, { a = "slam", lunge = 7, dir = 1 }),
		Somersault = H(0.55, 22, { a = "slam", lunge = 14, dir = 1, ud = true }),
		RodWheel = Z(0.56, 17, { gain = 1, range = 11, En = "Whirling Rod" }),
	},
	list = { { "Cloud", "Cloud stance: evades, recovers stamina, opens 3 moves" }, { "Grow", "The staff grows and falls; stronger with Mischief" }, { "Trip", "Sweeps your legs and drops you" } },
	exec = "pillar",
})
hero({
	id = "Nezha", faction = "Jade", En = "NEZHA", person = "The Lotus Marshal", level = 2,
	role = "Speedster. A flame spear and a heaven ring that always comes back.", hp = 125, power = 1.084, st = 130, speed = 1.1, weapon = "firespear",
	zone = "WindFire", bash = "Heel",
	open = { light = "L1", heavy = "H1", special = "Ring" }, dodge = { light = "Wheel", heavy = "Comet", special = "Ring" }, sprint = "Meteor",
	deflect = "Lotus",
	moves = {
		L1 = L(0.5, 9, { a = "thrust", range = 11, nxt = { light = "L2", heavy = "H2", special = "Ring" } }),
		L2 = L(0.44, 9, { a = "thrust", range = 11, nxt = { light = "L3", heavy = "Pinwheel", special = "Ring" } }),
		L3 = L(0.44, 10, { range = 11, burn = 6, nxt = { heavy = "Pinwheel" } }),
		H1 = H(0.8, 23, { top = { t = 0.72, d = 21 }, range = 11.5, soft = { light = "L2", special = "Ring" }, nxt = { light = "L2", heavy = "H2" } }),
		H2 = H(0.84, 25, { range = 11.5, burn = 6, nxt = { heavy = "Pinwheel" } }),
		Pinwheel = H(0.96, 28, { ub = true, aoe = true, a = "spin", burn = 8, range = 11, En = "Fire Pinwheel" }),
		Ring = { k = "shot", t = 0.62, d = 7, r = 0.6, range = 18, arc = 10, lunge = 0, a = "throw", ub = true, stun = 0.6, dir = 1, feint = true, nxt = { light = "L3", heavy = "H2" }, En = "Heaven Ring" },
		Wheel = L(0.54, 12, { a = "thrust", lunge = 8, En = "Flame Wheels" }),
		Lotus = L(0.3, 15, { ub = true, a = "spin", burn = 10 }),
		Meteor = H(0.5, 22, { a = "thrust", lunge = 14, burn = 6, dir = 1 }),
		WindFire = Z(0.58, 15, { burn = 5, range = 11, En = "Wind and Fire" }),
		Comet = H(0.62, 19, { a = "thrust", lunge = 8, burn = 4, En = "Comet" }),
		Heel = B(0.5, { a = "kick", push = 5, nxt = { light = "L2", special = "Ring" }, En = "Lotus Heel" }),
	},
	list = { { "Ring", "Throws the heaven ring and stops you from range" }, { "Pinwheel", "A wheel of fire that cannot be blocked" }, { "Wheel", "A dodge on flaming wheels with a thrust" } },
	exec = "ignite",
})
hero({
	id = "IronFan", faction = "Jade", En = "PRINCESS IRON FAN", person = "Tie Shan", level = 3, female = true,
	role = "Control. Two iron fans and gales that push you to the edge.", hp = 137, power = 1.17, st = 135, speed = 1.04, weapon = "fans",
	zone = "Autumn", bash = "Slap",
	open = { light = "L1", heavy = "H1", special = "Gale" }, dodge = { light = "Petal", heavy = "Downdraft", special = "Gale" }, sprint = "Zephyr",
	deflect = "Return", riposte = { light = "Petal", heavy = "Monsoon" },
	moves = {
		L1 = L(0.5, 9, { nxt = { light = "L2", heavy = "H2", special = "Gale" } }),
		L2 = L(0.42, 9, { nxt = { light = "L3", heavy = "Monsoon", special = "Gale" } }),
		L3 = L(0.42, 9, { bleed = 5, a = "cross", nxt = { light = "L2", heavy = "H2", special = "Gale" } }),
		H1 = H(0.76, 21, { top = { t = 0.86, d = 24 }, soft = { light = "L2", special = "Gale" }, nxt = { light = "L2", heavy = "H2", special = "Gale" } }),
		H2 = H(0.8, 24, { a = "cross", bleed = 5, soft = { light = "L3", special = "Gale" }, nxt = { light = "L3", heavy = "Monsoon" } }),
		Gale = B(0.62, { range = 13, arc = 30, push = 10, lunge = 0, a = "palm", stun = 0.5, sap = 8, feint = true, nxt = { light = "L3" }, En = "Banana-Leaf Gale" }),
		Monsoon = H(0.98, 27, { ub = true, aoe = true, a = "spin", push = 6, range = 11, soft = { light = "L3" }, nxt = { light = "L2", heavy = "H2" }, En = "Monsoon" }),
		Petal = L(0.54, 11, { lunge = 6, a = "cross" }),
		Return = L(0.3, 13, { ub = true, push = 9, a = "palm", stun = 0.7, En = "Returning Wind" }),
		Zephyr = H(0.52, 20, { lunge = 12, a = "cross", dir = 1 }),
		Autumn = Z(0.56, 15, { push = 4, En = "Autumn Leaves" }),
		Downdraft = H(0.62, 19, { a = "slam", lunge = 6, dir = 1, push = 4, En = "Downdraft" }),
		Slap = B(0.5, { a = "palm", push = 5, sap = 8, nxt = { light = "L3", special = "Gale" }, En = "Fan Slap" }),
	},
	list = { { "Gale", "A gale from range that pushes you to a wall or an edge" }, { "Return", "Returns the blow and sends the attacker flying" }, { "Monsoon", "A spin that throws everyone back" } },
	exec = "dual",
})
hero({
	id = "BullKing", faction = "Jade", En = "BULL DEMON KING", person = "Niu Mowang", level = 1,
	role = "Giant. A war trident, and horns that go through any guard.", hp = 138, power = 0.822, st = 115, speed = 0.86, weapon = "trident",
	zone = "Trample", bash = "Gore",
	open = { light = "L1", heavy = "H1", special = "Gore" }, dodge = { light = "Toss", heavy = "Plough", special = "Gore" }, sprint = "Stampede",
	riposte = { light = "Gore", heavy = "Quake" },
	moves = {
		L1 = L(0.54, 12, { a = "thrust", range = 11, nxt = { light = "L2", heavy = "H2", special = "Gore" } }),
		L2 = L(0.54, 12, { range = 11, nxt = { heavy = "Quake", special = "Gore" } }),
		H1 = H(0.94, 29, { top = { t = 1.04, d = 32 }, ha = 0.35, range = 11.5, soft = { special = "Gore" }, nxt = { light = "L2", heavy = "H2", special = "Gore" } }),
		H2 = H(1.0, 33, { ha = 0.3, range = 11.5, nxt = { heavy = "Quake" } }),
		Quake = H(1.12, 36, { ub = true, ha = 0.25, a = "slam", aoe = true, range = 12, down = true, r = 1.0, dir = 1, En = "Mountain Quake" }),
		Gore = B(0.6, { d = 6, lunge = 7, push = 6, ha = 0.4, a = "headbutt", nxt = { light = "L2", heavy = "H2" }, En = "Gore" }),
		Stampede = B(0.52, { d = 14, lunge = 14, down = true, ha = 0.1, a = "headbutt", En = "Stampede" }),
		Trample = Z(0.74, 22, { ha = 0.25, a = "sweep", range = 11, En = "Trample" }),
		Toss = L(0.54, 12, { a = "thrust", range = 11, En = "Horn Toss" }),
		Plough = H(0.76, 23, { ha = 0.3, lunge = 6, range = 11, En = "Plough" }),
	},
	list = { { "Gore", "A horn charge with hyper armour" }, { "Quake", "A quake that floors everyone around him" }, { "Stampede", "From a sprint: a charge that breaks any stance" } },
	exec = "crush",
})

---------------------------------------------------------------- THE FREE TIDE
hero({
	id = "Saltcrow", faction = "Tide", En = "CAPTAIN SALTCROW", person = "Nerissa Vox", level = 2, female = true, featured = true,
	role = "Pirate captain. A cutlass, with a flintlock hidden inside the combo.", hp = 133, power = 0.951, st = 130, speed = 1.04, weapon = "cutlasspistol",
	stack = { max = 2, En = "POWDER", start = 2, regen = 9 },
	zone = "Whirlpool", bash = "Heel", deflect = "Muzzle",
	open = { light = "L1", heavy = "H1", special = "Shot" }, dodge = { light = "Swagger", heavy = "Riptide", special = "Hip" }, sprint = "Boarding",
	riposte = { light = "Hip", heavy = "Broadside" },
	moves = {
		L1 = L(0.5, 10, { nxt = { light = "L2", heavy = "H2", special = "Shot" } }),
		L2 = L(0.44, 10, { nxt = { light = "L3", heavy = "BlackSpot", special = "Hip" } }),
		L3 = L(0.46, 10, { a = "butt", stun = 0.5, nxt = { heavy = "BlackSpot", special = "Hip" } }),
		H1 = H(0.8, 24, { top = { t = 0.9, d = 27 }, soft = { special = "Hip", gb = "Heel" }, nxt = { light = "L2", heavy = "H2", special = "Hip" } }),
		H2 = H(0.84, 26, { soft = { special = "Hip", gb = "Heel" }, nxt = { heavy = "BlackSpot", special = "Broadside", light = "L3" } }),
		Shot = { k = "shot", t = 0.8, d = 20, r = 0.7, range = 32, arc = 6, lunge = 0, a = "shoot", ub = true, dir = 1, feint = true, use = 1, nxt = { light = "L2" }, En = "Aimed Shot" },
		Hip = { k = "shot", t = 0.5, d = 14, r = 0.6, range = 14, arc = 12, lunge = 0, a = "shoot", ub = true, dir = 1, use = 1, nxt = { light = "L3", heavy = "H2" }, En = "Hip Shot" },
		Broadside = { k = "shot", t = 0.9, d = 30, r = 0.95, range = 10, arc = 25, lunge = 2, a = "shoot", ub = true, dir = 1, feint = true, use = 2, push = 8, down = true, En = "Broadside" },
		Heel = B(0.5, { a = "kick", push = 6, nxt = { light = "L3", special = "Hip" }, En = "Boot Heel" }),
		Swagger = L(0.54, 12, { lunge = 5 }),
		Boarding = H(0.52, 22, { lunge = 12, a = "slam", dir = 1 }),
		BlackSpot = H(0.96, 29, { ub = true, a = "slam", nxt = { special = "Hip" }, En = "Black Spot" }),
		Whirlpool = Z(0.58, 16, { En = "Whirlpool" }),
		Riptide = H(0.64, 20, { lunge = 6, En = "Riptide" }),
		Muzzle = { k = "shot", t = 0.28, d = 18, r = 0.6, range = 13, arc = 25, lunge = 0, a = "shoot", ub = true, dir = 1, push = 6, En = "Point Blank" },
	},
	list = { { "Shot", "An aimed shot from range; costs powder" }, { "Hip", "Turns a heavy into a surprise shot" }, { "Broadside", "Both barrels at once: floors the enemy" } },
	exec = "pistol",
})
hero({
	id = "SamoomFaris", faction = "Tide", En = "FARIS OF THE SAMOOM", person = "Rakan ibn Dhar", level = 2, featured = true,
	role = "Desert knight. A curved saif, a daraqa shield and sand in your eyes.", hp = 130, power = 1.121, st = 130, speed = 1.03, weapon = "saifshield",
	zone = "DustDevil", bash = "Daraqa",
	open = { light = "L1", heavy = "H1", special = "Sand" }, dodge = { light = "Karr", heavy = "Hilal", special = "Daraqa" }, sprint = "Ghara",
	deflect = "Farr", riposte = { light = "Daraqa", heavy = "Qasim" },
	moves = {
		L1 = L(0.5, 10, { nxt = { light = "L2", heavy = "H2", special = "Daraqa" } }),
		L2 = L(0.46, 10, { nxt = { light = "L3", heavy = "Qasim", special = "Daraqa" } }),
		L3 = L(0.46, 11, { bleed = 5, nxt = { heavy = "Qasim", special = "Daraqa" } }),
		H1 = H(0.8, 25, { top = { t = 0.9, d = 28 }, soft = { special = "Sand", light = "L2" }, nxt = { light = "L2", heavy = "H2", special = "Daraqa" } }),
		H2 = H(0.84, 27, { sup = true, soft = { special = "Sand" }, nxt = { heavy = "Qasim" } }),
		Qasim = H(0.96, 32, { ub = true, a = "slam", En = "Qasim - The Divider" }),
		Sand = B(0.5, { a = "palm", range = 10, stun = 0.5, sap = 16, slow = 1.6, lunge = 1, nxt = { light = "L2", heavy = "H2" }, En = "Handful of Samoom" }),
		Daraqa = B(0.54, { a = "shieldbash", push = 4, nxt = { light = "L3", heavy = "Qasim" }, En = "Daraqa Bash" }),
		Karr = L(0.54, 12, { lunge = 6 }),
		Farr = L(0.3, 15, { ub = true, bleed = 9, En = "Karr wa Farr" }),
		Ghara = H(0.5, 23, { lunge = 13, bleed = 6 }),
		DustDevil = Z(0.6, 17, { sap = 8, En = "Dust Devil" }),
		Hilal = H(0.64, 21, { lunge = 6, bleed = 4, En = "Hilal" }),
	},
	list = { { "Sand", "A handful of sand that blinds, slows and drains stamina" }, { "Qasim", "The dividing blow: cannot be blocked" }, { "Farr", "Strike and slip away: a deflect that causes bleeding" } },
	exec = "cleave",
})
hero({
	id = "NightJasmine", faction = "Tide", En = "NIGHT JASMINE", person = "Zahra al-Layl", level = 3, female = true,
	role = "Assassin. Two poisoned khanjars and steps made of shadow.", hp = 119, power = 1.213, st = 140, speed = 1.13, weapon = "khanjars",
	zone = "ThornRing", bash = "Elbow", full = "Shade",
	open = { light = "L1", heavy = "H1", special = { stance = "Shade" } }, dodge = { light = "Thorn", heavy = "Moonless", special = { stance = "Shade" } }, sprint = "Whisper",
	deflect = "Venom",
	stances = { Shade = { speed = 1.25, time = 1.4, evade = true, noblock = true, drain = 12, En = "SHADE", open = { light = "Thorn", heavy = "Scent", special = { stance = false } } } },
	moves = {
		L1 = L(0.5, 8, { range = 8, nxt = { light = "L2", heavy = "H2", special = { stance = "Shade" } } }),
		L2 = L(0.4, 8, { range = 8, nxt = { light = "L3", heavy = "BlackPetal", special = { stance = "Shade" } } }),
		L3 = L(0.4, 8, { range = 8, bleed = 6, a = "cross", nxt = { heavy = "BlackPetal" } }),
		H1 = H(0.74, 20, { top = { t = 0.66, d = 18 }, range = 8.5, bleed = 5, soft = { light = "L2", gb = "Scent" }, nxt = { light = "L2", heavy = "H2" } }),
		H2 = H(0.78, 22, { range = 8.5, bleed = 7, a = "cross", nxt = { heavy = "BlackPetal", special = { stance = "Shade" } } }),
		Thorn = L(0.54, 10, { ud = true, a = "thrust", bleed = 6, lunge = 6, En = "Thorn" }),
		Moonless = H(0.6, 17, { bleed = 9, lunge = 7 }),
		Scent = { k = "grab", t = 0.6, d = 14, r = 0.8, range = 7.5, arc = 35, lunge = 6, a = "cross", ub = true, bleed = 14, stun = 0.8, dir = 1, feint = true, En = "Jasmine Scent" },
		Venom = L(0.28, 10, { ub = true, bleed = 18, a = "cross", En = "Venom" }),
		Whisper = H(0.5, 18, { lunge = 13, bleed = 10, a = "cross", dir = 1 }),
		BlackPetal = H(0.9, 19, { ub = true, a = "cross", bleed = 12, range = 9, En = "Black Petal" }),
		ThornRing = Z(0.54, 13, { bleed = 6, range = 9, En = "Ring of Thorns" }),
		Elbow = B(0.5, { a = "palm", push = 3, sap = 10, nxt = { light = "L2", special = { stance = "Shade" } }, En = "Elbow" }),
	},
	list = { { "Shade", "Melts into the shade: speed and evasion for a moment" }, { "Scent", "A poisoned grab that cannot be blocked" }, { "Venom", "A deflect with the worst bleeding in the game" } },
	exec = "dual",
})
hero({
	id = "Anchorman", faction = "Tide", En = "OLD ANCHOR", person = "Tobias Grell", level = 1,
	role = "Sea brute. A ship's anchor on a chain.", hp = 129, power = 0.932, st = 115, speed = 0.87, weapon = "anchor",
	zone = "Swell", bash = "Belly",
	open = { light = "L1", heavy = "H1", special = "Heave" }, dodge = { light = "Barnacle", heavy = "Keel" }, sprint = "Shipwreck",
	moves = {
		L1 = L(0.54, 10, { nxt = { light = "L2", heavy = "H2", special = "Heave" } }),
		L2 = L(0.54, 10, { a = "butt", stun = 0.5, nxt = { heavy = "Maelstrom", special = "Heave" } }),
		H1 = H(0.94, 25, { top = { t = 1.04, d = 28 }, ha = 0.35, soft = { special = "Belly" }, nxt = { light = "L2", heavy = "H2", special = "Belly" } }),
		H2 = H(1.0, 30, { ha = 0.3, a = "slam", nxt = { heavy = "Maelstrom", special = "Belly" } }),
		Maelstrom = H(1.1, 27, { ub = true, aoe = true, ha = 0.2, a = "spin", range = 13, push = 6, r = 0.95, En = "Maelstrom" }),
		Heave = { k = "shot", t = 1.0, d = 11, r = 0.9, range = 17, arc = 13, lunge = 0, a = "throw", ub = true, ha = 0.5, down = true, dir = 1, feint = true, nxt = { light = "L2" }, En = "Heave Anchor" },
		Belly = B(0.58, { ha = 0.4, push = 7, a = "bash", nxt = { light = "L2", heavy = "H2" }, En = "Barrel Belly" }),
		Keel = H(0.78, 24, { ha = 0.4, a = "slam", dir = 1 }),
		Shipwreck = H(0.62, 21, { ha = 0.1, lunge = 11, down = true, a = "slam", dir = 1 }),
		Swell = Z(0.76, 19, { ha = 0.25, range = 11.5, En = "Swell" }),
		Barnacle = L(0.56, 11, { a = "butt", lunge = 5, En = "Barnacle" }),
	},
	list = { { "Heave", "Throws the anchor on its chain and floors you" }, { "Maelstrom", "The anchor whirls around him" }, { "Belly", "A belly charge with hyper armour" } },
	exec = "hammer",
})

-- a light blow followed at once by a heavy one: every hero ends that chain with a burning blade no guard
-- can stop. It is the second heavy of the hero, a little weaker and never quicker than an eye can follow.
local FIRE = {
	Bellwarden = "Burning Toll", Candlebearer = "Votive Flame", Portcullis = "Siege Fire", Quillon = "Forge Cut",
	Floebreaker = "Red Ice", Sealhunter = "Hot Blood", Runewife = "Ember Rune", Harpooner = "Whale Oil Fire",
	EmberLantern = "Falling Ember", PaperCrane = "Burning Fold", IronJailer = "Branding Iron", GaleReaper = "Fire Wind",
	Wukong = "Furnace Swing", Nezha = "Samadhi Flame", IronFan = "Flaming Mountain", BullKing = "Red Horn",
	Saltcrow = "Powder Burn", SamoomFaris = "Samoom Fire", NightJasmine = "Burnt Petal", Anchorman = "Hot Tar",
}
for _, h in list do
	local first = h.moves[h.open.light]
	local m = table.clone(h.moves[first.nxt.heavy])
	m.En, m.ub, m.need, m.spend, m.enter = FIRE[h.id], true, nil, nil, nil
	m.t, m.d, m.top = math.max(0.9, m.t + 0.04), m.d * 0.86, nil
	h.moves.Fire = m
	first.nxt = table.clone(first.nxt)
	first.nxt.heavy = "Fire"
end

local function scaled(h, d)
	return math.floor(d * (h.power or 1) * 10 + 0.5) / 10
end
Heroes.List = list
Heroes.ById = {}
for i, h in list do
	h.index = i
	h.moveIds = {}
	for name, m in h.moves do
		h.moveIds[#h.moveIds + 1] = name
		m.id = name
		m.d = scaled(h, m.d)
		if m.top then m.top = { t = m.top.t, d = scaled(h, m.top.d) } end
		m.tier = m.k == "light" and 1 or (m.zone or m.nxt) and 2 or 3
	end
	-- a blow out of a dodge, a run or a parry shakes like the first one of a chain
	for _, set in { h.dodge, h.riposte or {}, { h.sprint } } do
		for _, name in set do
			local m = type(name) == "string" and h.moves[name]
			if m and m.tier == 3 then m.tier = 2 end
		end
	end
	table.sort(h.moveIds)
	for n, name in h.moveIds do h.moves[name].index = n end
	-- whoever has no stance of their own for it holds the plain full guard: every side is covered while the
	-- stamina runs out, and a guardbreak or an unblockable blow still gets through
	h.stances = h.stances or {}
	if not h.full then
		h.full = "Full"
		h.stances.Full = { full = true, plain = true, drain = 13, speed = 0.4, En = "FULL GUARD", open = {} }
	end
	h.stanceIds = {}
	for name, s in h.stances do
		h.stanceIds[#h.stanceIds + 1] = name
		s.id = name
	end
	table.sort(h.stanceIds)
	for n, name in h.stanceIds do h.stances[name].index = n end
	Heroes.ById[h.id] = h
end

function Heroes.ofFaction(id)
	local out = {}
	for _, h in list do
		if h.faction == id then out[#out + 1] = h end
	end
	return out
end

-- Returns a list of problems in the data: every chain, stance and list entry must exist.
function Heroes.validate()
	local bad = {}
	for _, h in list do
		local function check(ref, where)
			if type(ref) == "table" then
				if ref.stance and not (h.stances and h.stances[ref.stance]) then bad[#bad + 1] = h.id .. ": stance " .. tostring(ref.stance) .. " in " .. where end
			elseif not h.moves[ref] then
				bad[#bad + 1] = h.id .. ": move " .. tostring(ref) .. " in " .. where
			end
		end
		for k, v in h.open do check(v, "open." .. k) end
		for k, v in h.dodge or {} do check(v, "dodge." .. k) end
		for k, v in h.riposte or {} do check(v, "riposte." .. k) end
		if h.sprint then check(h.sprint, "sprint") end
		if h.deflect and h.deflect ~= "grab" then check(h.deflect, "deflect") end
		check(h.zone, "zone")
		check(h.bash, "bash")
		check({ stance = h.full }, "full")
		-- nothing may come quicker than an eye can follow
		local free = { [h.deflect or ""] = true }
		for _, v in h.riposte or {} do if type(v) == "string" then free[v] = true end end
		local function least(ref, low, where)
			local m = type(ref) == "string" and h.moves[ref]
			if m and (m.t < low or m.top and m.top.t < low) then bad[#bad + 1] = h.id .. ": " .. ref .. " is too quick " .. where end
		end
		least(h.open.light, 0.5, "from standing")
		least(h.open.heavy, 0.6, "from standing")
		least(h.sprint, 0.5, "out of a run")
		for _, ref in h.dodge or {} do least(ref, 0.5, "out of a dodge") end
		least(h.dodge.light, 0.533, "out of a dodge")
		for name, m in h.moves do
			if not free[name] then least(name, m.k == "bash" and 0.5 or 0.4, "in a chain") end
		end
		if not (h.dodge and h.dodge.light and h.dodge.heavy) then bad[#bad + 1] = h.id .. ": no light or heavy out of a dodge" end
		for name, m in h.moves do
			for k, v in m.nxt or {} do check(v, name .. ".nxt." .. k) end
			for k, v in m.soft or {} do check(v, name .. ".soft." .. k) end
			if m.enter then check({ stance = m.enter }, name .. ".enter") end
		end
		for name, s in h.stances or {} do
			for k, v in s.open do check(v, name .. ".open." .. k) end
		end
		for _, e in h.list do
			if not h.moves[e[1]] and not (h.stances and h.stances[e[1]]) then bad[#bad + 1] = h.id .. ": list " .. e[1] end
		end
	end
	return bad
end

return Heroes
