-- OATHSTEEL air: fire, smoke, dust, sparks, snow, petals and fog, and what they leave on the ground. When the place
-- holds our own pictures (Oathsteel.Models.Pictures, painted by art/fx.py) every flame and every puff is a short
-- film; without them the same emitters run with the plain pictures of the engine.
local V3, CF, V2 = Vector3.new, CFrame.new, Vector2.new
local rgb, range = Color3.fromRGB, NumberRange.new
local TEX = "rbxasset://textures/particles/"

local Air = {}

-- the films: how many pictures are on a sheet, and whether they run once, go round, or one is drawn by lot
local SHEET = { Smoke = { "Grid8x8", "OneShot" }, Dust = { "Grid8x8", "OneShot" }, Flame = { "Grid8x8", "Loop", 30 }, Blood = { "Grid4x4", "OneShot" }, Clash = { "Grid4x4", "OneShot" }, Flakes = { "Grid2x2", "Loop", 0 }, Embers = { "Grid2x2", "Loop", 0 }, Leaves = { "Grid2x2", "Loop", 0 }, Petals = { "Grid2x2", "Loop", 0 }, Wisp = { "Grid2x2", "Loop", 0 } }

local function seq(...)
	local list = {}
	for i, k in { ... } do list[i] = NumberSequenceKeypoint.new(k[1], k[2]) end
	return NumberSequence.new(list)
end

local home
-- one of our pictures, or nil where the place has none
function Air.url(name)
	if not home or not home.Parent then
		local m = script.Parent.Parent:FindFirstChild("Models")
		home = m and m:FindFirstChild("Pictures")
	end
	return home and home:GetAttribute(name) or nil
end
-- gives an emitter one of our films; false when there is none
function Air.sheet(e, name)
	local url = Air.url(name)
	if not url then return false end
	e.Texture = url
	e:SetAttribute("Own", true)
	local s = SHEET[name]
	if s then
		e.FlipbookLayout, e.FlipbookMode = Enum.ParticleFlipbookLayout[s[1]], Enum.ParticleFlipbookMode[s[2]]
		if s[3] then e.FlipbookFramerate, e.FlipbookStartRandom = range(s[3]), true end
		-- the pictures melt into each other, where the engine can do that
		if s[3] ~= 0 then pcall(function() e.FlipbookBlendFrames = true end) end
	end
	return true
end

-- a flame over a bed of coals about k studs wide. at: the attachment it hangs on, lifted so that it stands on the coals
function Air.fire(e, k, rate)
	e.Name = "Flame"
	e:SetAttribute("Air", k)
	if Air.sheet(e, "Flame") then
		local at, size = e.Parent, 2.7 * k
		if at and at:IsA("Attachment") and not at:GetAttribute("Lifted") then
			at:SetAttribute("Lifted", true)
			at.WorldCFrame = CF(at.WorldCFrame.Position + V3(0, size * 0.30, 0))
		end
		e.Color = ColorSequence.new(Color3.new(1, 1, 1))
		e.Size, e.Transparency = seq({ 0, size * 0.92 }, { 0.5, size }, { 1, size * 0.94 }), seq({ 0, 1 }, { 0.18, 0.12 }, { 0.72, 0.16 }, { 1, 1 })
		e.Lifetime, e.Rate, e.Speed, e.SpreadAngle = range(1.1, 1.7), 3.4, range(0.15 * k, 0.4 * k), V2(4, 4)
		e.Rotation, e.RotSpeed, e.Orientation = range(0), range(0), Enum.ParticleOrientation.FacingCameraWorldUp
		e.LightEmission, e.LightInfluence, e.Brightness, e.ZOffset = 0.7, 0, 2.2, 0.2
		return
	end
	e.Texture = TEX .. "fire_main.dds"
	e.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(255, 214, 130)), ColorSequenceKeypoint.new(0.4, rgb(255, 122, 36)), ColorSequenceKeypoint.new(1, rgb(120, 24, 10)) })
	e.Size, e.Transparency = seq({ 0, 1.1 * k }, { 0.4, 1.4 * k }, { 1, 0.2 * k }), seq({ 0, 0.45 }, { 0.3, 0.25 }, { 1, 1 })
	e.Lifetime, e.Rate, e.Speed, e.SpreadAngle = range(0.45, 0.85), rate or 18, range(2.2 * k, 3.6 * k), V2(12, 12)
	e.Rotation, e.RotSpeed, e.LightEmission, e.LightInfluence = range(0, 360), range(-60, 60), 0.85, 0
