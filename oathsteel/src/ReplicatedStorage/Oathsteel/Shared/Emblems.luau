-- OATHSTEEL emblems: our own signs, drawn once as strokes and used on banners, on the arena floor, in
-- the menu and in the published icon. Each stroke is { x1, y1, x2, y2, weight } inside a -1..1 square.
local function path(out, w, ...)
	local p = { ... }
	for i = 1, #p - 3, 2 do out[#out + 1] = { p[i], p[i + 1], p[i + 2], p[i + 3], w } end
	return out
end
local E = {}

-- the oath: three blades, one for each guard, bound together by a single band
E.Oath = path({}, 1.1, 0, 0.98, 0, -0.9)
path(E.Oath, 1.1, -0.74, 0.62, 0.3, -0.84)
path(E.Oath, 1.1, 0.74, 0.62, -0.3, -0.84)
path(E.Oath, 1.5, -0.3, -0.34, 0, -0.44, 0.3, -0.34)

-- Ashen Crown: a five-point crown over a bar
E.Crown = path({}, 1, -0.7, -0.38, -0.86, 0.42, -0.36, 0, 0, 0.74, 0.36, 0, 0.86, 0.42, 0.7, -0.38)
path(E.Crown, 1.3, -0.72, -0.66, 0.72, -0.66)

-- Children of Rime: a six-armed ice star, barbed like a harpoon on every second arm
E.Rime = {}
for i = 0, 2 do
	local a = math.rad(90 + i * 60)
	path(E.Rime, 1, math.cos(a) * 0.9, math.sin(a) * 0.9, -math.cos(a) * 0.9, -math.sin(a) * 0.9)
end
for i = 0, 2 do
	local a = math.rad(90 + i * 120)
	for s = -1, 1, 2 do
		local b = a + s * 0.52
		path(E.Rime, 0.85, math.cos(a) * 0.42, math.sin(a) * 0.42, math.cos(b) * 0.82, math.sin(b) * 0.82)
	end
end

-- Crimson Lantern Isles: a paper lantern with its flame
E.Lantern = path({}, 1.2, -0.32, 0.78, 0.32, 0.78)
path(E.Lantern, 0.9, -0.3, 0.74, -0.62, 0.26, -0.62, -0.2, -0.3, -0.62)
path(E.Lantern, 0.9, 0.3, 0.74, 0.62, 0.26, 0.62, -0.2, 0.3, -0.62)
path(E.Lantern, 1.2, -0.32, -0.66, 0.32, -0.66)
path(E.Lantern, 1.7, 0, 0.3, 0, -0.22)
path(E.Lantern, 0.7, 0, -0.66, 0, -1)

-- Jade Summit: twin peaks under the sun
E.Jade = path({}, 1, -0.95, -0.55, -0.3, 0.46, 0.08, -0.12, 0.36, 0.24, 0.95, -0.55)
path(E.Jade, 1.2, -0.95, -0.62, 0.95, -0.62)
path(E.Jade, 2.4, 0.48, 0.76, 0.74, 0.76)

-- Free Tide: an anchor
E.Tide = path({}, 1.1, 0, 0.5, 0, -0.8)
path(E.Tide, 0.8, 0, 0.94, 0.2, 0.72, 0, 0.5, -0.2, 0.72, 0, 0.94)
path(E.Tide, 1, -0.42, 0.26, 0.42, 0.26)
path(E.Tide, 1.05, -0.78, -0.12, -0.52, -0.62, 0, -0.86, 0.52, -0.62, 0.78, -0.12)

