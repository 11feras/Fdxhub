-- the hero models from the server's files to moving bones, through the real loader and the real remote
--   lune run art.luau [never|still|broken|uploaded]
-- never: an engine that bends no mesh; still: only editable copies bend; broken: no editable meshes at all
-- uploaded: the place has every model as an uploaded one, and no editable meshes are allowed
local rig = require("./rig")
local how = require("@lune/process").args[1]
local C = "ReplicatedStorage/Oathsteel/Client/"
local l = rig({ art = true, lag = 0.04, jitter = 0.01, w = 1280, h = 720, limit = (how == "broken" or how == "uploaded") and 0 or 8, stiff = how, uploads = how == "uploaded" and require("@lune/serde").decode("json", require("@lune/fs").readFile("shots/models.json")) or nil, allow = how == "broken" and "using the simple ones" })
local V3 = l.roblox.Vector3.new
local Models, Scenery = l.cache[C .. "Models"], l.cache[C .. "Scenery"]
assert(l.run(30, function() return l.core.model ~= nil end), "no hero in the menu")
print("first hero after", l.clock, "asked", l.sent.Art, "most editable objects at once", l.workshop.most)
local function check(r, fine)
	if how == "broken" then assert(not r.apply, "a real model without editable meshes?") return end
	assert(r.apply, r.hero.id .. " is a simple body")
	if how == "never" then
		local n, far = 0, 0
		for _, p in r.model:GetChildren() do
			if p.Name == "Limb" then
				n += 1
				assert(p:IsA("MeshPart") and p:FindFirstChildOfClass("SurfaceAppearance"), "a bare limb")
			end
		end
		assert(n > 30 and n < 90, n .. " limbs")
		for _, w in r.root:GetChildren() do if w.Name == "Limb" then far = math.max(far, w.C0.Position.Magnitude) end end
		assert(far > 2 and far < 9, "limbs are " .. far .. " away")
		return
	end
	-- the light body is one mesh, a hero in full detail is three
	local n, meshes = 0, 0
	for _, body in r.model:GetChildren() do
		if not body:IsA("MeshPart") or body.Name == "canopy" or body.Name == "folded" then continue end
		assert(body:FindFirstChildOfClass("SurfaceAppearance"), "a bare body")
		meshes += 1
		for _, b in body:GetChildren() do
			if b:IsA("Bone") then
				n += 1
				-- where the engine will put the bone must be where the solver wants it
				local weld = r.root:FindFirstChild(body.Name)
				local at = weld.C0 * b.CFrame * b.Transform
				local want = r.w[b.Name].C0
				assert((at.Position - want.Position).Magnitude < 1e-3 and (at.LookVector - want.LookVector).Magnitude < 1e-3, b.Name .. " is not where it should be")
			end
		end
	end
	if fine then assert(meshes == 3 and n == 24, r.hero.id .. ": " .. meshes .. " meshes, " .. n .. " bones in full detail") else assert(meshes == 1 and n == 20, r.hero.id .. ": " .. n .. " bones") end
	for _, k in { "Chest", "Head", "WeapR", "WeapL" } do assert((r.root[k].C0.Position - r.w[k].C0.Position).Magnitude < 1e-3) end
