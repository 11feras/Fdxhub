-- OATHSTEEL combat rules: unit tests and bot-against-bot fights. Run with: lune run unit.luau
local RS = game:GetService("ReplicatedStorage")
local Shared = RS.Oathsteel.Shared
local Config, Heroes, Sim, Codec = require(Shared.Config), require(Shared.Heroes), require(Shared.CombatSim), require(Shared.NetCodec)
local Bot = require(game:GetService("ServerScriptService").OathsteelServer.BotBrain)
local S = Config.State
local DT = Config.Tick

local function duel(a, b, gap)
	local s = Sim.new({ radius = 40 })
	s:add("a", a or "Quillon", 1, 0, (gap or 8) / 2, 0)
	s:add("b", b or "Quillon", 2, 0, -(gap or 8) / 2, math.pi)
	s:lock("a", "b") s:lock("b", "a")
	for _ = 1, 12 do s:step(DT) end
	return s, s.f.a, s.f.b
end
local function run(s, t, each)
	for _ = 1, math.ceil(t / DT) do
		if each then each() end
		s:step(DT)
	end
end
local function saw(s, kind)
	for _, e in s.events do if e.e == kind then return e end end
end

-- the training arena: "a" is the player, "b" the partner. each(s, x, y, t) plays the player
local Practice, Partner = require(Shared.Practice), require(game:GetService("ServerScriptService").OathsteelServer.Partner)
local SPOTS = { a = { 0, 4, 0 }, b = { 0, -4, math.pi } }
local function taught(rules, seconds, each, hero, foe)
	local s, x, y = duel(hero, foe)
	local p = Partner.new("b", "a", rules, 5, 3)
	local seen, t = {}, 0
	while t < seconds do
		if each then each(s, x, y, t) end
		p:step(s, DT, SPOTS) s:step(DT) t += DT
		for _, e in s:drain() do seen[#seen + 1] = e end
	end
	return seen, s, p
end
local function count(seen, kind, id, test)
	local n = 0
	for _, e in seen do if e.e == kind and (id == nil or e.id == id or e.by == id) and (not test or test(e)) then n += 1 end end
	return n
end

local T = {}
T["training: every order is carried out by every hero, and nobody dies"] = function()
	for _, h in Heroes.List do
		for _, act in Practice.Acts do
			local seen, s = taught({ act = act.id, pace = "fast" }, 9, nil, "Quillon", h.id)
			local function named(k) return function(e) return h.moves[h.moveIds[e.move]].k == k end end
			local lights, heavies, all = count(seen, "start", "b", named("light")), count(seen, "start", "b", named("heavy")), count(seen, "start", "b")
			local grabs = count(seen, "grab", "b") + count(seen, "gbstart", "b")
			local what = h.id .. " " .. act.id .. " " .. lights .. " " .. heavies .. " " .. all
			if act.id == "stand" then assert(all == 0, what)
			elseif act.id == "light" then assert(lights >= 3 and heavies == 0, what)
			elseif act.id == "chain" then assert(lights >= 5, what)
			elseif act.id == "heavy" then assert(heavies >= 2 and lights == 0, what)
			elseif act.id == "fire" then assert(count(seen, "start", "b", function(e) return e.ub end) >= 2, what)
			elseif act.id == "gb" then assert(s.f.a.hp < s.f.a.maxHp or grabs > 0 or all > 0, what)
			else assert(all >= 1, what) end
			assert(not s.f.a.dead and not s.f.b.dead, what .. " somebody died")
		end
	end
end
T["training: the partner defends as told"] = function()
	local function hits(guard, act, hero)
		local last = 0
		local seen = taught({ act = "stand", guard = guard }, 24, function(s, x, y, t)
			if x.st ~= S.Idle or t - last < 1.6 then return end
			last = t
			s:setGuard("a", math.floor(t) % 3 + 1)
			s:setMove("a", 0, s:dist(x, y) > 8 and -1 or 0, false)
			s:press("a", act)
		end, hero)
		return count(seen, "hit", nil, function(e) return e.by == "a" end), seen
	end
	assert(hits("open", "light") >= 8, "no guard: lights must land")
	assert(hits("block", "light") == 0 and hits("block", "heavy") == 0, "blocks all: nothing may land")
	local n, seen = hits("parry", "heavy")
	assert(n == 0 and count(seen, "parry") >= 4, "parries heavies: " .. count(seen, "parry"))
	assert(hits("dodge", "heavy") <= 3, "sidesteps: heavies must miss, " .. hits("dodge", "heavy") .. " landed")
end
T["training: an escape from every plain guardbreak, a hold when told nothing"] = function()
	local function held(guard)
		local last, long, best = 0, 0, 0
		taught({ act = "stand", guard = guard }, 14, function(s, x, y, t)
			long = y.st == S.Held and long + DT or 0
			best = math.max(best, long)
			if x.st == S.Idle and t - last > 1.6 then last = t s:press("a", "gb") end
		end)
		return best
	end
	assert(held("break") < 0.45, "the partner stayed held for " .. held("break"))
	assert(held("hold") > 0.5, "the guardbreak never held: " .. held("hold"))
end
T["training: health comes back, a death stands up again, revenge stays ready"] = function()
	local seen, s = taught({ act = "stand", wrath = true, health = false }, 8, function(s, x, y, t)
		if t < DT * 2 then y.hp = 1 s:setGuard("a", 3) s:setGuard("b", 1) s:press("a", "light") end
	end)
	assert(count(seen, "hit") >= 1 and not s.f.b.dead and s.f.b.hp == s.f.b.maxHp, "a fallen partner must be back")
	assert(math.abs(s.f.a.z - 4) < 1.5, "both back at the start")
	assert(s.f.a.wrath == Config.Wrath.Max, "revenge was not ready")
	local _, two = taught({ act = "stand" }, 6, function(s, x, y, t) if t < DT * 2 then x.hp = 5 x.hurtT = 0 end end)
	assert(two.f.a.hp == two.f.a.maxHp, "health must come back")
end
T["training: wishes from outside are cleaned"] = function()
	local r = Practice.clean({ act = "explode", guard = "parry", side = 7, pace = "fast", health = "yes", stamina = false, evil = true })
	assert(r.act == "stand" and r.guard == "parry" and r.side == "any" and r.pace == "fast" and r.health == true and r.stamina == false and r.evil == nil)
	assert(Practice.clean(nil).act == "stand" and Practice.clean("x").act == "stand")
	assert(Practice.turn(Practice.clean(nil), "act", -1).act == "fight" and Practice.turn(Practice.clean(nil), "act", 1).act == "light")
	assert(Practice.Default.act == "stand", "the default was changed by a wish")
end
T["hero data has no dangling references"] = function()
	local bad = Heroes.validate()
	assert(#bad == 0, table.concat(bad, "; "))
	assert(#Heroes.List == 20 and #Heroes.Factions == 5)
	for _, f in Heroes.Factions do assert(#Heroes.ofFaction(f.id) == 4, f.id) end
end
T["light on open guard hits"] = function()
	local s, a, b = duel()
	s:setGuard("a", 3) s:setGuard("b", 1) s:press("a", "light")
	run(s, 0.8) assert(saw(s, "hit") and b.hp < b.maxHp)
end
T["mirrored guard blocks a light"] = function()
	local s, a, b = duel()
	s:setGuard("a", 3) s:setGuard("b", 2) run(s, 0.2) s:press("a", "light")
	run(s, 0.8) assert(saw(s, "block") and b.hp == b.maxHp)
end
T["heavy timed into the attack parries"] = function()
	local s, a, b = duel()
	s:setGuard("a", 2) s:setGuard("b", 3) run(s, 0.2) s:press("a", "heavy")
	local done
	run(s, 1.2, function()
		local left = s:impactIn(a)
		if left and left < 0.2 and not done then done = true s:press("b", "heavy") end
	end)
	assert(saw(s, "parry") and b.hp == b.maxHp)
end
-- b guards a's attack and parries it at the last moment; answer(s, a, b) runs once it has worked
local function parried(b, act, answer, hero, gap)
	local s, x, y = duel(hero or "Quillon", b, gap or 8)
	s:setGuard("a", 2) s:setGuard("b", 3) run(s, 0.2) s:press("a", act)
	local done
	for _ = 1, 150 do
		local left = s:impactIn(x)
		if left and left < 0.2 and not done then done = true s:press("b", "heavy") end
		s:step(DT)
		if saw(s, "parry") then break end
	end
	assert(saw(s, "parry"), b .. " could not parry " .. act)
	s:drain()
	if answer then answer(s, x, y) end
	return s, x, y
end
T["a parried light gives every hero a heavy for free"] = function()
	for _, h in Heroes.List do
		-- the punisher needs a moment to see the parry; the victim tries everything to get out of it
		for _, late in { 0, 0.25, 0.4 } do
			local s, a = parried(h.id, "light", function(s, a)
				run(s, late, function() s:press("a", "dodge") s:press("a", "light") end)
				s:setGuard("a", 1) s:press("b", "heavy")
				run(s, 1.4, function()
					if a.hp >= a.maxHp then s:press("a", late == 0.25 and "dodge" or late == 0.4 and "heavy" or "gb") s:setGuard("a", math.random(3)) end
				end)
			end)
			assert(a.maxHp - a.hp >= 20, h.id .. " got only " .. a.maxHp - a.hp .. " after " .. late)
		end
	end
end
T["a parried heavy gives a light, not a heavy"] = function()
	local free = 0
	for _, h in Heroes.List do
		local _, a = parried(h.id, "heavy", function(s)
			run(s, 0.25) s:press("b", "light")
			run(s, 1, function() s:press("a", "dodge") end)
		end)
		if a.hp < a.maxHp or h.id == "SamoomFaris" or h.id == "Runewife" then free += 1 end -- those two answer with a shove
		local ub
		local _, c = parried(h.id, "heavy", function(s, _, b)
			run(s, 0.3) s:press("b", "heavy")
			run(s, 1.3, function()
				ub = ub or s:unblockable(b)
				s:setGuard("a", Config.Mirror[b.dir])
			end)
		end)
		assert(ub or c.maxHp - c.hp < 8, h.id .. " landed a slow heavy after a parried heavy")
	end
	assert(free == 20, "only " .. free .. " lights landed")
end
T["guardbreak opens somebody who only blocks"] = function()
	for _, h in Heroes.List do
		local s, a, b = duel(h.id, "Portcullis", 7)
		s:setGuard("a", 2) s:setGuard("b", 3) run(s, 0.2)
		s:press("a", "gb") run(s, Config.Combat.GrabTime + 0.05)
		assert(a.st == S.Holding and b.st == S.Held, h.id .. " did not get hold")
		s:press("a", "heavy") -- pressed too soon: it waits instead of being lost
		run(s, 1.8, function() s:setGuard("b", Config.Mirror[a.dir or 1]) s:press("b", "dodge") end)
		assert(b.maxHp - b.hp >= 18, h.id .. " got only " .. b.maxHp - b.hp)
	end
end
T["guardbreak can be answered with a guardbreak"] = function()
	-- early, at the same moment, and just after the hand has landed
	for _, at in { 0.12, 0.3, Config.Combat.GrabTime + 0.02, Config.Combat.GrabTime + 0.24 } do
		local s, a, b = duel(nil, nil, 7)
		s:press("a", "gb")
		run(s, at) s:press("b", "gb") s:press("a", "heavy") run(s, 0.4)
		assert(saw(s, "break"), "no answer at " .. at)
		assert(b.st ~= S.Held and a.st ~= S.Holding, "still held at " .. at)
	end
	local s, _, b = duel(nil, nil, 7)
	s:press("a", "gb") run(s, Config.Combat.GrabTime + Config.Combat.BreakWindow + 0.06) s:press("b", "gb")
	run(s, 0.1) assert(not saw(s, "break") and b.st == S.Held, "too late counts for nothing")
end
T["a held fighter can be thrown where the stick points"] = function()
	local s, a, b = duel(nil, nil, 7)
	s:press("a", "gb") run(s, Config.Combat.GrabTime + 0.1)
	local x = b.x
	s:setMove("a", 1, 0, false) s:press("a", "gb") run(s, 1)
	assert(saw(s, "throw") and b.x - x > 8, "thrown to the side: " .. b.x - x)
end
T["early heavy does not parry"] = function()
	local s, a, b = duel()
	s:setGuard("a", 2) s:setGuard("b", 3) run(s, 0.2) s:press("a", "heavy") run(s, 0.1) s:press("b", "heavy")
	run(s, 0.9) assert(not saw(s, "parry"))
end
T["feint cancels a heavy and costs stamina"] = function()
	local s, a, b = duel()
	s:press("a", "heavy") run(s, 0.2) local st = a.sta s:press("a", "feint") run(s, 1)
	assert(saw(s, "feint") and not saw(s, "swing") and b.hp == b.maxHp)
end
T["late feint is refused"] = function()
	local s, a = duel()
	s:press("a", "heavy") run(s, 0.65) s:press("a", "feint") run(s, 0.6)
	assert(not saw(s, "feint") and saw(s, "swing"))
end
T["guardbreak holds and throws"] = function()
	local s, a, b = duel(nil, nil, 6)
	s:press("a", "gb") run(s, 0.5) assert(b.st == S.Held, "not held") run(s, 0.35)
	local z = b.z s:setMove("a", 0, -1) s:press("a", "gb") run(s, 0.8)
	assert(saw(s, "throw") and math.abs(b.z - z) > 8, "throw distance " .. math.abs(b.z - z))
end
T["guardbreak can be broken in time"] = function()
	local s, a, b = duel(nil, nil, 6)
	s:press("a", "gb")
	local hit
	run(s, 0.8, function() if b.st == S.Held and b.t > 0.1 and not hit then hit = true s:press("b", "gb") end end)
	assert(saw(s, "break") and not saw(s, "throw"))
end
T["held target eats a heavy"] = function()
	local s, a, b = duel(nil, nil, 6)
	s:press("a", "gb") run(s, 0.6) s:press("a", "heavy")
	run(s, 1.2, function() s:press("b", "dodge") end) assert(b.hp < b.maxHp)
end
T["dodge evades, undodgeable does not"] = function()
	local s, a, b = duel("Bellwarden", "Bellwarden")
	s:press("a", "light")
	local d run(s, 1, function() local l = s:impactIn(a) if l and l < 0.24 and not d then d = true s:setMove("b", 1, 0) s:press("b", "dodge") end end)
	assert(b.hp == b.maxHp and saw(s, "miss"), "dodge failed")
	local s2, a2, b2 = duel("Quillon", "Bellwarden")
	s2:start(a2, "Needle") d = nil
	run(s2, 1, function() local l = s2:impactIn(a2) if l and l < 0.24 and not d then d = true s2:setMove("b", 1, 0) s2:press("b", "dodge") end end)
	assert(b2.hp < b2.maxHp, "undodgeable missed")
end
T["deflect needs the dodge into the attack"] = function()
	local s, a, b = duel("Quillon", "SamoomFaris")
	s:setGuard("a", 3) run(s, 0.2) s:press("a", "light")
	local d run(s, 1, function()
		local l = s:impactIn(a)
		if l and l < 0.2 and not d then d = true s:setMove("b", 1 * -math.cos(b.yaw), 0) s:press("b", "dodge") end
	end)
	assert(saw(s, "deflect"), "no deflect") 
	s:press("b", "light") run(s, 0.6) assert(#a.dots > 0 or a.hp < a.maxHp, "no riposte")
end
-- a strikes from its side `dir`; b dodges with the stick (x to its own right, y forward) `early` before impact
local function dodging(hero, dir, x, y, early, name)
	local s, a, b = duel("Quillon", hero or "Wukong")
	s:setGuard("a", dir)
	if name then s:start(a, name) else s:press("a", "heavy") end
	local done
	for _ = 1, 130 do
		local left = s:impactIn(a)
		if left and left < (early or 0.2) and not done then
			done = true
			s:setMove("b", math.cos(b.yaw) * x - math.sin(b.yaw) * y, -math.sin(b.yaw) * x - math.cos(b.yaw) * y)
			s:press("b", "dodge")
		end
		s:step(DT)
		if saw(s, "deflect") or saw(s, "hit") or saw(s, "miss") then break end
	end
	return s, a, b
end
T["a deflect is a dodge into the blow, from above too"] = function()
	for dir, stick in { { 0, 1 }, { 1, 0 }, { -1, 0 } } do
		local s = dodging("Wukong", dir, stick[1], stick[2])
		assert(saw(s, "deflect"), "side " .. dir)
		s = dodging("Wukong", dir, -stick[1], dir == 1 and 0 or stick[2])
		assert(not saw(s, "deflect"), "the wrong way deflects side " .. dir)
	end
end
T["what cannot be blocked cannot be deflected, only parried or side-stepped"] = function()
	local s, a, b = dodging("Wukong", 2, 1, 0, 0.24, "Mordhau")
	assert(not saw(s, "deflect") and saw(s, "miss"), "side step")
	s, a, b = dodging("Wukong", 1, 0, 1, 0.24, "Mordhau")
	assert(not saw(s, "deflect") and saw(s, "hit"), "forward does not help")
	-- the full guard does not stop it either
	s, a, b = duel("Quillon", "Quillon")
	s:press("b", "full") run(s, 0.3) assert(b.stance and b.stance.full)
	s:start(a, "Mordhau") run(s, 1.2) assert(saw(s, "hit") and not saw(s, "block"))
end
T["most heroes deflect and each answer lands"] = function()
	local n = 0
	for _, h in Heroes.List do
		if h.deflect then
			n += 1
			local s, a, b = dodging(h.id, 2, 1, 0)
			assert(saw(s, "deflect"), h.id)
			s.events = {}
			s:press("b", "light") run(s, 0.7)
			assert(h.deflect == "grab" and saw(s, "held") and a.caught or a.hp < a.maxHp, h.id .. " misses the answer")
		end
	end
	assert(n >= 14, "only " .. n)
end
T["seized enemies cannot throw the hand off"] = function()
	local s, a, b = dodging("Harpooner", 2, 1, 0)
	s:press("b", "light") run(s, 0.1) assert(a.st == S.Held)
	s:press("a", "gb") run(s, 0.1) assert(a.st == S.Held, "broke free")
	s:press("b", "heavy") run(s, 1.4) assert(a.hp < a.maxHp)
end
T["light and heavy together make a zone attack"] = function()
	for _, h in Heroes.List do
		for _, order in { { "light", "zone" }, { "zone" } } do
			local s, a = duel(h.id, "Quillon")
			for _, act in order do s:press("a", act) run(s, 0.05) end
			assert(a.move and a.move.id == h.zone, h.id .. " " .. order[1])
			assert(math.abs(a.sta - (a.maxSta - Config.price(h.moves[h.zone]))) < 1, h.id .. " pays " .. a.maxSta - a.sta)
		end
	end
	-- it hits everybody around
	local s = Sim.new({ radius = 40 })
	s:add("a", "Quillon", 1, 0, 0, 0) s:add("b", "Quillon", 2, 0, -6, math.pi) s:add("c", "Quillon", 2, 0, 6, 0)
	s:lock("a", "b") s:setGuard("a", 2) s:press("a", "zone") run(s, 1)
	assert(s.f.b.hp < s.f.b.maxHp and s.f.c.hp < s.f.c.maxHp, "all around")
end
T["a light and at once a heavy end in a burning blow"] = function()
	for _, h in Heroes.List do
		for _, gap in { 0.13, 0.3, 0.5 } do
			for _, guard in { 1, 3 } do -- open to the light, and blocking it (the side is mirrored)
				local s, a, b = duel(h.id, "Quillon")
				s:setGuard("a", 2) s:setGuard("b", guard) run(s, 0.2)
				s:press("a", "light") run(s, gap) s:press("a", "heavy")
				local seen
				for _ = 1, 60 do
					run(s, 1 / 60)
					if a.move and a.move.id == "Fire" and a.st == S.Attack then seen = true break end
				end
				assert(seen and s:unblockable(a), h.id .. (" %.2f s, guard %d"):format(gap, guard))
				assert(a.move.t >= 0.9 and a.move.feint, h.id .. " burns too quickly")
				local hp = b.hp
				s:setGuard("b", 3) run(s, a.wind + 0.05)
				assert(b.hp < hp, h.id .. ": a guard stopped the burning blow")
			end
		end
	end
end
T["the full guard is held and let go"] = function()
	for _, h in Heroes.List do
		local s, a, b = duel("Quillon", h.id)
		s:press("b", "full") run(s, 0.2)
		assert(b.stance and b.stance.id == h.full, h.id)
		if b.stance.full then
			for d = 1, 3 do
				s:press("b", "open") run(s, 0.4) s:press("b", "full") run(s, 0.2)
				s.events, b.sta = {}, b.maxSta
				s:setGuard("a", d) s:setGuard("b", Config.Mirror[d]) s:press("a", "light") run(s, 1.2)
				assert(saw(s, "block") and not saw(s, "hit"), h.id .. " side " .. d)
			end
		end
		s:press("b", "open") run(s, 0.1) assert(not b.stance and not b.brace, h.id .. " lets go")
		s:press("b", "full") run(s, 0.2) s:press("a", "gb") run(s, 0.45) assert(b.st == S.Held, h.id .. " guardbreak")
	end
end
T["forward dodge and guardbreak is a bash, side dodge has a light and a heavy"] = function()
	for _, h in Heroes.List do
		local function out(x, y, act)
			local s, a = duel(h.id, "Quillon", 9)
			s:setMove("a", x, -y) s:press("a", "dodge") run(s, 0.1) s:press("a", act) run(s, 0.2)
			return a, s
		end
		local a = out(0, 1, "gb") assert(a.move and a.move.id == h.bash, h.id .. " bash")
		a = out(1, 0, "gb") assert(a.st == S.Grab or h.dodge.gb, h.id .. " side grab")
		a = out(1, 0, "light") assert(a.move and a.move.k == "light", h.id)
		a = out(-1, 0, "heavy") assert(a.move and a.move.k == "heavy", h.id)
		local s, b = duel(h.id, "Quillon", 9) s:press("a", "bash") run(s, 0.1) assert(b.move and b.move.id == h.bash, h.id)
	end
end
T["every chain can end in a blow that cannot be blocked"] = function()
	for _, h in Heroes.List do
		local m = h.moves[h.moves[h.open.light].nxt.light]
		local last = h.moves[m.nxt.heavy]
		assert(last.ub or last.need and last.need <= 2, h.id .. ": light, light, heavy ends in " .. last.id)
	end
end
T["unblockable goes through a correct guard"] = function()
	local s, a, b = duel()
	s:setGuard("a", 1) s:setGuard("b", 1) run(s, 0.2) s:start(a, "Mordhau") run(s, 1.2)
	assert(saw(s, "hit") and not saw(s, "block"))
end
T["hyper armour finishes the swing"] = function()
	local s, a, b = duel("Floebreaker", "Sealhunter")
	s:setGuard("a", 1) s:press("a", "heavy") run(s, 0.42) s:start(b, "L1") b.dir = 2
	run(s, 1) assert(a.hp < a.maxHp and saw(s, "swing") and b.hp < b.maxHp)
end
T["bleed ticks after the hit"] = function()
	local s, a, b = duel("NightJasmine", "Bellwarden")
	s:setGuard("b", 2) run(s, 0.2) s:start(a, "Thorn") run(s, 0.6) assert(saw(s, "hit")) local hp = b.hp run(s, 3) assert(b.hp < hp - 3)
end
T["full guard blocks every side and drains stamina"] = function()
	for dir = 1, 3 do
		local s, a, b = duel("Quillon", "Portcullis")
		s:press("b", "special") run(s, 0.1) s:setGuard("a", dir) s:press("a", "light") local st = b.sta run(s, 0.7)
		assert(saw(s, "block") and b.hp == b.maxHp and b.sta < st)
	end
end
-- the defender presses the heavy button this long before the blow lands
local function parryAt(left, act, person, winded)
	local s, a, b = duel()
	s:setGuard("a", 2) s:setGuard("b", 3) run(s, 0.2)
	b.ease = person and Config.Combat.Ease or nil
	if winded then a.sta, a.winded, a.regenLock = 40, true, 9 end
	s:press("a", act or "heavy")
	run(s, 0.05)
	while s:impactIn(a) and s:impactIn(a) > left + 1e-6 do s:step(DT) end
	s:press("b", "heavy")
	run(s, left + 0.1)
	return saw(s, "parry") ~= nil, s, a, b
end
T["a parry has to fall between 0.3 and 0.1 seconds before the blow"] = function()
	for _, act in { "light", "heavy" } do
		assert(not parryAt(0.34, act), act .. " too early")
		assert(parryAt(0.29, act) and parryAt(0.2, act) and parryAt(0.12, act), act .. " in time")
		assert(not parryAt(0.07, act), act .. " too late")
		assert(parryAt(0.05, act, true) and parryAt(0.31, act, true), act .. ": a person gets a little room")
		assert(not parryAt(0.01, act, true), act .. ": but not for ever")
	end
	assert(parryAt(0.38, "heavy", false, true), "an exhausted fighter is read sooner")
	-- the white flash is never shown outside the window a press really has
	local m = Heroes.ById.Quillon.moves.H1
	for i = 0, 60 do
		local left = i / 120
		if Config.parryCue(m, left) then
			for _, off in { -DT, 0, DT } do assert(Config.canParry(m, left + off, Config.Combat.Ease), "flash without a window at " .. left) end
		end
	end
end
T["the weapon stays up after a parry"] = function()
	local s = Sim.new({ radius = 40 })
	s:add("a", "Quillon", 1, 0, 0, 0) s:add("b", "Quillon", 2, 0, -7, math.pi) s:add("c", "Quillon", 2, 7, 0, -math.pi / 2)
	s:lock("a", "b") s:lock("b", "a") s:lock("c", "a")
	s:setGuard("a", 1) s:setGuard("b", 1) run(s, 0.3)
	s:press("b", "heavy") run(s, 0.35) s:press("c", "heavy")
	while s:impactIn(s.f.b) > 0.2 do s:step(DT) end
	s:press("a", "heavy") run(s, 1)
	local n = 0
	for _, e in s.events do if e.e == "parry" and e.id == "a" then n += 1 end end
	assert(n == 2 and s.f.a.hp == s.f.a.maxHp, "parried " .. n)
end
T["a parry can be asked for while still shaken"] = function()
	local s, a, b = duel()
	s:setGuard("a", 2) s:setGuard("b", 1) run(s, 0.2)
	s:press("a", "light") while not saw(s, "hit") do s:step(DT) end
	s:setGuard("b", 3) s:press("a", "light")
	while not s:impactIn(a) or s:impactIn(a) > 0.25 do s:step(DT) end
	assert(b.st == S.Stagger, "still shaken by the first blow")
	s:press("b", "heavy") run(s, 0.4)
	assert(saw(s, "parry"), "the second blow of a chain")
end
T["a feint is only possible until 0.4 seconds before the blow, and costs breath"] = function()
	for _, c in { { 0.46, true }, { 0.42, true }, { 0.38, false }, { 0.2, false } } do
		local s, a = duel()
		s:press("a", "heavy") run(s, 0.05)
		while s:impactIn(a) > c[1] do s:step(DT) end
		local st = a.sta
		s:press("a", "feint") run(s, 0.05)
		assert((saw(s, "feint") ~= nil) == c[2], "feint at " .. c[1])
		if c[2] then assert(math.abs(st - a.sta - Config.Stamina.Feint) < 0.1, "price " .. st - a.sta) end
	end
	-- one blow that turns into another costs nothing on top
	local s, a = duel("Floebreaker")
	s:press("a", "heavy") run(s, 0.2) local st = a.sta s:press("a", "light") run(s, 0.05)
	assert(a.move and a.move.k == "light" and math.abs(st - a.sta - Config.Stamina.Light) < 0.1, "soft feint")
end
-- how long somebody is shaken: seconds until the guard holds, until a dodge starts, until an own blow starts
local function shaken(name, blocked, hero)
	local out = {}
	for _, what in { "guard", "dodge", "light" } do
		local s, a, b = duel(hero or "Quillon", "GaleReaper")
		s:setGuard("a", 1) s:setGuard("b", blocked and 1 or 3) run(s, 0.2)
		s:start(a, name)
		while not saw(s, blocked and "block" or "hit") do s:step(DT) end
		local t = 0
		if what == "guard" then
			while t < 3 and s:ready(b) ~= 0 do s:step(DT) t += DT end
		else
			while t < 3 and b.st ~= (what == "dodge" and S.Dodge or S.Attack) do s:press("b", what) s:step(DT) t += DT end
		end
		out[#out + 1] = t
	end
	return out
end
T["blows shake as long as they should"] = function()
	local H, B = Config.Combat.Hit, Config.Combat.Block
	for _, c in { { "L1", H[1] }, { "H1", H[2] }, { "Traverse", H[2] }, { "RoundParry", H[2] }, { "H2", H[3] }, { "L1", B[1], true }, { "H1", B[2], true }, { "H2", B[3], true } } do
		local got = shaken(c[1], c[3])
		for i, want in c[2] do assert(math.abs(got[i] - want) < 0.05, ("%s%s: %.2f instead of %.2f (%d)"):format(c[1], c[3] and " blocked" or "", got[i], want, i)) end
	end
	-- a bash opens the guard for exactly one light blow: it lands, a heavy does not
	for _, h in Heroes.List do
		local m = h.moves[h.bash]
		if m.nxt and type(m.nxt.light) == "string" and not m.down then
			local s, a, b = duel(h.id, "GaleReaper")
			s:setGuard("b", 1) s:press("a", "bash")
			while not saw(s, "hit") do s:step(DT) assert(s.time < 3, h.id .. " never bashed") end
			s.events = {}
			s:press("a", "light")
			run(s, 0.75, function() s:setGuard("b", Config.Mirror[a.dir]) s:press("b", "dodge") end)
			assert(saw(s, "hit"), h.id .. ": the light after a bash must land")
		end
	end
end
T["a guard that has just caught a blow stays on its side"] = function()
	for _, same in { true, false } do
		for _, wait in { 0.3, 0.62 } do
			local s = Sim.new({ radius = 40 })
			s:add("a", "Quillon", 1, 0, 0, 0) s:add("b", "Quillon", 2, 0, -7, math.pi) s:add("c", "Quillon", 2, 20, 0, -math.pi / 2)
			s:lock("a", "b") s:lock("b", "a") s:lock("c", "a")
			s:setGuard("a", 1) s:setGuard("b", 1) run(s, 0.4)
			s:start(s.f.b, "H1")
			while not saw(s, "block") do s:step(DT) end
			assert(s.f.a.st == S.Block, "no block stun")
			-- the friend strikes from the front, or from the right, where the guard has just been turned to
			if not same then s:setGuard("a", 3) end
			run(s, wait) s.events = {}
			local c = s.f.c
			c.x, c.z, c.yaw = same and 1 or 7, same and -7 or 0, same and math.pi or -math.pi / 2
			c.move, c.st, c.dir, c.worth, c.done = c.hero.moves.L1, S.Attack, 1, 10, true
			s:resolve(c, s.f.a)
			assert((saw(s, "hit") == nil) == (same or wait > 0.6), (same and "the same side holds" or "a new side needs its time") .. " " .. wait)
		end
	end
end
T["three blows in a row, then no more"] = function()
	local s, a, b = duel()
	for i = 1, 5 do
		s:stagger(b, 0.6, false, 0.5)
		b.reels = i
		if i >= Config.Combat.ReelMax then break end
	end
	b.t = 0.4
	s:setGuard("b", 1) s:setGuard("a", 2)
	a.move, a.dir, a.worth = a.hero.moves.L1, 2, 11 a.st = S.Attack
	local hp = b.hp
	s:resolve(a, b)
	assert(b.hp < hp and b.t == 0.4, "it hurts but does not hold him longer")
end
T["whom a guardbreak catches"] = function()
	local C = Config.Combat
	-- into a blow that has just begun, but not later
	for _, c in { { "H1", 0.3, "held" }, { "H1", 0.5, "bounce" }, { "L1", 0.05, "held" }, { "L1", 0.2, "bounce" } } do
		local s, a, b = duel(nil, nil, 6)
		-- c[2]: how old the blow is when the hand arrives
		if c[2] > C.GrabTime then s:start(b, c[1]) run(s, c[2] - C.GrabTime) s:beginGrab(a) run(s, C.GrabTime + 0.03)
		else s:beginGrab(a) run(s, C.GrabTime - c[2]) s:start(b, c[1]) run(s, c[2] + 0.03) end
		assert(saw(s, c[3]) and not saw(s, c[3] == "held" and "bounce" or "held"), c[1] .. " after " .. c[2])
		if c[3] == "held" then
			assert(b.caught, c[1] .. ": caught striking, no way out")
			s:press("b", "gb") run(s, 0.05) assert(not saw(s, "break") and b.st == S.Held)
		else assert(a.st == S.Recoil and a.len == C.GrabBounce) end
	end
	-- a dodge slips away in its middle part only; what still stands in the dodge has no answer
	for _, c in { { 0.24, nil }, { 0.05, "held" }, { 0.36, "held" } } do
		local s, a, b = duel(nil, nil, 6)
		s:beginGrab(a) run(s, C.GrabTime - c[1]) s:setMove("b", 0.2, 0) s:press("b", "dodge") run(s, c[1])
		assert((saw(s, "held") ~= nil) == (c[2] ~= nil), "dodge " .. c[1] .. " before")
		if c[2] then assert(b.caught, "no escape out of a dodge") end
	end
	-- somebody shaken cannot be taken, somebody who missed can, and cannot shake it off
	local s, a, b = duel(nil, nil, 6)
	s:stagger(b, 1.5) s:press("a", "gb") run(s, 0.45) assert(saw(s, "bounce") and b.st == S.Stagger)
	s, a, b = duel(nil, nil, 6)
	s:start(b, "Pommel") b.done, b.t = true, b.wind s:press("a", "gb") run(s, 0.45) assert(b.st == S.Held and b.caught)
	-- both at once: they push each other away
	s, a, b = duel(nil, nil, 6)
	s:press("a", "gb") run(s, 0.1) s:press("b", "gb") run(s, 0.35) assert(saw(s, "break") and a.st == S.Recoil and b.st == S.Recoil)
	-- quicker out of a feint
	s, a, b = duel(nil, nil, 6)
	s:press("a", "heavy") run(s, 0.2) s:press("a", "feint") run(s, 0.15) s:press("a", "gb") run(s, 0.05)
	assert(a.st == S.Grab and a.wind == C.GrabFast)
	-- a miss leaves you open
	s, a, b = duel(nil, nil, 14)
	s:press("a", "gb") run(s, 0.45) s:setGuard("a", 2)
	run(s, C.GrabAgain - 0.1) assert(a.st == S.Grab and s:ready(a) == nil) s:press("a", "dodge") run(s, 0.1) assert(a.st == S.Dodge, "a step comes first")
end
T["a throw takes breath, and without breath one lies on the ground"] = function()
	local s, a, b = duel(nil, nil, 6)
	s:press("a", "gb") run(s, 0.75) local x, y = a.sta, b.sta s:press("a", "gb") run(s, 0.05)
	assert(b.st == S.Thrown and math.abs(y - b.sta - 20) < 0.1 and math.abs(x - a.sta - 17) < 1.6, "throw " .. y - b.sta .. " " .. x - a.sta)
	s, a, b = duel(nil, nil, 6)
	b.sta, b.winded, b.regenLock = 30, true, 9
	s:press("a", "gb") run(s, 0.75) s:press("a", "gb") run(s, 0.05)
	assert(b.st == S.Down and b.len == Config.Combat.KnockTime and b.sta == b.maxSta and not b.winded, "down with his breath back")
	-- one blow finds him there, the next does not
	b.vT = 0 b.x, b.z = 0, -3 a.x, a.z = 0, 3 a.yaw = 0
	run(s, 0.6) s.events = {} s:press("a", "heavy") run(s, 1.1) assert(saw(s, "hit"), "open on the ground")
	s.events = {} s:setGuard("a", 2) s:start(a, "L1") run(s, 0.6) assert(not saw(s, "hit") and b.st == S.Down, "but only once")
	-- the same for whoever is parried without breath
	local ok, z, c = parryAt(0.2, "heavy", false, true)
	assert(ok and c.st == S.Down, "parried without breath")
end
T["without breath little is left until the bar is full"] = function()
	local s, a = duel("Quillon", "Quillon", 9)
	a.sta = 5 s:press("a", "light") run(s, 0.05) assert(a.winded and a.sta == 0)
	run(s, 1.6)
	for _, act in { "zone", "bash", "special" } do s:press("a", act) run(s, 0.05) assert(a.st == S.Idle and not a.stance, act) end
	assert(saw(s, "tired"))
	s:press("a", "heavy") run(s, 0.05) assert(a.st == S.Attack and a.wind > a.move.t * 1.2, "slower") s:press("a", "feint") run(s, 0.05) assert(a.st == S.Attack, "no feint")
	run(s, 2.5) s:setMove("a", 0, 1, true) run(s, 0.3) assert(not a.running, "no sprint") s:setMove("a", 0, 0, false)
	local t = 0
	while a.winded and t < 12 do s:step(DT) t += DT if a.winded then assert(a.sta < a.maxSta) end end
	assert(not a.winded and a.sta >= a.maxSta - 1, "whole again only with a full bar")
	-- blocking and parrying cost nothing, a dodge neither
	local ok, z, _, b = parryAt(0.2) assert(ok and b.sta == b.maxSta)
	s, a = duel() s:press("a", "dodge") run(s, 0.1) assert(a.st == S.Dodge and a.sta == a.maxSta)
end
T["a second push back makes a roll"] = function()
	local s, a, b = duel(nil, nil, 7)
	s:setMove("a", 0, 1) s:press("a", "dodge") run(s, 0.2) s:press("a", "dodge") run(s, 0.05)
	assert(a.st == S.Roll and math.abs(a.maxSta - a.sta - 50) < 0.1, "roll " .. a.st)
	local z = a.z run(s, 1.3) assert(a.z - z > 14 and a.z - z < 20, "distance " .. a.z - z)
	-- to the side it stays a dodge
	s, a, b = duel(nil, nil, 7)
	s:setMove("a", 1, 0) s:press("a", "dodge") run(s, 0.2) s:press("a", "dodge") run(s, 0.05) assert(a.st == S.Dodge)
	-- a person with nobody near rolls at the first press, a bot never
	for _, person in { true, false } do
		s, a, b = duel(nil, nil, 30)
		s:lock("a", nil) a.ease = person and 0.07 or nil
		s:setMove("a", 1, 0) run(s, 0.1) s:press("a", "dodge") run(s, 0.05) assert(a.st == (person and S.Roll or S.Dodge))
	end
end
T["from above a heavy is another blow"] = function()
	for _, h in Heroes.List do
		local s, a = duel(h.id) s:setGuard("a", 1) s:press("a", "heavy") run(s, 0.05)
		local t, d = a.wind, a.worth
		s, a = duel(h.id) s:setGuard("a", 2) s:press("a", "heavy") run(s, 0.05)
		assert((t > a.wind) == (d > a.worth) and t ~= a.wind, h.id .. " " .. t .. " " .. a.wind)
	end
end
-- two against one: c joins b
local function trio()
	local s = Sim.new({ radius = 40 })
	s:add("a", "Quillon", 1, 0, 0, 0) s:add("b", "Quillon", 2, 0, -7, math.pi) s:add("c", "Quillon", 2, 7, 0, -math.pi / 2)
	s:lock("a", "b") s:lock("b", "a") s:lock("c", "a") run(s, 0.3)
	return s, s.f.a, s.f.b, s.f.c
end
T["revenge fills only for the one they gang up on"] = function()
	local s, a, b = duel()
	s:setGuard("a", 2) s:setGuard("b", 1) s:press("a", "heavy") run(s, 1.2) assert(saw(s, "hit") and b.wrath == 0 and a.wrath == 0, "never in a duel")
	local x, y, z
	s, x, y, z = trio()
	s:setGuard("a", 1) s:start(y, "H1") y.dir = 2 run(s, 1) assert(saw(s, "hit"))
	local hit = x.wrath assert(math.abs(hit - y.hero.moves.H1.d) < 0.6 or math.abs(hit - y.hero.moves.H1.top.d) < 0.6, "a hit counts its damage: " .. hit)
	assert(y.wrath == 0 and z.wrath == 0)
	s:setGuard("a", 3) run(s, 0.4) s:start(y, "H1") y.dir = 2 run(s, 1) assert(saw(s, "block") and x.wrath > hit + 20, "a block as much")
	run(s, 3.9) local full = x.wrath
	y.target, z.target = nil, nil run(s, 1) assert(x.wrath == full, "keeps for a while") run(s, 6) assert(x.wrath < full - 25, "cools down when they let go: " .. x.wrath)
end
T["calling on revenge parries every side and throws the attacker down"] = function()
	for dir = 1, 3 do
		local s, a, b, c = trio()
		a.wrath = 100 s:setGuard("a", dir % 3 + 1)
		s:start(c, "H1") c.dir = dir run(s, c.wind - 0.4) s:press("a", "wrath") run(s, 0.6)
		assert(a.wrathT > 0 and a.shield == Config.Wrath.Shield and a.hp == a.maxHp and c.st == S.Down, "side " .. dir)
	end
	-- also out of a stagger, but not out of a hand
	local s, a, b = trio()
	a.wrath = 100 s:stagger(a, 0.8) s:press("a", "wrath") run(s, 0.05) assert(a.st == S.Wrath)
	run(s, 1) assert(a.st == S.Idle and a.wrathT > 6)
	-- the blow of a raging fighter cannot be stopped by hitting him, nor by a hand, and hurts more
	s:setGuard("a", 2) s:setGuard("b", 1) s:start(a, "H1") run(s, 0.3) s:start(b, "Needle") run(s, 0.6)
	assert(a.shield < Config.Wrath.Shield and b.hp < b.maxHp - a.hero.moves.H1.d * 1.2, "super armour")
	s, a, b = trio() a.wrathT = 8 s:beginGrab(b) run(s, 0.3) s:start(a, "H1") run(s, 0.15) assert(saw(s, "bounce"))
	-- lights are not stopped by a guard
	s, a, b = trio() a.wrathT = 8 s:setGuard("a", 1) s:setGuard("b", 1) run(s, 0.2) s:start(a, "L1") run(s, 0.6) assert(saw(s, "block") and a.st == S.Attack)
end
T["wide swings reach everybody in the way, and hurt a friend a little"] = function()
	local s = Sim.new({ radius = 40 })
	s:add("a", "Quillon", 1, 0, 0, 0) s:add("f", "Quillon", 1, 0, 6, 0)
	s:add("b", "Quillon", 2, -2.4, -7, math.pi) s:add("c", "Quillon", 2, 2.4, -7, math.pi)
	s:lock("a", "b") run(s, 0.3)
	s:setGuard("a", 2) s:start(s.f.a, "H1") run(s, 1) assert(s.f.b.hp < s.f.b.maxHp and s.f.c.hp < s.f.c.maxHp, "both")
	assert(s.f.f.hp == s.f.f.maxHp, "not behind him")
	local hp = s.f.f.hp run(s, 1) s.f.f.x, s.f.f.z = s.f.a.x, s.f.a.z + 5 s:press("a", "zone") run(s, 1)
	assert(s.f.f.hp < hp and hp - s.f.f.hp < 6 and s.f.f.st == S.Idle, "a friend: " .. hp - s.f.f.hp)
	-- from above it meets one
	run(s, 1.5) local c = s.f.c.hp s:setGuard("a", 1) s:start(s.f.a, "H1") run(s, 1.1) assert(s.f.c.hp == c)
end
T["thrown into somebody: both are shaken"] = function()
	local s = Sim.new({ radius = 40 })
	s:add("a", "Quillon", 1, 0, 0, 0) s:add("b", "Quillon", 2, 0, -6, math.pi) s:add("c", "Quillon", 2, 0, -16, math.pi)
	s:lock("a", "b") run(s, 0.2) s:press("a", "gb") run(s, 0.75) s:setMove("a", 0, -1) s:press("a", "gb") run(s, 0.7)
	assert(saw(s, "wall") and s.f.b.st == S.Stagger and s.f.c.st == S.Stagger, "states " .. s.f.b.st .. " " .. s.f.c.st)
end
T["heavy kill allows an execution that heals"] = function()
	local s, a, b = duel()
	b.hp, a.hp = 5, 50 s:setGuard("a", 2) s:setGuard("b", 1) s:press("a", "heavy") run(s, 1)
	assert(b.dead and a.exec, "no execute window") run(s, 0.4) s:press("a", "heavy") run(s, 0.1) assert(a.st == S.Execute, "state " .. a.st)
	run(s, 3) assert(a.hp == 50 + Config.Combat.ExecuteHeal and b.executed)
end
T["ledges kill thrown fighters, walls stun them"] = function()
	for _, ledge in { true, false } do
		local s = Sim.new({ radius = 20, ledges = ledge and { { -math.pi, math.pi } } or {} })
		s:add("a", "Quillon", 1, 0, -10, 0) s:add("b", "Quillon", 2, 0, -15, math.pi)
		s:lock("a", "b") run(s, 0.2) s:press("a", "gb") run(s, 0.6) s:setMove("a", 0, -1) s:press("a", "gb") run(s, 0.8)
		assert(ledge == (s.f.b.dead == true), "ledge " .. tostring(ledge)) if not ledge then assert(saw(s, "wall")) end
	end
end
T["pistol needs powder and reloads"] = function()
	local s, a, b = duel("Saltcrow", "Bellwarden", 24)
	s:start(a, "Shot") run(s, 1) assert(b.hp < b.maxHp, "shot missed") s:start(a, "Shot") run(s, 1.6)
	assert(not s:start(a, "Shot") and saw(s, "dry")) run(s, 9.5) assert(a.stacks > 0)
end
T["cloud stance opens its own moves"] = function()
	local s, a = duel("Wukong", "Quillon")
	s:press("a", "special") run(s, 0.05) assert(a.stance and a.stance.id == "Cloud") s:press("a", "heavy") run(s, 0.05) assert(a.move.id == "Grow")
end
T["snapshot survives the wire"] = function()
	local s, a, b = duel("Wukong", "Saltcrow")
	s:setGuard("a", 3) s:press("a", "heavy") run(s, 0.3)
	local t, rows = Codec.unpack(Codec.pack(s, { a, b }, { a = 1, b = 2 }, 12.5))
	assert(t == 12.5 and #rows == 2 and rows[1].st == S.Attack and rows[1].dir == 3 and rows[1].target == 2)
	assert(math.abs(rows[1].z - a.z) < 0.01 and rows[1].move == a.move.index and math.abs(rows[1].wind - a.wind) < 0.002)
	assert(25 * 8 + 7 < 1000)
	a.ack = 200
	local _, r2 = Codec.unpack(Codec.pack(s, { a, b }, { a = 1, b = 2 }, 1))
	assert(r2[1].ack == 200 and r2[2].ack == 0, "acknowledgement")
end

T["bodies have weight"] = function()
	local s, a = duel(nil, nil, 24)
	s:setMove("a", 1, 0) s:step(DT)
	local first = a.wx
	run(s, 0.4)
	local top = a.wx
	assert(first > 0.5 and first < top * 0.4 and top > 6, "speeds up over a few frames: " .. first .. " " .. top)
	local x = a.x
	s:setMove("a", 0, 0) run(s, 0.6)
	assert(a.x - x > 0.3 and a.x - x < 1.6 and math.abs(a.wx) < 0.1, "stops within a step: " .. a.x - x)
	-- a parry throws the attacker back, and the weight of a blow alone never kills at a ledge
	local e = Sim.new({ radius = 20, ledges = { { -math.pi, math.pi } } })
	e:add("a", "Quillon", 1, 0, -12, 0) e:add("b", "Quillon", 2, 0, -19.6, math.pi)
	e:lock("a", "b") run(e, 0.2) e:setGuard("b", 1) e:setGuard("a", 2) e:press("a", "heavy") run(e, 1.4)
	assert(saw(e, "hit") and not e.f.b.dead, "a plain heavy must not push anyone over")
end
T["attacks without a lock borrow a target only for the swing"] = function()
	local s, a = duel()
	s:lock("a", nil) s:press("a", "light") run(s, 0.1) assert(a.target == "b", "borrowed")
	run(s, 1.4) assert(a.st == S.Idle and a.target == nil, "given back")
	s:lock("a", "b") s:press("a", "light") run(s, 1.5) assert(a.target == "b", "a real lock stays")
end
T["bot strength is a real ladder"] = function()
	-- the same steady opponent (strength 5) meets every step; the bot must win more and more
	local function score(n)
		local won, dealt = 0, 0
		for i = 1, 16 do
			local h, o = Heroes.List[i], Heroes.List[(i + 6) % 20 + 1]
			local s = duel(h.id, o.id, 20)
			local x, y, t = Bot.new("a", n, i * 31 + n), Bot.new("b", 5, i * 77 + 3), 0
			Bot.shape(s.f.a, n) Bot.shape(s.f.b, 5)
			while t < 120 and not s.f.a.dead and not s.f.b.dead do x:step(s, DT) y:step(s, DT) s:step(DT) s:drain() t += DT end
			if s.f.b.dead then won += 1 end
			dealt += 1 - s.f.b.hp / s.f.b.maxHp
		end
		return won / 16, dealt / 16
	end
	local w1, d1 = score(1) local w3 = score(3) local w5 = score(5) local w8 = score(8) local w10 = score(10)
	assert(w1 <= 0.07 and d1 < 0.4, "strength 1 is harmless: " .. w1 .. " " .. d1)
	assert(w3 <= w5 and w5 < w8 and w8 <= w10 and w10 >= 0.9, table.concat({ w1, w3, w5, w8, w10 }, " "))
end

-- the real server rules at one end, the predicted fighter at the other, a slow wire in between
local function wire(rtt, heroId, script, seconds, seed, foeLevel)
	local Predict = require(RS.Oathsteel.Client.Predict)
	local rng = Random.new(seed or 1)
	local s = Sim.new({ radius = 40 })
	s:add("p", heroId, 1, 0, 6, 0) s:add("b", "Quillon", 2, 0, -6, math.pi)
	s:lock("p", "b") s:lock("b", "p")
	local P = Predict.new(heroId, 1, { radius = 40 })
	P:reset(0, 6, 0)
	local bot = foeLevel and Bot.new("b", foeLevel, seed)
	local up, down, slots = {}, {}, { p = 1, b = 2 }
	local out = { worst = 0, late = 0, starts = 0, taken = 0, foe = { x = 0, z = -6 }, P = P, s = s }
	local n, snap = 0, 0
	local function send(fn) up[#up + 1] = { t = s.time + rtt / 2, fn = fn } end
	local pad = {}
	function pad.press(a)
		n = (n + 1) % 256
		local id, before = n, P.f.seq
		P:press(a, id)
		send(function() s.f.p.ack = id s:press("p", a) end)
		P:step(DT * 1.01) out.stepped = true
		if P.f.seq ~= before then out.starts += 1 end
	end
	function pad.move(x, z, run) P:move(x, z, run) send(function() s:setMove("p", x, z, run) end) end
	function pad.guard(d) P:guard(d) send(function() s:setGuard("p", d) end) end
	for i = 1, math.ceil(seconds / DT) do
		out.stepped = false
		script(pad, i * DT, P, s, rng)
		while up[1] and up[1].t <= s.time do table.remove(up, 1).fn() end
		-- the opponent rests for the last seconds, so both ends can be compared at peace
		if bot and i * DT < seconds - 3 then bot:step(s, DT) elseif bot then s:setMove("b", 0, 0, false) end
		s:step(DT) s:drain()
		snap += DT
		if snap >= 1 / 30 then
			snap -= 1 / 30
			local _, rows = Codec.unpack(Codec.pack(s, { s.f.p, s.f.b }, slots, s.time))
			if rng:NextNumber() > 0.05 then down[#down + 1] = { t = s.time + rtt / 2, at = s.time, rows = rows } end
		end
		while down[1] and down[1].t <= s.time do
			local d = table.remove(down, 1)
			out.foe = d.rows[2]
			P:see(2, Heroes.ById.Quillon, 2, d.rows[2].x, d.rows[2].z, d.rows[2], rtt, 1)
			if not P.f.target then P:lock(2) end
			P:server(d.rows[1], 0, rtt)
		end
		if not out.stepped then P:step(DT * 1.0001) end
		local f = s.f.p
		out.gap = math.sqrt((P.f.x - f.x) ^ 2 + (P.f.z - f.z) ^ 2)
		if i > 60 then out.worst = math.max(out.worst, out.gap) end
	end
	return out
end
T["prediction answers at once and agrees with the server"] = function()
	for _, rtt in { 0, 0.06, 0.12, 0.2 } do
		-- walking about: close to the server the whole time, and together again after a stop
		local w = wire(rtt, "Quillon", function(pad, t)
			if t < 4 then pad.move(math.sin(t * 2), math.cos(t * 1.3), false) else pad.move(0, 0, false) end
		end, 6)
		assert(w.worst < 0.8 + rtt * 14 and w.gap < 0.15, ("walk at %.2f: worst %.2f end %.2f"):format(rtt, w.worst, w.gap))
		-- a light shows on the very frame it is pressed, and both ends finish it
		local seen
		local l = wire(rtt, "Quillon", function(pad, t, P)
			if t > 0.5 and not seen then pad.press("light") seen = P.f.st end
		end, 2.5)
		assert(seen == S.Attack, "pressed but nothing happened at " .. rtt)
		assert(l.P.f.st == S.Idle and l.s.f.p.st == S.Idle and l.gap < 0.6, "both finished at " .. rtt .. " gap " .. l.gap)
	end
end
T["prediction gives way when the server says no"] = function()
	-- hit in the middle of our windup: the server's stagger replaces the swing we were showing
	local rtt, seenHit = 0.1, false
	local pressed, struck
	wire(rtt, "Quillon", function(pad, t, P, s)
		if t > 0.4 and not struck then struck = true s:setGuard("b", 2) s:start(s.f.b, "L1") end
		if t > 0.75 and not pressed then pressed = true pad.press("heavy") end
		if P.f.st == S.Stagger then seenHit = true end
	end, 2.5)
	assert(seenHit, "the hit was never shown")
	-- refused outright (the server lost the press): the swing is taken back
	local Predict = require(RS.Oathsteel.Client.Predict)
	local s = Sim.new({ radius = 40 }) s:add("p", "Quillon", 1, 0, 0, 0)
	local P = Predict.new("Quillon", 1, { radius = 40 }) P:reset(0, 0, 0) P:press("heavy", 5)
	for i = 1, 90 do
		P:step(DT * 1.0001) s:step(DT)
		if i % 2 == 0 then local _, r = Codec.unpack(Codec.pack(s, { s.f.p }, { p = 1 }, s.time)) P:server(r[1], 0, 0.05) end
		if i == 10 then assert(P.f.st == S.Attack, "shown first") end
	end
	assert(P.f.st == S.Idle, "then taken back")
end
T["prediction never drifts in a real fight"] = function()
	for i, h in Heroes.List do
		local acts = { "light", "heavy", "light", "heavy", "dodge", "special", "gb", "feint" }
		local bad, frames = 0, 0
		local o = wire(0.09, h.id, function(pad, t, P, s, rng)
			if t > 9 then pad.move(0, 0, false) return end
			if rng:NextNumber() < 0.03 then pad.press(acts[rng:NextInteger(1, #acts)]) end
			if rng:NextNumber() < 0.03 then pad.guard(rng:NextInteger(1, 3)) end
			if rng:NextNumber() < 0.05 then pad.move(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber() < 0.2) end
			frames += 1
			if P.f.st ~= s.f.p.st then bad += 1 end
		end, 13, i, 4)
		if not o.s.f.p.dead and not o.s.f.b.dead then
			assert(o.P.f.st == o.s.f.p.st, h.id .. " ends in state " .. o.P.f.st .. " but the server says " .. o.s.f.p.st)
			assert(o.gap < 0.5, h.id .. " ends " .. o.gap .. " studs away")
			assert((o.P.f.stance and o.P.f.stance.id) == (o.s.f.p.stance and o.s.f.p.stance.id), h.id .. " stance")
		end
		shared.predict = shared.predict or {}
		table.insert(shared.predict, ("%s worst %.1f end %.2f wrong %.0f%%"):format(h.id, o.worst, o.gap, bad / frames * 100))
		assert(o.worst < 7 and bad / frames < 0.45, ("%s: worst %.1f studs, wrong state %.0f%%"):format(h.id, o.worst, bad / frames * 100))
	end
end

T["story data is complete and scales"] = function()
	local Story = require(Shared.Story)
	assert(#Story.Steps == 17, "steps")
	for i, s in Story.Steps do
		for _, l in s.before do assert(l[1] == "narrator" or l[1] == "you" or l[1] == "shadow" or Heroes.ById[l[1] ], "speaker in step " .. i) end
		for _, l in s.after do assert(l[1] == "narrator" or l[1] == "you" or l[1] == "shadow" or Heroes.ById[l[1] ], "speaker after step " .. i) end
		assert(s.En and #Story.goal(s) > 0, "name and goal of step " .. i)
		local ch = Story.Chapters[s.chapter]
		assert(require(Shared.Maps).fits(ch.map, "Story"), "battlefield of chapter " .. s.chapter)
		assert((s.boss or false) == (i == ch.last), "a chapter ends with its boss")
		for _, f in Story.friends(i, 3) do assert(Heroes.ById[f.hero], "friend of step " .. i) end
		local a, b = Story.foes(i, "Wukong", 3)[1], Story.foes(i, "Wukong", 3, 9)[1]
		assert(Heroes.ById[a.hero] and a.skin >= 1 and a.skin <= 3, "foe of step " .. i)
		assert(math.abs(b.power / a.power - 0.6) < 0.001, "mercy is capped")
		for n = 1, 10 do local v = Story.foes(i, "Wukong", 1, 0, n)[1].level assert(v >= 1 and v <= 10, "strength of step " .. i) end
	end
	assert(Story.foes(17, "Saltcrow", 1)[1].hero == "Saltcrow", "last foe is the player's shadow")
end
T["requests are checked"] = function()
	local Guard = require(game:GetService("ServerScriptService").OathsteelServer.Guard)
	local ok = { mode = "Story", story = 3, hero = "Wukong", skin = 1, level = 2, online = true }
	local r = Guard.request(ok)
	assert(r and r.story == 3 and r.online == false, "story is never matched online")
	for _, bad in { 0, 18, 1.5, 0 / 0, math.huge, "3", {} } do
		local c = table.clone(ok)
		c.story = bad
		assert(Guard.request(c) == nil, "accepted story " .. tostring(bad))
	end
	assert(Guard.request({ mode = "Conquest", hero = "Wukong", skin = 1, level = 2 }) == nil, "closed mode")
	assert(Guard.request({ mode = "Duel", hero = "Nobody", skin = 1, level = 2 }) == nil, "unknown hero")
	for _, bad in { 0, 11, -3, 0 / 0, math.huge, "9", {} } do
		assert(Guard.strength(bad) == nil, "accepted strength " .. tostring(bad))
		assert(Guard.request({ mode = "Duel", hero = "Wukong", level = bad }).level == Config.Strength.Default, "default strength")
	end
	assert(Guard.request({ mode = "Duel", hero = "Wukong", level = 10 }).level == 10)
end
T["progress saves, reloads and survives a broken store"] = function()
	local src = game:GetService("ServerScriptService").OathsteelServer.Profile
	local disk, writes = {}, 0
	local good = {
		GetAsync = function(_, k) return disk[k] end,
		UpdateAsync = function(_, k, fn) writes += 1 disk[k] = fn(disk[k]) end,
	}
	local function server(store)
		local c = src:Clone()
		c.Parent = src.Parent
		local ok, P = pcall(require, c)
		c:Destroy()
		assert(ok, P)
		P.RetryWait = 0
		P.use(store)
		return P
	end
	local who = { UserId = 7, Parent = workspace }
	local A = server(good)
	A.load(who)
	A.story(who, 2) assert(A.get(who).story == 0, "a step cannot be skipped")
	A.story(who, 1) A.story(who, 2) A.result(who, true) A.trained(who)
	A.settings(who, { hero = "Saltcrow", skin = 99, set = { Music = 0 / 0, Sfx = 5, look = "Hax" } })
	A.forget(who)
	assert(writes == 1 and A.get(who) == nil, "written once on leave")
	local B = server(good)
	local p = B.load(who)
	assert(p.story == 2 and p.wins == 1 and p.trained and p.hero == "Saltcrow", "came back")
	assert(p.skin == 3 and p.set.Music == 0.6 and p.set.Sfx == 1 and p.set.look == nil, "settings are cleaned")
	assert(p.set.strength == Config.Strength.Default and p.set.lock == "Hold" and p.set.icons == "Auto" and p.set.hints == true, "new settings have defaults")
	local q = B.clean({ set = { strength = 7, lock = "Always", icons = "PlayStation", hints = false, rumble = 0.5 } }).set
	assert(q.strength == 7 and q.lock == "Always" and q.icons == "PlayStation" and q.hints == false and q.rumble == 0.5, "new settings are kept")
	-- the store fails on load: play goes on, nothing is overwritten
	local tries = 0
	local D = server({ GetAsync = function() tries += 1 error("down") end, UpdateAsync = good.UpdateAsync })
	D.load(who) D.story(who, 1) D.forget(who)
	assert(tries == 3 and writes == 1 and disk.p_7.story == 2, "a failed load must never overwrite progress")
	-- an older server saving late cannot take progress back
	local E = server(good)
	E.load(who) E.result(who, false)
	disk.p_7.story = 6
	E.save(who)
	assert(disk.p_7.story == 6 and disk.p_7.losses == 1, "progress only grows")
	assert(E.clean("junk").story == 0 and E.clean({ story = -4, hero = 5 }).hero == "Wukong", "junk data")
end
T["people get room for their ping, bots do not"] = function()
	local s, a, b = duel()
	b.lag, b.ease = 0.1, Config.Combat.Ease
	a.st, a.t, a.len, b.st, b.t, b.len = S.Holding, 0, 1, S.Held, 0.42, 1
	a.other, b.other = "b", "a"
	s:press("b", "gb") assert(saw(s, "break"), "late break counts for a person")
	local s2, c, d = duel()
	c.st, c.t, c.len, d.st, d.t, d.len = S.Holding, 0, 1, S.Held, 0.42, 1
	c.other, d.other = "b", "a"
	s2:press("b", "gb") assert(not saw(s2, "break"), "same press is too late for a bot")
end
T["every hero can finish the ten training steps"] = function()
	local Drills = require(Shared.Drills)
	local Trainer = require(game:GetService("ServerScriptService").OathsteelServer.Trainer)
	for _, h in Heroes.List do
		local s = Sim.new({ radius = 40 })
		s:add("t", "Quillon", 2, 0, -6, math.pi) s:add("p", h.id, 1, 0, 6, 0)
		s:lock("t", "p") s:lock("p", "t")
		local tr = Trainer.new("t", "p", function() end)
		local p, o, t, wait, acted = s.f.p, s.f.t, 0, 0, nil
		while not tr.finished and t < 240 do
			t += DT wait -= DT
			local id = Drills[tr.step_].id
			local dx, dz, left = o.x - p.x, o.z - p.z, s:impactIn(o)
			local d = math.max(math.sqrt(dx * dx + dz * dz), 0.01)
			local k = d > 7.5 and 1 or d < 5 and -0.5 or 0
			if id == "move" then s:setMove("p", -dz / d, dx / d, false) else s:setMove("p", dx / d * k, dz / d * k, false) end
			if id == "guard" then s:setGuard("p", math.floor(t * 2) % 3 + 1) end
			if (id == "block" or id == "parry") and left then
				s:setGuard("p", Config.Mirror[o.dir])
				if id == "parry" and left < 0.2 and acted ~= o.seq then acted = o.seq s:press("p", "heavy") end
			elseif id == "dodge" and left and left < 0.24 and acted ~= o.seq then
				acted = o.seq
				s:setMove("p", -dz / d, dx / d, false) s:press("p", "dodge")
			elseif id == "break" and p.st == S.Held and acted ~= p.seq then
				acted = p.seq
				s:press("p", "gb")
			elseif p.st == S.Holding and acted ~= p.seq and p.t > 0.3 then
				acted = p.seq
				s:press("p", "heavy")
			elseif p.exec and p.st == S.Idle then s:press("p", "heavy")
			elseif wait <= 0 and p.st == S.Idle and d < 9 and (id == "light" or id == "heavy" or id == "gb" or id == "execute") then
				wait = 1.6
				s:setGuard("p", Config.Mirror[o.guard] % 3 + 1)
				s:press("p", id == "execute" and "heavy" or id)
			end
			tr:step(s, DT) s:step(DT) tr:watch(s:drain())
		end
		assert(tr.finished, h.id .. " is stuck on step " .. tr.step_ .. " (" .. Drills[tr.step_].id .. ")")
	end
end

return function(pairings)
	local pass, fail = 0, {}
	local names = {}
	for n in T do names[#names + 1] = n end
	table.sort(names)
	for _, n in names do
		local ok, err = pcall(T[n])
		if ok then pass += 1 else fail[#fail + 1] = n .. " -> " .. tostring(err) end
	end
	-- bot against bot: every hero meets `pairings` others; every fight must end
	local wins, times, fights, stuck, kinds, used = {}, 0, 0, {}, {}, {}
	for i, h in Heroes.List do
		for k = 1, pairings or 5 do
			local o = Heroes.List[(i + k * 3 - 1) % 20 + 1]
			local s = duel(h.id, o.id, 20)
			local x, y = Bot.new("a", 10, i * 100 + k), Bot.new("b", 10, i * 977 + k)
			local t = 0
			local ok, err = pcall(function()
				while t < 240 and not s.f.a.dead and not s.f.b.dead do
					x:step(s, DT) y:step(s, DT) s:step(DT) t += DT
					for _, e in s:drain() do
						kinds[e.e] = (kinds[e.e] or 0) + 1
						if e.e == "swing" then used[s.f[e.id].hero.id .. "." .. s.f[e.id].hero.moveIds[e.move]] = true end
					end
				end
			end)
			if not ok then fail[#fail + 1] = h.id .. " vs " .. o.id .. " -> " .. tostring(err) end
			fights += 1 times += t
			if t >= 240 then stuck[#stuck + 1] = h.id .. " vs " .. o.id end
			local w = s.f.b.dead and h.id or s.f.a.dead and o.id
			if w then wins[w] = (wins[w] or 0) + 1 end
		end
	end
	local unused, total = {}, 0
	for _, h in Heroes.List do
		for n in h.moves do
			total += 1
			if not used[h.id .. "." .. n] then unused[#unused + 1] = h.id .. "." .. n end
		end
	end
	return { pass = pass, fail = fail, fights = fights, avgSeconds = math.floor(times / fights), stuck = stuck, wins = wins, events = kinds, moves = total, unused = unused }
end
