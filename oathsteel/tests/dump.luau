-- writes the visible interface as a tree of boxes that a browser can draw
local serde, fs = require("@lune/serde"), require("@lune/fs")
local function rgb(c) return { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) } end
return function(l, file, note)
	l.fresh()
	local texts, bad = {}, {}
	local function node(g, clip)
		if not g.Visible then return nil end
		local b = l.box(g)
		local n = { name = g.Name, x = b[1], y = b[2], w = b[3], h = b[4], z = g.ZIndex, rot = g.Rotation, kids = {} }
		if g.BackgroundTransparency < 1 then n.bg, n.ba = rgb(g.BackgroundColor3), 1 - g.BackgroundTransparency end
		local isText = g:IsA("TextLabel") or g:IsA("TextButton")
		local box = { b[1], b[2], b[1] + b[3], b[2] + b[4] }
		if g:IsA("ScrollingFrame") or g.ClipsDescendants then n.clip = true clip = box end
		for _, c in g:GetChildren() do
			if c:IsA("UICorner") then n.corner = math.min(c.CornerRadius.Offset * b[5], b[3] / 2, b[4] / 2)
			elseif c:IsA("UIStroke") then n.stroke = { rgb(c.Color), c.Thickness * math.max(0.7, b[5]), 1 - c.Transparency }
			elseif c:IsA("UIGradient") then
				local tr, co = {}, {}
				for _, k in c.Transparency.Keypoints do table.insert(tr, { k.Time, 1 - k.Value }) end
				for _, k in c.Color.Keypoints do table.insert(co, { k.Time, rgb(k.Value) }) end
				n.grad = { rot = c.Rotation, tr = tr, co = co }
			end
		end
		if g:IsA("ImageLabel") and g:GetAttribute("Pic") and g.ImageTransparency < 1 then n.pic, n.tint, n.pa = g:GetAttribute("Pic"), rgb(g.ImageColor3), 1 - g.ImageTransparency end
		if isText and g.Text ~= "" and g.TextTransparency < 0.98 then
			local f = g.FontFace
			n.text = { s = g.Text, rich = g.RichText, size = g.TextSize * b[5], color = rgb(g.TextColor3), a = 1 - g.TextTransparency, wrap = g.TextWrapped, x = g.TextXAlignment.Name, y = g.TextYAlignment.Name, serif = f.Family:find("Garamond") ~= nil or f.Family:find("Guru") ~= nil, bold = f.Bold or f.Weight.Value >= 600, stroke = 1 - g.TextStrokeTransparency }
			local lines = l.lines(g, b[3] / b[5])
			local need = lines * g.TextSize * 1.12 * b[5]
			local width = g.TextWrapped and 0 or l.wide(l.plain(g.Text), g.TextSize) * b[5]
			for w in l.plain(g.Text):gmatch("%S+") do width = math.max(width, l.wide(w, g.TextSize) * b[5]) end
			local hidden = clip and (box[2] > clip[4] - 4 or box[4] < clip[2] + 4)
			if not hidden and (need > b[4] + 3 or width > b[3] + 3) then
				table.insert(bad, string.format("%s '%s' needs %dx%d has %dx%d", g:GetFullName():match("[^.]+%.[^.]+$"), l.plain(g.Text):sub(1, 50), width, need, b[3], b[4]))
			end
			if not hidden and (box[1] < -2 or box[3] > l.W + 2 or box[2] < -2 or (not clip and box[4] > l.H + 2)) then
				local ax = g.TextXAlignment.Name
				table.insert(bad, string.format("off screen '%s' %d,%d %d,%d %s", l.plain(g.Text):sub(1, 40), box[1], box[2], box[3], box[4], ax))
			end
			if not hidden then table.insert(texts, { g, box, g.TextSize * b[5] }) end
		end
		for i, c in g:GetChildren() do if c:IsA("GuiObject") then local k = node(c, clip) if k then k.i = i table.insert(n.kids, k) end end end
		return n
	end
	local out = {}
	local guis = l.host:GetChildren()
	table.sort(guis, function(a, b) return a.DisplayOrder < b.DisplayOrder end)
	for _, g in guis do
		if g.Enabled ~= false then
			for _, c in g:GetChildren() do if c:IsA("GuiObject") then local k = node(c) if k then table.insert(out, k) end end end
		end
	end
	-- the fighters as thick limbs, projected through the real camera
	local limbs = {}
	local film -- the same picture for art/arena_view.mjs: the camera and every bone in the world, 12 numbers each
	if l.core and l.core.cam then
		local function rows(c, k) local p, r = c.Position, c.Rotation local X, Y, Z = r.RightVector * k, r.UpVector * k, -r.LookVector * k return { X.X, Y.X, Z.X, p.X, X.Y, Y.Y, Z.Y, p.Y, X.Z, Y.Z, Z.Z, p.Z } end
		film = { cam = rows(l.cam.CFrame, 1), fov = l.cam.FieldOfView, men = {} }
		local list = {}
		if l.core.state == "match" then for i, r in l.core.rigs do table.insert(list, { r.rig, l.core.roster[i].skin }) end elseif l.core.model then table.insert(list, { l.core.model, 1 }) end
		for _, q in list do
			local r = q[1]
			local m = { hero = r.hero.id, skin = q[2] or 1, bones = {} }
			for b in r.w do m.bones[b] = rows(r:bone(b), r.scale) end
			table.insert(film.men, m)
		end
	end
	if l.core and l.core.state == "match" then
		local V3 = require("@lune/roblox").Vector3.new
		local cam = l.cam
		local function pt(w) local p = cam.CFrame:PointToObjectSpace(w) local t = math.tan(math.rad(cam.FieldOfView / 2)) local z = math.max(0.2, -p.Z) return p.X / (z * t) * l.H / 2 + l.W / 2, -p.Y / (z * t) * l.H / 2 + l.H / 2, l.H / 2 / (z * t), z end
		for i, r in l.core.rigs do
			local rig, k = r.rig, r.rig.scale
			local D = rig.D
			local col = i == l.core.you and { 206, 190, 160 } or { 150, 176, 206 }
			local function seg(b, a, c, w, color)
				local ok, cf = pcall(function() return rig:bone(b) end)
				if not ok or not cf then return end
				local x1, y1, s1, z1 = pt(cf * (a * k))
				local x2, y2, s2 = pt(cf * (c * k))
				table.insert(limbs, { x1, y1, x2, y2, w * k * (s1 + s2) / 2, color or col, z1 })
			end
			seg("Hips", V3(-0.3, 0, 0), V3(0.3, 0, 0), 0.95) seg("Chest", V3(0, 0.1, 0), V3(0, 1.1, 0), 1.35) seg("Chest", V3(-0.7, 1.2, 0), V3(0.7, 1.2, 0), 0.6) seg("Head", V3(0, 0.2, 0), V3(0, 0.55, 0), 0.8)
			for _, s in { "R", "L" } do
				seg("UArm" .. s, V3(), V3(0, -D.UArm, 0), 0.42) seg("LArm" .. s, V3(), V3(0, -D.LArm, 0), 0.34)
				seg("Thigh" .. s, V3(), V3(0, -D.Thigh, 0), 0.6) seg("Shin" .. s, V3(), V3(0, -D.Shin, 0), 0.42) seg("Foot" .. s, V3(0, -0.1, 0.1), V3(0, -0.1, -0.6), 0.3)
			end
			seg("WeapR", V3(0, -0.8, 0), V3(0, rig.grip.len, 0), 0.16, { 236, 236, 244 })
			if rig.grip.class == "dual" or rig.grip.class == "offhand" then seg("WeapL", V3(0, -0.4, 0), V3(0, rig.grip.len * 0.6, 0), 0.16, { 236, 236, 244 }) end
		end
		table.sort(limbs, function(a, b) return a[7] > b[7] end)
		-- ground circle of the arena, for a sense of where the camera looks
		local ring = {}
		for a = 0, 72 do local t = a / 72 * 2 * math.pi local x, y, _, z = pt(V3(math.cos(t) * 30, 0, math.sin(t) * 30)) if z > 0.3 then table.insert(ring, { x, y }) end end
		local _, hy = pt(cam.CFrame.Position + V3(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z) * 4000)
		limbs = { limbs = limbs, ring = ring, horizon = hy }
	end
	fs.writeFile(file, serde.encode("json", { w = l.W, h = l.H, note = note, tree = out, world = limbs, film = film }))
	return bad, texts
end
