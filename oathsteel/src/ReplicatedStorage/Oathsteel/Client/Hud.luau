-- OATHSTEEL fight interface.
-- The sign over the enemy is a triangle of three blades: the outer ones are the enemy, the gold inner one
-- is your guard. A blow shows as an arrow that travels into the side it will hit: red to block, white at
-- the moment to parry, orange when only a dodge helps. One line of text says the same in words.
local Config = require(script.Parent.Parent.Shared.Config)
local Heroes = require(script.Parent.Parent.Shared.Heroes)
local Ui = require(script.Parent.UiKit)
local Glyph = require(script.Parent.Glyph)
local new, C = Ui.new, Ui.C
local S = Config.State
local Hud = {}
Hud.__index = Hud

local ANG = { 0, -120, 120 }
local SIDE = { "UP", "LEFT", "RIGHT" }
local HALF = Vector2.new(0.5, 0.5)

local function blade(parent, dir, radius, len, thick, z)
	local a = math.rad(ANG[dir])
	local f = new("Frame", { AnchorPoint = HALF, Size = UDim2.fromOffset(len, thick), Position = UDim2.new(0.5, math.sin(a) * radius, 0.5, -math.cos(a) * radius), Rotation = ANG[dir], BackgroundColor3 = C.text, BackgroundTransparency = 0.72, ZIndex = z, Parent = parent }, { Ui.corner(thick * 0.32), Ui.stroke(C.black, 2, 0.35) })
	local fill = new("Frame", { AnchorPoint = HALF, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.red, ZIndex = z + 1, Parent = f }, { Ui.corner(thick * 0.32) })
	return { f = f, fill = fill, stroke = f:FindFirstChildOfClass("UIStroke") }
end
-- an arrow head that points to the middle of the sign
local function arrow(parent, z)
	local f = new("Frame", { AnchorPoint = HALF, Size = UDim2.fromOffset(44, 44), BackgroundTransparency = 1, Visible = false, ZIndex = z, Parent = parent })
	local bars = {}
	for i, k in { { -9.5, -4, 45 }, { 9.5, -4, -45 } } do
		bars[i] = new("Frame", { AnchorPoint = HALF, Position = UDim2.new(0.5, k[1], 0.5, k[2]), Size = UDim2.fromOffset(34, 10), Rotation = k[3], BackgroundColor3 = C.red, ZIndex = z, Parent = f }, { Ui.corner(3) })
	end
	return { f = f, bars = bars }
end

