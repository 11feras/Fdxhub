-- OATHSTEEL input: PlayStation and Xbox pads, mouse and keyboard, and a two-thumb touch layout.
-- It follows whatever the player used last and speaks to the game in actions, never in buttons.
--
-- Pad:      L2 lock on, right stick guard side (down: full guard), R1 light, R2 heavy and parry, R1 together
--           with R2 or L1 zone attack, Square guardbreak (left stick up and Square: bash), Cross dodge, Circle feint,
--           Triangle revenge, L1 skill, L3 sprint, R3 next enemy, Share pause; in Dominion the directional
--           buttons call the four feats
-- Keyboard: mouse guard side, left and right click (both: zone attack, also Z), E guardbreak, Space dodge, C full
--           guard, Q feint, F skill, R revenge, Tab lock, T next enemy, Shift sprint, M pause, 1 to 4 feats
local UserInputService = game:GetService("UserInputService")
local Ui = require(script.Parent.UiKit)
local Glyph = require(script.Parent.Glyph)
local Haptics = require(script.Parent.Haptics)
local Focus = require(script.Parent.Focus)
local new, C = Ui.new, Ui.C
local Input = {}
Input.__index = Input

local K, T = Enum.KeyCode, Enum.UserInputType
local KEYS = { [K.E] = "gb", [K.Space] = "dodge", [K.Q] = "feint", [K.X] = "feint", [K.F] = "special", [K.R] = "wrath", [K.Z] = "zone" }
local SIDES = { [K.Up] = 1, [K.Left] = 2, [K.Right] = 3 }
local PAD = { [K.ButtonR1] = "light", [K.ButtonR2] = "heavy", [K.ButtonX] = "gb", [K.ButtonA] = "dodge", [K.ButtonB] = "feint", [K.ButtonY] = "wrath", [K.ButtonL1] = "special" }
local MENU = { [K.ButtonA] = "pick", [K.Return] = "pick", [K.KeypadEnter] = "pick", [K.ButtonB] = "back", [K.Backspace] = "back", [K.ButtonL1] = "prev", [K.ButtonR1] = "next", [K.Z] = "prev", [K.C] = "next" }
local WAY = { [K.DPadUp] = "up", [K.DPadDown] = "down", [K.DPadLeft] = "left", [K.DPadRight] = "right", [K.Up] = "up", [K.Down] = "down", [K.Left] = "left", [K.Right] = "right" }
local FEAT = { [K.DPadLeft] = 1, [K.DPadUp] = 2, [K.DPadRight] = 3, [K.DPadDown] = 4, [K.One] = 1, [K.Two] = 2, [K.Three] = 3, [K.Four] = 4 }
local TWIN = { light = { "heavy", "special" }, heavy = { "light" }, special = { "light" } } -- R1 with R2, or R1 with L1
local CHORD = 0.11 -- two of them pressed this close together are one zone attack
local PAUSE = { [K.ButtonSelect] = true, [K.M] = true, [K.P] = true }

-- a push of the stick, a finger or the mouse (x right, y down) as a guard side. Up is a wide cone, and
-- a side is a little harder to leave than to enter, so a thumb near a border never makes it flicker.
local function sector(v, now)
	local a = math.deg(math.atan2(v.X, -v.Y))
	if math.abs(a) < (now == 1 and 58 or 46) then return 1 end
	if math.abs(a) > 160 and now ~= 1 then return now end
	return a < 0 and 2 or 3
end
Input.sector = sector
-- pulled straight down: the full guard. Easier to keep than to enter, so a side is never lost to it by accident
local function low(v, now) return math.abs(math.deg(math.atan2(v.X, -v.Y))) > (now and 128 or 148) end

