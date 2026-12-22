-- OATHSTEEL input: mouse and keyboard, gamepad, and a two-thumb touch layout with a guard wheel.
local UserInputService = game:GetService("UserInputService")
local Ui = require(script.Parent.UiKit)
local new, C = Ui.new, Ui.C
local Input = {}
Input.__index = Input

local K, T = Enum.KeyCode, Enum.UserInputType
local KEYS = { [K.E] = "gb", [K.Space] = "dodge", [K.Q] = "feint", [K.F] = "special", [K.R] = "wrath" }
local PAD = { [K.ButtonR1] = "light", [K.ButtonR2] = "heavy", [K.ButtonX] = "gb", [K.ButtonA] = "dodge", [K.ButtonB] = "feint", [K.ButtonY] = "special", [K.ButtonL1] = "wrath" }

-- hooks: act(action), guard(dir), lock(), leave()
function Input.new(hooks, touch)
	local self = setmetatable({ hooks = hooks, touch = touch, on = false, locked = true, guard = 1, move = Vector2.zero, sprint = false, look = Vector2.zero, acc = Vector2.zero, sens = 1, conns = {}, keys = {} }, Input)
	if touch then self:buildTouch() end
	self:listen()
	return self
end

function Input:setGuard(d)
	if d ~= self.guard then
		self.guard = d
		if self.on then self.hooks.guard(d) end
		if self.wheel then self:paintWheel() end
	end
end
local function sector(v) -- screen vector (y down) to guard direction
	if v.Y < 0 and math.abs(v.X) < -v.Y * 1.15 then return 1 end
	return v.X < 0 and 2 or 3
end

function Input:act(a)
	if self.on and not self.quiet then self.hooks.act(a) end
end
-- between rounds and during finishers the buttons do nothing, so they leave the screen
function Input:hush(on)
	if self.quiet == on then return end
	self.quiet = on
	if self.pad then self.pad.root.Visible = self.on and not on end
end
-- lights up a touch button while its action is available
function Input:glow(id, on)
	local b = self.buttons and self.buttons[id]
	if not b or b:GetAttribute("Glow") == on then return end
	b:SetAttribute("Glow", on)
	Ui.tween(b, 0.2, { BackgroundColor3 = on and C.gold:Lerp(C.ink, 0.35) or C.panel })
	b:FindFirstChildOfClass("UIStroke").Thickness = on and 4.5 or 2.5
end