function Hud.new(touch)
	local layer = Ui.layer("OathHud", 4)
	local self = setmetatable({ layer = layer, root = layer.root, touch = touch, device = touch and "touch" or "keys", hints = true, panels = {}, floats = {}, pops = {}, subs = 0, t = 0 }, Hud)
	local root = layer.root
	root.Visible = false

	-- enemy triangle
	local sign = new("Frame", { Name = "Sign", AnchorPoint = HALF, Size = UDim2.fromOffset(240, 240), BackgroundTransparency = 1, Visible = false, Parent = root })
	self.sign = { frame = sign, outer = {}, inner = {} }
	for d = 1, 3 do
		self.sign.outer[d] = blade(sign, d, 74, 104, 19, 3)
		self.sign.inner[d] = blade(sign, d, 45, 54, 13, 3)
	end
	self.sign.arrow = arrow(sign, 7)
	self.sign.core = new("Frame", { AnchorPoint = HALF, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(30, 30), Rotation = 45, BackgroundColor3 = C.orange, Visible = false, ZIndex = 5, Parent = sign }, { Ui.corner(3), Ui.stroke(C.black, 2, 0.2) })
	self.sign.note = Ui.text({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 78), Size = UDim2.fromOffset(380, 28), Text = "", FontFace = Ui.Bold, TextSize = 20, TextStrokeTransparency = 0.3, TextWrapped = false, ZIndex = 6, Parent = sign })

	-- score and clock
	local top = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(180, 60), BackgroundTransparency = 1, Parent = root })
	self.clock = Ui.text({ Position = UDim2.fromOffset(0, -3), Size = UDim2.new(1, 0, 0, 40), Text = "2:30", FontFace = Ui.Title, TextSize = 34, TextStrokeTransparency = 0.6, TextWrapped = false, Parent = top })
	self.pips = { {}, {} }
	for team = 1, 2 do
		for i = 1, 2 do
			local x = (team == 1 and -1 or 1) * (30 + i * 20)
			self.pips[team][i] = new("Frame", { AnchorPoint = HALF, Position = UDim2.new(0.5, x, 0, 18), Size = UDim2.fromOffset(12, 12), Rotation = 45, BackgroundColor3 = C.black, BackgroundTransparency = 0.4, Parent = top }, { Ui.stroke(C.gold, 1.5, 0.3) })
		end
	end
	self.roundText = Ui.text({ Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 0, 18), Text = "", FontFace = Ui.Bold, TextSize = 13, TextColor3 = C.dim, TextStrokeTransparency = 0.7, TextWrapped = false, Parent = top })
	self.menuButton = new("TextButton", { Name = "Pause", Text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 68), Size = UDim2.fromOffset(52, 36), BackgroundColor3 = C.panel, BackgroundTransparency = 0.25, Parent = root }, { Ui.corner(5), Ui.stroke(C.line, 1.5, 0.2) })
	self.menuButton.Selectable = false
	Ui.emblem(self.menuButton, "pause", 22, C.text, { AnchorPoint = HALF, Position = UDim2.fromScale(0.5, 0.5) })
	self.menuButton.Activated:Connect(function() if self.onPause then self.onPause() end end)

	-- centre messages
	self.big = Ui.text({ AnchorPoint = HALF, Position = UDim2.fromScale(0.5, 0.27), Size = UDim2.new(0.94, 0, 0, 74), Text = "", FontFace = Ui.Title, TextSize = 62, TextTransparency = 1, TextStrokeTransparency = 1, ZIndex = 8, Parent = root })
	self.bigSub = Ui.text({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.27, 42), Size = UDim2.new(0.9, 0, 0, 30), Text = "", FontFace = Ui.Bold, TextSize = 18, TextColor3 = C.gold, TextTransparency = 1, TextStrokeTransparency = 1, ZIndex = 8, Parent = root })
	self.rule = new("Frame", { AnchorPoint = HALF, Position = UDim2.new(0.5, 0, 0.27, 37), Size = UDim2.fromOffset(0, 2), BackgroundColor3 = C.gold, ZIndex = 8, Parent = root }, { new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }) })
	-- what to press right now
	self.cueBox = new("Frame", { Name = "Cue", AnchorPoint = HALF, Size = UDim2.fromOffset(300, 48), BackgroundColor3 = C.ink, BackgroundTransparency = 0.18, Visible = false, ZIndex = 7, Parent = root }, { Ui.corner(5), Ui.stroke(C.gold, 2.5, 0) })
	self.sub = Ui.text({ Size = UDim2.fromOffset(400, 52), Text = "", TextSize = 17, TextStrokeTransparency = 0.35, TextTransparency = 1, RichText = true, ZIndex = 7, Parent = root })
	self.strip = new("Frame", { Name = "Buttons", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.new(1, -20, 0, 26), BackgroundTransparency = 1, ZIndex = 5, Parent = root })

	-- training card: what to do, how, and how many are left
	self.drillBox = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(500, 96), BackgroundColor3 = C.ink, BackgroundTransparency = 0.15, Visible = false, ZIndex = 5, Parent = root }, { Ui.corner(5), Ui.stroke(C.gold, 1.5, 0.2) })
	self.drillTitle = Ui.text({ Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -28, 0, 26), Text = "", FontFace = Ui.Bold, TextSize = 19, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, ZIndex = 6, Parent = self.drillBox })
	self.drillCount = Ui.text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 8), Size = UDim2.fromOffset(70, 26), Text = "", FontFace = Ui.Bold, TextSize = 19, TextColor3 = C.green, TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false, ZIndex = 6, Parent = self.drillBox })
	self.drillHow = Ui.text({ Position = UDim2.fromOffset(14, 34), Size = UDim2.new(1, -28, 0, 42), Text = "", TextSize = 15, RichText = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 6, Parent = self.drillBox })
	local track = new("Frame", { Position = UDim2.new(0, 14, 1, -13), Size = UDim2.new(1, -28, 0, 6), BackgroundColor3 = C.black, BackgroundTransparency = 0.4, ZIndex = 6, Parent = self.drillBox }, { Ui.corner(3) })
	self.drillFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.green, ZIndex = 7, Parent = track }, { Ui.corner(3) })

	self.pain, self.painV = Ui.edges(root, Color3.fromRGB(150, 12, 8), 1), 0
	self.barsTop = new("Frame", { Size = UDim2.new(1, 0, 0, 0), BackgroundColor3 = C.black, ZIndex = 6, Parent = root })
	self.barsLow = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 0), BackgroundColor3 = C.black, ZIndex = 6, Parent = root })
	layer.onFit = function() self:layout() end
	self:layout()
	return self