-- hooks: act(action), guard(side), lock(on), target(), feat(n), pause(), ui(what, value), device(name),
-- pad(connected): a controller was connected or lost
function Input.new(hooks, touch)
	local self = setmetatable({
		hooks = hooks, touch = touch, on = false, held = false, quiet = false,
		free = false, -- true while nobody is locked on: the right hand looks around instead of guarding
		want = true, lockMode = "Hold", guard = 1, sens = 1,
		dead = 0.2, swift = 1, -- the right stick: how far it may rest from the middle, and how quickly it answers
		move = Vector2.zero, look = Vector2.zero, cursor = Vector2.zero, stick1 = Vector2.zero, stick2 = Vector2.zero,
		sprint = false, keys = {}, conns = {}, buttons = {}, navT = 0,
		clock = 0, hit = { light = -1, heavy = -1, special = -1 }, down = nil, braced = false, -- down: since when the stick or finger is pulled down
	}, Input)
	local start = touch and "touch" or "keys"
	pcall(function()
		if #UserInputService:GetConnectedGamepads() > 0 and (touch or UserInputService.PreferredInput == Enum.PreferredInput.Gamepad) then start = "pad" end
	end)
	self:use(start)
	self:listen()
	-- a pad that was there before the game started is greeted like one that has just been plugged in
	if start == "pad" then task.defer(function() self:greet(true) end) end
	return self
end

-- the player picked up another device: signs, rumble and on-screen buttons follow
function Input:resetPresses()
	table.clear(self.keys)
	self.hit.light, self.hit.heavy, self.hit.special = -1, -1, -1
	self.down, self.padSprint, self.touchSprint, self.thumb = nil, false, false, nil
	self.move, self.stick1, self.stick2 = Vector2.zero, Vector2.zero, Vector2.zero
	self.sprint = false
	if self.releaseTouches then self.releaseTouches() end
end
function Input:use(device)
	if self.device == device then return end
	self:resetPresses()
	self.device = device
	Glyph.device = device
	if Haptics.pad and device ~= "pad" then Haptics.stop() end
	Haptics.pad = device == "pad"
	self.nav = device == "pad"
	self:dress()
	self.hooks.device(device)
end
-- tells the player once that the controller was found, and once when it is gone
function Input:greet(on)
	if (self.greeted or false) == on then return end
	self.greeted = on
	self.hooks.pad(on)
end
function Input:fighting() return self.on and not self.held end

-- shows what belongs to the moment: touch buttons, a captured mouse, or the menu focus
function Input:dress()
	local fight = self:fighting()
	if fight and self.device == "touch" and not self.pad then self:buildTouch() end
	if self.pad then self.pad.root.Visible = fight and self.device == "touch" and not self.quiet and not self.resting end
	Focus.enable(not fight and self.nav == true)
	local mouse = self.device == "keys" and not fight
	if mouse ~= self.mouseOn then
		self.mouseOn = mouse
		pcall(function()
			UserInputService.MouseBehavior = fight and self.device == "keys" and Enum.MouseBehavior.LockCenter or Enum.MouseBehavior.Default
			UserInputService.MouseIconEnabled = mouse
		end)
	end
end
function Input:enable(on)
	self.on = on
	self:resetPresses()
	self.want, self.navDir = true, nil
	self:dress()
end
-- a menu opened on top of the fight
function Input:pause(on)
	self.held = on
	self.navDir, self.navT = nil, 0.3
	self:resetPresses()
	self:dress()
end
-- between rounds and during finishers the buttons do nothing, so they leave the screen
function Input:hush(on)
	if self.quiet == on then return end
	self.quiet = on
	self:dress()
end

function Input:setGuard(d)
	if d == self.guard then return end
	self.guard = d
	if self.on then self.hooks.guard(d) end
	self:paint()
end
function Input:act(a)
	if self:fighting() and not self.quiet then self.hooks.act(a) end
end
-- an attack button. The first of two acts at once, so nothing feels late; the second one, when it follows
-- closely enough, turns the blow into a zone attack
function Input:strike(a)
	-- Touch has its own Zone button. A fast thumb roll is always two presses.
	if self.device == "touch" then return self:act(a) end
	if not self:fighting() or self.quiet then return end
	local both = false
	for _, other in TWIN[a] do
		if self.clock - self.hit[other] <= CHORD then both, self.hit[other] = true, -1 end
	end
	self.hit[a] = both and -1 or self.clock
	self:act(both and "zone" or a)
end
-- guardbreak; with the left stick pushed up it is the bash of the hero
function Input:grab()
	local s = self.stick1
	self:act(self.device == "pad" and not self.free and s.Y < -0.75 and math.abs(s.X) < 0.5 and "bash" or "gb")