-- small signs for the touch buttons
E.light = path({}, 1.1, -0.5, -0.5, 0.75, 0.75)
path(E.light, 1.1, -0.62, -0.08, -0.08, -0.62)
path(E.light, 1.1, -0.5, -0.5, -0.8, -0.8)
E.heavy = path({}, 2.4, -0.35, -0.35, 0.6, 0.6)
path(E.heavy, 1.4, -0.66, 0.06, 0.06, -0.66)
path(E.heavy, 1.4, -0.4, -0.4, -0.8, -0.8)
path(E.heavy, 0.9, 0.2, 0.95, 0.36, 0.62)
path(E.heavy, 0.9, 0.95, 0.2, 0.62, 0.36)
-- zone: two blades swung all the way round, one after the other
E.zone = path({}, 1.3, -0.81, 0.22, -0.67, 0.51, -0.43, 0.72, -0.13, 0.83, 0.2, 0.82, 0.49, 0.68, 0.71, 0.45, 0.83, 0.15)
path(E.zone, 1.3, 1.05, 0.55, 0.83, 0.15, 0.45, 0.44)
path(E.zone, 1.3, 0.81, -0.22, 0.67, -0.51, 0.43, -0.72, 0.13, -0.83, -0.2, -0.82, -0.49, -0.68, -0.71, -0.45, -0.83, -0.15)
path(E.zone, 1.3, -1.05, -0.55, -0.83, -0.15, -0.45, -0.44)
E.gb = path({}, 1.1, 0, 0.8, 0.66, 0.6, 0.6, -0.15, 0, -0.85, -0.6, -0.15, -0.66, 0.6, 0, 0.8)
path(E.gb, 0.9, 0, 0.8, -0.18, 0.3, 0.16, 0, -0.08, -0.4)
E.dodge = path({}, 1.4, -0.7, 0.62, -0.08, 0, -0.7, -0.62)
path(E.dodge, 1.4, 0.05, 0.62, 0.67, 0, 0.05, -0.62)
E.feint = path({}, 1.1, -0.8, 0.34, 0.75, 0.34)
path(E.feint, 1.1, 0.4, 0.72, 0.78, 0.34)
path(E.feint, 1.1, 0.8, -0.34, -0.75, -0.34)
path(E.feint, 1.1, -0.4, -0.72, -0.78, -0.34)
E.special = path({}, 1.2, 0, 0.95, 0.24, 0.24, 0.95, 0, 0.24, -0.24, 0, -0.95, -0.24, -0.24, -0.95, 0, -0.24, 0.24, 0, 0.95)
E.wrath = path({}, 1.4, -0.7, -0.75, 0, -0.1, 0.7, -0.75)
path(E.wrath, 1.4, -0.7, -0.15, 0, 0.5, 0.7, -0.15)
path(E.wrath, 1.4, 0, 0.5, 0, 0.95)
E.lock = path({}, 1.2, -0.8, 0.35, -0.8, 0.8, -0.35, 0.8)
path(E.lock, 1.2, 0.8, 0.35, 0.8, 0.8, 0.35, 0.8)
path(E.lock, 1.2, -0.8, -0.35, -0.8, -0.8, -0.35, -0.8)
path(E.lock, 1.2, 0.8, -0.35, 0.8, -0.8, 0.35, -0.8)
path(E.lock, 2.6, -0.1, 0, 0.1, 0)
-- a guard that has been broken: the shield with a crack from top to bottom
E.broken = path({}, 1.6, 0, 0.92, 0.76, 0.74, 0.7, -0.1, 0.4, -0.62, 0, -0.98, -0.4, -0.62, -0.7, -0.1, -0.76, 0.74, 0, 0.92)
path(E.broken, 1.8, -0.1, 0.8, 0.14, 0.4, -0.16, 0.06, 0.12, -0.3, -0.04, -0.8)
path(E.broken, 1.1, 0.1, 0.36, 0.6, 0.5)
path(E.broken, 1.1, -0.14, 0.04, -0.62, -0.1)
-- signs of the feats, one for each kind in Shared.Feats
E.Mend = path({}, 1.5, 0, -0.85, -0.8, 0, -0.72, 0.5, -0.36, 0.68, 0, 0.36, 0.36, 0.68, 0.72, 0.5, 0.8, 0, 0, -0.85)
path(E.Mend, 1.5, 0, 0.12, 0, -0.42)
path(E.Mend, 1.5, -0.27, -0.15, 0.27, -0.15)
E.Skin = path({}, 1.6, 0, 0.9, 0.74, 0.62, 0.66, -0.2, 0, -0.92, -0.66, -0.2, -0.74, 0.62, 0, 0.9)
path(E.Skin, 1.4, 0, 0.5, 0, -0.5)
path(E.Skin, 1.4, -0.38, 0.12, 0.38, 0.12)
E.Swift = path({}, 1.5, -0.1, 0.8, 0.75, 0, -0.1, -0.8)
path(E.Swift, 1.3, -0.9, 0.5, -0.2, 0.5)
path(E.Swift, 1.3, -0.65, 0, 0.2, 0)
path(E.Swift, 1.3, -0.9, -0.5, -0.2, -0.5)
E.Knife = path({}, 2.2, -0.1, -0.1, 0.72, 0.72)
path(E.Knife, 1.3, -0.5, 0.12, 0.12, -0.5)
path(E.Knife, 1.8, -0.24, -0.24, -0.78, -0.78)
E.Flask = path({}, 1.4, -0.2, 0.86, -0.2, 0.3, -0.7, -0.5, -0.46, -0.88, 0.46, -0.88, 0.7, -0.5, 0.2, 0.3, 0.2, 0.86)
path(E.Flask, 1.4, -0.36, 0.86, 0.36, 0.86)
path(E.Flask, 1.8, -0.2, -0.56, 0, -0.1, 0.2, -0.56)
E.Banner = path({}, 1.5, -0.62, 0.95, -0.62, -0.95)
path(E.Banner, 1.5, -0.62, 0.8, 0.74, 0.8, 0.42, 0.36, 0.74, -0.08, -0.62, -0.08)
E.Roar = path({}, 1.6, -0.88, 0.3, -0.5, 0.3, -0.08, 0.7, -0.08, -0.7, -0.5, -0.3, -0.88, -0.3, -0.88, 0.3)
path(E.Roar, 1.4, 0.24, 0.36, 0.4, 0, 0.24, -0.36)
path(E.Roar, 1.4, 0.56, 0.68, 0.86, 0, 0.56, -0.68)
E.Medic = path({}, 3.4, 0, 0.6, 0, -0.6)
path(E.Medic, 3.4, -0.6, 0, 0.6, 0)
E.Reaper = path({}, 1.4, 0.5, 0.9, -0.42, -0.9)
path(E.Reaper, 1.8, 0.44, 0.78, -0.1, 0.86, -0.56, 0.62, -0.86, 0.18)
path(E.Reaper, 1.2, 0.3, 0.5, -0.2, 0.56, -0.86, 0.18)
E.Arrows = {}
for i, x in { -0.55, 0.05, 0.62 } do
	local y = i == 2 and -0.2 or 0.05
	path(E.Arrows, 1.2, x + 0.22, y + 0.8, x, y - 0.62)
	path(E.Arrows, 1.2, x - 0.22, y - 0.3, x, y - 0.66, x + 0.2, y - 0.36)
