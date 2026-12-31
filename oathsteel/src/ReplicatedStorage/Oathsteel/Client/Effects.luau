-- OATHSTEEL effects: pooled particles, blade trails, flashes and projectiles.
local TweenService = game:GetService("TweenService")
local Sprites = require(script.Parent.Sprites)
local Air = require(script.Parent.Air)
local V3, CF = Vector3.new, CFrame.new
local Effects = {}
Effects.__index = Effects

local TEX = "rbxasset://textures/particles/"
local function seq(a, b, c)
	return NumberSequence.new(c and { NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(0.35, b), NumberSequenceKeypoint.new(1, c) } or { NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) })
end
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

local KINDS = {
	spark = { tex = "sparkles_main.dds", col = { rgb(255, 236, 180), rgb(255, 130, 40) }, size = seq(0.22, 0.04), trans = seq(0, 1), life = { 0.18, 0.5 }, speed = { 14, 34 }, spread = 70, drag = 3, acc = V3(0, -40, 0), glow = 1, stretch = true },
	-- long golden needles of a parry: they fly out hard, hang for a breath and fall
	ember = { tex = "sparkles_main.dds", col = { rgb(255, 250, 220), rgb(255, 150, 46) }, size = seq(0.34, 0.05), trans = seq(0, 0.1, 1), life = { 0.35, 0.95 }, speed = { 16, 46 }, spread = 85, drag = 3.2, acc = V3(0, -34, 0), glow = 1, stretch = true },
	-- splinters of a broken guard
	red = { tex = "sparkles_main.dds", col = { rgb(255, 120, 96), rgb(220, 24, 16) }, size = seq(0.3, 0.05), trans = seq(0, 1), life = { 0.25, 0.7 }, speed = { 8, 24 }, spread = 80, drag = 3, acc = V3(0, -26, 0), glow = 1, stretch = true },
	star = { tex = "sparkles_main.dds", col = { rgb(255, 255, 240), rgb(255, 190, 90) }, size = seq(2.6, 0.2), trans = seq(0.05, 1), life = { 0.1, 0.18 }, speed = { 0, 1 }, spread = 180, glow = 1 },
	blood = { tex = "smoke_main.dds", col = { rgb(104, 14, 12), rgb(58, 6, 6) }, size = seq(0.3, 0.75), trans = seq(0.25, 0.55, 1), life = { 0.2, 0.42 }, speed = { 5, 13 }, spread = 34, drag = 4, acc = V3(0, -26, 0), glow = 0 },
	dust = { tex = "smoke_main.dds", col = { rgb(126, 112, 100), rgb(90, 82, 78) }, size = seq(0.7, 3.2), trans = seq(0.7, 0.8, 1), life = { 0.5, 1.1 }, speed = { 2, 7 }, spread = 80, drag = 3, acc = V3(0, 1, 0), glow = 0 },
	fire = { tex = "fire_main.dds", col = { rgb(255, 210, 120), rgb(200, 50, 14) }, size = seq(0.9, 1.6, 0.2), trans = seq(0.3, 0.35, 1), life = { 0.25, 0.6 }, speed = { 4, 11 }, spread = 60, drag = 2, acc = V3(0, 8, 0), glow = 0.9 },
	smoke = { tex = "smoke_main.dds", col = { rgb(210, 205, 200), rgb(120, 116, 114) }, size = seq(0.6, 3.4), trans = seq(0.35, 0.65, 1), life = { 0.5, 1.3 }, speed = { 5, 12 }, spread = 16, drag = 5, acc = V3(0, 2, 0), glow = 0.1 },
	-- a blade on fire: a blow that no guard can hold
	blaze = { tex = "fire_main.dds", col = { rgb(255, 196, 96), rgb(236, 66, 12) }, size = seq(0.55, 1.15, 0.1), trans = seq(0.12, 0.3, 1), life = { 0.16, 0.42 }, speed = { 1, 4 }, spread = 40, drag = 1, acc = V3(0, 13, 0), glow = 1 },
	cinder = { tex = "sparkles_main.dds", col = { rgb(255, 214, 120), rgb(255, 92, 20) }, size = seq(0.2, 0.03), trans = seq(0, 1), life = { 0.3, 0.8 }, speed = { 3, 11 }, spread = 120, drag = 1.5, acc = V3(0, 6, 0), glow = 1 },
	frost = { tex = "sparkles_main.dds", col = { rgb(226, 246, 255), rgb(130, 200, 235) }, size = seq(0.3, 0.05), trans = seq(0.1, 1), life = { 0.3, 0.8 }, speed = { 3, 10 }, spread = 90, drag = 2, acc = V3(0, -6, 0), glow = 0.7 },
	-- chips of wood, and snow that is kicked up
	splinter = { tex = "smoke_main.dds", col = { rgb(150, 112, 76), rgb(84, 60, 42) }, size = seq(0.24, 0.12), trans = seq(0, 0.1, 1), life = { 0.4, 0.9 }, speed = { 8, 24 }, spread = 75, drag = 1.6, acc = V3(0, -44, 0), glow = 0 },
	snow = { tex = "smoke_main.dds", col = { rgb(240, 246, 255), rgb(206, 218, 236) }, size = seq(0.35, 1.5), trans = seq(0.35, 0.6, 1), life = { 0.35, 0.8 }, speed = { 3, 9 }, spread = 60, drag = 2.4, acc = V3(0, -12, 0), glow = 0.1 },
	gold = { tex = "sparkles_main.dds", col = { rgb(255, 224, 140), rgb(255, 160, 40) }, size = seq(0.4, 0.06), trans = seq(0.1, 1), life = { 0.4, 1.0 }, speed = { 6, 18 }, spread = 90, drag = 2, acc = V3(0, 10, 0), glow = 1 },
}

