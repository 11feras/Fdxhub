-- OATHSTEEL client: turns server snapshots and events into living fighters, camera, sound and HUD.
-- Your own fighter answers at once through Predict; every hit, block and result comes from the server.
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Shared = script.Parent.Parent.Shared
local Config = require(Shared.Config)
local Heroes = require(Shared.Heroes)
local Codec = require(Shared.NetCodec)
local Field = require(Shared.Field)
local Maps = require(Shared.Maps)
local Feats = require(Shared.Feats)
local War = require(Shared.War)
local Rules = {}
for name in Config.Big do Rules[name] = require(Shared[name]) end
local Story = require(Shared.Story)
local Drills = require(Shared.Drills)
local Forge = require(script.Parent.MeshForge)
local Builder = require(script.Parent.HeroBuilder)
local Models = require(script.Parent.Models)
local Scenery = require(script.Parent.Scenery)
local Sprites = require(script.Parent.Sprites)
local Animator = require(script.Parent.Animator)
local World = require(script.Parent.World)
local Grounds = require(script.Parent.Grounds)
local Loose = require(script.Parent.Loose)
local Dressing = require(script.Parent.Dressing)
local Soldiers = require(script.Parent.Soldiers)
local FeatFx = require(script.Parent.FeatFx)
local Front = require(script.Parent.Front)
local Things = require(script.Parent.Things)
local Audio = require(script.Parent.AudioKit)
local Effects = require(script.Parent.Effects)
local CameraRig = require(script.Parent.CameraRig)
local InputKit = require(script.Parent.InputKit)
local Predict = require(script.Parent.Predict)
local Hud = require(script.Parent.Hud)
local Menu = require(script.Parent.Menu)
local Pause = require(script.Parent.Pause)
local ArenaBar = require(script.Parent.ArenaBar)
local Practice = require(Shared.Practice)
local Ui = require(script.Parent.UiKit)
local Glyph = require(script.Parent.Glyph)
local Focus = require(script.Parent.Focus)
local Curtain = require(script.Parent.Curtain)
local Haptics = require(script.Parent.Haptics)
local Toast = require(script.Parent.Toast)
local V3, CF, S = Vector3.new, CFrame.new, Config.State
local FloorY = Config.Arena.FloorY + 0.12
local DELAY = 0.075 -- others are shown this far in the past so motion stays smooth
local NEAR = 18 -- in a big battle nobody further away than this is faced without being asked for
local BANNER = {}
for _, f in Heroes.Factions do BANNER[f.id] = Color3.fromRGB(table.unpack(f.color)) end

local Core = {}
Core.__index = Core

-- env: send = {lobby, intent, move}, camera, touch, parent, audioParent
function Core.start(env)
	Ui.touch = env.touch
	local self = setmetatable({
		env = env, state = "menu", clock = 0, wall = 0, snaps = {}, rigs = {}, now = os.clock, sendAt = 0, beats = {}, inbox = {}, want = 0, rtt = 0.08, pingAt = 0,
		n = 0, echo = {}, aimT = -9, profile = { story = 0, wins = 0, losses = 0 },
	}, Core)
	Forge.Segments, Models.Half = Config.Quality[Config.Look].Segments, false
	self.shutAt = 0
	self.curtain = Curtain.new()
	Audio.start(env.audioParent)
	Haptics.start(env.parent)
	task.spawn(Sprites.warm)
	Ui.onHover = function() Audio.ui("hover") end
	self.folder = Instance.new("Folder")
	self.folder.Name = "OathActors"
	self.folder.Parent = env.parent
	self.fx = Effects.new(env.parent)
	self.cam = CameraRig.new(env.camera)
	self.toast = Toast.new()
	self.input = InputKit.new({
		act = function(a) return self:press(a) end,
		guard = function(d)
			if self.phase ~= "fight" then return end
			env.send.intent("guard", d)
			self.pred:guard(d)
			Audio.ui("guard")
		end,
		lock = function(on) self:aimAt(on and self:choose() or nil) end,
		target = function() self:nextFoe() end,
		feat = function(n) self:feat(n) end,
		pause = function(force) self:pause(force) end,
		ui = function(what, v) self:navigate(what, v) end,
		device = function(d) self:device(d) end,
		pad = function(on) self:pad(on) end,
	}, env.touch)
	self.hud = Hud.new(env.touch)
	self.hud.onPause = function() self:pause() end
	self.hud.onTick = function() Audio.ui("tick") end
	self.menu = Menu.new({
		play = function(r) self:play(r) end,
		cancel = function() self.waitUntil = nil env.send.lobby("leave") end,
		hero = function(id, skin) self:display(id, skin) self:remember() end,
		show = function(id, skin) self:display(id, skin) end,
		perform = function(move, stance) self:perform(move, stance) end,
		quality = function(q) self:quality(q) self:remember() end,
		set = function(name, v) self:apply(name, v) self:remember() end,
	}, env.touch)
	self.panel = Pause.new({
		close = function() Audio.ui("click") self:resume() end,
		leave = function() Audio.ui("click") env.send.lobby("leave") end,
		get = function() return self.menu.set end,
		hints = function(on) Audio.ui("click") self.menu:change("hints", on) end,
		change = function(name, v) self.menu:change(name, v) end,
		-- the training arena: new orders for the partner, everybody back to the start, another hero for one side
		rules = function() self:order() end,
		again = function() env.send.lobby("again") end,
		swap = function(who, id) self:swap(who, id) end,
		-- sent once the dial settles, or when the menu closes
		strength = function(n) Audio.ui("click") self.menu:change("strength", n) self.dialAt = self.wall + 0.25 end,
	})
	pcall(function() GuiService.MenuOpened:Connect(function() self:pause(true) end) end)
	pcall(function() UserInputService.WindowFocusReleased:Connect(function() self:pause(true) end) end)
	self:device(self.input.device)
	for k, v in self.menu.set do self:apply(k, v) end
	self:quality(self.menu.quality)
	self:toMenu()
	env.send.lobby("hello")
	return self
end

-- darkens the screen; hold = wait until it is dark
function Core:dark(time, hold)
	self.shutAt = self.clock
	self.curtain:close(time, hold)
	if hold then Scenery.show() end
end
-- the player picked up a pad, the mouse or touched the screen: every sign on the screen follows
function Core:device(d)
	if not self.menu then return end -- the input module reports its first device before the rest exists
	self.hud:use(d)
	if self.front then self.front:use(d) end
	self.menu:use(d)
	if self.panel.on then self.panel:draw() end
end
-- a controller was connected or lost: a card says so and shows which kind it is
function Core:pad(on)
	-- the engine names the buttons a moment after the pad appears
	task.delay(on and 0.25 or 0, function()
		if on then
			self.padKind = Glyph.pad()
			self:device(self.input.device)
			Haptics.play("cue")
		end
		Audio.ui(on and "ready" or "page")
		self.toast:pad(self.padKind or Glyph.pad(), on)
	end)
end
-- one setting changed or was loaded
function Core:apply(name, v)
	if name == "Music" then Audio.musicLevel(v)
	elseif name == "Sfx" or name == "Voice" then Audio.volume(name, v)
	elseif name == "sens" then self.input.sens = v
	elseif name == "lock" then self.input.lockMode = v
	elseif name == "rumble" then
		Haptics.level = v
		if v <= 0 then Haptics.stop() end
	elseif name == "dead" then self.input.dead = v
	elseif name == "swift" then self.input.swift = v
	elseif name == "hints" then self.hud.hints = v
	elseif name == "models" then
		if Models.Kind == v then return end
		Models.Kind = v
		if v == "Simple" then Scenery.hide() elseif self.shown then Scenery.warm() end
		self:rebuild()
	elseif name == "icons" then
		Glyph.style = v
		self:device(self.input.device)
	end
end
-- the heroes look different from now on
function Core:rebuild()
	Builder.clearCache()
	Models.clear()
	if self.state == "menu" and self.model then
		local id, skin = self.modelId, self.modelSkin
		self.modelId = nil
		self:display(id, skin)
	end
end
-- a fighter with its body and weapon. Whatever goes wrong with the real model, the simple one still works
local function make(hero, skin, detail)
	local ok, rig = pcall(Animator.new, hero, skin, nil, detail)
	if ok then return rig end
	warn("[Oathsteel] " .. hero .. " could not be built: " .. tostring(rig))
	Models.Off = Models.Off or "failed"
	return Animator.new(hero, skin, nil)
end
-- choices are sent once they settle, not on every tap
function Core:remember()
	if self.profileIn then self.rememberAt = self.wall + 1.2 end
end
function Core:play(r)
	self.request = r
	self.waitUntil = not r.online and self.clock + 9 or nil
	self.env.send.lobby("play", r)
end

function Core:quality(name)
	local q = World.quality(name)
	self.fx.amount = q.Particles
	self.low = name == "Low"
	self.fx.low = self.low
	if self.loose then self.loose.low = self.low end
	Scenery.detail(self.low)
	Grounds.detail(self.low)
	if Forge.Segments ~= q.Segments or Models.Half ~= self.low then
		Forge.Segments, Models.Half = q.Segments, self.low
		self:rebuild()
	elseif self.state == "menu" and self.model then
		self.model:detail(q.Fine > 0)
	end
end
-- Everybody starts with the best picture. Where a fight really stutters, and only while the player has never chosen
-- a level, it goes one step down by itself.
function Core:pace(dt)
	local s = Config.Smooth
	if self.menu.picked or self.state ~= "match" or self.phase ~= "fight" or self.paused or dt > 0.5 then
		self.frames, self.span = 0, 0
		return
	end
	self.frames, self.span = (self.frames or 0) + 1, (self.span or 0) + dt
	if self.span < s.Span then return end
	self.slow = self.frames / self.span < s.Rate and (self.slow or 0) + 1 or 0
	self.frames, self.span = 0, 0
	local down = s.Down[self.menu.quality]
	if self.slow < 2 or not down then return end
	self.slow = 0
	self.menu.quality = down
	self:quality(down)
	self.toast:say("GRAPHICS: " .. Config.Quality[down].En, "For a smooth fight. Change it in SETTINGS")
