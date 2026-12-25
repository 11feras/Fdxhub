-- pictures of the training arena on a device: arena.luau fold|phone|pc|pad
local rig, pilot, dump = require("./rig"), require("./pilot"), require("./dump")
local process = require("@lune/process")
local name = process.args[1] or "fold"
local V = { fold = { w = 696, h = 660, touch = true }, pc = { w = 1280, h = 720 }, pad = { w = 1280, h = 720, pad = true }, phone = { w = 844, h = 390, touch = true } }
local o = V[name]
o.lag, o.jitter, o.loss, o.seed = 0.045, 0.012, 0.01, 4
o.date = tonumber(process.args[2] or "") -- the same training again
local l = rig(o)
l.K = require("@lune/roblox").Enum.KeyCode
local n, faults = 0, 0
local function shot(what)
	n += 1
	for _, b in dump(l, ("shots/arena_%s_%d_%s.json"):format(name, n, what)) do if not b:find("^off screen.*Right$") then print(name, what, b) faults += 1 end end -- words that keep to the right have room on the left
end
l.run(3)
local c = l.core
c.menu.sel.mode = "Arena"
c.menu:open("Play") l.run(0.3)
l.press("START TRAINING")
assert(l.run(16, function() return c.phase == "fight" end), "the training did not start")
local p = pilot(l, { kind = o.pad and "pad" or o.touch and "touch" or "keys" })
p.held = true
local function near() l.run(6, function() local a, b = c.rigs[c.you], c.rigs[3 - c.you] p.walk(0, 1) return (a.pos - b.pos).Magnitude < 7 end) p.walk(0, 0) end
if o.pad then l.down("ButtonL2") end
near()
p.side(l.m.fighters[2].guard % 3 + 1) l.run(0.2) p.act("light") l.run(0.42) p.act("heavy")
l.run(1.6) shot("blow")
-- a touch screen has arrows on the line itself
if o.touch then
	for _, b in c.bar.box:GetDescendants() do if b:IsA("TextButton") and b.Text == ">" and b.Parent.Position.Y.Offset == 0 then l.tap(b) break end end
	l.run(0.4) assert(l.m.partner.rules.act == "light", ("the arrow on the screen does nothing: %s, here %s, %s %s, away %s"):format(l.m.partner.rules.act, c.menu.practice.rules.act, c.phase, l.m.phase, tostring(c.bar.box.Parent ~= nil)))
end
shot("orders")
c:pause() l.run(0.4) shot("pause")
c.panel.choose, c.panel.nation = "foe", "Lantern" c.panel:draw() l.run(0.2) shot("swap")
print("arena", name, faults == 0 and "ok" or "faults " .. faults)
