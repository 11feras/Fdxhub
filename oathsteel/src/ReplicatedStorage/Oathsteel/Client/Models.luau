-- OATHSTEEL: the heroes as real models: one skinned mesh with painted metal, cloth and skin.
-- Meshes uploaded to Roblox are used when the place has them (Oathsteel.Models.<Hero>). Otherwise the
-- hero file is fetched from the server in pieces and unpacked here, a little every frame.
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local ContentProvider = game:GetService("ContentProvider")
local Root = script.Parent.Parent
local Codec = require(Root.Shared.ArtCodec)

local CF, V3 = CFrame.new, Vector3.new

local Models = {}
Models.Half = false -- pictures at half size, for small screens and weak devices
Models.Budget = 0.008 -- seconds of unpacking per frame
Models.Keep = 8 -- heroes kept ready
Models.Chunk = 98304
Models.Off = nil -- why the models cannot be used here
-- the skeleton the models were built on; art/body.py has the same numbers. The palm sits beside the
-- shaft and the wrist behind it, so the hand frame is the frame of the weapon it holds.
Models.Dim = { Hip = 3.22, Waist = 0.42, Neck = 1.58, Shoulder = V3(0.78, 1.26, 0), UArm = 1, LArm = 0.88, Grip = 0.36, Palm = 0.125, HipX = 0.36, Thigh = 1.5, Shin = 1.45, Ankle = 0.26 }

local HOLD = { "Chest", "Head", "WeapR", "WeapL" } -- bones that carry lights, sparks and loose pieces
local ready, order, building = {}, {}, {}
local busy, since = false, 0

local function rest()
	if os.clock() - since > Models.Budget then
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

-- several stretches of a hero file at once: { { at, size }, ... } becomes a list of buffers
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
-- Where that is not possible the editable copy stays alive behind the returned content.
local function fixed(object)
	local content = Content.fromObject(object)
	local ok, made = pcall(function()
		local result, c = AssetService:CreateDataModelContentAsync(content)
		return result == Enum.CreateContentResult.Success and c
	end)
	if ok and made then
		object:Destroy()
		return made
	end
	Models.Keep = math.min(Models.Keep, 4) -- a device holds only a few editable meshes
	return content, object
end

local function image(raw, info)
	local rgba, w, h = Codec.picture(raw, info, rest, Models.Half)
	local img = AssetService:CreateEditableImage({ Size = Vector2.new(w, h) })
	img:WritePixelsBuffer(Vector2.zero, Vector2.new(w, h), rgba)
	return fixed(img)
end

-- bones: { { name, frame in the modelling pose } }. Returns the part and the middle of its box
local function part(m, bones)
	local mid = (m.lo + m.hi) / 2
	local em = AssetService:CreateEditableMesh()
	local bone = {}
	for i, b in bones or {} do bone[i] = em:AddBone({ Name = b[1], CFrame = CF(-mid) * b[2], Virtual = false }) end
	local n = #m.place
	local v, no, uv = table.create(n), table.create(n), table.create(n)
	for i = 1, n do
		if i % 64 == 0 then rest() end
		local id = em:AddVertex(m.place[i] - mid)
		v[i], no[i], uv[i] = id, em:AddNormal(m.normal[i]), em:AddUV(m.sheet[i])
		if bones then
			local ids = m.bones[i]
			for k, b in ids do ids[k] = bone[b] end
			em:SetVertexBones(id, ids)
			em:SetVertexBoneWeights(id, m.weights[i])
		end
	end
	local c = m.corners
	for i = 1, #c, 3 do
		if i % 192 == 1 then rest() end
		local x, y, z = c[i], c[i + 1], c[i + 2]
		local f = em:AddTriangle(v[x], v[y], v[z])
		if f then
			em:SetFaceNormals(f, { no[x], no[y], no[z] })
			em:SetFaceUVs(f, { uv[x], uv[y], uv[z] })
		end
	end
	local content, held = fixed(em)
	local p = AssetService:CreateMeshPartAsync(content, { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise })
	return p, mid, held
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

local function plain(p)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, false, true
	p.Material, p.Color, p.DoubleSided = Enum.Material.SmoothPlastic, Color3.new(1, 1, 1), true
	return p
end

local function unzip(b, info)
	local out = EncodingService:DecompressBuffer(b, Enum.CompressionAlgorithm.Zstd)
	assert(buffer.len(out) == info.raw, "a damaged piece of a hero file")
	return out
end