end

-- what rises from it
function Air.smoke(e, k, color)
	e.Name = "Smoke"
	e:SetAttribute("Air", k)
	e.Color = ColorSequence.new(color)
	local own = Air.sheet(e, "Smoke")
	if not own then e.Texture = TEX .. "smoke_main.dds" end
	e.Size = own and seq({ 0, 1.6 * k }, { 0.4, 4.4 * k }, { 1, 8 * k }) or seq({ 0, 1.2 * k }, { 1, 5 * k })
	e.Transparency = own and seq({ 0, 1 }, { 0.12, 0.46 }, { 0.7, 0.62 }, { 1, 1 }) or seq({ 0, 1 }, { 0.2, 0.74 }, { 1, 1 })
	e.Lifetime, e.Rate, e.Speed, e.SpreadAngle = range(3, 5), 5, range(3 * k, 4.4 * k), V2(8, 8)
	e.Rotation, e.RotSpeed, e.Acceleration = range(own and -40 or 0, own and 40 or 360), range(-14, 14), V3(0.8, 0, 0.3)
end

-- glowing ash that drifts over a wide place
function Air.embers(e)
	e.Name = "Drift"
	local own = Air.sheet(e, "Embers")
	if not own then e.Texture = TEX .. "sparkles_main.dds" end
	e.Color = own and ColorSequence.new(Color3.new(1, 1, 1), rgb(255, 150, 90)) or ColorSequence.new(rgb(255, 176, 90), rgb(255, 70, 20))
	e.Size = own and seq({ 0, 0.34 }, { 0.6, 0.26 }, { 1, 0.05 }) or seq({ 0, 0.16 }, { 1, 0.05 })
	e.Lifetime, e.Rate, e.Speed, e.SpreadAngle = range(4, 8), 26, range(1.5, 4), V2(35, 35)
	e.Rotation, e.RotSpeed = range(0, 360), range(-120, 120)
	e.Acceleration, e.LightEmission, e.LightInfluence, e.Brightness = V3(0.8, 0.5, 0.3), 1, 0, own and 2 or 1
end

-- what falls from the sky around the eye: snow, or the petals of the cherry trees
function Air.fall(e, cold)
	local own = Air.sheet(e, cold and "Flakes" or "Petals")
	if not own then e.Texture = TEX .. (cold and "smoke_main.dds" or "sparkles_main.dds") end
	e.Color = ColorSequence.new(own and Color3.new(1, 1, 1) or cold and rgb(244, 248, 255) or rgb(255, 206, 214))
	e.Size = own and NumberSequence.new(cold and 0.30 or 0.34, cold and 0.24 or 0.34) or NumberSequence.new(cold and 0.22 or 0.16)
	e.Transparency = seq({ 0, 1 }, { 0.15, cold and 0.2 or 0 }, { 0.85, cold and 0.3 or 0.1 }, { 1, 1 })
	e.EmissionDirection, e.Lifetime, e.Speed = Enum.NormalId.Bottom, range(4, 6), cold and range(4, 8) or range(1.5, 3)
	e.SpreadAngle, e.Acceleration, e.Rate = V2(24, 24), cold and V3(1.6, 0, 0.8) or V3(0.7, 0, 0.3), cold and 170 or own and 34 or 26
	e.Rotation, e.RotSpeed = range(0, 360), cold and range(-60, 60) or range(-200, 200)
	e.LightEmission, e.LightInfluence = own and 0 or cold and 0 or 0.7, own and 1 or cold and 1 or 0
end

