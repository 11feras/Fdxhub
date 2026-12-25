-- OATHSTEEL: the ground a fight stands on, as plain numbers: where the walls and the drops are, how
-- high the floor is, and which way leads around a corner. The server, the prediction, the bots and the
-- camera all ask the same object, so nobody ever disagrees about a wall.
local Field = {}
Field.__index = Field

local sin, cos, atan2, sqrt, min, max, abs, floor, huge = math.sin, math.cos, math.atan2, math.sqrt, math.min, math.max, math.abs, math.floor, math.huge
local CELL = 16
local EDGE = 0.8 -- how close to a drop a body may walk
local OVER = 0.4 -- how far past the edge a thrown body starts to fall
local EYE = 5 -- lower things stop feet, but neither blades nor eyes
Field.Eye = EYE

-- Either data.radius (with data.ledges, gaps in the rim as angles of x,z) for a round arena, or
-- data.hx and data.hz for a walled one. data.solids = { x, z, r } round, or { x, z, hx, hz, a } a box
-- turned by a (as CFrame.Angles(0, a, 0)); h is its height, pit = true makes it a drop.
-- door: a name, and Field:unbar(name) opens it for good; ride: a name, and Field:shift(name, x, z) moves it.
-- data.rises = { x, z, r0, r1, h } a mound, or { x, z, hx, hz, a, h } an arched bridge along its z.
-- data.nodes = { {x, z}, ... } points the bots walk between.
local function enlist(self, o)
	for cx = floor((o.x - o.ex - 7) / CELL), floor((o.x + o.ex + 7) / CELL) do
		for cz = floor((o.z - o.ez - 7) / CELL), floor((o.z + o.ez + 7) / CELL) do
			local k = cx * 4096 + cz
			self.cells[k] = self.cells[k] or {}
			table.insert(self.cells[k], o)
		end
	end
end
local function strike(self, o)
	for _, list in self.cells do
		local i = table.find(list, o)
		if i then table.remove(list, i) end
	end
end
function Field.new(data)
	data = data or {}
	local self = setmetatable({
		radius = data.radius, ledges = data.ledges or {}, hx = data.hx, hz = data.hz,
		solids = {}, rises = data.rises or {}, nodes = data.nodes or {}, cells = {}, data = data,
	}, Field)
	for i, s in data.solids or {} do
		local a = s.a or 0
		local o = { x = s.x, z = s.z, r = s.r, hx = s.hx, hz = s.hz, h = s.h or 12, pit = s.pit, c = cos(a), s = sin(a), i = i, door = s.door, ride = s.ride }
		if s.r then o.ex, o.ez = s.r, s.r
		else o.ex, o.ez = abs(o.c) * s.hx + abs(o.s) * s.hz, abs(o.s) * s.hx + abs(o.c) * s.hz end
		self.solids[i] = o
		enlist(self, o)
	end
	return self
end
-- opens a door; true when it was still shut
function Field:unbar(door)
	local was = false
	for i = #self.solids, 1, -1 do
		local o = self.solids[i]
		if o.door == door then
			strike(self, o)
			table.remove(self.solids, i)
			was = true
		end
	end
	if was then self.D, self.N = nil, nil end -- there are new ways now
	return was
end
function Field:shift(ride, x, z)
	for _, o in self.solids do
		if o.ride == ride and (o.x ~= x or o.z ~= z) then
			local far = floor(o.x / 4) ~= floor(x / 4) or floor(o.z / 4) ~= floor(z / 4)
			o.x, o.z = x, z
			if far then
				strike(self, o)
				enlist(self, o)
			end
		end
	end
end

