-- OATHSTEEL: the heroes as real models: one skinned mesh with painted metal, cloth and skin.
-- Meshes uploaded to Roblox are used when the place has them (Oathsteel.Models.<Hero>). Otherwise the
-- hero file is fetched from the server in pieces and unpacked here, a little every frame.
-- An uploaded hero may also be there in full detail (Oathsteel.Models.<Hero>.Fine): the same bones, but three
-- meshes with large pictures of their own. A fighter close to the camera wears that coat, the others the light one.
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local ContentProvider = game:GetService("ContentProvider")
local Root = script.Parent.Parent
local Codec = require(Root.Shared.ArtCodec)

local CF, V3 = CFrame.new, Vector3.new

local Models = {}
Models.Half = false -- pictures at half size, for small screens and weak devices
Models.Budget = 0.008 -- seconds of unpacking per frame
Models.Hurry = false -- true while the screen is dark: nothing moves, so more of the frame may be used
Models.Kind = "Auto" -- "Jointed": bodies in pieces, "Simple": no real models
Models.Keep = 8 -- heroes kept ready
Models.Chunk = 98304
Models.Patience = 6 -- seconds a hero in full detail may take to arrive before the light one is shown in the meantime
Models.Off = nil -- why the models cannot be used here
-- the skeleton the models were built on; art/body.py has the same numbers. The palm sits beside the
-- shaft and the wrist behind it, so the hand frame is the frame of the weapon it holds.
Models.Dim = { Hip = 3.22, Waist = 0.42, Neck = 1.58, Shoulder = V3(0.78, 1.26, 0), UArm = 1, LArm = 0.88, Grip = 0.36, Palm = 0.125, HipX = 0.36, Thigh = 1.5, Shin = 1.45, Ankle = 0.26 }

local HOLD = { "Chest", "Head", "WeapR", "WeapL" } -- bones that carry lights, sparks and loose pieces
local ready, order, building, fine = {}, {}, {}, {}
local busy, since = false, 0
local stiff = false -- this engine cannot bend a mesh

local function rest()
	if os.clock() - since > (Models.Hurry and 0.03 or Models.Budget) then
		task.wait()
		since = os.clock()
	end
end

---------------------------------------------------------------- fetching
local function ask(...)
	local remote = Root.Remotes:FindFirstChild("Art")
	if not remote then return nil end
	for try = 1, 20 do
		local ok, a = pcall(remote.InvokeServer, remote, ...)
		if ok and a ~= false then return a end
		task.wait(math.min(0.1 * try, 0.5)) -- asked too often
	end
	return nil
end

-- several stretches of a model file at once: { { at, size }, ... } becomes a list of buffers
local function pull(hero, want)
	local out, jobs = {}, {}
	for i, w in want do
		out[i] = buffer.create(w[2])
		for at = 0, w[2] - 1, Models.Chunk do jobs[#jobs + 1] = { i, w[1] + at, at, math.min(Models.Chunk, w[2] - at) } end
	end
	local left, bad = 4, false
	for _ = 1, 4 do
		task.spawn(function()
			while not bad do
				local j = table.remove(jobs, 1)
				if not j then break end
				local b = ask(hero, j[2], j[4])
				if typeof(b) == "buffer" and buffer.len(b) == j[4] then buffer.copy(out[j[1]], j[3], b) else bad = true end
			end
			left -= 1
		end)
	end
	while left > 0 do task.wait() end
	return not bad and out or nil
end

---------------------------------------------------------------- making
-- Something made by script becomes fixed content, which has no limit on how many a device can hold.
local function still(object)
	local ok, made = pcall(function()
		local result, c = AssetService:CreateDataModelContentAsync(Content.fromObject(object))
		return result == Enum.CreateContentResult.Success and c
	end)
	return ok and made or nil
end
-- where that is not possible the editable copy stays alive behind the returned content
local function fixed(object)
	local made = still(object)
	if made then
		object:Destroy()
		return made
	end
	Models.Keep = math.min(Models.Keep, 4) -- a device holds only a few editable objects
	return Content.fromObject(object), object
end

local function image(raw, info)
	local rgba, w, h = Codec.picture(raw, info, rest, Models.Half)
	local img = AssetService:CreateEditableImage({ Size = Vector2.new(w, h) })
	img:WritePixelsBuffer(Vector2.zero, Vector2.new(w, h), rgba)
	return fixed(img)
end

local function plain(p)
	for _, c in p:GetChildren() do c:Destroy() end
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, false, true
	p.Material, p.Color, p.DoubleSided = Enum.Material.SmoothPlastic, Color3.new(1, 1, 1), true
	return p
end
local function solid(content)
	return AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise })
end

-- an editable mesh of some triangles of m, moved so that `mid` is its middle.
-- bones: { { name, frame in the modelling pose } } for a mesh that bends
-- colours: a colour for every tint, where the mesh has tints
local function shape(m, corners, mid, bones, colours)
	local em = AssetService:CreateEditableMesh()
	local paint = {}
	if m.tint and colours then
		for _, k in m.tint do paint[k] = paint[k] or em:AddColor(colours[k], 1) end
	end
	local bone = {}
	for i, b in bones or {} do bone[i] = em:AddBone({ Name = b[1], CFrame = CF(-mid) * b[2], Virtual = false }) end
	local n = #m.place
	local v, no, uv = table.create(n), table.create(n), table.create(n)
	local function corner(i)
		local id = em:AddVertex(m.place[i] - mid)
		v[i], no[i], uv[i] = id, em:AddNormal(m.normal[i]), em:AddUV(m.sheet[i])
		if bones then
			local ids = table.clone(m.bones[i])
			for k, b in ids do ids[k] = bone[b] end
			em:SetVertexBones(id, ids)
			em:SetVertexBoneWeights(id, m.weights[i])
		end
	end
	for i = 1, #corners, 3 do
		if i % 96 == 1 then rest() end
		local x, y, z = corners[i], corners[i + 1], corners[i + 2]
		if not v[x] then corner(x) end
		if not v[y] then corner(y) end
		if not v[z] then corner(z) end
		local f = em:AddTriangle(v[x], v[y], v[z])
		if f then
			em:SetFaceNormals(f, { no[x], no[y], no[z] })
			em:SetFaceUVs(f, { uv[x], uv[y], uv[z] })
			if next(paint) then em:SetFaceColors(f, { paint[m.tint[x]], paint[m.tint[y]], paint[m.tint[z]] }) end
		end
	end
	return em
end

-- true when the engine knows this part as a mesh with bones
local function bends(p)
	local ok, has = pcall(function() return p.HasSkinnedMesh end)
	local stop = os.clock() + 1
	while ok and not has and os.clock() < stop do
		task.wait()
		has = p.HasSkinnedMesh
	end
	return has or not ok
end

-- the whole body as one mesh that bends with its bones; nil where the engine cannot do that
local function bending(m, bones)
	local mid = (m.lo + m.hi) / 2
	local em = shape(m, m.corners, mid, bones)
	local made = still(em)
	if made then
		local p = solid(made)
		if bends(p) then
			em:Destroy()
			return plain(p), mid
		end
		p:Destroy()
	end
	-- the fixed copy lost its bones; the editable one may still have them
	local p = solid(Content.fromObject(em))
	if bends(p) then
		Models.Keep = math.min(Models.Keep, 4)
		return plain(p), mid, em
	end
	p:Destroy()
	em:Destroy()
	return nil
end

-- where a mesh cannot bend, the body is built from stiff pieces: { { part, middle, blend } }
local function pieces(m)
	local out = {}
	for i, l in Codec.pieces(m, rest) do
		local lo, hi = V3(1e6, 1e6, 1e6), V3(-1e6, -1e6, -1e6)
		for _, k in l.corners do lo, hi = lo:Min(m.place[k]), hi:Max(m.place[k]) end
		local mid = (lo + hi) / 2
		local em = shape(m, l.corners, mid)
		local made = still(em)
		em:Destroy()
		assert(made, "a body in pieces needs fixed meshes")
		out[i] = { plain(solid(made)), mid, l.blend }
	end
	return out