-- what changes where the place has our own films (Client.Air): each of them is a whole cloud, flame or spray, so
-- they are larger and fewer. share: how many of the plain ones one of them stands for, as a part of one
local WHITE = Color3.new(1, 1, 1)
local OWN = {
	spark = { pic = "Spark", col = { WHITE, rgb(255, 156, 84) }, size = seq(1.15, 0.25), squash = -0.5, bright = 3 },
	ember = { pic = "Spark", col = { WHITE, rgb(255, 170, 84) }, size = seq(1.6, 0.3), squash = -0.5, bright = 3 },
	red = { pic = "Spark", col = { rgb(255, 150, 126), rgb(236, 34, 20) }, size = seq(1.4, 0.3), squash = -0.5, bright = 3 },
	star = { pic = "Clash", col = { WHITE, WHITE }, size = seq(6, 7.6), trans = seq(0, 0), life = { 0.5, 0.62 }, share = 0.34, bright = 3 },
	blood = { pic = "Blood", col = { rgb(150, 20, 16), rgb(92, 8, 8) }, size = seq(1.9, 3.3), trans = seq(0.04, 0.12, 1), life = { 0.36, 0.6 }, speed = { 2, 7 }, acc = V3(0, -14, 0), share = 0.3 },
	dust = { pic = "Dust", size = seq(2, 5.2), trans = seq(0.4, 0.5, 0.9), life = { 0.8, 1.5 }, speed = { 1, 4 }, turn = { 24, 12 }, share = 0.36 },
	smoke = { pic = "Smoke", size = seq(1.3, 5), trans = seq(0.12, 0.3, 0.9), life = { 0.9, 1.8 }, turn = { 40, 20 }, share = 0.5 },
	fire = { pic = "Flame", col = { WHITE, rgb(255, 196, 150) }, size = seq(2, 2.7, 1.5), trans = seq(0.05, 0.15, 1), life = { 0.35, 0.8 }, turn = { 8, 0 }, share = 0.45, bright = 2.2 },
	blaze = { pic = "Flame", col = { WHITE, rgb(255, 190, 140) }, size = seq(1.5, 1.3, 0.5), trans = seq(0.05, 0.2, 1), life = { 0.18, 0.42 }, turn = { 10, 0 }, share = 0.6, bright = 2.4 },
	cinder = { pic = "Embers", col = { WHITE, rgb(255, 150, 90) }, size = seq(0.42, 0.08), bright = 2.4 },
	frost = { pic = "Flakes", col = { WHITE, rgb(190, 228, 250) }, size = seq(0.55, 0.2), share = 0.8 },
	snow = { pic = "Dust", size = seq(0.9, 2.8), trans = seq(0.2, 0.35, 0.9), life = { 0.5, 1.0 }, turn = { 24, 12 }, share = 0.5 },
	gold = { pic = "Embers", col = { rgb(255, 236, 170), rgb(255, 180, 70) }, size = seq(0.62, 0.12), bright = 2.6 },
}