end
function Input:press(a)
	if TWIN[a] then self:strike(a) elseif a == "gb" then self:grab() else self:act(a) end
end
-- the full guard stays up while it is held; letting go always counts
function Input:brace(on)
	if self.braced == on then return end
	-- while the fight has not begun it is refused, and asked for again with the next frame
	if self.hooks.act(on and "full" or "open") == false and on then return end
	self.braced = on
	self:paint()
end

---------------------------------------------------------------- lock on
function Input:wish(on)
	-- pressed again while nobody is near: look for somebody further away
	if self.want == on and not (on and self.free) then return end
	self.want = on
	self.hooks.lock(on)
end
-- every fight starts locked on. Hold: from its first use the lock lasts only while L2 is down.
-- Toggle: each press changes it. Always: it never lets go and L2 picks the next enemy.
function Input:trigger(down)
	if self.lockMode == "Always" then
		if down then self.hooks.target() end
	elseif self.lockMode == "Toggle" then
		if down then self:wish(self.free or not self.want) end
	else
		self:wish(down)
	end
end

---------------------------------------------------------------- events in, actions out
function Input:key(code, down)
	if not down and PAD[code] and TWIN[PAD[code]] then self.hit[PAD[code]] = -1 end
	if down and self.keys[code] and PAD[code] then return end
	self.keys[code] = down or nil
	local fight = self:fighting()
	if PAUSE[code] then
		if down and self.on then self.hooks.pause() end
		return
	end
	if not fight then
		if not down then return end
		if WAY[code] then self.nav = true self:dress() end
		if MENU[code] then self.hooks.ui(MENU[code]) end
		return
	end
	if code == K.ButtonL2 then return self:trigger(down) end
	if not down then return end
	if KEYS[code] then self:press(KEYS[code])
	elseif PAD[code] then self:press(PAD[code])
	elseif SIDES[code] then self:setGuard(SIDES[code])
	elseif code == K.ButtonR3 or code == K.T then self.hooks.target()
	elseif code == K.ButtonL3 then self.padSprint = not self.padSprint
	elseif code == K.Tab or code == K.LeftControl then
		if self.lockMode == "Always" then self.hooks.target() else self:wish(self.free or not self.want) end
	elseif FEAT[code] then self:feat(FEAT[code])
	end
end
function Input:feat(n)
	if self:fighting() and not self.quiet and self.hooks.feat then self.hooks.feat(n) end
end
function Input:click(button)
	if self:fighting() then self:press(button) end
end
function Input:mouse(d)
	if not self:fighting() then return end
	d = d * self.sens
	if self.free then
		self.look = self.look + d * 0.0045
		return
	end
	-- an invisible point follows the mouse inside a small circle; the side it rests in is the guard
	local p = self.cursor + d
	if p.Magnitude > 34 then p = p.Unit * 34 end
	self.cursor = p
	if p.Magnitude > 15 then self:setGuard(sector(p, self.guard)) end
end
function Input:stick(n, v)
	if n == 1 then
		self.stick1 = v
		if v.Magnitude < 0.3 then self.padSprint = false end
	else
		self.stick2 = v
		-- inside the dead zone nothing happens; past it a push counts sooner the higher the sensitivity
		local far = self:fighting() and not self.free and v.Magnitude > self:reach()
		local down = far and low(v, self.braced)
		self.down = down and (self.down or self.clock) or nil
		if far and not down then self:setGuard(sector(v, self.guard)) end
	end
end

-- how far the right stick must be pushed to choose a side
function Input:reach()
	return math.clamp(self.dead + 0.18 / self.swift, 0.08, 0.92)
end
-- the right stick without its dead zone, 0 to 1, for looking around
function Input:swing()
	local s, dead = self.stick2, self.dead
	if s.Magnitude <= dead then return Vector2.zero end
	return s.Unit * math.min(1, (s.Magnitude - dead) / (1 - dead)) * self.swift
end

