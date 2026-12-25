-- pictures of the screen of a big battle at the moments that matter: front.luau <device> <map> [seed] [mode]
local rig, pilot, dump = require("./rig"), require("./pilot"), require("./dump")
local process = require("@lune/process")
local name, map, seed = process.args[1], process.args[2] or "Moongarden", tonumber(process.args[3] or "3")
local mode = process.args[4] or "Dominion"
local V = { fold = { w = 920, h = 636, touch = true }, pc = { w = 1280, h = 720 }, pad = { w = 1280, h = 720, pad = true }, phone = { w = 844, h = 390, touch = true } }
local o = V[name]
o.lag, o.jitter, o.loss, o.seed = 0.045, 0.012, 0.01, seed
math.randomseed(seed)
local kind = o.pad and "pad" or o.touch and "touch" or "keys"
local l = rig(o)
l.K = require("@lune/roblox").Enum.KeyCode
local Vector3 = l.roblox.Vector3
local seen, n = {}, 0
local function shot(what)
	if seen[what] then return end
	seen[what] = true
	n += 1
	for _, b in dump(l, ("shots/front_%s%s_%s_%02d_%s.json"):format(mode == "Dominion" and "" or mode .. "_", name, map, n, what)) do print(name, what, b) end
end
l.run(3)
local c = l.core
c.menu.sel.mode, c.menu.sel.map = mode, map
c.menu.set.strength = 5
c.menu:open("Play") l.run(0.3)
shot("menu")
l.press("FIGHT") l.run(1.6) shot("curtain")
assert(l.run(16, function() return c.phase == "intro" and not c.curtain.shut end))
l.run(2) shot("march")
assert(l.run(12, function() return c.phase == "fight" end))
l.run(2.4) shot("start")
local Field = l.req("ReplicatedStorage/Oathsteel/Shared/Field")
local Maps = l.req("ReplicatedStorage/Oathsteel/Shared/Maps")
local S = l.req("ReplicatedStorage/Oathsteel/Shared/Config").State
local field, zones = Field.new(Maps.ground(map, mode)), Maps.ById[map].field.zones
local p = pilot(l, { kind = kind, parry = 0.4, react = 0.28 })
local fed = 0
local War = l.req("ReplicatedStorage/Oathsteel/Shared/War")
local function grip(t, loaded) return War.grip(c.big, t, c.team, loaded) end
-- walk to the nearest zone that is not ours, fight who stands in the way, call feats as they come
l.tick = function()
	if c.phase ~= "fight" or c.state ~= "match" then return end
	local me = c.pred.f
	if me.dead or c.foe and (c.rigs[c.foe].pos - c.rigs[c.you].pos).Magnitude < 9 then return p.step() end
	for i = #p.plan, 1, -1 do if p.plan[i][1] <= l.clock then table.remove(p.plan, i)[2]() end end
	local goal, best = nil, math.huge
	if mode ~= "Dominion" then
		-- home with what we carry, else to the next thing that can be taken, else to the next enemy
		for _, t in c.things do
			local take = grip(t, me.load)
			local x, z = t.dx or t.x, t.dz or t.z
			if t.kind == "offering" and t.owner > 0 then for _, s in c.things do if s.kind == "shrine" and s.x == t.x and s.z == t.z then x, z = s.dx, s.dz end end end
			local d = math.sqrt((x - me.x) ^ 2 + (z - me.z) ^ 2)
			if take and d < best and (d < 45 or mode == "Tribute") then goal, best = { x = x, z = z, r = 1.5 }, d end
		end
		if me.st == S.Take then return p.walk(0, 0) end
		if c.pred.sim.reach(me) and me.st == S.Idle then
			p.walk(0, 0)
			if l.clock > fed then
				fed = l.clock + 0.6
				p.act("gb")
			end
			return
		end
		if not goal then for i, r in c.rigs do
			local d = (r.pos - c.rigs[c.you].pos).Magnitude
			if r.team ~= c.team and (r.last.hp or 0) > 0 and d < best then goal, best = { x = r.pos.X, z = r.pos.Z, r = 6 }, d end
		end end
	else
	for i, z in zones do
		local q = c.dom and c.dom.things[i]
		local d = math.sqrt((z.x - me.x) ^ 2 + (z.z - me.z) ^ 2)
		if not (q and q.owner == c.team and math.abs(q.cap) > 0.98) and d < best then goal, best = z, d end
	end
	end
	goal = goal or zones[2]
	if best > goal.r * 0.5 then
		local x, z = field:way(me.x, me.z, goal.x, goal.z)
		local v = c.env.camera.CFrame:VectorToObjectSpace(Vector3.new(x - me.x, 0, z - me.z))
		local len = math.sqrt(v.X * v.X + v.Z * v.Z)
		if len > 0.3 then p.walk(v.X / len, -v.Z / len) end
	else p.walk(0, 0) end
	if l.clock > fed then
		for k = 1, 4 do
			if c.front:ready(k) then
				fed = l.clock + 2
				if kind == "keys" then
					local key = ({ "One", "Two", "Three", "Four" })[k]
					l.keyDown(key) table.insert(p.plan, { l.clock + 0.1, function() l.keyUp(key) end })
				elseif kind == "pad" then
					local code = ({ "DPadLeft", "DPadUp", "DPadRight", "DPadDown" })[k]
					l.down(code) table.insert(p.plan, { l.clock + 0.1, function() l.up(code) end })
				else p.act("feat" .. k) end
				l.cast = k
				break
			end
		end
	end
end
local t0 = os.clock()
l.run(170, function()
	if c.state ~= "match" or os.clock() - t0 > 45 then return true end
	local me = c.rigs[c.you]
	local st = c.pred.f.st
	if c.hud.a and c.hud.a.outside then shot("side") end
	if st == S.Cast and c.pred.f.t > 0.3 then shot("cast") end
	if c.cine then shot("cine") end
	if me.last.hp and me.last.hp <= 0 and c.fellAt and c.clock - c.fellAt > 4 then shot("fallen") end
	if st == S.Revive then shot("raise") end
	if st == S.Take and c.pred.f.t > 0.5 then shot("take") end
	if c.pred.f.load then shot("carry") end
	if c.front and c.front.count.Visible then shot("count") end
	if c.pred.f.st == S.Idle and c.pred.sim.reach(c.pred.f) then shot("lies") end
	if c.front and c.front.gifts.Edge.Visible then shot("edge") end
	if c.dom and c.dom.things[1].owner == c.team then shot("ours") end
	if l.clock > 45 then shot("mid") end
	if l.clock > 100 then shot("late") end
end)
print("ok front", mode, name, map, "clock", math.floor(l.clock), "real", math.floor(os.clock() - t0), "points", c.dom and c.dom.score[1], c.dom and c.dom.score[2], "last feat", l.cast, "errors", #l.errors)
