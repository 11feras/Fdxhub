-- the rest of the game, played with a pad only: pause, training, story, 2v2, lock modes, unplugging, rematch, queue
local rig, pilot, dump = require("./rig"), require("./pilot"), require("./dump")
local process = require("@lune/process")
local what, arg = process.args[1], process.args[2]
math.randomseed(tonumber(arg) or 5)
local l = rig({ pad = true, w = 1280, h = 720, lag = 0.04, jitter = 0.01, loss = 0.01, seed = tonumber(arg) or 5 })
l.K = require("@lune/roblox").Enum.KeyCode
local t0 = os.clock()
l.run(3)
local c = l.core
local Focus = l.cache["ReplicatedStorage/Oathsteel/Client/Focus"]
local Ui = l.cache["ReplicatedStorage/Oathsteel/Client/UiKit"]
local S = l.req("ReplicatedStorage/Oathsteel/Shared/Config").State
local shots = 0
local function shot(n) shots += 1 dump(l, ("shots/mode_%s_%02d_%s.json"):format(what, shots, n)) end
local function tap(code, t) l.down(code) l.run(t or 0.08) l.up(code) l.run(0.12) end
local DPAD = { up = "DPadUp", down = "DPadDown", left = "DPadLeft", right = "DPadRight" }
-- walk the focus to a button the way a thumb would, along the shortest path
local function nav(key)
	for _ = 1, 3 do
		local items = Focus.items()
		local from, goal = Focus.item, nil
		for _, g in items do if Ui.items[g].key == key then goal = g end end
		assert(goal, "no button " .. key .. " here: " .. (function() local t = {} for _, g in items do t[#t + 1] = tostring(Ui.items[g].key) end return table.concat(t, ",") end)())
		if from == goal then return end
		local q, prev = { from }, { [from] = { false } }
		local i = 1
		while q[i] and not prev[goal] do
			local g = q[i]
			for dir in DPAD do
				local d = Ui.items[g]
				if not (d and d.adjust and (dir == "left" or dir == "right")) then
					local n = Focus.pick(items, g, dir)
					if n and not prev[n] then prev[n] = { g, dir } q[#q + 1] = n end
				end
			end
			i += 1
		end
		assert(prev[goal], "cannot reach " .. key .. " from " .. tostring(Focus.key))
		local path, g = {}, goal
		while prev[g][1] do table.insert(path, 1, prev[g][2]) g = prev[g][1] end
		for _, dir in path do tap(DPAD[dir], 0.05) end
		if Focus.key == key then return end
	end
	error("focus is on " .. tostring(Focus.key) .. " instead of " .. key)
end
local function click(key) nav(key) tap("ButtonA") end
local function fight() assert(l.run(16, function() return c.state == "match" and c.phase == "fight" end), "the fight did not start, state " .. tostring(c.state) .. " phase " .. tostring(c.phase)) end
local function match() return l.m end

if what == "pause" then
	click("go") fight()
	l.run(1)
	local bots = {}
	tap("ButtonSelect") l.run(0.4)
	assert(c.panel.on, "the pause panel did not open")
	shot("open")
	local m = match()
	local t = m.sim.t or m.sim.time
	local h1 = m.left or m.time or m.clock
	l.run(2)
	print("paused on server", m.paused, "left", h1, m.left)
	assert(m.paused, "the server goes on") assert(h1 == (m.left or m.time or m.clock), "the clock runs while paused")
	local before = c.menu.set.strength
	nav("strength") tap("DPadRight") tap("DPadRight") tap("DPadRight") l.run(0.3)
	print("strength", before, "->", c.menu.set.strength)
	for _, b in m.bots or {} do print("bot level", b.level or b.n or "?") end
	click("hints") l.run(0.2) print("hints", c.hud.hints) click("hints") print("hints", c.hud.hints)
	tap("ButtonB") l.run(0.4)
	assert(not c.panel.on, "circle did not close the panel")
	l.run(1) print("after resume", m.paused, m.left)
	assert(not m.paused, "the fight did not resume")
	tap("ButtonSelect") l.run(0.3) click("leave") 
	assert(l.run(6, function() return c.state == "menu" end), "leaving did not return to the menu")
	l.run(1) shot("menu") print("texts", table.concat(l.texts(), "|"):sub(1, 200))
elseif what == "training" then
	click("tabLearn") l.run(0.2) shot("learn")
	click("learn") fight()
	l.down("ButtonL2")
	local steps, last = {}, nil
	local p = { at = 0 }
	local Drills = l.req("ReplicatedStorage/Oathsteel/Shared/Drills")
	local pl = pilot(l, { parry = 1, react = 0.2 })
	pl.held = true
	local base = pl.step
	local done = l.run(400, function()
		if c.state == "menu" then return true end
		for i = #pl.plan, 1, -1 do if pl.plan[i][1] <= l.clock then table.remove(pl.plan, i)[2]() end end
		if c.phase ~= "fight" then return end
		local id = c.drill and Drills[c.drill].id
		if id ~= last then
			steps[#steps + 1] = ("%s %.0f"):format(id or "?", l.clock) last = id
			if id then l.after = l.clock + 1.2 end
		end
		if l.after and l.clock > l.after then l.after = nil shot("step_" .. id) end
		local me, foe = c.rigs[c.you], c.foe and c.rigs[c.foe]
		if not me or not foe or not id then return end
		local d = (foe.pos - me.pos).Magnitude
		local f = c.pred.f
		if id == "move" then l.stick(1, math.sin(l.clock) > 0 and 1 or -1, 0) return end
		pl.walk(0, d > 7.4 and 0.8 or d < 5 and -0.4 or 0)
		if l.clock < p.at then return end
		local function side(x) pl.side(x) end
		if me.last.exec then pl.act("heavy") p.at = l.clock + 0.5 return end
		if id == "guard" then side(math.floor(l.clock) % 3 + 1) p.at = l.clock + 0.5
		elseif id == "light" or id == "heavy" or id == "execute" then
			if f.st == S.Idle and d < 8 then
				side(foe.last.guard % 3 + 1)
				local a = id == "light" and "light" or "heavy"
				table.insert(pl.plan, { l.clock + 0.12, function() pl.act(a) end }) p.at = l.clock + 1.3
			end
		elseif id == "block" or id == "parry" then
			if c.hud.threat then side(c.hud.threat) if id == "parry" and c.hud.now then pl.act("heavy") p.at = l.clock + 1 end end
		elseif id == "dodge" then
			if c.hud.body and foe.last.t and foe.last.t > 0.3 then l.stick(1, 1, 0) pl.act("dodge") p.at = l.clock + 1 end
		elseif id == "gb" then
			if me.last.st == S.Holding then pl.act("heavy") p.at = l.clock + 1 elseif f.st == S.Idle and d < 7 then pl.act("gb") p.at = l.clock + 0.7 end
		elseif id == "break" then
			if me.last.st == S.Held then pl.act("gb") p.at = l.clock + 0.6 end
		end
	end)
	print("done", done, "at", l.clock, "steps", table.concat(steps, "  "))
	assert(done, "training did not finish, stuck at " .. tostring(last))
	l.run(1) shot("ready")
	print(table.concat(l.texts(), "|"):sub(1, 300))
	assert(table.find(l.texts(), "YOU ARE READY"), "no closing card")
elseif what == "arena" then
	-- the training arena by pad: another opponent from the hero select, new orders in the fight, another hero, out
	click("Arena") l.run(0.3)
	click("foe") l.run(0.8)
	assert(c.menu.roster.on, "the hero select did not open")
	shot("roster")
	tap("ButtonR1") l.run(0.3)
	local shown = c.menu.roster.hero
	l.stick(2, 1, 0) l.run(0.5) l.stick(2, 0, 0)
	assert(math.abs(c.menu.roster.turn) > 0.5, "the hero does not turn")
	tap("DPadDown") l.run(1)
	assert(c.menu.roster.hero ~= shown, "walking down the list shows the next hero")
	click("move2") l.run(0.3)
	assert(c.acting and c.acting.move, "the hero does not show the move")
	l.run(2)
	local foe = c.menu.roster.hero
	nav("pick" .. foe) tap("ButtonA") l.run(0.4)
	assert(not c.menu.roster.on and c.menu.practice.foe == foe, "the choice was not kept")
	shot("page")
	click("go") fight()
	local m = match()
	assert(m.modeName == "Arena" and m.seats[2].hero == foe, "wrong opponent " .. m.seats[2].hero)
	l.down("ButtonL2") l.run(1)
	shot("start")
	local order = {}
	for i = 1, 9 do
		tap("DPadRight") l.run(0.4)
		order[i] = m.partner.rules.act
		assert(c.menu.practice.rules.act == order[i], "screen and server differ")
		local seen = 0
		local from = m.sim.emit
		m.sim.emit = function(s, k, d) if (k == "start" or k == "grab") and d.id == "s2" then seen += 1 end return from(s, k, d) end
		l.run(7)
		m.sim.emit = from
		print(order[i], "blows", seen, "hp", math.floor(m.fighters[1].hp), math.floor(m.fighters[2].hp))
		assert(seen >= 1, "the partner does nothing: " .. order[i])
		assert(not m.fighters[1].dead, "somebody fell in the endless training")
		if i == 3 then shot("heavy") end
	end
	tap("DPadLeft") l.run(0.3)
	tap("DPadUp") l.run(0.3)
	print("defence", m.partner.rules.guard)
	shot("defence")
	tap("DPadDown") l.run(0.2)
	assert(math.abs(m.fighters[1].z - 7) < 2, "nobody went back to the start " .. m.fighters[1].z)
	tap("ButtonSelect") l.run(0.4) shot("pause")
	click("swaphero") l.run(0.3) shot("swap")
	click("nationTide") l.run(0.2)
	click("swapAnchorman")
	l.run(1) fight() l.run(1)
	assert(match() ~= m and match().seats[1].hero == "Anchorman" and match().seats[2].hero == foe, "the hero was not changed")
	assert(match().partner.rules.guard == m.partner.rules.guard, "the orders were lost")
	shot("again")
	tap("ButtonSelect") l.run(0.3) click("leave")
	assert(l.run(6, function() return c.state == "menu" end), "leaving did not return to the menu")
	l.run(1) shot("menu")
elseif what == "story" then
	click("tabStory") l.run(0.2) shot("page")
	click("go") l.run(1) shot("scene")
	for _ = 1, 12 do if c.state == "match" then break end tap("ButtonA") l.run(0.5) end
	fight()
	local p = pilot(l, { parry = 0.6 })
	l.tick = function() p.step() end
	assert(l.run(200, function() return c.state == "menu" end), "the story fight did not end")
	l.tick = nil
	l.run(1.5) shot("after") print(table.concat(l.texts(), "|"):sub(1, 400))
	for _ = 1, 14 do if l.find("NEXT MISSION") or l.find("AGAIN") then break end tap("ButtonA") l.run(0.6) end
	shot("card") print(table.concat(l.texts(), "|"):sub(1, 400))
	tap("ButtonA") l.run(1.5)
	shot("next") print("state", c.state, table.concat(l.texts(), "|"):sub(1, 300))
	for _ = 1, 14 do if c.state == "match" then break end tap("ButtonA") l.run(0.6) end
	fight() print("second fight", c.roster[2].hero, l.clock)
elseif what == "brawl" then
	click("Brawl")
	click("go") fight()
	assert(#c.roster == 4, "2v2 has " .. #c.roster)
	shot("start")
	local seen = {}
	for i = 1, 5 do seen[#seen + 1] = tostring(c.foe) tap("ButtonR3") l.run(0.35) end
	print("targets", table.concat(seen, " "))
	-- an execution stops only the two it is about
	local others, own = 0, 0
	local was = c.fxOn.execute
	c.fxOn.execute = function(self, e, ...)
		local before = self.cine
		was(self, e, ...)
		if e.id == self.you or e.on == self.you then own += 1 assert(self.cine and self.cam.mode == "execute", "no picture of our own execution")
		else others += 1 assert(self.cine == before and self.cam.mode ~= "execute", "somebody else's execution took the screen") end
	end
	-- the two others: our own fight must go on as if nothing had happened
	local three = c.rigs[c.you == 1 and 2 or 1].team == c.team and (c.you == 1 and 2 or 1) or 3
	c.fxOn.execute(c, { id = c.foe, on = three }, c.rigs[c.foe], nil, c.rigs[three])
	l.run(0.5)
	assert(not c.cine and c.cam.mode == "duel", "the fight was interrupted")
	c.rigs[c.foe].exec, c.rigs[three].exec = nil, nil
	local p = pilot(l, { parry = 0.5 })
	l.tick = function() p.step() end
	l.run(18) shot("mid")
	assert(l.run(300, function() return c.state == "menu" end), "the brawl did not end")
	print("executions: ours", own, "of others", others)
	l.tick = nil l.run(1) shot("card") print(l.clock, table.concat(l.texts(), "|"):sub(1, 200))
elseif what == "lock" then
	for _, mode in { "Hold", "Toggle", "Always" } do
		c:apply("lock", mode) c.menu.set.lock = mode
		click("go") fight() l.run(0.5)
		local input = c.input
		local r = { mode, "start free=" .. tostring(input.free) }
		l.down("ButtonL2") l.run(0.4) r[#r + 1] = "down free=" .. tostring(input.free)
		l.up("ButtonL2") l.run(0.5) r[#r + 1] = "up free=" .. tostring(input.free) .. " foe=" .. tostring(c.foe) .. " cam=" .. c.cam.mode
		local yaw = c.cam.yaw
		l.stick(2, 0.9, 0) l.run(0.4) l.stick(2, 0, 0) r[#r + 1] = ("yaw %+.2f"):format((c.cam.yaw or 0) - (yaw or 0))
		local a = c.rigs[c.you].pos
		l.stick(1, 0, 1) tap("ButtonL3") l.run(1.2)
		local speed = (c.rigs[c.you].pos - a).Magnitude
		r[#r + 1] = ("ran %.1f sprint=%s"):format(speed, tostring(input.padSprint)) l.stick(1, 0, 0) l.run(0.3)
		if mode == "Hold" then shot("free") end
		l.down("ButtonL2") l.run(0.4) r[#r + 1] = "again free=" .. tostring(input.free) l.up("ButtonL2")
		print(table.concat(r, "  "))
		tap("ButtonSelect") l.run(0.3) click("leave") assert(l.run(6, function() return c.state == "menu" end)) l.run(0.6)
	end
elseif what == "unplug" then
	click("go") fight() l.run(0.6)
	l.down("ButtonL2") l.run(0.3)
	l.stick(1, 0, 1)
	l.U.GamepadDisconnected:fire(l.T.Gamepad1) l.run(0.5)
	print("after unplug: device", c.input.device, "panel", c.panel.on, "move", c.input.stick1)
	shot("unplugged")
	l.U.GamepadConnected:fire(l.T.Gamepad1) tap("ButtonA") l.run(0.4)
	print("after replug: device", c.input.device, "panel", c.panel.on)
	if c.panel.on then tap("ButtonB") l.run(0.4) end
	print("panel", c.panel.on, "paused", match().paused)
	shot("back")
elseif what == "rematch" then
	c.menu.set.strength = 1
	for n = 1, 3 do
		if n == 1 then click("go") else click("first") end
		fight()
		local p = pilot(l, { parry = 0.7, pace = 0.5 })
		l.tick = function() p.step() end
		assert(l.run(150, function() return c.state == "menu" end), "fight " .. n .. " did not end")
		l.tick = nil l.run(1.2)
		if n == 1 then nav("strength") tap("DPadRight") print("strength on the card", c.menu.set.strength) end
		print("fight", n, l.clock, table.concat(l.texts(), "|"):sub(1, 60))
	end
elseif what == "slow" then
	-- a device that needs 25 seconds to build the fighters: nobody may touch its fighter before that
	local Animator = l.cache["ReplicatedStorage/Oathsteel/Client/Animator"]
	local quick = Animator.new
	function Animator.new(...) l.sleep(25) return quick(...) end
	click("go") l.run(20)
	local m = match()
	assert(m.phase == "intro" and m.time == 0 and c.entering and c.curtain.shut, "the fight went on without the player")
	shot("wait")
	assert(l.run(30, function() return c.phase == "fight" end), "the fight never started")
	assert(m.phase == "fight" and l.clock > 25 and not c.curtain.shut, "too early")
	local me = m.fighters[1]
	assert(me.hp == me.maxHp and m.time < 5, "somebody was hit during the wait")
	print("fight at", l.clock, "server ran", m.time)
	tap("ButtonSelect") l.run(0.3) click("leave") assert(l.run(12, function() return c.state == "menu" and not c.curtain.shut end)) l.run(1)
	-- a device that never answers: the server starts without it in the end
	local Config = l.req("ReplicatedStorage/Oathsteel/Shared/Config")
	Config.LoadAlone = 12
	function Animator.new(...) l.sleep(16) return quick(...) end
	c.modelId = nil
	click("go") l.run(15)
	m = match()
	assert(m.phase == "intro" and not m.loading and m.time > 1, "the server waits for ever")
	assert(l.run(30, function() return c.phase == "fight" end), "the late player never got in")
	print("late player in at", l.clock, "server ran", m.time)
elseif what == "dominion" then
	-- a whole battle of four against four: menu, march, zones, feats, falling, coming back, the end
	click("Dominion") l.run(0.2)
	nav("strength") shot("menu")
	local map = arg == "7" and "Moongarden" or "Frosthold"
	click("map" .. map)
	click("go") l.run(1.2) shot("curtain")
	assert(l.run(20, function() return c.state == "match" and c.phase == "intro" end), "no battle")
	l.run(1) shot("march")
	fight()
	assert(#c.roster == 8, "4v4 has " .. #c.roster)
	assert(match().map == map, "the wrong ground: " .. tostring(match().map))
	l.run(0.5) shot("start")
	local Vector2, Vector3 = l.roblox.Vector2, l.roblox.Vector3
	local Field = l.req("ReplicatedStorage/Oathsteel/Shared/Field")
	local field = Field.new(l.req("ReplicatedStorage/Oathsteel/Shared/Maps").ground(map, "Dominion"))
	local zones = l.req("ReplicatedStorage/Oathsteel/Shared/Maps").ById[map].field.zones
	local p = pilot(l, { parry = 0.6 })
	local gone = 0
	l.tick = function()
		if c.phase ~= "fight" or c.state ~= "match" then return end
		local me = c.pred.f
		if me.dead then
			gone += 1
			if gone == 200 then shot("fallen") end
			l.stick(1, 0, 0)
			return
		end
		if c.foe and (c.rigs[c.foe].pos - c.rigs[c.you].pos).Magnitude < 9 then return p.step() end
		-- to the nearest zone that is not ours yet, the way the server's bots go
		local goal, best = nil, math.huge
		for i, z in zones do
			local q = c.dom and c.dom.things[i]
			local d = math.sqrt((z.x - me.x) ^ 2 + (z.z - me.z) ^ 2)
			if not (q and q.owner == c.team and math.abs(q.cap) > 0.98) and d < best then goal, best = z, d end
		end
		if not goal then goal, best = zones[2], 0 end
		local x, z = goal.x, goal.z
		if best > goal.r * 0.5 then
			local wx, wz = field:way(me.x, me.z, goal.x, goal.z)
			if wx then x, z = wx, wz end
			local dir = Vector3.new(x - me.x, 0, z - me.z)
			if dir.Magnitude > 0.5 then
				local look = c.env.camera.CFrame
				local v = look:VectorToObjectSpace(dir.Unit)
				local flat = Vector2.new(v.X, -v.Z)
				flat = flat.Magnitude > 0.1 and flat.Unit or flat
				l.stick(1, flat.X, flat.Y)
				if not c.input.padSprint and math.floor(l.clock * 2) % 5 == 0 and not l.ran then l.down("ButtonL3") l.ran = true elseif l.ran then l.up("ButtonL3") l.ran = nil end
			end
		else l.stick(1, 0, 0) end
		for n = 1, 4 do
			if c.front:ready(n) and (l.clock - (l.fed or 0)) > 1.5 then
				l.fed = l.clock
				local code = ({ "DPadLeft", "DPadUp", "DPadRight", "DPadDown" })[n]
				l.down(code) l.later = { l.clock + 0.1, code }
			end
		end
		if l.later and l.clock > l.later[1] then l.up(l.later[2]) l.later = nil end
	end
	for i = 1, 4 do
		l.run(9) shot("war" .. i)
	end
	print("after", l.clock, "points", match().score and match().score[1], match().score and match().score[2], "field", c.dom.score[1], c.dom.score[2])
	-- a full thousand takes minutes; the rest of the way is shorter here
	l.req("ReplicatedStorage/Oathsteel/Shared/Config").Dominion.Goal = arg == "full" and 1000 or 260
	assert(l.run(900, function() return c.state == "menu" end), "the battle did not end")
	l.tick = nil l.run(1.5) shot("card")
	print(l.clock, table.concat(l.texts(), "|"):sub(1, 700))
elseif what == "queue" then
	click("people") l.run(0.2) click("go") l.run(1)
	print(table.concat(l.texts(), "|"):sub(1, 300)) shot("wait")
	tap("ButtonA") l.run(1) print("after cancel", c.state, table.concat(l.texts(), "|"):sub(1, 200))
end
print("ok", what, "sim", math.floor(l.clock), "real", math.floor(os.clock() - t0), "errors", #l.errors, l.errors[1] or "")