-- how deep a body of radius R stands in a solid, and the way out of it; nil when it does not touch
local function touch(s, x, z, R)
	local dx, dz = x - s.x, z - s.z
	if s.r then
		local d = sqrt(dx * dx + dz * dz)
		local gap = s.r + R - d
		if gap <= 0 then return nil end
		if d < 0.001 then return gap, 1, 0 end
		return gap, dx / d, dz / d
	end
	local lx, lz = dx * s.c - dz * s.s, dx * s.s + dz * s.c
	local ox, oz = abs(lx) - s.hx, abs(lz) - s.hz
	if ox >= R or oz >= R then return nil end
	local wx, wz = lx < 0 and -1 or 1, lz < 0 and -1 or 1
	local gap, nx, nz
	if ox > 0 and oz > 0 then -- around a corner
		local d = sqrt(ox * ox + oz * oz)
		if d >= R then return nil end
		gap, nx, nz = R - d, ox / d * wx, oz / d * wz
	elseif ox > oz then gap, nx, nz = R - ox, wx, 0
	else gap, nx, nz = R - oz, 0, wz end
	return gap, nx * s.c + nz * s.s, nz * s.c - nx * s.s
end

-- the part of the way after which a line runs into a solid grown by R; nil when it passes
local function enter(s, x, z, dx, dz, R)
	local px, pz = x - s.x, z - s.z
	if s.r then
		local r = s.r + R
		local a, b, c = dx * dx + dz * dz, px * dx + pz * dz, px * px + pz * pz - r * r
		if c <= 0 then return 0 end
		if b >= 0 or a < 1e-9 then return nil end
		local q = b * b - a * c
		if q < 0 then return nil end
		local t = (-b - sqrt(q)) / a
		return t <= 1 and t or nil
	end
	local t0, t1 = 0, 1
	local l, v, h = px * s.c - pz * s.s, dx * s.c - dz * s.s, s.hx + R
	for axis = 1, 2 do
		if axis == 2 then l, v, h = px * s.s + pz * s.c, dx * s.s + dz * s.c, s.hz + R end
		if abs(v) < 1e-9 then
			if abs(l) >= h then return nil end
		else
			local a, b = (-h - l) / v, (h - l) / v
			if a > b then a, b = b, a end
			t0, t1 = max(t0, a), min(t1, b)
			if t0 >= t1 then return nil end
		end
	end
	return t0
end

---------------------------------------------------------------- standing
-- true where the rim of a round arena is broken
function Field:open(x, z)
	local a = atan2(z, x)
	for _, g in self.ledges do
		if g[1] <= g[2] then
			if a >= g[1] and a <= g[2] then return true end
		elseif a >= g[1] or a <= g[2] then
			return true
		end
	end
	return false
end

-- keeps a body of radius R inside. flying: somebody threw it, so an open edge does not stop it.
-- Returns its place and what it ran into: "wall", "fall" or nil
function Field:hold(x, z, R, flying)
	local radius = self.radius
	if radius then
		local r = sqrt(x * x + z * z)
		if r <= radius then return x, z, nil end
		if flying and self:open(x, z) then return x, z, "fall" end
		return x / r * radius, z / r * radius, "wall"
	end
	local hit
	for _ = 1, 3 do
		local list, moved = self.cells[floor(x / CELL) * 4096 + floor(z / CELL)], false
		if list then
			for _, s in list do
				if s.pit and flying then
					if touch(s, x, z, -OVER) then return x, z, "fall" end
				else
					local gap, nx, nz = touch(s, x, z, s.pit and EDGE or R)
					if gap then
						x, z, moved = x + nx * gap, z + nz * gap, true
						if not s.pit then hit = "wall" end
					end
				end
			end
		end
		if not moved then break end
	end
	local lx, lz = (self.hx or huge) - R, (self.hz or huge) - R
	if abs(x) > lx then x, hit = x < 0 and -lx or lx, "wall" end
	if abs(z) > lz then z, hit = z < 0 and -lz or lz, "wall" end
	return x, z, hit
end

