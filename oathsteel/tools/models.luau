-- Builds ReplicatedStorage.Oathsteel.Models from dist/models.json: every uploaded model as a mesh part with its
-- looks, ready to be copied by the game. Used by tools/place.luau (outside Studio) and by tools/install.luau (inside).
-- mesh(id, size, skinned) makes one mesh part.
return function(root, all, mesh)
	local V3, CF = Vector3.new, CFrame.new
	local function v(t) return V3(t[1], t[2], t[3]) end
	local function url(id) return "rbxassetid://" .. id end
	local function look(name, colour, maps)
		local s = Instance.new("SurfaceAppearance")
		s.Name, s.ColorMap, s.NormalMap, s.RoughnessMap = name, url(colour), url(maps.normal), url(maps.rough)
		if maps.metal then s.MetalnessMap = url(maps.metal) end
		if maps.glow then s.EmissiveMaskContent = Content.fromUri(url(maps.glow)) end
		return s
	end
	local function piece(name, m, skinned)
		local p = mesh(url(m.id), v(m.size), skinned)
		p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.DoubleSided = name, true, false, false, false, true
		p:SetAttribute("Mid", v(m.mid))
		return p
	end
	local home = Instance.new("Folder")
	home.Name = "Models"
	local n = 0
	for name, m in all do
		local f = Instance.new("Folder")
		f.Name = name
		if m.pictures then
			for k, id in m.pictures do f:SetAttribute(k, url(id)) end
		elseif m.bones then
			local body, mid = piece("Body", m.body, true), v(m.body.mid)
			for _, b in m.bones do
				local bone = Instance.new("Bone")
				bone.Name, bone.CFrame, bone.Parent = b.name, CF(-mid) * CF(table.unpack(b.cf)), body
			end
			body.Parent = f
			for i, id in m.colours do look("Look" .. i, id, m.maps).Parent = f end
			for k, e in m.extra do piece(k, e, false).Parent = f end
			f:SetAttribute("Mid", mid)
			f:SetAttribute("Scale", m.scale)
			if m.fine then
				-- the hero in full detail: the same bones, a mesh and a set of pictures for each of its pages
				local at, h = {}, Instance.new("Folder")
				for _, b in m.bones do at[b.name] = CF(table.unpack(b.cf)) end
				h.Name = "Fine"
				for k, e in m.fine.meshes do
					local p = piece(k, e, e.bones ~= nil)
					for _, b in e.bones or {} do
						local bone = Instance.new("Bone")
						bone.Name, bone.CFrame, bone.Parent = b, CF(-v(e.mid)) * at[b], p
					end
					p.Parent = h
				end
				for page, maps in m.fine.looks do
					for i, id in maps.colours do look(page .. i, id, maps).Parent = h end
				end
				h.Parent = f
			end
		else
			for k, e in m.kit do piece(k, e, false).Parent = f end
			for k, maps in m.looks do look(k, maps.color, maps).Parent = f end
			local list = Instance.new("StringValue")
			list.Name, list.Value, list.Parent = "List", m.list, f
		end
		f.Parent = home
		n += 1
	end
	local old = root:FindFirstChild("Models")
	if old then old:Destroy() end
	home.Parent = root
	return n
end
