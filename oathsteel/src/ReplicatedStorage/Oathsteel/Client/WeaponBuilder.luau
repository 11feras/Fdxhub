-- OATHSTEEL: twenty original weapons. Weapon space: the main hand grips the origin, +Y runs to the
-- tip, -Z is the cutting edge. R draws on the right-hand bone, L on the left-hand bone.
-- grip.hands 2 = left hand holds the same shaft at `off` studs along it.
local V3, CF, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local W = {}

W.Grip = {
	-- off: where the left hand sits; len, tail: how far the weapon reaches past the hand and behind it; fat: how thick its head is
	bellmaul = { class = "heavy2", off = -1.0, len = 4.0, tail = 2.0, fat = 0.55 },
	swordcenser = { class = "offhand", len = 3.45, tail = 0.65 },
	gateshield = { class = "shield", len = 2.55, tail = 0.6 },
	longsword = { class = "sword2", off = -0.62, len = 4.15, tail = 1.35 },
	iceaxe = { class = "heavy2", off = -1.1, len = 3.8, tail = 2.0, fat = 0.2 },
	picks = { class = "dual", len = 2.0, tail = 1.1 },
	runestaff = { class = "pole", off = 1.7, len = 4.2, tail = 3.0, fat = 0.2 },
	harpoon = { class = "pole", off = 1.8, len = 5.0, tail = 2.65 },
	katana = { class = "sword2", off = -0.6, len = 3.85, tail = 2.0 },
	umbrella = { class = "sword1", len = 4.15, tail = 1.0 },
	mancatcher = { class = "pole", off = 1.8, len = 4.7, tail = 2.6, fat = 0.18 },
	nagamaki = { class = "sword2", off = -1.1, len = 4.25, tail = 3.05 },
	ruyi = { class = "pole", off = 1.6, len = 2.95, tail = 2.95, fat = 0.16 },
	firespear = { class = "pole", off = 1.7, len = 5.2, tail = 2.85 },
	fans = { class = "dual", len = 1.9, tail = 1.1 },
	trident = { class = "pole", off = 1.8, len = 5.0, tail = 2.95, fat = 0.2 },
	cutlasspistol = { class = "offhand", len = 3.15, tail = 0.6 },
	saifshield = { class = "shield", len = 3.5, tail = 1.1 },
	khanjars = { class = "dual", len = 1.8, tail = 1.05 },
	anchor = { class = "heavy2", off = -1.0, len = 3.9, tail = 1.8, fat = 0.3 },
}

