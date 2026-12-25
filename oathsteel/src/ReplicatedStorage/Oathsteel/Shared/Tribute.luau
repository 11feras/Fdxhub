-- OATHSTEEL: Tribute. Three offerings lie in the field, and each team has three shrines. An offering in a shrine
-- helps the whole team; all three in your own shrines start the count, and when it runs out you have won.
-- Whoever carries one is slow, seen by everybody, and loses it to the first blow.
local War = require(script.Parent.War)
local min, max = math.min, math.max

local Tr = War.mode("Tribute")
local D = Tr.D

-- things 1 to 3: the offerings; hands: who carries it (num is 0 while nobody does), owner: the team in whose shrine it
-- lies. After them the shrines: owner is their team, boosted: there is something in it
function Tr.lay(ground)
	local out = {}
	for i, o in ground.zones do
		out[i] = { kind = "offering", id = o.id, x = o.x, z = o.z, r = 3, owner = 0, cap = 0, num = 0, moves = true, gone = true, home = o }
	end
	for team = 1, 2 do
		local side = team == 1 and 1 or -1
		for _, s in ground.shrines do
			-- dx, dz: the place in front of it
			out[#out + 1] = { kind = "shrine", id = s.id, x = s.x * side, z = s.z * side, dx = s.x * side, dz = (s.z - 4) * side, r = 4, owner = team, cap = 0, boosted = false }
		end
	end
	return out
end
function Tr:setup()
	self.first = #self.ground.zones + 1
	self.count = nil -- { team, left }
end

function Tr:own(team)
	local n = 0
	for i = 1, self.first - 1 do if self.things[i].owner == team then n = n + 1 end end
	return n
end
function Tr:has(team, id)
	for i = self.first, #self.things do
		local s = self.things[i]
		if s.owner == team and s.id == id then return s.boosted end
	end
	return false
end
function Tr:respawn(w) return D.Respawn + D.PerOffering * self:own(w.team) end

-- the offering in the hands of this hero
function Tr:held(w)
	for i = 1, self.first - 1 do
		if self.things[i].hands == w then return self.things[i], i end
	end
	return nil
end
function Tr:drop(w)
	local t, i = self:held(w)
	if not t then return end
	t.hands, t.num, t.back = nil, 0, self.time + D.Lost
	-- never out of reach: over a drop it lies at the last edge
	t.x, t.z = self.sim.field:hold(w.f.x, w.f.z, 1.6)
	w.f.load, self.turn = nil, self.turn + 1
	self:say("dropped", { id = w.id, n = i })
end
-- what makes a carrier lose it: any blow that lands, a hand that takes hold, and every blow of his own
local LOSES = { hit = true, death = true, held = true, start = true, grab = true, wall = true, roll = true, struck = true }
function Tr:hear(e)
	local w = LOSES[e.e] and self.who[e.id]
	if w and w.f.load then self:drop(w) end
end

function Tr:took(w, t, n)
	if t.kind == "offering" then
		if t.gone or t.num ~= 0 or w.f.load then return end
		local from = t.owner
		if t.shrine then
			t.shrine.boosted, t.shrine = false, nil
			self:say("robbed", { id = w.id, n = n, team = from })
		else
			self:say("lifted", { id = w.id, n = n })
		end
		t.owner, t.hands, t.num, t.back = 0, w, 1, nil
		w.f.load = true
	elseif t.kind == "shrine" and not t.boosted then
		local o, i = self:held(w)
		if not o then return end
		o.hands, o.num, o.owner, o.shrine, o.x, o.z = nil, 0, w.team, t, t.x, t.z
		t.boosted, w.f.load = true, nil
		w.caps = w.caps + 1
		self:earn(w, D.Home)
		self:say("offered", { id = w.id, n = i, team = w.team, kind = t.id })
	end
end

function Tr:rule(dt)
	for i = 1, self.first - 1 do
		local t = self.things[i]
		if t.gone and self.time >= D.First then
			t.gone = false
			if i == 1 then self:say("offerings") end
		end
		if t.hands then t.x, t.z = t.hands.f.x, t.hands.f.z
		elseif t.back and self.time >= t.back then
			t.back, t.x, t.z = nil, t.home.x, t.home.z
			self:say("returned", { n = i })
		end
	end
	for team = 1, 2 do
		local wrath, wall = self:has(team, "Edge"), self:has(team, "Wall")
		for _, w in self.order do
			local f = w.f
			if w.team == team and not f.dead then
				if wrath then f.boldT = max(f.boldT, 0.2) end
				if wall and f.wrathT <= 0 then
					if f.hurtT > D.WallAfter and f.shield < D.Wall then f.shield = min(D.Wall, f.shield + D.WallRate * dt) end
					f.shieldT = max(f.shieldT, 1)
				end
			end
		end
	end
	-- the count
	local full = self:own(1) == 3 and 1 or self:own(2) == 3 and 2 or nil
	if full and not self.count then
		local u = min(1, self.time / D.TimeLimit)
		self.count = { team = full, left = max(D.CountShort, D.CountLong - (D.CountLong - D.CountShort) * u * 1.4) }
		self:say("count", { team = full, left = self.count.left })
	elseif self.count and self.count.team ~= full then
		self:say("stopped", { team = self.count.team })
		self.count = nil
	elseif self.count then
		self.count.left = self.count.left - dt
	end
	for t = 1, 2 do self.score[t] = self:own(t) end
	self.extra[1] = self.count and math.ceil(max(0, self.count.left)) or 0
end
function Tr:judge()
	if self.count and self.count.left <= 0 then self.winner = self.count.team
	elseif self.time >= D.TimeLimit then self.winner = self:ahead() end
end

-- whom the enemy sees through every wall
function Tr:seen(w)
	return w.f.load == true or self:has(3 - w.team, "Sight")
end

function Tr:wants(team)
	local out, theirs = {}, 3 - team
	local mine, his = self:own(team), self:own(theirs)
	for i = 1, self.first - 1 do
		local t = self.things[i]
		if t.hands and t.hands.team == team then
			-- home with it, to the nearest shrine that is free
			local best, bd = nil, math.huge
			for k = self.first, #self.things do
				local s = self.things[k]
				if s.owner == team and not s.boosted then
					local d = (s.x - t.x) ^ 2 + (s.z - t.z) ^ 2
					if d < bd then best, bd = k, d end
				end
			end
			local s = self.things[best or self.first]
			out[#out + 1] = { id = "home" .. s.id, x = s.dx, z = s.dz, r = 4, v = 99, act = "take", n = best, only = t.hands.id }
			out[#out + 1] = { id = "guard" .. i, x = t.x, z = t.z, r = 9, v = 9, act = "hold", moves = true }
		elseif t.hands then
			out[#out + 1] = { id = "thief" .. i, x = t.x, z = t.z, r = 5, v = 17, act = "hunt", on = t.hands.id, moves = true }
		elseif t.owner == theirs then
			-- two go together: one robs, the other keeps him free
			out[#out + 1] = { id = "rob" .. t.shrine.id, x = t.shrine.dx, z = t.shrine.dz, r = 3, v = his == 3 and 26 or 12 + 3 * (his - mine), act = "take", n = i, crowd = -1 }
		elseif t.owner == team then
			local foe = false
			for _, w in self.order do
				if w.team == theirs and not w.f.dead and War.near(w.f.x, w.f.z, t.x, t.z, 30) then foe = true end
			end
			out[#out + 1] = { id = "watch" .. t.shrine.id, x = t.shrine.dx, z = t.shrine.dz, r = 8, v = (foe and 13 or 3) + (mine == 3 and 6 or 0), act = "hold" }
		else
			-- before they appear everybody walks there
			out[#out + 1] = { id = "lift" .. i, x = t.x, z = t.z, r = 3, v = 16, act = t.gone and "hold" or "take", n = i }
		end
	end
	return out
end

return Tr