function Input:listen()
	local function on(sig, fn) self.conns[#self.conns + 1] = sig:Connect(fn) end
	local U = UserInputService
	local function isPad(i) return i.UserInputType.Value >= T.Gamepad1.Value and i.UserInputType.Value <= T.Gamepad8.Value end
	-- phones report a finger as a mouse as well; only a device with a real mouse may switch to it
	local function noMouse() return self.touch and not U.MouseEnabled end
	on(U.InputBegan, function(i, used)
		local t = i.UserInputType
		if t == T.Touch then self:use("touch")
		elseif isPad(i) then
			self:use("pad")
			self:greet(true)
			self:key(i.KeyCode, true)
		elseif t == T.Keyboard then
			self:use("keys")
			if not used then self:key(i.KeyCode, true) end
		elseif (t == T.MouseButton1 or t == T.MouseButton2 or t == T.MouseButton3) and not noMouse() then
			self:use("keys")
			if not used then self:click(t == T.MouseButton1 and "light" or t == T.MouseButton2 and "heavy" or "gb") end
		end
	end)
	on(U.InputEnded, function(i)
		if i.UserInputType == T.MouseButton1 then self.hit.light = -1
		elseif i.UserInputType == T.MouseButton2 then self.hit.heavy = -1
		elseif i.KeyCode.Value ~= 0 then self:key(i.KeyCode, false) end
	end)
	on(U.InputChanged, function(i)
		if i.UserInputType == T.MouseMovement then
			if noMouse() then return end
			if self.device ~= "keys" and i.Delta.Magnitude > 3 then self:use("keys") end
			if self.nav and not self:fighting() and i.Delta.Magnitude > 1 then self.nav = false self:dress() end
			self:mouse(Vector2.new(i.Delta.X, i.Delta.Y))
		elseif i.KeyCode == K.Thumbstick1 or i.KeyCode == K.Thumbstick2 then
			local v = Vector2.new(i.Position.X, -i.Position.Y)
			if v.Magnitude > 0.35 then self:use("pad") self:greet(true) end
			if self.device == "pad" then self:stick(i.KeyCode == K.Thumbstick1 and 1 or 2, v) end
		end
	end)
	on(U.WindowFocusReleased, function() self:resetPresses() end)
	on(U.GamepadConnected, function()
		self:use("pad")
		self.greeted = false
		self:greet(true)
	end)
	on(U.GamepadDisconnected, function()
		local ok, left = pcall(function() return #U:GetConnectedGamepads() end)
		if ok and left > 0 then return end -- another one is still there
		self:greet(false)
		if self.device ~= "pad" then return end
		self:use(self.touch and "touch" or "keys")
		if self:fighting() then self.hooks.pause(true) end
	end)
end

function Input:step(dt)
	local k = self.keys
	Haptics.step(dt)
	self.clock = self.clock + dt
	-- a stick on its way from one side to the other passes the bottom; only a pull that stays counts
	self:brace(self:fighting() and not self.quiet and not self.free and (k[K.C] == true or self.down ~= nil and self.clock - self.down > 0.05))
	if not self:fighting() then
		self.move, self.sprint = Vector2.zero, false
		-- menus: one step at once, then a steady repeat while the stick or arrow is held
		local dir
		for code, w in WAY do if k[code] then dir = w end end
		local s = self.stick1
		if not dir and s.Magnitude > 0.55 then dir = math.abs(s.X) > math.abs(s.Y) and (s.X > 0 and "right" or "left") or s.Y > 0 and "down" or "up" end
		if dir ~= self.navDir then
			self.navDir, self.navT = dir, 0.36
			if dir then self.hooks.ui("move", dir) end
		elseif dir then
			self.navT = self.navT - dt
			if self.navT <= 0 then
				self.navT = 0.1
				self.hooks.ui("move", dir)
			end
		end
		if math.abs(self.stick2.Y) > 0.25 then self.hooks.ui("scroll", self.stick2.Y * dt * 900) end
		if math.abs(self.stick2.X) > 0.2 then self.hooks.ui("turn", self.stick2.X * dt * 3.4) end
		return
	end
	-- the default camera script may release the mouse; a fight needs it captured
	if self.device == "keys" and UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	end
	self:readMove()
	if self.free then self.look = self.look + self:swing() * dt * 2.8 end
end

-- Also sample at the button edge, before the next render frame.
function Input:readMove()
	local k = self.keys
	local v = Vector2.new((k[K.D] and 1 or 0) - (k[K.A] and 1 or 0), (k[K.S] and 1 or 0) - (k[K.W] and 1 or 0))
	local s = self.stick1
	if s.Magnitude > 0.2 then v = s.Unit * math.clamp((s.Magnitude - 0.2) / 0.65, 0, 1) end
	if self.thumb and self.thumb.Magnitude > 0.15 then v = self.thumb end
	if v.Magnitude > 1 then v = v.Unit end
	self.move = v
	self.sprint = k[K.LeftShift] == true or self.padSprint == true or self.touchSprint == true
	return self.move
end
function Input:takeLook()
	local l = self.look
	self.look = Vector2.zero
	return l
end

---------------------------------------------------------------- touch layout
-- sizes are layout units, close to one point on a phone; everything important is at least 58 wide
function Input:buildTouch()
	local pad = Ui.layer("OathTouch", 6)
	self.pad = pad
	local root = pad.root
	local function units(pos, from) return (Vector2.new(pos.X, pos.Y) - from) / pad.scale.Scale end

	-- movement: a stick that appears where the left thumb lands
	-- on a square screen it rests further out, so the advice fits between it and the buttons
	local function home() return UDim2.new(0, pad.w < 780 and 84 or 116, 1, -122) end
	local zone = new("Frame", { Name = "MoveZone", BackgroundTransparency = 1, Size = UDim2.fromScale(0.44, 0.62), Position = UDim2.fromScale(0, 0.38), Active = true, Parent = root })
	local base = new("Frame", { Size = UDim2.fromOffset(136, 136), AnchorPoint = Vector2.new(0.5, 0.5), Position = home(), BackgroundColor3 = C.black, BackgroundTransparency = 0.62, Parent = zone }, { Ui.corner(68), Ui.stroke(C.text, 2, 0.55) })
	local knob = new("Frame", { Size = UDim2.fromOffset(60, 60), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = C.text, BackgroundTransparency = 0.3, Parent = base }, { Ui.corner(30) })
	local run = Ui.text({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -6), Size = UDim2.fromOffset(90, 20), Text = "RUN", FontFace = Ui.Bold, TextSize = 14, TextColor3 = C.gold, Visible = false, Parent = base })
	local moveTouch, startPos
	pad.onFit = function() if not moveTouch then base.Position = home() end end
	zone.InputBegan:Connect(function(i)
		if i.UserInputType ~= T.Touch or moveTouch then return end
		moveTouch = i
		startPos = Vector2.new(i.Position.X, i.Position.Y)
		local o = units(i.Position, zone.AbsolutePosition)
		base.Position = UDim2.fromOffset(o.X, o.Y)
		self.thumb = Vector2.zero
	end)

	-- the guard pad has the same three blades as the sign over the enemy: tap one or slide toward it
	local R = 86
	local wheel = new("Frame", { Name = "GuardPad", Size = UDim2.fromOffset(R * 2, R * 2), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -106, 1, -108), BackgroundColor3 = C.black, BackgroundTransparency = 0.45, Active = true, Parent = root }, { Ui.corner(R), Ui.stroke(C.gold, 2, 0.35) })
	self.seg = {}
	for d, a in { 0, -120, 120 } do
		local rad = math.rad(a)
		self.seg[d] = new("Frame", { Size = UDim2.fromOffset(94, 26), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, math.sin(rad) * 53, 0.5, -math.cos(rad) * 53), Rotation = a, BackgroundColor3 = C.text, BackgroundTransparency = 0.65, Parent = wheel }, { Ui.corner(13), Ui.stroke(C.black, 1.5, 0.4) })
	end
	-- between the lower two blades: slide down there and stay for the full guard
	self.wall = new("Frame", { Size = UDim2.fromOffset(46, 20), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 66), BackgroundColor3 = C.panel, BackgroundTransparency = 0.2, ZIndex = 2, Parent = wheel }, { Ui.corner(6), Ui.stroke(C.gold, 1.5, 0.3) })
	Ui.text({ Name = "Word", Size = UDim2.fromScale(1, 1), Text = "FULL", FontFace = Ui.Bold, TextSize = 11, TextColor3 = C.gold, TextWrapped = false, ZIndex = 3, Parent = self.wall })
	local dot = new("Frame", { Size = UDim2.fromOffset(40, 40), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = C.gold, BackgroundTransparency = 0.35, ZIndex = 3, Parent = wheel }, { Ui.corner(20) })
	local wheelTouch, lookAt
	local function steer(i)
		if self.free then
			-- nobody is locked on: the pad turns the camera
			local p = Vector2.new(i.Position.X, i.Position.Y)
			if lookAt then self.look = self.look + (p - lookAt) * 0.008 end
			lookAt = p
			return
		end
		local v = units(i.Position, wheel.AbsolutePosition + wheel.AbsoluteSize / 2)
		local m = math.min(v.Magnitude, R - 24)
		local o = v.Magnitude > 0 and v.Unit * m or Vector2.zero
		dot.Position = UDim2.new(0.5, o.X, 0.5, o.Y)
		local down = v.Magnitude > 26 and low(v, self.braced)
		self.down = down and (self.down or self.clock) or nil
		if v.Magnitude > 16 and not down then self:setGuard(sector(v, self.guard)) end
	end
	wheel.InputBegan:Connect(function(i)
		if i.UserInputType ~= T.Touch or wheelTouch then return end
		wheelTouch, lookAt = i, nil
		steer(i)
	end)

	-- free look: drag anywhere on the upper right side
	local lookTouch, lookPos
	self.releaseTouches = function()
		moveTouch, wheelTouch, lookTouch = nil, nil, nil
		knob.Position, dot.Position = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
		run.Visible, base.Position = false, home()
	end
	local lookZone = new("Frame", { Name = "LookZone", BackgroundTransparency = 1, Size = UDim2.fromScale(0.5, 0.5), Position = UDim2.fromScale(0.5, 0), ZIndex = 0, Active = false, Parent = root })
	lookZone.InputBegan:Connect(function(i)
		if i.UserInputType == T.Touch and not lookTouch and self.free then lookTouch, lookPos = i, i.Position end
	end)
	self.conns[#self.conns + 1] = UserInputService.InputChanged:Connect(function(i)
		if i == moveTouch then
			local v = units(i.Position, startPos) / 54
			self.touchSprint = v.Magnitude > 1.6 and v.Y < -1.15 -- push far forward to run
			run.Visible = self.touchSprint
			if v.Magnitude > 1 then v = v.Unit end
			self.thumb = v
			knob.Position = UDim2.new(0.5, v.X * 44, 0.5, v.Y * 44)
		elseif i == wheelTouch then steer(i)
		elseif i == lookTouch then
			local d = i.Position - lookPos
			lookPos = i.Position
			self.look = self.look + Vector2.new(d.X, d.Y) * 0.006
		end
	end)
	self.conns[#self.conns + 1] = UserInputService.InputEnded:Connect(function(i)
		if i == moveTouch then
			moveTouch, self.thumb, self.touchSprint = nil, nil, false
			run.Visible = false
			knob.Position = UDim2.fromScale(0.5, 0.5)
			base.Position = home()
		elseif i == wheelTouch then
			wheelTouch, self.down = nil, nil
			dot.Position = UDim2.fromScale(0.5, 0.5)
		elseif i == lookTouch then lookTouch = nil end
	end)

	-- the attacks stand on an arc around the pad, so the same thumb reaches them
	local function button(id, label, x, y, r, color)
		local b = new("TextButton", { Name = id, Text = "", Size = UDim2.fromOffset(r * 2, r * 2), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, x, 1, y), BackgroundColor3 = C.panel, BackgroundTransparency = 0.18, Parent = root }, { Ui.corner(r), Ui.stroke(color, 2.5, 0.05) })
		b.Selectable = false
		Ui.emblem(b, id, r * 0.92, color:Lerp(C.white, 0.35), { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -r * 0.2), ZIndex = 2 })
		Ui.text({ Size = UDim2.new(1, 0, 0, 14), Position = UDim2.new(0, 0, 0.5, r * 0.34), Text = label, FontFace = Ui.Bold, TextSize = 11, TextWrapped = false, ZIndex = 2, Parent = b })
		local size = UDim2.fromOffset(r * 2, r * 2)
		b.InputBegan:Connect(function(i)
			if i.UserInputType ~= T.Touch and i.UserInputType ~= T.MouseButton1 then return end
			b.BackgroundColor3, b.Size = color:Lerp(C.ink, 0.4), UDim2.fromOffset(r * 1.76, r * 1.76)
			Ui.tween(b, 0.18, { Size = size, BackgroundColor3 = b:GetAttribute("Glow") and C.gold:Lerp(C.ink, 0.35) or C.panel }, Enum.EasingStyle.Back)
			if id == "lock" then
				if self.lockMode == "Always" then self.hooks.target() elseif self:fighting() then self:wish(self.free or not self.want) end
			else
				self:press(id)
			end
		end)
		self.buttons[id] = b
		return b
	end
	button("heavy", "HEAVY", -234, -80, 36, C.red)
	button("light", "LIGHT", -229, -160, 36, C.text)
	button("dodge", "DODGE", -178, -219, 33, C.blue)
	button("gb", "BREAK", -103, -241, 33, C.orange)
	button("special", "SKILL", -262, -236, 31, C.gold)
	button("feint", "FEINT", -311, -122, 31, C.dim).Visible = false
	button("zone", "ZONE", -311, -122, 29, C.red) -- the same place as the feint: there is only ever use for one of them
	button("wrath", "REVENGE", -34, -216, 29, C.gold).Visible = false
	button("lock", "LOCK", -34, -284, 25, C.green)
	self:paint()
	if self.spots then self:hotspots(self.spots) end