-- diamond section blade; curve bends the tip toward the back edge (+Z)
local function blade(g, cf, y0, len, w, th, curve, belly)
	local r, n = {}, 9
	for i = 0, n do
		local u = i / n
		local taper = u < 0.8 and 1 + (belly or 0) * math.sin(u / 0.8 * math.pi) - u * 0.18 or math.max(0.03, (1 - u) / 0.2 * 0.86)
		r[#r + 1] = { y0 + len * u, th / 2 * (1 - u * 0.4), w / 2 * taper, 0, (curve or 0) * u * u }
	end
	g:loft(cf, r, { n = 4, flat = true })
end
local function shaft(g, a, b, r)
	g:tube(CF(), { V3(0, a, 0), V3(0, (a + b) / 2, 0), V3(0, b, 0) }, { r * 0.92, r, r * 0.95 }, { n = 8 })
end
local function wraps(g, a, b, r, count)
	for i = 0, count - 1 do g:ring(CF(0, a + (b - a) * i / math.max(1, count - 1), 0) * A(rad(12), 0, 0), r, r * 0.28, 9) end
end
local function chain(g, from, to, links, sag)
	for i = 0, links do
		local u = i / links
		local p = from:Lerp(to, u) - V3(0, math.sin(u * math.pi) * (sag or 0), 0)
		g:ring(CF(p) * A(i % 2 * math.pi / 2, 0, math.pi / 2), 0.09, 0.028, 8)
	end
end

W.Build = {}
local B = W.Build

function B.bellmaul(R)
	shaft(R("wood"), -1.7, 3.1, 0.085)
	wraps(R("leather"), -1.5, 0.5, 0.1, 10)
	local m, t = R("metal"), R("trim")
	-- the head is a cracked temple bell lying across the haft
	for _, s in { 1, -1 } do
		m:loft(CF(0, 3.1, 0) * A(rad(90 * s), 0, 0), { { 0, 0.3, 0.3 }, { 0.25, 0.42, 0.42 }, { 0.6, 0.46, 0.46 }, { 0.85, 0.56, 0.56 }, { 0.95, 0.62, 0.62 }, { 0.98, 0.5, 0.5 } })
		t:ring(CF(0, 3.1, -0.62 * s) * A(rad(90), 0, 0), 0.49, 0.045)
		t:ring(CF(0, 3.1, -0.9 * s) * A(rad(90), 0, 0), 0.6, 0.05)
	end
	t:loft(CF(0, 3.4, 0), { { 0, 0.16, 0.16 }, { 0.3, 0.1, 0.1 }, { 0.75, 0.02, 0.02 } })
	t:ball(CF(0, -1.8, 0), V3(0.3, 0.3, 0.3))
end
function B.swordcenser(R, L)
	blade(R("steel"), CF(), 0.35, 3.1, 0.34, 0.1)
	shaft(R("leather"), -0.42, 0.3, 0.075)
	R("trim"):tube(CF(0, 0.33, 0), { V3(0, 0.08, -0.62), V3(0, 0, -0.3), V3(0, 0, 0.3), V3(0, 0.08, 0.62) }, { 0.05, 0.07, 0.07, 0.05 })
	R("trim"):ball(CF(0, -0.5, 0), V3(0.22, 0.24, 0.22))
	chain(L("metal"), V3(0, 0, 0), V3(0, -1.5, 0), 9)
	local m = L("trim")
	m:loft(CF(0, -2.1, 0), { { 0, 0.12, 0.12 }, { 0.12, 0.3, 0.3 }, { 0.2, 0.33, 0.33 } }, { n = 8, flat = true })
	m:loft(CF(0, -1.75, 0), { { 0, 0.33, 0.33 }, { 0.12, 0.28, 0.28 }, { 0.36, 0.05, 0.05 } }, { n = 8, flat = true })
	for i = 1, 6 do
		local a = i / 6 * 2 * math.pi
		m:tube(CF(), { V3(math.cos(a) * 0.29, -1.92, math.sin(a) * 0.29), V3(math.cos(a) * 0.29, -1.74, math.sin(a) * 0.29) }, 0.03)
	end
	L("glow"):ball(CF(0, -1.82, 0), V3(0.36, 0.36, 0.36))
end
function B.gateshield(R, L)
	blade(R("steel"), CF(), 0.3, 2.2, 0.42, 0.13)
	shaft(R("leather"), -0.4, 0.28, 0.08)
	R("metal"):block(CF(0, 0.3, 0), V3(0.16, 0.14, 0.8))
	R("metal"):ball(CF(0, -0.46, 0), V3(0.24, 0.24, 0.24))
	-- shield: a fortress wicket with a real grille, facing -Z
	L("wood"):block(CF(0, 0, -0.25), V3(1.9, 3.5, 0.16))
	local m, t = L("metal"), L("trim")
	for x = -2, 2 do m:tube(CF(x * 0.38, 0, -0.42), { V3(0, -1.95, 0), V3(0, -1.6, 0), V3(0, 1.55, 0) }, { 0.01, 0.07, 0.07 }) end
	for y = -1, 1 do m:tube(CF(0, y * 0.95, -0.42), { V3(-0.98, 0, 0), V3(0.98, 0, 0) }, 0.07) end
	for x = -1, 1, 2 do
		for y = -1, 1, 2 do t:ball(CF(x * 0.86, y * 1.6, -0.36), V3(0.2, 0.2, 0.14)) end
		m:block(CF(x * 0.95, 0, -0.27), V3(0.14, 3.56, 0.24))
	end
	m:block(CF(0, 1.76, -0.27), V3(2.0, 0.14, 0.24))
	m:block(CF(0, -1.76, -0.27), V3(2.0, 0.14, 0.24))
	t:loft(CF(0, 0, -0.46) * A(rad(-90), 0, 0), { { 0, 0.3, 0.3 }, { 0.12, 0.22, 0.22 }, { 0.2, 0.04, 0.04 } })
end
function B.longsword(R)
	blade(R("steel"), CF(), 0.35, 3.85, 0.32, 0.1)
	shaft(R("leather"), -0.95, 0.3, 0.075)
	wraps(R("trim"), -0.85, 0.2, 0.08, 4)
	-- downswept quillons that double as a hammer head when reversed
	R("metal"):tube(CF(0, 0.33, 0), { V3(0, 0.16, -0.78), V3(0, 0.02, -0.4), V3(0, 0, 0), V3(0, 0.02, 0.4), V3(0, 0.16, 0.78) }, { 0.09, 0.06, 0.08, 0.06, 0.09 })
	R("trim"):loft(CF(0, -1.12, 0), { { -0.18, 0.06, 0.06 }, { -0.08, 0.15, 0.17 }, { 0.08, 0.15, 0.17 }, { 0.18, 0.07, 0.07 } }, { n = 8, flat = true })
end
function B.iceaxe(R)
	shaft(R("wood"), -1.8, 3.5, 0.09)
	wraps(R("leather"), -1.6, 0.6, 0.1, 12)
	local s = R("steel")
	-- bearded blade shaped like a calving glacier
	s:plate(CF(0, 3.0, -0.75) * A(0, rad(90), 0), { { -0.75, 0.42 }, { -0.75, -0.2 }, { -0.1, -0.5 }, { 0.55, -1.45 }, { 0.95, -0.7 }, { 1.05, 0.1 }, { 0.85, 0.95 }, { 0.45, 1.25 }, { -0.1, 0.55 } }, 0.2)
	s:plate(CF(0, 3.0, 0.45) * A(0, rad(90), 0), { { 0.42, 0.25 }, { 0.42, -0.25 }, { -0.75, -0.42 } }, 0.24)
	R("ice"):loft(CF(0, 3.05, -1.35) * A(rad(-90), 0, 0), { { -0.3, 0.13, 0.5 }, { 0, 0.15, 0.6 }, { 0.3, 0.06, 0.3 } }, { n = 5, flat = true })
	R("metal"):block(CF(0, 3.0, 0), V3(0.3, 0.8, 0.36))
	R("metal"):loft(CF(0, 3.45, 0), { { 0, 0.1, 0.1 }, { 0.55, 0.01, 0.01 } }, { n = 4, flat = true })
end
local function pick(G)
	shaft(G("wood"), -0.5, 1.75, 0.07)
	wraps(G("leather"), -0.4, 0.35, 0.08, 6)
	G("steel"):tube(CF(0, 1.7, 0), { V3(0, -0.35, -1.0), V3(0, -0.02, -0.66), V3(0, 0.1, -0.25), V3(0, 0.08, 0.12), V3(0, 0.1, 0.42) }, { 0.012, 0.055, 0.085, 0.09, 0.05 }, { n = 5 })
	G("metal"):block(CF(0, 1.76, 0), V3(0.2, 0.3, 0.24))
	G("bone"):ring(CF(0, -0.6, 0) * A(0, 0, rad(90)), 0.12, 0.03)
end
function B.picks(R, L) pick(R) pick(L) end
function B.runestaff(R)
	R("wood"):tube(CF(), { V3(0, -2.6, 0), V3(0.05, -1.2, 0), V3(-0.04, 0.4, 0.03), V3(0.05, 1.8, 0), V3(0, 3.0, 0) }, { 0.06, 0.085, 0.08, 0.09, 0.1 }, { n = 8 })
	local m = R("metal")
	-- split iron crescent holding a rune stone
	m:tube(CF(0, 3.45, 0), { V3(0, -0.5, 0), V3(0, -0.35, -0.42), V3(0, 0.1, -0.56), V3(0, 0.62, -0.3) }, { 0.09, 0.08, 0.06, 0.01 })
	m:tube(CF(0, 3.45, 0), { V3(0, -0.5, 0), V3(0, -0.35, 0.42), V3(0, 0.1, 0.56), V3(0, 0.62, 0.3) }, { 0.09, 0.08, 0.06, 0.01 })
	R("glow"):loft(CF(0, 3.5, 0), { { -0.3, 0.02, 0.02 }, { 0, 0.16, 0.2 }, { 0.36, 0.02, 0.02 } }, { n = 5, flat = true })
	for i = 0, 3 do R("bone"):tube(CF(), { V3(0.1, 2.7 - i * 0.12, 0), V3(0.16, 2.3 - i * 0.2, 0.05 * i) }, { 0.03, 0.015 }) end
	blade(R("steel"), CF(0, -2.5, 0) * A(rad(180), 0, 0), 0, 0.7, 0.2, 0.08)
end
function B.harpoon(R)
	shaft(R("wood"), -2.4, 3.4, 0.08)
	wraps(R("rope"), -0.5, 0.5, 0.09, 9)
	wraps(R("rope"), 1.4, 2.1, 0.09, 7)
	local s = R("steel")
	s:loft(CF(0, 3.4, 0), { { 0, 0.09, 0.09 }, { 0.5, 0.07, 0.1 }, { 1.2, 0.01, 0.01 } }, { n = 4, flat = true })
	for _, d in { 1, -1 } do s:plate(CF(0, 3.95, 0.16 * d) * A(0, rad(90 * d), 0), { { -0.12, 0.35 }, { -0.1, -0.1 }, { 0.42, -0.42 } }, 0.1) end
	R("metal"):ring(CF(0, -2.35, 0) * A(0, 0, rad(90)), 0.16, 0.04)
	chain(R("metal"), V3(0, -2.5, 0), V3(0.3, -1.0, 0.35), 9, 0.4)
end
function B.katana(R, L)
	blade(R("steel"), CF(), 0.28, 3.5, 0.24, 0.085, 0.42)
	shaft(R("cloth2"), -0.95, 0.22, 0.07)
	wraps(R("trim"), -0.85, 0.12, 0.075, 8)
	R("trim"):loft(CF(0, 0.24, 0), { { -0.03, 0.26, 0.3 }, { 0.03, 0.26, 0.3 } }, { n = 8, flat = true })
	-- ember cord and a tiny lantern on the pommel
	R("rope"):tube(CF(), { V3(0, -0.95, 0), V3(0.08, -1.25, 0.06), V3(0.1, -1.5, 0.1) }, 0.02)
	R("glow"):ball(CF(0.1, -1.62, 0.1), V3(0.18, 0.24, 0.18))
end
function B.umbrella(R, L)
	shaft(R("wood"), -0.5, 3.4, 0.055)
	shaft(R("leather"), -0.55, 0.3, 0.075)
	blade(R("steel"), CF(), 3.3, 0.75, 0.16, 0.1)
	-- closed canopy: pleated oil paper with a steel rib in every fold
	R("cloth"):loft(CF(), { { 0.75, 0.24, 0.24 }, { 1.4, 0.3, 0.3 }, { 2.6, 0.17, 0.17 }, { 3.3, 0.05, 0.05 } }, { n = 24, ripples = 8, ripple = 0.22 })
	for i = 1, 8 do
		local a = i / 8 * 2 * math.pi
		local c, s = math.cos(a), math.sin(a)
		R("steel"):tube(CF(), { V3(c * 0.3, 0.62, s * 0.3), V3(c * 0.37, 1.4, s * 0.37), V3(c * 0.06, 3.3, s * 0.06) }, { 0.012, 0.03, 0.02 }, { n = 5 })
	end
	R("trim"):ring(CF(0, 1.4, 0), 0.32, 0.03)
	-- open canopy lives on the left bone and is shown only while the canopy is open
	local c = CF(0, 0.2, -0.9) * A(rad(-90), 0, 0)
	L("cloth"):loft(c, { { -0.55, 1.75, 1.75 }, { -0.1, 1.2, 1.2 }, { 0.12, 0.55, 0.55 }, { 0.2, 0.05, 0.05 } }, { from = 0, to = 360, thick = 0.03, n = 32, ripples = 8, ripple = 0.03 })
	for i = 1, 8 do
		local q = i / 8 * 2 * math.pi
		L("steel"):tube(c, { V3(math.cos(q) * 1.95, -0.68, math.sin(q) * 1.95), V3(math.cos(q) * 1.2, -0.06, math.sin(q) * 1.2), V3(0, 0.24, 0) }, { 0.008, 0.035, 0.03 }, { n = 5 })
	end
end
function B.mancatcher(R)
	shaft(R("wood"), -2.4, 3.4, 0.095)
	wraps(R("metal"), -1.8, 2.8, 0.11, 6)
	local m = R("metal")
	for _, s in { 1, -1 } do
		m:tube(CF(0, 3.4, 0), { V3(0, -0.1, 0), V3(0, 0.25, 0.55 * s), V3(0, 0.85, 0.72 * s), V3(0, 1.35, 0.42 * s), V3(0, 1.5, 0.18 * s) }, { 0.12, 0.1, 0.085, 0.07, 0.02 })
		for i = 0, 2 do R("steel"):loft(CF(0, 3.85 + i * 0.32, (0.66 - i * 0.05) * s) * A(rad(-90 * s), 0, 0), { { 0, 0.05, 0.05 }, { 0.3, 0.005, 0.005 } }, { n = 4, flat = true }) end
	end
	chain(m, V3(0, 3.0, 0.12), V3(0, 2.0, 0.2), 6, 0.3)
end
function B.nagamaki(R)
	blade(R("steel"), CF(), 0.75, 3.5, 0.34, 0.1, 0.5, 0.08)
	shaft(R("wood"), -1.7, 0.7, 0.085)
	wraps(R("cloth"), -1.55, 0.55, 0.09, 16)
	R("trim"):loft(CF(0, 0.72, 0), { { -0.035, 0.24, 0.32 }, { 0.035, 0.24, 0.32 } }, { n = 6, flat = true })
	R("cloth"):loft(CF(0, -1.75, 0) * A(rad(180), 0, 0), { { 0, 0.06, 0.06 }, { 0.3, 0.09, 0.05 }, { 1.0, 0.13, 0.02, 0.1 } }, { n = 8 })
end
function B.ruyi(R)
	shaft(R("ironblack"), -2.6, 2.6, 0.12)
	local t = R("gold")
	for _, s in { 1, -1 } do
		t:loft(CF(0, 2.45 * s, 0) * (s < 0 and A(math.pi, 0, 0) or CF()), { { -0.5, 0.13, 0.13 }, { -0.42, 0.17, 0.17 }, { -0.3, 0.15, 0.15 }, { 0.3, 0.15, 0.15 }, { 0.42, 0.18, 0.18 }, { 0.5, 0.1, 0.1 } })
		for i = 0, 2 do t:ring(CF(0, (1.75 - i * 0.16) * s, 0), 0.125, 0.03) end
	end
	-- cloud scroll inlay
	for i = 0, 7 do
		local a = i * 0.9
		t:ball(CF(math.cos(a) * 0.11, -1.2 + i * 0.32, math.sin(a) * 0.11), V3(0.08, 0.2, 0.08), { k = 4, n = 6 })
	end
end
function B.firespear(R)
	shaft(R("wood"), -2.5, 3.2, 0.08)
	wraps(R("gold"), -2.2, 2.9, 0.09, 5)
	-- flame shaped head
	R("steel"):plate(CF(0, 3.9, 0) * A(0, rad(90), 0), { { 0, -0.7 }, { 0.32, -0.35 }, { 0.2, -0.05 }, { 0.36, 0.3 }, { 0.12, 0.42 }, { 0, 1.15 }, { -0.2, 0.55 }, { -0.36, 0.2 }, { -0.18, 0 }, { -0.32, -0.4 } }, 0.16)
	R("gold"):loft(CF(0, 3.1, 0), { { 0, 0.1, 0.1 }, { 0.12, 0.2, 0.2 }, { 0.3, 0.08, 0.08 } }, { n = 8 })
	R("cloth"):loft(CF(0, 2.6, 0), { { 0, 0.3, 0.3 }, { 0.35, 0.2, 0.2 }, { 0.55, 0.08, 0.08 } }, { n = 24, ripples = 12, ripple = 0.25 })
	R("glow"):ball(CF(0, 3.85, 0), V3(0.12, 0.5, 0.2))
end
local function fan(G)
	-- opened iron fan: ribs and overlapping leaves in the edge plane
	for i = -4, 4 do
		local a = rad(i * 15)
		local leaf = CF(0, 0, 0) * A(a, 0, 0)
		G("steel"):plate(leaf * CF(0.012 * i, 1.35, 0) * A(0, rad(90), 0), { { -0.07, -1.0 }, { 0.07, -1.0 }, { 0.24, 0.35 }, { 0, 0.62 }, { -0.24, 0.35 } }, 0.05, 0.012)
		G("cloth"):plate(leaf * CF(0.02 + 0.012 * i, 1.1, 0) * A(0, rad(90), 0), { { -0.05, -0.4 }, { 0.05, -0.4 }, { 0.19, 0.4 }, { -0.19, 0.4 } }, 0.05, 0.02)
	end
	G("gold"):ring(CF(0, 0.32, 0) * A(0, 0, rad(90)), 0.1, 0.05)
	shaft(G("leather"), -0.3, 0.35, 0.07)
	G("cloth"):tube(CF(), { V3(0, -0.3, 0), V3(0.04, -0.7, 0.06), V3(0, -1.1, 0.12) }, { 0.03, 0.06, 0.015 })
end
function B.fans(R, L) fan(R) fan(L) end
function B.trident(R)
	shaft(R("wood"), -2.6, 3.2, 0.12)
	wraps(R("gold"), -2.3, 2.9, 0.13, 5)
	local s = R("steel")
	blade(s, CF(0, 3.2, 0), 0, 1.6, 0.3, 0.16)
	for _, d in { 1, -1 } do s:tube(CF(0, 3.25, 0), { V3(0, 0, 0), V3(0, 0.12, 0.45 * d), V3(0, 0.55, 0.72 * d), V3(0, 1.35, 0.6 * d) }, { 0.12, 0.11, 0.09, 0.01 }, { n = 5 }) end
	R("gold"):ball(CF(0, 3.2, 0), V3(0.42, 0.36, 0.42))
	for i = -1, 1, 2 do R("metal"):ring(CF(0, 3.0, 0.24 * i) * A(0, 0, rad(90)), 0.15, 0.035) end
end
function B.cutlasspistol(R, L)
	blade(R("steel"), CF(), 0.3, 2.9, 0.4, 0.1, 0.4, 0.12)
	shaft(R("leather"), -0.45, 0.28, 0.075)
	-- basket guard shaped like a crow wing
	for i = -1, 1 do R("trim"):tube(CF(), { V3(0.05 * i, 0.3, -0.12), V3(0.2 * i, 0.22, -0.42), V3(0.18 * i, -0.15, -0.44), V3(0.03 * i, -0.5, -0.08) }, { 0.05, 0.045, 0.04, 0.03 }) end
	-- flintlock: barrel along +Y so that aiming works like a blade
	local w = L("wood")
	w:tube(CF(), { V3(0, -0.35, 0.22), V3(0, -0.12, 0.1), V3(0, 0.15, 0), V3(0, 0.95, 0) }, { 0.12, 0.1, 0.1, 0.075 })
	L("ironblack"):tube(CF(0, 0, -0.07), { V3(0, 0.12, 0), V3(0, 1.3, 0), V3(0, 1.42, 0) }, { 0.075, 0.06, 0.08 }, { n = 8 })
	L("trim"):ball(CF(0, -0.4, 0.25), V3(0.28, 0.2, 0.28))
	L("metal"):plate(CF(0.1, 0.18, -0.1) * A(0, rad(90), 0), { { -0.05, -0.15 }, { 0.12, 0 }, { 0.2, 0.22 }, { 0.02, 0.12 } }, 0.06, 0.03)
	L("trim"):ring(CF(0, 0.02, 0.16) * A(0, 0, rad(90)), 0.12, 0.018)
	L("trim"):ring(CF(0, 0.85, -0.03), 0.1, 0.022)
end
function B.saifshield(R, L)
	blade(R("steel"), CF(), 0.3, 3.2, 0.27, 0.09, 0.72, 0.05)
	shaft(R("leather"), -0.42, 0.28, 0.07)
	R("gold"):tube(CF(0, 0.3, 0), { V3(0, -0.12, -0.42), V3(0, 0.02, -0.2), V3(0, 0.02, 0.2), V3(0, 0.12, 0.42) }, { 0.06, 0.045, 0.045, 0.06 })
	R("gold"):tube(CF(0, -0.4, 0), { V3(0, -0.02, 0), V3(0, -0.16, -0.14) }, { 0.08, 0.06 })
	-- daraqa: domed hide shield with four bosses and a braided rim
	local dome = CF(0, 0, -0.18) * A(rad(-90), 0, 0)
	L("leather"):loft(dome, { { -0.08, 1.15, 1.15 }, { 0.06, 1.1, 1.1 }, { 0.22, 0.75, 0.75 }, { 0.32, 0.3, 0.3 }, { 0.34, 0.05, 0.05 } }, { n = 20 })
	L("gold"):ring(dome * CF(0, -0.02, 0), 1.14, 0.055, 20)
	for i = 1, 4 do
		local a = i * math.pi / 2 + math.pi / 4
		L("gold"):loft(dome * CF(math.cos(a) * 0.55, 0.22, math.sin(a) * 0.55), { { 0, 0.15, 0.15 }, { 0.1, 0.1, 0.1 }, { 0.16, 0.02, 0.02 } })
	end
	L("cloth"):loft(CF(0, -1.1, -0.12) * A(math.pi, 0, 0), { { 0, 0.05, 0.05 }, { 0.6, 0.1, 0.06 } }, { n = 8 })
end
local function khanjar(G)
	local r = {}
	for i = 0, 8 do
		local u = i / 8
		r[#r + 1] = { 0.2 + 1.45 * u, 0.05 * (1 - u * 0.6), 0.15 * (1 - u ^ 2.4) + 0.01, 0, -0.55 * u * u }
	end
	G("steel"):loft(CF(), r, { n = 4, flat = true })
	G("bone"):loft(CF(), { { -0.45, 0.13, 0.17 }, { -0.3, 0.07, 0.09 }, { 0.05, 0.07, 0.08 }, { 0.2, 0.11, 0.18 } })
	G("trim"):ring(CF(0, 0.2, 0), 0.14, 0.03)
	G("glow"):ball(CF(0, -0.47, 0), V3(0.12, 0.1, 0.12), { k = 4, n = 6 })
end
function B.khanjars(R, L) khanjar(R) khanjar(L) end
function B.anchor(R)
	local m = R("rust")
	shaft(m, -1.4, 3.3, 0.13)
	m:tube(CF(0, 3.2, 0), { V3(0, -0.5, -1.35), V3(0, -0.02, -1.0), V3(0, 0.24, -0.45), V3(0, 0.3, 0), V3(0, 0.24, 0.45), V3(0, -0.02, 1.0), V3(0, -0.5, 1.35) }, { 0.05, 0.14, 0.19, 0.22, 0.19, 0.14, 0.05 })
	for _, d in { 1, -1 } do m:plate(CF(0, 2.78, 1.2 * d) * A(rad(-28 * d), 0, 0), { { -0.34, -0.12 }, { 0.34, -0.12 }, { 0.16, 0.34 }, { 0, 0.55 }, { -0.16, 0.34 } }, 0.16, 0.03) end
	R("wood"):tube(CF(0, -0.95, 0), { V3(-0.7, 0, 0), V3(0, 0, 0), V3(0.7, 0, 0) }, { 0.07, 0.11, 0.07 })
	m:ring(CF(0, -1.6, 0) * A(0, 0, rad(90)), 0.2, 0.05)
	wraps(R("rope"), -0.6, 0.7, 0.15, 9)
	chain(R("metal"), V3(0, -1.8, 0), V3(0.2, 0.9, 0.5), 14, 0.7)
	for i = 0, 5 do R("bone"):ball(CF(0.12 * (i % 2 * 2 - 1), 1.2 + i * 0.33, 0.06), V3(0.14, 0.12, 0.14), { k = 4, n = 6 }) end
end

return W
