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
local N, shard, of, salt = tonumber(args[1]) or 6, tonumber(args[2]) or 0, tonumber(args[3]) or 1, tonumber(args[4]) or 0
local S, O = ref("ReplicatedStorage/Oathsteel/Shared"), ref("ServerScriptService/OathsteelServer")
local Config, Heroes, Sim, Bot = req(S.Config), req(S.Heroes), req(S.CombatSim), req(O.BotBrain)
if fs.isFile("tune.txt") then
	for id, hp, pw in fs.readFile("tune.txt"):gmatch("(%w+) ([%d%.]+) ([%d%.]+)") do
		local h = Heroes.ById[id]
		h.hp = tonumber(hp)
		for _, m in h.moves do m.d = math.floor(m.d * tonumber(pw) * 10 + 0.5) / 10 end
	end
end
local DT, wins, games, time, vs = Config.Tick, {}, {}, {}, {}
for i, a in Heroes.List do
	for j, b in Heroes.List do
		if i ~= j and (i * 20 + j) % of == shard then
			for k = 1, N do
				local s = Sim.new({ radius = 40 })
				s:add("a", a.id, 1, 0, 5, 0) s:add("b", b.id, 2, 0, -5, math.pi) s:lock("a", "b") s:lock("b", "a")
				local x, y, t = Bot.new("a", 3, i * 1009 + j * 31 + (k + salt) * 7919), Bot.new("b", 3, j * 2003 + i * 57 + (k + salt) * 104729), 0
				while t < 240 and not s.f.a.dead and not s.f.b.dead do x:step(s, DT) y:step(s, DT) s:step(DT) t += DT s:drain() end
				local w = s.f.b.dead and a.id or s.f.a.dead and b.id
				for _, h in { a.id, b.id } do games[h] = (games[h] or 0) + 1 time[h] = (time[h] or 0) + t end
				if w then wins[w] = (wins[w] or 0) + 1 end
				vs[a.id .. b.id] = (vs[a.id .. b.id] or 0) + (w == a.id and 1 or 0)
			end
		end
	end
end
for _, h in Heroes.List do print(h.id, wins[h.id] or 0, games[h.id] or 0, time[h.id] or 0) end
