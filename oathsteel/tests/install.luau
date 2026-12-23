-- The installer against a pretend place: replaces old scripts, keeps strangers, refuses broken packages.
local fs, roblox, luau, serde = require("@lune/fs"), require("@lune/roblox"), require("@lune/luau"), require("@lune/serde")
local b64 = require("./b64")
local pack = serde.decode("json", fs.readFile("../dist/oathsteel.json"))
local place = roblox.Instance.new("Folder")
local function svc(n)
	local s = place:FindFirstChild(n)
	if not s then s = roblox.Instance.new("Folder") s.Name = n s.Parent = place end
	return s
end
for _, n in { "ReplicatedStorage", "ReplicatedFirst", "ServerScriptService", "ServerStorage", "StarterPlayer", "Players" } do svc(n) end
local sps = roblox.Instance.new("Folder") sps.Name = "StarterPlayerScripts" sps.Parent = svc("StarterPlayer")
local function put(path, kind, src)
	local p = place
	for i, n in path do
		local c = p:FindFirstChild(n)
		if not c then c = roblox.Instance.new(i == #path and kind or "Folder") c.Name = n c.Parent = p end
		p = c
	end
	if src then p.Source = src end
	return p
end
put({ "ReplicatedStorage", "Oathsteel", "Client", "Hud" }, "ModuleScript", "old")
put({ "ReplicatedStorage", "Oathsteel", "Client", "Gone" }, "ModuleScript", "old")
put({ "ServerStorage", "OathsteelStage" }, "ModuleScript", "old")
put({ "ServerStorage", "MyThing" }, "ModuleScript", "mine")
put({ "ServerScriptService", "Other" }, "Script", "mine")
local built = 0
local players = {}
local game_ = setmetatable({}, { __index = function(_, k)
	if k == "GetService" then return function(_, n) return n == "Players" and players or n == "EncodingService" and { Base64Encode = function(_, b) return b64.encode(b) end } or svc(n) end end
	return nil
end })
local ws = roblox.Instance.new("Folder")
local env = setmetatable({ URL_ONLY_TEST = true, shared = {}, game = game_, workspace = ws, Instance = roblox.Instance,
	S = {}, require = function(m) return { build = function() built += 1 end, quality = function() end, mood = function() end } end }, { __index = getfenv() })
local install, heroes = luau.load(fs.readFile("../tools/install.luau"), { environment = env })()
local bad = table.clone(pack)
bad.bytes = pack.bytes - 5
assert(not pcall(install, bad), "a damaged package was accepted")
assert(place.ReplicatedStorage.Oathsteel.Client.Hud.Source == "old", "a damaged package changed the place")
local n = install(pack)
local count = 0
for _, d in place:GetDescendants() do if d:IsA("LuaSourceContainer") then count += 1 end end
assert(n == pack.count and count == pack.count + 2, "expected " .. pack.count + 2 .. " scripts, found " .. count)
assert(place.ReplicatedStorage.Oathsteel.Client.Hud.Source ~= "old", "old Hud is still there")
assert(not place.ReplicatedStorage.Oathsteel.Client:FindFirstChild("Gone"), "a dead script stayed")
assert(place.ServerStorage.MyThing.Source == "mine" and place.ServerScriptService.Other.Source == "mine", "somebody else's script was touched")
assert(place.ReplicatedStorage.Oathsteel.Remotes.Move.ClassName == "UnreliableRemoteEvent", "remote missing")
assert(built == 1 and players.CharacterAutoLoads == false, "world not built")
install(pack)
count = 0
for _, d in place:GetDescendants() do if d:IsA("LuaSourceContainer") then count += 1 end end
assert(count == pack.count + 2, "installing twice doubled scripts")
-- the hero files: whole, in pieces Studio can hold, and only what is missing the second time
local asked = 0
local function get(name) asked += 1 return fs.readFile("../dist/art/" .. name .. ".bin") end
assert(not pcall(heroes, pack, function(name) return get(name):sub(2) end), "half a hero was accepted")
asked = 0
local two = { art = { Wukong = pack.art.Wukong, Quillon = pack.art.Quillon } }
heroes(two, get)
local text = {}
for i = 1, pack.art.Wukong.pieces do text[i] = place.ServerStorage.OathsteelArt.Wukong[tostring(i)].Value end
assert(buffer.tostring(b64.decode(buffer.fromstring(table.concat(text)))) == fs.readFile("../dist/art/Wukong.bin"), "a hero changed on the way")
heroes(two, get)
assert(asked == 2, "heroes were fetched twice")
print("installer ok,", n, "scripts")
