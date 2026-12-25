-- OATHSTEEL: Elimination. Four pairs meet at four places at the same moment. Whoever falls stays down unless a
-- friend helps him up, the last team standing wins the round, and three rounds win the match.
local War = require(script.Parent.War)

local El = War.mode("Elimination")
local D = El.D

El.lay = War.strew
-- ground.pairs = { { x1, z1, x2, z2 }, ... }: where the two of a pair start
function El:place(w)
	local list = self.ground.pairs
	local p = list[(w.spot - 1) % #list + 1]
	local x, z, ox, oz = p[1], p[2], p[3], p[4]
	if w.team == 2 then x, z, ox, oz = ox, oz, x, z end
	self.sim:reset(w.id, x, z, math.atan2(x - ox, z - oz))
	w.casting, w.spree = nil, 0
end
-- everybody back to the own place; renown and open feats stay
function El:restart()
	self.time, self.winner = 0, nil
	table.clear(self.marks)
	for _, t in self.things do
		if t.kind == "boost" then t.gone, t.at = true, D.Boost.First end
	end
	for _, w in self.order do
		w.wait, w.ready = nil, { 0, 0, 0, 0 }
		self:place(w)
	end
	self:rule()
end
function El:respawn() return 255 end
function El:shut() return true end

function El:rule()
	self:ripen()
	for t = 1, 2 do self.score[t] = self:standing(t) end
end
function El:judge()
	local a, b = self.score[1], self.score[2]
	if a == 0 or b == 0 then
		self.winner = a > 0 and 1 or b > 0 and 2 or 0
	elseif self.time >= D.TimeLimit then
		-- more heroes on their feet, then more health
		local ha, hb = self:strength(1), self:strength(2)
		self.winner = a ~= b and (a > b and 1 or 2) or math.abs(ha - hb) < 0.01 and 0 or ha > hb and 1 or 2
	end
end

-- after the own enemy the next one: together it is quicker. A boost is worth a short way
function El:wants(team)
	local out = self:prey(team, 12)
	for _, j in self:gifts(10) do out[#out + 1] = j end
	return out
end

return El
