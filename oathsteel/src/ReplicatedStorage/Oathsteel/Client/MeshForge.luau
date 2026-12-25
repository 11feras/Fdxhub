-- OATHSTEEL: builds real meshes from code. Geometry is collected per bone and material, then baked
-- into one MeshPart. If the Mesh API is switched off for the experience, the same shapes come out
-- as rounded primitive parts instead, so the game always has complete characters.
local AssetService = game:GetService("AssetService")

local Forge = {}
Forge.__index = Forge
Forge.Segments = 12
Forge.MeshApi = true
local misses = 0 -- one failed piece falls back alone; repeated failures switch the API off

local sin, cos, abs, sign, rad, floor = math.sin, math.cos, math.abs, math.sign, math.rad, math.floor
local V3 = Vector3.new

function Forge.new()
	return setmetatable({ v = {}, t = {}, prims = {} }, Forge)
end

function Forge:vert(p)
	local v = self.v
	v[#v + 1] = p
	return #v
end

function Forge:tri(a, b, c)
	local t = self.t
	t[#t + 1] = a
	t[#t + 1] = b
	t[#t + 1] = c
end

function Forge:quad(a, b, c, d)
	self:tri(a, b, c)
	self:tri(a, c, d)
end

local function prim(self, cf, size, shape)
	self.prims[#self.prims + 1] = { cf = cf, size = size, shape = shape }
end

-- rings: { {y, rx, rz, offsetX, offsetZ, squareness}, ... } from bottom to top.
-- opts: n segments, from/to open arc in degrees (90 = back, 270 = front), thick shell for open
-- arcs, ripples + ripple pleats, flat hard edges, nocap
function Forge:loft(cf, rings, opts)
	opts = opts or {}
	local n = opts.n or Forge.Segments
	local open = opts.from ~= nil
	local a0, a1 = rad(opts.from or 0), rad(opts.to or 360)
	local cols = open and n + 1 or n
	local function point(r, j, inset)
		local a = a0 + (a1 - a0) * (j - 1) / n
		local ca, sa = cos(a), sin(a)
		local e = 2 / (r[6] or 2)
		local x, z = sign(ca) * abs(ca) ^ e, sign(sa) * abs(sa) ^ e
		local k = 1
		if opts.ripples then k = 1 + (opts.ripple or 0.05) * cos(a * opts.ripples) * (r[7] or 1) end
		return cf * V3((r[2] * k - inset) * x + (r[4] or 0), r[1], (r[3] * k - inset) * z + (r[5] or 0))
	end
	local lo, hi, mx, mz = math.huge, -math.huge, 0.02, 0.02
	for _, r in rings do
		lo, hi = math.min(lo, r[1]), math.max(hi, r[1])
		mx, mz = math.max(mx, r[2]), math.max(mz, r[3])
	end
	prim(self, cf * CFrame.new(rings[1][4] or 0, (lo + hi) / 2, rings[1][5] or 0), V3(mx * 2, math.max(hi - lo, 0.05), mz * 2), #rings > 3 and "ball" or "cyl")

	local function surface(inset, flip)
		local grid = {}
		for i, r in rings do
			grid[i] = {}
			for j = 1, cols do grid[i][j] = self:vert(point(r, j, inset)) end
		end
		for i = 1, #rings - 1 do
			for j = 1, n do
				local k = open and j + 1 or j % n + 1
				local a, b, c, d = grid[i][j], grid[i + 1][j], grid[i + 1][k], grid[i][k]
				if opts.flat then
					local v = self.v
					a, b, c, d = self:vert(v[a]), self:vert(v[b]), self:vert(v[c]), self:vert(v[d])
				end
				if flip then self:quad(a, d, c, b) else self:quad(a, b, c, d) end
			end
		end
		return grid
	end
	local outer = surface(0, false)
	if open then
		local inner = surface(opts.thick or 0.05, true)
		local m = #rings
		for i = 1, m - 1 do
			self:quad(outer[i][1], inner[i][1], inner[i + 1][1], outer[i + 1][1])
			self:quad(outer[i][cols], outer[i + 1][cols], inner[i + 1][cols], inner[i][cols])
		end
		for j = 1, n do
			self:quad(outer[1][j], outer[1][j + 1], inner[1][j + 1], inner[1][j])
			self:quad(outer[m][j], inner[m][j], inner[m][j + 1], outer[m][j + 1])
		end
	elseif not opts.nocap then
		for _, e in { { 1, true }, { #rings, false } } do
			local r = rings[e[1]]
			local c = self:vert(cf * V3(r[4] or 0, r[1], r[5] or 0))
			for j = 1, n do
				local a, b = self:vert(self.v[outer[e[1]][j]]), self:vert(self.v[outer[e[1]][j % n + 1]])
				if e[2] then self:tri(c, a, b) else self:tri(c, b, a) end
			end
		end
	end
	return self
end

-- A star-shaped outline in the XY plane. edge = 0 gives a sharp rim, like an axe bit.
function Forge:plate(cf, pts, thick, edge)
	edge = edge or 0
	local cx, cy = 0, 0
	local lox, hix, loy, hiy = math.huge, -math.huge, math.huge, -math.huge
	for _, p in pts do
		cx, cy = cx + p[1] / #pts, cy + p[2] / #pts
		lox, hix, loy, hiy = math.min(lox, p[1]), math.max(hix, p[1]), math.min(loy, p[2]), math.max(hiy, p[2])
	end
	prim(self, cf * CFrame.new((lox + hix) / 2, (loy + hiy) / 2, 0), V3(hix - lox, hiy - loy, thick), "wedge")
	local area = 0
	for i, p in pts do
		local q = pts[i % #pts + 1]
		area = area + p[1] * q[2] - q[1] * p[2]
	end
	local ccw = area > 0
	for _, s in { 1, -1 } do
		for i, p in pts do
			local q = pts[i % #pts + 1]
			local c = self:vert(cf * V3(cx, cy, s * thick / 2))
			local a = self:vert(cf * V3(p[1], p[2], s * edge / 2))
			local b = self:vert(cf * V3(q[1], q[2], s * edge / 2))
			if (s == 1) == ccw then self:tri(c, a, b) else self:tri(c, b, a) end
		end
	end
	if edge > 0 then
		for i, p in pts do
			local q = pts[i % #pts + 1]
			local a, b = self:vert(cf * V3(p[1], p[2], edge / 2)), self:vert(cf * V3(q[1], q[2], edge / 2))
			local c, d = self:vert(cf * V3(q[1], q[2], -edge / 2)), self:vert(cf * V3(p[1], p[2], -edge / 2))
			if ccw then self:quad(a, d, c, b) else self:quad(a, b, c, d) end
		end
	end
	return self
end

-- A round tube through points with a radius each: horns, ropes, rings, braids, shafts.
function Forge:tube(cf, pts, radii, opts)
	opts = opts or {}
	local n = opts.n or math.max(6, floor(Forge.Segments * 0.6))
	local closed = opts.closed
	local m = #pts
	local rows = {}
	local up
	for i = 1, m do
		local prev = pts[i - 1] or (closed and pts[m]) or pts[i]
		local nxt = pts[i + 1] or (closed and pts[1]) or pts[i]
		local d = (nxt - prev).Unit
		if not up then up = abs(d.Y) < 0.9 and Vector3.yAxis or Vector3.xAxis end
		local x = d:Cross(up).Unit
		up = x:Cross(d).Unit
		local r = type(radii) == "number" and radii or radii[i]
		rows[i] = {}
		for j = 1, n do
			local a = 2 * math.pi * j / n
			rows[i][j] = self:vert(cf * (pts[i] + x * cos(a) * r + up * sin(a) * r))
		end
		if i < m then
			local a, b = cf * pts[i], cf * pts[i + 1]
			local len = (b - a).Magnitude
			if len > 0.01 then prim(self, CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(math.pi / 2, 0, 0), V3(r * 2, len, r * 2), "cyl") end
		end
	end
	for i = 1, closed and m or m - 1 do
		local a, b = rows[i], rows[i % m + 1]
		for j = 1, n do
			local k = j % n + 1
			self:quad(a[j], a[k], b[k], b[j])
		end
	end
	if not closed then
		local c0, c1 = self:vert(cf * pts[1]), self:vert(cf * pts[m])
		for j = 1, n do
			local k = j % n + 1
			self:tri(c0, rows[1][k], rows[1][j])
			self:tri(c1, rows[m][j], rows[m][k])
		end
	end
	return self
end

function Forge:ring(cf, radius, r, n)
	local pts = {}
	n = n or math.max(10, Forge.Segments)
	for i = 1, n do
		local a = 2 * math.pi * i / n
		pts[i] = V3(cos(a) * radius, 0, sin(a) * radius)
	end
	return self:tube(cf, pts, r, { closed = true })
end

function Forge:ball(cf, size, opts)
	local rings, k = {}, opts and opts.k or 6
	for i = 0, k do
		local a = -math.pi / 2 + math.pi * i / k
		rings[i + 1] = { sin(a) * size.Y / 2, math.max(0.002, cos(a) * size.X / 2), math.max(0.002, cos(a) * size.Z / 2) }
	end
	return self:loft(cf, rings, { n = opts and opts.n, nocap = true })
end

-- Bevelled block, never a plain brick.
function Forge:block(cf, size, bevel)
	local b = bevel or math.min(size.X, size.Y, size.Z) * 0.22
	local x, y, z = size.X / 2, size.Y / 2, size.Z / 2
	return self:loft(cf, { { -y, x - b, z - b, 0, 0, 12 }, { -y + b, x, z, 0, 0, 12 }, { y - b, x, z, 0, 0, 12 }, { y, x - b, z - b, 0, 0, 12 } }, { n = 12, flat = true })
end

local function style(p, look)
	p.Material = look.material
	p.Color = look.color
	p.Reflectance = look.reflect or 0
	p.Transparency = look.transparency or 0
	p.Anchored = false
	p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, true
	p.CastShadow = look.shadow ~= false
end

-- A device holds only a few editable meshes at once: three are worked on together, and each becomes fixed
-- content as soon as it is finished. Where that is not possible the editable one stays behind the part.
local going = 0
local function part(em)
	local content = Content.fromObject(em)
	local ok, made = pcall(function()
		local result, c = AssetService:CreateDataModelContentAsync(content)
		return result == Enum.CreateContentResult.Success and c
	end)
	local p = AssetService:CreateMeshPartAsync(ok and made or content, { CollisionFidelity = Enum.CollisionFidelity.Box })
	if ok and made then em:Destroy() end
	return p
end

-- Returns { {part, offset CFrame}, ... }
function Forge:bake(look)
	if #self.t == 0 then return {} end
	if Forge.MeshApi then
		local lo, hi = self.v[1], self.v[1]
		for _, p in self.v do lo, hi = lo:Min(p), hi:Max(p) end
		local mid = (lo + hi) / 2
		while going > 2 do task.wait() end
		going += 1
		local ok, part = pcall(function()
			local em = AssetService:CreateEditableMesh()
			local ids = table.create(#self.v)
			for i, p in self.v do ids[i] = em:AddVertex(p - mid) end
			local t = self.t
			for i = 1, #t, 3 do
				local a, b, c = t[i], t[i + 1], t[i + 2]
				local pa, pb, pc = self.v[a], self.v[b], self.v[c]
				if (pb - pa):Cross(pc - pa).Magnitude > 1e-7 then em:AddTriangle(ids[a], ids[b], ids[c]) end
			end
			if Forge.TestDelay then task.wait(Forge.TestDelay) end
			return part(em)
		end)
		going -= 1
		if ok and part then
			misses = 0
			style(part, look)
			part.DoubleSided = look.double or false
			return { { part, CFrame.new(mid) } }
		end
		misses = misses + 1
		if misses >= 4 and Forge.MeshApi then
			Forge.MeshApi = false
			warn("[Oathsteel] Mesh API unavailable, using simple armour. Turn on 'Enable Mesh / Image APIs' in the experience settings. " .. tostring(part))
		end
	end
	local out = {}
	for _, p in self.prims do
		local part = Instance.new("Part")
		part.Size = p.size:Max(V3(0.05, 0.05, 0.05))
		part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		local off = p.cf
		if p.shape == "wedge" then
			part.Shape = Enum.PartType.Block
		elseif p.shape == "cyl" then
			part.Shape = Enum.PartType.Cylinder
			part.Size = V3(part.Size.Y, part.Size.X, part.Size.Z)
			off = off * CFrame.Angles(0, 0, math.pi / 2)
		else
			local m = Instance.new("SpecialMesh")
			m.MeshType = Enum.MeshType.Sphere
			m.Parent = part
		end
		style(part, look)
		out[#out + 1] = { part, off }
	end
	return out
end

return Forge