function Input:listen()
	local function on(sig, fn) self.conns[#self.conns + 1] = sig:Connect(fn) end
	on(UserInputService.InputBegan, function(i, used)
		if i.KeyCode ~= K.Unknown then self.keys[i.KeyCode] = true end
		if used or not self.on then return end
		if i.UserInputType == T.MouseButton1 then self:act("light")
		elseif i.UserInputType == T.MouseButton2 then self:act("heavy")
		elseif i.UserInputType == T.MouseButton3 then self:act("gb")
		elseif KEYS[i.KeyCode] then self:act(KEYS[i.KeyCode])
		elseif PAD[i.KeyCode] then self:act(PAD[i.KeyCode])
		elseif i.KeyCode == K.Tab or i.KeyCode == K.LeftControl or i.KeyCode == K.ButtonL2 or i.KeyCode == K.ButtonR3 then self.hooks.lock()
		elseif i.KeyCode == K.M then self.hooks.leave()
		elseif i.KeyCode == K.ButtonL3 then self.padSprint = true end
	end)
	on(UserInputService.InputEnded, function(i) self.keys[i.KeyCode] = nil end)
	on(UserInputService.WindowFocusReleased, function() table.clear(self.keys) end)
	on(UserInputService.InputChanged, function(i)
		if not self.on then return end
		if i.UserInputType == T.MouseMovement and not self.touch then
			local d = Vector2.new(i.Delta.X, i.Delta.Y) * self.sens
			if self.locked then
				-- a short flick picks the side; the pull fades so tiny drift never flips the guard
				self.acc = self.acc * 0.86 + d
				if self.acc.Magnitude > 14 then
					self:setGuard(sector(self.acc))
					self.acc = self.acc.Unit * 14
				end
			else
				self.look = self.look + d * 0.0045
			end
		elseif i.KeyCode == K.Thumbstick2 then
			local v = Vector2.new(i.Position.X, -i.Position.Y)
			self.stick2 = v
			if self.locked and v.Magnitude > 0.45 then self:setGuard(sector(v)) end
		elseif i.KeyCode == K.Thumbstick1 then
			self.stick1 = Vector2.new(i.Position.X, -i.Position.Y)
			if self.stick1.Magnitude < 0.3 then self.padSprint = false end
		end
	end)
end

function Input:step(dt)
	-- the default camera script may release the mouse; a fight needs it captured
	if self.on and not self.touch and not self.pad and UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	end
	local k = self.keys
	local x = (k[K.D] and 1 or 0) - (k[K.A] and 1 or 0)
	local y = (k[K.S] and 1 or 0) - (k[K.W] and 1 or 0)
	local v = Vector2.new(x, y)
	if self.stick1 and self.stick1.Magnitude > 0.2 then v = self.stick1 end
	if self.thumb and self.thumb.Magnitude > 0.15 then v = self.thumb end
	if v.Magnitude > 1 then v = v.Unit end
	self.move = v
	self.sprint = k[K.LeftShift] == true or self.padSprint == true or self.touchSprint == true
	if not self.locked and self.stick2 and self.stick2.Magnitude > 0.2 then self.look = self.look + self.stick2 * dt * 2.6 end
end
function Input:takeLook()
	local l = self.look
	self.look = Vector2.zero
	return l
end

function Input:enable(on)
	self.on = on
	self.move, self.thumb = Vector2.zero, nil
	if self.pad then self.pad.root.Visible = on and not self.quiet end
	if not self.touch then
		pcall(function()
			UserInputService.MouseBehavior = on and Enum.MouseBehavior.LockCenter or Enum.MouseBehavior.Default
			UserInputService.MouseIconEnabled = not on
		end)
	end
end

---------------------------------------------------------------- touch layout
function Input:buildTouch()
	local pad = Ui.layer("OathTouch", 6)
	self.pad = pad
	pad.root.Visible = false
	local root = pad.root
	local function rel(pos, frame) -- touch position to layout units from the frame's centre
		local c = frame.AbsolutePosition + frame.AbsoluteSize / 2
		return (Vector2.new(pos.X, pos.Y) - c) / pad.scale.Scale
	end

	-- movement: a stick that appears where the left thumb lands
	local zone = new("Frame", { Name = "MoveZone", BackgroundTransparency = 1, Size = UDim2.fromScale(0.42, 0.72), Position = UDim2.fromScale(0, 0.28), Active = true, Parent = root })
	local base = new("Frame", { Size = UDim2.fromOffset(150, 150), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 150, 1, -150), BackgroundColor3 = C.black, BackgroundTransparency = 0.65, Parent = zone }, { Ui.corner(75), Ui.stroke(C.text, 2, 0.6) })
	local knob = new("Frame", { Size = UDim2.fromOffset(62, 62), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = C.text, BackgroundTransparency = 0.35, Parent = base }, { Ui.corner(31) })
	local moveTouch, startPos
	zone.InputBegan:Connect(function(i)
		if i.UserInputType ~= T.Touch or moveTouch then return end
		moveTouch = i
		local o = (Vector2.new(i.Position.X, i.Position.Y) - zone.AbsolutePosition) / pad.scale.Scale
		base.Position = UDim2.fromOffset(o.X, o.Y)
		startPos = Vector2.new(i.Position.X, i.Position.Y)
		self.thumb = Vector2.zero
	end)

	-- guard wheel: hold the right thumb on it and push toward a side
	local R = 112
	local wheel = new("Frame", { Name = "GuardWheel", Size = UDim2.fromOffset(R * 2, R * 2), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -150, 1, -150), BackgroundColor3 = C.black, BackgroundTransparency = 0.55, Active = true, Parent = root }, { Ui.corner(R), Ui.stroke(C.gold, 2, 0.45) })
	self.wheel = { frame = wheel, seg = {} }
	for d, a in { 0, -120, 120 } do
		local rad = math.rad(a)
		local f = new("Frame", { Size = UDim2.fromOffset(104, 20), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, math.sin(rad) * 68, 0.5, -math.cos(rad) * 68), Rotation = a, BackgroundColor3 = C.text, BackgroundTransparency = 0.6, Parent = wheel }, { Ui.corner(10) })
		self.wheel.seg[d] = f
	end
	local dot = new("Frame", { Size = UDim2.fromOffset(54, 54), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = C.gold, BackgroundTransparency = 0.25, Parent = wheel }, { Ui.corner(27) })
	local wheelTouch
	local function steer(i)
		local v = rel(i.Position, wheel)
		local m = math.min(v.Magnitude, R - 26)
		local o = v.Magnitude > 0 and v.Unit * m or Vector2.zero
		dot.Position = UDim2.new(0.5, o.X, 0.5, o.Y)
		if v.Magnitude > 20 then self:setGuard(sector(v)) end
	end
	wheel.InputBegan:Connect(function(i)
		if i.UserInputType ~= T.Touch or wheelTouch then return end
		wheelTouch = i
		steer(i)
	end)

	-- free look while not locked on: drag anywhere on the right side
	local lookTouch, lookAt
	local lookZone = new("Frame", { Name = "LookZone", BackgroundTransparency = 1, Size = UDim2.fromScale(0.5, 0.55), Position = UDim2.fromScale(0.5, 0), ZIndex = 0, Active = false, Parent = root })
	lookZone.InputBegan:Connect(function(i)
		if i.UserInputType == T.Touch and not lookTouch and not self.locked then lookTouch, lookAt = i, i.Position end
	end)
	self.conns[#self.conns + 1] = UserInputService.InputChanged:Connect(function(i)
		if i == moveTouch then
			local v = (Vector2.new(i.Position.X, i.Position.Y) - startPos) / pad.scale.Scale / 62
			self.touchSprint = v.Magnitude > 1.55 and v.Y < -1.1 -- push far forward to run
			if v.Magnitude > 1 then v = v.Unit end
			self.thumb = v
			knob.Position = UDim2.new(0.5, v.X * 48, 0.5, v.Y * 48)
		elseif i == wheelTouch then steer(i)
		elseif i == lookTouch then
			local d = i.Position - lookAt
			lookAt = i.Position
			self.look = self.look + Vector2.new(d.X, d.Y) * 0.006
		end
	end)
	self.conns[#self.conns + 1] = UserInputService.InputEnded:Connect(function(i)
		if i == moveTouch then
			moveTouch, self.thumb, self.touchSprint = nil, nil, false
			knob.Position = UDim2.fromScale(0.5, 0.5)
			base.Position = UDim2.new(0, 150, 1, -150)
		elseif i == wheelTouch then
			wheelTouch = nil
			dot.Position = UDim2.fromScale(0.5, 0.5)
		elseif i == lookTouch then lookTouch = nil end
	end)

	-- action buttons on an arc the same thumb can reach
	local function button(id, Ar, En, x, y, r, color)
		local b = new("TextButton", { Name = id, Text = "", Size = UDim2.fromOffset(r * 2, r * 2), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, x, 1, y), BackgroundColor3 = C.panel, BackgroundTransparency = 0.25, Parent = root }, { Ui.corner(r), Ui.stroke(color or C.line, 2.5, 0.1) })
		Ui.text({ Size = UDim2.new(1, -4, 0, 24), Position = UDim2.new(0, 2, 0.5, -20), Text = Ar, FontFace = Ui.Bold, TextSize = r > 38 and 19 or 16, TextWrapped = false, Parent = b })
		Ui.text({ Name = "En", Size = UDim2.new(1, -4, 0, 14), Position = UDim2.new(0, 2, 0.5, 5), Text = En, TextSize = 11, TextColor3 = C.dim, TextWrapped = false, Parent = b })
		b.InputBegan:Connect(function(i)
			if i.UserInputType ~= T.Touch and i.UserInputType ~= T.MouseButton1 then return end
			b.BackgroundTransparency, b.Size = 0, UDim2.fromOffset(r * 1.76, r * 1.76)
			Ui.tween(b, 0.18, { Size = UDim2.fromOffset(r * 2, r * 2) }, Enum.EasingStyle.Back)
			if id == "lock" then
				if self.on then self.hooks.lock() end
			else
				self:act(id)
			end
		end)
		b.InputEnded:Connect(function() b.BackgroundTransparency = 0.25 end)
		return b
	end
	self.buttons = {
		light = button("light", "خفيفة", "LIGHT", -318, -96, 46, C.text),
		heavy = button("heavy", "ثقيلة", "HEAVY", -312, -204, 46, C.red),
		gb = button("gb", "مسك", "GUARDBREAK", -236, -296, 40, C.orange),
		dodge = button("dodge", "تفادي", "DODGE", -136, -322, 40, C.blue),
		feint = button("feint", "خدعة", "FEINT", -46, -296, 34, C.dim),
		special = button("special", "مهارة", "SKILL", -412, -148, 38, C.gold),
		wrath = button("wrath", "غضب", "WRATH", -408, -246, 34, C.gold),
		lock = button("lock", "قفل", "LOCK-ON", -46, -376, 32, C.green),
	}
	self:paintWheel()
end

function Input:paintWheel()
	for d, f in self.wheel.seg do
		local on = d == self.guard
		f.BackgroundColor3 = on and C.gold or C.text
		f.BackgroundTransparency = on and 0 or 0.65
	end
end

function Input:destroy()
	for _, c in self.conns do c:Disconnect() end
	if self.pad then self.pad.gui:Destroy() end
end

return Input