-- returns the emitter and the share
local function emitter(kind, parent)
	local k = KINDS[kind]
	local e, own = Instance.new("ParticleEmitter"), OWN[kind]
	if own and Air.sheet(e, own.pic) then
		k = table.clone(k)
		for n, v in own do k[n] = v end
	else
		own = nil
		e.Texture = TEX .. k.tex
	end
	e.Color, e.Size, e.Transparency = ColorSequence.new(k.col[1], k.col[2]), k.size, k.trans
	e.Lifetime, e.Speed, e.SpreadAngle = NumberRange.new(k.life[1], k.life[2]), NumberRange.new(k.speed[1], k.speed[2]), Vector2.new(k.spread, k.spread)
	e.Drag, e.Acceleration, e.LightEmission, e.LightInfluence = k.drag or 0, k.acc or V3(), k.glow, k.glow > 0.5 and 0 or 1
	local turn = k.turn or { 180, 90 }
	e.Rotation, e.RotSpeed, e.Brightness = NumberRange.new(-turn[1], turn[1]), NumberRange.new(-turn[2], turn[2]), k.bright or 1
	if k.stretch then e.Orientation = Enum.ParticleOrientation.VelocityParallel e.Squash = NumberSequence.new(k.squash or -1.6) e.Rotation = NumberRange.new(0) e.RotSpeed = NumberRange.new(0) end
	e.Rate, e.Enabled = 0, false
	e.Parent = parent
	return e, own and k.share or 1
end

local function ghost(parent, name)
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Transparency, p.Size = name, true, false, false, false, false, 1, V3(0.1, 0.1, 0.1)
	p.Parent = parent
	return p
end

function Effects.new(parent)
	local self = setmetatable({ amount = 1, pools = {}, trails = {}, lights = {}, li = 0, low = false, shines = {}, si = 1, marks = {}, waves = { i = 0 } }, Effects)
	self.folder = Instance.new("Folder")
	self.folder.Name = "OathFx"
	self.folder.Parent = parent
	self.base = ghost(self.folder, "Emitters")
	for kind in KINDS do
		local set = { i = 0 }
		for n = 1, 4 do
			local a = Instance.new("Attachment")
			a.Parent = self.base
			set[n] = { a, emitter(kind, a) } -- and its share
		end
		self.pools[kind] = set
	end
	for i = 1, 3 do
		local p = ghost(self.folder, "Flash")
		local l = Instance.new("PointLight")
		l.Range, l.Brightness, l.Shadows = 16, 0, false
		l.Parent = p
		self.lights[i] = { p, l }
	end
	return self
end