-- a push away from everything solid or deep within `reach`; zero in the open
function Field:lean(x, z, reach)
	local px, pz = 0, 0
	if self.radius then
		local r = sqrt(x * x + z * z)
		if r > self.radius - reach then px, pz = -x / r, -z / r end
		return px, pz
	end
	for _, s in self.cells[floor(x / CELL) * 4096 + floor(z / CELL)] or {} do
		local gap, nx, nz = touch(s, x, z, reach)
		if gap then
			local w = min(1, gap / reach) * (s.pit and 1.6 or 0.7)
			px, pz = px + nx * w, pz + nz * w
		end
	end
	if self.hx then
		px += max(0, abs(x) - (self.hx - reach)) / reach * (x < 0 and 1 or -1)
		pz += max(0, abs(z) - (self.hz - reach)) / reach * (z < 0 and 1 or -1)
	end
	return px, pz
end

-- the way to the nearest drop that somebody thrown this far would fall into, or nil
function Field:drop(x, z, far)
	if self.radius then
		local r = sqrt(x * x + z * z)
		if self.radius - r < far and r > 1 and self:open(x, z) then return x / r, z / r end
		return nil
	end
	local best, bx, bz = far, nil, nil
	for _, s in self.solids do
		if s.pit and abs(x - s.x) < s.ex + far and abs(z - s.z) < s.ez + far then
			local gap, nx, nz = touch(s, x, z, far)
			if gap and far - gap < best and self:walk(x, z, x - nx * (far - gap), z - nz * (far - gap), 0.5) then best, bx, bz = far - gap, -nx, -nz end
		end
	end
	return bx, bz
end

---------------------------------------------------------------- looking
-- how much of the way from one point to another is free of things higher than y (1 = all of it)
function Field:ray(x1, z1, x2, z2, y, R)
	local dx, dz, best = x2 - x1, z2 - z1, 1
	local ax, bx, az, bz = min(x1, x2), max(x1, x2), min(z1, z2), max(z1, z2)
	R = R or 0
	for _, s in self.solids do
		if s.h > y and not s.pit and s.x + s.ex + R > ax and s.x - s.ex - R < bx and s.z + s.ez + R > az and s.z - s.ez - R < bz then
			local t = enter(s, x1, z1, dx, dz, R)
			if t and t < best then best = t end
		end
	end
	return best
end
-- nothing between two fighters that would stop a blade
function Field:clear(x1, z1, x2, z2)
	return #self.solids == 0 or self:ray(x1, z1, x2, z2, EYE) >= 1
end
-- could somebody with radius R walk there in a straight line?
function Field:walk(x1, z1, x2, z2, R)
	local dx, dz = x2 - x1, z2 - z1
	local ax, bx, az, bz = min(x1, x2), max(x1, x2), min(z1, z2), max(z1, z2)
	for _, s in self.solids do
		if s.ride and self.planning then continue end
		if s.x + s.ex + R > ax and s.x - s.ex - R < bx and s.z + s.ez + R > az and s.z - s.ez - R < bz and enter(s, x1, z1, dx, dz, R) then return false end
	end
	return true
end

---------------------------------------------------------------- height
function Field:height(x, z)
	local best = 0
	for _, r in self.rises do
		local dx, dz, h = x - r.x, z - r.z, 0
		if r.r0 then
			local d = sqrt(dx * dx + dz * dz)
			h = d <= r.r0 and r.h or d < r.r1 and r.h * (r.r1 - d) / (r.r1 - r.r0) or 0
		else
			local c, s = cos(r.a or 0), sin(r.a or 0)
			local lx, lz = dx * c - dz * s, dx * s + dz * c
			if abs(lx) <= r.hx + 1 and abs(lz) < r.hz then h = r.h * (1 - (lz / r.hz) ^ 2) end
		end
		if h > best then best = h end
	end
	return best
end

