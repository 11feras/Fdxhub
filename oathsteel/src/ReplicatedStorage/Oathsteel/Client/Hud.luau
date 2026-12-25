-- OATHSTEEL fight interface.
-- It reads the fight from the rows the server sends and tells the guard sign (Sign), the bars over the heads
-- (Plates) and one line of advice what to show: red to block, white at the moment to parry, orange when only
-- a dodge helps.
local Config = require(script.Parent.Parent.Shared.Config)
local Heroes = require(script.Parent.Parent.Shared.Heroes)
local Ui = require(script.Parent.UiKit)
local Glyph = require(script.Parent.Glyph)
local Sign = require(script.Parent.Sign)
local Plates = require(script.Parent.Plates)
local new, C = Ui.new, Ui.C
local S = Config.State
local Hud = {}
Hud.__index = Hud

local SIDE = { "UP", "LEFT", "RIGHT" }
local HALF = Vector2.new(0.5, 0.5)
local CHEST, HEAD = Vector3.new(0, 3.85, 0), Vector3.new(0, 6.5, 0)

function Hud.new(touch)
	local layer = Ui.layer("OathHud", 4)
	local self = setmetatable({ layer = layer, root = layer.root, touch = touch, device = touch and "touch" or "keys", hints = true, pops = {}, broke = {}, subs = 0, t = 0 }, Hud)
	local root = layer.root
	root.Visible = false

	self.sign = Sign.new(root)

	-- score and clock
	local top = new("Frame", { Name = "Clock", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(180, 60), BackgroundTransparency = 1, Parent = root })
	self.top = top
	self.clock = Ui.text({ Position = UDim2.fromOffset(0, -3), Size = UDim2.new(1, 0, 0, 40), Text = "2:30", FontFace = Ui.Title, TextSize = 34, TextStrokeTransparency = 0.6, TextWrapped = false, Parent = top })
	self.pips = { {}, {} }
	for team = 1, 2 do
		for i = 1, 2 do
			local x = (team == 1 and -1 or 1) * (30 + i * 20)
			self.pips[team][i] = new("Frame", { AnchorPoint = HALF, Position = UDim2.new(0.5, x, 0, 18), Size = UDim2.fromOffset(12, 12), Rotation = 45, BackgroundColor3 = C.black, BackgroundTransparency = 0.4, Parent = top }, { Ui.stroke(C.gold, 1.5, 0.3) })
		end
	end
	self.roundText = Ui.text({ Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 0, 18), Text = "", FontFace = Ui.Bold, TextSize = 13, TextColor3 = C.dim, TextStrokeTransparency = 0.7, TextWrapped = false, Parent = top })
	self.menuButton = new("TextButton", { Name = "Pause", Text = "", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 12), Size = UDim2.fromOffset(52, 38), BackgroundColor3 = C.panel, BackgroundTransparency = 0.25, Parent = root }, { Ui.corner(5), Ui.stroke(C.line, 1.5, 0.2) })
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
	-- in a big battle the points take the middle, and the clock hangs under the zones
	self.top.Position = UDim2.new(0.5, 0, 0, self.war and (thumbs and self.layer.top + 45 or 53) or 12)
	self.clock.TextSize = self.war and 17 or 34
	self.menuButton.Position = UDim2.new(1, -14, 0, self.layer.top + 6)
	self.cueBox.Position = thumbs and (w < 780 and UDim2.fromOffset(160 + (w - 430) / 2, h - 179) or UDim2.fromOffset(255 + (w - 700) * 0.545, h * 0.77)) or UDim2.new(0.5, 0, 0, h * 0.74)
	local dw = math.min(500, w - 40)
	self.drillBox.Size = UDim2.fromOffset(dw, 96)
	self.drillBox.Position = UDim2.new(0.5, 0, 0, thumbs and 80 or 92)
	if thumbs then
		-- between the thumbs, under the advice; on a square screen that is the strip under the stick
		local narrow = w < 780
		self.sub.AnchorPoint, self.sub.Position, self.sub.TextYAlignment = Vector2.new(0.5, 1), narrow and UDim2.fromOffset((w - 266) / 2, h - 6) or UDim2.fromOffset(176 + (w - 500) / 2, h - 8), Enum.TextYAlignment.Bottom
	else
		self.sub.AnchorPoint, self.sub.Position, self.sub.TextYAlignment = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -50), Enum.TextYAlignment.Bottom
	end
	self.sub.Size = UDim2.fromOffset(thumbs and (w < 780 and w - 290 or w - 500) or math.min(620, w - 60), 52)
	-- a small screen in the hands keeps the sign and the bars large enough to read
	self.sign:resize(self.touch and 152 or 176)
	self.sign.wall = thumbs and w - (w < 780 and 314 or 276) or nil
	self.wide = self.touch and 118 or 156
	if self.plates then self.plates:resize(self.wide) end
	if self.onLayout then self.onLayout() end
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
	local list = { { "light", "LIGHT" }, { "heavy", "HEAVY" }, { "gb", "GUARDBREAK" }, { "dodge", "DODGE" }, { "feint", "FEINT" }, { "special", "SKILL" }, { "lock", "LOCK ON" } }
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