end
check(l.core.model, how == "uploaded")
if how then
	-- the other ways only have to reach a fight and look right there
	l.run(1)
	l.core.menu.sel.map = "Causeway"
	l.press("FIGHT")
	assert(l.run(60, function() return l.core.phase == "fight" end), "the fight did not start")
	l.run(2)
	for _, e in l.core.rigs do check(e.rig, how == "uploaded" and e.hero.id ~= "Quillon") end
	-- the pale figure of a feint stands exactly where the fighter stood, and goes away again
	if how ~= "broken" then
		local e, fx = l.core.rigs[1], l.core.fx
		local function count() local n = 0 for _, p in fx.folder:GetChildren() do if p.Name == "Figure" then n += 1 end end return n end
		l.core.fxOn.feint(l.core, { id = 1 }, e)
		local n = count()
		assert(how == "never" or n > 0, "no figure for a feint")
		for _, p in fx.folder:GetChildren() do
			if p.Name ~= "Figure" then continue end
			for _, b in p:GetChildren() do
				local own
				for _, q in e.rig.model:GetChildren() do if q:IsA("BasePart") and q.CFrame == p.CFrame and q:FindFirstChild(b.Name) then own = q[b.Name] end end
				assert(own and b.Transform == own.Transform, "the figure stands differently at " .. b.Name)
			end
		end
		l.run(1)
		assert(count() == 0, "the figure stays")
	end
	assert(#l.errors == 0, table.concat(l.errors, "\n"))
	assert(Scenery.state == (how == "broken" and "none" or "shown"), "the arena is " .. Scenery.state)
	if how == "uploaded" then
		assert(l.workshop.parts == 0 and l.sent.Art == nil, "models are still made or fetched")
		assert(l.run(20, function() return Scenery.yard ~= "loading" end) and Scenery.stocked(), "the other maps are " .. Scenery.yard)
		assert(l.host:GetDescendants()[1], "no interface")
		for _, h in { "PaperCrane", "Bellwarden" } do
			l.core:display(h, 3)
		end
		local r = Models.build("PaperCrane", 3)
		assert(r and r:FindFirstChild("canopy") and r.Body.Look3, "the umbrella or the look is not there")
		-- the full detail comes and goes, and the pose stays
		local Animator = l.cache[C .. "Animator"]
		local a = Animator.new("PaperCrane", 2, l.workspace, true)
		check(a, true)
		assert(a.model.Upper.Upper2 and a.model:FindFirstChild("canopy") and not a.model:FindFirstChild("Body"), "not the full detail")
		a:update(0.1, { st = l.cache["ReplicatedStorage/Oathsteel/Shared/Config"].State.Idle, t = 0, len = 0, wind = 0, seq = 1, dir = 1, guard = 2, stance = "Open" }, l.roblox.CFrame.new(3, 1, 4))
		a:detail(false)
		check(a)
		assert(a.model:FindFirstChild("Body") and not a.model:FindFirstChild("Upper") and #a.extra.canopy == 2, "the light body did not come back")
		assert(a.extra.canopy[1].RigFade == 0 and a.extra.canopy[2].RigFade == 0 and a.extra.folded[2].RigFade == 1, "the umbrella closed with the change")
		a:detail(true)
		check(a, true)
		a:destroy()
		-- without a device that has it yet, the light body stands in until it is there
		l.slowPictures = 5
		Models.Patience = 1
		local b
		l.spawn(function() b = Animator.new("Wukong", 3, l.workspace, true) end)
		assert(not b and l.run(3, function() return b ~= nil end), "waited too long for the full detail")
		check(b)
		assert(l.run(8, function() return b.model:FindFirstChild("Upper") ~= nil end), "the full detail never came")
		check(b, true)
		b:destroy()
		l.slowPictures = nil
		-- every level of quality shows what it says
		l.core:quality("Low")
		for _, e in l.core.rigs do e.sharp = nil end
		l.run(1)
		for _, e in l.core.rigs do check(e.rig) end
		l.core:quality("Ultra")
		l.run(1)
		for _, e in l.core.rigs do check(e.rig, e.hero.id ~= "Quillon") end
		-- our own pictures: films in every fire, marks that stay on the ground and fade, footprints, leaves on the trees
		local E, core = l.roblox.Enum, l.core
		local fires = 0
		for _, e in l.workspace.OathWorld:GetDescendants() do
			if e:IsA("ParticleEmitter") and (e.Name == "Flame" or e.Name == "Smoke" or e.Name == "Drift") then
				fires += 1
				assert(e:GetAttribute("Own") and e.Texture:find("^rbxassetid://%d") and e.FlipbookLayout ~= E.ParticleFlipbookLayout.None, e.Name .. " burns with the old picture")
			end
		end
		assert(fires >= 24, fires .. " fires")
		for _, kind in { "spark", "ember", "red", "star", "blood", "dust", "fire", "smoke", "blaze", "cinder", "frost", "splinter", "snow", "gold" } do core.fx:burst(kind, V3(0, 1, 0), V3(0, 1, 0), 9) end
		local function marks(name)
			local n, seen = 0, 0
			for _, p in core.fx.folder:GetChildren() do
				if p.Name == name then
					n += 1
					local t = p:FindFirstChildWhichIsA("Decal")
					if t.Transparency < 1 then seen += 1 end
				end
			end
			return n, seen
		end
		for i = 1, 40 do
			core.fx:mark("Crack", V3(i, 0, 0), i, 8, 4)
			core.fx:mark("Splat", V3(i, 0, 3), i, 3, 4, l.roblox.Color3.fromRGB(128, 18, 15), 0.1)
		end
		local cracks, shown = marks("Crack")
		assert(cracks == 10 and shown == 10 and marks("Splat") == 26 and marks("Shade") == 2, "marks: " .. cracks .. " " .. shown .. " " .. marks("Splat") .. " " .. marks("Shade"))
		-- the fight behind the menu may leave some of its own meanwhile
		local more, mark = 0, core.fx.mark
		function core.fx.mark(self, name, ...) if name == "Crack" then more += 1 end return mark(self, name, ...) end
		l.run(5)
		core.fx.mark = nil
		assert(select(2, marks("Crack")) <= more, "the cracks never fade")
		core.fx:ring(V3(0, 0, 0), l.roblox.Color3.new(1, 1, 1), 10, 0.4)
		assert(core.fx.folder.Ring.SurfaceGui.Enabled, "no wave on the ground")
		local Grounds, Maps, Field = l.cache[C .. "Grounds"], l.cache["ReplicatedStorage/Oathsteel/Shared/Maps"], l.cache["ReplicatedStorage/Oathsteel/Shared/Field"]
		for _, w in { { "Moongarden", { Tree_leaf = 5, Bush_leaf = 12, Grass_leaf = 200, Ivy_leaf = 20, Lilies_leaf = 6, Bamboo_leaf = 8, PineFar_leaf = 60 } }, { "Frosthold", { PineSnow_leaf = 6, PineSnowFar_leaf = 10, Hay_leaf = 80 } } } do
			local g = Maps.ground(w[1], "Dominion")
			Grounds.open(w[1], "Dominion", Field.new(g))
			local n = {}
			for _, p in Grounds.set.model:GetDescendants() do
				if p:IsA("MeshPart") then
					n[p.Name] = (n[p.Name] or 0) + 1
					local s = p:FindFirstChildOfClass("SurfaceAppearance")
					if p.Name:find("_leaf$") then assert(s and s.AlphaMode == E.AlphaMode.Transparency and s.Name == "leaf" and p.Transparency == 0, p.Name) else assert(s and s.AlphaMode ~= E.AlphaMode.Transparency, p.Name) end
				end
			end
			for k, least in w[2] do assert((n[k] or 0) >= least, w[1] .. ": " .. tostring(n[k]) .. " " .. k) end
			assert(n.Tree == n.Tree_leaf and n.PineFar == n.PineFar_leaf and n.PineSnow == n.PineSnow_leaf, "a bare trunk")
			-- small plants stay out of the zones and off the ways between them
			local field = Grounds.set.field
			for _, p in Grounds.set.model:GetChildren() do
				if p.Name == "Grass_leaf" or p.Name == "Hay_leaf" then
					for _, z in g.zones do assert((p.CFrame.X - z.x) ^ 2 + (p.CFrame.Z - z.z) ^ 2 > (z.r - 1) ^ 2, "grass in a zone") end
					assert(not field:void(p.CFrame.X, p.CFrame.Z), "grass over the abyss")
				end
			end
			Grounds.detail(true)
			for _, p in Grounds.set.model:GetDescendants() do if p.Name == "Grass_leaf" or p.Name == "Hay_leaf" then assert(p.Transparency == 1, "a weak device draws the grass") end end
			Grounds.detail(false)
			Grounds.close()
		end
		-- a device that cannot keep up goes one step down by itself, but never once the player has chosen
		assert(core.menu.quality == "Ultra" and not core.menu.picked and core.menu:choices().set.look == nil, "not the best picture from the start")
		for _ = 1, 700 do core:pace(1 / 60) end
		assert(core.menu.quality == "Ultra", "stepped down without a reason")
		for _ = 1, 250 do core:pace(1 / 15) end
		assert(core.menu.quality == "High" and core.low == false and core.toast.card, "did not step down")
		core.menu.picked = true
		for _ = 1, 500 do core:pace(1 / 15) end
		assert(core.menu.quality == "High" and core.menu:choices().set.look == "High", "took a chosen level away")
	end
	print("art ok", how, "parts", l.workshop.parts, "open", l.workshop.open, "most", l.workshop.most, "after", l.clock)
	return
end
-- the arena arrives behind the curtain and takes the place of the simple stones
assert(l.run(30, function() return not l.core.curtain.shut end), "the curtain stays shut")
print("first look after", l.clock, "arena", Scenery.state)
assert(Scenery.state == "shown", "the arena is " .. Scenery.state)
do
	local world = l.workspace.OathWorld
	assert(not world:FindFirstChild("Causeway") and not world:FindFirstChild("OathHall"), "the simple stones are still there")
	local count, fires, bare = {}, 0, 0
	for _, d in world.Scenery:GetDescendants() do
		if d:IsA("MeshPart") then
			count[d.Name] = (count[d.Name] or 0) + 1
			assert(d.Anchored and not d.CanCollide and not d.CanQuery, d.Name .. " is in the way")
			if d.Material == l.roblox.Enum.Material.Slate and not d:FindFirstChildOfClass("SurfaceAppearance") then bare += 1 end
			local at = d.CFrame.Position
			if d.Name:find("^Bay") or d.Name == "Pier" then assert(V3(at.X, 0, at.Z).Magnitude > 41 or at.Z > 380, d.Name .. " stands in the ring") end
		elseif d.Name == "Coal" then
			fires += 1
			assert(d:FindFirstChildOfClass("PointLight") and d.CFrame.Y > 3 and d.CFrame.Y < 5, "a fire without light")
		end
	end
	assert(count.Floor == 8 and count.Pier == 16 and count.StatueCrown == 2 and fires == 12 and bare == 0, "stones are missing: " .. tostring(count.Floor) .. " " .. tostring(count.Pier) .. " " .. tostring(count.StatueCrown) .. " " .. fires)
	assert(world.Scenery:FindFirstChild("Lamp") and world.Scenery:FindFirstChild("Embers"), "the lamps are gone")
	-- the setting brings the simple stones back
	l.core.menu:change("models", "Simple")
	assert(world:FindFirstChild("Causeway") and world:FindFirstChild("OathHall") and not world:FindFirstChild("Scenery"), "the simple stones do not come back")
	l.run(1)
	l.core.menu:change("models", "Auto")
	assert(l.run(20, function() return Scenery.state == "shown" and not l.core.curtain.shut and l.core.shown end), "the arena does not come back")
	-- the pieces of the other maps come next; every map stands with them and leaves nothing behind
	assert(l.run(60, function() return Scenery.yard ~= "loading" end) and Scenery.stocked(), "the other maps are " .. Scenery.yard)
	assert(l.workshop.open == 0, l.workshop.open .. " editable objects stay open")
	print("other maps after", l.clock, "most editable objects", l.workshop.most)
	local Grounds, Maps, Field = l.cache[C .. "Grounds"], l.cache["ReplicatedStorage/Oathsteel/Shared/Maps"], l.cache["ReplicatedStorage/Oathsteel/Shared/Field"]
	for _, q in { { "Frosthold", "Dominion", "Longhouse Hall Tower Palisade Runestone Crates Sled Barricade Logs BridgeWood Dais Standard PineSnow" }, { "Frosthold", "Duel", "Palisade Runestone Crates Logs PineSnow" }, { "Moongarden", "Dominion", "Temple Pavilion GardenWall Lantern Tree Court Dais Standard Pine" }, { "Moongarden", "Duel", "Terrace Railing Lantern Temple" } } do
		Grounds.open(q[1], q[2], Field.new(Maps.ground(q[1], q[2])))
		assert(not world:FindFirstChild("Scenery"):FindFirstChild("ring") and world:FindFirstChild("Ground"), "the ring stands in " .. q[1])
		local got = {}
		for _, d in world.Ground:GetDescendants() do
			if d:IsA("MeshPart") then
				got[d.Name] = (got[d.Name] or 0) + 1
				assert(d.Anchored and not d.CanCollide and not d.CanQuery and d:FindFirstChildOfClass("SurfaceAppearance"), d.Name .. " is not finished")
			end
		end
		for name in q[3]:gmatch("%a+") do assert(got[name], name .. " is missing in " .. q[1] .. " " .. q[2]) end
	end
	Grounds.close()
	assert(world.Scenery:FindFirstChild("ring") and not world:FindFirstChild("Ground"), "the ring does not come back")
	assert(#world:GetChildren() == 1, "leftovers in the world")
end
local m
for _, o in l.workshop.meshes do if #o.bones > 0 then m = o break end end
print("mesh", #m.v, "vertices", m.f, "triangles", m.skinned, "skinned", "images", #l.workshop.images)
assert(m.skinned == #m.v)
-- another skin of the same hero needs one picture more, nothing else
local parts, images, looks = l.workshop.parts, #l.workshop.images, l.workshop.looks
l.core:display(l.core.modelId, 2)
assert(l.run(10, function() return l.core.modelSkin == 2 and l.core.shown end))
assert(l.workshop.parts == parts and #l.workshop.images == images + 1 and l.workshop.looks == looks + 1, "a new skin rebuilt the hero")
-- quick browsing: only the last choice is shown
for _, h in { "Bellwarden", "PaperCrane", "Wukong", "PaperCrane" } do l.core:display(h, 1) l.run(0.05) end
assert(l.run(30, function() return l.core.shown end), "browsing got stuck")
assert(l.core.model.hero.id == "PaperCrane")
check(l.core.model)
local r = l.core.model
assert(r.extra.canopy and r.extra.folded, "the umbrella is not there")
l.run(0.2)
assert(r.extra.canopy[1].RigFade == 1 and r.extra.folded[1].RigFade == 0, "the umbrella is open in the menu")
print("open editable objects", l.workshop.open)
-- the server only answers sensible questions
local Store = l.cache["ServerScriptService/OathsteelServer/ArtStore"]
local head = Store.answer(l.me, "Wukong")
for _, q in { { "Nobody" }, { 5 }, { "Wukong", -1, 10 }, { "Wukong", 0, 1e9 }, { "Wukong", 0.5, 10 }, { "Wukong", "x", 10 }, { "Wukong", 0, 0 }, { "Wukong", 1e8, 10 }, { "Wukong", 0 / 0, 10 }, { "Wukong", 0, 0 / 0 } } do
	assert(Store.answer(l.me, table.unpack(q)) == nil, "answered nonsense")
end
assert(head.parts.mesh and buffer.len(Store.answer(l.me, "Wukong", 0, 100)) == 100)
local no = 0
for _ = 1, 200 do if Store.answer(l.me, "Wukong", 0, 1) == false then no += 1 end end
assert(no > 100, "no limit on requests")
l.run(3)
-- a duel with both heroes as models
l.core.menu.sel.map = "Causeway"
l.press("FIGHT")
assert(l.run(40, function() return l.core.phase == "fight" end), "the fight did not start")
for _, e in l.core.rigs do check(e.rig) end
l.run(2)
for _, e in l.core.rigs do check(e.rig) end
local pics = 0
for _, d in l.host:GetDescendants() do if d:GetAttribute("Pic") then pics += 1 assert(d:GetAttribute("Fixed"), "the picture " .. d:GetAttribute("Pic") .. " is still editable") end end
assert(pics > 3 and l.workshop.open == 0, pics .. " pictures, " .. l.workshop.open .. " editable objects open in the duel")
print("duel after", l.clock, "most editable objects", l.workshop.most, "asked", l.sent.Art)
-- forced to share the frame at every step, two at once
Models.clear()
Models.Budget = -1
local done = 0
for _, h in { "Bellwarden", "Wukong" } do l.spawn(function() assert(Models.build(h, 1)) done += 1 end) end
assert(l.run(400, function() return done == 2 end), "sharing frames got stuck")
assert(#l.errors == 0, table.concat(l.errors, "\n"))
assert(#l.warns == 0, table.concat(l.warns, "\n"))
print("art ok")
