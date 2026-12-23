-- stands in for Roblox's asset workshop in the test rig: notes everything that is made and refuses what the real one refuses
return function(l, roblox)
	local w = { meshes = {}, images = {}, parts = 0, looks = 0, open = 0, most = 0 }
	l.workshop = w
	local moved = setmetatable({}, { __mode = "k" })
	pcall(roblox.implementProperty, "Bone", "Transform", function(b) return moved[b] or roblox.CFrame.new() end, function(b, c) moved[b] = c end)
	pcall(roblox.implementProperty, "BasePart", "LocalTransparencyModifier", function(b) return moved[b] or 0 end, function(b, v) moved[b] = v end)
	local function opened(o)
		w.open += 1
		w.most = math.max(w.most, w.open)
		assert(w.open <= (l.o.limit or 8), "no memory left for editable objects")
		function o.Destroy() assert(not o.gone, "destroyed twice") o.gone = true w.open -= 1 end
		return o
	end
	local A = {}
	function A.CreateEditableMesh()
		local m = opened({ kind = "mesh", bones = {}, v = {}, n = 0, uv = 0, f = 0, skinned = 0 })
		function m.AddBone(_, b) assert(type(b.Name) == "string" and typeof(b.CFrame) == "CFrame" and b.Virtual == false) table.insert(m.bones, b) return 1000 + #m.bones end
		function m.AddVertex(_, p) assert(typeof(p) == "Vector3") table.insert(m.v, p) return 5000 + #m.v end
		function m.AddNormal(_, p) assert(math.abs(p.Magnitude - 1) < 0.01) m.n += 1 return m.n end
		function m.AddUV(_, p) assert(typeof(p) == "Vector2") m.uv += 1 return m.uv end
		function m.SetVertexBones(_, v, ids) assert(m.v[v - 5000] and #ids <= 4) for _, i in ids do assert(m.bones[i - 1000], "no such bone") end m.last = #ids end
		function m.SetVertexBoneWeights(_, _, ws) assert(#ws == m.last) local s = 0 for _, x in ws do s += x end assert(math.abs(s - 1) < 0.01, "weights add up to " .. s) m.skinned += 1 end
		function m.AddTriangle(_, a, b, c) assert(m.v[a - 5000] and m.v[b - 5000] and m.v[c - 5000]) m.f += 1 return m.f end
		function m.SetFaceNormals(_, _, t) assert(#t == 3 and t[1] <= m.n) end
		function m.SetFaceUVs(_, _, t) assert(#t == 3 and t[1] <= m.uv) end
		function m.AddColor(_, c, a) assert(typeof(c) == "Color3" and a == 1 and c.R <= 1 and c.G <= 1 and c.B <= 1) m.colours = (m.colours or 0) + 1 return m.colours end
		function m.SetFaceColors(_, _, t) assert(#t == 3) for _, c in t do assert(c >= 1 and c <= m.colours) end m.painted = (m.painted or 0) + 1 end
		table.insert(w.meshes, m)
		return m
	end
	function A.CreateEditableImage(_, o)
		assert(o.Size.X <= 1024 and o.Size.Y <= 1024)
		local m = opened({ kind = "image", size = o.Size })
		function m.WritePixelsBuffer(_, at, size, b) assert(at == roblox.Vector2.zero and buffer.len(b) == size.X * size.Y * 4) m.written = true end
		table.insert(w.images, m)
		return m
	end
	function A.CreateDataModelContentAsync(_, c)
		l.sleep(0.02)
		if l.o.soft then return "Failed" end
		return "Success", { opaque = c.object }
	end
	local function alive(c) return c.opaque or not c.object.gone end
	function A.CreateMeshPartAsync(_, c)
		l.sleep(0.02)
		assert(alive(c), "content of a destroyed mesh")
		w.parts += 1
		local p = roblox.Instance.new("MeshPart")
		local lo, hi = roblox.Vector3.one * 1e6, roblox.Vector3.one * -1e6
		for _, v in (c.opaque or c.object).v do lo, hi = lo:Min(v), hi:Max(v) end
		assert(((lo + hi) / 2).Magnitude < 0.01, "the mesh is not around its middle")
		p.Size = hi - lo
		-- "still": only editable copies bend; "never": this engine bends no mesh at all
		local bones = #(c.opaque or c.object).bones > 0
		p.HasSkinnedMesh = bones and not (l.o.stiff == "never" or l.o.stiff == "still" and c.opaque ~= nil)
		return p
	end
	function A.CreateSurfaceAppearanceAsync(_, set)
		l.sleep(0.02)
		assert(set.ColorMap and set.NormalMap and set.RoughnessMap, "a map is missing") -- stone has no metal in it
		for _, c in set do assert(alive(c), "content of a destroyed image") end
		w.looks += 1
		return roblox.Instance.new("SurfaceAppearance")
	end
	return A
end