-- shreds of fog, or snow that the wind drives low over the ground
function Air.fog(e, cold)
	local own = Air.sheet(e, "Wisp")
	if not own then e.Texture = TEX .. "smoke_main.dds" end
	e.Color = ColorSequence.new(cold and rgb(236, 242, 252) or rgb(150, 172, 206))
	e.Size = own and NumberSequence.new(13, 24) or NumberSequence.new(6, 10)
	e.Lifetime, e.Rate = own and range(8, 13) or range(5, 8), own and (cold and 6 or 7) or cold and 12 or 9
	e.Transparency = own and seq({ 0, 1 }, { 0.3, cold and 0.84 or 0.8 }, { 0.7, cold and 0.86 or 0.82 }, { 1, 1 }) or seq({ 0, 1 }, { 0.3, cold and 0.9 or 0.92 }, { 0.7, 0.92 }, { 1, 1 })
	e.EmissionDirection, e.Speed, e.SpreadAngle = Enum.NormalId.Right, cold and range(5, 9) or range(0.6, 1.6), V2(12, 12)
	e.Rotation, e.RotSpeed, e.LightInfluence = own and range(-12, 12) or range(0, 360), own and range(-3, 3) or range(-14, 14), 1
	if own then e.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp end
end

-- the fires that were saved with the place, and those that Scenery copies from them
function Air.dress(root)
	if not Air.url("Flame") then return end
	for _, e in root:GetDescendants() do
		if not e:IsA("ParticleEmitter") or e:GetAttribute("Own") then continue end
		local k = e:GetAttribute("Air")
		if e.Name == "Flame" then Air.fire(e, k or 1.7)
		elseif e.Name == "Smoke" then Air.smoke(e, k or 1.2, e.Color.Keypoints[1].Value)
		elseif e.Name == "Drift" then Air.embers(e)
		else continue end
		-- how much of it there is was set for the old pictures (World.quality)
		e:SetAttribute("Base", nil)
	end
end

-- light that falls through a gap: from, to: its two ends; w0, w1: how wide it is there
function Air.shaft(parent, from, to, w0, w1, color, clear)
	local url = Air.url("Shaft")
	if not url then return nil end
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Transparency = "Shaft", true, false, false, false, false, 1
	p.Size, p.CFrame = V3(0.2, 0.2, 0.2), CF((from + to) / 2)
	local a, b, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
	a.Position, b.Position, a.Parent, b.Parent = from - p.Position, to - p.Position, p, p
	beam.Attachment0, beam.Attachment1, beam.Width0, beam.Width1, beam.FaceCamera, beam.Segments = a, b, w0, w1, true, 1
	-- the top of the picture is where the light comes in; a beam lays its pictures lengthwise
	beam.Texture, beam.TextureMode, beam.TextureLength, beam.TextureSpeed = url, Enum.TextureMode.Stretch, 1, 0
	beam.Color, beam.Transparency, beam.LightEmission, beam.LightInfluence = ColorSequence.new(color), NumberSequence.new(clear, 1), 1, 0
	beam.Parent = p
	p.Parent = parent
	return p
end

---------------------------------------------------------------- what stays on the ground
local QUARTERS = { Splat = true }
-- a flat picture on the ground: { part, picture }, or nil where the place has none. It is laid out by Air.lay
function Air.mark(parent, name)
	local url = Air.url(name)
	if not url then return nil end
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Transparency = name, true, false, false, false, false, 1
	local t = Instance.new(QUARTERS[name] and "Texture" or "Decal")
	t.Face, t.Texture, t.Transparency, t.Parent = Enum.NormalId.Top, url, 1, p
	p.Parent = parent
	return { p, t }
end
-- turn: where its top points; wide, long: studs; n: which of the four pictures of a sheet
function Air.lay(m, x, y, z, turn, wide, long, n)
	local p, t = m[1], m[2]
	p.Size, p.CFrame = V3(wide, 0.05, long), CF(x, y, z) * CFrame.Angles(0, turn, 0)
	if t:IsA("Texture") then
		t.StudsPerTileU, t.StudsPerTileV = wide * 2, long * 2
		t.OffsetStudsU, t.OffsetStudsV = (n or 0) % 2 * wide, (n or 0) // 2 * long
	end
end

return Air