-- roster: { {slot, team, hero, name}, ... }
function Hud:begin(roster, you, mode)
	if self.plates then self.plates:destroy() end
	for _, p in self.pops do p.l:Destroy() end
	self.sign:clear()
	self.pops, self.broke, self.roster, self.you = {}, {}, roster, you
	self.plates = Plates.new(self.root, roster, you, self.wide)
	self.myTeam = roster[you].team
	self.war = Config.Big[mode] ~= nil
	self:layout()
	local training, story = mode == "Training" or mode == "Arena", mode == "Story"
	self.single = training or story or self.war
	for team = 1, 2 do for _, p in self.pips[team] do p.Visible = not self.single end end
	self.drillBox.Visible, self.lastDrill = false, nil
	self:score({ 0, 0 }, 1)
	if self.single then self.roundText.Text = mode == "Training" and "TRAINING" or story and "STORY" or "" end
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

-- what kind of fight this is, under the clock
function Hud:goal(text) self.roundText.Text = text end
-- low = lower third of the screen, so it never covers the winner's face
function Hud:banner(text, sub, color, time, low)
	self.bannerId = (self.bannerId or 0) + 1
	-- on a touch screen the words of the heroes stand above it
	local y = low and 0.72 or self.device == "touch" and 0.4 or 0.27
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
	self.sign:say(text, color)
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
	-- on a square screen the button that lights up says enough
	local narrow = self.device == "touch" and self.layer.w < 780
	for _, a in actions or {} do
		if narrow or self.device == "touch" and a == "guard" then continue end
		local _, w = Glyph.icon(box, a, 32, { Position = UDim2.new(0, x, 0.5, -16), ZIndex = 8 })
		x = x + w + 6
	end
	local wide = math.clamp(x + #text * 12.5 + 26, 200, math.min(460, self.layer.w - (self.device == "touch" and 400 or 40)))
	if self.device == "touch" then wide = math.min(wide, narrow and math.max(200, self.layer.w - 446) or 296) end
	box.Size = UDim2.fromOffset(wide, 48)
	Ui.text({ Position = UDim2.fromOffset(x, 0), Size = UDim2.new(1, -x - 10, 1, 0), Text = text, FontFace = Ui.Bold, TextSize = narrow and math.min(20, (wide - 24) / (#text * 0.68)) or #text > 20 and 16 or 20, TextColor3 = color, ZIndex = 8, Parent = box })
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

-- what the player should do now: key, text, colour, buttons
local function advice(self, d, me, foe, a)
	local B = Config.Combat
	if me.st == S.Held and not me.caught and me.t <= B.BreakWindow + B.Ease + 0.05 then return "break", "BREAK FREE!", C.red, { "gb" } end
	if d.finish then return "finish", "FINISH • MAIN / ALT", C.gold, { "heavy", "light" } end
	if me.st == S.Holding then return "holding", "HIT OR THROW", C.gold, { "heavy", "gb" } end
	if me.st == S.Dead or me.st == S.Executed then return d.mates and not self.war and "dead" or nil, "YOUR ALLY FIGHTS ON", C.text end
	if a.outside and (a.body or d.side.ub) then return "sidestep", "DODGE!", C.orange, { "dodge" } end
	if a.outside then return "side" .. a.threat .. (a.now and "!" or ""), a.now and "PARRY NOW!" or "ATTACK FROM THE SIDE", a.now and C.white or C.red, { a.now and "heavy" or "guard" } end
	if d.help and not (foe and d.close) then return "help" .. d.help, "HELP " .. d.help .. " UP", C.green, { "gb" } end
	if d.take and not (foe and d.close) then return "take" .. d.take, d.take, C.gold, { "gb" } end
	if not foe then
		if d.lonely then return nil end
		if d.unlocked and me.st ~= S.Take then return "lock", self.device == "pad" and d.hold and "HOLD TO FACE THE ENEMY" or "LOCK ON TO THE ENEMY", C.gold, { "lock" } end
		return nil
	end
	if not self.hints then return nil end
	if foe.st == S.Grab and foe.t < foe.wind then return "grab", "GUARDBREAK: PRESS AS IT LANDS", C.orange, { "gb" } end
	if a.wound and a.forMe then
		if a.body then return "dodge", "DODGE!", C.orange, { "dodge" } end
		if a.now and me.guard == a.threat then return "parry", "PARRY NOW!", C.white, { "heavy" } end
		if foe.ub then return "ub", "SIDESTEP OR PARRY", C.orange, { "dodge", "heavy" } end
		if a.ud and me.guard ~= a.threat and not a.myFull then return "ud" .. a.threat, "NO DODGE: BLOCK " .. SIDE[a.threat], C.blue, { "guard" } end
		if me.guard ~= a.threat and not a.myFull then return "block" .. a.threat, "BLOCK " .. SIDE[a.threat], C.red, { "guard" } end
		return "good", "GOOD, HOLD IT", C.green
	end
	-- a parried light, a wall and the ground leave the enemy open for a heavy; after anything else only the quick blow is sure
	if self.gift == "heavy" then return "punish", "HEAVY IS FREE!", C.gold, { "heavy" } end
	if self.gift then return "strike", "STRIKE NOW!", C.gold, { "light" } end
	if a.foeFull and d.close and me.st == S.Idle then return "wall", "THEY GUARD EVERY SIDE: BREAK IT", C.gold, { "gb" } end
	if me.winded then return "winded", "OUT OF BREATH: BACK AWAY", C.dim end
	return nil
end

-- d: rows, foe (slot), project(worldPos) -> Vector2? in layout units, posOf(slot) -> Vector3, left (seconds),
-- cine, over, low, lead, finish (an execution is offered), unlocked, hold, mates, near(slot) (false: too far for a
-- bar over the head), side (the blow of somebody we do not face: { dir, rest, u }), help (name of a fallen friend in
-- reach), take (what lies here and can be taken), close (the enemy we face stands near), lonely (nobody is there to be faced), struck(slot) (we stand in the
-- way of the blow this fighter has begun)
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
			local size = self.war and 17 or 34
			self.clock.TextSize = size * 1.3
			Ui.tween(self.clock, 0.4, { TextSize = size })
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
	self.top.Visible = not (quiet and self.war)
	local foe = d.foe and d.rows[d.foe]
	local function down(r) return r.st == S.Dead or r.st == S.Executed end
	self.plates:update(dt, {
		rows = d.rows, foe = d.foe, quiet = quiet, w = self.layer.w, h = self.layer.h, top = self.roof and self.roof - 48 or self.layer.top, wall = self.wall, nook = self.nook, mark = self.mark, reach = self.sign.size * 0.5, ready = self.device ~= "touch" and Glyph.name("wrath") or nil, gone = down,
		at = function(i) return (not d.near or i == self.you or d.near(i)) and d.project(d.posOf(i) + HEAD) or nil end,
	})
	for i = #self.pops, 1, -1 do
		local p = self.pops[i]
		p.t = p.t + dt
		local at = p.t < 0.9 and d.project(p.at)
		if p.t >= 0.9 then
			p.l:Destroy()
			table.remove(self.pops, i)
		else
			p.l.Visible = at ~= nil
			if at then p.l.Position = UDim2.fromOffset(at.X + p.dx * math.min(1, p.t * 3), math.max(self.layer.top + 120, at.Y - 60 * (1 - (1 - p.t / 0.9) ^ 2))) end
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
	a.foeFull = foe and foe.stance > 0 and hero.stances[hero.stanceIds[foe.stance]].full or false
	if move and foe.wind > 0 and foe.t <= foe.wind + 0.03 then
		local rest = foe.wind - foe.t - lead
		a.wound, a.forMe = true, foe.target == self.you or foe.target == 0 or d.struck ~= nil and d.struck(d.foe)
		a.body = not Config.directional(move) -- cannot be guarded by direction
		a.threat = Config.Mirror[math.max(1, foe.dir)]
		a.now = Config.parryCue(move, rest, foe.winded) and a.forMe
		u = math.clamp((foe.t + lead) / foe.wind, 0, 1)
	end
	a.ud = move and move.ud
	-- a blow of somebody else that lands sooner counts first
	local side = d.side
	if side and not d.cine and (not (a.wound and a.forMe) or side.rest < foe.wind - foe.t) and not a.myFull then
		a.outside, a.wound, a.forMe, a.body, a.threat = true, true, true, side.body, side.dir
		a.now = not a.body and Config.parryCue(side.move, side.rest - lead, side.winded)
		u = side.u
	end
	-- the side about to be hit, whether the parry is open, and whether only a dodge helps
	self.threat = a.wound and a.forMe and not a.body and a.threat or nil
	self.now = self.threat ~= nil and a.now
	self.body = a.wound and a.forMe and (a.body or (a.outside and side.ub or not a.outside and foe.ub)) or false

	-- an enemy who can do nothing about our next blow, and how strong it may be. After a parry it only has to
	-- begin in time; anywhere else it has to land in time
	local open = foe and d.live and (me.st == S.Idle or me.st == S.Attack and me.t > me.wind) and Config.opening(foe) - lead or 0
	if foe and foe.st == S.Parried then self.gift = open > 0.05 and (foe.len >= Config.Combat.ParriedLight - 0.05 and "heavy" or "light") or nil
	else self.gift = open > 0.85 and "heavy" or open > 0.45 and "light" or nil end

	if quiet or not d.live then self:cue(nil) else self:cue(advice(self, d, me, foe, a)) end

	-- whoever has lost their guard carries the broken shield, also while the blow or the throw follows
	local torn = {}
	for i, r in d.rows do
		if r.st == S.Held then self.broke[i] = self.t end
		if not quiet and self.broke[i] and (r.st == S.Held or self.t - self.broke[i] < 0.55 and (r.st == S.Stagger or r.st == S.Thrown or r.st == S.Down)) then torn[i] = d.project(d.posOf(i) + CHEST) end
	end
	self.sign:broken(dt, torn)

	local alive = foe and not down(foe) and not down(me) and not quiet and not torn[d.foe]
	local at = alive and d.project(d.posOf(d.foe) + CHEST) or nil
	-- struck by somebody while nobody is faced: the sign stands over our own fighter
	if not at and a.outside and not down(me) and not quiet then at = d.project(d.posOf(self.you) + CHEST) end
	if at then
		local edge = self.sign.size * 0.62
		at = Vector2.new(math.clamp(at.X, edge, self.layer.w - edge), math.clamp(at.Y, self.layer.top + edge, self.layer.h - edge))
	end
	self.mark = at
	local s = { at = at, u = u, now = a.now, ub = a.outside and side.ub or not a.outside and foe and foe.ub, body = self.body, mine = a.myFull and 4 or me.guard }
	if foe then
		s.guards = not Config.covered(foe) and 0 or a.foeFull and 4 or Config.Mirror[math.max(1, foe.guard)]
		s.all = not a.outside and move and move.aoe and foe.ub
		s.ud = move and move.ud or false
		s.grab = foe.st == S.Grab and foe.t < foe.wind + 0.05
	end
	if a.outside then s.ud = side.move and side.move.ud or false end
	s.threat = self.threat
	s.floor = self.cueBox.Visible and self.cueBox.Position.Y.Offset - 24 or nil
	self.sign:update(dt, s)
end

function Hud:close()
	self.root.Visible = false
	self.sign:clear()
	self:letterbox(false)
	self:cue(nil)
end

return Hud
