-- OATHSTEEL: turns a hero id into a full armoured body on its own skeleton. No Roblox avatar parts.
-- Bones are tiny invisible parts welded to an anchored Root; the Animator only writes weld C0s.
-- Limb bones start at the joint and run down -Y; -Z is the front of the body.
local Client = script.Parent
local Forge = require(Client.MeshForge)
local Weapons = require(Client.WeaponBuilder)
local Heroes = require(Client.Parent.Shared.Heroes)

local V3, CF, A, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local FWD = A(rad(-90), 0, 0) -- loft axis +Y points forward
local M = Enum.Material

local Builder = {}
Builder.Bones = {
	"Hips", "Chest", "Head", "UArmR", "UArmL", "LArmR", "LArmL", "HandR", "HandL", "ThighR", "ThighL", "ShinR", "ShinL",
	"FootR", "FootL", "WeapR", "WeapL", "Cape1", "Cape2", "Cape3",
}
Builder.Dim = { Hip = 3.12, Waist = 0.4, Neck = 1.5, Shoulder = V3(0.84, 1.24, 0), UArm = 1.15, LArm = 1.05, HipX = 0.36, Thigh = 1.5, Shin = 1.42, Ankle = 0.26 }

---------------------------------------------------------------- looks
local function P(cloth, cloth2, metal, trim, leather) return { cloth = cloth, cloth2 = cloth2, metal = metal, trim = trim, leather = leather } end
local STEEL, DARK, BLACK, BRASS, GOLD, BROWN = { 176, 178, 184 }, { 98, 100, 108 }, { 52, 52, 58 }, { 178, 138, 72 }, { 226, 176, 74 }, { 84, 58, 40 }
local SKIN = { pale = { 226, 190, 166 }, fair = { 210, 166, 136 }, tan = { 182, 134, 98 }, olive = { 164, 118, 84 }, brown = { 122, 82, 58 } }

local Looks = {
	Bellwarden = { torso = "plate", pauld = "round", arms = "plate", legs = "plate", skirt = "surcoat", cape = "half", helm = "bell", bulk = 1.12, scale = 1.05,
		skins = { P({ 58, 58, 64 }, { 150, 116, 58 }, DARK, BRASS, BROWN), P({ 120, 30, 28 }, { 220, 200, 160 }, STEEL, GOLD, BROWN), P({ 226, 220, 204 }, { 60, 90, 120 }, BLACK, GOLD, { 40, 36, 34 }) } },
	Candlebearer = { torso = "robe", pauld = "lames", arms = "plate", legs = "robe", skirt = "robe", cape = "none", helm = "candles", female = true, bulk = 0.94, scale = 0.97, skin = SKIN.pale,
		skins = { P({ 226, 218, 200 }, { 128, 30, 34 }, STEEL, BRASS, BROWN), P({ 44, 40, 48 }, { 196, 150, 70 }, BLACK, GOLD, { 50, 36, 30 }), P({ 72, 92, 128 }, { 232, 226, 210 }, STEEL, GOLD, BROWN) } },
	Portcullis = { torso = "plate", pauld = "square", arms = "plate", legs = "plate", skirt = "tassets", cape = "none", helm = "grille", bulk = 1.18, scale = 1.06,
		skins = { P({ 70, 74, 60 }, { 40, 40, 44 }, { 120, 116, 110 }, { 92, 72, 52 }, BROWN), P({ 34, 60, 104 }, { 210, 210, 214 }, STEEL, GOLD, BROWN), P({ 110, 36, 30 }, { 30, 30, 32 }, BLACK, BRASS, { 40, 32, 28 }) } },
	Quillon = { torso = "gambeson", pauld = "round", arms = "plate", legs = "plate", skirt = "tassets", cape = "half", helm = "plume", bulk = 1, scale = 1,
		skins = { P({ 36, 82, 88 }, { 224, 214, 190 }, STEEL, BRASS, BROWN), P({ 148, 40, 40 }, { 40, 38, 42 }, STEEL, GOLD, BROWN), P({ 48, 44, 60 }, { 176, 150, 210 }, DARK, STEEL, { 40, 34, 40 }) } },

	Floebreaker = { torso = "lamellar", pauld = "fur", arms = "bracer", legs = "fur", skirt = "fur", cape = "fur", helm = "tusk", female = true, bulk = 1.1, scale = 1.05, skin = SKIN.pale, hair = { 214, 200, 168 },
		skins = { P({ 70, 96, 118 }, { 176, 200, 214 }, { 134, 150, 162 }, { 190, 196, 198 }, { 92, 74, 60 }), P({ 104, 44, 40 }, { 60, 50, 46 }, DARK, BRASS, BROWN), P({ 40, 48, 62 }, { 120, 200, 220 }, BLACK, { 170, 220, 232 }, { 52, 50, 56 }) } },
	Sealhunter = { torso = "coat", pauld = "fur", arms = "wrap", legs = "wrap", skirt = "none", cape = "none", helm = "goggles", bulk = 0.98, scale = 0.98, skin = SKIN.tan,
		skins = { P({ 128, 104, 82 }, { 82, 106, 118 }, DARK, { 206, 198, 180 }, { 84, 66, 52 }), P({ 60, 66, 74 }, { 150, 46, 40 }, STEEL, { 210, 206, 196 }, { 50, 44, 42 }), P({ 214, 214, 210 }, { 70, 110, 140 }, STEEL, { 150, 170, 180 }, { 110, 96, 84 }) } },
	Runewife = { torso = "robe", pauld = "fur", arms = "wrap", legs = "robe", skirt = "robe", cape = "tatter", helm = "antlers", female = true, bulk = 0.95, scale = 1, skin = SKIN.pale, hair = { 150, 72, 44 }, glow = { 110, 220, 230 },
		skins = { P({ 54, 74, 70 }, { 146, 126, 92 }, DARK, { 190, 180, 156 }, { 78, 60, 46 }), P({ 40, 36, 52 }, { 116, 80, 150 }, BLACK, { 200, 196, 210 }, { 46, 38, 44 }), P({ 206, 204, 196 }, { 96, 40, 36 }, STEEL, BRASS, BROWN) } },
	Harpooner = { torso = "coat", pauld = "none", arms = "bracer", legs = "boots", skirt = "none", cape = "none", helm = "whale", bulk = 1.08, scale = 1.04, skin = SKIN.fair, hair = { 196, 150, 90 },
		skins = { P({ 176, 142, 64 }, { 50, 60, 70 }, DARK, { 216, 206, 184 }, { 70, 54, 44 }), P({ 44, 62, 82 }, { 200, 196, 184 }, STEEL, { 216, 206, 184 }, { 48, 44, 44 }), P({ 94, 38, 34 }, { 40, 40, 42 }, BLACK, { 196, 186, 164 }, { 52, 40, 34 }) } },

	EmberLantern = { torso = "robe", pauld = "square1", arms = "sleeve", legs = "hakama", skirt = "none", cape = "none", helm = "kasa", bulk = 0.98, scale = 1, skin = SKIN.fair, hair = { 28, 24, 26 }, glow = { 255, 140, 50 },
		skins = { P({ 132, 32, 30 }, { 34, 30, 34 }, BLACK, BRASS, { 60, 42, 34 }), P({ 32, 44, 70 }, { 214, 206, 190 }, DARK, STEEL, { 48, 40, 38 }), P({ 220, 214, 200 }, { 150, 40, 36 }, STEEL, GOLD, BROWN) } },
	PaperCrane = { torso = "robe", pauld = "none", arms = "sleeve", legs = "robe", skirt = "robe", cape = "none", helm = "crane", female = true, bulk = 0.9, scale = 0.96, skin = SKIN.pale, hair = { 24, 22, 28 },
		skins = { P({ 232, 228, 220 }, { 190, 44, 44 }, STEEL, { 206, 60, 52 }, { 70, 50, 46 }), P({ 44, 40, 66 }, { 220, 180, 200 }, DARK, GOLD, { 48, 38, 44 }), P({ 60, 110, 104 }, { 236, 224, 190 }, STEEL, GOLD, BROWN) } },
	IronJailer = { torso = "lamellar", pauld = "square", arms = "bracer", legs = "plate", skirt = "tassets", cape = "none", helm = "cage", bulk = 1.26, scale = 1.09, skin = SKIN.tan,
		skins = { P({ 58, 62, 58 }, { 120, 96, 50 }, { 88, 84, 82 }, { 120, 60, 40 }, { 66, 48, 38 }), P({ 90, 30, 34 }, { 30, 28, 30 }, BLACK, BRASS, { 40, 30, 28 }), P({ 40, 58, 84 }, { 200, 196, 180 }, STEEL, GOLD, BROWN) } },
	GaleReaper = { torso = "lamellar", pauld = "square1", arms = "plate", legs = "hakama", skirt = "tassets", cape = "half", helm = "gale", female = true, bulk = 0.98, scale = 1.01, skin = SKIN.fair, hair = { 30, 26, 30 },
		skins = { P({ 40, 92, 96 }, { 224, 222, 210 }, { 74, 82, 92 }, GOLD, { 58, 46, 40 }), P({ 150, 38, 36 }, { 32, 30, 34 }, BLACK, GOLD, BROWN), P({ 96, 78, 136 }, { 230, 226, 236 }, DARK, STEEL, { 50, 42, 52 }) } },

	Wukong = { torso = "mailgold", pauld = "beast", arms = "bracer", legs = "wrap", skirt = "tiger", cape = "scarf", helm = "monkey", bulk = 0.98, scale = 0.98, skin = { 214, 160, 118 }, hair = { 150, 92, 44 },
		skins = { P({ 178, 40, 34 }, { 214, 140, 50 }, { 206, 160, 76 }, GOLD, { 92, 54, 36 }), P({ 224, 176, 70 }, { 150, 30, 30 }, { 236, 236, 230 }, GOLD, { 110, 70, 40 }), P({ 36, 40, 52 }, { 96, 196, 180 }, { 74, 80, 92 }, { 120, 220, 200 }, { 44, 40, 44 }) },
		skinNames = { { "Great Sage", "الحكيم العظيم" }, { "Heaven's Equal", "ندّ السماء" }, { "Stone Born", "مولود الحجر" } } },
	Nezha = { torso = "lamellar", pauld = "leaf", arms = "bracer", legs = "wrap", skirt = "petal", cape = "scarf", helm = "buns", bulk = 0.94, scale = 0.98, skin = SKIN.fair, hair = { 26, 22, 26 }, glow = { 255, 120, 40 },
		skins = { P({ 204, 48, 44 }, { 236, 150, 160 }, { 214, 170, 92 }, GOLD, { 110, 60, 44 }), P({ 46, 120, 120 }, { 240, 210, 130 }, STEEL, GOLD, BROWN), P({ 236, 230, 222 }, { 236, 110, 60 }, { 214, 170, 92 }, GOLD, { 120, 80, 56 }) } },
	IronFan = { torso = "robe", pauld = "leaf", arms = "sleeve", legs = "robe", skirt = "robe", cape = "scarf", helm = "phoenix", female = true, bulk = 0.92, scale = 0.99, skin = SKIN.fair, hair = { 22, 20, 24 },
		skins = { P({ 38, 128, 92 }, { 236, 226, 196 }, { 206, 160, 76 }, GOLD, { 90, 60, 44 }), P({ 150, 36, 74 }, { 240, 200, 120 }, STEEL, GOLD, BROWN), P({ 60, 66, 120 }, { 196, 210, 236 }, STEEL, { 210, 214, 226 }, { 60, 50, 60 }) } },
	BullKing = { torso = "mailgold", pauld = "beast", arms = "bracer", legs = "plate", skirt = "tassets", cape = "fur", helm = "bull", bulk = 1.34, scale = 1.14, skin = { 104, 74, 60 }, hair = { 44, 32, 28 },
		skins = { P({ 74, 36, 32 }, { 180, 130, 60 }, { 120, 92, 56 }, GOLD, { 66, 44, 34 }), P({ 36, 40, 46 }, { 150, 30, 30 }, BLACK, { 190, 60, 40 }, { 40, 30, 28 }), P({ 214, 206, 190 }, { 40, 90, 80 }, STEEL, GOLD, BROWN) } },

	Saltcrow = { torso = "coat", pauld = "none", arms = "sleeve1", legs = "boots", skirt = "coat", cape = "none", helm = "tricorn", female = true, bulk = 0.93, scale = 0.98, skin = SKIN.tan, hair = { 96, 44, 30 },
		skins = { P({ 30, 50, 66 }, { 230, 222, 204 }, STEEL, BRASS, { 86, 52, 34 }), P({ 146, 32, 34 }, { 236, 226, 206 }, STEEL, GOLD, { 48, 34, 28 }), P({ 32, 30, 34 }, { 116, 156, 150 }, DARK, STEEL, { 60, 44, 38 }) },
		skinNames = { { "Storm Captain", "قبطانة العاصفة" }, { "Red Admiral", "الأدميرال الأحمر" }, { "Drowned Flag", "الراية الغارقة" } } },
	SamoomFaris = { torso = "mail", pauld = "lames", arms = "bracer", legs = "boots", skirt = "surcoat", cape = "full", helm = "faris", bulk = 1, scale = 1.01, skin = SKIN.olive, hair = { 26, 20, 18 },
		skins = { P({ 214, 196, 160 }, { 122, 34, 32 }, { 150, 148, 142 }, GOLD, { 96, 62, 40 }), P({ 30, 34, 42 }, { 206, 160, 76 }, BLACK, GOLD, { 50, 38, 32 }), P({ 236, 232, 222 }, { 28, 92, 72 }, STEEL, GOLD, BROWN) },
		skinNames = { { "Sands", "الرمال" }, { "Midnight Rider", "خيّال الليل" }, { "Green Banner", "الراية الخضراء" } } },
	NightJasmine = { torso = "wrapvest", pauld = "none", arms = "wrap", legs = "sirwal", skirt = "sash", cape = "scarf", helm = "veil", female = true, bulk = 0.9, scale = 0.95, skin = SKIN.olive, hair = { 24, 18, 20 }, glow = { 140, 240, 150 },
		skins = { P({ 40, 36, 54 }, { 120, 84, 150 }, DARK, { 206, 206, 214 }, { 54, 42, 44 }), P({ 96, 26, 40 }, { 224, 178, 90 }, STEEL, GOLD, { 60, 38, 32 }), P({ 222, 218, 206 }, { 74, 130, 120 }, STEEL, GOLD, BROWN) } },
	Anchorman = { torso = "bare", pauld = "rope", arms = "bracer", legs = "boots", skirt = "sash", cape = "none", helm = "oldsalt", bulk = 1.26, scale = 1.07, skin = SKIN.fair, hair = { 206, 204, 198 },
		skins = { P({ 48, 66, 74 }, { 160, 44, 38 }, DARK, BRASS, { 78, 54, 40 }), P({ 62, 52, 44 }, { 212, 176, 96 }, STEEL, GOLD, BROWN), P({ 36, 38, 42 }, { 70, 150, 140 }, BLACK, { 120, 190, 180 }, { 48, 40, 38 }) } },
}
Builder.Looks = Looks
local DEFAULT_NAMES = { { "Origin", "الأصلي" }, { "Royal", "الملكي" }, { "Oathbound", "صاحب القسم" } }
function Builder.skinName(id, i)
	return (Looks[id].skinNames or DEFAULT_NAMES)[i]
