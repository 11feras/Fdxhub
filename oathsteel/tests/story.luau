-- the whole story, played by a bot in the player's seat, against real matches of the server:
--   lune run story.luau <plays per mission> <strength of the enemies> <strength of the player> [shard of]
-- prints how often each mission is won and how long it takes; every boss has to fly into its rage
local fs, luau, roblox = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox")
local ROOT = "../src/"
local env = {}
for k, v in roblox do env[k] = v end
env.Random = { new = function(seed) local st = seed or math.random(1, 2 ^ 30) local function r() st = (st * 16807) % 2147483647 return st / 2147483647 end return {
	NextNumber = function(_, a, b) a, b = a or 0, b or 1 return a + (b - a) * r() end, NextInteger = function(_, a, b) return a + math.floor(r() * (b - a + 1)) end } end }
env.warn, env.shared, env.task, env.workspace = warn, {}, require("@lune/task"), {}
local cache = {}
local function ref(path) return setmetatable({ __p = path }, { __index = function(_, k)
	if k == "Parent" then return ref(path:match("^(.*)/[^/]+$") or "") end
	if k == "Clone" then return function() return setmetatable({ __p = path, __fresh = true }, { __index = function(_, j) if j == "Destroy" then return function() end end if j == "Name" then return "x" end return ref(path:match("^(.*)/[^/]+$"))end, __newindex = function() end }) end end
	if k == "GetDataStore" then return function() error("no store") end end
	if k == "GetService" then return function(_, s) return ref(s) end end
	if k == "WaitForChild" or k == "FindFirstChild" then return function(_, s) return ref(path .. "/" .. s) end end
	return ref(path == "" and k or path .. "/" .. k) end }) end
env.game = ref("")
local function req(r)
	local p = rawget(r, "__p")
	if cache[p] ~= nil and not rawget(r, "__fresh") then return cache[p] end
	local e = table.clone(env) e.script, e.require = ref(p), req
	cache[p] = luau.load(fs.readFile(ROOT .. p .. ".luau"), { debugName = p, environment = e, codegenEnabled = true })()
	return cache[p]
end

local args = require("@lune/process").args
local N, FOES, ME, shard, of = tonumber(args[1]) or 8, tonumber(args[2]) or 2, tonumber(args[3]) or 4, tonumber(args[4]) or 0, tonumber(args[5]) or 1
local S, O = ref("ReplicatedStorage/Oathsteel/Shared"), ref("ServerScriptService/OathsteelServer")
local Config, Story, Heroes, Bot, Match = req(S.Config), req(S.Story), req(S.Heroes), req(O.BotBrain), req(O.MatchService)
local clock = 0
env.os = { time = function() clock += 1 return clock end, clock = os.clock }
local bad = 0
for i, s in Story.Steps do
	if i % of ~= shard then continue end
	local won, time, raged, clean = 0, 0, 0, 0
	for n = 1, N do
		local hero = Heroes.List[(i * 7 + n * 3) % #Heroes.List + 1].id
		local result, rage
		local net = { event = function(_, kind, m) if kind == "result" then result = m.winner elseif kind == "rage" then rage = true end end, snap = function() end, ping = function() return 0 end }
		local player = { DisplayName = "Player" }
		local seats = { { player = player, hero = hero, skin = 1, team = 1 } }
		for _, f in Story.friends(i, FOES) do f.team = 1 table.insert(seats, f) end
		for _, f in Story.foes(i, hero, 1, 0, FOES) do f.team = 2 table.insert(seats, f) end
		local m = Match.new(i * 100 + n, "Story", seats, net, Story.Chapters[s.chapter].map, s.stand)
		m:loaded(player)
		local me = Bot.new(seats[1].id, ME, i * 1009 + n * 7919)
		local t = 0
		while not result and t < 400 do
			if m.phase == "fight" then me:step(m.sim, Config.Tick) end
			m:tick(Config.Tick)
			t += Config.Tick
		end
		if not result then print("never ends", i, s.En) bad += 1 end
		if result == 1 then won += 1 end
		if rage then raged += 1 end
		time += t
	end
	if s.boss and raged == 0 then print("no rage", s.En) bad += 1 end
	print(("%2d %-28s won %3d%%  %3ds  rage %d"):format(i, s.En, won / N * 100, time / N, raged))
end
print(bad == 0 and "story ok" or "story FAILED")