-- is a point at height y inside something solid?
function Field:inside(x, z, y)
	local radius = self.radius
	if radius then return y < 6 and x * x + z * z > (radius + 1) ^ 2 and not self:open(x, z) end
	for _, s in self.cells[floor(x / CELL) * 4096 + floor(z / CELL)] or {} do
		if not s.pit and s.h > y and touch(s, x, z, 0) then return true end
	end
	return y < 9 and (abs(x) > (self.hx or huge) or abs(z) > (self.hz or huge)) and not self:void(x, z)
end
-- is there nothing under this place?
function Field:void(x, z)
	local radius = self.radius
	if radius then return x * x + z * z > (radius + 2) ^ 2 end
	for _, s in self.cells[floor(x / CELL) * 4096 + floor(z / CELL)] or {} do
		if s.pit and touch(s, x, z, 0) then return true end
	end
	return false
end

-- how far the nearest wall is, if it is within reach (less than 0 inside it), and whether a drop is as near
function Field:beside(x, z, reach)
	local d, deep = nil, false
	for _, s in self.solids do
		if abs(x - s.x) < s.ex + reach and abs(z - s.z) < s.ez + reach then
			local gap = touch(s, x, z, reach)
			if gap and s.pit then deep = true
			elseif gap then d = min(d or huge, reach - gap) end
		end
	end
	return d, deep
end

---------------------------------------------------------------- finding the way
local BODY = 2.1 -- a little more than a body, so nobody scrapes along a corner
-- shortest ways between all points, worked out once, on the first question
local function survey(self)
	local n, nodes = #self.nodes, self.nodes
	local D, N = {}, {}
	self.planning = true -- what moves is not a wall
	for i = 1, n do
		D[i], N[i] = table.create(n, huge), table.create(n, 0)
		D[i][i] = 0
	end
	for i = 1, n do
		for j = i + 1, n do
			local a, b = nodes[i], nodes[j]
			if self:walk(a[1], a[2], b[1], b[2], BODY) then
				local d = sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
				D[i][j], D[j][i], N[i][j], N[j][i] = d, d, j, i
			end
		end
	end
	for k = 1, n do
		for i = 1, n do
			local ik = D[i][k]
			if ik < huge then
				for j = 1, n do
					if ik + D[k][j] < D[i][j] then D[i][j], N[i][j] = ik + D[k][j], N[i][k] end
				end
			end
		end
	end
	self.D, self.N, self.planning = D, N, nil
end
-- the points that can be walked to from here, with their distance
function Field:near(x, z)
	local out = {}
	for i, p in self.nodes do
		if self:walk(x, z, p[1], p[2], BODY) then out[i] = sqrt((x - p[1]) ^ 2 + (z - p[2]) ^ 2) end
	end
	if next(out) == nil then
		-- standing right at a wall: take the nearest points anyway
		for i, p in self.nodes do
			if self:walk(x, z, p[1], p[2], 0.6) then out[i] = sqrt((x - p[1]) ^ 2 + (z - p[2]) ^ 2) + 6 end
		end
	end
	return out
end
-- where to walk next on the way to x2,z2, and how far the whole way is; goal: a kept Field:near(x2, z2)
function Field:way(x1, z1, x2, z2, goal)
	if #self.solids == 0 or self:walk(x1, z1, x2, z2, BODY - 0.3) then return x2, z2, sqrt((x1 - x2) ^ 2 + (z1 - z2) ^ 2) end
	if #self.nodes == 0 then return x2, z2, huge end
	if not self.D then survey(self) end
	goal = goal or self:near(x2, z2)
	local from = self:near(x1, z1)
	local best, bi, bj = huge, nil, nil
	for i, a in from do
		for j, b in goal do
			local d = a + self.D[i][j] + b
			if d < best then best, bi, bj = d, i, j end
		end
	end
	if not bi then return x2, z2, huge end
	-- cut the corner: the furthest point of the way that can already be walked to
	while bi ~= bj do
		local nxt = self.N[bi][bj]
		if nxt == 0 or not from[nxt] then break end
		bi = nxt
	end
	return self.nodes[bi][1], self.nodes[bi][2], best
end

return Field