end

local function surface(maps, colour)
	local set = { ColorMap = colour, NormalMap = maps.normal, RoughnessMap = maps.rough, MetalnessMap = maps.metal, EmissiveMask = maps.glow }
	local ok, s = pcall(function() return AssetService:CreateSurfaceAppearanceAsync(set) end)
	if not ok and maps.glow then
		set.EmissiveMask = nil
		ok, s = pcall(function() return AssetService:CreateSurfaceAppearanceAsync(set) end)
	end
	if not ok then error(s, 0) end
	return s
end

local function unzip(b, info)
	local out = EncodingService:DecompressBuffer(b, Enum.CompressionAlgorithm.Zstd)
	assert(buffer.len(out) == info.raw, "a damaged piece of a model file")
	return out
end

-- Unpacking goes one job at a time: quicker for each, and less memory at once.
local function alone(fn)
	while busy do task.wait() end
	busy, since = true, os.clock()
	local ok, err = pcall(fn)
	busy = false
	if not ok then error(err, 0) end
end

-- a hero made from its file; fetches only what this skin still needs
local function unpack(hero, skin, t)
	t = t or { hero = hero, looks = {}, held = {}, maps = {}, extra = {} }
	local head = t.head or ask(hero)
	if not head then return nil end
	t.head = head
	local names = { "colour" .. skin }
	if not t.scale then for k in head.parts do if not k:find("^colour") then names[#names + 1] = k end end end
	local want = {}
	for i, k in names do want[i] = { head.parts[k].at, head.parts[k].size } end
	local got = pull(hero, want)
	if not got then return nil end
	alone(function()
		local colour
		for i, k in names do
			local info = head.parts[k]
			local raw = unzip(got[i], info)
			if info.kind == "mesh" then
				local m = Codec.mesh(raw, info, rest)
				if k == "mesh" then
					t.bones = {}
					for j, b in head.bones do t.bones[j] = { b.name, CF(table.unpack(b.cf)) } end
					if not stiff and Models.Kind ~= "Jointed" then
						local p, mid, held = bending(m, t.bones)
						t.body, t.mid, t.held[#t.held + 1] = p, mid, held
						stiff = p == nil
					end
					if not t.body then t.limbs = pieces(m) end
					t.scale = head.scale
				else
					local mid = (m.lo + m.hi) / 2
					local content, held = fixed(shape(m, m.corners, mid))
					t.extra[k] = { plain(solid(content)), mid }
					t.held[#t.held + 1] = held
				end
			else
				local content, held = image(raw, info)
				t.held[#t.held + 1] = held
				if k == names[1] then colour = content else t.maps[k] = content end
			end
		end
		t.looks[skin] = surface(t.maps, colour)
	end)
	return t
end

-- a hero whose meshes and pictures were uploaded
local function uploaded(hero, look1, t)
	local f = Root:FindFirstChild("Models")
	f = f and f:FindFirstChild(hero)
	local body, look = f and f:FindFirstChild("Body"), f and f:FindFirstChild("Look" .. look1)
	if not body or not look then return nil end
	if not t then
		t = { hero = hero, looks = {}, extra = {}, mid = f:GetAttribute("Mid"), scale = f:GetAttribute("Scale"), bones = {} }
		for _, b in body:GetChildren() do
			if b:IsA("Bone") then t.bones[#t.bones + 1] = { b.Name, CF(t.mid) * b.CFrame } end
		end
		t.body = plain(body:Clone())
		for _, k in { "canopy", "folded" } do
			local e = f:FindFirstChild(k)
			if e then t.extra[k] = { plain(e:Clone()), e:GetAttribute("Mid") } end
		end
	end
	t.looks[look1] = look:Clone()
	-- where the hero is shown in full detail the light one need not be waited for
	if not Models.detailed(hero) then pcall(ContentProvider.PreloadAsync, ContentProvider, { body, look }) end
	return t
end

-- the folder of a hero in full detail, where the place has it
function Models.detailed(hero)
	local f = Root:FindFirstChild("Models")
	f = f and f:FindFirstChild(hero)
	return f and f:FindFirstChild("Fine")
end
-- true once the full detail of this look is on the device
local function arrived(f, skin)
	local key = f:GetFullName() .. skin
	local state = fine[key]
	if not state then
		state = {}
		fine[key] = state
		task.spawn(function()
			local want = {}
			for _, c in f:GetChildren() do
				if c:IsA("MeshPart") or c.Name:sub(-1) == tostring(skin) then want[#want + 1] = c end
			end
			pcall(ContentProvider.PreloadAsync, ContentProvider, want)
			state.done = true
		end)
	end
	return state
end

local function forget(hero)
	local t = ready[hero]
	ready[hero] = nil
	if not t then return end
	if t.body then t.body:Destroy() end
	for _, l in t.limbs or {} do l[1]:Destroy() end
	for _, s in t.looks do s:Destroy() end
	for _, e in t.extra do e[1]:Destroy() end
	for _, o in t.held or {} do o:Destroy() end
end

-- the finished hero, ready to be copied; nil where models cannot be used
local function template(hero, skin)
	if Models.Off or Models.Kind == "Simple" then return nil end
	while building[hero] do task.wait() end
	local t = ready[hero]
	if not (t and t.looks[skin]) then
		building[hero] = true
		local ok, made = pcall(function() return uploaded(hero, skin, t) or unpack(hero, skin, t) end)
		building[hero] = nil
		if not ok then
			Models.Off = tostring(made)
			warn("[Oathsteel] the hero models cannot be shown here, using the simple ones: " .. Models.Off)
			return nil
		end
		if not made then return nil end
		t = made
		ready[hero] = t
	end
	local i = table.find(order, hero)
	if i then table.remove(order, i) end
	table.insert(order, hero)
	if #order > Models.Keep then forget(table.remove(order, 1)) end
	return t
end

---------------------------------------------------------------- copies
local function point(name, model)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Transparency = name, V3(0.1, 0.1, 0.1), 1
	p.CanCollide, p.CanQuery, p.CanTouch, p.Massless, p.CastShadow = false, false, false, true, false
	p.Parent = model
	return p
end
local function weld(a, b, c0)
	local w = Instance.new("Weld")
	w.Name, w.Part0, w.Part1, w.C0 = b.Name, a, b, c0
	w.Parent = a
	return w
end

-- a new copy of a hero: the model, and for every bone something with a C0 that places it (bones: apply
-- them with the returned function after all are set), the loose pieces by name, and a function that changes between
-- the light coat (false) and the one in full detail (true). Yields while the hero is being made.
-- detail: start in full detail, as soon as it is there
function Models.build(hero, skin, detail)
	skin = skin or 1
	local t = template(hero, skin)
	if not t then return nil end
	local model = Instance.new("Model")
	model.Name = hero
	local root = point("Root", model)
	root.Anchored = true
	model.PrimaryPart = root
	local places, bind, back, hold = {}, {}, {}, {}
	for _, b in t.bones do places[b[1]], bind[b[1]], back[b[1]] = { C0 = b[2] }, b[2], b[2]:Inverse() end
	for i, n in HOLD do hold[i] = { weld(root, point(n, model), places[n].C0), places[n] } end
	local extra, coats, limbs, way = {}, {}, {}, {}

	local function skinned(coat, part, mid, names, look, name)
		local body = part:Clone()
		body.Name = name
		look:Clone().Parent = body
		weld(root, body, CF(mid))
		for _, n in names do
			local bone = Instance.new("Bone")
			bone.Name, bone.CFrame = n, CF(-mid) * bind[n]
			bone.Parent = body
			coat.bones[#coat.bones + 1] = { bone, back[n], places[n] }
		end
		coat.parts[#coat.parts + 1] = body
	end
	local function loose(coat, k, part, mid, look)
		local p = part:Clone()
		p.Name = k
		look:Clone().Parent = p
		weld(root.WeapR.Part1, p, back.WeapR * CF(mid))
		extra[k] = extra[k] or {}
		if extra[k][1] then p.LocalTransparencyModifier = extra[k][1].LocalTransparencyModifier end
		table.insert(extra[k], p)
		coat.parts[#coat.parts + 1] = p
	end
	local function light()
		local coat, look = { parts = {}, bones = {} }, t.looks[skin]
		if t.body then
			local names = {}
			for i, b in t.bones do names[i] = b[1] end
			skinned(coat, t.body, t.mid, names, look, "Body")
		else
			for i, l in t.limbs do
				local p = l[1]:Clone()
				p.Name = "Limb"
				look:Clone().Parent = p
				limbs[i] = { weld(root, p, CF(l[2])), l[2], l[3] }
				coat.parts[#coat.parts + 1] = p
			end
		end
		for k, e in t.extra do loose(coat, k, e[1], e[2], look) end
		return coat
	end
	local full = Models.detailed(hero)
	local function heavy()
		local coat = { parts = {}, bones = {} }
		for _, c in full:GetChildren() do
			if not c:IsA("MeshPart") then continue end
			local page, k = c.Name:match("^(%a+)_?(%a*)$")
			local names, look = {}, full[page .. skin]
			for _, b in c:GetChildren() do if b:IsA("Bone") then names[#names + 1] = b.Name end end
			local part = plain(c:Clone())
			if k == "" then skinned(coat, part, c:GetAttribute("Mid"), names, look, page) else loose(coat, k, part, c:GetAttribute("Mid"), look) end
			part:Destroy()
		end
		return coat
	end

	local worn, wish = nil, nil
	local function apply()
		for _, b in coats[worn].bones do b[1].Transform = b[2] * b[3].C0 end
		for _, h in hold do h[1].C0 = h[2].C0 end
		if not limbs[1] or worn then return end
		for i, b in t.bones do way[i] = places[b[1]].C0 * back[b[1]] end
		for _, l in limbs do
			local mid, blend = l[2], l[3]
			local turn = way[blend[1][1]]
			local at, sum = turn * mid * blend[1][2], blend[1][2]
			for k = 2, #blend do
				local w, share = way[blend[k][1]], blend[k][2]
				at, sum = at + w * mid * share, sum + share
				turn = turn:Lerp(w, share / sum)
			end
			l[1].C0 = turn.Rotation + at
		end
	end
	local function wear(on)
		worn = on
		local new, old = coats[on], coats[not on]
		if not new then
			new = on and heavy() or light()
			coats[on] = new
		end
		apply()
		for _, p in new.parts do p.Parent = model end
		for _, p in old and old.parts or {} do p.Parent = nil end
	end
	-- the coat is changed only once everything of the new one is on the device, so nobody ever stands there naked
	local function swap(on)
		on = on and full ~= nil or false
		if on == wish then return false end
		wish = on
		local state = on and arrived(full, skin)
		if not on or state.done then
			if worn ~= on then wear(on) return true end
			return false
		end
		task.spawn(function()
			while not state.done do task.wait(0.2) end
			if wish and not worn and model.PrimaryPart then wear(true) end
		end)
		return false
	end
	if detail and full then
		local state, from = arrived(full, skin), os.clock()
		while not state.done and os.clock() - from < Models.Patience do task.wait() end
	end
	if not swap(detail) then wear(false) end
	model:SetAttribute("Scale", t.scale)
	model:SetAttribute("Hero", hero)
	return model, places, apply, extra, swap
end

-- makes a hero ahead of time
function Models.warm(hero, skin)
	task.spawn(template, hero, skin or 1)
end

-- the tools, for the arena (Scenery)
Models.Tools = { ask = ask, pull = pull, alone = alone, rest = rest, unzip = unzip, shape = shape, still = still, solid = solid, plain = plain, image = image, surface = surface }

-- forgets everything, after the picture size changed
function Models.clear()
	for _, h in table.clone(order) do forget(h) end
	table.clear(order)
	Models.Off = nil
end

return Models