-- a hero made from its file; fetches only what this skin still needs
local function unpack(hero, skin, t)
	t = t or { hero = hero, looks = {}, held = {}, maps = {}, extra = {} }
	local head = t.head or ask(hero)
	if not head then return nil end
	t.head = head
	local names = { "colour" .. skin }
	if not t.body then for k in head.parts do if not k:find("^colour") then names[#names + 1] = k end end end
	local want = {}
	for i, k in names do want[i] = { head.parts[k].at, head.parts[k].size } end
	local got = pull(hero, want)
	if not got then return nil end
	while busy do task.wait() end -- one at a time: quicker for each, and less memory at once
	busy, since = true, os.clock()
	local ok, err = pcall(function()
		local colour
		for i, k in names do
			local info = head.parts[k]
			local raw = unzip(got[i], info)
			if info.kind == "mesh" then
				local m = Codec.mesh(raw, info, rest)
				if k == "mesh" then
					t.bones = {}
					for j, b in head.bones do t.bones[j] = { b.name, CF(table.unpack(b.cf)) } end
					local p, mid, held = part(m, t.bones)
					t.body, t.mid, t.scale = plain(p), mid, head.scale
					t.held[#t.held + 1] = held
				else
					local p, mid, held = part(m)
					t.extra[k] = { plain(p), mid }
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
	busy = false
	if not ok then error(err, 0) end
	return t
end

-- a hero whose meshes and pictures were uploaded
local function uploaded(hero, skin, t)
	local f = Root:FindFirstChild("Models")
	f = f and f:FindFirstChild(hero)
	local body, look = f and f:FindFirstChild("Body"), f and f:FindFirstChild("Look" .. skin)
	if not body or not look then return nil end
	if not t then
		t = { hero = hero, looks = {}, extra = {}, mid = f:GetAttribute("Mid"), scale = f:GetAttribute("Scale"), bones = {}, body = plain(body:Clone()) }
		for _, b in t.body:GetChildren() do
			if b:IsA("Bone") then t.bones[#t.bones + 1] = { b.Name, CF(t.mid) * b.CFrame } end
			b:Destroy()
		end
		for _, k in { "canopy", "folded" } do
			local e = f:FindFirstChild(k)
			if e then t.extra[k] = { plain(e:Clone()), e:GetAttribute("Mid") } end
		end
	end
	t.looks[skin] = look:Clone()
	pcall(ContentProvider.PreloadAsync, ContentProvider, { body, look })
	return t
end

local function forget(hero)
	local t = ready[hero]
	ready[hero] = nil
	if not t then return end
	t.body:Destroy()
	for _, s in t.looks do s:Destroy() end
	for _, e in t.extra do e[1]:Destroy() end
	for _, o in t.held or {} do o:Destroy() end
end

-- the finished hero, ready to be copied; nil where models cannot be used
local function template(hero, skin)
	if Models.Off then return nil end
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
-- them with the returned function after all are set). Yields while the hero is being made.
function Models.build(hero, skin)
	local t = template(hero, skin or 1)
	if not t then return nil end
	local model = Instance.new("Model")
	model.Name = hero
	local root = point("Root", model)
	root.Anchored = true
	model.PrimaryPart = root
	local body = t.body:Clone()
	body.Name = "Body"
	t.looks[skin or 1]:Clone().Parent = body
	weld(root, body, CF(t.mid))
	local places, bones, bind = {}, {}, {}
	for i, b in t.bones do
		local bone = Instance.new("Bone")
		bone.Name, bone.CFrame = b[1], CF(-t.mid) * b[2]
		bone.Parent = body
		local place = { C0 = b[2] }
		places[b[1]], bind[b[1]] = place, b[2]
		bones[i] = { bone, b[2]:Inverse(), place }
	end
	body.Parent = model
	local extra = {}
	for _, n in HOLD do
		local w = weld(root, point(n, model), places[n].C0)
		bones[#bones + 1] = { w, nil, places[n] }
		if n == "WeapR" then
			for k, e in t.extra do
				local p = e[1]:Clone()
				p.Name = k
				t.looks[skin or 1]:Clone().Parent = p
				weld(w.Part1, p, bind.WeapR:Inverse() * CF(e[2]))
				p.Parent = model
				extra[k] = p
			end
		end
	end
	model:SetAttribute("Scale", t.scale)
	model:SetAttribute("Hero", hero)
	return model, places, function()
		for _, b in bones do
			if b[2] then b[1].Transform = b[2] * b[3].C0 else b[1].C0 = b[3].C0 end
		end
	end, extra
end

-- makes a hero ahead of time
function Models.warm(hero, skin)
	task.spawn(template, hero, skin or 1)
end

-- forgets everything, after the picture size changed
function Models.clear()
	for _, h in table.clone(order) do forget(h) end
	table.clear(order)
	Models.Off = nil
end

return Models
