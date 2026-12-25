local rig, pilot = require("./rig"), require("./pilot")
local process = require("@lune/process")
local kind = process.args[1] or "pad"
local l = rig({ pad = kind == "pad", touch = kind == "touch", w = kind == "touch" and 696 or 1280, h = kind == "touch" and 660 or 720, lag = 0.045, jitter = 0.012, loss = 0.02 })
l.K = require("@lune/roblox").Enum.KeyCode
local t0 = os.clock()
l.run(3)
assert(not l.core.curtain.shut, "the curtain is still shut")
local input = l.core.input
print(kind, "device", input.device, "focus", l.cache["ReplicatedStorage/Oathsteel/Client/Focus"].key)
local function tap(c) l.down(c) l.run(0.08) l.up(c) l.run(0.12) end
if kind == "pad" then
	local Focus = l.cache["ReplicatedStorage/Oathsteel/Client/Focus"]
	assert(Focus.key == "go", "the first button is not FIGHT but " .. tostring(Focus.key))
	tap("ButtonA")
else l.press("FIGHT") end
assert(l.run(12, function() return l.core.phase == "fight" end), "the fight did not start")
print("fight after", l.clock, "roster", l.core.roster[1].hero, "vs", l.core.roster[2].hero, "strength", l.core.menu.set.strength)
local p = pilot(l, { kind = kind, parry = 0.5 })
local log, last = {}, ""
local rounds = {}
l.tick = function() p.step() end
local seenNote = {}
local over = l.run(260, function()
	local c = l.core
	local n = c.hud.noteText and c.hud.noteText.Text or ""
	if c.phase ~= last then last = c.phase table.insert(log, string.format("%.1f %s", l.clock, tostring(c.phase))) end
	return c.state == "menu"
end)
print("over", over, "at", l.clock, "real s", os.clock() - t0)
print(table.concat(log, "  "))
local pr = {} for k, v in p.presses do pr[#pr + 1] = k .. "=" .. v end
print("presses", table.concat(pr, " "), "nearest", p.near)
print("result", l.core.state, table.concat(l.texts(), " | "):sub(1, 700))