end

---------------------------------------------------------------- shared body
local function rings(s, list) -- scale radii only
	local out = {}
	for i, r in list do out[i] = { r[1], r[2] * s, r[3] * s, r[4], r[5], r[6], r[7] } end
	return out
end

local function face(k, L)
	local s, d = k("Head", "skin"), k("Head", "dark")
	local f = L.female
	s:loft(CF(), { { -0.15, 0.17, 0.18, 0, 0.04 }, { 0.12, 0.18, 0.2, 0, 0.03 } }, { nocap = true })
	s:loft(CF(), {
		{ 0.08, 0.1, 0.1, 0, -0.2 }, { 0.14, f and 0.17 or 0.21, 0.2, 0, -0.14 }, { 0.26, f and 0.25 or 0.28, 0.32, 0, -0.06 }, { 0.42, 0.3, 0.37, 0, -0.02 },
		{ 0.58, 0.315, 0.39, 0, 0 }, { 0.76, 0.3, 0.38, 0, 0.02 }, { 0.92, 0.21, 0.28, 0, 0.04 }, { 1.0, 0.05, 0.07, 0, 0.05 },
	}, { n = 18 })
	s:loft(CF(0, 0.36, -0.36), { { 0, 0.065, 0.075 }, { 0.05, 0.06, 0.09, 0, -0.03 }, { 0.2, 0.03, 0.04, 0, 0.02 } }, { n = 8 }) -- nose
	s:ball(CF(0, 0.6, -0.31), V3(0.46, 0.07, 0.16)) -- brow
	for _, x in { 1, -1 } do
		s:ball(CF(0.31 * x, 0.46, 0.03), V3(0.07, 0.2, 0.13)) -- ear
		s:ball(CF(0.17 * x, 0.4, -0.29), V3(0.17, 0.12, 0.12)) -- cheek
		k("Head", "white"):ball(CF(0.12 * x, 0.52, -0.325), V3(0.1, 0.055, 0.07))
		d:ball(CF(0.12 * x, 0.52, -0.352), V3(0.045, 0.05, 0.03))
		k("Head", "hair"):tube(CF(), { V3(0.05 * x, 0.6, -0.4), V3(0.13 * x, 0.635, -0.385), V3(0.22 * x, 0.6, -0.32) }, { 0.014, 0.02, 0.008 })
	end
	k("Head", "lip"):ball(CF(0, 0.25, -0.33), V3(0.16, 0.045, 0.07))
end

local function body(k, L)
	local b = L.bulk
	local under = L.torso == "bare" and "skin" or "cloth"
	k("Hips", under == "skin" and "cloth" or under):loft(CF(), rings(b, { { -0.34, 0.46, 0.34 }, { 0, 0.62, 0.42 }, { 0.42, 0.52, 0.35 } }))
	k("Chest", under):loft(CF(), rings(b, L.female and { { -0.05, 0.46, 0.33 }, { 0.3, 0.5, 0.35 }, { 0.8, 0.66, 0.45, 0, -0.04 }, { 1.2, 0.68, 0.37 }, { 1.44, 0.3, 0.24 } }
		or { { -0.05, 0.52, 0.35 }, { 0.35, 0.6, 0.39 }, { 0.9, 0.8, 0.48 }, { 1.24, 0.74, 0.4 }, { 1.48, 0.3, 0.27 } }))
	for _, s in { "R", "L" } do
		local bare = L.torso == "bare" or L.arms == "bare"
		local up = bare and "skin" or "cloth"
		k("UArm" .. s, up):loft(CF(), rings(b, { { -1.17, 0.175, 0.175 }, { -0.75, 0.215, 0.22 }, { -0.35, 0.25, 0.26 }, { 0, 0.26, 0.27 }, { 0.14, 0.16, 0.18 } }))
		k("LArm" .. s, (L.arms == "bracer" and bare) and "skin" or up):loft(CF(), rings(b, { { -1.05, 0.125, 0.12 }, { -0.6, 0.18, 0.17 }, { -0.2, 0.2, 0.19 }, { 0.06, 0.17, 0.17 } }))
		-- closed fist around the grip, fingers wrap to the front
		local glove = (L.arms == "bracer" or L.arms == "sleeve" or L.arms == "sleeve1") and "skin" or "leather"
		local h = k("Hand" .. s, glove)
		h:ball(CF(0, 0, 0.05), V3(0.27, 0.38, 0.3))
		for i = 0, 3 do h:tube(CF(0, 0.14 - i * 0.095, 0), { V3(0.12, 0, 0.1), V3(0.14, 0, -0.06), V3(0.02, 0, -0.16), V3(-0.1, 0, -0.08) }, { 0.05, 0.052, 0.05, 0.035 }, { n = 6 }) end
		k("Thigh" .. s, "cloth2"):loft(CF(), rings(b, { { -1.52, 0.2, 0.2 }, { -0.9, 0.27, 0.29 }, { -0.3, 0.33, 0.36 }, { 0.12, 0.31, 0.33 } }))
		k("Shin" .. s, "cloth2"):loft(CF(), rings(b, { { -1.42, 0.13, 0.15 }, { -0.9, 0.19, 0.22, 0, 0.04 }, { -0.4, 0.22, 0.24, 0, 0.04 }, { 0.04, 0.2, 0.2 } }))
		k("Foot" .. s, "leather"):loft(CF() * FWD, { { -0.26, 0.14, 0.13, 0, -0.12 }, { -0.05, 0.18, 0.21, 0, -0.04 }, { 0.25, 0.2, 0.15, 0, -0.11 }, { 0.52, 0.19, 0.11, 0, -0.15 }, { 0.68, 0.08, 0.05, 0, -0.2 } })
		k("Foot" .. s, "dark"):loft(CF(0, -0.25, 0) * FWD, { { -0.28, 0.13, 0.03 }, { 0.2, 0.2, 0.03 }, { 0.55, 0.18, 0.03 }, { 0.7, 0.06, 0.03 } })
	end
end

---------------------------------------------------------------- torso
local Torso = {}
local function belt(k, L, key)
	local b = L.bulk
	k("Hips", key or "leather"):loft(CF(0, 0.22, 0), rings(b, { { 0, 0.64, 0.45 }, { 0.2, 0.62, 0.43 } }))
	k("Hips", "trim"):block(CF(0, 0.32, -0.46 * b), V3(0.26, 0.24, 0.08))
end
function Torso.plate(k, L)
	local b = L.bulk
	local m = k("Chest", "metal")
	m:loft(CF(), rings(b, { { 0.02, 0.6, 0.42 }, { 0.3, 0.66, 0.5, 0, -0.03 }, { 0.75, 0.84, 0.6, 0, -0.04 }, { 1.1, 0.82, 0.52 }, { 1.32, 0.6, 0.4 } }), { n = 20 })
	k("Chest", "trim"):loft(CF(), rings(b, { { 0.0, 0.62, 0.44 }, { 0.07, 0.63, 0.46 } }))
	m:loft(CF(0, 0, 0), rings(b, { { 1.25, 0.46, 0.4 }, { 1.45, 0.34, 0.33 }, { 1.62, 0.33, 0.33 } }), { nocap = true })
	k("Chest", "trim"):ring(CF(0, 1.62, 0), 0.33 * b, 0.035)
	k("Chest", "trim"):tube(CF(), { V3(0, 0.12, -0.5 * b), V3(0, 0.7, -0.67 * b), V3(0, 1.18, -0.5 * b) }, { 0.02, 0.035, 0.02 })
	belt(k, L)
end
function Torso.gambeson(k, L)
	local b = L.bulk
	k("Chest", "cloth"):loft(CF(), rings(b, { { 0, 0.6, 0.42 }, { 0.4, 0.66, 0.46 }, { 0.9, 0.84, 0.54 }, { 1.26, 0.74, 0.44 }, { 1.4, 0.4, 0.34 } }), { n = 32, ripples = 16, ripple = 0.035 })
	k("Chest", "metal"):loft(CF(0, 0, -0.03), rings(b, { { 0.42, 0.64, 0.5 }, { 0.8, 0.8, 0.6 }, { 1.12, 0.74, 0.5 } }), { from = 205, to = 335, thick = 0.05 })
	k("Chest", "leather"):tube(CF(), { V3(0.62 * b, 1.3, -0.25), V3(0.1, 0.75, -0.62 * b), V3(-0.55 * b, 0.1, -0.3) }, 0.055)
	k("Chest", "cloth2"):loft(CF(), rings(b, { { 1.32, 0.42, 0.38 }, { 1.5, 0.34, 0.32 }, { 1.6, 0.36, 0.34 } }), { nocap = true })
	belt(k, L)
end
function Torso.lamellar(k, L)
	local b = L.bulk
	for i = 0, 5 do
		local y = 0.02 + i * 0.2
		local w = 0.6 + math.sin(i / 5 * 2.4) * 0.24
		k("Chest", i % 2 == 0 and "metal" or "cloth"):loft(CF(0, y, 0), rings(b, { { 0, w + 0.05, w * 0.62 + 0.06, 0, 0, 2.8 }, { 0.22, w, w * 0.6, 0, 0, 2.8 } }), { n = 40, ripples = 20, ripple = 0.025 })
		k("Chest", "trim"):loft(CF(0, y - 0.01, 0), rings(b, { { 0, w + 0.06, w * 0.62 + 0.07, 0, 0, 2.8 }, { 0.035, w + 0.06, w * 0.62 + 0.07, 0, 0, 2.8 } }))
	end
	k("Chest", "leather"):loft(CF(), rings(b, { { 1.2, 0.72, 0.42 }, { 1.42, 0.36, 0.32 } }))
	for _, x in { 1, -1 } do k("Chest", "leather"):tube(CF(), { V3(0.42 * x * b, 1.0, -0.5 * b), V3(0.46 * x * b, 1.36, 0), V3(0.42 * x * b, 1.0, 0.48 * b) }, 0.07) end
	belt(k, L, "cloth2")
	k("Hips", "rope"):ring(CF(0, 0.32, 0), 0.56 * b, 0.05)
end
function Torso.robe(k, L)
	local b = L.bulk
	k("Chest", "cloth"):loft(CF(), rings(b, L.female and { { -0.02, 0.5, 0.38 }, { 0.4, 0.57, 0.42 }, { 0.85, 0.72, 0.52, 0, -0.03 }, { 1.24, 0.72, 0.42 }, { 1.4, 0.42, 0.32 } }
		or { { -0.02, 0.58, 0.41 }, { 0.4, 0.66, 0.46 }, { 0.9, 0.84, 0.54 }, { 1.26, 0.76, 0.45 }, { 1.42, 0.42, 0.34 } }), { n = 26, ripples = 11, ripple = 0.018 })
	-- crossed collar
	for i, x in { 1, -1 } do
		k("Chest", "cloth2"):tube(CF(0, 0, -0.02 * i), { V3(0.24 * x, 1.5, 0.12), V3(0.3 * x * b, 1.38, -0.26 * b), V3(0.06 * x, 0.85, -0.56 * b), V3(-0.34 * x * b, 0.18, -0.42 * b) }, { 0.06, 0.08, 0.075, 0.05 })
	end
	k("Hips", "cloth2"):loft(CF(0, 0.12, 0), rings(b, { { 0, 0.6, 0.44 }, { 0.36, 0.55, 0.41 } }), { n = 24, ripples = 7, ripple = 0.02 })
	k("Hips", "trim"):ring(CF(0, 0.3, 0), 0.57 * b, 0.03)
	k("Hips", "trim"):tube(CF(), { V3(0.12, 0.3, -0.45 * b), V3(0.2, -0.1, -0.5 * b), V3(0.16, -0.8, -0.46 * b) }, { 0.05, 0.035, 0.05 })
