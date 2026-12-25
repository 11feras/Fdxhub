-- where the time of a frame goes in a battle of eight: prof.luau [seconds of battle]
local rig = require("./rig")
local process = require("@lune/process")
math.randomseed(3)
local l = rig({ w = 920, h = 636, touch = true, lag = 0.045, jitter = 0.012, seed = 3 })
l.run(3)
local c = l.core
c.menu.sel.mode, c.menu.sel.map, c.menu.set.strength = "Dominion", "Moongarden", 5
l.press("FIGHT")
l.run(25, function() return c.phase == "fight" end)
l.run(14) -- everybody has met by now
local T, N = {}, {}
local function watch(t, name, label)
	local f = t[name]
	if not f then print("no", label or name) return end
	label = label or name
	T[label], N[label] = 0, 0
	t[name] = function(...)
		local a = os.clock()
		local r = table.pack(f(...))
		T[label] += os.clock() - a
		N[label] += 1
		return table.unpack(r, 1, r.n)
	end
end
local K = "ReplicatedStorage/Oathsteel/Client/"
local function mod(n) return l.cache[K .. n] end
watch(l.cache["ReplicatedStorage/Oathsteel/Shared/CombatSim"], "step", "sim step (client+server)")
watch(getmetatable(c).__index or c, "stepMatch", "client frame: stepMatch")
watch(getmetatable(c).__index or c, "tell", " tell (hud+front)")
watch(getmetatable(c).__index or c, "draw", " draw all rigs")
watch(getmetatable(c.rigs[1].rig).__index, "update", "  rig:update")
watch(getmetatable(c.fx).__index, "shadowStep", "  shadowStep")
watch(getmetatable(c).__index or c, "flank", "  flank")
watch(getmetatable(c).__index or c, "foes", "  foes")
watch(getmetatable(c.pred.sim).__index, "fallen", "  fallen")
watch(getmetatable(c.input).__index, "glow", "  glow")
watch(getmetatable(c.hud.plates).__index, "update", "   plates:update")
watch(getmetatable(c.hud.sign).__index, "update", "   sign:update")
watch(getmetatable(c.hud).__index, "update", "  hud:update")
watch(getmetatable(c.front).__index, "update", "  front:update")
watch(getmetatable(c.cam).__index, "step", " cam:step")
watch(getmetatable(c.troops).__index, "step", " soldiers:step")
watch(getmetatable(c.troops).__index, "feed", " soldiers:feed")
watch(getmetatable(c.pred).__index, "step", " predict:step")
watch(mod("Grounds"), "step", " grounds:step")
watch(getmetatable(l.m).__index, "tick", "server tick")
watch(l.cache["ServerScriptService/OathsteelServer/BotBrain"], "step", " bots")
local t0, seconds = os.clock(), tonumber(process.args[1] or "20")
l.run(seconds)
local all = os.clock() - t0
local frames = seconds * 60
print(("a frame costs %.2f ms in this test"):format(all / frames * 1000))
local keys = {}
for k in T do keys[#keys + 1] = k end
table.sort(keys, function(a, b) return T[a] > T[b] end)
for _, k in keys do print(("%6.2f ms per frame  %5.1f calls  %s"):format(T[k] / frames * 1000, N[k] / frames, k)) end
