-- OATHSTEEL Dominion rules: unit tests. Run with: lune run unit.luau dominion
local RS = game:GetService("ReplicatedStorage")
local Shared = RS.Oathsteel.Shared
local Config, Heroes, Sim = require(Shared.Config), require(Shared.Heroes), require(Shared.CombatSim)
local Maps, Field, Dom, Feats = require(Shared.Maps), require(Shared.Field), require(Shared.Dominion), require(Shared.Feats)
local S, D, DT = Config.State, Config.Dominion, Config.Tick

-- eight fighters who stand still in their yards; "1a".."1d" against "2a".."2d"
local function field(map, heroes)
	local ground = Maps.ground(map or "Frosthold", "Dominion")
	local s = Sim.new({ field = Field.new(ground), sight = D.Sight, revives = true })
	local d = Dom.new(s, ground, 3)
	for i, n in { "a", "b", "c", "d" } do
		for t = 1, 2 do s:add(t .. n, heroes and heroes[(i - 1) * 2 + t] or "Quillon", t, 0, 0, 0) d:join(t .. n) end
	end
	d.muster = function() end -- soldiers only where a test asks for them
	local log = {}
	return s, d, log
end
local function run(s, d, log, t, each)
	for _ = 1, math.ceil(t / DT) do
		if each then each() end
		s:step(DT)
		d:step(DT, s:drain())
		for _, e in d:drain() do log[#log + 1] = e end
	end
end
local function saw(log, kind, from)
	for i = from or 1, #log do if log[i].e == kind then return log[i] end end
end
local function put(s, id, x, z, yaw) local f = s.f[id] f.x, f.z, f.yaw = x, z, yaw or f.yaw return f end
local function kill(s, id, by, kind) s:hurt(s.f[id], 999, by and s.f[by], kind or "light") end

local T = {}
T["everyone arrives in the own yard, looking at the field"] = function()
	for _, m in Maps.of("Dominion") do
		local s, d = field(m)
		for id, w in d.who do
			local f = s.f[id]
			assert((w.team == 1) == (f.z > 60), id .. " stands at " .. f.z)
			assert(-math.cos(f.yaw) * f.z < 0, "looks the wrong way")
			for id2, w2 in d.who do if id2 ~= id then assert(s:dist(f, w2.f) > 4.8, "two on one place") end end
		end
	end
end
T["one hero takes a zone, two are faster, an enemy stops it"] = function()
	local s, d, log = field()
	local a, z = d.zones[1], nil
	put(s, "1a", a.x, a.z) run(s, d, log, 5) assert(a.owner == 0 and a.by == 1 and a.cap > 0.8, "still filling: " .. a.cap)
	run(s, d, log, 0.8) z = saw(log, "taken") assert(a.owner == 1 and z.zone == "A" and z.team == 1 and d.who["1a"].caps == 1, "taken")
	assert(d.score[1] == 100 + math.floor(d.hold[1]), "a zone is worth 100 at once: " .. d.score[1])
	local c = d.zones[3]
	put(s, "2a", c.x, c.z) put(s, "2b", c.x + 6, c.z) run(s, d, log, 3.9) assert(c.owner == 2, "two heroes need less than four seconds")
	-- contested: nothing moves
	put(s, "1b", c.x - 6, c.z) run(s, d, log, 3) assert(c.owner == 2 and c.contested and math.abs(c.cap + 1) < 0.01, "contested")
	-- alone against the enemy's colour: first it goes, then ours comes
	put(s, "2a", 0, -90) put(s, "2b", 6, -90) run(s, d, log, 3.8) assert(c.owner == 0 and saw(log, "lost").team == 2, "wiped out first")
	run(s, d, log, 5.6) assert(c.owner == 1, "then taken")
	-- left half done, it flows back
	put(s, "2a", a.x, a.z) put(s, "1a", 0, 90) run(s, d, log, 2) assert(a.cap < 0.7) put(s, "2a", 0, -90) run(s, d, log, 4) assert(a.owner == 1 and a.cap == 1, "flows back")
end
T["zones pay, a hero inside pays more, the middle pays the most by itself"] = function()
	local s, d, log = field()
	for _, z in d.zones do z.owner, z.cap = 1, 1 end
	run(s, d, log, 10) assert(math.abs(d.hold[1] - 33) < 0.3 and d.score[1] == 300 + math.floor(d.hold[1] + 1e-6), "all three for ten seconds: " .. d.hold[1])
	local h = d.hold[1]
	put(s, "1a", d.zones[1].x, d.zones[1].z) put(s, "1b", d.zones[2].x, d.zones[2].z) run(s, d, log, 10)
	assert(math.abs(d.hold[1] - h - 39) < 0.3, "one zone held by a hero: " .. d.hold[1] - h)
	assert(math.abs(d.who["1a"].renown - 7) < 0.2 and d.who["1b"].renown < 1, "renown for holding A, none for B")
	put(s, "2a", d.zones[1].x + 5, d.zones[1].z) h = d.who["1a"].renown run(s, d, log, 10)
	assert(math.abs(d.who["1a"].renown - h - 6) < 0.2 and math.abs(d.who["2a"].renown - 5) < 0.2, "and for fighting over it: " .. d.who["1a"].renown - h)
end
T["a quiet own zone heals"] = function()
	local s, d, log = field()
	d.zones[1].owner, d.zones[1].cap = 1, 1
	local f = put(s, "1a", d.zones[1].x, d.zones[1].z)
	s:hurt(f, 40, nil, "bleed") local hp = f.hp run(s, d, log, 2.9) assert(f.hp == hp, "not right after a blow") run(s, d, log, 3) assert(f.hp > hp + 7, "heals")
end
T["a thousand points break the enemy, ground taken back rallies them"] = function()
	local s, d, log = field()
	d.zones[1].owner, d.zones[1].cap, d.zones[3].owner, d.zones[3].cap = 1, 1, 1, 1
	d.hold[1] = 799 run(s, d, log, 1.2) assert(d.score[1] == 1000 and d.breaking[2] and not d.breaking[1] and saw(log, "breaking").team == 2, "breaking")
	kill(s, "2a", "1a") run(s, d, log, 16) assert(s.f["2a"].dead and d.who["2a"].wait == 0, "nobody comes back while the team breaks")
	local c = d.zones[3]
	put(s, "2b", c.x, c.z) run(s, d, log, 4) assert(c.owner == 0 and not d.breaking[2] and saw(log, "rally").team == 2 and d.score[1] <= 900, "rally: " .. d.score[1])
	assert(not s.f["2a"].dead and s.f["2a"].z < -60, "back in the yard at once")
end
T["a broken team without anybody standing has lost"] = function()
	local s, d, log = field()
	d.zones[1].owner, d.zones[1].cap, d.zones[3].owner, d.zones[3].cap = 1, 1, 1, 1
	d.hold[1] = 800 run(s, d, log, 0.1) assert(d.breaking[2])
	for _, n in { "a", "b", "c" } do kill(s, "2" .. n, "1a") end run(s, d, log, 1) assert(d.winner == nil, "one is left")
	kill(s, "2d", "1b") run(s, d, log, 0.1) assert(d.winner == 1, "won")
	-- without breaking, losing everybody is only a pause
	local s2, d2, l2 = field()
	for _, n in { "a", "b", "c", "d" } do kill(s2, "2" .. n, "1a") end run(s2, d2, l2, 5) assert(d2.winner == nil) run(s2, d2, l2, 8) assert(not s2.f["2a"].dead)
end
T["respawn takes twelve seconds, fifteen after an execution"] = function()
	local s, d, log = field()
	kill(s, "2a", "1a") run(s, d, log, 11.8) assert(s.f["2a"].dead) run(s, d, log, 0.4) assert(not s.f["2a"].dead and saw(log, "back").id == "2a")
	assert(s.f["2a"].safeT > 0 and s:hurt(s.f["2a"], 10, s.f["1a"], "light") == 0, "nobody is cut down on arrival")
	local a, v = put(s, "1a", 0, 10, 0), put(s, "2b", 0, 4)
	a.exec = { target = "2b", till = 1e9 } kill(s, "2b", "1a", "heavy") a.exec = { target = "2b", till = 1e9 }
	assert(s:tryExecute(a), "execution") run(s, d, log, 12.5) assert(v.dead and v.executed, "still down") run(s, d, log, 2.8) assert(not v.dead, "back after fifteen")
	assert(d.who["1a"].renown == D.Gain.Kill * 2 + D.Gain.Zone, "renown for two, and for the middle taken meanwhile")
end
T["a fallen friend is helped up, a finished one is not"] = function()
	local s, d, log = field()
	local a, v = put(s, "1a", 0, 40, 0), put(s, "1b", 0, 36)
	kill(s, "1b", "2a") run(s, d, log, 0.5) s:press("1a", "gb") run(s, d, log, 0.1) assert(a.st == S.Revive, "state " .. a.st)
	run(s, d, log, 3.5) assert(v.dead, "four seconds") run(s, d, log, 0.6) assert(not v.dead and v.hp == math.floor(v.maxHp / 2) and a.st == S.Idle and d.who["1b"].wait == nil and d.who["1a"].raised == 1, "revived")
	-- a blow breaks it, walking away ends it
	run(s, d, log, 2) kill(s, "1b", "2a") run(s, d, log, 0.2) s:press("1a", "gb") run(s, d, log, 1) assert(a.st == S.Revive)
	s:stagger(a, 0.4) run(s, d, log, 1) assert(v.dead and a.st == S.Idle) s:press("1a", "gb") run(s, d, log, 0.5) s:setMove("1a", 1, 0) run(s, d, log, 0.2) assert(a.st == S.Idle, "walked away") s:setMove("1a", 0, 0)
	v.executed = true s:press("1a", "gb") run(s, d, log, 0.2) assert(a.st ~= S.Revive, "finished for good")
	-- an enemy within reach comes first
	v.executed = false run(s, d, log, 1.5) put(s, "1a", 0, 40, 0) put(s, "2a", 0, 35) s:lock("1a", "2a") s:press("1a", "gb") run(s, d, log, 0.1) assert(a.st == S.Grab, "a grab for the enemy: " .. a.st)
end
T["help for a kill counts, a fall belongs to whoever struck last"] = function()
	local s, d, log = field()
	s:hurt(s.f["2a"], 10, s.f["1b"], "light") run(s, d, log, 3) kill(s, "2a", "1a") run(s, d, log, 0.1)
	local a, b = d.who["1a"], d.who["1b"]
	assert(a.kills == 1 and b.kills == 0 and b.assists == 1 and a.renown == D.Gain.Kill and b.renown == D.Gain.Assist, "assist")
	s:hurt(s.f["2b"], 10, s.f["1b"], "light") kill(s, "2b", nil, "bleed") run(s, d, log, 0.1) assert(b.kills == 1, "bled out")
end
T["a stranger is blocked toward the side he comes from"] = function()
	local s = field()
	local v = put(s, "1a", 0, 0, 0) -- looks to -z
	put(s, "2a", 0, -7) s:lock("1a", "2a")
	local l, r, h = put(s, "2b", -7, 0), put(s, "2c", 7, 1), put(s, "2d", 0.5, -12)
	l.dir, r.dir, h.dir, s.f["2a"].dir = 3, 1, 2, 2
	assert(s:need(v, l) == 2 and s:need(v, r) == 3 and s:need(v, h) == 1, "left, right, ahead")
	assert(s:need(v, s.f["2a"]) == 3, "the locked enemy still strikes from the mirrored side")
	-- in the fight itself
	s:setGuard("1a", 2) for _, id in { "2a", "2b", "2c", "2d" } do s.f[id].yaw = Sim.bearing(s.f[id], v) end
	for _ = 1, 20 do s:step(DT) end
	s:lock("2b", "1a") s:setGuard("2b", 3) s:press("2b", "light")
	for _ = 1, 50 do s:step(DT) end
	local b for _, e in s.events do if e.e == "block" and e.id == "1a" and e.by == "2b" then b = true end end
	assert(b and v.hp == v.maxHp, "blocked a stranger's blow from the left")
end
T["a crowd cannot juggle one fighter"] = function()
	local s = field()
	local v = put(s, "1a", 0, 0, 0)
	local function strike(id) local f = s.f[id] f.x, f.z = 0, 6 f.yaw, f.st, f.t, f.wind, f.done, f.move, f.dir = 0, S.Attack, 1, 1, false, f.hero.moves.H1, 1 f.worth = f.move.d local hp = v.hp s:resolve(f, v) return hp - v.hp end
	local one = strike("2a") local two = strike("2b") local three = strike("2c")
	assert(one > 15 and math.abs(two / one - 0.75) < 0.05 and math.abs(three / one - 0.25) < 0.05, one .. " " .. two .. " " .. three)
end
T["walls stop blades, drops only take the thrown"] = function()
	local s = field()
	-- on both sides of the hall at -36,-38
	local a, b = put(s, "1a", -19.5, -30, math.pi / 2), put(s, "2a", -52.5, -30)
	assert(not s:sees(a, b))
	put(s, "1a", -72, 70, math.pi) put(s, "2a", -72, 76)
	-- walking into the gorge is not possible
	local w = put(s, "1b", -88, 12, 0)
	s:setMove("1b", -1, 0) for _ = 1, 180 do s:step(DT) end assert(not w.dead and w.x > -94, "walked to " .. w.x)
	s:setMove("1b", 0, 0) s:shove(w, { x = 0, z = 12, id = "2a" }, 14, 0.75) w.st, w.t, w.len = S.Thrown, 0, 0.95
	for _ = 1, 60 do s:step(DT) end assert(w.dead and w.fell, "thrown into the gorge")
end
T["soldiers fight over the middle and fall to a swing"] = function()
	local s, d, log = field()
	d.muster = nil
	run(s, d, log, 45)
	local n, far = { 0, 0 }, 0
	for _, k in d.soldiers do n[k.team] += 1 far = math.max(far, math.abs(k.x)) end
	assert(n[1] > 1 and n[2] > 1 and #d.soldiers <= D.Most * 2 and far <= 24, n[1] .. " against " .. n[2])
	assert(d.zones[2].contested or d.zones[2].owner == 0, "even without heroes")
	-- a hero walks into the enemy's soldiers and swings
	local w = d.who["1a"]
	local seen, before = 0, d.hold[1]
	for i = 1, 14 do
		local t for _, k in d.soldiers do if k.team == 2 then t = k end end
		if t then put(s, "1a", t.x, t.z + 5, 0) end
		s:press("1a", "light") run(s, d, log, 1.2)
	end
	seen = w.culled
	assert(seen >= 10 and d.hold[1] - before >= seen * D.Soldier and w.renown >= seen * D.Gain.Soldier, "cut down " .. seen)
	assert(d.zones[2].owner == 1, "the middle goes to the team that pushes")
end
T["renown opens feats, one after the other"] = function()
	local s, d, log = field(nil, { "Bellwarden", "Nezha", "Runewife", "Quillon", "Nezha", "Quillon", "Quillon", "Quillon" })
	local w = d.who["1a"] -- heavy: mend, skin, roar, stones
	assert(not d:feat("1a", 1), "nothing without renown")
	d:earn(w, 49) assert(w.level == 0) d:earn(w, 1) assert(w.level == 1 and saw(d.events, "level").level == 1)
	s:hurt(w.f, 50, nil, "x") local hp = w.f.hp
	assert(d:feat("1a", 1) and w.f.st == S.Cast and not d:feat("1a", 2), "casts") run(s, d, log, 4.5) assert(w.f.hp > hp + 30, "healed " .. w.f.hp - hp)
	assert(not d:feat("1a", 1), "cools down") run(s, d, log, 47) assert(d:feat("1a", 1), "ready again")
	run(s, d, log, 1) d:earn(w, 400) assert(w.level == 4)
	-- a blow breaks the concentration and nothing is lost
	assert(d:feat("1a", 2)) s:stagger(w.f, 0.3) run(s, d, log, 1) assert(w.f.shield == 0 and d:feat("1a", 2)) run(s, d, log, 1) assert(w.f.shield == 35, "iron skin")
	run(s, d, log, 10.5) assert(w.f.shield == 0, "wears off")
	-- roar
	put(s, "1a", 0, 30, 0) local v = put(s, "2a", 0, 20) v.sta = 40 d:feat("1a", 3) run(s, d, log, 0.6) assert(v.sta < 10 and v.weakT > 0, "roar")
	-- stones fall where the enemy stood, a moment later
	s:lock("1a", "2a") run(s, d, log, 2) local h = v.hp d:feat("1a", 4) run(s, d, log, 1.5) assert(v.hp == h and saw(log, "feat", #log - 3), "a warning first") run(s, d, log, 1.8) assert(v.hp < h - 40 and v.st == S.Down, "stones " .. h - v.hp)
	-- knife and passive help
	local n = d.who["1c"] d:earn(n, 130) put(s, "1c", 0, 40, 0) s:lock("1c", "2a") h = v.hp run(s, d, log, 1) d:feat("1c", 2) run(s, d, log, 1) assert(v.hp < h, "knife")
	assert(d:feat("1c", 1), "swift") run(s, d, log, 0.7) s:setMove("1c", 0, 1, true) run(s, d, log, 0.8) assert(n.f.wz > Config.Speed.Sprint * n.f.hero.speed * 1.1, "runs faster " .. n.f.wz)
	d:earn(d.who["1b"], 60) assert(s.f["1b"].medic, "medic")
end
T["every hero has a row of feats that exists"] = function()
	for _, h in Heroes.List do
		assert(Feats.Class[h.id], h.id .. " has no class")
		local set = Feats.of(h.id)
		assert(#set == 4)
		for _, k in set do assert(Feats.Kinds[k] and table.find(Feats.Order, k), k) assert(Feats.Kinds[k].passive or Feats.Kinds[k].cd > 0) end
	end
	for _, k in Feats.Order do assert(Feats.Kinds[k], k) end
end
T["the clock ends a match that will not end"] = function()
	local s, d, log = field()
	d.hold = { 300, 200 } d.time = D.TimeLimit - 0.5 run(s, d, log, 1) assert(d.winner == 1)
end

return function()
	local out, names = { pass = 0, fail = {} }, {}
	for n in T do names[#names + 1] = n end
	table.sort(names)
	for _, n in names do
		local ok, err = xpcall(T[n], debug.traceback)
		if ok then out.pass += 1 else out.fail[#out.fail + 1] = n .. ": " .. tostring(err) end
	end
	return out
end
