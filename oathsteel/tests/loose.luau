-- the things that break: how pieces fall, bounce and come to rest, and where they stand on every map
local roblox = require("@lune/roblox")
local V3, CF = roblox.Vector3.new, roblox.CFrame.new
local l = require("./rig")({ plain = true, w = 1280, h = 720 })
local base = "ReplicatedStorage/Oathsteel/"
local Loose, Dressing, Maps, Field = l.req(base .. "Client/Loose"), l.req(base .. "Client/Dressing"), l.req(base .. "Shared/Maps"), l.req(base .. "Shared/Field")
local pass = 0
local function check(name, ok, more)
	if not ok then error(name .. " " .. tostring(more or ""), 0) end
	pass += 1
end
local heard = {}
local field = Field.new({ hx = 30, hz = 30, solids = { { x = 10, z = 0, hx = 1, hz = 8, h = 10 }, { x = -20, z = 0, hx = 5, hz = 5, pit = true, h = 0 } } })
local function new()
	table.clear(heard)
	return Loose.new(l.workspace, function(x, z) return not field:void(x, z) and field:height(x, z) or nil end, function(...) return field:hold(...) end, nil, function(kind) heard[kind] = (heard[kind] or 0) + 1 end)
end
local function run(o, t) for _ = 1, t * 60 do o:step(1 / 60) end end