-- slow: the sparks hang almost still for this long before they fly on
function Effects:burst(kind, pos, dir, n, slow)
	local set = self.pools[kind]
	set.i = set.i % 4 + 1
	local a, e, share = table.unpack(set[set.i])
	dir = dir and dir.Magnitude > 0.01 and dir.Unit or V3(0, 1, 0)
	-- emitters fire along the attachment's +Y axis
	local side = math.abs(dir.Y) > 0.95 and V3(1, 0, 0) or V3(0, 1, 0)
	local right = dir:Cross(side).Unit
	a.WorldCFrame = CFrame.fromMatrix(pos, right, dir, right:Cross(dir))
	e.TimeScale = 1
	e:Emit(math.max(1, math.floor(n * self.amount * share + 0.5)))
	if slow then
		task.delay(0.05, function() e.TimeScale = 0.12 end)
		task.delay(0.05 + slow, function() e.TimeScale = 1 end)
	end
end

-- the white core with golden rays where two blades meet, always facing the camera
function Effects:shine(pos, size, time)
	local set = self.shines
	local s = set[self.si]
	if s == nil then
		local p = ghost(self.folder, "Shine")
		local g = Instance.new("BillboardGui")
		g.AlwaysOnTop, g.LightInfluence, g.Size, g.Enabled = true, 0, UDim2.fromScale(1, 1), false
		pcall(function() g.Brightness = 2.4 end)
		g.Parent = p
		local pic = Sprites.image("Star", { Size = UDim2.fromScale(1, 1), Parent = g })
		s = pic and { p, g, pic } or false
		set[self.si] = s
	end
	self.si = self.si % 2 + 1
	if not s then return end
	local p, g, pic = table.unpack(s)
	p.Position, g.Enabled = pos, true
	g.Size, pic.ImageTransparency, pic.Rotation = UDim2.fromScale(size * 0.35, size * 0.35), 0, math.random(0, 360)
	TweenService:Create(g, TweenInfo.new(0.07, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = UDim2.fromScale(size, size) }):Play()
	task.delay(0.07, function()
		TweenService:Create(pic, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { ImageTransparency = 1 }):Play()
		TweenService:Create(g, TweenInfo.new(time, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(size * 1.25, size * 1.25) }):Play()
	end)
end

-- dust takes the colour of the ground it comes from
function Effects:ground(a, b)
	for _, q in self.pools.dust do
		if type(q) == "table" then q[2].Color = ColorSequence.new(a, b) end
	end
end

function Effects:flash(pos, color, power, time)
	self.li = self.li % #self.lights + 1
	local p, l = table.unpack(self.lights[self.li])
	p.Position, l.Color, l.Brightness = pos, color, power
	TweenService:Create(l, TweenInfo.new(time or 0.18), { Brightness = 0 }):Play()
end

-- a blade trail that follows a rig's weapon; call :trailStep every frame
function Effects:attachTrail(rig, color)
	local p = ghost(self.folder, "Trail")
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = V3(0, rig.grip.len * rig.scale * 0.45, 0), V3(0, rig.grip.len * rig.scale, 0)
	a.Parent, b.Parent = p, p
	local t = Instance.new("Trail")
	t.Attachment0, t.Attachment1 = a, b
	t.Color, t.Transparency = ColorSequence.new(color or rgb(235, 235, 245)), NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	t.Lifetime, t.LightEmission, t.LightInfluence, t.FaceCamera, t.MinLength, t.Enabled = 0.16, 0.5, 0.4, false, 0.05, false
	t.WidthScale = NumberSequence.new(1, 0.4)
	local own = Air.url("Trail")
	if own then
		-- torn air behind the edge of the blade, brightest at its point
		t.Texture, t.TextureMode, t.TextureLength = own, Enum.TextureMode.Stretch, 1
		t.Transparency, t.Lifetime, t.LightEmission, t.Brightness = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.5, 0.45), NumberSequenceKeypoint.new(1, 1) }), 0.2, 0.7, 1.6
	end
	t.Parent = p
	local tr = { part = p, trail = t, rig = rig, left = 0, base = t.Color }
	self.trails[rig] = tr
	return tr
end
function Effects:swish(rig, time, color)
	local t = self.trails[rig]
	if not t then return end
	t.left = time
	t.trail.Color = color and ColorSequence.new(color) or t.base