end
function Torso.coat(k, L)
	local b = L.bulk
	k("Chest", "cloth2"):loft(CF(), rings(b, { { 0, 0.54, 0.38 }, { 0.8, 0.72, 0.5, 0, -0.02 }, { 1.3, 0.6, 0.4 } }))
	k("Chest", "cloth"):loft(CF(), rings(b, { { -0.05, 0.6, 0.44 }, { 0.4, 0.66, 0.48 }, { 0.9, 0.82, 0.56 }, { 1.26, 0.76, 0.46 }, { 1.42, 0.44, 0.36 } }), { from = -62, to = 242, thick = 0.07, n = 24 })
	for _, x in { 1, -1 } do
		k("Chest", "trim"):tube(CF(), { V3(0.29 * x * b, -0.02, -0.4 * b), V3(0.36 * x * b, 0.7, -0.52 * b), V3(0.3 * x * b, 1.3, -0.34 * b), V3(0.3 * x, 1.52, 0.1) }, { 0.035, 0.05, 0.07, 0.07 })
		for i = 0, 3 do k("Chest", "trim"):ball(CF(0.44 * x * b, 0.12 + i * 0.27, -0.5 * b - i % 3 * 0.02), V3(0.08, 0.08, 0.06), { k = 4, n = 6 }) end
	end
	k("Chest", "leather"):tube(CF(), { V3(-0.6 * b, 1.32, -0.2), V3(0, 0.72, -0.6 * b), V3(0.58 * b, 0.1, -0.3) }, 0.06)
	belt(k, L)
end
function Torso.mail(k, L)
	local b = L.bulk
	k("Chest", "mail"):loft(CF(), rings(b, { { -0.05, 0.6, 0.42 }, { 0.4, 0.66, 0.46 }, { 0.9, 0.84, 0.54 }, { 1.26, 0.78, 0.45 }, { 1.45, 0.36, 0.32 } }))
	-- four mirror plates over mail
	for i, a in { 0, 90, 180, 270 } do
		local c = CF(0, 0.72, 0) * A(0, rad(a), 0) * CF(0, 0, -(i % 2 == 1 and 0.55 or 0.76) * b) * FWD
		k("Chest", "metal"):loft(c, { { -0.06, 0.36, 0.42 }, { 0.03, 0.34, 0.4 }, { 0.08, 0.18, 0.2 } }, { n = 8, flat = true })
		k("Chest", "gold"):ring(c * CF(0, 0.02, 0), 0.3, 0.03, 12)
		k("Chest", "gold"):ball(c * CF(0, 0.08, 0), V3(0.16, 0.08, 0.16))
	end
	belt(k, L)
	k("Hips", "cloth2"):loft(CF(0, 0.36, 0), rings(b, { { 0, 0.6, 0.43 }, { 0.16, 0.58, 0.42 } }), { n = 24, ripples = 8, ripple = 0.03 })
end
function Torso.mailgold(k, L)
	local b = L.bulk
	k("Chest", "mail"):loft(CF(), rings(b, { { -0.05, 0.6, 0.42 }, { 0.4, 0.68, 0.47 }, { 0.9, 0.86, 0.56 }, { 1.26, 0.78, 0.45 }, { 1.42, 0.4, 0.34 } }))
	k("Chest", "metal"):loft(CF(0, 0, -0.02), rings(b, { { 0.5, 0.7, 0.5 }, { 0.85, 0.86, 0.63 }, { 1.16, 0.78, 0.52 } }), { from = 196, to = 344, thick = 0.06 })
	for _, x in { 1, -1 } do
		k("Chest", "gold"):ring(CF(0.33 * x * b, 0.86, -0.56 * b) * A(rad(90), 0, 0) * A(0, 0, rad(16 * x)), 0.2, 0.035)
		k("Chest", "gold"):ball(CF(0.33 * x * b, 0.86, -0.57 * b), V3(0.16, 0.16, 0.1))
	end
	k("Chest", "cloth"):tube(CF(), { V3(-0.34, 1.5, 0.14), V3(-0.36, 1.42, -0.24), V3(0, 1.3, -0.44), V3(0.36, 1.42, -0.24), V3(0.34, 1.5, 0.14) }, 0.1)
	belt(k, L)
	k("Hips", "gold"):loft(CF(0, 0.3, -0.45 * b) * FWD, { { 0, 0.22, 0.2 }, { 0.1, 0.16, 0.15 }, { 0.14, 0.03, 0.03 } })
end
function Torso.wrapvest(k, L)
	local b = L.bulk
	k("Chest", "leather"):loft(CF(), rings(b, { { 0.02, 0.5, 0.37 }, { 0.4, 0.56, 0.41 }, { 0.85, 0.71, 0.51, 0, -0.03 }, { 1.16, 0.7, 0.42 } }))
	for i = 0, 4 do k("Chest", "cloth2"):ring(CF(0, 0.12 + i * 0.15, 0) * A(rad(6 - i * 3), 0, rad(-8 + i * 4)), (0.5 + i * 0.03) * b, 0.045) end
	k("Chest", "trim"):tube(CF(), { V3(0.56 * b, 1.25, -0.2), V3(0.1, 0.8, -0.54 * b), V3(-0.5 * b, 0.15, -0.2) }, 0.04)
	for i = 0, 3 do k("Chest", "steel"):loft(CF(0.36 - i * 0.2, 1.0 - i * 0.2, -0.53 * b) * A(0, 0, rad(150)), { { 0, 0.03, 0.02 }, { 0.26, 0.005, 0.005 } }, { n = 4, flat = true }) end
	belt(k, L)
end
function Torso.bare(k, L)
	local b = L.bulk
	local s = k("Chest", "skin")
	s:ball(CF(0.3 * b, 1.0, -0.34 * b), V3(0.68, 0.46, 0.36) * b)
	s:ball(CF(-0.3 * b, 1.0, -0.34 * b), V3(0.68, 0.46, 0.36) * b)
	s:ball(CF(0, 0.32, -0.16 * b), V3(1.14, 0.9, 0.9) * b)
	k("Chest", "leather"):tube(CF(), { V3(-0.62 * b, 1.32, -0.1), V3(-0.1, 0.8, -0.6 * b), V3(0.52 * b, 0.1, -0.44 * b) }, 0.1)
	k("Chest", "leather"):tube(CF(), { V3(-0.62 * b, 1.32, 0.05), V3(0, 0.8, 0.5 * b), V3(0.52 * b, 0.1, 0.36 * b) }, 0.1)
	k("Chest", "trim"):ring(CF(-0.12, 0.8, -0.66 * b) * A(rad(90), 0, 0), 0.15, 0.04)
	-- faded sea tattoos
	for i = 0, 2 do k("Chest", "ink"):ring(CF(0.36 * b, 1.02, -0.52 * b) * A(rad(80), 0, 0), 0.07 + i * 0.06, 0.012) end
	belt(k, L)
end

---------------------------------------------------------------- shoulders, arms, legs, skirts, capes
local function each(fn)
	fn("R", 1)
	fn("L", -1)
end
local Pauld = {}
function Pauld.round(k, L)
	each(function(s, x)
		local m = k("UArm" .. s, "metal")
		m:ball(CF(0.07 * x, 0.04, 0), V3(0.74, 0.62, 0.78) * L.bulk)
		for i = 1, 3 do
			m:loft(CF(0.05 * x, -0.16 - i * 0.14, 0), rings(L.bulk, { { 0, 0.33 - i * 0.012, 0.36 - i * 0.012 }, { 0.17, 0.3 - i * 0.012, 0.33 - i * 0.012 } }))
			k("UArm" .. s, "trim"):ring(CF(0.05 * x, -0.16 - i * 0.14, 0), (0.34 - i * 0.012) * L.bulk, 0.018)
		end
	end)
end
function Pauld.lames(k, L)
	each(function(s, x)
		for i = 0, 3 do k("UArm" .. s, i % 2 == 0 and "metal" or "trim"):loft(CF(0.05 * x, 0.08 - i * 0.15, 0), rings(L.bulk, { { 0, 0.32, 0.35 }, { 0.18, 0.2 + i * 0.03, 0.24 + i * 0.03 } })) end
	end)
end
local function sode(k, L, s, x)
	for i = 0, 4 do
		k("UArm" .. s, i % 2 == 0 and "metal" or "cloth"):loft(CF((0.27 + i * 0.012) * x * L.bulk, 0.12 - i * 0.2, 0), { { 0, 0.07, 0.4, 0, 0, 6 }, { 0.22, 0.06, 0.38, 0, 0, 6 } }, { n = 16, flat = true })
		k("UArm" .. s, "trim"):loft(CF((0.28 + i * 0.012) * x * L.bulk, 0.11 - i * 0.2, 0), { { 0, 0.075, 0.41, 0, 0, 6 }, { 0.03, 0.075, 0.41, 0, 0, 6 } }, { n = 12 })
	end
	k("UArm" .. s, "metal"):ball(CF(0.04 * x, 0.1, 0), V3(0.6, 0.4, 0.62) * L.bulk)
end
function Pauld.square(k, L) each(function(s, x) sode(k, L, s, x) end) end
function Pauld.square1(k, L) sode(k, L, "L", -1) end
function Pauld.fur(k, L)
	each(function(s, x)
		k("UArm" .. s, "fur"):loft(CF(0.05 * x, -0.2, 0), rings(L.bulk, { { -0.06, 0.4, 0.44 }, { 0.12, 0.45, 0.48 }, { 0.34, 0.34, 0.38 }, { 0.46, 0.1, 0.12 } }), { n = 36, ripples = 12, ripple = 0.12 })
	end)
	k("Chest", "fur"):loft(CF(0, 1.2, 0), rings(L.bulk, { { 0, 0.72, 0.5 }, { 0.2, 0.66, 0.46 }, { 0.42, 0.38, 0.34 } }), { n = 40, ripples = 14, ripple = 0.11, nocap = true })
end
function Pauld.leaf(k, L)
	each(function(s, x)
		for i = 0, 2 do
			k("UArm" .. s, i == 1 and "gold" or "metal"):plate(CF(0.3 * x * L.bulk, 0.02 - i * 0.12, 0) * A(0, rad(90 * x), 0) * A(rad(-24 + i * 6), 0, 0), { { 0, -0.5 + i * 0.05 }, { 0.32, -0.05 }, { 0.26, 0.24 }, { 0, 0.32 }, { -0.26, 0.24 }, { -0.32, -0.05 } }, 0.12, 0.02)
		end
	end)
end
function Pauld.beast(k, L)
	each(function(s, x)
		local m, b = k("UArm" .. s, "gold"), L.bulk
		m:ball(CF(0.1 * x, 0.06, 0), V3(0.8, 0.62, 0.84) * b)
		m:ball(CF(0.42 * x * b, 0.02, 0), V3(0.36, 0.34, 0.42))
		for _, z in { 1, -1 } do
			k("UArm" .. s, "bone"):tube(CF(0.36 * x * b, 0.2, 0.18 * z), { V3(), V3(0.1 * x, 0.18, 0.06 * z), V3(0.06 * x, 0.36, 0.02 * z) }, { 0.06, 0.045, 0.008 })
			k("UArm" .. s, "dark"):ball(CF(0.54 * x * b, 0.1, 0.12 * z), V3(0.07, 0.07, 0.07), { k = 4, n = 6 })
		end
		k("UArm" .. s, "metal"):loft(CF(0.05 * x, -0.42, 0), rings(b, { { 0, 0.34, 0.37 }, { 0.26, 0.33, 0.36 } }))
	end)
end
function Pauld.rope(k, L)
	for i = 0, 3 do k("UArmR", "rope"):ring(CF(0.02, 0.1 - i * 0.13, 0) * A(0, 0, rad(-8)), 0.3 * L.bulk, 0.075) end
	k("UArmL", "metal"):ball(CF(-0.08, 0.05, 0), V3(0.72, 0.56, 0.76) * L.bulk)
	for i = 0, 4 do k("UArmL", "bone"):loft(CF(-0.12 - (i % 2) * 0.16, 0.24 - (i % 3) * 0.1, -0.24 + i * 0.12) * A(0, 0, rad(30)), { { 0, 0.09, 0.09 }, { 0.1, 0.05, 0.05 } }, { n = 7 }) end
end
function Pauld.none() end

