-- OATHSTEEL feats on the screen: rings that warn, arrows and stones that fall, fire on the ground, the war
-- banner. The server decides who is hurt; this only shows the same place at the same time.
local TweenService = game:GetService("TweenService")
local Feats = require(script.Parent.Parent.Shared.Feats)
local Audio = require(script.Parent.AudioKit)
local World = require(script.Parent.World)
local V3, CF, A, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local M = Enum.Material
local rgb = Color3.fromRGB
local FeatFx = {}
FeatFx.__index = FeatFx

local OURS, THEIRS = rgb(84, 156, 240), rgb(240, 66, 40)

-- fx: Effects; height(x, z); shake(position, power): the camera of whoever stands near
function FeatFx.new(fx, height, shake)
	local self = setmetatable({ fx = fx, height = height, shake = shake, list = {}, rng = Random.new() }, FeatFx)
	self.folder = Instance.new("Folder")
	self.folder.Name = "OathFeats"
	self.folder.Parent = fx.folder
	return self
end
function FeatFx:at(x, z) return V3(x, self.height(x, z) + 0.1, z) end

local function ghost(p)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	return p
end
-- a circle of short bars on the ground, so it is seen on any floor
function FeatFx:circle(x, z, r, color)
	local set, n = {}, math.max(16, math.floor(r * 3))
	for i = 1, n do
		local a = i / n * math.pi * 2
		local px, pz = x + math.cos(a) * r, z + math.sin(a) * r
		local p = ghost(Instance.new("Part"))
		p.Name, p.Material, p.Color, p.Size = "Mark", M.Neon, color, V3(r * 2 * math.pi / n * 0.6, 0.14, 0.3)
		p.CFrame = CF(px, self.height(px, pz) + 0.12, pz) * A(0, -a + rad(90), 0)
		p.Parent = self.folder
		set[i] = p
	end
	return set
end

local START, RUN = {}, {}