end
-- flames and sparks along the blade while a blow that cannot be blocked is on its way
function Effects:ignite(rig, on)
	local t = self.trails[rig]
	if not t or (t.lit or false) == on then return end
	t.lit = on
	if on and not t.fire then
		t.fire = {}
		local len = rig.grip.len * rig.scale
		for i, u in { 0.5, 0.72, 0.94 } do
			local a = Instance.new("Attachment")
			a.Position, a.Parent = V3(0, len * u, 0), t.part
			local e, share = emitter("blaze", a)
			e.Rate = 34 * math.max(self.amount, 0.4) * share
			t.fire[i] = e
		end
		local e = emitter("cinder", t.fire[2].Parent)
		e.Rate = 46 * self.amount
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows, l.Parent = rgb(255, 120, 34), 11, 2.4, false, t.fire[2].Parent
		t.fire[4], t.glow = e, l
	end
	if t.fire then
		for _, e in t.fire do e.Enabled = on end
		t.glow.Enabled = on
	end
end
function Effects:trailStep(dt)
	for rig, t in self.trails do
		t.part.CFrame = rig:bone("WeapR")
		t.left = t.left - dt
		local on = t.left > 0
		if t.trail.Enabled ~= on then t.trail.Enabled = on end
	end
end
function Effects:detach(rig)
	local t = self.trails[rig]
	if t then
		t.part:Destroy()
		self.trails[rig] = nil
	end
end

-- soft contact shadow, so feet stay on the ground when real shadows are switched off
function Effects:shadow(rig)
	local soft = Air.mark(self.folder, "Shade")
	if soft then return { soft = soft, wide = 5.4 * rig.scale } end
	local set = {}
	for i, r in { 2.1, 1.35 } do
		local p = ghost(self.folder, "Shadow")
		p.Shape, p.Material, p.Color = Enum.PartType.Cylinder, Enum.Material.SmoothPlastic, Color3.new(0, 0, 0)
		p.Size = V3(0.02, r * 2 * rig.scale, r * 2 * rig.scale)
		set[i] = p
	end
	return set
end
-- floor: the height of the ground there
function Effects:shadowStep(set, pos, strong, floor)
	floor = floor or 0
	local lift = math.clamp((floor - pos.Y) / 6, 0, 1) -- fades away under someone who falls off the edge
	if set.soft then
		set.soft[2].Transparency = 1 - (strong and 0.7 or 0.42) * (1 - lift)
		Air.lay(set.soft, pos.X, floor + 0.09, pos.Z, 0, set.wide, set.wide)
		return
	end
	for i, p in set do
		p.Transparency = 1 - (strong and 0.34 or 0.16) * (1 - lift)
		p.CFrame = CF(pos.X, floor + 0.075 + i * 0.012, pos.Z) * CFrame.Angles(0, 0, math.pi / 2)
	end
end

