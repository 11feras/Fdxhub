local rig, dump = require("./rig"), require("./dump")
local process, fs = require("@lune/process"), require("@lune/fs")
local name = process.args[1]
local V = { fold = { w = 696, h = 660, touch = true }, foldpad = { w = 696, h = 660, touch = true, pad = true }, pc = { w = 1280, h = 720 }, pad = { w = 1920, h = 1080, pad = true }, phone = { w = 844, h = 390, touch = true, inset = 0 }, tv = { w = 1920, h = 1080, pad = true, console = true } }
local o = V[name]
if not fs.isDir("shots") then fs.writeDir("shots") end
local l = rig(o)
l.run(3)
local menu = l.core.menu
local Focus = l.cache["ReplicatedStorage/Oathsteel/Client/Focus"]
local n = 0
local function shot(what)
	n += 1
	local bad = dump(l, ("shots/%s_%d_%s.json"):format(name, n, what))
	for _, b in bad do print(name, what, b) end
end
shot("Play")
menu.sel.mode = "Arena"
menu:open("Play")
l.run(0.4)
shot("Arena")
menu.sel.mode = "Duel"
for _, s in { "Story", "Heroes", "Style", "Learn", "Settings" } do
	menu:open(s)
	l.run(0.4)
	shot(s)
end