end
E.Stones = path({}, 1.6, -0.5, 0.1, -0.2, 0.62, 0.36, 0.6, 0.62, 0.12, 0.3, -0.3, -0.26, -0.28, -0.5, 0.1)
path(E.Stones, 1.3, -0.95, -0.6, -0.5, -0.86, 0.5, -0.86, 0.95, -0.6)
path(E.Stones, 1.1, -0.72, 0.9, -0.5, 0.62)
path(E.Stones, 1.1, -0.1, 0.98, -0.02, 0.76)
-- what lies on a big field: boosts, shrines and offerings
E.Edge = path({}, 2, 0, 0.95, 0, -0.3)
path(E.Edge, 1.5, -0.5, -0.32, 0.5, -0.32)
path(E.Edge, 1.8, 0, -0.32, 0, -0.9)
path(E.Edge, 1.2, -0.85, 0.7, -0.45, 0.35)
path(E.Edge, 1.2, 0.85, 0.7, 0.45, 0.35)
E.Heal, E.Stout, E.Wall, E.Speed = E.Medic, E.Skin, E.Skin, E.Swift
E.Sight = path({}, 1.4, -0.95, 0, -0.5, 0.48, 0, 0.62, 0.5, 0.48, 0.95, 0, 0.5, -0.48, 0, -0.62, -0.5, -0.48, -0.95, 0)
path(E.Sight, 3.2, -0.1, 0, 0.1, 0)
-- a siege: the ram, a gate, the cauldron, the big crossbow
E.Ram = path({}, 2.6, -0.9, 0.1, 0.5, 0.1)
path(E.Ram, 1.8, 0.5, 0.42, 0.94, 0.1, 0.5, -0.22)
path(E.Ram, 1.2, -0.7, -0.62, -0.2, 0.86, 0.3, -0.62)
path(E.Ram, 1.2, -0.94, -0.7, 0.62, -0.7)
E.Gate = path({}, 1.6, -0.8, -0.85, -0.8, 0.4, -0.4, 0.86, 0.4, 0.86, 0.8, 0.4, 0.8, -0.85)
for _, x in { -0.4, 0, 0.4 } do path(E.Gate, 1.1, x, -0.85, x, 0.8) end
path(E.Gate, 1.1, -0.8, 0, 0.8, 0)
E.Pour = path({}, 1.6, -0.8, 0.5, -0.56, -0.2, 0, -0.42, 0.56, -0.2, 0.8, 0.5, -0.8, 0.5)
for _, x in { -0.4, 0, 0.4 } do path(E.Pour, 1.4, x, -0.58, x, -0.95) end
E.Bolt = path({}, 1.6, -0.86, 0, -0.5, 0.5, 0, 0.66, 0.5, 0.5, 0.86, 0)
path(E.Bolt, 1, -0.86, 0, 0, -0.5, 0.86, 0)
path(E.Bolt, 1.5, 0, -0.9, 0, 0.96)

E.Offering = path({}, 1.5, -0.82, -0.7, -0.82, 0.3, -0.5, 0.72, 0.5, 0.72, 0.82, 0.3, 0.82, -0.7, -0.82, -0.7)
path(E.Offering, 1.3, -0.82, 0.14, 0.82, 0.14)
path(E.Offering, 2.6, 0, 0.2, 0, -0.14)
E.pause = path({}, 2.4, -0.4, 0.6, -0.4, -0.6)
path(E.pause, 2.4, 0.4, 0.6, 0.4, -0.6)

return E
