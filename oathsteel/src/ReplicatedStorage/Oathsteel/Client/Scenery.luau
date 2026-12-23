-- OATHSTEEL: the ring and the hall of the menu as real models: cut stone, arches, five statues, iron and
-- cloth. The file ServerStorage.OathsteelArt.Arena is fetched and unpacked in the background; when all of it
-- is ready show() puts it in the place of the simple stones built by World. Engines that cannot make fixed
-- meshes keep the simple stones: there would be too many editable ones.
local Config = require(script.Parent.Parent.Shared.Config)
local Heroes = require(script.Parent.Parent.Shared.Heroes)
local Models = require(script.Parent.Models)
local Tools = Models.Tools
local Codec = require(script.Parent.Parent.Shared.ArtCodec)
local V3, CF, rad = Vector3.new, CFrame.new, math.rad
local M = Enum.Material

local Scenery = {}
Scenery.state = "none" -- loading, ready, shown, failed
Scenery.done = 0 -- share of the work

local FLAT = { Floor = true, Seal = true, Sigil = true, Circle = true, Keep = true, KeepLight = true, Cliff = true } -- throw no shadow
local FINE = { Rock1 = true, Rock2 = true, Rock3 = true } -- left out on weak devices
local BANNER = {}
for _, f in Heroes.Factions do BANNER[f.id] = Color3.fromRGB(f.color[1], f.color[2], f.color[3]):Lerp(Color3.new(), 0.38) end
local kit, list, looks = {}, nil, {}
local folder, old = nil, {}

local function finish(p, mat, c)
	if mat == "stone" or mat == "pave" then
		p.Material = M.Slate
		looks[mat]:Clone().Parent = p
	elseif mat == "bronze" then
		p.Material, p.Color, p.Reflectance = M.Metal, c == "gold" and Color3.fromRGB(214, 168, 88) or Color3.fromRGB(126, 95, 55), 0.06
	elseif mat == "iron" then
		p.Material, p.Color = M.Metal, Color3.fromRGB(56, 52, 52)
	elseif mat == "cloth" then
		p.Material, p.DoubleSided = M.Fabric, true
		p.Color = BANNER[c] or Color3.fromRGB(110, 30, 28)
	else
		p.Material, p.Color = M.Neon, Color3.fromRGB(255, 160, 80)
	end
end

