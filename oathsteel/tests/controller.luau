-- the controller from the moment it is plugged in: the card on the screen, the signs, every button, the
-- stick's dead zone and sensitivity, lock-on, vibration, what is saved, and unplugging it
local rig, dump = require("./rig"), require("./dump")
local process = require("@lune/process")
local xbox = process.args[1] == "xbox"
local o = { touch = true, w = 844, h = 390, inset = 58, lag = 0.045, jitter = 0.01, seed = 4, xbox = xbox }
local l = rig(o)
l.K = require("@lune/roblox").Enum.KeyCode
l.run(3)
local c, input = l.core, l.core.input
local Glyph = l.cache["ReplicatedStorage/Oathsteel/Client/Glyph"]
local Haptics = l.cache["ReplicatedStorage/Oathsteel/Client/Haptics"]
local S = l.req("ReplicatedStorage/Oathsteel/Shared/Config").State
local function on(t) return table.find(l.texts(), t) ~= nil end
local function shot(n) for _, b in dump(l, ("shots/controller%s_%s.json"):format(xbox and "x" or "", n)) do print(n, b) end end
local function tap(k) l.down(k) l.run(0.08) l.up(k) l.run(0.12) end

assert(input.device == "touch" and not on("Controller Connected"), "a card without a controller")
-- plugged in
o.pad = true
l.U.GamepadConnected:fire(l.T.Gamepad1)
l.run(0.8)
assert(input.device == "pad", "the game still follows the finger")
assert(on("Controller Connected"), "no card")
assert(on(xbox and "Xbox controller" or "PlayStation controller"), "the wrong kind of controller")
assert(Glyph.pad() == (xbox and "Xbox" or "PlayStation"))
local names = xbox and { light = "RB", heavy = "RT", wrath = "Y", special = "LB", lock = "LT", dodge = "A", gb = "X", feint = "B" } or { light = "R1", heavy = "R2", wrath = "TRIANGLE", special = "L1", lock = "L2", dodge = "CROSS", gb = "SQUARE", feint = "CIRCLE" }
for a, n in names do assert(Glyph.name(a) == n, a .. " is called " .. Glyph.name(a)) end
shot("toast")
l.run(4.5)
assert(not on("Controller Connected"), "the card stays")

-- CONTROLLER SETTINGS by pad
c.menu:open("Settings")
l.run(0.4)
assert(on("CONTROLLER SETTINGS") and on("GUARD STICK DEADZONE") and on("GUARD STICK SENSITIVITY") and on("LOCK-ON") and on("VIBRATION"))
local Focus = l.cache["ReplicatedStorage/Oathsteel/Client/Focus"]
local function row(key) for _ = 1, 40 do if Focus.key == key then return end tap("DPadDown") end error("the focus never reaches " .. key .. ", it is at " .. tostring(Focus.key)) end
row("setmodels") row("paddead") shot("settings") tap("DPadRight") tap("DPadRight")
assert(math.abs(input.dead - 0.3) < 1e-6, "dead zone " .. input.dead)
row("padswift") tap("DPadRight")
assert(math.abs(input.swift - 1.25) < 1e-6)
row("padlock") tap("DPadRight")
assert(input.lockMode == "Toggle")
row("padrumble") tap("DPadRight") tap("DPadRight")
assert(Haptics.level == 0, "vibration is still on")
l.rumble = 0
l.run(2) -- choices are sent once they settle
local saved = l.req("ServerScriptService/OathsteelServer/Profile").get(l.m and l.m.player or l.me or select(1, table.unpack(l.services.Players:GetPlayers()))).set
assert(saved.dead == 0.3 and saved.swift == 1.25 and saved.lock == "Toggle" and saved.rumble == 0, "the server did not keep the settings")
c.menu:change("rumble", 1) c.menu:change("dead", 0.2) c.menu:change("swift", 1) c.menu:change("lock", "Hold")