local Arms = {}
function Arms.plate(k, L)
	each(function(s, x)
		local b = L.bulk
		k("LArm" .. s, "metal"):loft(CF(), rings(b, { { -1.02, 0.17, 0.165 }, { -0.7, 0.21, 0.2 }, { -0.3, 0.24, 0.23 }, { -0.14, 0.25, 0.24 } }))
		k("LArm" .. s, "metal"):ball(CF(0, 0.02, 0.04), V3(0.5, 0.42, 0.52) * b)
		k("LArm" .. s, "trim"):loft(CF(0.2 * x, 0.02, 0) * A(0, 0, rad(-90 * x)), { { 0, 0.2, 0.2 }, { 0.09, 0.12, 0.12 }, { 0.12, 0.02, 0.02 } })
		k("LArm" .. s, "metal"):loft(CF(0, -1.04, 0), rings(b, { { 0, 0.25, 0.24 }, { 0.3, 0.17, 0.165 } }))
		k("Hand" .. s, "metal"):ball(CF(0.09 * x, 0, 0.03), V3(0.2, 0.42, 0.36))
	end)
end
function Arms.bracer(k, L)
	each(function(s)
		k("LArm" .. s, "leather"):loft(CF(), rings(L.bulk, { { -1.0, 0.15, 0.145 }, { -0.6, 0.205, 0.195 }, { -0.28, 0.225, 0.215 } }))
		for i = 0, 2 do k("LArm" .. s, "trim"):ring(CF(0, -0.92 + i * 0.29, 0), (0.165 + i * 0.03) * L.bulk, 0.025) end
		k("LArm" .. s, "metal"):loft(CF(), rings(L.bulk, { { -0.94, 0.17, 0.17 }, { -0.36, 0.235, 0.23 } }), { from = 30, to = 150, thick = 0.04 })
	end)
end
function Arms.wrap(k, L)
	each(function(s)
		for i = 0, 7 do k("LArm" .. s, i % 3 == 2 and "leather" or "cloth2"):ring(CF(0, -0.98 + i * 0.115, 0) * A(rad(i % 2 * 14 - 7), 0, rad(6)), (0.135 + i * 0.011) * L.bulk, 0.04) end
	end)
end
function Arms.sleeve(k, L)
	each(function(s)
		k("LArm" .. s, "cloth"):loft(CF(0, 0, 0.06), rings(L.bulk, { { -0.86, 0.3, 0.5, 0, 0.16 }, { -0.4, 0.27, 0.36, 0, 0.08 }, { 0.1, 0.24, 0.25 } }), { n = 24, ripples = 7, ripple = 0.04, nocap = true })
		k("LArm" .. s, "cloth2"):loft(CF(0, 0, 0.06), rings(L.bulk, { { -0.88, 0.31, 0.515, 0, 0.16 }, { -0.76, 0.3, 0.485, 0, 0.14 } }), { n = 24, ripples = 7, ripple = 0.04, nocap = true })
	end)
	Arms.wrap(k, L)
end
function Arms.sleeve1(k, L)
	each(function(s)
		k("LArm" .. s, "cloth"):loft(CF(), rings(L.bulk, { { -0.98, 0.18, 0.18 }, { -0.4, 0.215, 0.21 }, { 0.08, 0.21, 0.21 } }))
		k("LArm" .. s, "cloth"):loft(CF(), rings(L.bulk, { { -0.98, 0.25, 0.25 }, { -0.62, 0.27, 0.27 } }))
		for i = 0, 2 do k("LArm" .. s, "trim"):ball(CF(0, -0.9 + i * 0.12, 0.27 * L.bulk), V3(0.06, 0.06, 0.06), { k = 4, n = 6 }) end
		k("LArm" .. s, "cloth2"):loft(CF(), rings(L.bulk, { { -1.1, 0.22, 0.22 }, { -0.96, 0.17, 0.17 } }), { n = 20, ripples = 8, ripple = 0.14 })
	end)
end

local Legs = {}
function Legs.plate(k, L)
	each(function(s, x)
		local b = L.bulk
		k("Thigh" .. s, "metal"):loft(CF(0, 0, -0.02), rings(b, { { -1.32, 0.25, 0.26 }, { -0.8, 0.33, 0.35 }, { -0.35, 0.38, 0.4 } }), { from = 150, to = 390, thick = 0.05 })
		local m = k("Shin" .. s, "metal")
		m:ball(CF(0, 0.02, -0.06), V3(0.52, 0.46, 0.56) * b)
		k("Shin" .. s, "trim"):loft(CF(0.2 * x, 0.02, -0.04) * A(0, 0, rad(-90 * x)), { { 0, 0.2, 0.2 }, { 0.08, 0.1, 0.1 } })
		m:loft(CF(), rings(b, { { -1.4, 0.19, 0.22 }, { -0.9, 0.24, 0.27, 0, 0.03 }, { -0.45, 0.27, 0.29, 0, 0.03 }, { -0.16, 0.25, 0.26 } }))
		for i = 0, 3 do k("Foot" .. s, "metal"):loft(CF(0, -0.08, -0.04 - i * 0.14) * FWD, { { 0, 0.23 - i * 0.012, 0.2 - i * 0.035, 0, 0 }, { 0.17, 0.2 - i * 0.02, 0.15 - i * 0.03, 0, -0.03 } }) end
	end)
end
function Legs.boots(k, L)
	each(function(s)
		k("Shin" .. s, "leather"):loft(CF(), rings(L.bulk, { { -1.42, 0.17, 0.19 }, { -0.9, 0.22, 0.25, 0, 0.03 }, { -0.35, 0.27, 0.29, 0, 0.03 }, { -0.12, 0.29, 0.31 } }))
		k("Shin" .. s, "leather"):loft(CF(), rings(L.bulk, { { -0.32, 0.31, 0.33 }, { -0.06, 0.34, 0.36 } }))
		k("Shin" .. s, "trim"):ring(CF(0, -1.2, 0), 0.21 * L.bulk, 0.03)
		k("Shin" .. s, "trim"):block(CF(0, -1.2, -0.21 * L.bulk), V3(0.12, 0.12, 0.05))
	end)
end
function Legs.wrap(k, L)
	each(function(s)
		k("Thigh" .. s, "cloth2"):loft(CF(), rings(L.bulk, { { -1.6, 0.25, 0.26 }, { -1.3, 0.33, 0.34 }, { -0.4, 0.37, 0.39 } }), { n = 20, ripples = 8, ripple = 0.04 })
		for i = 0, 9 do k("Shin" .. s, i % 4 == 3 and "trim" or "leather"):ring(CF(0, -1.34 + i * 0.12, 0.03) * A(rad(i % 2 * 12 - 6), 0, 0), (0.155 + math.sin(i / 9 * 2.6) * 0.075) * L.bulk, 0.045) end
	end)
end
function Legs.fur(k, L)
	Legs.wrap(k, L)
	each(function(s) k("Shin" .. s, "fur"):loft(CF(), rings(L.bulk, { { -0.42, 0.3, 0.32 }, { -0.16, 0.36, 0.38 }, { 0, 0.26, 0.28 } }), { n = 30, ripples = 10, ripple = 0.13 }) end)
end
function Legs.hakama(k, L)
	each(function(s)
		k("Thigh" .. s, "cloth2"):loft(CF(), rings(L.bulk, { { -1.62, 0.46, 0.5 }, { -0.8, 0.42, 0.45 }, { 0.1, 0.34, 0.36 } }), { n = 32, ripples = 9, ripple = 0.07 })
		k("Shin" .. s, "cloth2"):loft(CF(), rings(L.bulk, { { -1.12, 0.52, 0.56 }, { -0.6, 0.48, 0.52 }, { 0.12, 0.42, 0.46 } }), { n = 32, ripples = 9, ripple = 0.08 })
		k("Shin" .. s, "cloth"):loft(CF(), rings(L.bulk, { { -1.14, 0.53, 0.57 }, { -1.04, 0.52, 0.56 } }), { n = 32, ripples = 9, ripple = 0.08 })
	end)
end
function Legs.sirwal(k, L)
	each(function(s)
		k("Thigh" .. s, "cloth"):loft(CF(), rings(L.bulk, { { -1.6, 0.42, 0.44 }, { -0.8, 0.44, 0.47 }, { 0.1, 0.34, 0.36 } }), { n = 28, ripples = 9, ripple = 0.06 })
		k("Shin" .. s, "cloth"):loft(CF(), rings(L.bulk, { { -1.12, 0.17, 0.18 }, { -0.9, 0.34, 0.36 }, { -0.4, 0.42, 0.44 }, { 0.1, 0.4, 0.42 } }), { n = 28, ripples = 9, ripple = 0.07 })
		k("Shin" .. s, "trim"):ring(CF(0, -1.12, 0), 0.185 * L.bulk, 0.035)
	end)
end
function Legs.robe(k, L) Legs.wrap(k, L) end

local Skirt = {}
local function panels(k, L, key, trim, len, w)
	-- front and back cloth hang from the thighs so they swing with the legs
	each(function(s, x)
		for _, z in { -1, 1 } do
			local c = CF(-0.1 * x, 0.1, 0)
			local a, b = 90 * z + 90 - 90 * z, 0
			a, b = z < 0 and 200 or 20, z < 0 and 340 or 160
			k("Thigh" .. s, key):loft(c, rings(L.bulk, { { -len, w * 1.25, 0.62, 0, 0.05 * z }, { -len * 0.5, w * 1.1, 0.55 }, { 0.1, w, 0.46 } }), { from = a, to = b, thick = 0.035, n = 16, ripples = 9, ripple = 0.05 })
			k("Thigh" .. s, trim):loft(c, rings(L.bulk, { { -len - 0.02, w * 1.26, 0.63, 0, 0.05 * z }, { -len + 0.09, w * 1.25, 0.62, 0, 0.05 * z } }), { from = a, to = b, thick = 0.045, n = 16, ripples = 9, ripple = 0.05 })
		end
	end)
end
function Skirt.robe(k, L)
	k("Hips", "cloth"):loft(CF(), rings(L.bulk, { { -0.7, 0.82, 0.68 }, { -0.2, 0.7, 0.53 }, { 0.2, 0.56, 0.41 } }), { n = 36, ripples = 11, ripple = 0.045, nocap = true })
	panels(k, L, "cloth", "cloth2", 2.0, 0.5)
end
function Skirt.surcoat(k, L)
	k("Hips", "mail"):loft(CF(), rings(L.bulk, { { -0.75, 0.8, 0.64 }, { 0.2, 0.62, 0.45 } }), { n = 24, nocap = true })
	panels(k, L, "cloth", "trim", 1.55, 0.42)
end
function Skirt.coat(k, L)
	each(function(s, x)
		k("Thigh" .. s, "cloth"):loft(CF(-0.08 * x, 0.12, 0.04), rings(L.bulk, { { -1.75, 0.66, 0.72, 0, 0.12 }, { -0.9, 0.54, 0.58, 0, 0.05 }, { 0.12, 0.46, 0.46 } }), { from = x > 0 and -50 or 95, to = x > 0 and 85 or 230, thick = 0.05, n = 14, ripples = 7, ripple = 0.05 })
		k("Thigh" .. s, "trim"):loft(CF(-0.08 * x, 0.12, 0.04), rings(L.bulk, { { -1.78, 0.67, 0.73, 0, 0.12 }, { -1.68, 0.66, 0.72, 0, 0.12 } }), { from = x > 0 and -50 or 95, to = x > 0 and 85 or 230, thick = 0.06, n = 14, ripples = 7, ripple = 0.05 })
	end)
end
function Skirt.tassets(k, L)
	each(function(s, x)
		for _, z in { -1, 1 } do
			for i = 0, 2 do
				k("Thigh" .. s, i % 2 == 0 and "metal" or "cloth"):loft(CF(0.06 * x, 0.02 - i * 0.24, 0), rings(L.bulk, { { -0.16, 0.45, 0.47, 0, 0, 3 }, { 0.12, 0.41, 0.43, 0, 0, 3 } }), { from = z < 0 and 205 or 30, to = z < 0 and 335 or 150, thick = 0.05, n = 10 })
				k("Thigh" .. s, "trim"):loft(CF(0.06 * x, 0.02 - i * 0.24, 0), rings(L.bulk, { { -0.18, 0.46, 0.48, 0, 0, 3 }, { -0.13, 0.46, 0.48, 0, 0, 3 } }), { from = z < 0 and 205 or 30, to = z < 0 and 335 or 150, thick = 0.06, n = 10 })
			end
		end
	end)
end
function Skirt.fur(k, L)
	k("Hips", "fur"):loft(CF(), rings(L.bulk, { { -0.62, 0.84, 0.66 }, { -0.2, 0.78, 0.6 }, { 0.16, 0.62, 0.46 } }), { n = 44, ripples = 14, ripple = 0.1, nocap = true })
	panels(k, L, "leather", "trim", 1.1, 0.4)
end
function Skirt.tiger(k, L)
	k("Hips", "tiger"):loft(CF(), rings(L.bulk, { { -0.8, 0.82, 0.68 }, { -0.3, 0.72, 0.56 }, { 0.2, 0.6, 0.44 } }), { n = 36, ripples = 9, ripple = 0.05, nocap = true })
	for i = 1, 11 do
		local a = i / 11 * 2 * math.pi
		local c, s = math.cos(a), math.sin(a)
		k("Hips", "dark"):tube(CF(), { V3(c * 0.84, -0.7, s * 0.7) * L.bulk, V3(math.cos(a + 0.12) * 0.77, -0.4, math.sin(a + 0.12) * 0.62) * L.bulk, V3(c * 0.7, -0.15, s * 0.54) * L.bulk }, { 0.012, 0.045, 0.01 })
	end
	panels(k, L, "cloth", "gold", 1.3, 0.28)
