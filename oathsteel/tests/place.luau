-- Checks a finished place file: every script is there word for word, every hero file comes out of its text whole.
--   lune run place.luau /path/Oathsteel.rbxl
local fs, roblox, serde = require("@lune/fs"), require("@lune/roblox"), require("@lune/serde")
local place = roblox.deserializePlace(fs.readFile(require("@lune/process").args[1]))
local b64 = require("./b64")
local pack = serde.decode("json", fs.readFile("../dist/oathsteel.json"))
local seen = 0
for _, s in pack.scripts do
	local p = place
	for _, n in s.at do p = assert(p:FindFirstChild(n), table.concat(s.at, "/") .. " is missing") end
	local i
	for _, c in p:GetChildren() do if c.Name == s.name and c:IsA("LuaSourceContainer") then i = c end end
	assert(i and i.ClassName == s.kind, s.name .. " is missing or of another kind")
	assert(i.Source == s.src, s.name .. " differs")
	seen += 1
end
local all = 0
for _, d in place:GetDescendants() do if d:IsA("LuaSourceContainer") then all += 1 end end
assert(all == seen and seen == pack.count, "strange scripts in the place")
local root = place:GetService("ReplicatedStorage").Oathsteel
for n, k in { Intent = "RemoteEvent", Lobby = "RemoteEvent", Event = "RemoteEvent", Move = "UnreliableRemoteEvent", Snapshot = "UnreliableRemoteEvent", Art = "RemoteFunction" } do
	assert(root.Remotes[n].ClassName == k, n .. " is of the wrong kind")
end
local ws, light = place:GetService("Workspace"), place:GetService("Lighting")
assert(ws.StreamingEnabled == false and place:GetService("Players").CharacterAutoLoads == false, "place settings")
assert(#ws.OathWorld.Causeway:GetChildren() > 900 and #ws.OathWorld.OathHall:GetChildren() > 80 and not ws.OathWorld:GetAttribute("Land"), "the arena is not in the place")
assert(light:FindFirstChildOfClass("Atmosphere") and light:FindFirstChildOfClass("BloomEffect") and light.ClockTime > 17 and ws.CurrentCamera, "the light is not in the place")
local heroes, owned = 0, 0
local art, models = place:GetService("ServerStorage"):FindFirstChild("OathsteelArt"), root:FindFirstChild("Models")
local ids = fs.isFile("../dist/models.json") and serde.decode("json", fs.readFile("../dist/models.json")) or {}
for hero, m in ids do
	if m.materials then
		local ms = place:GetService("MaterialService")
		for base, v in m.materials do
			local i = assert(ms:FindFirstChild("Oath" .. base), base .. " is not in the place")
			assert(i.BaseMaterial.Name == base and i.StudsPerTile == v.tile and i.ColorMap == "rbxassetid://" .. v.maps.color and ms[base .. "Name"] == i.Name, base)
		end
		continue
	end
	-- an uploaded model: every mesh with its size, every look with its pictures
	local f = assert(models:FindFirstChild(hero), hero .. " is not in the place")
	if m.pictures then
		for k, id in m.pictures do assert(f:GetAttribute(k) == "rbxassetid://" .. id, k) end
		continue
	end
	local meshes, looks = 0, 0
	for _, c in f:GetChildren() do
		if c:IsA("MeshPart") then
			meshes += 1
			assert(c.MeshId:find("^rbxassetid://%d+$") and c.Size.Magnitude > 0.1 and c.InitialSize == c.Size and c:GetAttribute("Mid"), hero .. " " .. c.Name)
			assert((c.Name == "Body") == c.HasSkinnedMesh and (c.Name ~= "Body" or #c:GetChildren() == 20), hero .. ": bones")
		elseif c:IsA("SurfaceAppearance") then
			looks += 1
			for _, k in { "ColorMap", "NormalMap", "RoughnessMap" } do assert(c[k]:find("^rbxassetid://%d+$"), hero .. " " .. k) end
		end
	end
	local fine = f:FindFirstChild("Fine")
	assert((fine ~= nil) == (m.fine ~= nil), hero .. ": full detail")
	for k, e in m.fine and m.fine.meshes or {} do assert(#fine[k]:GetChildren() == #(e.bones or {}) and fine[k].MeshId == "rbxassetid://" .. e.id, hero .. " " .. k) end
	for page, e in m.fine and m.fine.looks or {} do for i, id in e.colours do assert(fine[page .. i].ColorMap == "rbxassetid://" .. id, hero .. " " .. page) end end
	for k, e in m.kit or {} do assert(f[k].MeshId == "rbxassetid://" .. e.id, hero .. " " .. k) end
	for k, e in m.looks or {} do assert(f[k]:IsA("SurfaceAppearance") and f[k].ColorMap == "rbxassetid://" .. e.color and (f[k].AlphaMode.Name == "Transparency") == (e.cut == true), hero .. " " .. k) end
	assert(meshes > 0 and looks >= 1 and (not m.bones or looks == 3), hero .. " is not complete")
	assert(not (art and art:FindFirstChild(hero)), hero .. " is there twice")
	owned += 1
end
for hero, about in pack.art do
	if ids[hero] then heroes += 1 continue end
	local set = place:GetService("ServerStorage").OathsteelArt[hero]
	assert(#set:GetChildren() == about.pieces, hero .. ": pieces")
	local text = {}
	for i = 1, about.pieces do
		text[i] = set[tostring(i)].Value
		assert(#text[i] <= 200000, "too long for Studio")
	end
	assert(buffer.tostring(b64.decode(buffer.fromstring(table.concat(text)))) == fs.readFile("../dist/art/" .. hero .. ".bin"), hero .. " is damaged")
	heroes += 1
end
assert(heroes == 22 and pack.art.Arena and pack.art.Grounds, "a model file is missing")
print("place ok,", seen, "scripts", heroes - owned, "model files", owned, "uploaded models")
