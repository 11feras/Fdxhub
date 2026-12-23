-- Run once in Studio's command bar (HTTP requests must be allowed): fetches dist/oathsteel.json and the hero files of
-- dist/art, and puts the game in the open place. Run it again after a lost connection: it goes on where it stopped.
local URL = "https://raw.githubusercontent.com/11feras/Fdxhub/claude/charming-rubin-3jw0xq/oathsteel/dist/"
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
	for n, k in { Intent = "RemoteEvent", Lobby = "RemoteEvent", Event = "RemoteEvent", Move = "UnreliableRemoteEvent", Snapshot = "UnreliableRemoteEvent", Art = "RemoteFunction" } do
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

-- one hero file: kept as text, because text is all a place can hold
local function hero(home, name, about, body)
	assert(#body == about.size, name .. " did not arrive whole")
	local data, sum = buffer.fromstring(body), 0
	for i = 0, #body - 1 do sum += buffer.readu8(data, i) end
	assert(sum % 65521 == about.sum, name .. " arrived damaged")
	local text = buffer.tostring(game:GetService("EncodingService"):Base64Encode(data))
	local set = Instance.new("Folder")
	set.Name = name
	for i = 1, about.pieces do
		local v = Instance.new("StringValue")
		v.Name, v.Value, v.Parent = tostring(i), text:sub((i - 1) * 200000 + 1, i * 200000), set
	end
	set:SetAttribute("Sum", about.sum)
	local old = home:FindFirstChild(name)
	if old then old:Destroy() end
	set.Parent = home
end
local function heroes(pack, get)
	local home, done = find(game, { "ServerStorage", "OathsteelArt" }, true), 0
	for name, about in pack.art do
		local old = home:FindFirstChild(name)
		if not (old and old:GetAttribute("Sum") == about.sum and #old:GetChildren() == about.pieces) then hero(home, name, about, get(name)) end
		done += 1
		S.heroes = done
	end
	return done
end

if URL_ONLY_TEST then return install, heroes end
task.spawn(function()
	local ok, err = pcall(function()
		local http = game:GetService("HttpService")
		local body = http:GetAsync(URL .. "oathsteel.json?t=" .. os.time(), true)
		S.state, S.size = "downloaded", #body
		local pack = http:JSONDecode(body)
		S.scripts, S.version = install(pack), pack.version
		S.state = "heroes"
		heroes(pack, function(name)
			for try = 1, 4 do
				local got, data = pcall(http.GetAsync, http, URL .. "art/" .. name .. ".bin?t=" .. pack.art[name].sum, true)
				if got and #data == pack.art[name].size then return data end
				S.trouble = name .. ": " .. (got and "came in " .. #data .. " bytes" or tostring(data))
				task.wait(try)
			end
			error(S.trouble)
		end)
	end)
	S.state, S.err = ok and "installed" or "failed", not ok and tostring(err) or nil
	print("Oathsteel:", S.state, S.version or S.err)
end)
return S.state