end
function Skirt.petal(k, L)
	for i = 1, 8 do
		local a = i / 8 * 360
		k("Hips", i % 2 == 0 and "cloth" or "cloth2"):plate(CF(0, -0.05, 0) * A(0, rad(a), 0) * CF(0, -0.34, -0.6 * L.bulk) * A(rad(18), 0, 0), { { 0, -0.62 }, { 0.25, -0.2 }, { 0.24, 0.3 }, { -0.24, 0.3 }, { -0.25, -0.2 } }, 0.1, 0.02)
	end
	panels(k, L, "cloth", "gold", 1.0, 0.3)
end
function Skirt.sash(k, L)
	k("Hips", "cloth2"):loft(CF(0, 0.05, 0), rings(L.bulk, { { 0, 0.67, 0.48 }, { 0.4, 0.6, 0.44 } }), { n = 28, ripples = 6, ripple = 0.04 })
	k("ThighL", "cloth2"):loft(CF(-0.16, 0.1, -0.06), { { -1.35, 0.2, 0.06, 0, -0.32 }, { -0.6, 0.15, 0.07, 0, -0.36 }, { 0.1, 0.12, 0.08, 0, -0.34 } }, { n = 16, ripples = 5, ripple = 0.14 })
end
function Skirt.none() end

local Cape = {}
local function cape(k, L, key, trim, w0, w1, len, ripples, amp)
	for i = 1, 3 do
		local a, b = w0 + (w1 - w0) * (i - 1) / 3, w0 + (w1 - w0) * i / 3
		k("Cape" .. i, key):loft(CF(0, 0, -0.34), { { -len / 3 - 0.06, b, 0.44 }, { 0.05, a, 0.4 } }, { from = 18, to = 162, thick = 0.045, n = 22, ripples = ripples, ripple = amp })
		if trim and i == 3 then k("Cape3", trim):loft(CF(0, 0, -0.34), { { -len / 3 - 0.09, b, 0.445 }, { -len / 3 + 0.06, b, 0.44 } }, { from = 18, to = 162, thick = 0.055, n = 22, ripples = ripples, ripple = amp }) end
	end
end
function Cape.full(k, L)
	cape(k, L, "cloth", "trim", 0.8 * L.bulk, 1.15 * L.bulk, 3.7, 13, 0.045)
	k("Chest", "trim"):tube(CF(), { V3(-0.5 * L.bulk, 1.32, -0.3), V3(0, 1.16, -0.52 * L.bulk), V3(0.5 * L.bulk, 1.32, -0.3) }, 0.03)
	each(function(_, x) k("Chest", "gold"):ball(CF(0.5 * x * L.bulk, 1.32, -0.32), V3(0.18, 0.18, 0.1)) end)
end
function Cape.half(k, L) cape(k, L, "cloth", "trim", 0.72 * L.bulk, 0.9 * L.bulk, 2.4, 11, 0.045) end
function Cape.tatter(k, L) cape(k, L, "cloth2", nil, 0.75 * L.bulk, 1.0 * L.bulk, 3.2, 17, 0.09) end
function Cape.fur(k, L)
	cape(k, L, "leather", "fur", 0.8 * L.bulk, 1.05 * L.bulk, 3.2, 9, 0.05)
	k("Chest", "fur"):loft(CF(0, 1.12, 0.1), rings(L.bulk, { { -0.1, 0.82, 0.56 }, { 0.16, 0.8, 0.54 }, { 0.4, 0.44, 0.36 } }), { n = 44, ripples = 15, ripple = 0.1, nocap = true })
end
function Cape.scarf(k, L)
	k("Chest", "cloth2"):loft(CF(0, 1.3, 0), { { 0, 0.44, 0.4 }, { 0.14, 0.46, 0.42 }, { 0.3, 0.32, 0.31 } }, { n = 24, ripples = 7, ripple = 0.07, nocap = true })
	for i = 1, 3 do
		each(function(_, x) k("Cape" .. i, "cloth2"):loft(CF(0.24 * x, 0, 0.08), { { -1.1, 0.2 - i * 0.02, 0.035, 0.04 * x, 0.03 }, { 0.04, 0.19 - i * 0.015, 0.035 } }, { n = 14, ripples = 5, ripple = 0.12 }) end)
	end
end
function Cape.none() end

---------------------------------------------------------------- heads: one per hero
local Helm = {}
local function hairCap(k, back, len)
	local h = k("Head", "hair")
	h:loft(CF(0, 0, 0.03), { { 0.42, 0.33, 0.36, 0, 0.1 }, { 0.62, 0.36, 0.42, 0, 0.04 }, { 0.84, 0.33, 0.4, 0, 0.02 }, { 1.0, 0.2, 0.26, 0, 0.03 }, { 1.06, 0.04, 0.05, 0, 0.03 } }, { n = 30, ripples = 15, ripple = 0.035, from = -38, to = 218, thick = 0.03 })
	h:ball(CF(0, 0.86, -0.06), V3(0.6, 0.4, 0.66))
	if back then h:loft(CF(0, 0, 0.22), { { 0.75 - len, 0.1, 0.05, 0, 0.12 }, { 0.6 - len * 0.6, 0.26, 0.12, 0, 0.1 }, { 0.5, 0.31, 0.2 }, { 0.8, 0.25, 0.16 } }, { n = 24, ripples = 9, ripple = 0.08 }) end