end

-- places everything around the thumbs on a touch screen and around the centre otherwise
function Hud:layout()
	local w, h = self.layer.w, self.layer.h
	local thumbs = self.device == "touch"
	self.menuButton.Visible = thumbs
	self.cueBox.Position = thumbs and UDim2.fromOffset(255 + math.max(0, w - 700) * 0.545, h * 0.66) or UDim2.new(0.5, 0, 0, h * 0.74)
	local dw = math.min(500, w - 40)
	self.drillBox.Size = UDim2.fromOffset(dw, 96)
	self.drillBox.Position = UDim2.new(0.5, 0, 0, thumbs and 110 or 92)
	if thumbs then
		self.sub.AnchorPoint, self.sub.Position, self.sub.TextYAlignment = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 112), Enum.TextYAlignment.Top
	else
		self.sub.AnchorPoint, self.sub.Position, self.sub.TextYAlignment = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -50), Enum.TextYAlignment.Bottom
	end
	self.sub.Size = UDim2.fromOffset(math.min(620, w - 60), 52)
	local pw = math.clamp((w - 190) / 2 - 18, 180, 330)
	for key, p in self.panels do
		p.frame.Size = UDim2.fromOffset(pw, 92)
		p.frame.Position = UDim2.new(key == "foe" and 1 or 0, key == "foe" and -16 or 16, 0, math.max(14, self.layer.top + 4))
	end
end

-- the player changed device or a setting: redraw everything that names a button
function Hud:use(device)
	self.device = device
	self.cueKey = nil
	self:layout()
	if self.lastDrill then self:drill(table.unpack(self.lastDrill)) end
	self:buttons(self.stripOn)
end
-- the row of buttons along the bottom edge; a touch screen already shows its own
function Hud:buttons(on)
	self.stripOn = on
	self.strip:ClearAllChildren()
	if not on or self.device == "touch" then return end
	local list = { { "light", "LIGHT" }, { "heavy", "HEAVY" }, { "gb", "GRAB" }, { "dodge", "DODGE" }, { "feint", "FEINT" }, { "special", "SKILL" }, { "lock", "LOCK ON" } }
	local made, total = {}, 0
	for i, k in list do
		local f, w = Glyph.item(self.strip, k[1], k[2], 24, { ZIndex = 5 })
		made[i] = { f, w }
		total = total + w + (i > 1 and 14 or 0)
	end
	local x = -total / 2
	for _, m in made do
		m[1].Position = UDim2.new(0.5, x, 0, 0)
		x = x + m[2] + 14
	end
end

function Hud:drill(t, d)
	self.lastDrill = { t, d }
	self.drillBox.Visible = true
	self.drillTitle.Text = d.step .. "/" .. d.count .. "   " .. t.En
	self.drillHow.Text = Glyph.text(t.how)
	self.drillCount.Text = t.need > 1 and t.need < 10 and d.done .. "/" .. d.need or ""
	Ui.tween(self.drillFill, 0.2, { Size = UDim2.fromScale(d.done / d.need, 1) })