-- the blow that was called off stays in the air for a blink as a pale figure, so the feint can be read
local figures = 0
function Effects:figure(rig, color, life)
	if self.low or figures >= 4 then return end
	local list = {}
	for _, p in rig.model:GetChildren() do
		if p:IsA("BasePart") and p.Transparency < 1 and p.LocalTransparencyModifier < 1 then list[#list + 1] = p end
	end
	if #list == 0 or #list > 40 then return end -- the simple body has too many pieces
	figures += 1
	local out = {}
	for i, p in list do
		local g = p:Clone()
		local bones = {}
		for _, c in p:GetChildren() do if c:IsA("Bone") then bones[c.Name] = c end end
		for _, c in g:GetChildren() do if not c:IsA("Bone") then c:Destroy() end end
		if g:IsA("MeshPart") then g.TextureID = "" end
		g.Name, g.Anchored, g.CanCollide, g.CanQuery, g.CanTouch, g.CastShadow = "Figure", true, false, false, false, false
		g.Material, g.Color, g.Transparency, g.CFrame = Enum.Material.Neon, color or rgb(236, 242, 255), 0.62, p.CFrame
		g.Parent = self.folder
		for _, c in g:GetChildren() do if bones[c.Name] then c.Transform = bones[c.Name].Transform end end
		TweenService:Create(g, TweenInfo.new(life or 0.34, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
		out[i] = g
	end
	task.delay((life or 0.34) + 0.03, function()
		figures -= 1
		for _, g in out do g:Destroy() end
	end)
end

-- the pale circle under the enemy who is locked on; nil takes it away
local AIM = 8.6
function Effects:aim(pos, floor)
	local a = self.aimed
	if not pos then
		if a and a[2].Enabled then a[2].Enabled = false end
		return
	end
	if not a then
		local p, g, f, c, s = ghost(self.folder, "Aim"), Instance.new("SurfaceGui"), Instance.new("Frame"), Instance.new("UICorner"), Instance.new("UIStroke")
		p.Size = V3(AIM, 0.05, AIM)
		g.Face, g.SizingMode, g.CanvasSize, g.LightInfluence = Enum.NormalId.Top, Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(256, 256), 0.35
		f.AnchorPoint, f.Position, f.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.95, 0.95)
		f.BackgroundColor3, f.BackgroundTransparency = rgb(235, 240, 245), 0.86
		c.CornerRadius, s.Color, s.Thickness, s.Transparency = UDim.new(1, 0), WHITE, 4, 0.45
		c.Parent, s.Parent, f.Parent, g.Parent = f, f, g, p
		a = { p, g }
		self.aimed = a
	end
	a[1].CFrame = CF(pos.X, floor + 0.13, pos.Z)
	if not a[2].Enabled then a[2].Enabled = true end
end

-- What stays on the ground for a while: broken stone, stains. There are only so many; the oldest gives way.
-- at: on the ground; life: seconds until it is gone; clear: how much of the ground shows through at first
local MOST = { Crack = 10, Splat = 26 }
function Effects:mark(name, at, turn, size, life, color, clear)
	if self.low then return end
	local set = self.marks[name]
	if not set then
		set = { i = 0 }
		self.marks[name] = set
	end
	set.i = set.i % MOST[name] + 1
	local m = set[set.i]
	if not m then
		m = Air.mark(self.folder, name)
		if not m then return end
		set[set.i] = m
	end
	if m[3] then m[3]:Cancel() end
	-- one lies above the other, so they never flicker through each other
	Air.lay(m, at.X, at.Y + 0.05 + set.i * 0.0012 + (name == "Splat" and 0.02 or 0), at.Z, turn, size, size, math.random(0, 3))
	m[2].Color3, m[2].Transparency = color or WHITE, clear or 0
	m[3] = TweenService:Create(m[2], TweenInfo.new(life * 0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, life * 0.65), { Transparency = 1 })
	m[3]:Play()
end

-- the line a blade leaves as it bites: thin, bright, gone in a blink
function Effects:cut(at, face, lean, size, color)
	local p = ghost(self.folder, "Cut")
	p.Material, p.Color, p.Transparency = Enum.Material.Neon, color or rgb(255, 232, 214), 0.05
	local cf = CFrame.lookAt(at, at + face) * CFrame.Angles(0, 0, lean)
	p.Size, p.CFrame = V3(0.12, size * 0.4, 0.05), cf
	TweenService:Create(p, TweenInfo.new(0.17, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = V3(0.01, size, 0.02), Transparency = 1 }):Play()
	task.delay(0.22, p.Destroy, p)
end
-- a ball of light that bursts outward when steel meets steel at the right moment
function Effects:clash(at, color, size)
	if Air.url("Clash") then return self:burst("star", at, V3(0, 1, 0), 3) end
	local p = ghost(self.folder, "Clash")
	p.Shape, p.Material, p.Color, p.Transparency, p.Size, p.CFrame = Enum.PartType.Ball, Enum.Material.Neon, color, 0.35, V3(0.4, 0.4, 0.4), CF(at)
	TweenService:Create(p, TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = V3(size, size, size), Transparency = 1 }):Play()
	task.delay(0.25, p.Destroy, p)
end

-- a bright streak for shots, thrown chains and gusts
function Effects:streak(from, to, color, width, time)
	local d = to - from
	if d.Magnitude < 0.1 then return end
	local p = ghost(self.folder, "Streak")
	p.Material, p.Color, p.Transparency, p.Size = Enum.Material.Neon, color, 0.15, V3(width, width, d.Magnitude)
	p.CFrame = CFrame.lookAt(from + d / 2, to)
	TweenService:Create(p, TweenInfo.new(time, Enum.EasingStyle.Quad), { Size = V3(0.02, 0.02, d.Magnitude), Transparency = 1 }):Play()
	task.delay(time + 0.05, p.Destroy, p)
end

-- shock ring on the ground
function Effects:ring(pos, color, radius, time)
	time = time or 0.45
	local own = Air.url("Ring")
	if own then
		local set = self.waves
		set.i = set.i % 4 + 1
		local w = set[set.i]
		if not w then
			local p, g, l = ghost(self.folder, "Ring"), Instance.new("SurfaceGui"), Instance.new("ImageLabel")
			g.Face, g.SizingMode, g.CanvasSize, g.LightInfluence, g.Enabled = Enum.NormalId.Top, Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(256, 256), 0, false
			pcall(function() g.Brightness = 1.8 end)
			l.BackgroundTransparency, l.Size, l.Image, l.Parent = 1, UDim2.fromScale(1, 1), own, g
			g.Parent = p
			w = { p, g, l }
			set[set.i] = w
		end
		local p, g, l = table.unpack(w)
		p.Size, p.CFrame = V3(radius * 0.5, 0.05, radius * 0.5), CF(pos + V3(0, 0.16, 0)) * CFrame.Angles(0, math.random() * 6, 0)
		g.Enabled, l.ImageColor3, l.ImageTransparency = true, color:Lerp(WHITE, 0.25), 0.05
		TweenService:Create(p, TweenInfo.new(time * 1.3, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = V3(radius * 2.3, 0.05, radius * 2.3) }):Play()
		TweenService:Create(l, TweenInfo.new(time * 1.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { ImageTransparency = 1 }):Play()
		return
	end
	local p = ghost(self.folder, "Ring")
	p.Shape, p.Material, p.Color, p.Transparency = Enum.PartType.Cylinder, Enum.Material.Neon, color, 0.55
	p.Size, p.CFrame = V3(0.08, 1, 1), CF(pos + V3(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	TweenService:Create(p, TweenInfo.new(time, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = V3(0.04, radius * 2, radius * 2), Transparency = 1 }):Play()
	task.delay(time + 0.05, p.Destroy, p)
end

-- lasting body states: burning, bleeding, wrath
function Effects:aura(rig)
	local chest = rig.model:FindFirstChild("Chest")
	local a = Instance.new("Attachment")
	a.Parent = chest
	local set = { at = a }
	for name, kind in { burning = "fire", bleeding = "blood", raging = "gold" } do
		local e, share = emitter(kind, a)
		e.Rate = (name == "bleeding" and 9 or 22) * self.amount * share
		e.Speed = NumberRange.new(1, 3)
		set[name] = e
	end
	local l = Instance.new("PointLight")
	l.Range, l.Brightness, l.Enabled, l.Shadows = 10, 1.6, false, false
	l.Parent = a
	set.light = l
	return set
end
function Effects:auraStep(set, s)
	for _, n in { "burning", "bleeding", "raging" } do
		local on = s[n] == true
		if set[n].Enabled ~= on then set[n].Enabled = on end
	end
	local lit = s.burning or s.raging
	if set.light.Enabled ~= (lit == true) then set.light.Enabled = lit == true end
	if lit then set.light.Color = s.burning and rgb(255, 120, 40) or rgb(255, 200, 90) end
end

function Effects:destroy()
	self.folder:Destroy()
end

return Effects
