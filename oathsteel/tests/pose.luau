-- writes the bones of heroes in chosen poses, for art/render.py --pose:
--   lune run pose.luau out.json Wukong/guard/2 Wukong/attack/heavy/3/0.9 Quillon/idle/hero ...
-- attack: kind, side, moment (1 = impact). The bones are in the space the models were built in.
local fs, luau, roblox, serde = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox"), require("@lune/serde")
local args = require("@lune/process").args
local env = {}
for k, v in roblox do env[k] = v end
env.warn, env.shared, env.task, env.workspace, env.os = warn, {}, require("@lune/task"), {}, { clock = function() return 0 end }
local cache = {}
local function ref(path) return setmetatable({ __p = path }, { __index = function(_, k)
	if k == "Parent" then return ref(path:match("^(.*)/[^/]+$") or "") end
	if k == "GetService" then return function(_, s) return ref(s) end end
	if k == "WaitForChild" or k == "FindFirstChild" then return function(_, s) return ref(path .. "/" .. s) end end
	return ref(path == "" and k or path .. "/" .. k) end }) end
env.game = ref("")
local function req(r)
	local p = rawget(r, "__p")
	if cache[p] ~= nil then return cache[p] end
	local e = table.clone(env) e.script, e.require = ref(p), req
	cache[p] = luau.load(fs.readFile("../src/" .. p .. ".luau"), { debugName = p, environment = e })()
	return cache[p]
end
local C = "ReplicatedStorage/Oathsteel/Client/"
local Models = req(ref(C .. "Models"))
local Looks = req(ref(C .. "HeroBuilder")).Looks
Models.build = function(hero)
	local m, places = roblox.Instance.new("Model"), {}
	local root = roblox.Instance.new("Part") root.Parent = m m.PrimaryPart = root
	m:SetAttribute("Scale", Looks[hero].scale or 1)
	for _, b in req(ref(C .. "HeroBuilder")).Bones do places[b] = { C0 = roblox.CFrame.new() } end
	return m, places, function() end, {}
end
local Animator = req(ref(C .. "Animator"))
local Heroes = req(ref("ReplicatedStorage/Oathsteel/Shared/Heroes"))
local S = req(ref("ReplicatedStorage/Oathsteel/Shared/Config")).State
local out = {}
for i = 2, #args do
	local a = args[i]:split("/")
	math.randomseed(7)
	local rig = Animator.new(a[1], 1)
	local id = roblox.CFrame.new()
	local here = id
	local s = { st = S.Idle, t = 0, len = 0, wind = 0, seq = 0, dir = 1, guard = 1 }
	local function idle(n) for _ = 1, n do rig:update(1 / 60, s, id) end end
	if a[2] == "guard" then s.guard = tonumber(a[3]) idle(90)
	elseif a[2] == "idle" then s.show = a[3] idle(90)
	elseif a[2] == "stance" then s.stance = a[3] idle(90)
	elseif a[2] == "run" then s.running = true for n = 1, 40 + tonumber(a[3] or 0) do here = roblox.CFrame.new(0, 0, -n / 60 * 14) rig:update(1 / 60, s, here) end
	elseif a[2] == "walk" then 
		-- walk/frame/side/ahead: studs a second to the right and to the front
		for n = 1, 40 + tonumber(a[3] or 0) do here = roblox.CFrame.new(n / 60 * tonumber(a[4] or 5), 0, -n / 60 * tonumber(a[5] or 0)) rig:update(1 / 60, s, here) end
	elseif a[2] == "attack" then
		local hero, dir = Heroes.ById[a[1]], tonumber(a[4])
		s.guard = dir idle(60)
		local m = hero.moves and hero.moves[a[3]] or nil
		if not m then for _, x in hero.moves or {} do if x.id == a[3] or x.k == a[3] then m = x break end end end
		m = m or { k = a[3], a = a[6] or "swing" }
		if a[6] then m = table.clone(m) m.a = a[6] end
		s.st, s.seq, s.dir, s.wind, s.len, s.move = S.Attack, 1, dir, 0.7, 1.3, m
		local stop = tonumber(a[5]) * 0.7
		while s.t < stop do s.t += 1 / 60 rig:update(1 / 60, s, id) end
	else
		s.st, s.seq, s.len = S[a[2]], 1, tonumber(a[4] or 0.9)
		rig.hitDir, rig.dodgeSide = tonumber(a[5] or 2), tonumber(a[5] or 1)
		local stop = tonumber(a[3] or 0.4)
		while s.t < stop do s.t += 1 / 60 rig:update(1 / 60, s, id) end
	end
	local pose = { hero = a[1], root = { here.X / rig.scale, here.Z / rig.scale, 0 }, name = args[i] }
	for b, w in rig.w do
		local c = w.C0
		local p, r = c.Position / rig.scale, c.Rotation
		local X, Y, Z = r.RightVector, r.UpVector, -r.LookVector
		pose[b] = { X.X, Y.X, Z.X, p.X, X.Y, Y.Y, Z.Y, p.Y, X.Z, Y.Z, Z.Z, p.Z, 0, 0, 0, 1 }
	end
	out[#out + 1] = pose
end
fs.writeFile(args[1], serde.encode("json", out))
print(#out, "poses")
