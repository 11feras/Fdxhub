--!native
--!optimize 2
-- OATHSTEEL: unpacks the model files made by art/pack.py. Pictures are waves in 8 x 8 blocks (the way JPEG
-- stores them), meshes are small steps from corner to corner. Pure maths, no services.
-- `rest` is called often during long work, so the caller can give the frame back.
local readu8, readi8, readu32 = buffer.readu8, buffer.readi8, buffer.readu32
local writeu32 = buffer.writeu32
local floor, sqrt, max, min, clamp = math.floor, math.sqrt, math.max, math.min, math.clamp

local Codec = {}

local AAN = { 1, 1.387039845, 1.306562965, 1.175875602, 1, 0.785694958, 0.541196100, 0.275899379 }
-- place in the block (1..64, row by row) of the n-th wave
local ZIG = table.create(64, 0)
do
	local n = 0
	for d = 0, 14 do
		for k = 0, d do
			local r = if d % 2 == 1 then k else d - k
			local c = d - r
			if r < 8 and c < 8 then
				n += 1
				ZIG[n] = r * 8 + c + 1
			end
		end
	end
end

local ZIG4 = table.create(16, 0)

-- head of a file: returns the JSON text and where the blocks start
function Codec.open(b: buffer): (string, number)
	assert(buffer.len(b) > 8 and buffer.readstring(b, 0, 4) == "OSA2", "not a model file")
	local n = readu32(b, 4)
	return buffer.readstring(b, 8, n), 8 + n
end

local SQ2, C2, C26, C62 = 1.414213562, 1.847759065, 1.082392200, 2.613125930

