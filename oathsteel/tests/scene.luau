-- writes one map as numbers for art/ground_view.mjs:  lune run scene.luau Frosthold Dominion out.json
-- every part with its place, size and colour, and every filling of the terrain in its order
local process, fs, serde, roblox = require("@lune/process"), require("@lune/fs"), require("@lune/serde"), require("@lune/roblox")
local id, mode, out = process.args[1], process.args[2] or "Duel", process.args[3]
local fills, colours, watch = {}, {}, {}
local function nums(c) return { c:GetComponents() } end
local function hook(name, fn) watch[name] = fn end
hook("Clear", function() fills = {} end)
hook("FillBlock", function(_, c, s, m) table.insert(fills, { "b", nums(c), { s.X, s.Y, s.Z }, m.Name }) end)
hook("FillCylinder", function(_, c, h, r, m) table.insert(fills, { "c", nums(c), { r, h, r }, m.Name }) end)
hook("FillBall", function(_, p, r, m) table.insert(fills, { "s", nums(roblox.CFrame.new(p)), { r, r, r }, m.Name }) end)
hook("SetMaterialColor", function(_, m, c) colours[m.Name] = { c.R, c.G, c.B } end)
local l = require("./rig")({ plain = true, watch = watch })
for _, k in { "WaterColor", "WaterReflectance", "WaterTransparency", "WaterWaveSize", "WaterWaveSpeed" } do pcall(roblox.implementProperty, "Terrain", k, function() return 0 end, function() end) end
local base = "ReplicatedStorage/Oathsteel/"
local World, Grounds, Maps, Field = l.req(base .. "Client/World"), l.req(base .. "Client/Grounds"), l.req(base .. "Shared/Maps"), l.req(base .. "Shared/Field")
World.build(true)
World.mood(Maps.ById[id].mood)
local g = Maps.ground(id, mode)
local clock = os.clock()
Grounds.open(id, mode, Field.new(g))
local took = os.clock() - clock
if g.zones then
	Grounds.zones({ { owner = 1, cap = 1 }, { owner = 0, cap = 0.5 }, { owner = 2, cap = -1 } }, 1)
	for _ = 1, 200 do Grounds.step(0.05, roblox.Vector3.zero, 0) end
end
local parts, kinds, lamps = {}, {}, 0
local root = l.workspace:FindFirstChild("OathWorld")
local names = {}
for _, i in root:GetDescendants() do
	if i:IsA("BasePart") and i.Transparency < 1 and not i:FindFirstAncestor("OathHall") then
		local s = i.Size
		local lamp = i:FindFirstChildOfClass("PointLight")
		if lamp then lamps += 1 end
		table.insert(parts, { i.ClassName == "CornerWedgePart" and "Corner" or i.ClassName == "WedgePart" and "Wedge" or i.Shape.Name, nums(i.CFrame), { s.X, s.Y, s.Z }, { i.Color.R, i.Color.G, i.Color.B }, i.Material.Name, i.Transparency, lamp and { lamp.Range, lamp.Brightness, lamp.Color.R, lamp.Color.G, lamp.Color.B } or 0 })
		names[i.Material.Name] = (names[i.Material.Name] or 0) + 1
	end
end
print(("%s %s: %d parts, %d lamps, %d fillings, %.2f s"):format(id, mode, #parts, lamps, #fills, took))
for _, e in l.errors do print("ERROR", e) end
if out then fs.writeFile(out, serde.encode("json", { parts = parts, fills = fills, colours = colours, mood = Maps.ById[id].mood })) end
Grounds.close()
assert(root:FindFirstChild("Causeway") and not root:FindFirstChild("Ground"), "the causeway did not come back")