-- the fight: every button does what its sign says
c.menu:open("Play") c.menu.set.strength = 1 l.run(0.3)
l.press("FIGHT")
assert(l.run(14, function() return c.phase == "fight" end), "no fight")
for _, b in l.m.bots do function b.step() end end -- the opponent stands still while the buttons are tried
local me = l.m.fighters[1]
local sent = {}
local act = c.press
function c.press(self, a) sent[#sent + 1] = a return act(self, a) end
for _, b in { { "ButtonR1", "light" }, { "ButtonR2", "heavy" }, { "ButtonX", "gb" }, { "ButtonA", "dodge" }, { "ButtonB", "feint" }, { "ButtonL1", "special" }, { "ButtonY", "wrath" } } do
	table.clear(sent) tap(b[1])
	assert(sent[1] == b[2] and #sent == 1, b[1] .. " gives " .. tostring(sent[1]))
	l.run(0.5)
end
-- both triggers together are a zone attack, one after the other they are two blows
local function pair(a, b, gap)
	table.clear(sent)
	l.down(a) l.run(gap) l.down(b) l.run(0.05) l.up(a) l.up(b) l.run(0.6)
	return table.concat(sent, " ")
end
assert(pair("ButtonR1", "ButtonR2", 0.05) == "light zone") assert(pair("ButtonR2", "ButtonR1", 0.05) == "heavy zone")
assert(pair("ButtonL1", "ButtonR1", 0.05) == "special zone") assert(pair("ButtonR1", "ButtonL1", 0.05) == "light zone")
-- light, then at once heavy: the burning blow, however early the second button comes
for _, gap in { 0.15, 0.3, 0.45 } do
	l.m.fighters[2].hp = l.m.fighters[2].maxHp
	l.run(1.2)
	assert(pair("ButtonR1", "ButtonR2", gap) == "light heavy", "two blows in a row became a zone attack")
	assert(l.run(0.8, function() return me.move and me.move.id == "Fire" end), ("no burning blow %.2f s after the light: %s %s sta %d hp %d"):format(gap, tostring(me.st), me.move and me.move.id or "-", me.sta, me.hp))
	l.run(1.5)
end
-- the left stick pushed up makes a bash of the guardbreak
l.down("ButtonL2") l.stick(1, 0, 1) l.run(0.1) table.clear(sent) tap("ButtonX") l.stick(1, 0, 0) l.run(0.5)
assert(table.concat(sent, " ") == "bash", "stick up and break gives " .. table.concat(sent, " "))
-- the right stick pulled down and kept there is the full guard; the side chosen before stays
l.run(1.2) l.stick(2, -1, 0) l.run(0.05) l.stick(2, 0, 0) l.run(0.05) table.clear(sent)
l.stick(2, 0.05, -1) l.run(0.3)
assert(table.concat(sent, " ") == "full" and input.guard == 2, "stick down gives " .. table.concat(sent, " "))
assert(me.stance and me.stance.id == me.hero.full, "the server does not see the full guard")
shot("full")
l.stick(2, 0, 0) l.run(0.3)
assert(sent[#sent] == "open" and not me.brace and not me.stance, "the full guard stays up")
-- a flick from side to side through the bottom is no full guard
table.clear(sent) l.stick(2, -1, 0) l.run(0.03) l.stick(2, 0, -1) l.run(0.03) l.stick(2, 1, 0) l.run(0.1) l.stick(2, 0, 0) l.run(0.1)
assert(#sent == 0 and input.guard == 3, "a flick raised the full guard")
-- the stick: rest, inside the dead zone, just past it, all the way
local function side(x, y) l.stick(2, x, y) l.run(0.05) l.stick(2, 0, 0) return input.guard end
assert(side(0, 1) == 1 and side(-0.9, -0.3) == 2 and side(0.9, -0.3) == 3 and side(0, 1) == 1)
assert(side(-0.3, -0.05) == 1, "a touch of the stick already changes the side")
assert(side(-0.45, -0.05) == 2)
c.menu:change("dead", 0.5) side(0, 1)
assert(side(-0.6, 0) == 1, "the dead zone is ignored") assert(side(-0.75, 0) == 2)
c.menu:change("dead", 0.05) c.menu:change("swift", 2) side(0, 1)
assert(side(0.2, -0.05) == 3, "the sensitivity is ignored")
c.menu:change("dead", 0.2) c.menu:change("swift", 1)
-- lock-on: held, then toggled
l.down("ButtonL2") l.run(0.2) assert(not input.free) l.up("ButtonL2") l.run(0.3) assert(input.free, "letting go of L2 keeps the lock")
c.menu:change("lock", "Toggle") tap("ButtonL2") l.run(0.2) assert(not input.free, "one press does not lock") tap("ButtonL2") l.run(0.2) assert(input.free)
tap("ButtonL2") l.run(0.2)
shot("fight")
-- vibration
l.rumble = 0 Haptics.play("big") l.run(0.1) assert(l.rumble > 0.5, "no vibration")
c.menu:change("rumble", 0) l.rumble = 0 Haptics.play("big") l.run(0.1) assert(l.rumble == 0, "it still vibrates")
c.menu:change("rumble", 1)
-- unplugged in the middle of a fight: the fight waits, and the card says why
o.pad = false
l.U.GamepadDisconnected:fire(l.T.Gamepad1)
l.run(0.6)
assert(on("Controller Disconnected") and c.panel.on and input.device == "touch", "unplugging goes unnoticed")
shot("lost")
assert(me and S)
print("controller ok", xbox and "Xbox" or "PlayStation", "errors", #l.errors)