end
-- the fighters nearest to the camera wear their full detail, the others the light body
function Core:details()
	local q, eye = World.level, self.env.camera and self.env.camera.CFrame.Position
	if not q or not eye or self.clock < (self.detailAt or 0) then return end
	self.detailAt = self.clock + 0.4
	local list = {}
	for i, r in self.rigs do
		-- whoever wears it already keeps it a little longer, so nobody changes back and forth
		local far = (r.pos - eye).Magnitude - (r.sharp and 5 or 0) - (i == self.you and 100 or 0)
		list[#list + 1] = { r, far }
	end
	table.sort(list, function(a, b) return a[2] < b[2] end)
	for n, e in list do
		local on = n <= q.Fine and e[2] < q.Reach
		if e[1].sharp ~= on then
			e[1].sharp = on
			e[1].rig:detail(on)
		end
	end
end

---------------------------------------------------------------- menu
-- pad and arrow keys while no fight is going on
function Core:navigate(what, v)
	if self.panel.on then
		if what == "move" then if Focus.move(v) then Audio.ui("hover") end
		elseif what == "pick" then Focus.press()
		elseif what == "back" then if self.panel:back() then Audio.ui("click") else self:resume() end end
	elseif self.state == "menu" and not self.entering and not self.curtain.shut then
		self.menu:ui(what, v)
	end
end
function Core:display(id, skin)
	if self.modelId == id and self.modelSkin == skin then return end
	self.modelId, self.modelSkin = id, skin
	self.want = self.want + 1
	local want = self.want
	-- building may take a moment; the old hero stays on the dais until the new one is ready, and only
	-- the latest choice is kept when someone taps quickly through the list
	task.delay(0.35, function() if self.want == want and not self.shown then self.menu:loading(true) end end)
	self.shown = false
	task.spawn(function()
		local rig = make(id, skin, World.level.Fine > 0)
		if self.want ~= want or self.state ~= "menu" then
			rig:destroy()
			return
		end
		self.shown = true
		self.menu:loading(false)
		Scenery.warm() -- the arena follows as soon as there is somebody to look at
		self.acting = nil
		if self.model then
			self.fx:detach(self.model)
			self.model:destroy()
			self.fx:burst("dust", Config.Stage + V3(0, 1.2, 0), V3(0, 1, 0), 10)
		end
		self.model = rig
		self.modelFrame = CF(Config.Stage + V3(0, 0.95, 0)) * CFrame.Angles(0, math.pi + 0.28, 0)
		rig:update(0, { st = S.Idle, t = 0, len = 0, wind = 0, seq = 0, dir = 1, guard = 1, show = "hero" }, self.modelFrame)
		rig.model.Parent = self.folder
	end)
end
-- the hero in the hall shows one of their moves, or a stance
function Core:perform(name, stance)
	local rig = self.model
	if not rig or self.state ~= "menu" then return end
	local m = name and rig.hero.moves[name]
	self.acts = (self.acts or 0) + 1
	if m then
		if not self.fx.trails[rig] then self.fx:attachTrail(rig) end
		self.acting = { move = m, t = -0.12, seq = self.acts, len = m.t + m.r }
	elseif stance then
		self.acting = { stance = stance, t = 0, seq = self.acts, len = 2.4 }
	end
end
-- how the hero in the hall stands this moment
function Core:posing(dt)
	local a = self.acting
	if a then
		a.t = a.t + dt
		if a.t >= a.len then self.acting, a = nil, nil end
	end
	if a and a.stance then return { st = S.Idle, t = a.t, len = 0, wind = 0, seq = a.seq, dir = 1, guard = 1, stance = a.stance } end
	if a and a.t >= 0 then
		local m = a.move
		if not a.told and a.t >= m.t * 0.92 then
			a.told = true
			local at = self.model:bone("Chest").Position
			self.fx:swish(self.model, m.k == "heavy" and 0.24 or 0.17, (m.burn or m.ub) and Color3.fromRGB(255, 122, 26) or nil)
			Audio.swing(self.model.class, m.k == "heavy", at)
		end
		return { st = S.Attack, t = a.t, len = a.len, wind = m.t, seq = a.seq, dir = m.dir or 3, guard = 3, move = m }
	end
	return { st = S.Idle, t = 0, len = 0, wind = 0, seq = self.acts or 0, dir = 1, guard = 1, show = not a and "hero" or nil }
end
function Core:toMenu()
	self.state = "menu"
	self.ready, self.waitUntil, self.paused = false, nil, false
	self.entering, self.callAt = false, nil
	self.panel:close()
	self:clear()
	self.input:enable(false)
	self.input:pause(false)
	self.hud:close()
	Grounds.close()
	World.mood("menu")
	World.drain(0)
	if self.low then World.quality("Low") end
	self:display(self.menu.sel.hero, self.menu.sel.skin)
	self.cam:cut("menu")
	self.menu:show(true)
	Audio.music("menu")
	Audio.ambience(false)
end

function Core:clear()
	for _, r in self.rigs do
		self.fx:detach(r.rig)
		for _, p in r.shade do p:Destroy() end
		r.rig:destroy()
	end
	table.clear(self.rigs)
	if self.loose then self.loose:destroy() end
	self.loose = nil
	table.clear(self.snaps)
	table.clear(self.beats)
	table.clear(self.echo)
	if self.bar then
		self.bar:destroy()
		self.bar, self.hud.onLayout, self.hud.roof = nil, nil, nil
	end
	if self.big then
		self.input:rest(false)
		self.hud.onLayout, self.hud.roof, self.hud.wall, self.hud.nook = nil, nil, nil, nil
		for _, k in { "front", "troops", "feats", "loot" } do
			if self[k] then self[k]:destroy() end
			self[k] = nil
		end
	end
	self.off, self.cine, self.foe, self.victor, self.pred, self.phase = nil, nil, nil, nil, nil, nil
	self.big, self.dom, self.things, self.field, self.fellAt, self.helped, self.watch = nil, nil, nil, nil, nil, nil, nil
end
-- how high feet stand there
function Core:floor(x, z) return FloorY + (self.field and self.field:height(x, z) or 0) end

---------------------------------------------------------------- pause
-- Against bots the server stops the fight; against people the menu opens on top of a running one.
-- force: open only, never close (the pad was unplugged, the Roblox menu opened, the app lost focus)
function Core:pause(force)
	if self.state ~= "match" or self.entering or self.curtain.shut then return end
	if self.panel.on then
		if not force then self:resume() end
		return
	end
	if force and not self:alone() then return end
	Audio.ui("page")
	self.input:pause(true)
	if self:alone() then self.env.send.lobby("pause", true) end
	local P = self.menu.practice
	self.panel:open({
		solo = self:alone(), bots = self:alone() and self.mode ~= "Training" and self.mode ~= "Arena",
		arena = self.mode == "Arena" and { rules = P.rules, hero = self.menu.sel.hero, foe = P.foe } or nil,
	})
end
function Core:resume()
	if not self.panel.on then return end
	self.panel:close()
	self.input:pause(false)
	self:dialed()
	if self:alone() then self.env.send.lobby("pause", false) end
end
-- the training arena: tells the server and the screen what the partner does from now on
function Core:order()
	local rules = self.menu.practice.rules
	self.env.send.lobby("rules", rules)
	if self.bar then self.bar:set(rules) end
end
function Core:swap(who, id)
	local sel, P = self.menu.sel, self.menu.practice
	if who == "foe" then P.foe, P.foeSkin = id, 1 else
		sel.hero, sel.skin, sel.faction = id, 1, Heroes.ById[id].faction
		self:remember()
	end
	self.input:pause(false)
	self.panel:close()
	self.dialAt = nil
	self:play(self.menu:wish())
end
function Core:dialed()
	if not self.dialAt then return end
	self.dialAt = nil
	self.env.send.lobby("strength", self.menu.set.strength)
end
function Core:alone()
	for i, r in self.roster do if i ~= self.you and not r.bot then return false end end
	return true
end

---------------------------------------------------------------- match flow
local on = {}

function on.pause(self, m)
	self.paused = m.on
	self.off = nil -- the server's clock stood still, so the offset to it is measured again
end
function on.match(self, m)
	self.waitUntil, self.result, self.drill = nil, nil, nil
	local got = os.clock()
	self.entering = true
	self.input:pause(false)
	self.panel:close()
	self:dark(0.22, true)
	self.ready = false -- another match may still be on the screen
	local map, big = Maps.ById[m.map] or Maps.List[1], Config.Big[m.mode]
	local ground = Maps.ground(map.id, m.mode)
	local sides = { mine = {}, foes = {}, map = map.En, mode = m.mode }
	for i, r in m.roster do
		local h = Heroes.ById[r.hero]
		local list = r.team == m.roster[m.you].team and sides.mine or sides.foes
		if r.role then continue end
		table.insert(list, i == m.you and 1 or #list + 1, { hero = h.En, name = r.name, color = BANNER[h.faction], sign = h.faction })
	end
	self.you, self.roster, self.mode = m.you, m.roster, m.mode
	if m.mode == "Training" or m.mode == "Arena" then sides.note = "TRAINING"
	elseif self:alone() then
		local n = self.menu.set.strength
		sides.note = "BOT STRENGTH " .. n .. ": " .. Config.Strength.Names[n]:upper()
	end
	self.curtain:versus(sides)
	self.curtain:say("PREPARING THE FIGHTERS")
	if map.id ~= "Causeway" then Scenery.stock() end
	-- every fighter is built before the arena is shown
	self.want = self.want + 1
	local rigs, left = {}, #m.roster
	for i, r in m.roster do
		task.spawn(function()
			rigs[i] = make(r.hero, r.skin, i == m.you and World.level.Fine > 0 or #m.roster <= World.level.Fine)
			left = left - 1
		end)
	end
	-- alone nobody else has to wait, so the arena may finish too
	local function late()
		if map.id == "Causeway" then return Scenery.coming() end
		return Scenery.yard == "loading"
	end
	while left > 0 or os.clock() - got < 1.7 or self:alone() and late() and os.clock() - got < 14 do task.wait() end
	self:clear()
	self.field, self.big, self.map, self.seen, self.frame = Field.new(ground), big, map, {}, 0
	Grounds.open(map.id, m.mode, self.field)
	Scenery.show()
	self:scatter(map.id)
	if self.model then
		self.fx:detach(self.model)
		self.model:destroy()
		self.model = nil
	end
	self.modelId, self.acting = nil, nil
	self.menu:show(false)
	self.state = "match"
	self.team = m.roster[m.you].team
	self.score = m.score
	local step = self:chapter()
	World.mood(step and Story.Chapters[step.chapter].mood or map.mood)
	if self.low then World.quality("Low") end
	for i, r in m.roster do
		local rig = rigs[i]
		rig.model.Parent = self.folder
		local entry = { rig = rig, hero = Heroes.ById[r.hero], team = r.team, pos = V3(0, FloorY, 0), yaw = 0, last = {}, fall = 0, slot = i, sharp = nil }
		rig.onStep = function(run)
			local soft = Audio.step(entry.pos, run) == "snow"
			if soft and self.loose then
				local f = rig.m.down
				self.loose:print(f and f.at or entry.pos, f and f.yaw or entry.yaw, rig.m.downLeft, rig.scale)
				self.fx:burst("snow", f and f.at or entry.pos, V3(0, 1, 0), run and 4 or 1)
			elseif run then
				self.fx:burst("dust", entry.pos, V3(0, 1, 0), 2)
			end
		end
		rig.onFall = function(at)
			Audio.one("fall", at)
			self.fx:burst("dust", at, V3(0, 1, 0), 12)
		end
		rig.onDrop = function(at) Audio.one("clatter", at) end
		rig.wall = function(x, z, R) return self.field:hold(x, z, R, true) end
		self.fx:attachTrail(rig)
		entry.aura = self.fx:aura(rig)
		entry.shade = self.fx:shadow(rig)
		self.rigs[i] = entry
		Audio.warm(r.hero)
	end
	-- the same ground and the same rules the server plays by
	self.pred = Predict.new(m.roster[m.you].hero, self.team, { field = self.field, sight = big and big.Sight or nil, revives = Config.Modes[m.mode].Size > 1 })
	self.hud:begin(m.roster, m.you, m.mode)
	if m.mode == "Arena" then
		self.bar = ArenaBar.new(self.hud.root, self.hud.layer, {
			turn = function(key, by)
				Audio.ui("click")
				Practice.turn(self.menu.practice.rules, key, by)
				self:order()
			end,
			again = function() Audio.ui("click") self.env.send.lobby("again") end,
		})
		self.menu.practice.rules = Practice.clean(m.rules)
		self.bar:set(self.menu.practice.rules)
		self.hud.onLayout = function()
			self.bar:layout(self.hud.device)
			self.hud.roof = self.bar.bottom
		end
		self.hud.onLayout()
	end
	if big then self:muster(ground) end
	-- the server holds the fight until every screen says this
	self.callAt = self.wall
	if not self:alone() then self.curtain:say("WAITING FOR THE OTHER PLAYERS") end
end
-- what only a big battle needs: points and signs, things to take, the soldiers, the feats on the ground
function Core:muster(ground)
	local function height(x, z) return self.field:height(x, z) end
	local hud = self.hud
	-- the same list the server's rules started with; the snapshots change it
	self.things = Rules[self.mode].lay(ground)
	for _, t in self.things do t.num = t.num or 0 end
	self.loot = Things.new(self.folder, self.things, height, self.team)
	self.pred.sim.reach = function(f) return War.reach(self.big, self.things, self.team, f.x, f.z, f.load) end
	self.front = Front.new(hud.root, hud.layer, {
		roster = self.roster, you = self.you, mode = self.mode, things = self.things, height = height, device = self.input.device, touch = self.env.touch,
		spots = function(rects) self.input:hotspots(rects) end,
	})
	self.front.onReady = function(n)
		if self.phase ~= "fight" then return end
		Audio.ui("ready")
		self.front:call("FEAT READY: " .. Feats.Kinds[self.front.kinds[n]].En, Ui.C.gold)
	end
	hud.onLayout = function()
		if not self.front then return end
		self.front:layout()
		hud.roof, hud.wall, hud.nook = self.front.roof, self.front.wall, self.front.nook
	end
	hud.onLayout()
	self.troops = Soldiers.new(self.folder, height, self.team)
	self.feats = FeatFx.new(self.fx, height, function(at, power)
		local me = self.rigs[self.you]
		local far = me and (me.pos - at).Magnitude or 99
		if far < 40 then self.cam:shake(power * (1 - far / 40)) end
		if power > 0.25 then self.loose:blast(at, 8, power * 2) end
	end)
end
function on.enter(self, m)
	if self.state ~= "match" then return end
	self.callAt = nil
	self.ready = true
	self.off = nil -- the server's clock stood still
	Audio.music(nil) -- the menu theme fades out softly as the fight begins
	Audio.ambience(true)
	self.entering = false
	self.curtain:open(0.5)
	self:intro(m.round, math.max(1.6, m.intro))
end

-- the story step that is being played, if any
function Core:chapter()
	return self.mode == "Story" and self.request and Story.Steps[self.request.story] or nil
end
-- what a big battle is about, in one line, and what to do first
local GOAL = {
	Dominion = "Hold the zones A, B and C. First to " .. Config.Dominion.Goal .. " points", Skirmish = "Bring them down. First to " .. Config.Skirmish.Goal .. " points",
	Elimination = "Nobody comes back. The last team standing wins the round", Tribute = "Carry all three offerings to your shrines",
	Breach = { "Bring the ram through two gates, then kill the commander", "Stop the ram, or keep the commander alive" },
}
local FIRST = {
	Dominion = "Run to a zone and stand in it", Skirmish = "Every fallen enemy counts, most of all when you fight alone",
	Elimination = "Your enemy stands in front of you", Tribute = "The offerings appear in " .. Config.Tribute.First .. " seconds: be there",
	Breach = { "Walk with the ram: it stands still without you", "Cut the ram to pieces, and pour the oil when it stands at the gate" },
}
function Core:intro(round, time)
	self.phase, self.left = "intro", self.big and self.big.TimeLimit or Config.RoundTime
	self.aim, self.aimT, self.foe = nil, -9, nil
	self.cine, self.victor = nil, nil
	self.hud:letterbox(false)
	self.input:hush(false)
	self.cam.introTime = time
	self.input:enable(true)
	if self.panel.on then self.input:pause(true) end
	self.input.free = false
	self.input.guard = 0
	self.input:setGuard(1)
	self.cam:cut(self.big and "march" or round == 1 and "intro" or "duel")
	local step = self:chapter()
	if step then
		self.hud:banner(step.En, ("CHAPTER %d: %s"):format(step.chapter, Story.Chapters[step.chapter].En), Ui.C.gold, time - 1.4)
		self.hud:goal(step.boss and "BOSS" or step.stand and "SURVIVE" or step.friends and "TOGETHER" or "MISSION")
	elseif self.mode == "Training" then
		self.hud:banner("TRAINING", "Follow the card at the top", Ui.C.gold, time - 1.4)
	elseif self.mode == "Arena" then
		self.hud:banner("TRAINING", "The line at the top says what the other one does", Ui.C.gold, 1.6)
	elseif self.big then
		local rounds = Config.Modes[self.mode].Rounds > 1
		self.hud:banner(rounds and round > 1 and "ROUND " .. round or self.map.En, type(GOAL[self.mode]) == "table" and GOAL[self.mode][self.team] or GOAL[self.mode], Ui.C.gold, time - 1.4)
		self.fellAt, self.helped, self.watch = nil, nil, nil
		self.front:round({ [self.team] = self.score[self.team], [3 - self.team] = self.score[3 - self.team] })
	else
		self.hud:banner("ROUND " .. round, round == 1 and "First to three rounds" or nil, nil, time - 1.4)
	end
	Audio.drum(true)
	for _, r in self.rigs do r.fall, r.last, r.struck, r.gone, r.rig.wasExecuted = 0, {}, nil, nil, false end
	if self.big then
		self:after(time - 1.7, function() self:speak(self.you, "intro") end)
	elseif round == 1 and self.mode ~= "Training" and self.mode ~= "Arena" then
		-- both sides speak before the first round
		local foe
		for i, r in self.rigs do if r.team ~= self.team then foe = foe or i end end
		self:after(0.5, function() self:speak(self.you, "intro") end)
		if foe then self:after(2, function() self:speak(foe, "intro") end) end
	end
end

function on.round(self, m)
	self.score = m.score
	self.hud:score(m.score, m.round)
	if self.curtain.shut then Scenery.show() end
	if self.loose then self.loose:mend(Scenery.piece) end
	self:intro(m.round, m.intro)
	self.curtain:open(0.35)
end
function on.fight(self, m)
	self.phase, self.left = "fight", m.time
	self.cam.mode = "duel"
	local step = self:chapter()
	self.hud:banner(step and step.stand and "SURVIVE!" or "FIGHT!", self.big and (type(FIRST[self.mode]) == "table" and FIRST[self.mode][self.team] or FIRST[self.mode]) or step and Story.goal(step) or nil, Ui.C.gold, (self.big or step) and 1.8 or 0.8)
	Audio.drum(true)
	Audio.music("fight")
	-- newcomers keep the list of buttons on the screen; everyone else sees it for a moment
	local p = self.profile
	local green = self.mode == "Training" or self.mode == "Arena" or not p.trained and p.wins + p.losses < 3
	if self.hud.hints and (green or not self.told) then
		self.hud:buttons(true)
		if not green then self:after(12, function() self.hud:buttons(false) end) end
	end
	self.told = true
	self.env.send.intent("guard", self.input.guard)
	self.pred:guard(self.input.guard)
end
local function ending(self, m, final)
	self.phase = "end"
	self.score = m.score
	self.hud:score(m.score)
	self.pred:move(0, 0, false)
	local won, draw = m.winner == self.team, m.winner == 0
	local text = draw and "DRAW" or final and (won and "VICTORY" or "DEFEAT") or (won and "ROUND WON" or "ROUND LOST")
	if self.mode == "Training" then text = "WELL DONE" end
	self.hud:banner(text, nil, (won or self.mode == "Training") and Ui.C.gold or draw and Ui.C.text or Ui.C.red, final and 3.8 or 3.2, true)
	self.result = final and { won = won, draw = draw, score = { m.score[self.team], m.score[3 - self.team] }, mode = self.mode, tally = m.tally, roster = m.tally and self.roster, you = self.you, team = self.team } or nil
	Audio.music(nil)
	Audio.ui((won or self.mode == "Training") and "win" or "lose")
	self:after(1, function() self:honour(m.winner) end)
	-- the screen is dark again just before everyone is moved
	self:after(Config.RoundEndTime - 0.3, function() if self.phase == "end" then self:dark(0.24) end end)
end
-- the camera turns to whoever is still standing
function Core:honour(team)
	if self.phase ~= "end" or team == 0 or self.cine then return end
	local best
	for i, r in self.rigs do
		if r.team == team and (r.last.hp or 0) > 0 and (not best or i == self.you) then best = i end
	end
	if not best then return end
	self.victor = best
	self.cam.side = math.random() < 0.5 and 1 or -1
	self.cam.mode, self.cam.t = "victory", 0
end
function on.roundEnd(self, m) ending(self, m, false) end
function on.result(self, m) ending(self, m, true) end
-- half the health of a boss is gone
function on.rage(self, m)
	local r = self.rigs[m.slot]
	if not r then return end
	self.hud:banner(self.roster[m.slot].name:upper(), "ENRAGED", Ui.C.red, 1.6)
	self:speak(m.slot, "cry")
	self.cam:shake(0.7)
	self.fx:ring(r.pos, Color3.fromRGB(255, 90, 40), 16, 0.7)
	Audio.drum(true)
end
function on.queued(self) self.menu:waiting("SEARCHING...  PRESS TO CANCEL") end
function on.lobby(self, m)
	local r = self.result
	self.result = nil
	if self.state == "match" then self:dark(0.2, true) end
	self:toMenu()
	if r and not (m and m.left) then self.menu:outcome(r, self.request) end
end
function on.swap(self, d)
	local r = self.roster and self.roster[d.slot]
	if self.state == "match" and r then
		r.bot = true
		self.hud:note(r.name:upper() .. " LEFT: A BOT TAKES OVER", Ui.C.gold)
	end
end
function on.drill(self, d)
	local fresh = self.drill ~= d.step
	self.drill = d.step
	self.hud:drill(Drills[d.step], d)
	if d.done >= d.need then
		self.hud:note("GOOD!", Ui.C.green)
		Audio.ui("go")
	elseif not fresh then
		Audio.ui("click")
	end
end
function on.rules(self, rules)
	-- the server's word is the one that counts
	if self.bar then self.menu.practice.rules = rules self.bar:set(rules) end
end
function on.profile(self, p)
	self.profile = p
	local first = not self.profileIn
	self.profileIn = true
	self.menu:profile(p, first)
	if first then
		for k, v in self.menu.set do self:apply(k, v) end
		if p.set.look then
			self.menu.quality, self.menu.picked = p.set.look, true
			self:quality(p.set.look)
		end
		if self.state == "menu" then self:display(p.hero, p.skin) end
	end
end

function Core:handle(name, data)
	if on[name] then
		on[name](self, data)
	elseif name == "fx" and self.state == "match" then
		for _, e in data do
			-- our own swing, dodge or feint was already shown the moment the button went down
			if not (e.id == self.you and self:heard(e.e)) and self:close(e) then self:show(e) end
		end
	end
end
-- in a big battle the blows of others far away are neither seen nor heard; who falls and who rises always counts
local MATTERS = { death = true, revive = true, execute = true, executed = true, help = true, wrath = true }
function Core:close(e)
	if not self.big or MATTERS[e.e] or e.id == self.you or e.by == self.you or e.on == self.you then return true end
	local r, me = self.rigs[e.id], self.rigs[self.watch or self.you]
	return r ~= nil and me ~= nil and (r.pos - me.pos).Magnitude < 70
end
function Core:show(e)
	local h = self.fxOn[e.e]
	if self.bar then
		local mine = (e.e == "start" or e.e == "miss") and e.id == self.you or e.by == self.you
		self.bar:see(e, self.rigs[self.you].hero, mine)
	end
	if h and self.rigs[e.id] then h(self, e, self.rigs[e.id], e.by and self.rigs[e.by], e.on and self.rigs[e.on]) end
end
-- Events are handled strictly in order, one at a time, because entering a match has to wait for the
-- fighters to be built. An error in one event never blocks the ones behind it.
function Core:event(name, data)
	if name == "pong" then
		-- round trip, measured on our own clock; it moves the parry cue earlier
		self.rtt = self.rtt + (math.clamp(self.now() - data, 0, 0.35) - self.rtt) * 0.4
		return
	end
	self.inbox[#self.inbox + 1] = { name, data }
	if self.busy then return end
	self.busy = true
	task.spawn(function()
		while #self.inbox > 0 do
			local e = table.remove(self.inbox, 1)
			local ok, err = xpcall(self.handle, debug.traceback, self, e[1], e[2])
			if not ok then
				warn("[Oathsteel] event " .. tostring(e[1]) .. " failed: " .. tostring(err))
				self.entering = false
			end
		end
		self.busy = false
	end)
end

function Core:after(t, fn)
	self.beats[#self.beats + 1] = { at = self.clock + t, fn = fn }
end
function Core:speak(slot, kind)
	local r = self.rigs[slot]
	if not r or self.big and slot ~= self.you and (r.pos - self.rigs[self.you].pos).Magnitude > 34 then return end
	local line = Audio.say(r.hero.id, kind, r.pos + V3(0, 5, 0))
	self.hud:subtitle(r.hero.En, line, kind == "cry" and 1.3 or 3)
end

---------------------------------------------------------------- your own fighter
-- the stick as a direction in the arena, seen from the camera
function Core:way()
	local m = self.input.move
	local a = CFrame.Angles(0, self.cam.yaw, 0)
	local w = a.RightVector * m.X - a.LookVector * m.Y
	return w.X, w.Z
end
function Core:press(a)
	if a == "open" then
		-- letting go of the full guard counts at any time
		self.env.send.intent("act", a)
		if self.pred then self.pred.sim:press("me", a) end
		return true
	end
	if self.phase ~= "fight" or self.paused or not self.ready then return false end
	self.n = (self.n + 1) % 256
	if a == "dodge" then self.input:readMove() end
	local x, z = self:way()
	if a == "dodge" then
		-- the way the stick points travels with the press, so a side dodge never comes out as a hop back
		self.env.send.intent("act", a, self.n, x, z)
		self.pred:move(x, z, self.input.sprint)
	else
		self.env.send.intent("act", a, self.n)
	end
	self.pred:press(a, self.n)
	return true
end
-- a short word to the player: at the sign over the enemy, or under the points while nobody is faced
function Core:word(text, color)
	if self.front and not self.foe then self.front:call(text, color) else self.hud:note(text, color) end
end
-- calls on feat n (1 to 4)
function Core:feat(n)
	if self.bar and self.phase == "fight" and not self.paused then
		-- in the training these buttons change what the partner does
		if n == 4 then self.env.send.lobby("again")
		else
			Practice.turn(self.menu.practice.rules, n == 2 and "guard" or "act", n == 1 and -1 or 1)
			self:order()
		end
		Audio.ui("click")
		Haptics.play("tap")
		return
	end
	local front = self.front
	if not front or self.phase ~= "fight" or self.paused or not self.ready or self.cine or not front.slots[n] then return end
	if self.pred.f.dead then return end
	if front:ready(n) and self.pred:cast() then
		self.env.send.intent("feat", n)
		Haptics.play("tap")
	else
		self:word(front:ready(n) and "NOT NOW" or front:refuse(n), Ui.C.dim)
		Audio.ui("tick")
	end
end
-- shows what the private copy of the rules says we just did, and remembers it so the server's own
-- message about the same thing stays silent
function Core:own(e)
	local list = self.echo[e.e] or {}
	self.echo[e.e] = list
	list[#list + 1] = self.clock + self.rtt + 0.7
	e.id = self.you
	if e.e == "swing" then self:after(math.min(self.rtt, 0.2), function() if self.state == "match" then self:show(e) end end)
	else self:show(e) end
end
function Core:heard(kind)
	local list = self.echo[kind]
	while list and list[1] do
		if table.remove(list, 1) >= self.clock then return true end
	end
	return false
end

---------------------------------------------------------------- combat events
local fxOn = {}
Core.fxOn = fxOn
local STEEL, FIRE, ICE, WIND = Color3.fromRGB(255, 206, 130), Color3.fromRGB(255, 120, 40), Color3.fromRGB(170, 220, 255), Color3.fromRGB(220, 236, 230)

local function chest(r) return r.pos + V3(0, 3.9, 0) end
local function between(a, b, u) return chest(a):Lerp(chest(b), u or 0.5) end
local function mine(self, e) return e.id == self.you or e.by == self.you or e.on == self.you end
local function moveOf(r, e) return r.hero.moves[r.hero.moveIds[e.move or 0]] end

local WOOD = { Wukong = true } -- a staff knocks where a blade cuts
function fxOn.start(self, e, r)
	local m = moveOf(r, e)
	-- a battle cry on some of the strongest blows, a grunt on the others
	if m and e.ub and mine(self, { id = e.id, on = r.last.target }) and self.clock > (self.cryAt or 0) and math.random() < 0.6 then
		self.cryAt = self.clock + 8
		self:speak(e.id, "cry")
	elseif m and (m.k == "heavy" or e.ub) and math.random() < 0.5 then
		Audio.grunt(r.hero.id, "effort", chest(r))
	end
	-- a thin ring of steel warns that this one cannot be blocked
	if m and (e.ub or m.k == "bash" or m.k == "shot") and e.id ~= self.you and r.last.target == self.you then Audio.one("warn", chest(r)) end
end
function fxOn.swing(self, e, r)
	local m = moveOf(r, e)
	if not m then return end
	local heavy = m.k == "heavy"
	if m.k == "shot" then
		local tip = r.rig:bone(r.rig.pistol and "WeapL" or "WeapR")
		local from = tip.Position + tip.UpVector * 1.4
		local foe = self.rigs[r.last.target or 0]
		local look = CFrame.Angles(0, r.yaw, 0).LookVector
		local to = foe and chest(foe) or from + look * 14
		if r.rig.pistol then
			self.fx:burst("smoke", from, look, 14)
			self.fx:burst("star", from, look, 3)
			self.fx:flash(from, FIRE, 9, 0.16)
			self.fx:streak(from, to, STEEL, 0.12, 0.14)
			Audio.one("shot", from)
			if mine(self, e) then self.cam:shake(0.45) end
		else
			local wind = r.hero.id == "IronFan" or r.hero.id == "Runewife"
			self.fx:streak(from, to, m.burn and FIRE or wind and WIND or STEEL, wind and 0.9 or 0.16, 0.22)
			Audio.one(m.burn and "fire" or "chain", from)
		end
	else
		Audio.swing(r.rig.class, heavy, chest(r))
	end
	self.fx:swish(r.rig, heavy and 0.24 or 0.17, m.burn and FIRE or r.last.ub and Color3.fromRGB(255, 122, 26) or r.hero.faction == "Rime" and ICE or nil)
	if m.aoe then self.fx:ring(r.pos, m.burn and FIRE or STEEL, m.range or 10, 0.4) end
	if m.a == "slam" or m.a == "shieldslam" then
		local at = r.pos + CFrame.Angles(0, r.yaw, 0).LookVector * 4
		self.fx:burst("dust", at, V3(0, 1, 0), 12)
		self.fx:mark("Crack", V3(at.X, self:floor(at.X, at.Z), at.Z), r.yaw, 8.5, 16)
		if self.loose then
			self.loose:blast(at, 6, 0.7)
			self.loose:chips(at, V3(), 8)
		end
		if mine(self, e) then self.cam:shake(0.3) end
	end
end
-- the way a blow travels: forward with the weight behind it, sideways or down with the blade
local function blow(e, v, by)
	local d = v.pos - by.pos
	local along = d.Magnitude > 0.1 and d.Unit or V3()
	return along, V3(-along.Z, 0, along.X) * (e.dir == 2 and 1 or e.dir == 3 and -1 or 0) + V3(0, e.dir == 1 and -0.7 or 0, 0)
end
-- drops on the ground under somebody who was cut
local function stain(self, at, size)
	local d = math.random() * 6.3
	at += V3(math.cos(d), 0, math.sin(d)) * size * 0.2
	self.fx:mark("Splat", V3(at.X, self:floor(at.X, at.Z), at.Z), d, size * (0.8 + 0.4 * math.random()), 16, Color3.fromRGB(128, 18, 15), 0.12)
end
function fxOn.hit(self, e, v, by)
	if not by then return end
	local heavy = e.kind ~= "light"
	v.rig.hitDir = e.dir
	local at = between(v, by, 0.25)
	local dir = chest(v) - chest(by)
	local m = moveOf(by, e)
	if e.kind == "bash" then
		self.fx:burst("dust", at, dir, 8)
		Audio.play("collide", { pos = at, vol = 0.6, rate = 0.85, low = 5, high = -5 })
	else
		self.fx:burst("blood", at, dir, heavy and 16 or 9)
		self.fx:burst("spark", at, dir, heavy and 9 or 5)
		local lean = e.dir == 2 and 0.95 or e.dir == 3 and -0.95 or 0.12
		self.fx:cut(at, dir, lean, heavy and 6.4 or 4, m and m.burn and FIRE or nil)
		if WOOD[by.hero.id] then Audio.thud(heavy, at) else Audio.hurt(heavy, at) end
		if e.dmg > 0 and not e.armored and (heavy or math.random() < 0.35) then stain(self, v.pos + dir * 0.45, heavy and 3.2 or 2) end
	end
	if m and m.burn then self.fx:burst("fire", at, dir, 14) self.fx:flash(at, FIRE, 5, 0.3) Audio.one("fire", at) end
	if v.hero.faction ~= "Rime" and by.hero.faction == "Rime" and heavy then self.fx:burst("frost", at, dir, 12) end
	if e.armored then self.fx:burst("spark", at, -dir, 14) end
	if math.random() < (heavy and 0.8 or 0.35) then Audio.grunt(v.hero.id, "hurt", at) end
	-- the blade stays in what it cut for a moment: that is where the weight comes from
	local stop = e.kind == "bash" and 0.06 or heavy and 0.115 or 0.055
	v.rig:hitstop(stop)
	by.rig:hitstop(stop)
	-- the body gives way to the blow, and the blade is held up by what it cuts
	local along, across = blow(e, v, by)
	local to = along + across * 0.8
	v.struck = { to, e.kind == "bash" and 1.15 or heavy and 1 or 0.6 }
	v.rig:shove(to, e.armored and 0.3 or v.struck[2], e.kind ~= "bash" and e.dir or 1)
	if e.kind ~= "bash" then by.rig:shove(-to, heavy and 0.4 or 0.2, 1, true) end
	if v.gone then v.rig:slain(to, v.struck[2]) end
	if e.id == self.you then
		self.cam:jolt(along + across, heavy and 1 or 0.55)
		self.cam:shake(heavy and 0.5 or 0.26)
		Haptics.play(heavy and "big" or "hit")
		self.hud:hurt(math.clamp(e.dmg / 30, 0.25, 1))
		if e.dmg > 0 then self.hud:pop("-" .. e.dmg, Ui.C.red, at + V3(0, 2.4, 0), heavy) end
	elseif e.by == self.you then
		self.cam:jolt(along * 0.4 + across, heavy and 0.6 or 0.3)
		self.cam:shake(heavy and 0.26 or 0.1)
		if heavy then self.cam:punch(0.4) end
		Haptics.play("tap")
		if e.dmg > 0 then self.hud:pop(tostring(e.dmg), heavy and Ui.C.gold or Ui.C.text, at + V3(0, 2.4, 0), heavy) end
	end
end
function fxOn.block(self, e, v, by)
	if not by then return end
	local at = between(v, by, 0.42) + V3(0, 0.6, 0)
	self.fx:burst("spark", at, chest(by) - chest(v) + V3(0, 1.5, 0), e.heavy and 20 or 12)
	self.fx:flash(at, STEEL, e.heavy and 3.5 or 2, 0.12)
	Audio.block(e.heavy, at, WOOD[by.hero.id] or WOOD[v.hero.id])
	if e.heavy and math.random() < 0.4 then Audio.grunt(v.hero.id, "effort", at) end
	by.rig:hitstop(e.heavy and 0.065 or 0.04)
	v.rig:hitstop(e.heavy and 0.065 or 0.04)
	local along, across = blow(e, v, by)
	v.rig:meet((v.rig.st == S.Idle or v.rig.st == S.Block) and v.last.guard or 1)
	by.rig:bounce()
	v.rig:shove(along + across * 0.7, e.heavy and 1.1 or 0.6, e.dir, true)
	by.rig:shove(-along - across * 0.7, e.heavy and 1 or 0.7, 1, true)
	if mine(self, e) then
		self.cam:shake(e.heavy and 0.2 or 0.1)
		self.cam:jolt(e.id == self.you and chest(v) - chest(by) or chest(by) - chest(v), e.heavy and 0.6 or 0.3)
	end
	if e.id == self.you then
		Haptics.play("block")
		self.hud:note("BLOCKED", Ui.C.text)
	elseif e.by == self.you then
		Haptics.play("tap")
		self.hud:note("THEY BLOCKED: CHANGE SIDE", Ui.C.dim)
	end
end
function fxOn.parry(self, e, v, by)
	if not by then return end
	local at = between(v, by, 0.45) + V3(0, 0.8, 0)
	-- time holds its breath: both stand still, the sparks hang in the air, then everything flies apart
	local hold = mine(self, e) and (e.heavy and 0.12 or 0.15) or 0.08
	self.fx:burst("ember", at, V3(0, 1, 0), 64, hold)
	self.fx:burst("spark", at, chest(by) - chest(v) + V3(0, 1, 0), 30, hold)
	self.fx:burst("star", at, V3(0, 1, 0), 3)
	self.fx:shine(at, 8.5, 0.3)
	self.fx:flash(at, Color3.fromRGB(255, 226, 170), 14, 0.4)
	self.fx:clash(at, Color3.fromRGB(255, 240, 206), 3)
	Audio.parry(at)
	v.rig:hitstop(hold)
	by.rig:hitstop(hold)
	local along, across = blow(e, v, by)
	v.rig:meet(v.last.guard or 1, true)
	v.rig:shove(along, 0.35, 1, true)
	by.rig:shove(-along - across, 0.9, e.dir == 2 and 3 or e.dir == 3 and 2 or 1)
	if mine(self, e) then
		self.cam:shake(0.36)
		self.cam:punch(0.8)
		self.cam:jolt(chest(by) - chest(v), e.id == self.you and 0.7 or -0.8)
		Haptics.play("parry")
	end
	if e.id == self.you and e.by == self.foe then self.hud.sign:flash(Config.Mirror[e.dir]) end
	-- without breath, or into the blaze of a revenge: the attacker goes to the ground
	if e.flat then self.fx:burst("dust", by.pos, V3(0, 1, 0), 14) end
	if e.id == self.you then self.hud:note(e.flat and "PARRY! THEY ARE DOWN" or e.heavy and "PARRY!" or "PARRY! HEAVY IS FREE", Ui.C.gold) elseif e.by == self.you then self.hud:note(e.flat and "THROWN TO THE GROUND" or "YOU WERE PARRIED", Ui.C.red) end
end
function fxOn.deflect(self, e, v, by)
	if not by then return end
	local at = between(v, by)
	-- steel slides along steel: a stream of sparks the way the blow was going, and a breath of stillness
	local hold = mine(self, e) and 0.13 or 0.06
	local along, across = blow(e, v, by)
	self.fx:burst("spark", at, across - along, 34, hold)
	self.fx:burst("ember", at, across + V3(0, 0.6, 0), 30, hold)
	self.fx:shine(at, 6, 0.24)
	self.fx:flash(at, ICE, 9, 0.28)
	self.fx:clash(at, ICE, 3.6)
	v.rig:hitstop(hold)
	by.rig:hitstop(hold)
	if mine(self, e) then
		self.cam:punch(0.6)
		self.cam:shake(0.24)
		Haptics.play("parry")
	end
	Audio.parry(at)
	by.rig:shove(chest(v) - chest(by), 0.7, e.dir)
	if e.id == self.you then
		self.pred.f.deflectT = 0.45 -- the next press is the answer, on our own screen as well
		if e.by == self.foe then self.hud.sign:flash(Config.Mirror[math.max(1, by.last.dir or 1)]) end
		self.hud:note(v.hero.deflect == "grab" and "DEFLECT! SEIZE THEM" or "DEFLECT! STRIKE NOW", Ui.C.blue)
	elseif e.by == self.you then
		self.hud:note("YOU WERE DEFLECTED", Ui.C.red)
	end
end
function fxOn.superior(self, e, v, by)
	if not by then return end
	self.fx:burst("spark", between(v, by), V3(0, 1, 0), 18)
	Audio.block(true, between(v, by))
	by.rig:shove(chest(by) - chest(v), 0.8, 1, true)
	if e.id == self.you then self.hud:note("STRONG BLOCK", Ui.C.gold) end
end
function fxOn.miss(self, e)
	if e.on == self.you then self.hud:note("DODGED", Ui.C.blue) elseif e.id == self.you then self.hud:note("THEY DODGED", Ui.C.dim) end
end
function fxOn.dodge(self, e, r)
	r.rig.dodgeSide = e.side
	Audio.one("dodge", r.pos)
	self.fx:burst("dust", r.pos, V3(0, 1, 0), 4)
end
function fxOn.roll(self, e, r)
	r.rig.rollBack = e.back or false
	Audio.one("roll", r.pos)
	self.fx:burst("dust", r.pos, V3(0, 1, 0), 6)
	self:after(0.4, function() if self.state == "match" then self.fx:burst("dust", r.pos, V3(0, 1, 0), 8) end end)
end
function fxOn.feint(self, e, r)
	Audio.one("feint", chest(r))
	self.fx:figure(r.rig)
	r.pale = self.clock + 0.16
end
-- a heavy that turns into something else on the way
function fxOn.morph(self, e, r) fxOn.feint(self, e, r) end
-- asked for more than an empty chest can give
function fxOn.tired(self, e)
	if e.id ~= self.you then return end
	self.hud:note("OUT OF BREATH", Ui.C.dim)
	Audio.ui("tick")
end
-- the hand of a guardbreak slides off somebody who is striking or still shaken
function fxOn.bounce(self, e, r, _, v)
	local at = v and between(r, v, 0.6) or chest(r)
	Audio.one("break", at)
	self.fx:burst("spark", at, V3(0, 1, 0), 8)
	r.rig:hitstop(0.04)
	if v then r.rig:shove(chest(r) - chest(v), 0.8, 1) end
	if e.id == self.you then self.hud:note("GUARDBREAK FAILED", Ui.C.red) end
end
-- a wide swing caught a friend
function fxOn.graze(self, e, v, by)
	if not by then return end
	local at = between(v, by, 0.25)
	self.fx:burst("spark", at, chest(v) - chest(by), 6)
	Audio.hurt(false, at)
	v.rig:shove(chest(v) - chest(by), 0.35, e.dir or 1)
	if e.by == self.you then self.hud:note("YOU HIT AN ALLY", Ui.C.dim) elseif e.id == self.you then self.hud:hurt(0.25) end
end
fxOn["break"] = function(self, e, v, by)
	if by then self.fx:burst("spark", between(v, by), V3(0, 1, 0), 8) end
	Audio.one("break", chest(v))
	if e.id == self.you then self.hud:note("YOU BROKE FREE", Ui.C.green) elseif e.by == self.you then self.hud:note("THEY BROKE FREE", Ui.C.dim) end
end
-- the guard is broken: the shove lands in the middle of the chest
function fxOn.held(self, e, v, by)
	local at = by and between(v, by, 0.18) or chest(v)
	local to = by and chest(v) - chest(by) or V3(0, 1, 0)
	Audio.one("grab", at)
	Audio.grunt(v.hero.id, "effort", chest(v))
	self.fx:burst("dust", at - V3(0, 0.6, 0), to, 10)
	self.fx:burst("red", at, to + V3(0, 1, 0), 26)
	self.fx:flash(at, Color3.fromRGB(255, 60, 40), 7, 0.4)
	v.rig:hitstop(0.05)
	v.rig:shove(to, 1.2, 1)
	if by then by.rig:hitstop(0.05) end
	if mine(self, e) then
		self.cam:shake(0.3)
		self.cam:jolt(e.by == self.you and to or -to, 0.7)
	end
	if e.by == self.you then
		self.hud:note("GUARD BROKEN", Ui.C.red)
		Haptics.play("block")
	elseif e.id == self.you then
		self.hud:note(e.caught and "THEY HAVE YOU" or "YOUR GUARD IS BROKEN", Ui.C.red)
		Haptics.play("big")
	end
end
fxOn["throw"] = function(self, e, r, by, v)
	Audio.one("throw", chest(r))
	if v then
		self.fx:burst("dust", v.pos, V3(0, 1, 0), 10)
		v.rig:shove(chest(v) - chest(r), 1.1, 1)
		if e.flat then
			-- thrown down for good: he lies there until he has his breath back
			self:after(0.2, function() if self.state == "match" then Audio.one("fall", v.pos) self.fx:burst("dust", v.pos, V3(0, 1, 0), 14) end end)
			if e.id == self.you then self.hud:note("THEY ARE DOWN", Ui.C.gold) elseif e.on == self.you then self.hud:note("THROWN TO THE GROUND", Ui.C.red) end
		end
	end
end
function fxOn.stance(self, e, r) Audio.one("stance", chest(r)) end
function fxOn.wrath(self, e, r)
	self.fx:ring(r.pos, Ui.C.gold, Config.Wrath.Blast, 0.5)
	self.fx:burst("gold", chest(r), V3(0, 1, 0), 40)
	self.fx:burst("dust", r.pos, V3(0, 1, 0), 18)
	self.fx:mark("Crack", V3(r.pos.X, self:floor(r.pos.X, r.pos.Z), r.pos.Z), r.yaw, 12, 18)
	if self.loose then self.loose:blast(r.pos, 11, 0.9) end
	self.fx:flash(chest(r), Color3.fromRGB(255, 190, 90), 10, 0.5)
	Audio.one("wrath", chest(r))
	if not self.big or (r.pos - self.rigs[self.you].pos).Magnitude < 24 then
		self.cam:shake(0.5)
		Haptics.play("big")
	end
	self:speak(e.id, "wrath")
end
function fxOn.wall(self, e, r, _, v)
	Audio.one("wall", r.pos)
	-- not a wall but somebody who stood in the way
	if v then v.rig:shove(chest(v) - chest(r), 1, 1) self.fx:burst("dust", v.pos, V3(0, 1, 0), 8) end
	self.fx:burst("dust", chest(r), V3(0, 1, 0), 14)
	if self.loose and not v then self.loose:chips(chest(r), CFrame.Angles(0, r.yaw, 0).LookVector, 9) end
	r.rig:shove(CFrame.Angles(0, r.yaw, 0).LookVector, 1.3, 1)
	if mine(self, e) then self.cam:shake(0.45) end
end
function fxOn.death(self, e, r, by)
	Audio.grunt(r.hero.id, "die", chest(r))
	if mine(self, e) then
		self.cam:punch(0.9)
		Haptics.play("big")
	end
	if by and e.kind ~= "fall" then
		r.rig:hitstop(0.16)
		by.rig:hitstop(0.2)
		r.rig:slain(chest(r) - chest(by), 0.6) -- the hit itself is told next and says more
	end
	r.gone = true
	if e.kind == "fall" then
		if mine(self, e) then self.hud:note(e.id == self.you and "YOU FELL" or "THROWN OFF THE EDGE", e.id == self.you and Ui.C.red or Ui.C.gold) end
	end
end
function fxOn.execute(self, e, r, _, v)
	if not v then return end
	local style = Animator.finish(r.hero.exec, e.alternate)
	r.exec, v.exec = style, style
	v.rig:slain(chest(v) - chest(r), 0.55)
	-- only the two it is about stop to watch; for everybody else the fight goes on
	local ours = mine(self, e)
	if ours then
		self.cine = { a = e.id, b = e.on, till = self.clock + Config.Combat.ExecuteTime }
		self.cam.side = math.random() < 0.5 and 1 or -1
		self.cam.mode, self.cam.t = "execute", 0
		self.hud:letterbox(true)
		if not self.big then Audio.music(nil) end
	end
	local beats = Animator.ExecBeats[style] or Animator.ExecBeats.cleave
	for i, b in beats do
		self:after(b[1], function()
			local at, dir = between(v, r, 0.25), chest(v) - chest(r)
			local last = i == #beats
			if b[2] == "G" then
				local tip = r.rig:bone("WeapL")
				self.fx:burst("smoke", tip.Position + tip.UpVector, dir, 16)
				self.fx:burst("star", tip.Position + tip.UpVector, dir, 3)
				Audio.one("shot", at)
			end
			if b[2] == "K" or b[2] == "H" or b[2] == "B" then
				Audio.play("collide", { pos = at, vol = 0.7, rate = 0.7, low = 6 })
				self.fx:burst("dust", at, dir, 8)
			else
				Audio.hurt(true, at)
				self.fx:burst("blood", at, dir, last and 24 or 12)
				stain(self, v.pos + dir * 0.6, last and 5 or 3)
				self.fx:swish(r.rig, 0.2)
			end
			if ours then
				self.cam:shake(last and 0.6 or 0.3)
				self.cam:punch(last and 0.8 or 0.35)
				if last then Haptics.play("big") end
			end
			r.rig:hitstop(last and 0.12 or 0.06)
			v.rig:hitstop(last and 0.12 or 0.06)
			Audio.grunt(v.hero.id, last and "die" or "hurt", at)
		end)
	end
	self:after(beats[#beats][1] + 0.35, function() self:speak(e.id, "kill") end)
end
function fxOn.executed(self, e)
	local c = self.cine
	if c and c.a == e.id then self:endCine() end
end
-- somebody kneels down next to a fallen friend
function fxOn.help(self, e, r, _, v)
	Audio.one("help", r.pos)
	if v and e.on == self.you then
		self.helped = e.id
		self.hud:note("HOLD ON: HELP IS HERE", Ui.C.green)
	end
end
-- back in the fight: helped up by a friend, or sent from the yard
local function rise(self, slot, r)
	r.gone, r.struck, r.exec, r.fall, r.rig.wasExecuted = nil, nil, nil, 0, false
	if slot == self.you then self.fellAt, self.helped, self.watch = nil, nil, nil end
end
function fxOn.revive(self, e, r, by)
	rise(self, e.id, r)
	Audio.one("raise", chest(r))
	self.fx:burst("gold", chest(r), V3(0, 1, 0), 20)
	self.fx:ring(r.pos, Ui.C.green, 6, 0.6)
	if self.front then self.front:raised(e.id, e.by) end
	if e.id == self.you then
		self:word("BACK ON YOUR FEET", Ui.C.green)
		Haptics.play("big")
	elseif by and e.by == self.you then
		self:word("FRIEND SAVED", Ui.C.green)
	end
end
function fxOn.dry(self, e, r)
	Audio.one("dry", chest(r))
	if e.id == self.you then self.hud:note(r.hero.stack and "NOT ENOUGH " .. r.hero.stack.En or "NOT NOW", Ui.C.dim) end
end
function fxOn.reload(self, e, r) Audio.one("reload", chest(r)) end

function Core:endCine()
	if not self.cine then return end
	self.cine = nil
	if self.phase ~= "end" then self.cam.mode = "duel" end
	self.hud:letterbox(false)
end

---------------------------------------------------------------- the big battle
local domOn = {}
function domOn.level(self, e)
	if e.id ~= self.you then return end
	Audio.horn("level")
	Haptics.play("cue")
end
function domOn.taken(self, e)
	local ours = e.team == self.team
	self.front:call(ours and e.zone .. " IS OURS" or "THE ENEMY TOOK " .. e.zone, ours and Front.OURS or Front.THEIRS)
	Audio.horn(ours and "taken" or "lost")
end
function domOn.lost(self, e)
	local ours = e.team == self.team
	self.front:call(ours and "WE LOST " .. e.zone or "THEY LOST " .. e.zone, ours and Front.THEIRS or Front.OURS)
	Audio.horn(ours and "lost" or "taken")
end
function domOn.breaking(self, e)
	local ours = e.team == self.team
	self.hud:banner(ours and "WE ARE BREAKING" or "THE ENEMY BREAKS", ours and (self.mode == "Dominion" and "No one comes back. Take a zone to rally!" or "No one comes back. Stay on your feet!") or "They cannot come back. Finish them!", ours and Ui.C.red or Ui.C.gold, 3)
	Audio.horn(ours and "broken" or "breaking")
	Haptics.play("big")
end
function domOn.rally(self, e)
	local ours = e.team == self.team
	self.hud:banner(ours and "WE RALLIED" or "THE ENEMY RALLIED", ours and "Everybody can come back again" or nil, ours and Ui.C.gold or Ui.C.red, 2.4)
	Audio.horn("rally")
end
function domOn.kill(self, e)
	self.front:fell(e)
	if e.id == self.you then self.fellAt, self.watch = self.clock, nil end
end
function domOn.back(self, e, r)
	rise(self, e.id, r)
	r.last = {}
	if e.id == self.you then
		self.cam:cut("duel")
		self.cam.yaw = self.team == 1 and 0 or math.pi
		self:word("BACK IN THE FIGHT", Ui.C.green)
		Haptics.play("cue")
	end
end
function domOn.cull(self, e, r)
	if self:close(e) then Audio.one("cull", r.pos + V3(0, 3, 0)) end
	if e.id == self.you then self.hud:pop("+" .. (e.pts or e.n), Front.OURS, chest(r) + CFrame.Angles(0, r.yaw, 0).LookVector * 4, false) end
end
-- a captain takes more than one blow
function domOn.clang(self, e, r)
	local at = V3(e.x, self:floor(e.x, e.z) + 4.5, e.z)
	if (at - self.rigs[self.you].pos).Magnitude < 70 then
		Audio.one("clang", at)
		self.fx:burst("spark", at, V3(0, 1, 0), 10)
	end
	if e.id == self.you then self.hud:pop(math.ceil(e.left * 100) .. "%", Ui.C.gold, at + V3(0, 2, 0), false) end
end
---------------------------------------------------------------- boosts and offerings
function domOn.ripe(self)
	-- several come at once; one word is enough
	if self.clock < (self.ripeAt or 0) then return end
	self.ripeAt = self.clock + 5
	self.front:call("A BOOST IS READY", Ui.C.gold)
end
function domOn.boost(self, e, r)
	local tone = Things.Tone[e.kind]
	self.fx:ring(r.pos, tone, 6, 0.5)
	self.fx:burst("gold", chest(r), V3(0, 1, 0), 14)
	if self:close(e) then Audio.one("boost", chest(r)) end
	if e.id == self.you then
		self:word(Front.Words[e.kind][1], tone)
		Haptics.play("cue")
	else self.front:took(e.id, "took " .. Front.Words[e.kind][1]:lower()) end
end
function domOn.offerings(self)
	self.front:call("THE OFFERINGS ARE HERE", Ui.C.gold)
	Audio.horn("level")
end
local function ours(self, e) return self.roster[e.id].team == self.team end
function domOn.lifted(self, e, r)
	Audio.one("casket", r.pos)
	if e.id == self.you then self:word("TO YOUR SHRINE: ONE BLOW AND YOU DROP IT", Ui.C.gold)
	else self.front:call(ours(self, e) and "WE CARRY AN OFFERING" or "THEY CARRY AN OFFERING", ours(self, e) and Front.OURS or Front.THEIRS) end
end
function domOn.robbed(self, e, r)
	local us = ours(self, e)
	Audio.one("casket", r.pos)
	Audio.horn(us and "taken" or "lost")
	self.front:call(us and "WE ROBBED A SHRINE" or "OUR SHRINE IS ROBBED", us and Front.OURS or Front.THEIRS)
	self.front:took(e.id, "robbed a shrine")
end
function domOn.dropped(self, e, r)
	Audio.one("casket", r.pos)
	if e.id == self.you then self:word("YOU DROPPED THE OFFERING", Ui.C.orange) end
end
function domOn.offered(self, e, r)
	local us = e.team == self.team
	Audio.one("casket", r.pos)
	Audio.horn(us and "taken" or "lost")
	self.fx:ring(r.pos, Things.Tone[e.kind], 9, 0.7)
	self.front:call((us and "OUR " or "THEIR ") .. Front.Shrines[e.kind] .. " BURNS", us and Front.OURS or Front.THEIRS)
	if e.id == self.you then Haptics.play("big") end
end
function domOn.returned(self) self.front:call("AN OFFERING WENT BACK TO ITS PLACE", Ui.C.gold) end
function domOn.count(self, e)
	local us = e.team == self.team
	self.hud:banner(us and "ALL THREE ARE OURS" or "THEY HAVE ALL THREE", us and "Guard the shrines until the count ends" or "Rob one of their shrines before the count ends!", us and Ui.C.gold or Ui.C.red, 3)
	Audio.horn(us and "breaking" or "broken")
	Haptics.play("big")
end
function domOn.stopped(self, e)
	self.front:call(e.team == self.team and "OUR COUNT IS BROKEN" or "THEIR COUNT IS BROKEN", e.team == self.team and Front.THEIRS or Front.OURS)
end

---------------------------------------------------------------- the siege
function domOn.rammed(self, e)
	local gate = self.things[1 + e.n]
	local at = V3(0, 5, gate.z + 1)
	self.loot:strike()
	-- the trunk needs a moment to get there
	task.delay(0.28, function()
		if self.state ~= "match" or not self.loot then return end
		Audio.one("rammed", at)
		self.fx:burst("dust", at, V3(0, 0.3, 1), 30)
		self.fx:burst("spark", at, V3(0, 0.3, 1), 12)
		local far = (self.rigs[self.you].pos - at).Magnitude
		if far < 60 then self.cam:shake(0.8 * (1 - far / 60)) end
		Grounds.gate(tostring(e.n), e.left > 0.02 and e.left or 1)
	end)
end
function domOn.breached(self, e)
	local us, at = self.team == 1, V3(0, 5, self.things[1 + e.n].z)
	Audio.one("gate", at)
	self.fx:burst("dust", at, V3(0, 1, 0), 60)
	self.cam:shake(1)
	Haptics.play("big")
	Audio.horn(us and "taken" or "lost")
	if e.n == 1 then self.hud:banner("THE FIRST GATE IS DOWN", us and "On to the inner gate" or "Fall back to the inner gate", us and Ui.C.gold or Ui.C.red, 3)
	else self.hud:banner("THE INNER GATE IS DOWN", us and "Kill the commander. " .. e.lives .. " lives are left" or "Stay with the commander. They have " .. e.lives .. " lives", us and Ui.C.gold or Ui.C.red, 3.4) end
end
function domOn.poured(self, e, r)
	self.loot:pour(e.n)
	local at = V3(e.x, self:floor(e.x, e.z), e.z)
	task.delay(Config.Breach.PourAfter, function()
		if self.state ~= "match" or not self.loot then return end
		Audio.one("pour", at)
		self.fx:burst("ember", at + V3(0, 2, 0), V3(0, 1, 0), 40)
		self.fx:ring(at, Color3.fromRGB(255, 122, 40), Config.Breach.PourR, 0.8)
		self.cam:shake(0.2)
	end)
	if ours(self, e) then self.front:took(e.id, "poured the oil")
	elseif (self.rigs[self.you].pos - at).Magnitude < Config.Breach.PourR + 2 then self:word("OUT FROM UNDER THE CAULDRON", Ui.C.orange) end
end
function domOn.bolt(self, e, r)
	local from = self.loot:shoot(e.n, e.x, e.z)
	local to = V3(e.x, self:floor(e.x, e.z) + 4, e.z)
	Audio.one("bolt", from)
	self.fx:streak(from, to, Color3.fromRGB(255, 236, 190), 0.5, 0.25)
	self.fx:burst("dust", to, V3(0, 1, 0), 12)
end
function domOn.volley(self, e)
	self.feats:rain(e.x, e.z, Config.Breach.RainR, e.team == self.team)
	local me = self.rigs[self.you].pos
	if e.team ~= self.team and (me - V3(e.x, me.Y, e.z)).Magnitude < Config.Breach.RainR + 3 then self:word("ARCHERS! GET OUT OF THE RING", Ui.C.orange) end
end
function domOn.chipped(self, e, r)
	local at = V3(e.x, self:floor(e.x, e.z) + 3.4, e.z)
	if (at - self.rigs[self.you].pos).Magnitude < 60 then
		Audio.one("chop", at)
		self.fx:burst("dust", at, V3(0, 1, 0), 6)
	end
	if e.id == self.you then self.hud:pop("RAM " .. math.ceil(e.left * 100) .. "%", Ui.C.gold, at + V3(0, 2, 0), false) end
end
function domOn.guardian(self, e, r)
	self.fx:ring(r.pos, Ui.C.gold, 10, 0.8)
	Audio.horn(ours(self, e) and "level" or "lost")
	if e.id == self.you then self:word("THE STRENGTH OF THE GUARDIAN IS YOURS", Ui.C.gold)
	else self.front:call(ours(self, e) and "WE FELLED THE GUARDIAN" or "THEY FELLED THE GUARDIAN", ours(self, e) and Front.OURS or Front.THEIRS) end
end

function domOn.cast(self, e, r)
	if self:close(e) then Audio.one("cast", chest(r)) end
end
function domOn.feat(self, e, r)
	local to = e.on and self.rigs[e.on]
	self.feats:cast(e, r.pos, to and to.pos, r.team == self.team)
	if e.id == self.you then
		self.front:used(e.n, e.cd)
		self:word(Feats.Kinds[e.feat].En, Ui.C.gold)
	elseif r.team ~= self.team and e.x and self.field then
		local me = self.rigs[self.you].pos
		local k = Feats.Kinds[e.feat]
		if k.delay and k.delay > 0 and (me - V3(e.x, me.Y, e.z)).Magnitude < k.r + 3 then self:word("GET OUT OF THE RING", Ui.C.orange) end
	end
end
-- a feat hurt somebody: a knife, fire, arrows, stones
function domOn.struck(self, e, r)
	local at = chest(r)
	if e.dmg <= 0 then return end
	self.fx:burst("blood", at, V3(0, 1, 0), 8)
	if self:close(e) then Audio.hurt(e.dmg > 20, at) end
	if e.id == self.you then
		self.hud:hurt(math.clamp(e.dmg / 30, 0.25, 1))
		self.hud:pop("-" .. e.dmg, Ui.C.red, at + V3(0, 2.4, 0), e.dmg > 20)
		self.cam:shake(0.3)
		Haptics.play("hit")
	elseif e.by == self.you then
		self.hud:pop(tostring(e.dmg), Ui.C.gold, at + V3(0, 2.4, 0), e.dmg > 20)
	end
end
function on.dom(self, list)
	if self.state ~= "match" or not self.front then return end
	for _, e in list do
		local h = domOn[e.e]
		local r = e.id and self.rigs[e.id]
		if h and (r or not e.id) then h(self, e, r) end
	end
end
-- what the last snapshot says about the field and the soldiers
function Core:report(q)
	self.dom = q
	for i, r in q.things do
		local t = self.things[i]
		if not t then continue end
		t.owner, t.cap, t.contested, t.boosted, t.gone, t.num = r.owner, r.cap, r.contested, r.boosted, r.gone, r.num
		if r.x then t.x, t.z = r.x, r.z end
	end
	if self.mode == "Breach" then
		local posts = {}
		for _, t in self.things do
			if t.kind == "gate" and t.gone and self.field:unbar(t.id) then Grounds.gate(t.id, 0, self.phase == "fight")
			elseif t.kind == "ram" then self.field:shift("ram", t.x, t.z)
			elseif t.post then posts[#posts + 1] = t.gone and { owner = 0, cap = 0 } or t end
		end
		Grounds.zones(posts, self.team)
	end
	self.pred.f.load = q.load[self.you] or nil
	if self.mode == "Dominion" then Grounds.zones(q.things, self.team) end
	if not q.men then return end
	for i, at in self.troops:feed(q.men) do
		if i <= 4 then self.fx:burst("dust", at - V3(0, 2, 0), V3(0, 1, 0), 5) end
	end
end
-- every frame of a big battle. rows as they are shown now
function Core:stepFront(dt, me, rows)
	self.troops:step(dt)
	self.loot:step(dt, self.rigs, self.dom and self.dom.seen, self.you)
	self.feats:step(dt)
	local r = self.rigs[self.you]
	self.dinAt = (self.dinAt or 0) - dt
	if self.dinAt <= 0 then
		local at = self.troops:busy()
		if at then
			self.dinAt = 0.22
			if (at - r.pos).Magnitude < 60 then Audio.one("soldier", at) end
		end
	end
	-- lying on the ground, we look on over the shoulder of a friend
	local lies = me.hp <= 0
	self.input:rest(lies)
	if not lies then self.watch, self.helped = nil, nil
	elseif self.phase == "fight" and not self.cine and self.clock > (self.fellAt or self.clock) + 2.4 then
		local o = self.watch and rows[self.watch]
		if not o or o.hp <= 0 then self.watch = self:friend(self.watch) end
	end
	if self.helped and (not rows[self.helped] or rows[self.helped].st ~= S.Revive) and self.clock > (self.fellAt or 0) + 1 then self.helped = nil end
end
-- the next friend who still stands, after slot `from`
function Core:friend(from)
	local n = #self.roster
	for k = 1, n do
		local i = ((from or self.you) - 1 + k) % n + 1
		local r = self.rigs[i]
		if i ~= self.you and r and r.team == self.team and (r.last.hp or 0) > 0 then return i end
	end
	return nil
end
-- the blow that comes soonest from somebody we do not face, and the side it has to be met on
-- are we in the way of the blow this fighter has begun? It is meant for us, or it is wide enough
function Core:struck(i)
	local sim = self.pred.sim
	local o = sim.f[i]
	return o ~= nil and o.move ~= nil and sim:aims(o, self.pred.f)
end
function Core:flank(rows)
	if #self.roster <= 2 then return nil end
	local P, best = self.pred, nil
	for i, row in rows do
		local r = self.rigs[i]
		if i ~= self.you and i ~= self.foe and r.team ~= self.team and row.st == S.Attack and row.wind > 0 and row.t <= row.wind + 0.03 and (not best or row.wind - row.t < best.rest) then
			local o = P.sim.f[i]
			local move = r.hero.moves[r.hero.moveIds[row.move]]
			if o and move and self:struck(i) then best = { slot = i, dir = P.sim:need(P.f, { id = i, x = o.x, z = o.z, dir = math.max(1, row.dir) }), rest = row.wind - row.t, u = math.clamp((row.t + DELAY + self.rtt) / row.wind, 0, 1), ub = row.ub, body = not Config.directional(move), move = move, winded = row.winded } end
		end
	end
	return best
end

---------------------------------------------------------------- targets
-- whether nothing but air lies between us and that fighter; looked up a few times a second, one after another
function Core:sees(i)
	local seen = self.seen
	if seen[i] == nil or (self.frame + i) % 8 == 0 and seen[-i] ~= self.frame then
		local a, b = self.rigs[self.you].pos, self.rigs[i].pos
		seen[i], seen[-i] = self.field:clear(a.X, a.Z, b.X, b.Z), self.frame
	end
	return seen[i]
end
-- far: only those who stand nearer than this
function Core:foes(far)
	local list = {}
	local me = self.rigs[self.you]
	far = far or self.big and self.big.Sight or nil
	for i, r in self.rigs do
		if r.team ~= self.team and (r.last.hp or 0) > 0 and (not far or (r.pos - me.pos).Magnitude < far and self:sees(i)) then list[#list + 1] = i end
	end
	table.sort(list)
	return list
end
-- slot or nil. The wish counts at once; the server's own answer takes over a moment later.
function Core:aimAt(slot)
	if self.state ~= "match" or not self.ready then return end
	self.aim, self.aimT = slot, self.clock
	self.env.send.intent("lock", slot or 0)
end
-- the enemy in front of the camera, or the nearest one
function Core:choose(far)
	local me = self.rigs[self.you]
	if not me then return nil end
	local look = CFrame.Angles(0, self.cam.yaw, 0).LookVector
	local best, score = nil, math.huge
	for _, i in self:foes(far) do
		local d = self.rigs[i].pos - me.pos
		local far = math.max(d.Magnitude, 0.1)
		local s = far * (1.6 - (d / far):Dot(look))
		if s < score then best, score = i, s end
	end
	return best
end
function Core:nextFoe()
	if self.big and self.rigs[self.you] and (self.rigs[self.you].last.hp or 0) <= 0 then
		if self.watch then self.watch = self:friend(self.watch) end
		return
	end
	local list = self:foes()
	if #list == 0 then return end
	self.input.want = true
	local at = table.find(list, self.foe or 0) or 0
	self:aimAt(list[at % #list + 1])
end
function Core:follow(row)
	local input = self.input
	if self.clock - self.aimT > self.rtt + 0.3 then
		self.aim = row.target > 0 and row.target or nil
		-- the enemy fell and others still stand: turn to the next one
		if input.want and not self.aim and self.phase == "fight" and not self.cine and row.hp > 0 and not row.exec then
			local nxt = self:choose(self.big and NEAR or nil)
			if nxt then self:aimAt(nxt) end
		end
	end
	self.foe = input.want and self.aim or nil
	input.free = self.foe == nil and self.phase == "fight"
end

---------------------------------------------------------------- snapshots
function Core:snapshot(b)
	if self.state ~= "match" or not self.ready then return end
	local time, rows, field = Codec.unpack(b)
	local n = #self.snaps
	if #rows ~= #self.roster or (n > 0 and time <= self.snaps[n].time) then return end -- late or repeated packet
	self.snaps[n + 1] = { time = time, rows = rows }
	if n > 24 then table.remove(self.snaps, 1) end
	if field and self.front then self:report(field) end
	local off = self.now() - time
	-- follow the fastest packet quickly and drift back slowly, so jitter does not move the clock
	self.off = not self.off and off or off < self.off and off or self.off + (off - self.off) * 0.02
	local row = rows[self.you]
	if self.phase == "fight" or self.phase == "end" then
		self.pred:server(row, math.clamp(off - self.off, 0, 0.15), self.rtt)
	else
		self.pred:reset(row.x, row.z, row.yaw)
	end
end

local function turn(a, b, u)
	return a + ((b - a + math.pi) % (2 * math.pi) - math.pi) * u
end
function Core:sample(slot, time)
	local s = self.snaps
	local n = #s
	if n == 0 then return end
	local a, b = s[n], nil
	for i = n, 1, -1 do
		a = s[i]
		if a.time <= time then
			b = s[i + 1]
			break
		end
	end
	local ra, rb = a.rows[slot], b and b.rows[slot]
	if not ra then return end
	local x, z, yaw = ra.x, ra.z, ra.yaw
	if rb and math.abs(rb.x - ra.x) + math.abs(rb.z - ra.z) < 9 then
		local u = math.clamp((time - a.time) / (b.time - a.time), 0, 1)
		x, z, yaw = ra.x + (rb.x - ra.x) * u, ra.z + (rb.z - ra.z) * u, turn(ra.yaw, rb.yaw, u)
	elseif not b and n > 1 and time > a.time then
		-- newest data is slightly old: keep the last motion for a moment
		local p = s[n - 1]
		local rp = p.rows[slot]
		local e = math.min(time - a.time, 0.1) / math.max(a.time - p.time, 0.01)
		if rp and math.abs(ra.x - rp.x) + math.abs(ra.z - rp.z) < 3 then x, z, yaw = ra.x + (ra.x - rp.x) * e, ra.z + (ra.z - rp.z) * e, turn(rp.yaw, ra.yaw, 1 + e) end
	end
	return ra, x, z, yaw, math.max(0, math.min(time - a.time, 0.15))
end

-- what stands around on this map and can be broken; only this screen knows about it
local FLAT = V3(1, 0, 1)
function Core:scatter(id)
	local field = self.field
	local loose = Loose.new(self.folder, function(x, z) return not field:void(x, z) and self:floor(x, z) - 0.1 or nil end, function(...) return field:hold(...) end, self.fx, Audio.one)
	loose.low = self.low
	self.loose = loose
	local look = Dressing.Ground[id]
	loose.soft, loose.rubble = look.soft, look.rubble
	self.fx:ground(look.dust[1], look.dust[2])
	for i, s in Dressing.spots(id, self.mode, field) do
		if not self.low or i % 2 == 0 then loose:stand(s[1], s[2], Scenery.piece) end
	end
	for _, h in Dressing.hung() do loose:hang(table.unpack(h)) end
	if id == "Causeway" then Dressing.ring(loose.folder) end
end

-- a blade that sweeps through a barrel bursts it, and so does a body that is thrown into one
function Core:stir(dt, r, s)
	local loose = self.loose
	if not loose or dt <= 0 then return end
	local at = r.pos
	if r.rig.m.doll then
		local h = r.rig:bone("Hips").Position
		at = V3(h.X, at.Y, h.Z)
	end
	local v = r.felt and (at - r.felt) * FLAT / dt or V3()
	r.felt = at
	if v.Magnitude < 70 then loose:body(at, v, r.rig.m.doll ~= nil or s.st == S.Thrown or s.st == S.Dodge or s.st == S.Roll or s.running and v.Magnitude > 14) end
	if s.st ~= S.Attack or s.t < s.wind - 0.12 or s.t > s.wind + 0.16 then
		r.tip = nil
		return
	end
	local hand = r.rig:bone("WeapR")
	local tip = hand.Position + hand.UpVector * (r.rig.grip.len * r.rig.scale)
	if r.tip then
		local m = s.move
		local heavy = m and m.k ~= "light"
		loose:slash(hand.Position, tip, tip - r.tip, heavy and 1 or 0.5, r.slot * 256 + s.seq)
		-- steel that meets a wall or the ground: sparks, chips and a hard sound, once for every blow
		if r.struck ~= s.seq then
			local low = tip.Y - self:floor(tip.X, tip.Z)
			if self.field:inside(tip.X, tip.Z, low) or low < 0.15 and heavy then
				r.struck = s.seq
				self.fx:burst("spark", tip, r.tip - tip + V3(0, 0.4, 0), 9)
				loose:chips(tip, (r.tip - tip).Magnitude > 0.01 and (r.tip - tip).Unit or V3(0, 1, 0), heavy and 6 or 3)
				Audio.one("stone", tip)
				if r.slot == self.you then self.cam:shake(0.12) end
			end
		end
	end
	r.tip = tip
end

-- one fighter on the screen. s: what the animation needs; row: health, marks and other shared facts
function Core:draw(dt, i, r, s, row)
	-- eyes stay on the enemy
	local foe = self.rigs[i == self.you and self.foe or row.target or 0]
	r.rig.eye = foe and (foe.last.hp or 0) > 0 and foe.pos + V3(0, 5 * foe.rig.scale, 0) or nil
	s.fell = row.fell
	if self.big and i ~= self.you then
		-- those far off or behind us move in fewer, longer steps
		local eye = self.env.camera.CFrame
		local to = r.pos - eye.Position
		local far = to.Magnitude
		r.debt = (r.debt or 0) + dt
		local every = to:Dot(eye.LookVector) < -8 and 4 or far > 110 and 3 or far > 55 and 2 or 1
		if every > 1 and (self.frame + i) % every ~= 0 then return end
		dt, r.debt = math.min(r.debt, 0.1), 0
	end
	r.rig:update(dt, s, CF(r.pos) * CFrame.Angles(0, r.yaw, 0))
	self:stir(dt, r, s)
	self.fx:auraStep(r.aura, row)
	self.fx:ignite(r.rig, s.st == S.Attack and row.ub == true and s.t < s.wind + 0.12)
	local at = r.rig.m.doll and V3(1, 0, 1) * r.rig:bone("Hips").Position + V3(0, r.pos.Y, 0) or r.pos
	self.fx:shadowStep(r.shade, at, self.low, self:floor(at.X, at.Z) - FloorY)
	-- a glow over the whole body can be read at a glance: orange is hyper armour, this blow comes through whatever
	-- you do to him; a short white one means the blow was called off
	local pale = (r.pale or 0) > self.clock and not row.armored
	if (row.armored or pale) and not self.low then
		if not r.rim then
			r.rim = Instance.new("Highlight")
			r.rim.DepthMode, r.rim.Adornee, r.rim.Parent = Enum.HighlightDepthMode.Occluded, r.rig.model, r.rig.model
		end
		if not (r.rim.Enabled and r.tone == pale) then
			r.tone = pale
			r.rim.FillColor = pale and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(255, 128, 30)
			r.rim.OutlineColor = pale and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(255, 196, 110)
			if not pale then
				self.fx:burst("ember", chest(r), V3(0, 1, 0), 12)
				self.fx:flash(chest(r), FIRE, 2.5, 0.3)
			end
		end
		r.rim.FillTransparency = pale and 0.35 or 0.62
		r.rim.Enabled = true
	elseif r.rim then
		r.rim.Enabled = false
	end
end

function Core:stepMatch(dt)
	self.pingAt = self.pingAt - dt
	if self.pingAt <= 0 then
		self.pingAt = 1.5
		self.env.send.lobby("ping", self.now())
	end
	self.input:step(dt)
	if self.paused or not self.off then return end
	local you, P, input = self.you, self.pred, self.input
	self.frame = (self.frame or 0) + 1
	self:details()
	local base = self.now() - self.off
	local rows = {}
	for i, r in self.rigs do
		local row, x, z, yaw, ahead = self:sample(i, i == you and math.huge or base - DELAY)
		if row then
			-- HUD and prediction use the same sampled instant between snapshots.
			if i ~= you and row.st == S.Attack and ahead > 0 then
				row = table.clone(row)
				row.t += ahead
				ahead = 0
			end
			rows[i], r.last = row, row
			if i ~= you then
				local goal = V3(x, self:floor(x, z), z)
				r.pos = (r.pos - goal).Magnitude > 7 and goal or r.pos:Lerp(goal, 1 - math.exp(-28 * dt))
				r.yaw = turn(r.yaw, yaw, 1 - math.exp(-24 * dt))
				P:see(i, r.hero, r.team, r.pos.X, r.pos.Z, row, ahead + DELAY + self.rtt, you)
				if row.fell then
					r.fall = r.fall + dt
					r.pos = V3(r.pos.X, FloorY - 30 * r.fall * r.fall, r.pos.Z)
				else
					r.fall = 0
				end
				self:draw(dt, i, r, {
					st = row.st, t = row.t + ahead, len = row.len, wind = row.wind, seq = row.seq, dir = math.max(1, row.dir), guard = math.max(1, row.guard),
					move = row.move > 0 and r.hero.moves[r.hero.moveIds[row.move]] or nil, stance = row.stance > 0 and r.hero.stanceIds[row.stance] or nil,
					running = row.running, winded = row.winded, execStyle = r.exec, show = i == self.victor and "victory" or nil,
				}, row)
			end
		end
	end
	local row = rows[you]
	if not row then return end
	self:follow(row)

	-- our own fighter: the stick, the guard and the lock work at once; the server confirms them later
	local f, r = P.f, self.rigs[you]
	local wx, wz = self:way()
	if self.phase ~= "intro" then
		if self.phase == "fight" then P:move(wx, wz, input.sprint) end
		P:lock(self.foe)
		for _, e in P:step(dt) do self:own(e) end
	end
	local goal = V3(f.x, self:floor(f.x, f.z), f.z)
	r.pos = (r.pos - goal).Magnitude > 7 and goal or r.pos:Lerp(goal, 1 - math.exp(-34 * dt))
	r.yaw = turn(r.yaw, f.yaw, 1 - math.exp(-30 * dt))
	if row.fell then
		r.fall = r.fall + dt
		r.pos = V3(f.x, FloorY - 30 * r.fall * r.fall, f.z)
	else
		r.fall = 0
	end
	self:draw(dt, you, r, {
		st = f.st, t = P:shown(self.rtt), len = f.len, wind = f.wind, seq = f.seq, dir = f.dir or 1, guard = math.max(1, input.guard), move = f.move,
		stance = f.stance and r.hero.stanceIds[f.stance.index] or nil, running = f.running, winded = row.winded, execStyle = r.exec, show = you == self.victor and "victory" or nil,
	}, row)
	-- what the screen says about us: the server's facts, our own newest state
	local me = setmetatable({ st = f.st, t = f.t, len = f.len, guard = input.guard, stance = f.stance and f.stance.index or 0 }, { __index = row })
	rows[you] = me

	if self.phase == "fight" and not self.cine then self.left = math.max(0, self.left - dt) end
	if self.cine and self.clock > self.cine.till + 0.3 then self:endCine() end

	if self.big then self:stepFront(dt, me, rows) end
	if self.bar then
		self.bar:step(dt)
		self.bar:show(not self.cine and self.phase ~= "intro")
	end

	-- close to death: colour drains and the heart is heard and felt
	local low = 0
	if self.phase == "fight" and not self.cine and me.hp > 0 then low = math.clamp((0.34 - me.hp / (self.roster[you].hp or 100)) / 0.34, 0, 1) end
	World.drain(low)
	if low > 0 and self.clock > (self.heartAt or 0) then
		self.heartAt = self.clock + 1.05 - 0.4 * low
		Audio.heart(low)
		Haptics.play("heart")
	end
	input:hush(self.cine ~= nil or self.phase == "end" or self.cam.mode == "intro" or self.cam.mode == "march")

	-- movement goes out at a steady rate, relative to the camera
	self.sendAt = self.sendAt - dt
	if self.sendAt <= 0 and self.phase == "fight" then
		self.sendAt = 1 / Config.MoveSendRate
		self.env.send.move(wx, wz, input.sprint)
	end

	local foeR = self.foe and self.rigs[self.foe]
	if self.phase == "intro" and not foeR and not self.big then
		for _, o in self.rigs do if o.team ~= self.team then foeR = foeR or o end end
	end
	local ex = self.cine and self.rigs[self.cine.a] and { a = self.rigs[self.cine.a].pos, b = self.rigs[self.cine.b].pos } or nil
	local function ground(p) return V3(p.X, self:floor(p.X, p.Z), p.Z) end
	-- the camera steps back when more than one enemy is close
	local wide = #self.roster > 2
	if self.big then
		local n = 0
		for _, o in self.rigs do if o.team ~= self.team and (o.last.hp or 0) > 0 and (o.pos - r.pos).Magnitude < 15 then n = n + 1 end end
		wide = n > 1
	end
	local seen = self.watch and self.rigs[self.watch] or r
	self.cam:step(dt, {
		me = ground(seen.pos), meYaw = seen.yaw, foe = foeR and seen == r and ground(foeR.pos) or nil, look = input:takeLook(), ex = ex, field = self.field,
		hero = self.victor and self.rigs[self.victor].pos, heroYaw = self.victor and self.rigs[self.victor].yaw, wide = wide, touch = self.input.device == "touch",
	})
	local view, shown = self.env.camera, self.victor and self.rigs[self.victor] or seen
	World.frame(view and view.CFrame.Position, shown.pos, not self.victor and foeR and seen == r and foeR.pos or nil, dt)
	self:tell(dt, me, rows, low)
end

-- everything the screen and the pad say about this moment
function Core:tell(dt, me, rows, low)
	local hud, input, f = self.hud, self.input, self.pred.f
	-- gui positions are measured below the top bar, viewport points from the real corner
	local cam, scale = self.env.camera, hud.layer.scale.Scale
	local inset = hud.root.AbsolutePosition + GuiService:GetGuiInset()
	local mates = false
	for i, o in self.rigs do if i ~= self.you and o.team == self.team and (o.last.hp or 0) > 0 then mates = true end end
	local live = self.phase == "fight" and not self.cine
	local project = self.env.project or function(w)
		local p, seen = cam:WorldToViewportPoint(w)
		if not seen then return nil end
		return Vector2.new(p.X - inset.X, p.Y - inset.Y) / scale
	end
	local here = self.rigs[self.you].pos
	-- a friend on the ground within reach
	local hurt = live and f.st == S.Idle and self.pred.sim.revives and self.pred.sim:fallen(f) or nil
	-- something on the ground that hands can take, and what they are doing now
	local lies = not hurt and live and f.st == S.Idle and self.things and self.things[self.pred.sim.reach(f) or 0] or nil
	local held = f.st == S.Take and self.things and self.things[f.thing or self.pred.sim.reach(f) or 0] or nil
	local function named(t, now)
		if t.kind == "boost" then return now and Front.Words[t.id][1] or Front.Words[t.id][2] end
		if t.kind == "cauldron" then return now and "TURNING THE WINCH" or "POUR THE OIL" end
		if t.kind == "ballista" then return now and "TAKING AIM" or "SHOOT THE BIG CROSSBOW" end
		if t.kind == "shrine" then return now and "LAYING IT DOWN" or "LAY IT INTO THE SHRINE" end
		return t.owner > 0 and (now and "ROBBING THE SHRINE" or "ROB THE SHRINE") or now and "PICKING IT UP" or "PICK UP THE OFFERING"
	end
	local at = live and me.hp > 0 and self.foe and self.rigs[self.foe]
	self.fx:aim(at and at.pos, at and self:floor(at.pos.X, at.pos.Z))
	local quiet = self.cine ~= nil or self.phase == "intro" and (self.cam.mode == "intro" or self.cam.mode == "march")
	hud:update(dt, {
		lead = DELAY + self.rtt, rows = rows, low = low, over = self.phase == "end", live = live, foe = self.foe, left = self.mode ~= "Training" and self.mode ~= "Arena" and self.left or nil,
		cine = quiet, finish = live and me.exec, unlocked = input.free, hold = input.lockMode == "Hold", mates = mates,
		posOf = function(i) return self.rigs[i].pos end, project = project,
		side = live and me.hp > 0 and self:flank(rows) or nil, struck = function(i) return self:struck(i) end,
		help = hurt and self.rigs[hurt.id] and (self.front and self.front:nameOf(hurt.id) or self.rigs[hurt.id].hero.En) or nil,
		take = lies and named(lies) or nil,
		close = self.foe ~= nil and (self.rigs[self.foe].pos - here).Magnitude <= Config.Combat.GrabRange,
		lonely = self.big and #self:foes() == 0,
		near = self.big and function(i)
			return (self.rigs[i].pos - here).Magnitude < 46 and self:sees(i)
		end or nil,
	})
	if self.front then
		self.front:update(dt, { field = self.dom, rows = rows, me = me, pos = here, quiet = quiet or self.phase == "end", fight = self.foe ~= nil and (self.rigs[self.foe].pos - here).Magnitude < 13, project = project, eye = cam.CFrame, load = f.load == true, taking = held and named(held, true) or nil, helped = self.helped ~= nil })
	end
	-- the pad under the thumb shows the same danger, and the moment to parry can be felt
	local danger = live and hud.threat or nil
	local now = danger ~= nil and hud.now
	input:threat(danger, now, danger ~= nil and hud.body)
	local ripe = now and input.guard == danger
	if ripe and not self.ripe then Haptics.play("cue") end
	self.ripe = ripe
	local gift = live and hud.gift or nil
	local finish = live and me.exec
	input:glow("heavy", live and (ripe or finish or gift == "heavy" or me.st == S.Holding) or false)
	input:glow("light", live and (finish or gift == "light") or false)
	input:glow("dodge", live and hud.body or false)
	input:glow("gb", live and (me.st == S.Held or (hurt ~= nil or lies ~= nil) and not self.foe) or false)
	input:glow("lock", live and input.free and (not self.big or #self:foes() > 0) or false)
	input:show("wrath", me.wrath >= 100)
	input:glow("wrath", me.wrath >= 100)
	local feint = f.st == S.Attack and not f.done and f.move ~= nil and f.move.feint == true and not f.winded and f.wind - f.t > Config.Combat.FeintLock
	input:show("feint", feint)
	input:show("zone", not feint)
end

function Core:step(dt)
	self:pace(dt)
	dt = math.min(dt, 0.1)
	self.wall = self.wall + dt -- goes on while the fight is paused
	if self.dialAt and self.wall >= self.dialAt then self:dialed() end
	-- a fight must never stay frozen behind a closed menu
	if self.paused and not self.panel.on and self.wall > (self.thawAt or 0) then
		self.thawAt = self.wall + 0.8
		if self.state == "match" then self.env.send.lobby("pause", false) end
	end
	if not self.paused then
		self.clock = self.clock + dt
		local due = {}
		for i = #self.beats, 1, -1 do
			if self.clock >= self.beats[i].at then table.insert(due, 1, table.remove(self.beats, i)) end
		end
		for _, b in due do b.fn() end
	end
	if self.waitUntil and self.clock > self.waitUntil then
		-- the server never answered; give the menu back instead of waiting forever
		self.waitUntil = nil
		self.menu:waiting(nil)
	end
	self.curtain:step(self.wall)
	Models.Hurry = self.curtain.shut
	if self.callAt and self.wall >= self.callAt then
		self.callAt = self.wall + 2 -- said again until the server answers
		self.env.send.lobby("ready")
	end
	if self.rememberAt and self.wall > self.rememberAt then
		self.rememberAt = nil
		self.env.send.lobby("settings", self.menu:choices())
	end
	-- the curtain opens by itself once the hero is built and the saved progress is here; it never
	-- stays shut for long
	if self.curtain.shut and not self.entering then
		local waited = self.clock - self.shutAt
		local go = self.state == "match" and waited > 3
		if self.state == "menu" then
			-- the first look at the game should be the real hall, but not at any price
			local still = Scenery.state == "none" or Scenery.coming()
			go = self.model and self.profileIn and waited > 0.25 and (not Scenery.coming() or waited > 8) or waited > (still and 12 or 8)
			self.curtain:progress(self.model and 0.4 + 0.6 * Scenery.done or 0.4 * math.min(waited / 4, 1))
		end
		if go then
			Scenery.show()
			self.curtain:open(0.5)
		end
	elseif self.state == "menu" and Scenery.waiting() and not self.entering then
		-- ready later than hoped: a short blink hides the change
		self:dark(0.2)
		self.shutAt = self.clock + 0.05
	end
	if self.state == "menu" then
		self.input:step(dt)
		if self.model then
			local roster = self.menu.roster
			local want = roster.on and roster.turn or 0
			self.spin = (self.spin or 0) + (want - (self.spin or 0)) * (1 - math.exp(-14 * dt))
			-- somebody who is turned away does not twist their neck to look back
			self.model.eye = math.cos(self.spin) > 0.3 and not self.acting and self.env.camera and self.env.camera.CFrame.Position or nil
			self.model:update(dt, self:posing(dt), CF(Config.Stage + V3(0, 0.95, 0)) * CFrame.Angles(0, math.pi + 0.28 + self.spin + math.sin(self.clock * 0.25) * 0.1, 0))
		end
		local roster = self.menu.roster
		self.cam:step(dt, { centre = roster.on and roster.centre or self.menu.page.Visible and self.menu.centre or 0.5, near = roster.on and 1 or 0 })
	elseif self.ready then
		self:stepMatch(dt)
		local eye = self.env.camera and self.env.camera.CFrame.Position
		Grounds.step(dt, eye, self.clock)
		if self.loose then self.loose:step(dt, eye) end
	end
	self.fx:trailStep(dt)
	Audio.update(dt)
end

return Core
