-- Run once in Studio's command bar (HTTP requests must be allowed): fetches dist/oathsteel.json and puts the game in the open place.
local URL = "https://raw.githubusercontent.com/11feras/Fdxhub/claude/charming-rubin-3jw0xq/oathsteel/dist/oathsteel.json"
local S = { state = "waiting" }
shared.oathInstall = S

local function find(root, at, make)
	local p = root
	for i, n in at do
		local c = i == 1 and game:GetService(n) or p:FindFirstChild(n) or (n == "StarterPlayerScripts" and p:FindFirstChildOfClass(n))
		if not c then
			if not make then return nil end
			c = Instance.new("Folder")
			c.Name, c.Parent = n, p
		end
		p = c
	end
	return p
end

local function install(pack)
	-- everything is made first, so a broken download changes nothing
	assert(#pack.scripts == pack.count, "the package is not complete")
	local bytes, made = 0, {}
	for _, s in pack.scripts do
		local i = Instance.new(s.kind)
		i.Name, i.Source = s.name, s.src
		bytes += #s.src
		made[#made + 1] = { s, i }
	end
	assert(bytes == pack.bytes, "the package is damaged")
	local kept = {}
	for _, m in made do
		local home = find(game, m[1].at, true)
		for _, old in home:GetChildren() do
			if old.Name == m[1].name and old:IsA("LuaSourceContainer") then old:Destroy() end
		end
		m[2].Parent = home
		kept[m[2]] = true
	end
	-- scripts of an older version that no longer exist
	for _, at in { { "ReplicatedStorage", "Oathsteel", "Client" }, { "ReplicatedStorage", "Oathsteel", "Shared" }, { "ServerScriptService", "OathsteelServer" } } do
		for _, c in find(game, at, true):GetChildren() do
			if c:IsA("LuaSourceContainer") and not kept[c] then c:Destroy() end
		end
	end
	for _, n in { "OathsteelStage", "OathsteelTests", "OathsteelLive" } do
		local c = game:GetService("ServerStorage"):FindFirstChild(n)
		if c then c:Destroy() end
	end
	local remotes = find(game, { "ReplicatedStorage", "Oathsteel", "Remotes" }, true)
	for n, k in { Intent = "RemoteEvent", Lobby = "RemoteEvent", Event = "RemoteEvent", Move = "UnreliableRemoteEvent", Snapshot = "UnreliableRemoteEvent" } do
		local r = remotes:FindFirstChild(n)
		if r and r.ClassName ~= k then r:Destroy() r = nil end
		if not r then
			r = Instance.new(k)
			r.Name, r.Parent = n, remotes
		end
	end
	local test = workspace:FindFirstChild("OathTest")
	if test then test:Destroy() end
	game:GetService("Players").CharacterAutoLoads = false
	-- a copy is required, because Studio remembers modules it has already run
	local root = game:GetService("ReplicatedStorage").Oathsteel
	local copy = root:Clone()
	copy.Parent = root.Parent
	local ok, err = pcall(function()
		local w = require(copy.Client.World)
		w.build()
		w.quality("High")
		w.mood("arena")
	end)
	copy:Destroy()
	assert(ok, err)
	return #made
end

if URL_ONLY_TEST then return install end
task.spawn(function()
	local ok, err = pcall(function()
		local http = game:GetService("HttpService")
		local body = http:GetAsync(URL .. "?t=" .. os.time(), true)
		S.state, S.size = "downloaded", #body
		local pack = http:JSONDecode(body)
		S.scripts, S.version = install(pack), pack.version
	end)
	S.state, S.err = ok and "installed" or "failed", not ok and tostring(err) or nil
	print("Oathsteel:", S.state, S.version or S.err)
end)
return S.state