end
local function braid(k, x, z, y0, len, key)
	local pts, r = {}, {}
	for i = 0, 8 do
		pts[#pts + 1] = V3(x + math.sin(i * 1.4) * 0.02, y0 - len * i / 8, z)
		r[#r + 1] = i == 8 and 0.02 or 0.06 + (i % 2) * 0.022
	end
	k("Head", key or "hair"):tube(CF(), pts, r)
end
local function horn(k, key, x, base, mid, tip, r)
	k("Head", key):tube(CF(), { V3(base[1] * x, base[2], base[3]), V3(mid[1] * x, mid[2], mid[3]), V3((mid[1] + tip[1]) / 2 * x, (mid[2] + tip[2]) / 2 + 0.05, (mid[3] + tip[3]) / 2), V3(tip[1] * x, tip[2], tip[3]) }, { r, r * 0.8, r * 0.5, 0.01 }, { n = 9 })
end

function Helm.bell(k)
	local m, t = k("Head", "metal"), k("Head", "trim")
	m:loft(CF(), { { -0.08, 0.5, 0.54 }, { 0.04, 0.44, 0.48 }, { 0.3, 0.41, 0.46 }, { 0.7, 0.4, 0.45 }, { 0.95, 0.32, 0.36 }, { 1.12, 0.14, 0.16 } }, { n = 22 })
	t:ring(CF(0, -0.06, 0), 0.52, 0.045)
	t:ring(CF(0, 0.2, 0), 0.445, 0.025)
	t:ring(CF(0, 0.78, 0), 0.42, 0.025)
	t:tube(CF(0, 1.2, 0) * A(0, rad(90), 0), { V3(-0.1, -0.1, 0), V3(-0.1, 0.08, 0), V3(0, 0.15, 0), V3(0.1, 0.08, 0), V3(0.1, -0.1, 0) }, 0.035)
	k("Head", "dark"):block(CF(0, 0.53, -0.42), V3(0.5, 0.055, 0.12), 0.01)
	for i = 0, 3 do each(function(_, x) k("Head", "dark"):ball(CF((0.08 + i % 2 * 0.09) * x, 0.32 - i * 0.05, -0.43), V3(0.04, 0.04, 0.06), { k = 4, n = 6 }) end) end
	m:plate(CF(0, 0.42, -0.47), { { -0.03, -0.4 }, { 0.03, -0.4 }, { 0.02, 0.4 }, { -0.02, 0.4 } }, 0.06, 0.02)
end
function Helm.candles(k, L)
	face(k, L)
	local c = k("Head", "cloth")
	c:loft(CF(), { { -0.12, 0.46, 0.46, 0, 0.06 }, { 0.2, 0.4, 0.44, 0, 0.05 }, { 0.6, 0.41, 0.47, 0, 0.03 }, { 0.92, 0.34, 0.4, 0, 0.03 }, { 1.1, 0.08, 0.1, 0, 0.05 } }, { from = -52, to = 232, thick = 0.04, n = 26, ripples = 9, ripple = 0.02 })
	k("Head", "cloth2"):loft(CF(), { { 0.7, 0.43, 0.49, 0, 0.03 }, { 0.8, 0.42, 0.47, 0, 0.03 } }, { n = 24 })
	-- iron halo with five living candles
	k("Head", "trim"):ring(CF(0, 1.02, 0.06) * A(rad(-14), 0, 0), 0.5, 0.032, 22)
	for i = -2, 2 do
		local a = rad(90 + i * 42)
		local p = CF(0, 1.02, 0.06) * A(rad(-14), 0, 0) * CF(math.cos(a) * 0.5, 0, math.sin(a) * 0.5)
		k("Head", "bone"):loft(p, { { 0, 0.06, 0.06 }, { 0.2 + (i % 2) * 0.07, 0.05, 0.05 } }, { n = 8 })
		k("Head", "glow"):loft(p * CF(0, 0.22 + (i % 2) * 0.07, 0), { { 0, 0.015, 0.015 }, { 0.06, 0.035, 0.035 }, { 0.17, 0.004, 0.004 } }, { n = 7 })
	end
end
function Helm.grille(k)
	local m = k("Head", "metal")
	m:loft(CF(), { { -0.1, 0.46, 0.46, 0, 0, 3.4 }, { 0.2, 0.42, 0.47, 0, 0, 3.4 }, { 0.75, 0.42, 0.46, 0, 0, 3.4 }, { 1.0, 0.34, 0.36, 0, 0, 3.4 }, { 1.08, 0.12, 0.12, 0, 0, 3 } }, { n = 24 })
	k("Head", "dark"):block(CF(0, 0.45, -0.44), V3(0.56, 0.56, 0.08))
	for i = -3, 3 do m:tube(CF(i * 0.085, 0.45, -0.51), { V3(0, -0.32, 0.02), V3(0, 0, -0.03), V3(0, 0.32, 0.02) }, 0.026) end
	for i = -1, 1 do m:tube(CF(0, 0.45 + i * 0.2, -0.52), { V3(-0.33, 0, 0.05), V3(0, 0, -0.02), V3(0.33, 0, 0.05) }, 0.026) end
	each(function(_, x) k("Head", "trim"):ball(CF(0.44 * x, 0.72, -0.1), V3(0.1, 0.16, 0.16)) end)
	-- battlement crown
	for i = 1, 8 do m:block(CF(0, 1.06, 0) * A(0, rad(i * 45), 0) * CF(0, 0, -0.33), V3(0.15, 0.2, 0.1)) end
end
function Helm.plume(k, L)
	face(k, L)
	local m = k("Head", "metal")
	m:loft(CF(), { { 0.5, 0.4, 0.44, 0, 0.02 }, { 0.75, 0.39, 0.45, 0, 0.01 }, { 0.98, 0.28, 0.34, 0, 0.02 }, { 1.12, 0.05, 0.06, 0, 0.03 } }, { n = 22 })
	m:loft(CF(0, 0, 0.02), { { 0.02, 0.38, 0.56, 0, 0.14 }, { 0.28, 0.39, 0.46, 0, 0.04 }, { 0.55, 0.405, 0.445 } }, { from = -30, to = 210, thick = 0.035, n = 20 })
	m:loft(CF(0, 0.02, -0.04), { { 0.0, 0.3, 0.36 }, { 0.22, 0.36, 0.44 }, { 0.3, 0.34, 0.42 } }, { from = 196, to = 344, thick = 0.035, n = 16 })
	k("Head", "trim"):loft(CF(), { { 0.62, 0.41, 0.465, 0, 0.01 }, { 0.68, 0.41, 0.465, 0, 0.01 } }, { n = 22 })
	m:tube(CF(), { V3(0, 0.75, -0.46), V3(0, 1.14, -0.05), V3(0, 0.85, 0.44) }, { 0.02, 0.045, 0.02 })
	for i = 0, 5 do k("Head", i % 2 == 0 and "cloth" or "cloth2"):tube(CF((i - 2.5) * 0.045, 1.0, 0.18), { V3(0, 0, 0), V3((i - 2.5) * 0.03, 0.34, 0.12), V3((i - 2.5) * 0.06, 0.3 - i * 0.02, 0.5), V3((i - 2.5) * 0.08, -0.15, 0.78) }, { 0.04, 0.1, 0.09, 0.015 }) end
end
function Helm.tusk(k, L)
	face(k, L)
	hairCap(k, true, 0.9)
	local m = k("Head", "metal")
	m:loft(CF(), { { 0.62, 0.41, 0.46, 0, 0.02 }, { 0.8, 0.4, 0.45, 0, 0.02 }, { 1.02, 0.27, 0.31, 0, 0.02 }, { 1.18, 0.04, 0.04, 0, 0.02 } }, { n = 20 })
	k("Head", "fur"):loft(CF(), { { 0.56, 0.45, 0.49, 0, 0.02 }, { 0.68, 0.48, 0.52, 0, 0.02 }, { 0.78, 0.43, 0.47, 0, 0.02 } }, { n = 36, ripples = 13, ripple = 0.09 })
	each(function(_, x)
		horn(k, "bone", x, { 0.38, 0.72, -0.06 }, { 0.62, 0.52, -0.3 }, { 0.42, 0.12, -0.62 }, 0.085)
		braid(k, 0.32 * x, -0.12, 0.45, 1.05)
		k("Head", "trim"):ring(CF(0.32 * x, -0.42, -0.12), 0.075, 0.025)
		k("Head", "ink"):ball(CF(0.17 * x, 0.41, -0.345), V3(0.05, 0.16, 0.03))
	end)
end
function Helm.goggles(k, L)
	face(k, L)
	k("Head", "leather"):loft(CF(), { { -0.1, 0.44, 0.46, 0, 0.05 }, { 0.25, 0.39, 0.45, 0, 0.04 }, { 0.65, 0.4, 0.46, 0, 0.02 }, { 0.95, 0.32, 0.38, 0, 0.03 }, { 1.1, 0.08, 0.1, 0, 0.04 } }, { from = -46, to = 226, thick = 0.05, n = 24 })
	k("Head", "fur"):tube(CF(), { V3(0.3, -0.02, -0.33), V3(0.38, 0.42, -0.3), V3(0.27, 0.86, -0.32), V3(0, 1.0, -0.32), V3(-0.27, 0.86, -0.32), V3(-0.38, 0.42, -0.3), V3(-0.3, -0.02, -0.33) }, { 0.09, 0.12, 0.1, 0.12, 0.1, 0.12, 0.09 }, { n = 8 })
	-- carved bone snow goggles, slits only
	k("Head", "bone"):loft(CF(0, 0.52, 0), { { -0.1, 0.34, 0.42 }, { 0, 0.36, 0.45 }, { 0.1, 0.34, 0.42 } }, { from = 200, to = 340, thick = 0.05, n = 18 })
	each(function(_, x) k("Head", "dark"):block(CF(0.14 * x, 0.52, -0.42) * A(0, rad(-16 * x), 0), V3(0.17, 0.025, 0.05), 0.005) end)
	k("Head", "cloth2"):loft(CF(), { { -0.05, 0.3, 0.36, 0, -0.02 }, { 0.2, 0.3, 0.4, 0, -0.02 }, { 0.34, 0.31, 0.42 } }, { from = 190, to = 350, thick = 0.04, n = 18, ripples = 8, ripple = 0.03 })
end
function Helm.antlers(k, L)
	face(k, L)
	hairCap(k, true, 1.5)
	k("Head", "leather"):loft(CF(), { { 0.68, 0.4, 0.45, 0, 0.02 }, { 0.8, 0.39, 0.44, 0, 0.02 } })
	each(function(_, x)
		local b = k("Head", "bone")
		b:tube(CF(), { V3(0.26 * x, 0.86, 0), V3(0.5 * x, 1.2, 0.12), V3(0.62 * x, 1.6, 0.06), V3(0.5 * x, 2.0, -0.12) }, { 0.06, 0.05, 0.04, 0.008 })
		b:tube(CF(), { V3(0.5 * x, 1.2, 0.12), V3(0.8 * x, 1.32, 0), V3(0.98 * x, 1.58, -0.1) }, { 0.045, 0.035, 0.006 })
		b:tube(CF(), { V3(0.6 * x, 1.55, 0.07), V3(0.82 * x, 1.74, 0.1), V3(0.9 * x, 2.0, 0.06) }, { 0.038, 0.028, 0.006 })
		b:tube(CF(), { V3(0.38 * x, 1.04, 0.06), V3(0.3 * x, 1.24, -0.16), V3(0.3 * x, 1.44, -0.24) }, { 0.04, 0.03, 0.006 })
		braid(k, 0.3 * x, -0.16, 0.42, 1.3)
	end)
	-- bead veil and painted band across the eyes
	for i = -4, 4 do for j = 0, 4 do k("Head", j % 2 == 0 and "trim" or "glow"):ball(CF(i * 0.07, 0.66 - j * 0.05, -0.43 + math.abs(i) * 0.014), V3(0.035, 0.035, 0.035), { k = 4, n = 5 }) end end
	k("Head", "ink"):loft(CF(0, 0.5, 0), { { -0.04, 0.312, 0.386 }, { 0.04, 0.316, 0.392 } }, { from = 215, to = 325, thick = 0.02 })
end
function Helm.whale(k, L)
	face(k, L)
	k("Head", "hair"):loft(CF(0, 0, -0.04), { { -0.5, 0.05, 0.05, 0, -0.26 }, { -0.2, 0.2, 0.16, 0, -0.2 }, { 0.1, 0.28, 0.24, 0, -0.14 }, { 0.3, 0.29, 0.3, 0, -0.05 } }, { n = 26, ripples = 11, ripple = 0.08 })
	k("Head", "cloth"):loft(CF(), { { -0.18, 0.62, 0.6, 0, 0.12 }, { 0.2, 0.42, 0.47, 0, 0.05 }, { 0.65, 0.41, 0.47, 0, 0.02 }, { 0.95, 0.34, 0.4, 0, 0.02 }, { 1.12, 0.06, 0.08, 0, 0.02 } }, { from = -50, to = 230, thick = 0.05, n = 24 })
	-- upper half mask carved from whale jaw, teeth hanging from the brim
	k("Head", "bone"):loft(CF(0, 0, -0.02), { { 0.42, 0.33, 0.42 }, { 0.62, 0.36, 0.45 }, { 0.8, 0.36, 0.44 } }, { from = 202, to = 338, thick = 0.05, n = 18 })
	each(function(_, x) k("Head", "dark"):ball(CF(0.13 * x, 0.54, -0.44), V3(0.13, 0.07, 0.06)) end)
	for i = -3, 3 do k("Head", "bone"):loft(CF(i * 0.1, 0.8, -0.44 + math.abs(i) * 0.025) * A(math.pi, 0, 0), { { 0, 0.035, 0.03 }, { 0.16, 0.004, 0.004 } }, { n = 5 }) end
end
function Helm.kasa(k, L)
	face(k, L)
	hairCap(k, true, 0.7)
	-- wide lacquered travel hat, scorched at the rim
	k("Head", "wood"):loft(CF(0, 0.72, 0) * A(rad(-7), 0, 0), { { -0.03, 0.98, 0.98 }, { 0, 1.0, 1.0 }, { 0.22, 0.6, 0.6 }, { 0.44, 0.16, 0.16 }, { 0.5, 0.03, 0.03 } }, { n = 40, ripples = 20, ripple = 0.012 })
	k("Head", "cloth"):ring(CF(0, 0.7, 0) * A(rad(-7), 0, 0), 0.98, 0.028, 30)
	k("Head", "cloth"):loft(CF(), { { 0.02, 0.24, 0.32, 0, -0.03 }, { 0.2, 0.285, 0.4, 0, -0.02 }, { 0.36, 0.31, 0.43 } }, { from = 196, to = 344, thick = 0.04, n = 18 })
	each(function(_, x) k("Head", "rope"):tube(CF(), { V3(0.36 * x, 0.75, 0), V3(0.3 * x, 0.3, -0.16), V3(0, 0.04, -0.3) }, 0.018) end)
	k("Hips", "wood"):tube(CF(-0.55 * L.bulk, 0.2, -0.1) * A(rad(24), rad(8), rad(12)), { V3(0, 0.4, -0.3), V3(0, 0, 0.6), V3(0, -0.2, 1.9), V3(0, -0.18, 2.6) }, { 0.1, 0.1, 0.09, 0.07 }, { n = 8 })
	k("Hips", "glow"):loft(CF(0.6 * L.bulk, -0.35, 0.05), { { -0.18, 0.08, 0.08 }, { 0, 0.16, 0.16 }, { 0.18, 0.08, 0.08 } }, { n = 12 })
	k("Hips", "trim"):ring(CF(0.6 * L.bulk, -0.15, 0.05), 0.09, 0.025)
	k("Hips", "trim"):ring(CF(0.6 * L.bulk, -0.54, 0.05), 0.09, 0.025)
end
function Helm.crane(k, L)
	face(k, L)
	hairCap(k, true, 1.3)
	k("Head", "hair"):ball(CF(0, 1.08, 0.14), V3(0.5, 0.42, 0.46))
	k("Head", "cloth2"):ring(CF(0, 0.96, 0.12) * A(rad(20), 0, 0), 0.2, 0.05)
	-- folded paper crane: body, wings, neck
	local c = CF(0.2, 1.24, 0.02) * A(0, rad(-30), 0)
	k("Head", "cloth"):plate(c * A(0, 0, rad(38)) * A(rad(70), 0, 0), { { 0, -0.12 }, { 0.62, 0.1 }, { 0.1, 0.26 } }, 0.05)
	k("Head", "cloth"):plate(c * A(0, 0, rad(-38)) * A(rad(70), 0, 0), { { 0, -0.12 }, { -0.62, 0.1 }, { -0.1, 0.26 } }, 0.05)
	k("Head", "cloth"):tube(c, { V3(0, 0, -0.1), V3(0, 0.2, -0.32), V3(0, 0.36, -0.36), V3(0, 0.3, -0.52) }, { 0.06, 0.04, 0.035, 0.005 }, { n = 4 })
	each(function(_, x)
		k("Head", "trim"):tube(CF(0, 1.06, 0.14), { V3(0.12 * x, -0.04, 0), V3(0.62 * x, 0.2, 0.05) }, { 0.02, 0.035 })
		for i = 0, 3 do k("Head", "trim"):ball(CF(0.6 * x, 1.14 - i * 0.1, 0.19), V3(0.05, 0.05, 0.05), { k = 4, n = 6 }) end
		k("Head", "cloth2"):ball(CF(0.16 * x, 0.565, -0.36), V3(0.12, 0.03, 0.03))
	end)
end
function Helm.cage(k, L)
	face(k, L)
	local m = k("Head", "rust")
	k("Head", "metal"):loft(CF(), { { 0.78, 0.5, 0.52 }, { 0.9, 0.48, 0.5 }, { 1.12, 0.28, 0.3 }, { 1.2, 0.05, 0.05 } })
	m:ring(CF(0, 0.02, 0), 0.5, 0.05)
	m:ring(CF(0, 0.42, 0), 0.51, 0.035)
	for i = 1, 12 do
		local a = i / 12 * 2 * math.pi
		m:tube(CF(), { V3(math.cos(a) * 0.5, 0.02, math.sin(a) * 0.5), V3(math.cos(a) * 0.53, 0.42, math.sin(a) * 0.53), V3(math.cos(a) * 0.48, 0.82, math.sin(a) * 0.48) }, 0.032)
	end
	k("Head", "trim"):block(CF(0, 0.02, -0.54), V3(0.26, 0.28, 0.14))
	k("Head", "dark"):ball(CF(0, 0.04, -0.62), V3(0.06, 0.1, 0.04))
	k("Head", "hair"):loft(CF(0, 0, -0.06), { { -0.1, 0.16, 0.12, 0, -0.18 }, { 0.12, 0.25, 0.22, 0, -0.14 }, { 0.26, 0.28, 0.3, 0, -0.06 } }, { n = 24, ripples = 9, ripple = 0.09 })
	k("Hips", "metal"):ring(CF(0.62 * L.bulk, -0.1, -0.1) * A(0, 0, rad(90)), 0.22, 0.035)
	for i = 0, 3 do k("Hips", "trim"):tube(CF(0.62 * L.bulk, -0.3, -0.2 + i * 0.07), { V3(), V3(0.03, -0.3, 0), V3(0.03, -0.4, 0.05) }, { 0.025, 0.02, 0.03 }) end
end
function Helm.gale(k, L)
	face(k, L)
	hairCap(k, true, 1.7)
	local m = k("Head", "metal")
	m:loft(CF(), { { 0.64, 0.42, 0.47, 0, 0.01 }, { 0.85, 0.4, 0.45, 0, 0.01 }, { 1.04, 0.24, 0.28, 0, 0.02 }, { 1.12, 0.05, 0.05, 0, 0.02 } }, { n = 36, ripples = 12, ripple = 0.02 })
	for i = 0, 2 do k("Head", i % 2 == 0 and "metal" or "cloth"):loft(CF(0, 0, 0.02), { { 0.28 - i * 0.14 + 0.2, 0.46 + i * 0.05, 0.5 + i * 0.05 }, { 0.62 - i * 0.12, 0.43 + i * 0.03, 0.47 + i * 0.03 } }, { from = -18, to = 198, thick = 0.035, n = 22 }) end
	m:loft(CF(0, 0.64, 0) * A(rad(8), 0, 0), { { 0, 0.46, 0.6, 0, -0.02 }, { 0.05, 0.42, 0.47 } }, { from = 200, to = 340, thick = 0.04, n = 16 })
	-- wind spiral crest
	local pts, r = {}, {}
	for i = 0, 14 do
		local a, d = i * 0.52, 0.42 - i * 0.026
		pts[#pts + 1] = V3(math.cos(a) * d, 1.12 + math.sin(a) * d + 0.1, -0.42)
		r[#r + 1] = 0.045 - i * 0.0022
	end
	k("Head", "gold"):tube(CF(), pts, r)
end
function Helm.monkey(k, L)
	-- a proud simian face: heavy brow, short muzzle, whisker mane, golden circlet, pheasant plumes
	local s, h = k("Head", "skin"), k("Head", "hair")
	h:loft(CF(), { { 0.06, 0.24, 0.24, 0, 0.04 }, { 0.3, 0.38, 0.4, 0, 0.05 }, { 0.6, 0.4, 0.45, 0, 0.04 }, { 0.86, 0.33, 0.4, 0, 0.04 }, { 1.04, 0.12, 0.16, 0, 0.06 } }, { n = 40, ripples = 17, ripple = 0.05 })
	s:ball(CF(0, 0.54, -0.28), V3(0.54, 0.4, 0.32))
	s:ball(CF(0, 0.29, -0.36), V3(0.38, 0.3, 0.38))
	s:ball(CF(0, 0.66, -0.36), V3(0.5, 0.11, 0.2))
	s:ball(CF(0, 0.42, -0.5), V3(0.13, 0.09, 0.1))
	k("Head", "lip"):tube(CF(), { V3(-0.15, 0.27, -0.46), V3(0, 0.235, -0.555), V3(0.15, 0.27, -0.46) }, { 0.012, 0.02, 0.012 })
	each(function(_, x)
		k("Head", "gold"):ball(CF(0.125 * x, 0.56, -0.41), V3(0.11, 0.075, 0.08))
		k("Head", "dark"):ball(CF(0.125 * x, 0.56, -0.447), V3(0.04, 0.05, 0.03))
		s:ball(CF(0.42 * x, 0.52, 0), V3(0.12, 0.26, 0.2))
		h:loft(CF(0.3 * x, 0.3, -0.16) * A(0, 0, rad(-118 * x)), { { 0, 0.16, 0.18 }, { 0.2, 0.12, 0.13 }, { 0.42, 0.01, 0.01 } }, { n = 18, ripples = 7, ripple = 0.14 })
		h:tube(CF(), { V3(0.05 * x, 0.67, -0.46), V3(0.15 * x, 0.73, -0.44), V3(0.27 * x, 0.78, -0.3) }, { 0.02, 0.035, 0.008 })
		-- long pheasant feathers sweeping back
		k("Head", "cloth"):tube(CF(), { V3(0.16 * x, 0.94, -0.2), V3(0.36 * x, 1.7, 0.02), V3(0.62 * x, 2.3, 0.7), V3(0.8 * x, 2.1, 1.6) }, { 0.035, 0.05, 0.045, 0.008 })
		for i = 0, 6 do
			local u = i / 6
			k("Head", i % 2 == 0 and "gold" or "dark"):ball(CF((0.3 + u * 0.44) * x, 1.4 + math.sin(u * 2.4) * 0.92, -0.05 + u * u * 1.35), V3(0.12, 0.1, 0.14), { k = 4, n = 6 })
		end
	end)
	k("Head", "gold"):loft(CF(), { { 0.72, 0.415, 0.475, 0, 0.02 }, { 0.82, 0.4, 0.46, 0, 0.02 } }, { n = 26 })
	k("Head", "gold"):plate(CF(0, 0.92, -0.45), { { -0.24, -0.1 }, { 0.24, -0.1 }, { 0.15, 0.06 }, { 0.2, 0.2 }, { 0, 0.3 }, { -0.2, 0.2 }, { -0.15, 0.06 } }, 0.1, 0.03)
	k("Head", "ruby"):ball(CF(0, 0.92, -0.51), V3(0.12, 0.14, 0.07))
	-- tail
	k("Hips", "hair"):tube(CF(0, 0, 0.4), { V3(), V3(0.1, -0.3, 0.45), V3(0.35, -0.1, 0.95), V3(0.4, 0.5, 1.15), V3(0.15, 0.85, 1.0), V3(0.05, 0.75, 0.8) }, { 0.09, 0.085, 0.08, 0.075, 0.07, 0.04 }, { n = 9 })
end
function Helm.buns(k, L)
	face(k, L)
	hairCap(k, true, 0.8)
	each(function(_, x)
		k("Head", "hair"):ball(CF(0.3 * x, 1.02, 0.04), V3(0.36, 0.36, 0.36))
		k("Head", "gold"):ring(CF(0.26 * x, 0.92, 0.04) * A(0, 0, rad(-34 * x)), 0.14, 0.035)
		k("Head", "cloth"):tube(CF(), { V3(0.36 * x, 0.94, 0.12), V3(0.56 * x, 0.7, 0.4), V3(0.5 * x, 0.2, 0.62), V3(0.66 * x, -0.3, 0.72) }, { 0.03, 0.05, 0.055, 0.01 })
	end)
	k("Head", "gold"):loft(CF(), { { 0.7, 0.36, 0.425 }, { 0.76, 0.355, 0.42 } })
	k("Head", "cloth"):plate(CF(0, 0.73, -0.43), { { 0, -0.1 }, { 0.07, 0 }, { 0.12, 0.12 }, { 0, 0.2 }, { -0.12, 0.12 }, { -0.07, 0 } }, 0.05, 0.01)
	-- heaven ring slung across the back, fire wheels at the heels
	k("Chest", "gold"):ring(CF(0, 0.7, 0.62) * A(rad(80), 0, rad(20)), 0.72, 0.055, 24)
	each(function(s)
		k("Foot" .. s, "gold"):ring(CF(0, -0.1, 0.16) * A(0, 0, rad(90)), 0.27, 0.035, 16)
		for i = 1, 7 do k("Foot" .. s, "glow"):loft(CF(0, -0.1, 0.16) * A(rad(i * 51), 0, 0) * CF(0, 0.27, 0) * A(rad(40), 0, 0), { { 0, 0.03, 0.05 }, { 0.16, 0.004, 0.004 } }, { n = 5 }) end
	end)
end
function Helm.phoenix(k, L)
	face(k, L)
	hairCap(k, true, 1.6)
	k("Head", "hair"):ball(CF(0, 1.12, 0.08), V3(0.46, 0.56, 0.46))
	local g = k("Head", "gold")
	g:loft(CF(), { { 0.76, 0.37, 0.43, 0, 0.01 }, { 0.86, 0.36, 0.42, 0, 0.01 } })
	for i = -3, 3 do
		g:plate(CF(0, 0.84, 0) * A(0, rad(-i * 20), 0) * CF(0, 0.24 + (3 - math.abs(i)) * 0.07, -0.42) * A(rad(-10), 0, 0), { { 0, -0.26 - (3 - math.abs(i)) * 0.05 }, { 0.09, 0 }, { 0, 0.3 + (3 - math.abs(i)) * 0.08 }, { -0.09, 0 } }, 0.05, 0.01)
		k("Head", "jade"):ball(CF(0, 0.86, 0) * A(0, rad(-i * 20), 0) * CF(0, 0.08, -0.45), V3(0.07, 0.09, 0.05), { k = 4, n = 6 })
	end
	each(function(_, x)
		g:tube(CF(), { V3(0.3 * x, 0.9, 0.1), V3(0.72 * x, 1.12, 0.12), V3(1.0 * x, 1.0, 0.1) }, { 0.03, 0.035, 0.008 })
		for i = 0, 5 do k("Head", i % 2 == 0 and "gold" or "jade"):ball(CF(0.72 * x, 1.04 - i * 0.1, 0.12), V3(0.045, 0.07, 0.045), { k = 4, n = 6 }) end
		k("Head", "ruby"):ball(CF(0.17 * x, 0.565, -0.362), V3(0.11, 0.025, 0.03))
	end)
	k("Head", "ruby"):ball(CF(0, 0.7, -0.4), V3(0.05, 0.09, 0.03))
end
function Helm.bull(k, L)
	local s, h = k("Head", "skin"), k("Head", "hair")
	s:loft(CF(), { { -0.2, 0.36, 0.4, 0, 0.1 }, { 0.2, 0.38, 0.44, 0, 0.06 }, { 0.6, 0.4, 0.44, 0, 0.02 }, { 0.86, 0.32, 0.36, 0, 0.04 }, { 1.0, 0.1, 0.12, 0, 0.05 } }, { n = 20 })
	s:loft(CF(0, 0.42, -0.2) * A(rad(-112), 0, 0), { { 0, 0.32, 0.3 }, { 0.3, 0.27, 0.24 }, { 0.56, 0.27, 0.22 }, { 0.68, 0.18, 0.13 } }, { n = 18 })
	k("Head", "lip"):ball(CF(0, 0.2, -0.78), V3(0.42, 0.24, 0.16))
	each(function(_, x)
		k("Head", "dark"):ball(CF(0.11 * x, 0.23, -0.86), V3(0.09, 0.08, 0.06))
		k("Head", "ember"):ball(CF(0.24 * x, 0.6, -0.36), V3(0.12, 0.07, 0.1))
		s:ball(CF(0.22 * x, 0.69, -0.36), V3(0.28, 0.12, 0.2))
		s:loft(CF(0.4 * x, 0.62, 0.04) * A(0, 0, rad(-105 * x)), { { 0, 0.09, 0.07 }, { 0.2, 0.13, 0.06 }, { 0.42, 0.01, 0.01 } }, { n = 10 })
		k("Head", "bone"):tube(CF(), { V3(0.28 * x, 0.86, 0), V3(0.72 * x, 0.98, -0.02), V3(1.08 * x, 1.3, -0.16), V3(1.04 * x, 1.78, -0.36) }, { 0.15, 0.13, 0.09, 0.008 }, { n = 10 })
		for i = 0, 1 do k("Head", "gold"):ring(CF((0.46 + i * 0.2) * x, 0.92 + i * 0.05, 0) * A(0, 0, rad(-76 * x)), 0.155, 0.03) end
	end)
	h:loft(CF(0, 0, 0.05), { { -0.4, 0.42, 0.2, 0, 0.28 }, { 0.3, 0.36, 0.3, 0, 0.2 }, { 0.9, 0.24, 0.3, 0, 0.04 }, { 1.12, 0.05, 0.08, 0, -0.04 } }, { n = 34, ripples = 11, ripple = 0.12 })
	k("Head", "gold"):ring(CF(0, 0.1, -0.88) * A(rad(80), 0, 0), 0.13, 0.03)
end
function Helm.tricorn(k, L)
	face(k, L)
	hairCap(k, true, 1.2)
	local lt, t = k("Head", "leather"), k("Head", "trim")
	local hat = CF(0, 0.8, 0.02) * A(rad(-5), 0, rad(-4))
	lt:loft(hat, { { 0, 0.41, 0.47 }, { 0.2, 0.37, 0.42 }, { 0.34, 0.24, 0.28 }, { 0.38, 0.05, 0.05 } }, { n = 20 })
	-- three upturned brims
	for i = 0, 2 do
		local c = hat * A(0, rad(i * 120 + 180), 0)
		lt:loft(c, { { 0, 0.44, 0.5 }, { 0.1, 0.62, 0.7 }, { 0.34, 0.56, 0.62 } }, { from = 218, to = 322, thick = 0.035, n = 14 })
		t:loft(c, { { 0.31, 0.575, 0.64 }, { 0.36, 0.565, 0.63 } }, { from = 218, to = 322, thick = 0.05, n = 14 })
		lt:tube(c * A(0, rad(60), 0), { V3(0, 0.02, -0.42), V3(0, 0.1, -0.74), V3(0, 0.16, -0.86) }, { 0.06, 0.05, 0.01 })
	end
	-- crow feathers
	for i = 0, 2 do k("Head", "dark"):plate(hat * CF(-0.42, 0.42, 0.18 + i * 0.1) * A(rad(-30 - i * 14), rad(80), 0), { { 0, -0.3 }, { 0.09, 0.1 }, { 0, 0.62 }, { -0.09, 0.1 } }, 0.05, 0.01) end
	k("Head", "bone"):ball(hat * CF(0, 0.2, -0.52), V3(0.16, 0.17, 0.12))
	each(function(_, x)
		braid(k, 0.3 * x, -0.14, 0.45, 1.0)
		k("Head", "gold"):ring(CF(0.33 * x, 0.32, 0.02) * A(0, 0, rad(90)), 0.06, 0.014)
	end)
	k("Head", "ink"):tube(CF(), { V3(0.2, 0.66, -0.33), V3(0.17, 0.5, -0.37), V3(0.22, 0.34, -0.31) }, { 0.004, 0.014, 0.004 })
	-- crossed belts and powder horn
	k("Hips", "leather"):loft(CF(0, 0.08, 0) * A(0, 0, rad(-9)), { { 0, 0.66 * L.bulk, 0.48 * L.bulk }, { 0.13, 0.65 * L.bulk, 0.47 * L.bulk } })
	k("Hips", "bone"):tube(CF(0.6 * L.bulk, -0.05, -0.1), { V3(0, 0.12, -0.12), V3(0.06, -0.05, 0.02), V3(0.03, -0.06, 0.24), V3(0, 0.08, 0.4) }, { 0.09, 0.08, 0.05, 0.02 })
end
function Helm.faris(k, L)
	face(k, L)
	k("Head", "hair"):loft(CF(0, 0, -0.03), { { 0.0, 0.1, 0.08, 0, -0.24 }, { 0.14, 0.235, 0.2, 0, -0.15 }, { 0.3, 0.29, 0.3, 0, -0.06 } }, { n = 24, ripples = 9, ripple = 0.05 })
	-- fluted conical helm with nasal, turban wound around it, mail curtain
	k("Head", "metal"):loft(CF(), { { 0.62, 0.4, 0.45, 0, 0.02 }, { 0.85, 0.38, 0.43, 0, 0.02 }, { 1.12, 0.24, 0.27, 0, 0.02 }, { 1.42, 0.05, 0.05, 0, 0.02 }, { 1.62, 0.015, 0.015, 0, 0.02 } }, { n = 36, ripples = 12, ripple = 0.03 })
	k("Head", "gold"):ball(CF(0, 1.42, 0.02), V3(0.14, 0.12, 0.14))
	for i = 0, 3 do k("Head", i == 2 and "cloth2" or "cloth"):ring(CF(0, 0.68 + i * 0.075, 0.02) * A(rad(5 - i * 3), 0, rad(i % 2 * 12 - 6)), 0.44 - i * 0.02, 0.075, 22) end
	k("Head", "cloth"):tube(CF(), { V3(-0.2, 0.75, 0.42), V3(-0.3, 0.3, 0.56), V3(-0.24, -0.4, 0.62) }, { 0.07, 0.1, 0.03 })
	k("Head", "mail"):loft(CF(), { { -0.12, 0.5, 0.5, 0, 0.06 }, { 0.3, 0.4, 0.44, 0, 0.03 }, { 0.66, 0.39, 0.44, 0, 0.02 } }, { from = -32, to = 212, thick = 0.03, n = 24, ripples = 9, ripple = 0.03 })
	k("Head", "gold"):plate(CF(0, 0.54, -0.475), { { -0.025, -0.16 }, { 0, -0.22 }, { 0.025, -0.16 }, { 0.05, 0.16 }, { -0.05, 0.16 } }, 0.05, 0.02)
	k("Hips", "leather"):tube(CF(-0.6 * L.bulk, 0.15, 0) * A(rad(30), 0, rad(8)), { V3(0, 0.2, -0.3), V3(0, 0, 0.7), V3(0, 0.12, 1.9), V3(0, 0.4, 2.6) }, { 0.1, 0.1, 0.09, 0.05 }, { n = 8 })
end
function Helm.veil(k, L)
	face(k, L)
	k("Head", "cloth"):loft(CF(), { { -0.15, 0.5, 0.48, 0, 0.08 }, { 0.2, 0.4, 0.44, 0, 0.05 }, { 0.62, 0.4, 0.47, 0, 0.02 }, { 0.92, 0.34, 0.41, 0, 0.02 }, { 1.1, 0.07, 0.09, 0, 0.04 } }, { from = -52, to = 232, thick = 0.04, n = 28, ripples = 9, ripple = 0.03 })
	k("Head", "cloth2"):loft(CF(), { { -0.22, 0.3, 0.34, 0, -0.06 }, { 0.1, 0.29, 0.38, 0, -0.03 }, { 0.4, 0.33, 0.435 } }, { from = 194, to = 346, thick = 0.03, n = 24, ripples = 11, ripple = 0.03 })
	k("Head", "trim"):loft(CF(), { { 0.68, 0.41, 0.48, 0, 0.01 }, { 0.72, 0.41, 0.48, 0, 0.01 } }, { from = 200, to = 340, thick = 0.03, n = 18 })
	for i = -3, 3 do k("Head", "trim"):ball(CF(i * 0.08, 0.65 - (3 - math.abs(i)) * 0.01, -0.47 + math.abs(i) * 0.02), V3(0.045, 0.06, 0.03), { k = 4, n = 6 }) end
	each(function(_, x) k("Head", "dark"):tube(CF(), { V3(0.05 * x, 0.53, -0.375), V3(0.13 * x, 0.56, -0.37), V3(0.23 * x, 0.565, -0.32) }, { 0.008, 0.014, 0.004 }) end)
	-- jasmine sprig
	for i = 0, 4 do k("Head", "white"):ball(CF(-0.38, 0.72 + math.sin(i * 1.3) * 0.07, -0.12 + math.cos(i * 1.3) * 0.07), V3(0.05, 0.08, 0.08), { k = 4, n = 6 }) end
end
function Helm.oldsalt(k, L)
	face(k, L)
	local h = k("Head", "hair")
	h:loft(CF(0, 0, -0.04), { { -0.95, 0.06, 0.05, 0, -0.42 }, { -0.5, 0.26, 0.18, 0, -0.36 }, { -0.1, 0.34, 0.26, 0, -0.24 }, { 0.2, 0.34, 0.32, 0, -0.1 }, { 0.42, 0.33, 0.3, 0, 0.02 } }, { n = 34, ripples = 11, ripple = 0.1 })
	each(function(_, x) h:tube(CF(), { V3(0.02 * x, 0.32, -0.42), V3(0.16 * x, 0.3, -0.42), V3(0.34 * x, 0.18, -0.34) }, { 0.045, 0.055, 0.01 }) end)
	h:loft(CF(0, 0, 0.12), { { 0.3, 0.32, 0.26 }, { 0.6, 0.33, 0.28 }, { 0.76, 0.28, 0.24 } }, { from = 0, to = 180, thick = 0.03, n = 20, ripples = 9, ripple = 0.06 })
	-- knotted bandana, eye patch, clay pipe
	k("Head", "cloth2"):loft(CF(), { { 0.66, 0.345, 0.415, 0, 0.01 }, { 0.86, 0.33, 0.39, 0, 0.02 }, { 1.04, 0.09, 0.12, 0, 0.04 } }, { n = 24, ripples = 7, ripple = 0.015 })
	k("Head", "cloth2"):tube(CF(), { V3(0, 0.7, 0.42), V3(0.12, 0.5, 0.56), V3(0.1, 0.24, 0.58) }, { 0.05, 0.07, 0.015 })
	k("Head", "dark"):ball(CF(-0.13, 0.52, -0.36), V3(0.19, 0.15, 0.08))
	k("Head", "leather"):ring(CF(0, 0.58, 0) * A(rad(4), 0, rad(-14)), 0.37, 0.016, 20)
	k("Head", "bone"):tube(CF(), { V3(0.1, 0.25, -0.4), V3(0.14, 0.2, -0.66), V3(0.14, 0.3, -0.72) }, { 0.018, 0.022, 0.05 })
	k("Head", "glow"):ball(CF(0.14, 0.34, -0.72), V3(0.06, 0.04, 0.06), { k = 4, n = 6 })
	k("Chest", "rope"):ring(CF(0, 1.38, -0.02) * A(rad(10), 0, 0), 0.44, 0.07)
end

---------------------------------------------------------------- palette and assembly
local function rgb(t) return Color3.fromRGB(t[1], t[2], t[3]) end
local function palette(L, skin)
	local p = L.skins[skin] or L.skins[1]
	local cloth = rgb(p.cloth)
	return {
		cloth = { material = M.Fabric, color = cloth },
		cloth2 = { material = M.Fabric, color = rgb(p.cloth2) },
		metal = { material = M.Metal, color = rgb(p.metal), reflect = 0.06 },
		steel = { material = M.Metal, color = Color3.fromRGB(206, 210, 216), reflect = 0.14 },
		mail = { material = M.DiamondPlate, color = rgb(p.metal):Lerp(Color3.new(), 0.12), reflect = 0.02 },
		trim = { material = M.Metal, color = rgb(p.trim), reflect = 0.1 },
		gold = { material = M.Metal, color = Color3.fromRGB(232, 182, 84), reflect = 0.12 },
		leather = { material = M.Leather, color = rgb(p.leather) },
		wood = { material = M.Wood, color = Color3.fromRGB(96, 66, 44) },
		ironblack = { material = M.Metal, color = Color3.fromRGB(70, 70, 78), reflect = 0.08 },
		rust = { material = M.CorrodedMetal, color = Color3.fromRGB(128, 104, 88) },
		rope = { material = M.Fabric, color = Color3.fromRGB(168, 142, 100) },
		fur = { material = M.Fabric, color = rgb(L.fur or { 150, 134, 116 }) },
		tiger = { material = M.Fabric, color = Color3.fromRGB(214, 132, 46) },
		bone = { material = M.Limestone, color = Color3.fromRGB(226, 214, 190) },
		skin = { material = M.SmoothPlastic, color = rgb(L.skin or SKIN.fair) },
		lip = { material = M.SmoothPlastic, color = rgb(L.skin or SKIN.fair):Lerp(Color3.fromRGB(140, 50, 46), 0.5) },
		hair = { material = M.Fabric, color = rgb(L.hair or { 60, 42, 32 }) },
		dark = { material = M.SmoothPlastic, color = Color3.fromRGB(16, 15, 18) },
		white = { material = M.SmoothPlastic, color = Color3.fromRGB(236, 232, 224) },
		ink = { material = M.SmoothPlastic, color = Color3.fromRGB(44, 62, 82) },
		ruby = { material = M.Glass, color = Color3.fromRGB(200, 30, 40), reflect = 0.1 },
		jade = { material = M.Glass, color = Color3.fromRGB(60, 190, 130), reflect = 0.1 },
		ice = { material = M.Ice, color = Color3.fromRGB(170, 224, 240), transparency = 0.15 },
		glow = { material = M.Neon, color = rgb(L.glow or { 255, 170, 80 }), shadow = false },
		ember = { material = M.Neon, color = Color3.fromRGB(255, 80, 30), shadow = false },
	}
end

local cache, pending, recent = {}, {}, {}
Builder.CacheSize = 10 -- phones should not keep every hero in memory

local function assemble(heroId, skin)
	local L = assert(Looks[heroId], "no look for " .. heroId)
	local hero = Heroes.ById[heroId]
	local batches, order = {}, {}
	local function k(bone, key)
		local id = bone .. "/" .. key
		local g = batches[id]
		if not g then
			g = Forge.new()
			batches[id] = g
			order[#order + 1] = { bone = bone, key = key, g = g }
		end
		return g
	end
	body(k, L)
	Torso[L.torso](k, L)
	Pauld[L.pauld](k, L)
	;(Arms[L.arms] or Arms.wrap)(k, L)
	;(Legs[L.legs] or Legs.wrap)(k, L)
	Skirt[L.skirt](k, L)
	Cape[L.cape](k, L)
	Helm[L.helm](k, L)
	Weapons.Build[hero.weapon](function(key) return k("WeapR", key) end, function(key) return k("WeapL", key) end)

	local model = Instance.new("Model")
	model.Name = heroId
	local root = Instance.new("Part")
	root.Name, root.Size, root.Transparency = "Root", V3(0.2, 0.2, 0.2), 1
	root.Anchored, root.CanCollide, root.CanQuery, root.CanTouch = true, false, false, false
	root.Parent = model
	model.PrimaryPart = root
	for _, name in Builder.Bones do
		local b = Instance.new("Part")
		b.Name, b.Size, b.Transparency = name, V3(0.1, 0.1, 0.1), 1
		b.CanCollide, b.CanQuery, b.CanTouch, b.Massless, b.CastShadow = false, false, false, true, false
		b.Parent = model
		local w = Instance.new("Weld")
		w.Name, w.Part0, w.Part1 = name, root, b
		w.Parent = root
	end
	local pal = palette(L, skin)
	local scale = L.scale or 1
	-- mesh parts are made asynchronously, so all pieces are requested together
	local left = #order
	for _, e in order do
		task.spawn(function()
		if scale ~= 1 then
			for i, p in e.g.v do e.g.v[i] = p * scale end
			for _, p in e.g.prims do p.cf, p.size = CF(p.cf.Position * scale) * p.cf.Rotation, p.size * scale end
		end
		for _, piece in e.g:bake(assert(pal[e.key], "no material " .. e.key)) do
			local part, off = piece[1], piece[2]
			part.Name = e.key
			local w = Instance.new("Weld")
			w.Part0, w.Part1, w.C0 = model[e.bone], part, off
			w.Parent = part
			part.Parent = model
		end
		left = left - 1
		end)
	end
	local t0 = os.clock()
	while left > 0 and os.clock() - t0 < 12 do task.wait() end
	model:SetAttribute("Scale", scale)
	model:SetAttribute("Hero", heroId)
	return model
end

-- Finished heroes are cached and cloned, so a second copy costs almost nothing.
function Builder.build(heroId, skin)
	skin = skin or 1
	local key = heroId .. ":" .. skin .. ":" .. Forge.Segments
	while pending[key] do task.wait() end -- someone else is already building this one
	if not cache[key] then
		pending[key] = true
		local ok, made = pcall(assemble, heroId, skin)
		pending[key] = nil
		if not ok then error(made, 0) end
		cache[key] = made
		recent[#recent + 1] = key
		if #recent > Builder.CacheSize then
			local old = table.remove(recent, 1)
			if cache[old] then cache[old]:Destroy() end
			cache[old] = nil
		end
	end
	return cache[key]:Clone()
end

function Builder.clearCache()
	for _, m in cache do m:Destroy() end
	table.clear(cache)
	table.clear(recent)
end

return Builder
