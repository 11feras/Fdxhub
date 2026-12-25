-- the places that only some modes use: free ground, and no shrine in anybody's way
local RS = game:GetService("ReplicatedStorage")
local Shared = RS.Oathsteel.Shared
local Maps, Field = require(Shared.Maps), require(Shared.Field)
return function()
	local pass, fail = 0, {}
	local function test(name, ok, why) if ok then pass = pass + 1 else fail[#fail + 1] = name .. " " .. (why or "") end end
	for _, m in Maps.List do
		if m.field then
			local g, h = m.field, Maps.ground(m.id, "Tribute")
			local f, k = Field.new(g), Field.new(h)
			local function free(name, x, z, room)
				local gap, deep = f:beside(x, z, room)
				test(m.id .. " " .. name, not gap and not deep and not f:void(x, z), ("%.1f from a wall at %d %d"):format(gap or 0, x, z))
				local _, _, way = f:way(0, 0, x, z)
				test(m.id .. " " .. name .. " can be reached", way < 400, tostring(way))
			end
			for i, p in g.pairs do free("pair " .. i .. "a", p[1], p[2], 4) free("pair " .. i .. "b", p[3], p[4], 4)
				test(m.id .. " pair " .. i .. " sees its enemy", f:clear(p[1], p[2], p[3], p[4]))
			end
			for i, b in g.boosts do free(b.id .. " " .. i, b.x, b.z, 3) end
			for i, s in g.shrines do
				local gap = f:beside(s.x, s.z, 1.4)
				test(m.id .. " shrine " .. i .. " stands free", not gap)
			end
			-- the ways between all points stay about as short with the shrines
			local worst = 0
			for i, a in g.nodes do
				for j = i + 1, #g.nodes do
					local b = g.nodes[j]
					local _, _, d0 = f:way(a[1], a[2], b[1], b[2])
					local _, _, d1 = k:way(a[1], a[2], b[1], b[2])
					worst = math.max(worst, d1 - d0)
				end
			end
			test(m.id .. " shrines leave the ways open", worst < 7, tostring(worst))
			test(m.id .. " offerings", #g.zones == 3)
		end
	end
	return { pass = pass, fail = fail }
end
