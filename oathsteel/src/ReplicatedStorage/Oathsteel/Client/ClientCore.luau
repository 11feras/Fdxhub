-- OATHSTEEL client: turns server snapshots and events into living fighters, camera, sound and HUD.
-- It never decides a hit; it only sends intent and shows what the server says.
local Shared = script.Parent.Parent.Shared
local Config = require(Shared.Config)
local Heroes = require(Shared.Heroes)
local Codec = require(Shared.NetCodec)
local Story = require(Shared.Story)
local Drills = require(Shared.Drills)
local Forge = require(script.Parent.MeshForge)
local Builder = require(script.Parent.HeroBuilder)
local Animator = require(script.Parent.Animator)
local World = require(script.Parent.World)
local Audio = require(script.Parent.AudioKit)
local Effects = require(script.Parent.Effects)
local CameraRig = require(script.Parent.CameraRig)
local InputKit = require(script.Parent.InputKit)
local Hud = require(script.Parent.Hud)
local Menu = require(script.Parent.Menu)
local Ui = require(script.Parent.UiKit)
local Curtain = require(script.Parent.Curtain)
local Haptics = require(script.Parent.Haptics)
local V3, CF, S = Vector3.new, CFrame.new, Config.State
local FloorY = Config.Arena.FloorY + 0.12
local DELAY = 0.075 -- others are shown this far in the past so motion stays smooth
local BANNER = {}
for _, f in Heroes.Factions do BANNER[f.id] = Color3.fromRGB(table.unpack(f.color)) end

local Core = {}
Core.__index = Core

-- env: send = {lobby, intent, move}, camera, touch, parent, audioParent
function Core.start(env)
	Ui.touch = env.touch
	local self = setmetatable({ env = env, state = "menu", clock = 0, snaps = {}, rigs = {}, now = os.clock, sendAt = 0, beats = {}, inbox = {}, want = 0, rtt = 0.08, pingAt = 0, profile = { story = 0, wins = 0, losses = 0 } }, Core)
	Forge.Segments = Config.Quality[env.touch and "Low" or "High"].Segments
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
	self.input = InputKit.new({
		act = function(a) env.send.intent("act", a) end,
		guard = function(d)
			env.send.intent("guard", d)
			if self.phase == "fight" then Audio.ui("guard") end
		end,
		lock = function() self:cycleLock() end,
		leave = function()
			-- the mouse is captured during a fight, so desktop players leave with a double press
			if self.leaveUntil and self.clock < self.leaveUntil then
				self.leaveUntil = nil
				env.send.lobby("leave")
			else
				self.leaveUntil = self.clock + 2.5
				self.hud:banner("انسحاب؟", "PRESS M AGAIN TO LEAVE", Ui.C.red, 2)
			end
		end,
	}, env.touch)
	self.hud = Hud.new(env.touch)
	self.hud.onLeave = function() env.send.lobby("leave") end
	self.hud.onTick = function() Audio.ui("tick") end
	self.menu = Menu.new({
		play = function(r) self:play(r) end,
		cancel = function() self.waitUntil = nil env.send.lobby("leave") end,
		hero = function(id, skin) self:display(id, skin) self:remember() end,
		show = function(id, skin) self:display(id, skin) end,
		quality = function(q) self:quality(q) self:remember() end,
		volume = function(b, v) self:volume(b, v) self:remember() end,
		sens = function(v) self.input.sens = v self:remember() end,
	}, env.touch)
	self:quality(self.menu.quality)
	self:toMenu()
	env.send.lobby("hello")
	return self
end

-- darkens the screen; hold = wait until it is dark
function Core:dark(time, hold)
	self.shutAt = self.clock
	self.curtain:close(time, hold)
end

function Core:volume(b, v)
	if b == "Music" then Audio.musicLevel(v) else Audio.volume(b, v) end
end
-- choices are sent once they settle, not on every tap
function Core:remember()
	if self.profileIn then self.rememberAt = self.clock + 1.2 end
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
	if Forge.Segments ~= q.Segments then
		Forge.Segments = q.Segments
		Builder.clearCache()
		if self.state == "menu" and self.model then
			local id, skin = self.modelId, self.modelSkin
			self.modelId = nil
			self:display(id, skin)
		end
	end
