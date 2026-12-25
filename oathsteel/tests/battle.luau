-- OATHSTEEL: whole matches of the big modes, bots against bots, to see that they end and how they go.
-- lune run unit.luau battle [matches] [strength of team 1] [strength of team 2] [mode]
local RS, SS = game:GetService("ReplicatedStorage"), game:GetService("ServerScriptService")
local Shared = RS.Oathsteel.Shared
local Config, Heroes, Sim = require(Shared.Config), require(Shared.Heroes), require(Shared.CombatSim)
local Maps, Field = require(Shared.Maps), require(Shared.Field)
local Bot, Orders = require(SS.OathsteelServer.BotBrain), require(SS.OathsteelServer.BotOrders)
local S, DT = Config.State, Config.Tick
local mode = shared.args and shared.args[5] or "Dominion"
local Rules, D = require(Shared[mode]), Config.Big[mode]

local function battle(map, seed, l1, l2)
	local ground = Maps.ground(map, mode)
	local s = Sim.new({ field = Field.new(ground), sight = D.Sight, revives = true })
	local d = Rules.new(s, ground, seed)
	local rng, bots, cap = Random.new(seed), {}, { Orders.new(d, 1), Orders.new(d, 2) }
	for i = 1, 8 do
		local t = (i - 1) % 2 + 1
		local id = "s" .. i
		s:add(id, Heroes.List[rng:NextInteger(1, 20)].id, t, 0, 0, 0) d:join(id)
		local b = Bot.new(id, t == 1 and l1 or l2, seed * 31 + i * 7919)
		Bot.shape(s.f[id], b.level) cap[t]:enlist(b) bots[i] = b
	end
	for k, x in D.Guests or {} do
		local id, p = "s" .. 8 + k, x.role == "commander" and ground.throne or ground.guardian
		s:add(id, x.role == "commander" and ground.commander or ground.keeper, x.team, 0, 0, 0) d:join(id, x.role)
		local b = Bot.new(id, (l1 + l2) / 2 + 1, seed * 31 + k)
		Bot.shape(s.f[id], b.level) cap[x.team] = cap[x.team] or Orders.new(d, x.team) cap[x.team]:enlist(b, { x = p.x, z = p.z, r = x.home }) bots[8 + k] = b
	end
	local r = { said = {}, flips = 0, kills = 0, falls = 0, execs = 0, revives = 0, feats = {}, breaking = 0, rally = 0, culled = 0, parry = 0, lead = 0, still = 0, map = map, back = 0, helped = 0 }
	local last, idle, clock = {}, {}, os.clock()
	while not d.winner do
		for _, o in cap do o:step(DT) end
		for _, b in bots do b:step(s, DT) end
		s:step(DT)
		local ev = s:drain()
		for _, e in ev do
			if e.e == "execute" then r.execs += 1 elseif e.e == "revive" then r.revives += 1 elseif e.e == "parry" then r.parry += 1 elseif e.e == "help" then r.helped += 1 end
		end
		d:step(DT, ev)
		for _, e in d:drain() do
			r.said[e.e] = (r.said[e.e] or 0) + 1
			if e.e == "taken" then r.flips += 1 elseif e.e == "kill" then r.kills += 1 if e.kind == "fall" then r.falls += 1 end
			elseif e.e == "feat" then r.feats[e.feat] = (r.feats[e.feat] or 0) + 1 elseif e.e == "breaking" then r.breaking += 1 elseif e.e == "rally" then r.rally += 1
			elseif e.e == "breached" then r.when = (r.when or "") .. (" gate %d at %.0f, ram %.0f%%, lives %d;"):format(e.n, d.time, d.ram.cap * 100, e.lives)
			elseif e.e == "back" then r.back += 1 end
		end
		-- does anybody hang somewhere?
		for _, w in d.order do
			local f, p = w.f, last[w.id]
			if not p or f.dead or math.abs(f.x - p[1]) + math.abs(f.z - p[2]) > 3 or f.st ~= S.Idle then last[w.id] = { f.x, f.z, d.time }
			elseif d.time - p[3] > 14 and not w.role then r.still += 1 r.where = ("%s at %.0f,%.0f"):format(w.id, f.x, f.z) last[w.id] = { f.x, f.z, d.time } end
		end
		if d.time > 1200 then break end
	end
	for _, w in d.order do r.culled += w.culled end
	r.time, r.winner, r.score, r.cpu = d.time, d.winner, d.score, (os.clock() - clock) / d.time
	r.dom = d
	return r
end

return function()
	shared.say = {}
	local args = shared.args or {}
	local n, l1, l2 = tonumber(args[2]) or 4, tonumber(args[3]) or 3, tonumber(args[4]) or 3
	local out, wins = { pass = 0, fail = {} }, { [0] = 0, 0, 0 }
	for i = 1, n do
		local map = Maps.of(mode)[(i - 1) % 2 + 1]
		local ok, r = xpcall(battle, debug.traceback, map, i * 17, l1, l2)
		if not ok then out.fail[#out.fail + 1] = tostring(r) continue end
		if r.winner then out.pass += 1 wins[r.winner] += 1 else out.fail[#out.fail + 1] = map .. " never ends" end
		local f = {} for k, v in r.feats do f[#f + 1] = k .. "=" .. v end table.sort(f)
		local best = 0 for _, w in r.dom.order do best = math.max(best, w.renown) end
		table.insert(shared.say, ("%-11s %4.0f s, team %s wins, %d to %d, zones taken %d, kills %d (falls %d, executions %d), revived %d of %d, soldiers %d, breaking %d rally %d, best renown %.0f, hanging %d %s, cpu %.1f%%"):format(map, r.time, tostring(r.winner), r.score[1], r.score[2], r.flips, r.kills, r.falls, r.execs, r.revives, r.helped, r.culled, r.breaking, r.rally, best, r.still, r.where or "", r.cpu * 100))
		local q = {} for k, v in r.said do q[#q + 1] = k .. "=" .. v end table.sort(q)
		table.insert(shared.say, "            " .. table.concat(f, " ") .. " | " .. table.concat(q, " ") .. (r.when or ""))
	end
	table.insert(shared.say, ("wins %d : %d, draws %d"):format(wins[1], wins[2], wins[0]))
	return out
end