-- fetches and unpacks everything; yields. Returns true when the models can be shown
local function load()
	local head = Tools.ask("Arena")
	if not head then return false end
	local names, size = {}, 0
	for k, info in head.parts do
		names[#names + 1] = k
		size = math.max(size, info.at + info.size)
	end
	table.sort(names)
	local got = Tools.pull("Arena", { { 0, size } })
	if not got then return false end
	-- a tint is a hue and how much light reaches the corner
	local colours = {}
	for i, h in head.hues do
		for l = 0, 31 do
			local v = l / 24
			colours[(i - 1) * 32 + l] = Color3.new(math.min(h[1] * v, 1), math.min(h[2] * v, 1), math.min(h[3] * v, 1))
		end
	end
	-- the engine turns up to three meshes at a time into fixed ones, while the next is being unpacked
	local maps, going, bad = {}, 0, nil
	local function fix(k, em, mid)
		going += 1
		task.spawn(function()
			local ok, err = pcall(function()
				local made = Tools.still(em)
				em:Destroy()
				assert(made, "it needs fixed meshes")
				local p = Tools.plain(Tools.solid(made))
				p.Name, p.Anchored, p.DoubleSided, p.CastShadow = k, true, false, not FLAT[k]
				kit[k] = { p, mid, p.Size }
			end)
			if not ok then bad = bad or err end
			going -= 1
		end)
	end
	for i, k in names do
		local info = head.parts[k]
		while going > 2 do task.wait() end
		if bad then break end
		Tools.alone(function()
			local piece = buffer.create(info.size)
			buffer.copy(piece, 0, got[1], info.at, info.size)
			local raw = Tools.unzip(piece, info)
			if info.kind == "mesh" then
				local m = Codec.mesh(raw, info, Tools.rest)
				local mid = (m.lo + m.hi) / 2
				fix(k, Tools.shape(m, m.corners, mid, nil, colours), mid)
			else
				local content, held = Tools.image(raw, info)
				if held then
					held:Destroy()
					error("it needs fixed pictures", 0)
				end
				maps[k] = content
			end
		end)
		Scenery.done = i / #names
	end
	while going > 0 do task.wait() end
	if bad then error(bad, 0) end
	for _, k in { "stone", "pave" } do looks[k] = Tools.surface({ normal = maps[k .. "_normal"], rough = maps[k .. "_rough"] }, maps[k .. "_color"]) end
	list = head
	return true
end

-- starts the work; safe to call often
function Scenery.warm()
	if Scenery.state ~= "none" or Models.Off or Models.Kind == "Simple" then return end
	Scenery.state = "loading"
	task.spawn(function()
		local ok, good = pcall(load)
		Scenery.state = ok and good and "ready" or "failed"
		if not ok then warn("[Oathsteel] the arena keeps its simple stones: " .. tostring(good)) end
		if Scenery.state == "failed" then
			for _, k in kit do k[1]:Destroy() end
			table.clear(kit)
		end
	end)
end

-- true while it may still come
function Scenery.coming() return Scenery.state == "loading" end
-- true when it only has to be put up
function Scenery.waiting() return Scenery.state == "ready" and Models.Kind ~= "Simple" and not Scenery.held end
Scenery.held = false -- another map is open, so the ring stays away

local function hide(model)
	old[#old + 1] = { model, model.Parent }
	model.Parent = nil
end

-- swaps the simple stones for the real ones; quick, but better done behind the curtain
function Scenery.show()
	local world = workspace:FindFirstChild("OathWorld")
	if not Scenery.waiting() or not world then return false end
	local ring, hall = world:FindFirstChild("Causeway"), world:FindFirstChild("OathHall")
	if not ring or not hall then return false end
	folder = Instance.new("Folder")
	folder.Name = "Scenery"
	-- fires, embers and lamps are taken over from the simple arena
	local coal = ring:FindFirstChild("Coal", true)
	for _, d in ring:GetChildren() do if d.Name == "Embers" then d:Clone().Parent = folder end end
	for _, d in hall:GetChildren() do if d.Name == "Lamp" then d:Clone().Parent = folder end end
	for set, places in list.place do
		local m = Instance.new("Model")
		m.Name = set
		for _, p in places do
			local k, scale = kit[p[1]], p[8]
			local at = CF(p[2], p[3], p[4]) * CFrame.fromEulerAnglesYXZ(rad(p[5]), rad(p[6]), rad(p[7]))
			local s = k[1]:Clone()
			if scale ~= 1 then s.Size = k[3] * scale end
			s.CFrame = at * CF(k[2] * scale)
			finish(s, list.look[p[1]], p[9])
			s.Parent = m
			if p[1] == "Brazier" and coal then
				local c = coal:Clone()
				c.CFrame = CF(p[2], p[3] + 3.88 * scale, p[4]) * CFrame.Angles(0, 0, rad(90))
				c.Parent = m
			end
		end
		m.Parent = folder
	end
	hide(ring)
	hide(hall)
	folder.Parent = world
	Scenery.state = "shown"
	Scenery.detail(Scenery.low)
	return true
end

-- back to the simple stones, for the setting
function Scenery.hide()
	if Scenery.state ~= "shown" then return end
	for _, o in old do o[1].Parent = o[2] end
	table.clear(old)
	folder:Destroy()
	folder = nil
	Scenery.state = "ready"
end

-- copies of one real piece for the other maps, or nil while there is none. size: a factor for each direction
local places = {} -- [piece] = { mesh names }, filled when the file of the maps is there
function Scenery.piece(name, at, size, colour)
	local set = places[name]
	if not set or Models.Kind == "Simple" then return nil end
	size = size or V3(1, 1, 1)
	local out = {}
	for i, k in set do
		local own = kit[k]
		local p = own[1]:Clone()
		p.Size = own[3] * size
		p.CFrame = at * CF(own[2] * size)
		finish(p, own[4], colour)
		out[i] = p
	end
	return out
end

-- weak devices do without the loose stones and the shadows of small things
function Scenery.detail(low)
	Scenery.low = low
	if not folder then return end
	for _, p in folder:GetDescendants() do
		if p:IsA("MeshPart") and FINE[p.Name] then p.Transparency = low and 1 or 0 end
	end
end

return Scenery
