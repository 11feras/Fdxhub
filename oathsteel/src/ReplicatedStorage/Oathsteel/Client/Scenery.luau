-- OATHSTEEL: the ring and the hall of the menu as real models: cut stone, arches, five statues, iron and
-- cloth. The file ServerStorage.OathsteelArt.Arena is fetched and unpacked in the background; when all of it
-- is ready show() puts it in the place of the simple stones built by World. The houses, trees and floors of
-- the other maps come the same way from the file Grounds, and piece() hands out copies of them. Engines that
-- cannot make fixed meshes keep the simple stones: there would be too many editable ones.
local Config = require(script.Parent.Parent.Shared.Config)
local Heroes = require(script.Parent.Parent.Shared.Heroes)
local Models = require(script.Parent.Models)
local Tools = Models.Tools
local Codec = require(script.Parent.Parent.Shared.ArtCodec)
local HttpService = game:GetService("HttpService")
local V3, CF, rad = Vector3.new, CFrame.new, math.rad
local M = Enum.Material

local Scenery = {}
Scenery.state = "none" -- loading, ready, shown, failed
Scenery.done = 0 -- share of the work
Scenery.yard = "none" -- the same for the pieces of the other maps: loading, ready, failed

local FLAT = { Floor = true, Seal = true, Sigil = true, Circle = true, Keep = true, KeepLight = true, Cliff = true, Court = true, Terrace = true, Pine = true, PineSnow = true, PineFar = true, PineSnowFar = true, PineFar_leaf = true, PineSnowFar_leaf = true } -- throw no shadow
Scenery.Small = { Grass_leaf = true, Hay_leaf = true, Ivy_leaf = true, Reeds_leaf = true, Lilies_leaf = true } -- small plants: too many for shadows, and left out on weak devices
local FINE = { Rock1 = true, Rock2 = true, Rock3 = true } -- left out on weak devices
local BANNER = {}
for _, f in Heroes.Factions do BANNER[f.id] = Color3.fromRGB(f.color[1], f.color[2], f.color[3]):Lerp(Color3.new(), 0.38) end
local kit, list, looks = {}, nil, {}
local yard = {} -- the pieces of the other maps
local folder, old = nil, {}
local going = 0 -- meshes on their way to the engine

local function finish(p, mat, c)
	if looks[mat] then
		p.Material = mat == "leaf" and M.Grass or M.Slate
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

-- the same pieces, uploaded: they are in the place already (Oathsteel.Models.<file>)
local function owned(file, kit)
	local f = script.Parent.Parent:FindFirstChild("Models")
	f = f and f:FindFirstChild(file)
	local list = f and f:FindFirstChild("List")
	if not list then return nil end
	for _, c in f:GetChildren() do
		if c:IsA("MeshPart") then
			local p = Tools.plain(c:Clone())
			p.Anchored, p.DoubleSided, p.CastShadow = true, false, not FLAT[c.Name] and not Scenery.Small[c.Name]
			kit[c.Name] = { p, c:GetAttribute("Mid"), c.Size }
		elseif c:IsA("SurfaceAppearance") then
			looks[c.Name] = c:Clone()
		end
	end
	return HttpService:JSONDecode(list.Value)
end
-- fetches a file and unpacks its meshes into kit; yields. Returns the head of the file, or nil when there is none
local function load(file, kit)
	local own = owned(file, kit)
	if own then return own end
	local head = Tools.ask(file)
	if not head then return nil end
	local names, size = {}, 0
	for k, info in head.parts do
		names[#names + 1] = k
		size = math.max(size, info.at + info.size)
	end
	table.sort(names)
	local got = Tools.pull(file, { { 0, size } })
	if not got then return nil end
	-- a tint is a hue and how much light reaches the corner
	local colours = {}
	for i, h in head.hues do
		for l = 0, 31 do
			local v = l / 24
			colours[(i - 1) * 32 + l] = Color3.new(math.min(h[1] * v, 1), math.min(h[2] * v, 1), math.min(h[3] * v, 1))
		end
	end
	-- the engine turns up to three meshes at a time into fixed ones, while the next is being unpacked
	local maps, mine, bad = {}, 0, nil
	local function fix(k, em, mid)
		going += 1
		mine += 1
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
			mine -= 1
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
		if kit ~= yard then Scenery.done = i / #names end
	end
	while mine > 0 do task.wait() end
	if bad then error(bad, 0) end
	for k, color in maps do
		k = k:match("^(.+)_color$")
		if k then looks[k] = Tools.surface({ normal = maps[k .. "_normal"], rough = maps[k .. "_rough"] }, color) end
	end
	return head
end
local function drop(kit)
	for _, k in kit do k[1]:Destroy() end
	table.clear(kit)
end

-- starts the work; safe to call often
function Scenery.warm()
	if Scenery.state ~= "none" or Models.Off or Models.Kind == "Simple" then return end
	Scenery.state = "loading"
	task.spawn(function()
		local ok, head = pcall(load, "Arena", kit)
		list = ok and head or nil
		Scenery.state = list and "ready" or "failed"
		if not ok then warn("[Oathsteel] the arena keeps its simple stones: " .. tostring(head)) end
		if list then Scenery.stock() else drop(kit) end
	end)
end
-- the same for the other maps: called by itself after the arena, or at once when such a map is about to open
function Scenery.stock()
	if Scenery.yard ~= "none" or Models.Off or Models.Kind == "Simple" then return end
	Scenery.yard = "loading"
	task.spawn(function()
		local ok, head = pcall(load, "Grounds", yard)
		Scenery.yard = ok and head and "ready" or "failed"
		if not ok then warn("[Oathsteel] the other maps keep their simple pieces: " .. tostring(head)) end
		if Scenery.yard == "failed" then drop(yard) end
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

-- true when piece() has something to give
function Scenery.stocked() return Scenery.yard == "ready" and Models.Kind ~= "Simple" end
local function copy(name, at, size, look)
	local own = Scenery.stocked() and yard[name]
	if not own then return nil end
	size = size or V3(1, 1, 1)
	local p = own[1]:Clone()
	p.Size = own[3] * size
	p.CFrame = at * CF(own[2] * size)
	finish(p, look)
	return p
end
-- a copy of one real piece for the other maps, or nil while there is none. size: a factor for each direction.
-- A plant is made of two: its wood, and its leaves with a sheet of their own; either may be missing
function Scenery.piece(name, at, size)
	return copy(name, at, size, "craft"), looks.leaf and copy(name .. "_leaf", at, size, "leaf") or nil
end
-- true when plants with real leaves can be had
function Scenery.green() return Scenery.stocked() and looks.leaf ~= nil and yard.Grass_leaf ~= nil end

-- weak devices do without the loose stones and the shadows of small things
function Scenery.detail(low)
	Scenery.low = low
	if not folder then return end
	for _, p in folder:GetDescendants() do
		if p:IsA("MeshPart") and FINE[p.Name] then p.Transparency = low and 1 or 0 end
	end
end

return Scenery