end
-- places that answer to a finger with a feat; the fight screen draws what is there. rects: { {x, y, size}, ... }
-- lying on the ground: the buttons leave the screen until we stand again
function Input:rest(on)
	if self.resting == on then return end
	self.resting = on
	self:dress()
end
function Input:hotspots(rects)
	self.spots = rects
	if not self.pad then return end
	for _, b in self.spotted or {} do b:Destroy() end
	self.spotted = {}
	for n, r in rects or {} do
		local b = new("TextButton", { Name = "feat" .. n, Text = "", Position = UDim2.fromOffset(r[1], r[2]), Size = UDim2.fromOffset(r[3], r[3]), BackgroundTransparency = 1, ZIndex = 3, Parent = self.pad.root })
		b.Selectable = false
		b.InputBegan:Connect(function(i)
			if i.UserInputType == T.Touch or i.UserInputType == T.MouseButton1 then self:feat(n) end
		end)
		self.spotted[n] = b
	end
end

-- lights up a touch button while its action is worth pressing
function Input:glow(id, on)
	local b = self.buttons[id]
	if not b or (b:GetAttribute("Glow") or false) == on then return end
	b:SetAttribute("Glow", on)
	Ui.tween(b, 0.12, { BackgroundColor3 = on and C.gold:Lerp(C.ink, 0.35) or C.panel })
	b:FindFirstChildOfClass("UIStroke").Thickness = on and 4.5 or 2.5