-- e: the event of the server (feat, x, z); by, on: positions of the hero and of the one he aims at
function FeatFx:cast(e, by, on, friend)
	local k = Feats.Kinds[e.feat]
	local color = friend and OURS or THEIRS
	if e.feat == "Mend" then
		self.fx:ring(by, rgb(120, 220, 140), 6, 0.6)
		self.fx:burst("gold", by + V3(0, 2, 0), V3(0, 1, 0), 26)
	elseif e.feat == "Skin" then
		self.fx:ring(by, rgb(210, 220, 235), 5, 0.4)
		self.fx:shine(by + V3(0, 4, 0), 5, 0.3)
		self.fx:burst("spark", by + V3(0, 4, 0), V3(0, 1, 0), 24)
	elseif e.feat == "Swift" then
		self.fx:burst("dust", by, V3(0, 1, 0), 16)
		self.fx:ring(by, rgb(220, 236, 230), 7, 0.4)
	elseif e.feat == "Roar" then
		self.fx:ring(by, color, k.r, 0.7)
		self.fx:ring(by, color, k.r * 0.6, 0.5)
		self.fx:burst("dust", by, V3(0, 1, 0), 30)
		self.shake(by, 0.5)
	elseif e.feat == "Knife" and on then
		local from = by + V3(0, 4.6, 0)
		local p = ghost(Instance.new("Part"))
		p.Name, p.Material, p.Color, p.Size = "Knife", M.Metal, rgb(214, 218, 226), V3(0.14, 0.34, 1.5)
		p.Parent = self.folder
		self.list[#self.list + 1] = { kind = "Knife", t = 0, len = math.max(0.06, (on - by).Magnitude / 75), from = from, to = on + V3(0, 4, 0), part = p }
	end
	Audio.one(e.feat, by + V3(0, 3, 0))
	if not k.ground then return end
	local m = { kind = e.feat, t = 0, x = e.x, z = e.z, r = k.r, delay = k.delay, len = k.delay + k.time, color = color, tick = 0, from = by + V3(0, 5, 0) }
	m.ring = self:circle(e.x, e.z, k.r, color)
	if START[e.feat] then START[e.feat](self, m) end
	self.list[#self.list + 1] = m
end

---------------------------------------------------------------- fire
function START.Flask(self, m)
	local p = ghost(Instance.new("Part"))
	p.Name, p.Material, p.Color, p.Shape, p.Size = "Flask", M.Glass, rgb(255, 150, 60), Enum.PartType.Ball, V3(0.9, 0.9, 0.9)
	p.Parent = self.folder
	m.part = p
end
function RUN.Flask(self, m)
	if m.t < m.delay then
		local u = m.t / m.delay
		m.part.CFrame = CF(m.from:Lerp(self:at(m.x, m.z), u) + V3(0, 9 * u * (1 - u), 0)) * A(u * 9, 0, 0)
		return
	end
	if not m.lit then
		m.lit = true
		m.part.Transparency = 1
		local at = self:at(m.x, m.z)
		m.part.CFrame = CF(at + V3(0, 0.6, 0))
		Audio.one("burst", at)
		self.fx:burst("fire", at + V3(0, 1, 0), V3(0, 1, 0), 40)
		self.fx:flash(at + V3(0, 3, 0), rgb(255, 140, 50), 14, 0.5)
		self.shake(at, 0.35)
		local lamp = Instance.new("PointLight")
		lamp.Color, lamp.Range, lamp.Brightness, lamp.Shadows = rgb(255, 130, 50), 22, 2.4, false
		lamp.Parent = m.part
		for i = 1, 5 do
			local a, d = i / 5 * math.pi * 2, i == 5 and 0 or m.r * 0.55
			local q = ghost(Instance.new("Part"))
			q.Name, q.Transparency, q.Size, q.CFrame = "Fire", 1, V3(m.r * 0.7, 0.2, m.r * 0.7), CF(self:at(m.x + math.cos(a) * d, m.z + math.sin(a) * d))
			local e = Instance.new("ParticleEmitter")
			e.Texture = "rbxasset://textures/particles/fire_main.dds"
			e.Color = ColorSequence.new(rgb(255, 206, 120), rgb(210, 60, 16))
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(0.4, 2.4), NumberSequenceKeypoint.new(1, 0.4) })
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(0.6, 0.5), NumberSequenceKeypoint.new(1, 1) })
			e.Lifetime, e.Speed, e.Rate, e.LightEmission, e.LightInfluence = NumberRange.new(0.5, 0.9), NumberRange.new(4, 8), 18 * math.max(0.4, self.fx.amount), 0.9, 0
			e.EmissionDirection = Enum.NormalId.Top
			e.Parent = q
			q.Parent = self.folder
			m.ring[#m.ring + 1] = q
			m.fires = m.fires or {}
			m.fires[i] = e
		end
	elseif m.t > m.len - 0.6 and not m.out then
		m.out = true
		for _, e in m.fires do e.Enabled = false end
	end
end

---------------------------------------------------------------- the war banner
function START.Banner(self, m)
	local at = CF(self:at(m.x, m.z))
	local set = Instance.new("Model")
	set.Name = "WarBanner"
	World.disc(set, at * CF(0, 6, 0), 0.2, 12, M.Metal, rgb(58, 54, 56))
	World.disc(set, at * CF(0, 11.4, 0) * A(0, 0, rad(90)), 0.13, 4.6, M.Metal, rgb(150, 112, 60))
	m.cloth = {}
	for i = 1, 4 do m.cloth[i] = World.part(set, { Name = "Cloth", Size = V3(3.8, 1.6, 0.1), Material = M.Fabric, Color = m.color:Lerp(rgb(0, 0, 0), 0.15) }) end
	set.Parent = self.folder
	m.part, m.foot = set, at
	self.fx:burst("dust", at.Position, V3(0, 1, 0), 18)
end
function RUN.Banner(_, m)
	for i, p in m.cloth do
		local u = i - 0.5
		local w = m.t * 2.6 - u * 0.9
		p.CFrame = m.foot * CF(0, 11.2 - u * 1.55, 0.2 + math.sin(w) * 0.1 * u) * A(math.cos(w) * 0.08 * u, 0, 0)
	end
end

---------------------------------------------------------------- arrows and stones
function RUN.Arrows(self, m, dt)
	if m.t < m.delay then return end
	m.tick = m.tick - dt
	if m.tick > 0 then return end
	m.tick = 0.8 -- one volley, like the blows of the server
	local mid = self:at(m.x, m.z)
	Audio.one("volley", mid)
	for i = 1, math.floor(14 + 16 * self.fx.amount) do
		local a, d = self.rng:NextNumber(0, math.pi * 2), m.r * math.sqrt(self.rng:NextNumber())
		local to = self:at(m.x + math.cos(a) * d, m.z + math.sin(a) * d)
		task.delay(self.rng:NextNumber(0, 0.28), function()
			if not self.folder.Parent then return end
			local p = ghost(Instance.new("Part"))
			p.Name, p.Material, p.Color, p.Size = "Arrow", M.Wood, rgb(150, 124, 92), V3(0.12, 0.12, 3.2)
			local slant = V3(4, 26, 3)
			p.CFrame = CFrame.lookAt(to + slant, to)
			p.Parent = self.folder
			TweenService:Create(p, TweenInfo.new(0.16, Enum.EasingStyle.Linear), { CFrame = CFrame.lookAt(to + slant.Unit * 1.2, to) }):Play()
			task.delay(2.4, p.Destroy, p)
			if i % 6 == 0 then task.delay(0.16, function() self.fx:burst("dust", to, V3(0, 1, 0), 3) end) end
		end)
	end
	self.shake(mid, 0.2)
end
function START.Stones(self, m)
	m.part = Instance.new("Model")
	m.rocks = {}
	for i = 1, 4 do
		local a = i * 1.7
		local d = i == 1 and 0 or m.r * 0.5
		local p = ghost(Instance.new("Part"))
		p.Shape, p.Material, p.Color = Enum.PartType.Ball, M.Slate, rgb(96, 92, 96)
		p.Size = V3(1, 1, 1) * (i == 1 and 5.4 or 3.2)
		p.CFrame = CF(0, -200, 0)
		p.Parent = m.part
		m.rocks[i] = { p, self:at(m.x + math.cos(a) * d, m.z + math.sin(a) * d) }
	end
	m.part.Parent = self.folder
end
function RUN.Stones(self, m)
	local u = (m.t - m.delay + 0.7) / 0.7
	if u < 0 or m.done then return end
	for i, r in m.rocks do
		local v = math.min(1, u)
		r[1].CFrame = CF(r[2] + V3(46 * (1 - v), 74 * (1 - v * v) + (i == 1 and 1.4 or 0.6) * v, 20 * (1 - v))) * A(v * 7, i, 0)
	end
	if u >= 1 then
		m.done = true
		m.len = m.t + 2.2 -- the stones lie for a moment
		local at = self:at(m.x, m.z)
		Audio.one("crash", at)
		for _, r in m.rocks do self.fx:burst("dust", r[2], V3(0, 1, 0), 26) end
		self.fx:ring(at, rgb(200, 184, 160), m.r * 1.2, 0.5)
		self.shake(at, 0.9)
	end
end

---------------------------------------------------------------- every frame
function FeatFx:step(dt)
	for i = #self.list, 1, -1 do
		local m = self.list[i]
		m.t = m.t + dt
		if m.kind == "Knife" then
			local u = math.min(1, m.t / m.len)
			local at = m.from:Lerp(m.to, u)
			m.part.CFrame = CFrame.lookAt(at, at + (m.to - m.from)) * A(m.t * -30, 0, 0)
			if u >= 1 then
				self.fx:burst("spark", m.to, m.from - m.to, 8)
				m.part:Destroy()
				table.remove(self.list, i)
			end
			continue
		end
		if RUN[m.kind] then RUN[m.kind](self, m, dt) end
		-- before it strikes the ring beats faster and faster; then it burns steadily and dies away
		local wait = m.delay > 0 and m.t < m.delay
		local fade = wait and 0.35 + 0.35 * math.sin(m.t * (10 + 14 * m.t / m.delay)) or math.clamp((m.t - m.len + 0.6) / 0.6, 0, 1) * 0.9 + 0.1
		if m.done then fade = 1 end
		for _, p in m.ring do if p.Name == "Mark" then p.Transparency = fade end end
		if m.t >= m.len then
			for _, p in m.ring do p:Destroy() end
			if m.part then m.part:Destroy() end
			table.remove(self.list, i)
		end
	end
end

function FeatFx:destroy()
	self.folder:Destroy()
	table.clear(self.list)
end

return FeatFx
