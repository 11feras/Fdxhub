-- pictures of the fight screen at the moments that matter
local rig, pilot, dump = require("./rig"), require("./pilot"), require("./dump")
local process = require("@lune/process")
local name, seed = process.args[1], tonumber(process.args[2] or "3")
local V = { fold = { w = 696, h = 660, touch = true }, foldpad = { w = 696, h = 660, touch = true, pad = true }, pc = { w = 1280, h = 720 }, pad = { w = 1280, h = 720, pad = true }, plain = { w = 1280, h = 720, pad = true, plain = true }, phone = { w = 844, h = 390, touch = true } }
local o = V[name]
o.lag, o.jitter, o.seed = 0.045, 0.012, seed
math.randomseed(seed)
local kind = o.pad and "pad" or o.touch and "touch" or "keys"
local l = rig(o)
l.K = require("@lune/roblox").Enum.KeyCode
local seen, n = {}, 0
local function shot(what)
	if seen[what] then return end
	seen[what] = true
	n += 1
	for _, b in dump(l, ("shots/hud_%s_%02d_%s.json"):format(name, n, what)) do print(name, what, b) end
end
l.run(3)
if o.pad then shot("toast") end
l.core.menu.set.strength = tonumber(process.args[3] or "5")
l.press("FIGHT")
l.run(1.6)
shot("curtain")
local c = l.core
assert(l.run(12, function() return c.phase == "intro" and not c.curtain.shut end))
l.run(1.2) shot("intro")
assert(l.run(12, function() return c.phase == "fight" end))
l.run(1.4) shot("start")
local p = pilot(l, { kind = kind, parry = 0.3, react = 0.3 })
l.tick = function() p.step() end
local S = l.req("ReplicatedStorage/Oathsteel/Shared/Config").State
l.run(150, function()
	if c.state ~= "match" then return true end
	local me, foe = c.rigs[c.you], c.foe and c.rigs[c.foe]
	local h = c.hud
	if c.phase == "fight" and me and me.last.st and foe and foe.last.st then
		if h.threat and not h.now then shot("threat") end
		if h.threat and h.now then shot("parrynow") end
		if h.body then shot("dodge") end
		if me.last.exec then shot("execute") end
		if c.pred.f.st == S.Attack and c.pred.f.t > c.pred.f.wind * 0.9 then shot("myswing") end
		if me.last.st == S.Held then shot("held") end
		if foe.last.st == S.Parried then shot("theyparried") end
		if me.last.wrath >= 100 then shot("wrath") end
		if me.last.hp < 30 and me.last.hp > 0 then shot("low") end
		if c.cine then shot("cine") end
	end
	if c.phase == "end" and c.cam.mode == "victory" and c.cam.t > 1 then shot("end") end
end)
l.run(1)
shot("result")