end
function Input:show(id, on)
	local b = self.buttons[id]
	if b and b.Visible ~= on then b.Visible = on end
end
-- side: the one the enemy is about to hit (nil for none); now: the parry window is open;
-- hard: it goes through a block, so the pad shows orange like every other sign on the screen
function Input:threat(side, now, hard)
	if self.danger == side and self.white == now and self.hard == hard then return end
	self.danger, self.white, self.hard = side, now, hard
	self:paint()
end
function Input:paint()
	if not self.seg then return end
	self.wall.BackgroundColor3 = self.braced and C.gold or C.panel
	self.wall.Word.TextColor3 = self.braced and C.black or C.gold
	for d, f in self.seg do
		local mine, hot = d == self.guard or self.braced, d == self.danger
		f.BackgroundColor3 = hot and (self.white and C.white or self.hard and C.orange or C.red) or mine and C.gold or C.text
		f.BackgroundTransparency = (mine or hot) and 0 or 0.65
		local s = f:FindFirstChildOfClass("UIStroke")
		s.Color, s.Thickness = mine and hot and C.gold or C.black, mine and hot and 4 or 1.5
	end
end

function Input:destroy()
	for _, c in self.conns do c:Disconnect() end
	if self.pad then self.pad.gui:Destroy() end
	Haptics.stop()
end

return Input
