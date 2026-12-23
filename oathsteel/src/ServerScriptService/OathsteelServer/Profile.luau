-- OATHSTEEL saved progress: story steps, record and settings. If the first load fails, nothing is ever
-- written for that player, so a store outage cannot wipe real progress.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Oathsteel"):WaitForChild("Shared")
local Heroes = require(Shared.Heroes)
local Story = require(Shared.Story)
local Config = require(Shared.Config)
local Profile = {}

local VERSION = "OathsteelV1"
local data, canSave, dirty = {}, {}, {}
local store
local okStore = pcall(function() store = DataStoreService:GetDataStore(VERSION) end)

local function blank()
	return { story = 0, wins = 0, losses = 0, trained = false, hero = "Wukong", skin = 1, set = { Music = 0.6, Sfx = 1, Voice = 1, sens = 1, strength = Config.Strength.Default, lock = "Hold", icons = "Auto", models = "Auto", rumble = 1, dead = 0.2, swift = 1, hints = true } }
end
local function num(v, lo, hi, d)
	return type(v) == "number" and v == v and math.clamp(v, lo, hi) or d
end
-- everything read from the store or sent by a client is rebuilt field by field
local function clean(r)
	local p = blank()
	if type(r) ~= "table" then return p end
	p.story = math.floor(num(r.story, 0, #Story.Steps, 0))
	p.wins, p.losses = math.floor(num(r.wins, 0, 1e7, 0)), math.floor(num(r.losses, 0, 1e7, 0))
	p.trained = r.trained == true
	if type(r.hero) == "string" and Heroes.ById[r.hero] then p.hero = r.hero end
	p.skin = math.floor(num(r.skin, 1, 3, 1))
	local s = type(r.set) == "table" and r.set or {}
	p.set = { Music = num(s.Music, 0, 1, 0.6), Sfx = num(s.Sfx, 0, 1, 1), Voice = num(s.Voice, 0, 1, 1), sens = num(s.sens, 0.4, 2.4, 1), quality = (s.quality == "Low" or s.quality == "High" or s.quality == "Ultra") and s.quality or nil,
		strength = math.floor(num(s.strength, 1, 10, Config.Strength.Default)), rumble = num(s.rumble, 0, 1, 1), dead = num(s.dead, 0.05, 0.5, 0.2), swift = num(s.swift, 0.5, 2, 1), hints = s.hints ~= false,
		lock = (s.lock == "Toggle" or s.lock == "Always") and s.lock or "Hold", icons = (s.icons == "PlayStation" or s.icons == "Xbox") and s.icons or "Auto",
		models = (s.models == "Jointed" or s.models == "Simple") and s.models or "Auto" }
	return p
end
Profile.clean = clean
Profile.RetryWait = 1.5
function Profile.use(s) store, okStore = s, true end -- tests bring their own store

function Profile.load(player)
	if data[player] then return data[player] end
	local ok, r = false, nil
	if okStore and store then
		for try = 1, 3 do
			ok, r = pcall(store.GetAsync, store, "p_" .. player.UserId)
			if ok or player.Parent == nil then break end
			if try < 3 then task.wait(Profile.RetryWait) end
		end
	end
	if data[player] then return data[player] end
	if player.Parent == nil and ok then return clean(r) end
	data[player], canSave[player] = clean(r), ok
	return data[player]
end
function Profile.get(player) return data[player] end
function Profile.saved(player) return canSave[player] == true end

function Profile.settings(player, r)
	local p = data[player]
	if not p or type(r) ~= "table" then return end
	local c = clean({ hero = r.hero, skin = r.skin, set = r.set })
	p.hero, p.skin, p.set = c.hero, c.skin, c.set
	dirty[player] = true
end
function Profile.result(player, won)
	local p = data[player]
	if not p then return end
	if won then p.wins = p.wins + 1 else p.losses = p.losses + 1 end
	dirty[player] = true
end
function Profile.story(player, step)
	local p = data[player]
	if p and step == p.story + 1 then p.story, dirty[player] = step, true end
end
function Profile.trained(player)
	local p = data[player]
	if p then p.trained, dirty[player] = true, true end
end

function Profile.save(player)
	local p = data[player]
	if not p or not canSave[player] or not dirty[player] then return end
	dirty[player] = nil
	local ok, err = pcall(function()
		store:UpdateAsync("p_" .. player.UserId, function(old)
			local o = clean(old)
			local new = table.clone(p)
			new.story, new.wins, new.losses = math.max(p.story, o.story), math.max(p.wins, o.wins), math.max(p.losses, o.losses)
			new.trained = p.trained or o.trained
			return new
		end)
	end)
	if not ok then
		dirty[player] = true
		warn("[Oathsteel] save failed: " .. tostring(err))
	end
end
function Profile.forget(player)
	Profile.save(player)
	data[player], canSave[player], dirty[player] = nil, nil, nil
end

function Profile.run()
	task.spawn(function()
		while true do
			task.wait(75)
			for _, p in Players:GetPlayers() do Profile.save(p) end
		end
	end)
	game:BindToClose(function()
		local left = 0
		for _, p in Players:GetPlayers() do
			left = left + 1
			task.spawn(function() Profile.save(p) left = left - 1 end)
		end
		local t = os.clock()
		while left > 0 and os.clock() - t < 20 do task.wait() end
	end)
end

return Profile