for name in Loose.Kinds do
	local o = new()
	local p = o:stand(name, CF(0, 0, 0))
	o:slash(V3(-3, 1.4, -0.4), V3(3, 1.4, -0.4), V3(1, 0, 0), 1, 7)
	check(name .. " bursts", p.gone and #o.bits > 3, #o.bits)
	run(o, 5)
	local still, low, far = 0, 9, 0
	for _, b in o.bits do
		if b.still then still += 1 end
		low = math.min(low, b.p.Y)
		far = math.max(far, b.p.Magnitude)
		check(name .. " stays near the floor", b.p.Y < 2.2 and b.p.Y > -0.2, b.p.Y)
	end
	check(name .. " comes to rest", still >= #o.bits - 1, still .. "/" .. #o.bits)
	check(name .. " flies", far > 3 and far < 24, far)
	run(o, 18)
	check(name .. " is cleared away", #o.bits == 0, #o.bits)
	o:mend()
	check(name .. " stands again", #o.props == 1 and not o.props[1].gone)
	o:destroy()
end
do -- a light blow only shakes a barrel; the same blow does not count twice
	local o = new()
	local p = o:stand("Barrel", CF(0, 0, 0))
	for _ = 1, 4 do o:slash(V3(-3, 1.4, 0), V3(3, 1.4, 0), V3(1, 0, 0), 0.5, 1) end
	check("it holds once", not p.gone and p.jolt)
	run(o, 1)
	check("it stands straight again", (p.parts[1].CFrame.Position - V3(0, 0.42, 0)).Magnitude < 1e-3, p.parts[1].CFrame)
	o:slash(V3(-3, 1.4, 0), V3(3, 1.4, 0), V3(1, 0, 0), 0.5, 2)
	check("the second blow breaks it", p.gone)
	o:slash(V3(-3, 9, 0), V3(3, 9, 0), V3(1, 0, 0), 1, 3)
	local q = o:stand("Barrel", CF(4, 0, 9))
	o:body(V3(4, 0, 7), V3(0, 0, 5), false)
	check("a walker does not break it", not q.gone)
	o:body(V3(4, 0, 7), V3(0, 0, 25), true)
	check("a body thrown into it does", q.gone)
	o:destroy()
end
do -- pieces do not go through walls and fall into the drop
	local o = new()
	local out = {}
	for i = 1, 20 do
		local p = roblox.Instance.new("Part") p.Size = V3(0.5, 0.3, 0.9) p.CFrame = CF(6, 1 + i * 0.1, i * 0.4 - 4)
		out[i] = o:throw(p, V3(30, 4, 0), V3(3, 5, 1), 30)
	end
	run(o, 4)
	for _, b in out do check("the wall holds", b.p.X < 9.1, b.p.X) end
	local p = roblox.Instance.new("Part") p.Size = V3(0.5, 0.3, 0.9) p.CFrame = CF(-20, 1, 0)
	o:throw(p, V3(0, 0, 0), V3(), 30)
	run(o, 4)
	check("the drop takes it", #o.bits == 20, #o.bits)
	o:blast(V3(6, 0, 0), 9, 1)
	local moving = 0
	for _, b in o.bits do if not b.still and b.v.Magnitude > 2 then moving += 1 end end
	check("a blast lifts them", moving > 10, moving)
	for i = 1, 200 do
		local q = roblox.Instance.new("Part") q.Size = V3(0.3, 0.3, 0.3) q.CFrame = CF(0, 1, 0)
		o:throw(q, V3(0, 5, 0), V3(), 20)
	end
	run(o, 2)
	check("never too many", #o.bits <= o.most, #o.bits)
	o:destroy()
end
do -- a bell swings, rings and calms down
	local o = new()
	local top = CF(0, 8, 0)
	local p = roblox.Instance.new("Part") p.Size = V3(1, 1, 1) p.CFrame = CF(0, 5, 0)
	local h = o:hang(top, { p }, 3, "bell")
	o:slash(V3(-1, 5, 0), V3(1, 5, 0), V3(1, 0, 0), 1, 4)
	check("the bell rings", heard.bell == 1)
	local far = 0
	for _ = 1, 60 do o:step(1 / 60) far = math.max(far, math.abs(p.CFrame.X)) check("the rope keeps its length", math.abs((p.CFrame.Position - top.Position).Magnitude - 3) < 0.01) end
	check("it swings out", far > 0.6 and far < 3, far)
	check("the blow sends it the way of the blade", h.a.Magnitude < 1.2)
	run(o, 14)
	check("it calms down", h.a.Magnitude < 0.12, h.a.Magnitude)
	o:destroy()
end
for _, m in Maps.List do
	for _, mode in { "Duel", "Dominion" } do
		if not Maps.fits(m.id, mode) then continue end
		local g = Maps.ground(m.id, mode)
		local f = Field.new(g)
		local list = Dressing.spots(m.id, mode, f)
		for _, s in list do
			local p = s[2]
			check("known", Loose.Kinds[s[1]], s[1])
			check("on the ground", not f:void(p.X, p.Z), m.id)
			check("not in a wall", not f:inside(p.X, p.Z, 1), m.id .. p.X .. " " .. p.Z)
			local x, z = f:hold(p.X, p.Z, 1, false)
			check("within reach", math.abs(x - p.X) + math.abs(z - p.Z) < 2.5, m.id .. " " .. p.X .. " " .. p.Z)
		end
		print(m.id, mode, #list, "things to break")
		check("enough of them", #list >= 6 and #list <= 100, m.id .. mode .. #list)
	end
end
assert(#l.errors == 0, table.concat(l.errors, "\n"))
-- in a real fight: the blade of the hero bursts what stands before it, feet leave prints in the snow, and all
-- of it is gone with the match
do
	local f = l
	f.K = roblox.Enum.KeyCode
	f.run(3)
	local c = f.core
	c.menu.sel.mode, c.menu.sel.map, c.menu.sel.hero, c.menu.set.strength = "Duel", "Frosthold", "Bellwarden", 1
	c.menu:open("Play") f.run(0.3)
	f.press("FIGHT")
	assert(f.run(20, function() return c.phase == "fight" end), "no fight")
	local o = c.loose
	check("a map full of things", o and #o.props > 5)
	local me = c.rigs[c.you]
	local look = roblox.CFrame.Angles(0, me.yaw, 0).LookVector
	local p = o:stand("Pot", CF(me.pos + look * 4.4))
	f.click(2)
	check("the blade breaks it", f.run(3, function() return p.gone end))
	check("shards fly", #o.bits > 4, #o.bits)
	local most = 0
	f.tick = function()
		local n = 0
		for _, b in o.bits do if not b.still then n += 1 end end
		most = math.max(most, n)
	end
	f.run(6)
	check("they come to rest", most > 0)
	-- feet leave prints where the ground is soft
	l.cache[base .. "Client/AudioKit"].under = function() return "snow" end
	f.keyDown("S") f.run(2) f.keyUp("S")
	local seen = 0
	for _, q in o.prints do if q.t < q.life and math.abs(q.part.CFrame.Y - 0.1) < 0.2 then seen += 1 end end
	check("prints in the snow", seen >= 3, seen)
	c.env.send.lobby("leave")
	assert(f.run(12, function() return c.state == "menu" end), "still in the match")
	check("nothing is left", c.loose == nil and not o.folder.Parent)
	assert(#f.errors == 0, table.concat(f.errors, "\n"))
end
print("loose ok", pass)