-- the same picture at half the width and height, from the coarse waves alone (for small screens)
local function small(src: buffer, at: number, w: number, h: number, out: buffer, rest: (() -> ())?)
	local blocks = w * h // 64
	local wide = w // 8
	local row = w // 2
	local which, q, n = {}, {}, 0
	for k = 1, 64 do
		local i = ZIG[k] - 1
		if i // 8 < 4 and i % 8 < 4 then
			n += 1
			which[n], q[n] = k - 1, readu8(src, at + k - 1) / 2
			ZIG4[n] = (i // 8) * 4 + i % 8 + 1
		end
	end
	local last, waves = at + 64, at + 64 + blocks
	local s = table.create(16, 0)
	local dc = 0
	for b = 0, blocks - 1 do
		if b % 512 == 0 and rest then rest() end
		dc = (dc + readi8(src, waves + b) + 128) % 256 - 128
		local top = readu8(src, last + b)
		local o = (b // wide) * 4 * row + (b % wide) * 4
		if top == 0 then
			local v = clamp(floor(dc * q[1] / 4 + 128.5), 0, 255) * 16843009
			writeu32(out, o, v)
			writeu32(out, o + row, v)
			writeu32(out, o + row * 2, v)
			writeu32(out, o + row * 3, v)
			continue
		end
		s[1] = dc * q[1]
		for j = 2, n do
			local k = which[j]
			s[ZIG4[j]] = if k <= top then readi8(src, waves + k * blocks + b) * q[j] else 0
		end
		for i = 1, 4 do
			local x0, x1, x2, x3 = s[i], s[i + 4], s[i + 8], s[i + 12]
			local e0, e1 = (x0 + x2) * 0.5, (x0 - x2) * 0.5
			local o0, o1 = x1 * 0.653281482 + x3 * 0.270598050, x1 * 0.270598050 - x3 * 0.653281482
			s[i], s[i + 4], s[i + 8], s[i + 12] = e0 + o0, e1 + o1, e1 - o1, e0 - o0
		end
		for i = 1, 13, 4 do
			local x0, x1, x2, x3 = s[i], s[i + 1], s[i + 2], s[i + 3]
			local e0, e1 = (x0 + x2) * 0.5 + 128.5, (x0 - x2) * 0.5 + 128.5
			local o0, o1 = x1 * 0.653281482 + x3 * 0.270598050, x1 * 0.270598050 - x3 * 0.653281482
			writeu32(out, o, clamp(floor(e0 + o0), 0, 255) + clamp(floor(e1 + o1), 0, 255) * 256 + clamp(floor(e1 - o1), 0, 255) * 65536 + clamp(floor(e0 - o0), 0, 255) * 16777216)
			o += row
		end
	end
end

-- one plane of samples: src at `at`, w x h, into out (one byte each)
local function plane(src: buffer, at: number, w: number, h: number, out: buffer, rest: (() -> ())?)
	local blocks = w * h // 64
	local wide = w // 8
	local q = table.create(64, 0)
	for k = 1, 64 do
		local i = ZIG[k] - 1
		q[k] = readu8(src, at + k - 1) * AAN[i // 8 + 1] * AAN[i % 8 + 1] / 8
	end
	local last, waves = at + 64, at + 64 + blocks
	local s = table.create(64, 0)
	local dc = 0
	for b = 0, blocks - 1 do
		if b % 256 == 0 and rest then rest() end
		dc = (dc + readi8(src, waves + b) + 128) % 256 - 128
		local n = readu8(src, last + b)
		local o = (b // wide) * 8 * w + (b % wide) * 8
		if n == 0 then
			local v = clamp(floor(dc * q[1] + 128.5), 0, 255)
			v = v * 16843009
			for y = 0, 7 do
				writeu32(out, o, v)
				writeu32(out, o + 4, v)
				o += w
			end
			continue
		end
		s[1] = dc * q[1]
		for k = 1, n do
			local c = readi8(src, waves + k * blocks + b)
			if c ~= 0 then s[ZIG[k + 1]] = c * q[k + 1] end
		end
		-- down the columns
		for i = 1, 8 do
			local a1, a2, a3 = s[i + 8], s[i + 16], s[i + 24]
			local a4, a5, a6, a7 = s[i + 32], s[i + 40], s[i + 48], s[i + 56]
			local a0 = s[i]
			if a1 == 0 and a2 == 0 and a3 == 0 and a4 == 0 and a5 == 0 and a6 == 0 and a7 == 0 then
				if a0 ~= 0 then
					s[i + 8], s[i + 16], s[i + 24], s[i + 32], s[i + 40], s[i + 48], s[i + 56] = a0, a0, a0, a0, a0, a0, a0
				end
				continue
			end
			local t10, t11, t13 = a0 + a4, a0 - a4, a2 + a6
			local t12 = (a2 - a6) * SQ2 - t13
			local e0, e3, e1, e2 = t10 + t13, t10 - t13, t11 + t12, t11 - t12
			local z13, z10, z11, z12 = a5 + a3, a5 - a3, a1 + a7, a1 - a7
			local o7 = z11 + z13
			local z5 = (z10 + z12) * C2
			local o6 = z5 - z10 * C62 - o7
			local o5 = (z11 - z13) * SQ2 - o6
			local o4 = z12 * C26 - z5 + o5
			s[i], s[i + 56] = e0 + o7, e0 - o7
			s[i + 8], s[i + 48] = e1 + o6, e1 - o6
			s[i + 16], s[i + 40] = e2 + o5, e2 - o5
			s[i + 32], s[i + 24] = e3 + o4, e3 - o4
		end
		-- along the rows
		for i = 1, 57, 8 do
			local a0, a1, a2, a3 = s[i] + 128.5, s[i + 1], s[i + 2], s[i + 3]
			local a4, a5, a6, a7 = s[i + 4], s[i + 5], s[i + 6], s[i + 7]
			local t10, t11, t13 = a0 + a4, a0 - a4, a2 + a6
			local t12 = (a2 - a6) * SQ2 - t13
			local e0, e3, e1, e2 = t10 + t13, t10 - t13, t11 + t12, t11 - t12
			local z13, z10, z11, z12 = a5 + a3, a5 - a3, a1 + a7, a1 - a7
			local o7 = z11 + z13
			local z5 = (z10 + z12) * C2
			local o6 = z5 - z10 * C62 - o7
			local o5 = (z11 - z13) * SQ2 - o6
			local o4 = z12 * C26 - z5 + o5
			writeu32(out, o, clamp(floor(e0 + o7), 0, 255) + clamp(floor(e1 + o6), 0, 255) * 256 + clamp(floor(e2 + o5), 0, 255) * 65536 + clamp(floor(e3 - o4), 0, 255) * 16777216)
			writeu32(out, o + 4, clamp(floor(e3 + o4), 0, 255) + clamp(floor(e2 - o5), 0, 255) * 256 + clamp(floor(e1 - o6), 0, 255) * 65536 + clamp(floor(e0 - o7), 0, 255) * 16777216)
			o += w
			s[i], s[i + 1], s[i + 2], s[i + 3], s[i + 4], s[i + 5], s[i + 6], s[i + 7] = 0, 0, 0, 0, 0, 0, 0, 0
		end
	end
end
Codec.plane = plane

local function sizeOf(w: number, h: number): number return 64 + w * h // 64 * 65 end

-- a whole picture as RGBA bytes with its width and height. info: { kind, w, h }; half: a quarter of the dots
function Codec.picture(src: buffer, info: { kind: string, w: number, h: number }, rest: (() -> ())?, half: boolean?): (buffer, number, number)
	local fw, fh = info.w, info.h -- as stored
	local read = if half then small else plane
	local w, h = if half then fw // 2 else fw, if half then fh // 2 else fh
	local out = buffer.create(w * h * 4)
	local a = buffer.create(w * h)
	read(src, 0, fw, fh, a, rest)
	if info.kind == "colour" then
		local hw, hh = w // 2, h // 2
		local cb, cr = buffer.create(hw * hh), buffer.create(hw * hh)
		read(src, sizeOf(fw, fh), fw // 2, fh // 2, cb, rest)
		read(src, sizeOf(fw, fh) + sizeOf(fw // 2, fh // 2), fw // 2, fh // 2, cr, rest)
		for y = 0, hh - 1 do
			if y % 16 == 0 and rest then rest() end
			local top = y * 2 * w
			for x = 0, hw - 1 do
				local u, v = readu8(cb, y * hw + x) - 128, readu8(cr, y * hw + x) - 128
				local r, g, b = 1.402 * v + 0.5, 0.5 - 0.344136 * u - 0.714136 * v, 1.772 * u + 0.5
				local i = top + x * 2
				local l = readu8(a, i)
				writeu32(out, i * 4, clamp(floor(l + r), 0, 255) + clamp(floor(l + g), 0, 255) * 256 + clamp(floor(l + b), 0, 255) * 65536 + 4278190080)
				l = readu8(a, i + 1)
				writeu32(out, i * 4 + 4, clamp(floor(l + r), 0, 255) + clamp(floor(l + g), 0, 255) * 256 + clamp(floor(l + b), 0, 255) * 65536 + 4278190080)
				i += w
				l = readu8(a, i)
				writeu32(out, i * 4, clamp(floor(l + r), 0, 255) + clamp(floor(l + g), 0, 255) * 256 + clamp(floor(l + b), 0, 255) * 65536 + 4278190080)
				l = readu8(a, i + 1)
				writeu32(out, i * 4 + 4, clamp(floor(l + r), 0, 255) + clamp(floor(l + g), 0, 255) * 256 + clamp(floor(l + b), 0, 255) * 65536 + 4278190080)
			end
		end
	elseif info.kind == "normal" then
		local g = buffer.create(w * h)
		read(src, sizeOf(fw, fh), fw, fh, g, rest)
		for i = 0, w * h - 1 do
			if i % 32768 == 0 and rest then rest() end
			local x, y = readu8(a, i), readu8(g, i)
			local nx, ny = x / 127.5 - 1, y / 127.5 - 1
			local z = 1 - nx * nx - ny * ny
			writeu32(out, i * 4, x + y * 256 + (if z > 0 then floor(sqrt(z) * 127.5 + 128) else 128) * 65536 + 4278190080)
		end
	else
		for i = 0, w * h - 1 do
			if i % 32768 == 0 and rest then rest() end
			writeu32(out, i * 4, readu8(a, i) * 65793 + 4278190080)
		end
	end
	return out, w, h
end

export type Mesh = {
	place: { Vector3 }, normal: { Vector3 }, sheet: { Vector2 }, bones: { { number } }, weights: { { number } }, corners: { number }, lo: Vector3, hi: Vector3,
	tint: { number }?,
}

-- a mesh. bones: numbers of the bones in the head's list (1 = first) with their weights.
-- Things that stand still have a tint for every corner instead (0 to 255)
function Codec.mesh(src: buffer, info: { verts: number, tris: number, lo: { number }, step: number, tint: boolean? }, rest: (() -> ())?): Mesh
	local n, t = info.verts, info.tris
	local step, lx, ly, lz = info.step, info.lo[1], info.lo[2], info.lo[3]
	local place, normal, sheet = table.create(n), table.create(n), table.create(n)
	local still = info.tint == true
	local bones, weights, tint = table.create(if still then 0 else n), table.create(if still then 0 else n), table.create(if still then n else 0, 0)
	local corners = table.create(t * 3, 0)
	local x, y, z, u, v, p, q = 0, 0, 0, 0, 0, 0, 0
	local function un(at: number, i: number): number
		local c = readu8(src, at + i) + readu8(src, at + n + i) * 256
		return if c % 2 == 0 then c / 2 else -(c + 1) / 2
	end
	local at2, atn, atj, atw = n * 6, n * 10, n * 12, n * 16
	local hx, hy, hz = -math.huge, -math.huge, -math.huge
	for i = 0, n - 1 do
		if i % 1024 == 0 and rest then rest() end
		x += un(0, i)
		y += un(n * 2, i)
		z += un(n * 4, i)
		local px, py, pz = lx + x * step, ly + y * step, lz + z * step
		hx, hy, hz = max(hx, px), max(hy, py), max(hz, pz)
		place[i + 1] = Vector3.new(px, py, pz)
		u += un(at2, i)
		v += un(at2 + n * 2, i)
		sheet[i + 1] = Vector2.new(u / 8192, v / 8192)
		p = (p + readu8(src, atn + i) + 128) % 256 - 128
		q = (q + readu8(src, atn + n + i) + 128) % 256 - 128
		local fx, fy = p / 127, q / 127
		local fz = 1 - math.abs(fx) - math.abs(fy)
		if fz < 0 then
			fx, fy = if fx >= 0 then fx + fz else fx - fz, if fy >= 0 then fy + fz else fy - fz
		end
		normal[i + 1] = Vector3.new(fx, fy, fz).Unit
		if still then
			tint[i + 1] = readu8(src, atj + i)
			continue
		end
		local b, w = {}, {}
		local w2, w3, w4 = readu8(src, atw + i), readu8(src, atw + n + i), readu8(src, atw + n * 2 + i)
		b[1], w[1] = readu8(src, atj + i) + 1, (255 - w2 - w3 - w4) / 255
		if w2 > 0 then b[2], w[2] = readu8(src, atj + n + i) + 1, w2 / 255 end
		if w3 > 0 then b[3], w[3] = readu8(src, atj + n * 2 + i) + 1, w3 / 255 end
		if w4 > 0 then b[4], w[4] = readu8(src, atj + n * 3 + i) + 1, w4 / 255 end
		bones[i + 1], weights[i + 1] = b, w
	end
	local at, high = n * (if still then 13 else 19), 0
	for i = 0, t * 3 - 1 do
		local c = readu8(src, at + i) + readu8(src, at + t * 3 + i) * 256
		corners[i + 1] = high - c + 1
		if c == 0 then high += 1 end
	end
	return { place = place, normal = normal, sheet = sheet, bones = bones, weights = weights, corners = corners, lo = Vector3.new(lx, ly, lz), hi = Vector3.new(hx, hy, hz), tint = if still then tint else nil }
end

export type Piece = { corners: { number }, blend: { { number } } }

-- For engines that cannot bend a mesh: cuts it into stiff pieces. Weights are rounded to quarters, and
-- all corners with the same mix of bones move as one piece. Edges between very different mixes are
-- halved first (the new corners are added to m), and a triangle between pieces goes to each of them, so
-- the joints stay closed. blend: { { bone, share }, ... }
function Codec.pieces(m: Mesh, rest: (() -> ())?): { Piece }
	local place, normal, sheet, bones, weights, corners = m.place, m.normal, m.sheet, m.bones, m.weights, m.corners
	local mixes: { { number } }, byKey, of = {}, {}, table.create(#place) -- a mix: quarters for each bone number
	local function mix(i: number): number
		local ids, w = bones[i], weights[i]
		local q, left = {}, 4
		for k = 1, #ids do
			q[k] = floor(w[k] * 4 + 1e-6)
			left -= q[k]
		end
		for _ = 1, left do
			local best, most = 1, -9
			for k = 1, #ids do
				local r = w[k] * 4 - q[k]
				if r > most then best, most = k, r end
			end
			q[best] += 1
		end
		local code = 0
		for k = 1, #ids do code += q[k] * 5 ^ (ids[k] - 1) end
		local n = byKey[code]
		if not n then
			local all = table.create(20, 0)
			for k = 1, #ids do all[ids[k]] = q[k] end
			n = #mixes + 1
			mixes[n], byKey[code] = all, n
		end
		return n
	end
	for i = 1, #place do
		if i % 512 == 0 and rest then rest() end
		of[i] = mix(i)
	end
	local gaps: { [number]: number } = {}
	local function gap(a: number, b: number): number
		if a == b then return 0 end
		local key = min(a, b) * 4096 + max(a, b)
		local g = gaps[key]
		if not g then
			g = 0
			for k = 1, 20 do g += math.abs(mixes[a][k] - mixes[b][k]) end
			g /= 2
			gaps[key] = g
		end
		return g
	end
	-- the middle of an edge; both triangles at the edge get the same one. nil: the edge stays whole
	local halves: { [number]: number } = {}
	local function half(a: number, b: number): number?
		local g = gap(of[a], of[b])
		if g == 0 then return nil end
		local key = min(a, b) * 262144 + max(a, b)
		local got = halves[key]
		if got then return if got > 0 then got else nil end
		local long = (place[a] - place[b]).Magnitude
		if long < 0.1 or long * g < 0.3 then
			halves[key] = 0
			return nil
		end
		local n = #place + 1
		local sum: { [number]: number }, ids, w = {}, {}, {}
		for _, i in { a, b } do for k, id in bones[i] do sum[id] = (sum[id] or 0) + weights[i][k] / 2 end end
		for id, s in sum do
			ids[#ids + 1] = id
			w[#w + 1] = s
		end
		place[n], sheet[n], bones[n], weights[n] = (place[a] + place[b]) / 2, (sheet[a] + sheet[b]) / 2, ids, w
		local up = normal[a] + normal[b]
		normal[n] = if up.Magnitude > 0.01 then up.Unit else normal[a]
		of[n], halves[key] = mix(n), n
		return n
	end
	local done, todo = table.create(#corners), table.clone(corners)
	local turns = 0
	while #todo > 0 do
		turns += 1
		if turns % 256 == 0 and rest then rest() end
		local n = #todo
		local a, b, c = todo[n - 2], todo[n - 1], todo[n]
		todo[n], todo[n - 1], todo[n - 2] = nil, nil, nil
		local ab, bc, ca = half(a, b), half(b, c), half(c, a)
		local new: { number }?
		if ab and bc and ca then new = { a, ab, ca, ab, b, bc, ca, bc, c, ab, bc, ca }
		elseif ab and bc then new = { a, ab, c, ab, bc, c, ab, b, bc }
		elseif bc and ca then new = { b, bc, a, bc, ca, a, bc, c, ca }
		elseif ca and ab then new = { c, ca, b, ca, ab, b, ca, a, ab }
		elseif ab then new = { a, ab, c, ab, b, c }
		elseif bc then new = { b, bc, a, bc, c, a }
		elseif ca then new = { c, ca, b, ca, a, b } end
		if new then for _, i in new do todo[#todo + 1] = i end
		else
			n = #done
			done[n + 1], done[n + 2], done[n + 3] = a, b, c
		end
	end
	-- very small pieces join the one that moves most like them
	local count = table.create(#mixes, 0)
	for i = 1, #place do count[of[i]] += 1 end
	local to = table.create(#mixes, 0)
	for a = 1, #mixes do
		to[a] = a
		if count[a] < 40 then
			local best = math.huge
			for b = 1, #mixes do
				if count[b] >= 40 and gap(a, b) < best then to[a], best = b, gap(a, b) end
			end
			if best > 1 then to[a] = a end
		end
	end
	local out: { Piece }, slot = {}, {}
	local function add(k: number, a: number, b: number, c: number)
		local s = slot[k]
		if not s then
			s = #out + 1
			slot[k] = s
			local blend = {}
			for id = 1, 20 do if mixes[k][id] > 0 then blend[#blend + 1] = { id, mixes[k][id] / 4 } end end
			table.sort(blend, function(x, y) return x[2] > y[2] end)
			out[s] = { corners = {}, blend = blend }
		end
		local l = out[s].corners
		local n = #l
		l[n + 1], l[n + 2], l[n + 3] = a, b, c
	end
	for i = 1, #done, 3 do
		if i % 1536 == 1 and rest then rest() end
		local a, b, c = done[i], done[i + 1], done[i + 2]
		local x, y, z = to[of[a]], to[of[b]], to[of[c]]
		add(x, a, b, c)
		if y ~= x then add(y, a, b, c) end
		if z ~= x and z ~= y then add(z, a, b, c) end
	end
	return out
end

return Codec
