-- OATHSTEEL client: turns server snapshots and events into living fighters, camera, sound and HUD.
-- Your own fighter answers at once through Predict; every hit, block and result comes from the server.
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Shared = script.Parent.Parent.Shared
local Config = require(Shared.Config)
local Heroes = require(Shared.Heroes)
local Codec = require(Shared.NetCodec)
local Story = require(Shared.Story)
local Drills = require(Shared.Drills)
local Forge = require(script.Parent.MeshForge)
local Builder = require(script.Parent.HeroBuilder)
local Models = require(script.Parent.Models)
local Scenery = require(script.Parent.Scenery)
local Animator = require(script.Parent.Animator)
local World = require(script.Parent.World)
local Audio = require(script.Parent.AudioKit)
local Effects = require(script.Parent.Effects)
local CameraRig = require(script.Parent.CameraRig)
local InputKit = require(script.Parent.InputKit)
local Predict = require(script.Parent.Predict)
local Hud = require(script.Parent.Hud)
local Menu = require(script.Parent.Menu)
local Pause = require(script.Parent.Pause)
local Ui = require(script.Parent.UiKit)
local Glyph = require(script.Parent.Glyph)
local Focus = require(script.Parent.Focus)
local Curtain = require(script.Parent.Curtain)
local Haptics = require(script.Parent.Haptics)
local Toast = require(script.Parent.Toast)
local V3, CF, S = Vector3.new, CFrame.new, Config.State
local FloorY = Config.Arena.FloorY + 0.12
local DELAY = 0.075 -- others are shown this far in the past so motion stays smooth
local LEDGES = { { -0.42, 0.42 }, { 2.72, -2.72 } } -- must match MatchService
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
	Forge.Segments, Models.Half = Config.Quality[env.touch and "Low" or "High"].Segments, env.touch
	self.shutAt = 0
	self.curtain = Curtain.new()
	Audio.start(env.audioParent)
	Haptics.start(env.parent)
	Ui.onHover = function() Audio.ui("hover") end
	self.folder = Instance.new("Folder")
	self.folder.Name = "OathActors"
	self.folder.Parent = env.parent
	self.fx = Effects.new(env.parent)
	self.cam = CameraRig.new(env.camera)
	self.toast = Toast.new()
	self.input = InputKit.new({
		act = function(a) self:press(a) end,
		guard = function(d)
			if self.phase ~= "fight" then return end
			env.send.intent("guard", d)
			self.pred:guard(d)
			Audio.ui("guard")
		end,
		lock = function(on) self:aimAt(on and self:choose() or nil) end,
		target = function() self:nextFoe() end,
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
		quality = function(q) self:quality(q) self:remember() end,
		set = function(name, v) self:apply(name, v) self:remember() end,
	}, env.touch)
	self.panel = Pause.new({
		close = function() Audio.ui("click") self:resume() end,
		leave = function() Audio.ui("click") env.send.lobby("leave") end,
		get = function() return self.menu.set end,
		hints = function(on) Audio.ui("click") self.menu:change("hints", on) end,
		change = function(name, v) self.menu:change(name, v) end,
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
local function make(hero, skin)
	local ok, rig = pcall(Animator.new, hero, skin, nil)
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
	Scenery.detail(self.low)
	-- on a small screen nobody can tell half-size pictures from full ones
	local half = self.low or self.env.touch and name ~= "Ultra"
	if Forge.Segments ~= q.Segments or Models.Half ~= half then
		Forge.Segments, Models.Half = q.Segments, half
		self:rebuild()
	end
end

---------------------------------------------------------------- menu
-- pad and arrow keys while no fight is going on
function Core:navigate(what, v)
	if self.panel.on then
		if what == "move" then if Focus.move(v) then Audio.ui("hover") end
		elseif what == "pick" then Focus.press()
		elseif what == "back" then self:resume() end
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
		local rig = make(id, skin)
		if self.want ~= want or self.state ~= "menu" then
			rig:destroy()
			return
		end
		self.shown = true
		self.menu:loading(false)
		Scenery.warm() -- the arena follows as soon as there is somebody to look at
		if self.model then
			self.model:destroy()
			self.fx:burst("dust", Config.Stage + V3(0, 1.2, 0), V3(0, 1, 0), 10)
		end
		self.model = rig
		self.modelFrame = CF(Config.Stage + V3(0, 0.95, 0)) * CFrame.Angles(0, math.pi + 0.28, 0)
		rig:update(0, { st = S.Idle, t = 0, len = 0, wind = 0, seq = 0, dir = 1, guard = 1, show = "hero" }, self.modelFrame)
		rig.model.Parent = self.folder
	end)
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
	table.clear(self.snaps)
	table.clear(self.beats)
	table.clear(self.echo)
	self.off, self.cine, self.foe, self.victor, self.pred, self.phase = nil, nil, nil, nil, nil, nil
end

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
	self.panel:open({ solo = self:alone(), bots = self:alone() and self.mode ~= "Training" })
end
function Core:resume()
	if not self.panel.on then return end
	self.panel:close()
	self.input:pause(false)
	self:dialed()
	if self:alone() then self.env.send.lobby("pause", false) end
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
	self:dark(0.22, true)
	local sides = { mine = {}, foes = {} }
	for i, r in m.roster do
		local h = Heroes.ById[r.hero]
		local list = r.team == m.roster[m.you].team and sides.mine or sides.foes
		table.insert(list, i == m.you and 1 or #list + 1, { hero = h.En, name = r.name, color = BANNER[h.faction], sign = h.faction })
	end
	self.you, self.roster, self.mode = m.you, m.roster, m.mode
	if m.mode == "Training" then sides.note = "TRAINING"
	elseif self:alone() then
		local n = self.menu.set.strength
		sides.note = "BOT STRENGTH " .. n .. ": " .. Config.Strength.Names[n]:upper()
	end
	self.curtain:versus(sides)
	self.curtain:say("PREPARING THE FIGHTERS")
	-- every fighter is built before the arena is shown
	self.want = self.want + 1
	local rigs, left = {}, #m.roster
	for i, r in m.roster do
		task.spawn(function()
			rigs[i] = make(r.hero, r.skin)
			left = left - 1
		end)
	end
	-- alone nobody else has to wait, so the arena may finish too
	while left > 0 or os.clock() - got < 1.7 or self:alone() and Scenery.coming() and os.clock() - got < 14 do task.wait() end
	Scenery.show()
	self:clear()
	if self.model then self.model:destroy() self.model = nil end
	self.modelId = nil
	self.menu:show(false)
	self.state = "match"
	self.team = m.roster[m.you].team
	self.score = m.score
	World.mood("arena")
	if self.low then World.quality("Low") end
	for i, r in m.roster do
		local rig = rigs[i]
		rig.model.Parent = self.folder
		local entry = { rig = rig, hero = Heroes.ById[r.hero], team = r.team, pos = V3(0, FloorY, 0), yaw = 0, last = {}, fall = 0, slot = i }
		rig.onStep = function(run)
			Audio.step(entry.pos, run)
			if run then self.fx:burst("dust", entry.pos, V3(0, 1, 0), 2) end
		end
		rig.onFall = function(at)
			Audio.one("fall", at)
			self.fx:burst("dust", at, V3(0, 1, 0), 12)
		end
		rig.onDrop = function(at) Audio.one("clatter", at) end
		self.fx:attachTrail(rig)
		entry.aura = self.fx:aura(rig)
		entry.shade = self.fx:shadow(rig)
		self.rigs[i] = entry
		Audio.warm(r.hero)
	end
	self.pred = Predict.new(m.roster[m.you].hero, m.roster[m.you].team, { radius = Config.Arena.Radius, ledges = LEDGES })
	self.hud:begin(m.roster, m.you, m.mode)
	-- the server holds the fight until every screen says this
	self.callAt = self.wall
	if not self:alone() then self.curtain:say("WAITING FOR THE OTHER PLAYERS") end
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

function Core:intro(round, time)
	self.phase, self.left = "intro", Config.RoundTime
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
	self.cam:cut(round == 1 and "intro" or "duel")
	local step = self.mode == "Story" and self.request and Story.Steps[self.request.story]
	if step then
		self.hud:banner(Story.Chapters[step.chapter].En:upper(), "CHAPTER " .. step.chapter, Ui.C.gold, time - 1.4)
	elseif self.mode == "Training" then
		self.hud:banner("TRAINING", "Follow the card at the top", Ui.C.gold, time - 1.4)
	else
		self.hud:banner("ROUND " .. round, round == 1 and "First to two rounds" or nil, nil, time - 1.4)
	end
	Audio.drum(true)
	for _, r in self.rigs do r.fall, r.last, r.struck, r.gone, r.rig.wasExecuted = 0, {}, nil, nil, false end
	if round == 1 and self.mode ~= "Training" then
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
	self:intro(m.round, m.intro)
	self.curtain:open(0.35)
end
function on.fight(self, m)
	self.phase, self.left = "fight", m.time
	self.cam.mode = "duel"
	self.hud:banner("FIGHT!", nil, Ui.C.gold, 0.8)
	Audio.drum(true)
	Audio.music("fight")
	-- newcomers keep the list of buttons on the screen; everyone else sees it for a moment
	local p = self.profile
	local green = self.mode == "Training" or not p.trained and p.wins + p.losses < 3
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
	self.result = final and { won = won, draw = draw, score = { m.score[self.team], m.score[3 - self.team] }, mode = self.mode } or nil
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
function on.profile(self, p)
	self.profile = p
	local first = not self.profileIn
	self.profileIn = true
	self.menu:profile(p, first)
	if first then
		for k, v in self.menu.set do self:apply(k, v) end
		if p.set.quality and not (p.set.quality == "Ultra" and self.env.touch) then
			self.menu.quality = p.set.quality
			self:quality(p.set.quality)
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
			if not (e.id == self.you and self:heard(e.e)) then self:show(e) end
		end
	end
end
function Core:show(e)
	local h = self.fxOn[e.e]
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
	if not r then return end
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
	if self.phase ~= "fight" or self.paused or not self.ready then return end
	self.n = (self.n + 1) % 256
	local x, z = self:way()
	if a == "dodge" then
		-- the way the stick points travels with the press, so a side dodge never comes out as a hop back
		self.env.send.intent("act", a, self.n, x, z)
		self.pred:move(x, z, self.input.sprint)
	else
		self.env.send.intent("act", a, self.n)
	end
	self.pred:press(a, self.n)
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
	self.fx:swish(r.rig, heavy and 0.24 or 0.17, m.burn and FIRE or r.last.ub and Color3.fromRGB(255, 160, 60) or r.hero.faction == "Rime" and ICE or nil)
	if m.aoe then self.fx:ring(r.pos, m.burn and FIRE or STEEL, m.range or 10, 0.4) end
	if m.a == "slam" or m.a == "shieldslam" then
		self.fx:burst("dust", r.pos + CFrame.Angles(0, r.yaw, 0).LookVector * 4, V3(0, 1, 0), 12)
		if mine(self, e) then self.cam:shake(0.3) end
	end
end
-- the way a blow travels: forward with the weight behind it, sideways or down with the blade
local function blow(e, v, by)
	local d = v.pos - by.pos
	local along = d.Magnitude > 0.1 and d.Unit or V3()
	return along, V3(-along.Z, 0, along.X) * (e.dir == 2 and 1 or e.dir == 3 and -1 or 0) + V3(0, e.dir == 1 and -0.7 or 0, 0)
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
		Audio.hurt(heavy, at)
	end
	if m and m.burn then self.fx:burst("fire", at, dir, 14) self.fx:flash(at, FIRE, 5, 0.3) Audio.one("fire", at) end
	if v.hero.faction ~= "Rime" and by.hero.faction == "Rime" and heavy then self.fx:burst("frost", at, dir, 12) end
	if e.armored then self.fx:burst("spark", at, -dir, 14) end
	if math.random() < (heavy and 0.8 or 0.35) then Audio.grunt(v.hero.id, "hurt", at) end
	local stop = heavy and 0.09 or 0.045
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
	Audio.block(e.heavy, at)
	by.rig:hitstop(0.04)
	v.rig:hitstop(0.04)
	local along, across = blow(e, v, by)
	v.rig:meet(v.rig.st == S.Idle and v.last.guard or 1)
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
	local hold = mine(self, e) and (e.heavy and 0.17 or 0.21) or 0.1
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
	if e.id == self.you then self.hud:note(e.heavy and "PARRY!" or "PARRY! HEAVY IS FREE", Ui.C.gold) elseif e.by == self.you then self.hud:note("YOU WERE PARRIED", Ui.C.red) end
end
function fxOn.deflect(self, e, v, by)
	if not by then return end
	local at = between(v, by)
	self.fx:burst("spark", at, chest(by) - chest(v), 26)
	self.fx:flash(at, ICE, 6, 0.2)
	self.fx:clash(at, ICE, 3.4)
	if mine(self, e) then self.cam:punch(0.5) Haptics.play("parry") end
	Audio.parry(at)
	by.rig:shove(chest(v) - chest(by), 0.5, e.dir)
	if e.id == self.you then
		if e.by == self.foe then self.hud.sign:flash(Config.Mirror[math.max(1, by.last.dir or 1)]) end
		self.hud:note("DEFLECT! STRIKE NOW", Ui.C.blue)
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
function fxOn.feint(self, e, r) Audio.one("feint", chest(r)) end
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
		self.hud:note("YOUR GUARD IS BROKEN", Ui.C.red)
		Haptics.play("big")
	end
end
fxOn["throw"] = function(self, e, r, by, v)
	Audio.one("throw", chest(r))
	if v then
		self.fx:burst("dust", v.pos, V3(0, 1, 0), 10)
		v.rig:shove(chest(v) - chest(r), 1.1, 1)
	end
end
function fxOn.stance(self, e, r) Audio.one("stance", chest(r)) end
function fxOn.wrath(self, e, r)
	self.fx:ring(r.pos, Ui.C.gold, Config.Wrath.Blast, 0.5)
	self.fx:burst("gold", chest(r), V3(0, 1, 0), 40)
	self.fx:burst("dust", r.pos, V3(0, 1, 0), 18)
	self.fx:flash(chest(r), Color3.fromRGB(255, 190, 90), 10, 0.5)
	Audio.one("wrath", chest(r))
	self.cam:shake(0.5)
	Haptics.play("big")
	self:speak(e.id, "wrath")
end
function fxOn.wall(self, e, r)
	Audio.one("wall", r.pos)
	self.fx:burst("dust", chest(r), V3(0, 1, 0), 14)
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
	v.exec = r.hero.exec
	v.rig:slain(chest(v) - chest(r), 0.55)
	self.cine = { a = e.id, b = e.on, till = self.clock + Config.Combat.ExecuteTime }
	self.cam.side = math.random() < 0.5 and 1 or -1
	self.cam.mode, self.cam.t = "execute", 0
	self.hud:letterbox(true)
	Audio.music(nil)
	local beats = Animator.ExecBeats[r.hero.exec] or Animator.ExecBeats.cleave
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
				self.fx:swish(r.rig, 0.2)
			end
			self.cam:shake(last and 0.6 or 0.3)
			self.cam:punch(last and 0.8 or 0.35)
			if last then Haptics.play("big") end
			r.rig:hitstop(last and 0.12 or 0.06)
			v.rig:hitstop(last and 0.12 or 0.06)
			Audio.grunt(v.hero.id, last and "die" or "hurt", at)
		end)
	end
	self:after(beats[#beats][1] + 0.35, function() self:speak(e.id, "kill") end)
end
function fxOn.executed(self) self:endCine() end
function fxOn.dry(self, e, r)
	Audio.one("dry", chest(r))
	if e.id == self.you then self.hud:note(r.hero.stack and "NOT ENOUGH " .. r.hero.stack.En or "NOT NOW", Ui.C.dim) end
end
function fxOn.reload(self, e, r) Audio.one("reload", chest(r)) end

function Core:endCine()
	if not self.cine then return end
	self.cine = nil
	self.cam.mode = "duel"
	self.hud:letterbox(false)
end

---------------------------------------------------------------- targets
function Core:foes()
	local list = {}
	for i, r in self.rigs do
		if r.team ~= self.team and (r.last.hp or 0) > 0 then list[#list + 1] = i end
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
function Core:choose()
	local me = self.rigs[self.you]
	if not me then return nil end
	local look = CFrame.Angles(0, self.cam.yaw, 0).LookVector
	local best, score = nil, math.huge
	for _, i in self:foes() do
		local d = self.rigs[i].pos - me.pos
		local far = math.max(d.Magnitude, 0.1)
		local s = far * (1.6 - (d / far):Dot(look))
		if s < score then best, score = i, s end
	end
	return best
end
function Core:nextFoe()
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
			local nxt = self:choose()
			if nxt then self:aimAt(nxt) end
		end
	end
	self.foe = input.want and self.aim or nil
	input.free = self.foe == nil and self.phase == "fight"
end

---------------------------------------------------------------- snapshots
function Core:snapshot(b)
	if self.state ~= "match" or not self.ready then return end
	local time, rows = Codec.unpack(b)
	local n = #self.snaps
	if #rows ~= #self.roster or (n > 0 and time <= self.snaps[n].time) then return end -- late or repeated packet
	self.snaps[n + 1] = { time = time, rows = rows }
	if n > 24 then table.remove(self.snaps, 1) end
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

-- one fighter on the screen. s: what the animation needs; row: health, marks and other shared facts
function Core:draw(dt, i, r, s, row)
	-- eyes stay on the enemy
	local foe = self.rigs[i == self.you and self.foe or row.target or 0]
	r.rig.eye = foe and (foe.last.hp or 0) > 0 and foe.pos + V3(0, 5 * foe.rig.scale, 0) or nil
	s.fell = row.fell
	r.rig:update(dt, s, CF(r.pos) * CFrame.Angles(0, r.yaw, 0))
	self.fx:auraStep(r.aura, row)
	self.fx:shadowStep(r.shade, r.rig.m.doll and V3(1, 0, 1) * r.rig:bone("Hips").Position + V3(0, r.pos.Y, 0) or r.pos, self.low)
	-- a rim of light marks hyper armour so it can be read at a glance
	if row.armored and not self.low then
		if not r.rim then
			r.rim = Instance.new("Highlight")
			r.rim.FillTransparency, r.rim.OutlineColor, r.rim.DepthMode = 0.88, Color3.fromRGB(255, 214, 140), Enum.HighlightDepthMode.Occluded
			r.rim.FillColor, r.rim.Adornee, r.rim.Parent = Color3.fromRGB(255, 190, 90), r.rig.model, r.rig.model
		end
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
	local base = self.now() - self.off
	local rows = {}
	for i, r in self.rigs do
		local row, x, z, yaw, ahead = self:sample(i, i == you and math.huge or base - DELAY)
		if row then
			rows[i], r.last = row, row
			if i ~= you then
				local goal = V3(x, FloorY, z)
				r.pos = (r.pos - goal).Magnitude > 7 and goal or r.pos:Lerp(goal, 1 - math.exp(-28 * dt))
				r.yaw = turn(r.yaw, yaw, 1 - math.exp(-24 * dt))
				P:see(i, r.hero, r.team, r.pos.X, r.pos.Z, row, ahead + DELAY + self.rtt, you)
				if row.fell then
					r.fall = r.fall + dt
					r.pos = V3(r.pos.X, FloorY - 30 * r.fall * r.fall, r.pos.Z)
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
	local goal = V3(f.x, FloorY, f.z)
	r.pos = (r.pos - goal).Magnitude > 7 and goal or r.pos:Lerp(goal, 1 - math.exp(-34 * dt))
	r.yaw = turn(r.yaw, f.yaw, 1 - math.exp(-30 * dt))
	if row.fell then
		r.fall = r.fall + dt
		r.pos = V3(f.x, FloorY - 30 * r.fall * r.fall, f.z)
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

	-- close to death: colour drains and the heart is heard and felt
	local low = 0
	if self.phase == "fight" and not self.cine and me.hp > 0 then low = math.clamp((0.34 - me.hp / (self.roster[you].hp or 100)) / 0.34, 0, 1) end
	World.drain(low)
	if low > 0 and self.clock > (self.heartAt or 0) then
		self.heartAt = self.clock + 1.05 - 0.4 * low
		Audio.heart(low)
		Haptics.play("heart")
	end
	input:hush(self.cine ~= nil or self.phase == "end" or self.cam.mode == "intro")

	-- movement goes out at a steady rate, relative to the camera
	self.sendAt = self.sendAt - dt
	if self.sendAt <= 0 and self.phase == "fight" then
		self.sendAt = 1 / Config.MoveSendRate
		self.env.send.move(wx, wz, input.sprint)
	end

	local foeR = self.foe and self.rigs[self.foe]
	if self.phase == "intro" and not foeR then
		for _, o in self.rigs do if o.team ~= self.team then foeR = foeR or o end end
	end
	local ex = self.cine and self.rigs[self.cine.a] and { a = self.rigs[self.cine.a].pos, b = self.rigs[self.cine.b].pos } or nil
	local flat = V3(1, 0, 1)
	self.cam:step(dt, { me = r.pos * flat + V3(0, FloorY, 0), foe = foeR and foeR.pos * flat + V3(0, FloorY, 0), look = input:takeLook(), ex = ex, hero = self.victor and self.rigs[self.victor].pos, heroYaw = self.victor and self.rigs[self.victor].yaw, wide = #self.roster > 2, touch = self.input.device == "touch" })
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
	hud:update(dt, {
		lead = DELAY + self.rtt, rows = rows, low = low, over = self.phase == "end", live = live, foe = self.foe, left = self.mode ~= "Training" and self.left or nil,
		cine = self.cine ~= nil or self.phase == "intro" and self.cam.mode == "intro", finish = live and me.exec, unlocked = input.free, hold = input.lockMode == "Hold", mates = mates,
		posOf = function(i) return self.rigs[i].pos end,
		project = self.env.project or function(w)
			local p, seen = cam:WorldToViewportPoint(w)
			if not seen then return nil end
			return Vector2.new(p.X - inset.X, p.Y - inset.Y) / scale
		end,
	})
	-- the pad under the thumb shows the same danger, and the moment to parry can be felt
	local danger = live and hud.threat or nil
	local now = danger ~= nil and hud.now
	input:threat(danger, now, danger ~= nil and hud.body)
	local ripe = now and input.guard == danger
	if ripe and not self.ripe then Haptics.play("cue") end
	self.ripe = ripe
	local foe = self.foe and rows[self.foe]
	local open = foe and (foe.st == S.Parried or foe.st == S.Stagger or foe.st == S.Down) and f.st == S.Idle
	local finish = live and me.exec
	input:glow("heavy", live and (ripe or finish or open or me.st == S.Holding) or false)
	input:glow("light", live and (finish or open) or false)
	input:glow("dodge", live and hud.body or false)
	input:glow("gb", live and me.st == S.Held or false)
	input:glow("lock", live and input.free or false)
	input:show("wrath", me.wrath >= 100)
	input:glow("wrath", me.wrath >= 100)
	input:show("feint", f.st == S.Attack and not f.done and f.move ~= nil and f.move.feint == true and f.wind - f.t > Config.Combat.FeintLock)
end

function Core:step(dt)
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
			self.model.eye = self.env.camera and self.env.camera.CFrame.Position or nil
			self.model:update(dt, { st = S.Idle, t = 0, len = 0, wind = 0, seq = 0, dir = 1, guard = 1, show = "hero" }, CF(Config.Stage + V3(0, 0.95, 0)) * CFrame.Angles(0, math.pi + 0.28 + math.sin(self.clock * 0.25) * 0.1, 0))
		end
		self.cam:step(dt, { centre = self.menu.page.Visible and self.menu.centre or 0.5 })
	elseif self.ready then
		self:stepMatch(dt)
	end
	self.fx:trailStep(dt)
	Audio.update(dt)
end

return Core