end

local function panel(parent, right)
	local ax = right and 1 or 0
	local f = new("Frame", { AnchorPoint = Vector2.new(ax, 0), Size = UDim2.fromOffset(330, 92), BackgroundTransparency = 1, Parent = parent })
	local xa = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left
	local p = { frame = f }
	p.name = Ui.text({ Size = UDim2.new(1, 0, 0, 22), Text = "", FontFace = Ui.Bold, TextSize = 16, TextXAlignment = xa, TextStrokeTransparency = 0.5, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, Parent = f })
	p.hp = Ui.bar({ Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 25) }, right and C.red or C.green)
	p.st = Ui.bar({ Size = UDim2.new(0.8, 0, 0, 9), Position = UDim2.new(right and 0.2 or 0, 0, 0, 47) }, C.blue)
	p.wr = Ui.bar({ Size = UDim2.new(0.56, 0, 0, 6), Position = UDim2.new(right and 0.44 or 0, 0, 0, 60) }, C.gold)
	for _, b in { p.hp, p.st, p.wr } do
		b.frame.Parent = f
		if right then for _, x in { b.fill, b.lag } do x.AnchorPoint, x.Position = Vector2.new(1, 0), UDim2.fromScale(1, 0) end end
	end
	p.info = Ui.text({ Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 69), Text = "", FontFace = Ui.Bold, TextSize = 12, TextColor3 = C.gold, TextXAlignment = xa, TextStrokeTransparency = 0.6, TextWrapped = false, Parent = f })
	return p
end

-- roster: { {slot, team, hero, name}, ... }
function Hud:begin(roster, you, mode)
	for _, p in self.panels do p.frame:Destroy() end
	for _, f in self.floats do f.frame:Destroy() end
	for _, p in self.pops do p.l:Destroy() end
	self.panels, self.floats, self.pops, self.roster, self.you = {}, {}, {}, roster, you
	self.myTeam = roster[you].team
	for i, r in roster do
		if i ~= you then
			local mate = r.team == self.myTeam
			local f = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(120, 26), BackgroundTransparency = 1, Visible = false, ZIndex = 2, Parent = self.root })
			Ui.text({ Size = UDim2.new(1, 60, 0, 16), Position = UDim2.fromOffset(-30, 0), Text = r.name, TextSize = 13, FontFace = Ui.Bold, TextColor3 = mate and C.blue or C.text, TextStrokeTransparency = 0.5, TextWrapped = false, Parent = f })
			local b = Ui.bar({ Size = UDim2.new(1, 0, 0, 7), Position = UDim2.fromOffset(0, 18) }, mate and C.blue or C.red)
			b.frame.Parent = f
			self.floats[i] = { frame = f, bar = b }
		end
	end
	self.panels.me, self.panels.foe = panel(self.root, false), panel(self.root, true)
	self:layout()
	local training, story = mode == "Training", mode == "Story"
	self.single = training or story
	for team = 1, 2 do for _, p in self.pips[team] do p.Visible = not self.single end end
	self.drillBox.Visible, self.lastDrill = false, nil
	self:score({ 0, 0 }, 1)
	if self.single then self.roundText.Text = training and "TRAINING" or "STORY" end
	self.root.Visible = true
	self.cueBox.Visible, self.cueKey = false, nil
	self.painV, self.shown = 0, nil
	self.pain.set(0)
	self.sub.TextTransparency = 1
end

function Hud:score(score, round)
	for team = 1, 2 do
		local shown = team == 1 and self.myTeam or 3 - self.myTeam
		for i, p in self.pips[team] do
			local on = score[shown] >= i
			if on and p.BackgroundTransparency > 0 then
				-- a newly won round lands on the scoreboard
				p.Size = UDim2.fromOffset(34, 34)
				Ui.tween(p, 0.5, { Size = UDim2.fromOffset(12, 12) }, Enum.EasingStyle.Back)
			end
			p.BackgroundColor3 = on and C.gold or C.black
			p.BackgroundTransparency = on and 0 or 0.4
		end
	end
	if round and not self.single then self.roundText.Text = "ROUND " .. round end
