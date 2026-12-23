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
	cache[p] = luau.load(fs.readFile(p == "Tests" and "combat.luau" or ROOT .. p .. ".luau"), { debugName = p, environment = e, codegenEnabled = true })()
	return cache[p]
end
local r = req(ref("Tests"))()
print("pass", r.pass, "fail", #r.fail, "fights", r.fights, "avg s", r.avgSeconds, "stuck", #r.stuck, "moves", r.moves, "unused", #r.unused)
for _, f in env.shared.predict or {} do print("   ", f) end
for _, f in r.fail do print("  FAIL", f) end
local w = {} for k, v in r.wins do w[#w + 1] = { k, v } end table.sort(w, function(a, b) return a[2] > b[2] end)
for i, v in w do w[i] = v[1] .. "=" .. v[2] end print(table.concat(w, " "))
