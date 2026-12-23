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
local heroes = 0
for hero, about in pack.art do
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
print("place ok,", seen, "scripts", heroes, "model files")