end

-- low = lower third of the screen, so it never covers the winner's face
function Hud:banner(text, sub, color, time, low)
	self.bannerId = (self.bannerId or 0) + 1
	local y = low and 0.72 or 0.27
	self.big.Position, self.bigSub.Position, self.rule.Position = UDim2.fromScale(0.5, y), UDim2.new(0.5, 0, y, 42), UDim2.new(0.5, 0, y, 37)
	local id = self.bannerId
	local size = math.min(62, self.layer.w * 1.5 / math.max(#text, 1))
	self.big.Text, self.big.TextColor3 = text, color or C.text
	self.bigSub.Text = sub or ""
	for _, l in { self.big, self.bigSub } do
		l.TextTransparency, l.TextStrokeTransparency = 1, 1
		Ui.tween(l, 0.18, { TextTransparency = 0, TextStrokeTransparency = 0.55 })
	end
	self.big.TextSize = size * 1.34
	Ui.tween(self.big, 0.28, { TextSize = size }, Enum.EasingStyle.Quart)
	self.rule.BackgroundColor3, self.rule.Size = color or C.gold, UDim2.fromOffset(0, 2)
	Ui.tween(self.rule, 0.5, { Size = UDim2.fromOffset(math.min(460, self.layer.w * 0.7), 2) }, Enum.EasingStyle.Quart)
	task.delay(time or 1.4, function()
		if self.bannerId ~= id then return end
		for _, l in { self.big, self.bigSub } do Ui.tween(l, 0.4, { TextTransparency = 1, TextStrokeTransparency = 1 }) end
		Ui.tween(self.rule, 0.35, { Size = UDim2.fromOffset(0, 2) })
	end)
end

function Hud:subtitle(who, line, time)
	self.subs = self.subs + 1
	local id = self.subs
	self.sub.Text = '<font color="#e2ac5c"><b>' .. who .. "</b></font>   " .. line
	Ui.tween(self.sub, 0.15, { TextTransparency = 0 })
	task.delay(time or 3, function() if self.subs == id then Ui.tween(self.sub, 0.4, { TextTransparency = 1 }) end end)
end

-- a short word under the sign: what just happened
function Hud:note(text, color)
	self.noteLeft = 0.85
	self.sign.note.Text, self.sign.note.TextColor3 = text, color or C.text
	self.sign.note.TextSize = 28
	Ui.tween(self.sign.note, 0.16, { TextSize = 20 }, Enum.EasingStyle.Back)
end
-- a number that rises from the place of a blow
function Hud:pop(text, color, at, big)
	local l = Ui.text({ AnchorPoint = HALF, Size = UDim2.fromOffset(120, 34), Text = text, FontFace = Ui.Bold, TextSize = big and 28 or 21, TextColor3 = color, TextStrokeTransparency = 0.25, TextWrapped = false, Visible = false, ZIndex = 6, Parent = self.root })
	self.pops[#self.pops + 1] = { l = l, at = at, t = 0, dx = math.random(-26, 26) }
end

-- key names the message, so the box is rebuilt only when it changes. actions: the buttons to show
function Hud:cue(key, text, color, actions)
	if key == self.cueKey then return end
	self.cueKey = key
	local box = self.cueBox
	box.Visible = key ~= nil
	if not key then return end
	for _, k in box:GetChildren() do if k:IsA("GuiObject") then k:Destroy() end end
	local x = 12
	for _, a in actions or {} do
		if self.device == "touch" and a == "guard" then continue end
		local _, w = Glyph.icon(box, a, 32, { Position = UDim2.new(0, x, 0.5, -16), ZIndex = 8 })
		x = x + w + 6
	end
	local wide = math.clamp(x + #text * 12.5 + 26, 200, math.min(460, self.layer.w - (self.device == "touch" and 400 or 40)))
	if self.device == "touch" then wide = math.min(wide, 296) end
	box.Size = UDim2.fromOffset(wide, 48)
	Ui.text({ Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -x - 10, 1, 0), Text = text, FontFace = Ui.Bold, TextSize = #text > 20 and 16 or 20, TextColor3 = color, ZIndex = 8, Parent = box })
	local s = box:FindFirstChildOfClass("UIStroke")
	s.Color, s.Thickness = color, 6
	Ui.tween(s, 0.2, { Thickness = 2.5 })
end

function Hud:hurt(power)
	self.painV = math.max(self.painV, 0.22 + 0.4 * power)
end
function Hud:letterbox(on)
	local h = on and 54 or 0
	if self.boxed == on then return end
	self.boxed = on
	Ui.tween(self.barsTop, 0.3, { Size = UDim2.new(1, 0, 0, h) })
	Ui.tween(self.barsLow, 0.3, { Size = UDim2.new(1, 0, 0, h) })
end

local function status(r, hero)
	local t = {}
	if hero.stack and r.stacks > 0 then t[#t + 1] = hero.stack.En:upper() .. " " .. r.stacks .. "/" .. hero.stack.max end
	if r.stance > 0 then t[#t + 1] = hero.stances[hero.stanceIds[r.stance]].En end
	if r.raging then t[#t + 1] = "WRATH" .. (r.shield > 0 and " +" .. r.shield or "") end
	if r.burning then t[#t + 1] = "BURNING" end
	if r.bleeding then t[#t + 1] = "BLEEDING" end
	if r.winded then t[#t + 1] = "OUT OF BREATH" end
	return table.concat(t, "   ")
end

-- what the player should do now: key, text, colour, buttons
local function advice(self, d, me, foe, a)
	local B = Config.Combat
	if me.st == S.Held and me.t <= B.BreakWindow + B.Ease + 0.05 then return "break", "BREAK FREE!", C.red, { "gb" } end
	if d.finish then return "finish", "EXECUTE", C.gold, { "heavy", "light" } end
	if me.st == S.Holding then return "holding", "FREE HIT", C.gold, { "heavy" } end
	if me.st == S.Dead then return d.mates and "dead" or nil, "YOUR ALLY FIGHTS ON", C.text end
	if not foe then
		if d.unlocked then return "lock", self.device == "pad" and d.hold and "HOLD TO FACE THE ENEMY" or "LOCK ON TO THE ENEMY", C.gold, { "lock" } end
		return nil
	end
	if not self.hints then return nil end
	if foe.st == S.Grab and foe.t < B.GrabTime then return "grab", "GRAB COMING: PRESS AFTER IT", C.orange, { "gb" } end
	if a.wound and a.forMe then
		if a.body then return "dodge", "DODGE!", C.orange, { "dodge" } end
		if a.now and me.guard == a.threat then return "parry", "PARRY NOW!", C.white, { "heavy" } end
		if foe.ub then return "ub", "CANNOT BLOCK: DODGE", C.orange, { "dodge" } end
		if me.guard ~= a.threat and not a.myFull then return "block" .. a.threat, "BLOCK " .. SIDE[a.threat], C.red, { "guard" } end
		return "good", "GOOD, HOLD IT", C.green
	end
	if (foe.st == S.Parried or foe.st == S.Stagger or foe.st == S.Down) and foe.len - foe.t > 0.3 and me.st == S.Idle then return "strike", "STRIKE NOW!", C.gold, { "light", "heavy" } end
	if me.winded then return "winded", "OUT OF BREATH: BACK AWAY", C.dim end
	return nil
end

-- d: rows, foe (slot), project(worldPos) -> Vector2? in layout units, posOf(slot) -> Vector3, left (seconds),
-- cine, over, low, lead, finish (an execution is offered), unlocked, hold, mates
function Hud:update(dt, d)
	self.t = self.t + dt
	local me = d.rows[self.you]
	if not me then return end
	local left = math.max(0, math.ceil(d.left or 0))
	if left ~= self.shown then
		self.shown = left
		self.clock.Text = d.left and string.format("%d:%02d", left // 60, left % 60) or ""
		local late = d.left ~= nil and left <= 10 and left > 0 and not d.over
		self.clock.TextColor3 = late and C.red or C.text
		if late then
			self.clock.TextSize = 44
			Ui.tween(self.clock, 0.4, { TextSize = 34 })
			if self.onTick then self.onTick(left) end
		end
	end
	-- the edges redden with each blow and keep beating while health is low
	self.painV = self.painV * math.exp(-4.2 * dt)
	local low = not d.over and me.st ~= S.Dead and me.st ~= S.Executed and d.low or 0
	self.pain.set(math.max(self.painV > 0.02 and self.painV or 0, low > 0 and (0.12 + 0.24 * low) * (0.72 + 0.28 * math.sin(self.t * 6.5)) or 0))
	local quiet = d.cine or d.over
	self.menuButton.Visible = not quiet and self.device == "touch"
	self.strip.Visible = not quiet
	local foe = d.foe and d.rows[d.foe]
	for key, r in { me = me, foe = foe or false } do
		local p = self.panels[key]
		p.frame.Visible = r ~= false and not quiet
		if r then
			local info = self.roster[r.slot]
			local hero = Heroes.ById[info.hero]
			-- a narrow screen has room for the hero only
			local full = key == "me" and info.name .. "  /  " .. hero.En or hero.En .. "  /  " .. info.name
			p.name.Text = p.frame.Size.X.Offset > #full * 10.4 and full or hero.En
			Ui.setBar(p.hp, r.hp / (info.hp or hero.hp), dt)
			Ui.setBar(p.st, r.sta / hero.st, dt)
			Ui.setBar(p.wr, r.wrath / 100, dt)
			p.st.fill.BackgroundColor3 = r.winded and C.dim or C.blue
			local full = r.wrath >= 100 and math.sin(self.t * 9) > 0
			p.wr.fill.BackgroundColor3 = full and C.white or C.gold
			local line = r.wrath >= 100 and key == "me" and "WRATH IS READY: " .. Glyph.name("wrath") or status(r, hero)
			if line ~= p.info.Text then p.info.Text, p.info.TextSize = line, math.min(12, p.frame.Size.X.Offset / math.max(1, #line * 0.7)) end
		end
	end
	for i, f in self.floats do
		local r = d.rows[i]
		local at = r and r.st ~= S.Dead and r.st ~= S.Executed and not quiet and d.project(d.posOf(i) + Vector3.new(0, 7.4, 0))
		-- the locked enemy already has a panel, so the small bar is only for everyone else
		f.frame.Visible = at ~= nil and at ~= false and i ~= d.foe
		if f.frame.Visible then
			f.frame.Position = UDim2.fromOffset(at.X, at.Y)
			Ui.setBar(f.bar, r.hp / (self.roster[i].hp or Heroes.ById[self.roster[i].hero].hp), dt)
		end
	end
	for i = #self.pops, 1, -1 do
		local p = self.pops[i]
		p.t = p.t + dt
		local at = p.t < 0.9 and d.project(p.at)
		if p.t >= 0.9 then
			p.l:Destroy()
			table.remove(self.pops, i)
		else
			p.l.Visible = at ~= nil
			if at then p.l.Position = UDim2.fromOffset(at.X + p.dx * math.min(1, p.t * 3), at.Y - 60 * (1 - (1 - p.t / 0.9) ^ 2)) end
			p.l.TextTransparency = math.clamp((p.t - 0.5) / 0.4, 0, 1)
			p.l.TextStrokeTransparency = 0.25 + 0.75 * p.l.TextTransparency
		end
	end

	-- read the enemy's blow. The cue is moved earlier by the connection delay, so "white" means
	-- "press now" on any connection
	local a = { wound = false }
	local hero = foe and Heroes.ById[self.roster[d.foe].hero]
	local move = foe and foe.st == S.Attack and hero.moves[hero.moveIds[foe.move]]
	local lead, u = math.min(d.lead or 0, 0.3), 0
	local mine = Heroes.ById[self.roster[self.you].hero]
	a.myFull = me.stance > 0 and mine.stances[mine.stanceIds[me.stance]].full
	if move and foe.wind > 0 and foe.t <= foe.wind + 0.03 then
		local rest = foe.wind - foe.t - lead
		a.wound, a.forMe = true, foe.target == self.you or foe.target == 0
		a.body = move.k == "bash" or move.k == "shot" -- cannot be guarded by direction
		a.threat = Config.Mirror[math.max(1, foe.dir)]
		a.now = not a.body and rest <= Config.Combat.ParryEarly + Config.Combat.Ease and rest >= Config.Combat.ParryLate
		u = math.clamp((foe.t + lead) / foe.wind, 0, 1)
	end
	-- the side about to be hit, whether the parry is open, and whether only a dodge helps
	self.threat = a.wound and a.forMe and not a.body and a.threat or nil
	self.now = self.threat ~= nil and a.now
	self.body = a.wound and a.forMe and (a.body or foe.ub) or false

	if quiet or not d.live then self:cue(nil) else self:cue(advice(self, d, me, foe, a)) end

	local sign = self.sign
	local alive = foe and foe.st ~= S.Dead and foe.st ~= S.Executed and me.st ~= S.Dead and not quiet
	local at = alive and d.project(d.posOf(d.foe) + Vector3.new(0, 4.1, 0))
	sign.frame.Visible = at ~= nil and at ~= false
	if not sign.frame.Visible then return end
	sign.frame.Position = UDim2.fromOffset(math.clamp(at.X, 110, self.layer.w - 110), math.clamp(at.Y, 150, self.layer.h - 110))
	local full = foe.stance > 0 and hero.stances[hero.stanceIds[foe.stance]].full
	for dir = 1, 3 do
		local o, n = sign.outer[dir], sign.inner[dir]
		local hot = a.wound and a.forMe and not a.body and (dir == a.threat or move.aoe and foe.ub)
		local guards = Config.Mirror[foe.guard] == dir and foe.st ~= S.Stagger and foe.st ~= S.Parried and foe.st ~= S.Attack or full
		o.f.BackgroundColor3 = guards and C.text or C.dim
		o.f.BackgroundTransparency = guards and 0.05 or 0.72
		o.fill.Size = UDim2.fromScale(hot and u or 0, 1)
		o.fill.BackgroundColor3 = a.now and C.white or foe.ub and C.orange or C.red
		o.stroke.Color = hot and (foe.ub and C.orange or C.red) or C.black
		o.stroke.Thickness = hot and 4 or 2
		local held = me.guard == dir or a.myFull
		n.f.BackgroundColor3 = held and C.gold or C.dim
		n.f.BackgroundTransparency = held and 0 or 0.85
	end
	-- the arrow flies in with the blow and touches the blade when it lands
	local ar = sign.arrow
	ar.f.Visible = a.wound and a.forMe and not a.body
	if ar.f.Visible then
		local ang, r = math.rad(ANG[a.threat]), 152 - 56 * u
		ar.f.Position = UDim2.new(0.5, math.sin(ang) * r, 0.5, -math.cos(ang) * r)
		ar.f.Rotation = ANG[a.threat]
		for _, b in ar.bars do b.BackgroundColor3 = a.now and C.white or foe.ub and C.orange or C.red end
	end
	-- a filled core means "do not block": dodge a bash or shot, parry or dodge an unblockable
	sign.core.Visible = self.body or foe.st == S.Grab
	if sign.core.Visible then
		sign.core.BackgroundColor3 = foe.st == S.Grab and C.red or C.orange
		local k = 24 + math.sin(self.t * 24) * 4 + u * 12
		sign.core.Size = UDim2.fromOffset(k, k)
	end
	self.noteLeft = (self.noteLeft or 0) - dt
	if self.noteLeft <= 0 and sign.note.Text ~= "" then sign.note.Text = "" end
end

function Hud:close()
	self.root.Visible = false
	self:letterbox(false)
	self:cue(nil)
end

return Hud
