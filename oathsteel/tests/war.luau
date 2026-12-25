-- OATHSTEEL: rules of Elimination, Skirmish and Tribute, and how they travel. Run with: lune run unit.luau war
local RS = game:GetService("ReplicatedStorage")
local Shared = RS.Oathsteel.Shared
local Config, Sim, Codec = require(Shared.Config), require(Shared.CombatSim), require(Shared.NetCodec)
local Maps, Field, War = require(Shared.Maps), require(Shared.Field), require(Shared.War)
local S, C, DT = Config.State, Config.Combat, Config.Tick

-- eight fighters who stand still; "1a".."1d" against "2a".."2d"
local function field(mode, map)
	local ground = Maps.ground(map or "Frosthold", mode)
	local s = Sim.new({ field = Field.new(ground), sight = Config.Big[mode].Sight, revives = true })
	local d = require(Shared[mode]).new(s, ground, 3)
	for _, n in { "a", "b", "c", "d" } do
		for t = 1, 2 do s:add(t .. n, "Quillon", t, 0, 0, 0) d:join(t .. n) end
	end
	d.muster = function() end -- soldiers only where a test asks for them
	return s, d, {}
end
local function run(s, d, log, t, each)
	for _ = 1, math.ceil(t / DT) do
		if each then each() end
		s:step(DT)
		d:step(DT, s:drain())
		for _, e in d:drain() do log[#log + 1] = e end
	end
end
local function saw(log, kind, from) for i = from or 1, #log do if log[i].e == kind then return log[i] end end end
local function put(s, id, x, z, yaw) local f = s.f[id] f.x, f.z, f.yaw = x, z, yaw or f.yaw return f end
local function kill(s, id, by, kind) s:hurt(s.f[id], 999, by and s.f[by], kind or "light") end
local function thing(d, id, team) for i, t in d.things do if t.id == id and (not team or t.owner == team) then return t, i end end end

local T = {}
T["elimination: four pairs, each looks at its enemy"] = function()
	for _, m in Maps.of("Elimination") do
		local s, d = field("Elimination", m)
		for _, n in { "a", "b", "c", "d" } do
			local a, b = s.f["1" .. n], s.f["2" .. n]
			local gap = s:dist(a, b)
			assert(gap > 14 and gap < 24, m .. " " .. n .. " stands " .. gap .. " apart")
			assert(math.abs(Sim.wrap(Sim.bearing(a, b) - a.yaw)) < 0.01 and math.abs(Sim.wrap(Sim.bearing(b, a) - b.yaw)) < 0.01, "looks away")
			for _, k in { "a", "b", "c", "d" } do if k ~= n then assert(s:dist(a, s.f["2" .. k]) > 34, m .. ": " .. n .. " is not alone with its enemy") end end
		end
	end
end
T["elimination: nobody comes back, the last team standing wins the round"] = function()
	local s, d, log = field("Elimination")
	kill(s, "2a", "1a") run(s, d, log, 40) assert(s.f["2a"].dead and not saw(log, "back") and d.score[1] == 4 and d.score[2] == 3, "stays down")
	-- a friend can still help up
	put(s, "2b", s.f["2a"].x, s.f["2a"].z + 4, 0) put(s, "1a", 60, 80) s:press("2b", "gb") run(s, d, log, C.ReviveTime + 0.2) assert(not s.f["2a"].dead, "helped up") run(s, d, log, 3)
	for _, n in { "a", "b", "c" } do kill(s, "2" .. n, "1a") end run(s, d, log, 0.1) assert(not d.winner)
	kill(s, "2d", "1b") run(s, d, log, 0.1) assert(d.winner == 1, "won")
	-- the next round: all back to their places, renown stays
	local had = d.who["1a"].renown
	d:restart() assert(not d.winner and d.time == 0 and d.who["1a"].renown == had and had > 0)
	for id, w in d.who do assert(not s.f[id].dead and s.f[id].hp == s.f[id].maxHp and w.wait == nil, id) end
	run(s, d, log, 1) assert(not d.winner)
end
T["elimination: time counts heads, then health"] = function()
	local s, d, log = field("Elimination")
	kill(s, "2a", "1a") d.time = d.D.TimeLimit - 0.1 run(s, d, log, 0.3) assert(d.winner == 1, "more heads")
	s, d, log = field("Elimination") s:hurt(s.f["1a"], 30, nil, "light") d.time = d.D.TimeLimit - 0.1 run(s, d, log, 0.3) assert(d.winner == 2, "more health")
	s, d, log = field("Elimination") d.time = d.D.TimeLimit - 0.1 run(s, d, log, 0.3) assert(d.winner == 0, "neither")
end
T["boosts: when they come, what they do, when they come again"] = function()
	local s, d, log = field("Elimination")
	local B = d.D.Boost
	local edge, n = thing(d, "Edge")
	local f = put(s, "1a", edge.x, edge.z + 3, 0) put(s, "2a", 60, -80)
	run(s, d, log, 1) s:press("1a", "gb") run(s, d, log, 0.1) assert(f.st == S.Grab, "nothing there yet: " .. f.st)
	run(s, d, log, B.First - 1) assert(not edge.gone and saw(log, "ripe"), "there")
	s:press("1a", "gb") run(s, d, log, 0.1) assert(f.st == S.Take and s.reach(f) == n, "takes it")
	run(s, d, log, B.Take) local e = saw(log, "boost") assert(e and e.id == "1a" and e.kind == "Edge" and edge.gone and f.edgeT > B.Time - 1, "taken")
	-- harder blows for the one, softer ones on the other
	local v, m = put(s, "2b", 0, -40), f.hero.moves.H1
	local function blow() f.x, f.z, f.yaw, f.st, f.t, f.wind, f.done, f.move, f.dir, f.worth = 0, -36, 0, S.Attack, 1, 1, false, m, 1, m.d v.st, v.hp, v.pile, v.guard, v.brace = S.Idle, v.maxHp, 0, 2, false s:resolve(f, v) return v.maxHp - v.hp end
	local strong = blow() v.stoutT = 5 local both = blow() f.edgeT = 0 local soft = blow() v.stoutT = 0 local plain = blow()
	assert(math.abs(strong / plain - C.Edge) < 0.02 and math.abs(soft / plain - C.Stout) < 0.02 and math.abs(both / plain - C.Edge * C.Stout) < 0.03, ("%.1f %.1f %.1f %.1f"):format(plain, strong, soft, both))
	v.st = S.Idle run(s, d, log, 1.5)
	local heal = thing(d, "Heal") f.hp = 40 f.st, f.move = S.Idle, nil put(s, "1a", heal.x, heal.z + 3) s:press("1a", "gb") run(s, d, log, 1.1) assert(f.hp == 40 + B.Heal, "healed: " .. f.hp)
	local fast = thing(d, "Speed") put(s, "1a", fast.x + 3, fast.z) s:press("1a", "gb") run(s, d, log, 1.1) assert(f.hasteT > B.Time - 1, "faster")
	run(s, d, log, B.Again - 5) assert(edge.gone == false or edge.at - d.time < 5, "on its way") run(s, d, log, 6) assert(not edge.gone, "back again")
	-- a step away or a blow ends it
	put(s, "1a", edge.x, edge.z + 3) s:press("1a", "gb") run(s, d, log, 0.5) assert(f.st == S.Take) s:setMove("1a", 1, 0) run(s, d, log, 0.1) assert(f.st == S.Idle and not edge.gone, "left it") s:setMove("1a", 0, 0)
	put(s, "1a", edge.x, edge.z + 3) s:press("1a", "gb") run(s, d, log, 0.5) s:stagger(f, 0.4) run(s, d, log, 1.5) assert(not edge.gone, "a blow in between")
end
T["skirmish: a kill is worth more alone and in a row"] = function()
	local s, d, log = field("Skirmish")
	local D = d.D
	local function at(list) local n = 0 for i, id in list do put(s, id, i * 5, 0) n = n + 1 end end
	at({ "1a", "1b", "2a" }) kill(s, "2a", "1a") run(s, d, log, 0.1) assert(d.score[1] == D.Kill, "with a friend: " .. d.score[1])
	put(s, "1b", -60, 80) at({ "1a", "2b" }) kill(s, "2b", "1a") run(s, d, log, 0.1)
	local two = D.Kill + D.Alone[1] + D.Streak[2] assert(d.score[1] == D.Kill + two and saw(log, "kill", #log).pts == two, "alone, the second: " .. d.score[1])
	at({ "1a", "2c", "2d" }) kill(s, "2c", "1a") run(s, d, log, 0.1) assert(d.score[1] == D.Kill + two + D.Kill + D.Alone[2] + D.Streak[3], "against two, the third")
	-- falling ends the row
	kill(s, "1a", "2d") run(s, d, log, D.Respawn + 0.2) assert(not s.f["1a"].dead and d.who["1a"].spree == 0 and d.score[2] == D.Kill + D.Alone[1])
end
T["skirmish: a thousand points break the enemy for good"] = function()
	local s, d, log = field("Skirmish")
	d.hold[1] = 990 kill(s, "2a", "1a") run(s, d, log, 14) assert(d.score[1] == 1000 and d.breaking[2] and s.f["2a"].dead and saw(log, "breaking").team == 2 and not d.winner, "breaks")
	for _, n in { "b", "c", "d" } do kill(s, "2" .. n, "1a") end run(s, d, log, 0.1) assert(d.winner == 1)
end
T["skirmish: soldiers meet in the middle, captains stand more and are worth more"] = function()
	local s, d, log = field("Skirmish")
	d.muster = nil run(s, d, log, 24)
	local cap for _, k in d.soldiers do if k.captain and k.team == 2 then cap = k end end
	assert(cap and cap.id > War.CAPTAIN and cap.hp > 0, "a captain")
	d.muster = function() end for _, k in d.soldiers do if k ~= cap then k.gone = true end end d:bury()
	local f, had = s.f["1a"], d.hold[1]
	local n = 0
	while not cap.gone and n < 8 do put(s, "1a", cap.x, cap.z + 5, 0) s:press("1a", "heavy") run(s, d, log, 2) n = n + 1 end
	assert(n >= 2 and n <= 5 and d.hold[1] - had == d.D.Captain and saw(log, "clang"), "fell after " .. n)
end
T["tribute: pick up, carry slowly, lay down, rob"] = function()
	local s, d, log = field("Tribute")
	local D = d.D
	local o = d.things[1]
	local f = put(s, "1a", o.x, o.z + 3, 0)
	run(s, d, log, 1) s:press("1a", "gb") run(s, d, log, 1.8) assert(f.st ~= S.Take and not f.load, "not there yet")
	run(s, d, log, D.First - 2.5) assert(not o.gone and saw(log, "offerings"))
	s:press("1a", "gb") run(s, d, log, D.Pick - 0.2) assert(f.st == S.Take) run(s, d, log, 0.3) assert(f.load and o.hands.id == "1a" and saw(log, "lifted").id == "1a", "lifted")
	s:setMove("1a", 0, 1) run(s, d, log, 0.8) assert(math.abs(f.wz / (Config.Speed.Forward * f.hero.speed) - C.Load) < 0.35 and math.abs(o.z - f.z) < 0.2, "slowly: " .. f.wz) s:setMove("1a", 0, 0)
	-- the hand button does nothing far from a shrine; near one it lays the offering down
	s:press("1a", "gb") run(s, d, log, 0.2) assert(f.load and f.st == S.Idle, "keeps it")
	local w, wn = thing(d, "Wall", 1) put(s, "1a", w.dx, w.dz, math.pi) assert(s.reach(f) == wn) s:press("1a", "gb") run(s, d, log, D.Place + 0.1)
	assert(not f.load and w.boosted and o.owner == 1 and d.score[1] == 1 and saw(log, "offered").kind == "Wall" and d.who["1a"].renown == D.Home, "laid down")
	-- the shield of that shrine grows, for the whole team
	run(s, d, log, D.Wall / D.WallRate + D.WallAfter + 1) assert(s.f["1c"].shield == D.Wall and s.f["2c"].shield == 0, "shield " .. s.f["1c"].shield)
	s:hurt(s.f["1c"], 10, s.f["2c"], "light") assert(s.f["1c"].hp == s.f["1c"].maxHp and s.f["1c"].shield == D.Wall - 10)
	-- the own team leaves it, the other one takes longer
	run(s, d, log, 1) s:press("1a", "gb") run(s, d, log, 0.1) assert(f.st ~= S.Take, "own offering") put(s, "1a", 40, 90)
	local t = put(s, "2a", w.dx, w.dz, math.pi) run(s, d, log, 1) s:press("2a", "gb") run(s, d, log, D.Pick + 0.5) assert(t.st == S.Take and not t.load) run(s, d, log, D.Steal - D.Pick) assert(t.load and not w.boosted and d.score[1] == 0 and saw(log, "robbed").team == 1, "robbed")
	run(s, d, log, 1) assert(s.f["1c"].shieldT <= 1)
	-- one blow and it lies on the ground; left there it goes home
	s:emit("hit", { id = "2a", by = "1a" }) run(s, d, log, 0.1) assert(not t.load and o.hands == nil and saw(log, "dropped").id == "2a")
	put(s, "2a", 0, -90) run(s, d, log, D.Lost + 0.2) assert(o.x == o.home.x and o.z == o.home.z and saw(log, "returned"), "back in its place")
end
T["tribute: own blows and a dodge while carrying"] = function()
	local s, d, log = field("Tribute")
	d.time = 40 run(s, d, log, 0.1)
	local o = d.things[2] local f = put(s, "1a", o.x, o.z + 3, 0)
	s:press("1a", "gb") run(s, d, log, 1.7) assert(f.load) s:setMove("1a", 1, 0) s:press("1a", "dodge") run(s, d, log, 0.8) assert(f.load, "a dodge keeps it") s:setMove("1a", 0, 0)
	s:press("1a", "light") run(s, d, log, 0.1) assert(not f.load, "a blow drops it")
end
T["tribute: three in own shrines start the count, one robbed stops it"] = function()
	local s, d, log = field("Tribute")
	d.time = 40 run(s, d, log, 0.1)
	local function lay(team) for k = d.first, #d.things do d.things[k].boosted = false end for i = 1, 3 do local h for k = d.first, #d.things do local q = d.things[k] if q.owner == team and not q.boosted then h = q end end local o = d.things[i] o.owner, o.shrine, o.x, o.z, h.boosted = team, h, h.x, h.z, true end end
	lay(1) run(s, d, log, 1) assert(d.count and d.count.team == 1 and saw(log, "count").team == 1 and d.extra[1] > 30, "counts") run(s, d, log, 5)
	local left = d.count.left d.things[2].shrine.boosted, d.things[2].owner, d.things[2].shrine = false, 0, nil run(s, d, log, 0.2) assert(not d.count and saw(log, "stopped") and d.extra[1] == 0 and left > 0, "stopped")
	lay(1) run(s, d, log, 0.2) d.count.left = 0.1 run(s, d, log, 0.3) assert(d.winner == 1, "won")
	-- later in the match the count is short
	s, d, log = field("Tribute") d.time = d.D.TimeLimit - 30 run(s, d, log, 0.1) for i = 1, 3 do d.things[i].owner = 2 end run(s, d, log, 0.1) assert(d.count.left <= d.D.CountShort, "short: " .. d.count.left)
	-- time: more offerings win; and each one makes the team wait longer
	s, d, log = field("Tribute") d.time = d.D.TimeLimit - 0.1 d.things[1].owner = 2 run(s, d, log, 0.3) assert(d.winner == 2)
	s, d, log = field("Tribute") d.things[1].owner, d.things[2].owner = 1, 1 kill(s, "1a", "2a") kill(s, "2b", "1b") run(s, d, log, 0.1) assert(d.who["1a"].wait > d.D.Respawn + 2 * d.D.PerOffering - 1 and d.who["2b"].wait < d.D.Respawn)
end
T["what travels arrives, in every mode"] = function()
	for mode in Config.Big do
		local s, d, log = field(mode)
		d.time = 40 run(s, d, log, 0.1)
		if mode == "Tribute" then local o = d.things[2] put(s, "1b", o.x, o.z + 3) s:press("1b", "gb") run(s, d, log, 1.7) assert(s.f["1b"].load) end
		s.f["2c"].edgeT = 5 s.f["2d"].stoutT = 5 d.score = { 12, 345 }
		if d.things[1].kind == "zone" then d.things[1].owner, d.things[1].cap, d.things[1].contested = 2, -1, true end
		local slots, list = {}, {}
		for i, w in d.order do slots[w.id], list[i] = i, w.f end
		for _, men in { false, true } do
			d.soldiers = { { id = 3, team = 2, x = 4, z = -20, yaw = 1, st = 1, hp = 3 } }
			local b = Codec.pack(s, list, slots, 9, d, men)
			assert(buffer.len(b) < 900, mode .. " is " .. buffer.len(b))
			local time, rows, q = Codec.unpack(b)
			assert(time == 9 and #rows == 8 and q and #q.things == #d.things and #q.extra == #d.extra, mode)
			for i, t in d.things do
				local r = q.things[i]
				assert(r.owner == t.owner and r.gone == (t.gone or false) and r.boosted == (t.boosted or false) and r.contested == (t.contested or false), mode .. " " .. i)
				if t.hands then assert(r.num == slots[t.hands.id] and math.abs(r.x - t.x) < 0.01) else assert(r.num == 0 and math.abs(r.cap - t.cap) < 0.01) end
			end
			assert(q.score[1] == 12 and q.score[2] == 345 and q.edge[slots["2c"]] and not q.edge[1] and q.stout[slots["2d"]])
			if mode == "Tribute" then assert(q.load[slots["1b"]] and q.seen[slots["1b"]] and not q.load[1]) end
			assert((q.men ~= nil) == men and (not men or q.men[1].id == 3 and q.men[1].team == 2))
			for n = 0, buffer.len(b) - 1, 7 do local cut = buffer.create(n) if n >= 7 then buffer.copy(cut, 0, b, 0, n) pcall(Codec.unpack, cut) end end
		end
		-- what a player's screen knows about the ground is what the rules start with
		local mine = require(Shared[mode]).lay(Maps.ground("Frosthold", mode))
		assert(#mine == #d.things) for i, t in mine do assert(t.kind == d.things[i].kind and t.id == d.things[i].id) end
	end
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