end

---------------------------------------------------------------- menu
function Core:display(id, skin)
	if self.modelId == id and self.modelSkin == skin then return end
	self.modelId, self.modelSkin = id, skin
	self.want = self.want + 1
	local want = self.want
	-- building may take a moment; the old hero stays on the dais until the new one is ready, and only
	-- the latest choice is kept when someone taps quickly through the list
	task.spawn(function()
		local rig = Animator.new(id, skin, nil)
		if self.want ~= want or self.state ~= "menu" then
			rig:destroy()
			return
		end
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
	self.ready, self.waitUntil = false, nil
	self:clear()
	self.input:enable(false)
	self.hud:close()
	World.mood("menu")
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
	self.off, self.cine, self.foe, self.victor = nil, nil, nil, nil
end

---------------------------------------------------------------- match flow
local on = {}

function on.match(self, m)
	self.waitUntil, self.result = nil, nil
	local got = os.clock()
	self.entering = true
	self:dark(0.22, true)
	local sides = { mine = {}, foes = {} }
	for i, r in m.roster do
		local h = Heroes.ById[r.hero]
		local list = r.team == m.roster[m.you].team and sides.mine or sides.foes
		table.insert(list, i == m.you and 1 or #list + 1, { Ar = h.Ar, En = h.En, name = r.name, color = BANNER[h.faction], sign = h.faction })
	end
	self.curtain:versus(sides)
	-- every fighter is built before the arena is shown; packets that arrive meanwhile are kept
	self.want = self.want + 1
	local rigs, left = {}, #m.roster
	for i, r in m.roster do
		task.spawn(function()
			rigs[i] = Animator.new(r.hero, r.skin, nil)
			left = left - 1
		end)
	end
	while left > 0 or os.clock() - got < 1.7 do task.wait() end
	self:clear()
	if self.model then self.model:destroy() self.model = nil end
	self.modelId = nil
	self.menu:show(false)
	self.state, self.you, self.roster, self.mode = "match", m.you, m.roster, m.mode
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
		self.fx:attachTrail(rig)
		entry.aura = self.fx:aura(rig)
		entry.shade = self.fx:shadow(rig)
		self.rigs[i] = entry
		Audio.warm(r.hero)
	end
	self.ready = true
	self.hud:begin(m.roster, m.you, m.mode)
	Audio.music(nil) -- the menu theme fades out softly as the fight begins
	Audio.ambience(true)
	self.entering = false
	self.curtain:open(0.5)
	self:intro(m.round, math.max(1.6, m.intro - (os.clock() - got)))
end

function Core:intro(round, time)
	self.phase, self.left = "intro", Config.RoundTime
	self.foe = nil
	self.cine, self.victor = nil, nil
	self.hud:letterbox(false)
	self.hud:prompt(nil)
	self.input:hush(false)
	self.cam.introTime = time
	self.input:enable(true)
	self.input.locked = true
	self.input.guard = 0
	self.input:setGuard(1)
	self.cam:cut(round == 1 and "intro" or "duel")
	local step = self.mode == "Story" and self.request and Story.Steps[self.request.story]
	if step then
		local ch = Story.Chapters[step.chapter]
		self.hud:banner(ch.Ar, ch.En, Ui.C.gold, time - 1.4)
	elseif self.mode == "Training" then
		self.hud:banner("التدريب", "TRAINING", Ui.C.gold, time - 1.4)
	else
		self.hud:banner("الجولة " .. round, "ROUND " .. round, nil, time - 1.4)
	end
	Audio.drum(true)
	for _, r in self.rigs do r.fall, r.last, r.rig.wasExecuted = 0, {}, false end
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
	self:intro(m.round, m.intro)
	self.curtain:open(0.35)
end
function on.fight(self, m)
	self.phase, self.left = "fight", m.time
	self.cam.mode = "duel"
	self.hud:banner("قاتل!", "FIGHT", Ui.C.gold, 0.8)
	Audio.drum(true)
	Audio.music("fight")
	if not self.env.touch and self.mode ~= "Training" and not self.told then
		self.told = true
		self.hud:legend("الماوس: اتجاه الحراسة   •   يسار: خفيفة   •   يمين: ثقيلة   •   E مسك   •   Space تفادي   •   Q خدعة   •   F مهارة   •   R غضب", 12)
	end
	self.env.send.intent("guard", self.input.guard)
end
local function ending(self, m, final)
	self.phase = "end"
	self.score = m.score
	self.hud:score(m.score)
	self.hud:prompt(nil)
	local won, draw = m.winner == self.team, m.winner == 0
	local ar = draw and "تعادل" or final and (won and "النصر لك" or "سقطت") or (won and "الجولة لك" or "خسرت الجولة")
	local en = draw and "DRAW" or final and (won and "VICTORY" or "DEFEAT") or (won and "ROUND WON" or "ROUND LOST")
	if self.mode == "Training" then ar, en = "أنهيت التدريب", "TRAINING COMPLETE" end
	self.hud:banner(ar, en, (won or self.mode == "Training") and Ui.C.gold or draw and Ui.C.text or Ui.C.red, final and 3.8 or 3.2, true)
	self.result = final and { won = won, draw = draw, score = m.score, mode = self.mode } or nil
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
function on.queued(self) self.menu:waiting("نبحث عن خصم… اضغط للإلغاء") end
function on.lobby(self, m)
	local r = self.result
	self.result = nil
	if self.state == "match" then self:dark(0.2, true) end
	self:toMenu()
	if r and not (m and m.left) then self.menu:outcome(r, self.request) end
end
function on.swap(self, d)
	local r = self.roster and self.roster[d.slot]
	if self.state == "match" and r then self.hud:note(r.name .. " انسحب، وبوت يكمل مكانه", Ui.C.gold) end
end
function on.drill(self, d)
	local t = Drills[d.step]
	local fresh = self.drill ~= d.step
	self.drill = d.step
	self.hud:drill(t, d, self.env.touch and t.touch or t.keys)
	if d.done >= d.need then
		self.hud:note("ممتاز!", Ui.C.green)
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
		for _, b in { "Music", "Sfx", "Voice" } do self:volume(b, p.set[b]) end
		self.input.sens = p.set.sens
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
			local h = self.fxOn[e.e]
			if h and self.rigs[e.id] then h(self, e, self.rigs[e.id], e.by and self.rigs[e.by], e.on and self.rigs[e.on]) end
		end
	end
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
	self.hud:subtitle(r.hero.Ar, line[2], kind == "cry" and 1.3 or 3, line[1])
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
	-- a battle cry in the fighter's own language on some of the strongest blows, a grunt on the others
	if m and e.ub and mine(self, { id = e.id, on = r.last.target }) and self.clock > (self.cryAt or 0) and math.random() < 0.6 then
		self.cryAt = self.clock + 8
		self:speak(e.id, "cry")
	elseif m and (m.k == "heavy" or e.ub) and math.random() < 0.5 then
		Audio.grunt(r.hero.id, "effort", chest(r))
	end
	-- a thin ring of steel warns that this one cannot be blocked
	if e.ub and r.last.target == self.you then Audio.one("warn", chest(r)) end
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
	if e.id == self.you then
		self.cam:shake(heavy and 0.55 or 0.3)
		Haptics.play(heavy and "big" or "hit")
		self.hud:hurt(math.clamp(e.dmg / 30, 0.25, 1))
	elseif e.by == self.you then
		self.cam:shake(heavy and 0.32 or 0.14)
		if heavy then self.cam:punch(0.4) end
		Haptics.play("tap")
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
	if mine(self, e) then self.cam:shake(e.heavy and 0.24 or 0.12) end
	if e.id == self.you then Haptics.play("tap") end
end
function fxOn.parry(self, e, v, by)
	if not by then return end
	local at = between(v, by, 0.45) + V3(0, 0.8, 0)
	self.fx:burst("spark", at, V3(0, 1, 0), 46)
	self.fx:burst("star", at, V3(0, 1, 0), 3)
	self.fx:flash(at, Color3.fromRGB(255, 226, 170), 10, 0.28)
	self.fx:clash(at, Color3.fromRGB(255, 226, 170), 4.5)
	Audio.parry(at)
	v.rig:hitstop(0.14)
	by.rig:hitstop(0.14)
	if mine(self, e) then
		self.cam:shake(0.42)
		self.cam:punch(0.8)
		Haptics.play("big")
	end
	if e.id == self.you then self.hud:note("صد مثالي!", Ui.C.gold) elseif e.by == self.you then self.hud:note("انصدّت ضربتك", Ui.C.red) end
end
function fxOn.deflect(self, e, v, by)
	if not by then return end
	local at = between(v, by)
	self.fx:burst("spark", at, chest(by) - chest(v), 26)
	self.fx:flash(at, ICE, 6, 0.2)
	self.fx:clash(at, ICE, 3.4)
	if mine(self, e) then self.cam:punch(0.5) Haptics.play("hit") end
	Audio.parry(at)
	if e.id == self.you then self.hud:note("انحراف! اضرب الآن", Ui.C.blue) end
end
function fxOn.superior(self, e, v, by)
	if not by then return end
	self.fx:burst("spark", between(v, by), V3(0, 1, 0), 18)
	Audio.block(true, between(v, by))
	if e.id == self.you then self.hud:note("صد متفوّق", Ui.C.gold) end
end
function fxOn.miss(self, e)
	if e.on == self.you then self.hud:note("تفاديت", Ui.C.blue) end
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
	if e.id == self.you then self.hud:note("فكّيت المسكة", Ui.C.green) end
end
function fxOn.held(self, e, v)
	Audio.one("grab", chest(v))
	Audio.grunt(v.hero.id, "effort", chest(v))
	if e.by == self.you then self.hud:note("مسكته!", Ui.C.gold) end
end
fxOn["throw"] = function(self, e, r, by, v)
	Audio.one("throw", chest(r))
	if v then self.fx:burst("dust", v.pos, V3(0, 1, 0), 10) end
end
function fxOn.stance(self, e, r) Audio.one("stance", chest(r)) end
function fxOn.wrath(self, e, r)
	self.fx:ring(r.pos, Ui.C.gold, Config.Wrath.Blast, 0.5)
	self.fx:burst("gold", chest(r), V3(0, 1, 0), 40)
	self.fx:burst("dust", r.pos, V3(0, 1, 0), 18)
	self.fx:flash(chest(r), Color3.fromRGB(255, 190, 90), 10, 0.5)
	Audio.one("wrath", chest(r))
	self.cam:shake(0.5)
	self:speak(e.id, "wrath")
end
function fxOn.wall(self, e, r)
	Audio.one("wall", r.pos)
	self.fx:burst("dust", chest(r), V3(0, 1, 0), 14)
	if mine(self, e) then self.cam:shake(0.45) end
end
function fxOn.death(self, e, r, by)
	Audio.grunt(r.hero.id, "die", chest(r))
	if mine(self, e) then
		self.cam:punch(0.9)
		Haptics.play("big")
	end
	if by and e.kind ~= "fall" then
		r.rig:hitstop(0.2)
		by.rig:hitstop(0.2)
	end
	if e.kind == "fall" then
		if mine(self, e) then self.hud:note("سقط من الحافة", Ui.C.red) end
	else
		self:after(0.9, function() Audio.one("fall", r.pos) self.fx:burst("dust", r.pos, V3(0, 1, 0), 12) end)
	end
end
function fxOn.canExecute(self, e)
	if e.id == self.you then self.execUntil = self.clock + Config.Combat.ExecuteWindow end
end
function fxOn.execute(self, e, r, _, v)
	if not v then return end
	self.execUntil = nil
	v.exec = r.hero.exec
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
	if e.id == self.you then self.hud:note(r.hero.stack and "ما فيه " .. r.hero.stack.Ar or "ما تقدر الآن", Ui.C.dim) end
end
function fxOn.reload(self, e, r) Audio.one("reload", chest(r)) end

function Core:endCine()
	if not self.cine then return end
	self.cine = nil
	self.cam.mode = "duel"
	self.hud:letterbox(false)
end

---------------------------------------------------------------- targets
function Core:cycleLock()
	if self.state ~= "match" then return end
	local list = {}
	for i, r in self.rigs do
		if r.team ~= self.team and r.last.hp and r.last.hp > 0 then list[#list + 1] = i end
	end
	table.sort(list)
	if #list == 0 then return end
	local nxt = 0
	if self.input.locked then
		local at = table.find(list, self.foe or 0) or 0
		nxt = list[at + 1] or 0 -- after the last enemy the lock is released for free look
	else
		nxt = list[1]
	end
	self.env.send.intent("lock", nxt)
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

function Core:stepMatch(dt)
	self.pingAt = self.pingAt - dt
	if self.pingAt <= 0 then
		self.pingAt = 1.5
		self.env.send.lobby("ping", self.now())
	end
	local you = self.you
	local base = (self.off and self.now() - self.off or 0)
	local rows = {}
	for i, r in self.rigs do
		-- your own fighter is shown closer to the present, so controls feel direct
		local row, x, z, yaw, ahead = self:sample(i, base - (i == you and 0.02 or DELAY))
		if row then
			rows[i] = row
			r.last = row
			local goal = V3(x, FloorY, z)
			r.pos = (r.pos - goal).Magnitude > 7 and goal or r.pos:Lerp(goal, 1 - math.exp(-28 * dt))
			r.yaw = turn(r.yaw, yaw, 1 - math.exp(-24 * dt))
			if row.fell then
				r.fall = r.fall + dt
				r.pos = V3(r.pos.X, FloorY - 30 * r.fall * r.fall, r.pos.Z)
			end
			local hero = r.hero
			r.rig:update(dt, {
				st = row.st, t = row.t + ahead, len = row.len, wind = row.wind, seq = row.seq, dir = math.max(1, row.dir), guard = math.max(1, row.guard),
				move = row.move > 0 and hero.moves[hero.moveIds[row.move]] or nil, stance = row.stance > 0 and hero.stanceIds[row.stance] or nil,
				running = row.running, winded = row.winded, execStyle = r.exec, show = i == self.victor and "victory" or nil,
			}, CF(r.pos) * CFrame.Angles(0, r.yaw, 0))
			self.fx:auraStep(r.aura, row)
			self.fx:shadowStep(r.shade, r.pos, self.low)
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
	end
	local me = rows[you]
	if self.phase == "fight" and not self.cine then self.left = math.max(0, self.left - dt) end
	if me then
		self.foe = me.target > 0 and me.target or nil
		-- the server owns the target; without one the mouse looks around instead of guarding
		self.input.locked = self.foe ~= nil or self.phase ~= "fight"
	end
	if self.cine and self.clock > self.cine.till + 0.3 then self:endCine() end

	-- close to death: colour drains and the heart is heard
	local low = 0
	if me and self.phase == "fight" and not self.cine and me.hp > 0 then low = math.clamp((0.34 - me.hp / (self.roster[you].hp or 100)) / 0.34, 0, 1) end
	World.drain(low)
	if low > 0 and self.clock > (self.heartAt or 0) then
		self.heartAt = self.clock + 1.05 - 0.4 * low
		Audio.heart(low)
	end
	self.input:hush(self.cine ~= nil or self.phase == "end" or self.cam.mode == "intro")
	if me then self.input:glow("wrath", me.wrath >= 100) end

	-- movement goes out at a steady rate, relative to the camera
	self.input:step(dt)
	self.sendAt = self.sendAt - dt
	if self.sendAt <= 0 and self.phase == "fight" then
		self.sendAt = 1 / Config.MoveSendRate
		local m = self.input.move
		local a = CFrame.Angles(0, self.cam.yaw, 0)
		local w = a.RightVector * m.X - a.LookVector * m.Y
		self.env.send.move(w.X, w.Z, self.input.sprint)
	end

	local mineR = self.rigs[you]
	local foeR = self.foe and self.rigs[self.foe]
	if self.phase == "intro" and not foeR then
		for _, r in self.rigs do if r.team ~= self.team then foeR = foeR or r end end
	end
	local ex = self.cine and self.rigs[self.cine.a] and { a = self.rigs[self.cine.a].pos, b = self.rigs[self.cine.b].pos } or nil
	self.cam:step(dt, { me = mineR.pos * V3(1, 0, 1) + V3(0, FloorY, 0), foe = foeR and foeR.pos * V3(1, 0, 1) + V3(0, FloorY, 0), look = self.input:takeLook(), ex = ex, hero = self.victor and self.rigs[self.victor].pos, heroYaw = self.victor and self.rigs[self.victor].yaw, wide = #self.roster > 2 })

	-- what should the player do right now?
	local prompt, color
	if me and not self.cine then
		local key = self.env.touch
		if me.st == S.Held and me.t <= Config.Combat.BreakWindow + Config.Combat.Ease then prompt, color = key and "فكّ المسكة: اضغط مسك" or "فكّ المسكة: E", Ui.C.red
		elseif self.execUntil and self.clock < self.execUntil then prompt, color = key and "الإجهاز: اضغط ثقيلة أو خفيفة" or "الإجهاز: زر الماوس الأيمن أو الأيسر", Ui.C.gold
		elseif me.st == S.Holding then prompt = key and "ثقيلة: ضربة مضمونة  •  مسك: رمية" or "ثقيلة: ضربة مضمونة  •  E: رمية"
		elseif me.st == S.Dead and self.phase == "fight" then prompt = "زميلك يكمل القتال" end
	end
	self.hud:prompt(prompt, color)
	-- gui positions are measured below the top bar, viewport points from the real corner
	local cam, scale = self.env.camera, self.hud.layer.scale.Scale
	local inset = self.hud.root.AbsolutePosition + game:GetService("GuiService"):GetGuiInset()
	self.hud:update(dt, {
		lead = DELAY + self.rtt, rows = rows, low = low, over = self.phase == "end", foe = self.foe, left = self.mode ~= "Training" and self.left or nil, cine = self.cine ~= nil or self.phase == "intro" and self.cam.mode == "intro",
		posOf = function(i) return self.rigs[i].pos end,
		project = self.env.project or function(w)
			local p, seen = cam:WorldToViewportPoint(w)
			if not seen then return nil end
			return Vector2.new(p.X - inset.X, p.Y - inset.Y) / scale
		end,
	})
end

function Core:step(dt)
	dt = math.min(dt, 0.1)
	self.clock = self.clock + dt
	local due = {}
	for i = #self.beats, 1, -1 do
		if self.clock >= self.beats[i].at then table.insert(due, 1, table.remove(self.beats, i)) end
	end
	for _, b in due do b.fn() end
	if self.waitUntil and self.clock > self.waitUntil then
		-- the server never answered; give the menu back instead of waiting forever
		self.waitUntil = nil
		self.menu:waiting(nil)
	end
	if self.rememberAt and self.clock > self.rememberAt then
		self.rememberAt = nil
		self.env.send.lobby("settings", self.menu:choices())
	end
	-- the curtain opens by itself once the hero is built and the saved progress is here; it never
	-- stays shut for long
	if self.curtain.shut and not self.entering then
		local waited = self.clock - self.shutAt
		if self.state == "menu" and (self.model and self.profileIn and waited > 0.25 or waited > 8) or self.state == "match" and waited > 3 then self.curtain:open(0.5) end
	end
	if self.state == "menu" then
		if self.model then
			self.model:update(dt, { st = S.Idle, t = 0, len = 0, wind = 0, seq = 0, dir = 1, guard = 1, show = "hero" }, CF(Config.Stage + V3(0, 0.95, 0)) * CFrame.Angles(0, math.pi + 0.28 + math.sin(self.clock * 0.25) * 0.1, 0))
		end
		-- the free part of the screen lies between the page's right edge and the border
		self.cam:step(dt, { centre = self.menu.page.Visible and (778 / self.menu.layer.w + 1) / 2 - 0.02 or 0.5 })
	elseif self.ready then
		self:stepMatch(dt)
	end
	self.fx:trailStep(dt)
	Audio.update(dt)
end

return Core
