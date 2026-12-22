-- OATHSTEEL fight interface. The guard sign is a triangle of three blades: the outer blades belong to
-- the enemy, the inner ones are yours. A threatened side fills up until the blow lands.
local Config = require(script.Parent.Parent.Shared.Config)
local Heroes = require(script.Parent.Parent.Shared.Heroes)
local Ui = require(script.Parent.UiKit)
local new, C = Ui.new, Ui.C
local S = Config.State
local Hud = {}
Hud.__index = Hud

local ANG = { 0, -120, 120 }

local function blade(parent, dir, radius, len, thick, z)
	local a = math.rad(ANG[dir])
	local f = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(len, thick), Position = UDim2.new(0.5, math.sin(a) * radius, 0.5, -math.cos(a) * radius), Rotation = ANG[dir], BackgroundColor3 = C.text, BackgroundTransparency = 0.72, ZIndex = z, Parent = parent }, { Ui.corner(thick / 2), Ui.stroke(C.black, 1.5, 0.45) })
	local fill = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.red, ZIndex = z + 1, Parent = f }, { Ui.corner(thick / 2) })
	return { f = f, fill = fill, stroke = f:FindFirstChildOfClass("UIStroke") }
end

function Hud.new(touch)
	local layer = Ui.layer("OathHud", 4)
	local self = setmetatable({ layer = layer, root = layer.root, touch = touch, panels = {}, floats = {}, subs = 0, t = 0 }, Hud)
	local root = layer.root
	root.Visible = false

	-- enemy triangle
	local sign = new("Frame", { Name = "Sign", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(200, 200), BackgroundTransparency = 1, Visible = false, Parent = root })
	self.sign = { frame = sign, outer = {}, inner = {} }
	for d = 1, 3 do
		self.sign.outer[d] = blade(sign, d, 62, 88, 15, 3)
		self.sign.inner[d] = blade(sign, d, 38, 46, 9, 3)
	end
	self.sign.core = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(24, 24), Rotation = 45, BackgroundColor3 = C.orange, Visible = false, ZIndex = 4, Parent = sign }, { Ui.corner(3), Ui.stroke(C.black, 2, 0.2) })
	self.sign.note = Ui.text({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.5, 62), Size = UDim2.fromOffset(240, 26), Text = "", FontFace = Ui.Bold, TextSize = 18, TextStrokeTransparency = 0.4, ZIndex = 5, Parent = sign })

	-- score and clock
	local top = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), Size = UDim2.fromOffset(250, 64), BackgroundTransparency = 1, Parent = root })
	self.clock = Ui.text({ Size = UDim2.new(1, 0, 0, 34), Text = "2:30", FontFace = Ui.Title, TextSize = 34, TextStrokeTransparency = 0.6, Parent = top })
	self.pips = { {}, {} }
	for team = 1, 2 do
		for i = 1, 2 do
			local x = (team == 1 and -1 or 1) * (52 + i * 24)
			self.pips[team][i] = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, x, 0, 18), Size = UDim2.fromOffset(13, 13), Rotation = 45, BackgroundColor3 = C.black, BackgroundTransparency = 0.4, Parent = top }, { Ui.stroke(C.gold, 1.5, 0.3) })
		end
	end
	self.roundText = Ui.text({ Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 20), Text = "", TextSize = 14, TextColor3 = C.dim, TextStrokeTransparency = 0.7, Parent = top })

	-- centre messages, prompts and subtitles
	self.big = Ui.text({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.27), Size = UDim2.new(0.9, 0, 0, 74), Text = "", FontFace = Ui.Bold, TextSize = 58, TextTransparency = 1, TextStrokeTransparency = 1, ZIndex = 8, Parent = root })
	self.bigSub = Ui.text({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.27, 42), Size = UDim2.new(0.9, 0, 0, 30), Text = "", FontFace = Ui.Title, TextSize = 26, TextColor3 = C.gold, TextTransparency = 1, TextStrokeTransparency = 1, ZIndex = 8, Parent = root })
	self.promptBox = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.74), Size = UDim2.fromOffset(330, 44), BackgroundColor3 = C.ink, BackgroundTransparency = 0.25, Visible = false, ZIndex = 7, Parent = root }, { Ui.corner(4), Ui.stroke(C.gold, 2, 0) })
	self.promptText = Ui.text({ Size = UDim2.fromScale(1, 1), Text = "", FontFace = Ui.Bold, TextSize = 20, ZIndex = 8, Parent = self.promptBox })
	self.sub = Ui.text({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, touch and -16 or -34), Size = UDim2.new(touch and 0.4 or 0.6, 0, 0, 58), Text = "", TextSize = 20, TextStrokeTransparency = 0.35, TextTransparency = 1, RichText = true, TextYAlignment = Enum.TextYAlignment.Bottom, ZIndex = 7, Parent = root })
	self.leave = Ui.button({ Ar = touch and "انسحاب" or "انسحاب M", small = true, Size = UDim2.fromOffset(104, 34), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 80), Parent = root, onClick = function() if self.onLeave then self.onLeave() end end })
	self.drillBox = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 122), Size = UDim2.fromOffset(470, 84), BackgroundColor3 = C.ink, BackgroundTransparency = 0.25, Visible = false, ZIndex = 5, Parent = root }, { Ui.corner(4), Ui.stroke(C.gold, 1.5, 0.2) })
	self.drillAr = Ui.text({ Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -24, 0, 30), Text = "", FontFace = Ui.Bold, TextSize = 21, ZIndex = 6, Parent = self.drillBox })
	self.drillHow = Ui.text({ Position = UDim2.fromOffset(12, 36), Size = UDim2.new(1, -24, 0, 26), Text = "", TextSize = 16, TextColor3 = C.gold, ZIndex = 6, Parent = self.drillBox })
	local track = new("Frame", { Position = UDim2.new(0, 14, 1, -14), Size = UDim2.new(1, -28, 0, 6), BackgroundColor3 = C.black, BackgroundTransparency = 0.4, ZIndex = 6, Parent = self.drillBox }, { Ui.corner(3) })
	self.drillFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.green, ZIndex = 7, Parent = track }, { Ui.corner(3) })
	self.pain, self.painV = Ui.edges(root, Color3.fromRGB(150, 12, 8), 1), 0
	self.rule = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.27, 37), Size = UDim2.fromOffset(0, 2), BackgroundColor3 = C.gold, ZIndex = 8, Parent = root }, { new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }) }) })
	self.keysLine = Ui.text({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -10), Size = UDim2.new(0.9, 0, 0, 22), Text = "", TextSize = 15, TextColor3 = C.dim, TextStrokeTransparency = 0.6, TextTransparency = 1, ZIndex = 5, Parent = root })
	self.barsTop = new("Frame", { Size = UDim2.new(1, 0, 0, 0), BackgroundColor3 = C.black, ZIndex = 6, Parent = root })
	self.barsLow = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 0), BackgroundColor3 = C.black, ZIndex = 6, Parent = root })
	return self
end

-- training card: what to do, how, and how many are left
function Hud:drill(t, d, how)
	self.drillBox.Visible = true
	self.drillAr.Text = d.step .. "/" .. d.count .. "  " .. t.Ar
	self.drillHow.Text = how
	Ui.tween(self.drillFill, 0.2, { Size = UDim2.fromScale(d.done / d.need, 1) })
end

local function panel(parent, right, top)
	local ax = right and 1 or 0
	local f = new("Frame", { AnchorPoint = Vector2.new(ax, 0), Position = UDim2.new(ax, right and -22 or 22, 0, math.max(16, top + 4)), Size = UDim2.fromOffset(330, 92), BackgroundTransparency = 1, Parent = parent })
	local xa = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left
	local p = { frame = f }
	p.name = Ui.text({ Size = UDim2.new(1, 0, 0, 24), Text = "", FontFace = Ui.Bold, TextSize = 19, TextXAlignment = xa, TextStrokeTransparency = 0.5, TextWrapped = false, Parent = f })
	p.hp = Ui.bar({ Size = UDim2.new(1, 0, 0, 17), Position = UDim2.fromOffset(0, 28) }, right and C.red or C.green)
	p.st = Ui.bar({ Size = UDim2.new(0.78, 0, 0, 8), Position = UDim2.new(right and 0.22 or 0, 0, 0, 49) }, C.blue)
	p.wr = Ui.bar({ Size = UDim2.new(0.56, 0, 0, 6), Position = UDim2.new(right and 0.44 or 0, 0, 0, 61) }, C.gold)
	for _, b in { p.hp, p.st, p.wr } do
		b.frame.Parent = f
		if right then for _, x in { b.fill, b.lag } do x.AnchorPoint, x.Position = Vector2.new(1, 0), UDim2.fromScale(1, 0) end end
	end
	p.info = Ui.text({ Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 70), Text = "", TextSize = 14, TextColor3 = C.gold, TextXAlignment = xa, TextStrokeTransparency = 0.6, TextWrapped = false, Parent = f })
	return p
end

-- roster: { {slot, team, hero, name}, ... }
function Hud:begin(roster, you, mode)
	for _, p in self.panels do p.frame:Destroy() end
	for _, f in self.floats do f.frame:Destroy() end
	self.panels, self.floats, self.roster, self.you = {}, {}, roster, you
	self.myTeam = roster[you].team
	for i, r in roster do
		if i ~= you then
			local mate = r.team == self.myTeam
			local f = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Size = UDim2.fromOffset(128, 26), BackgroundTransparency = 1, Visible = false, ZIndex = 2, Parent = self.root })
			Ui.text({ Size = UDim2.new(1, 60, 0, 16), Position = UDim2.fromOffset(-30, 0), Text = r.name, TextSize = 13, FontFace = Ui.Bold, TextColor3 = mate and C.blue or C.text, TextStrokeTransparency = 0.5, TextWrapped = false, Parent = f })
			local b = Ui.bar({ Size = UDim2.new(1, 0, 0, 7), Position = UDim2.fromOffset(0, 18) }, mate and C.blue or C.red)
			b.frame.Parent = f
			self.floats[i] = { frame = f, bar = b }
		end
	end
	self.panels.me, self.panels.foe = panel(self.root, false, self.layer.top), panel(self.root, true, self.layer.top)
	local training, story = mode == "Training", mode == "Story"
	self.single = training or story
	for team = 1, 2 do for _, p in self.pips[team] do p.Visible = not self.single end end
	self.drillBox.Visible = false
	self:score({ 0, 0 }, 1)
	if self.single then self.roundText.Text = training and "تدريب" or "نزال القصة" end
	self.root.Visible = true
	self.promptBox.Visible, self.promptNow = false, nil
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
				Ui.tween(p, 0.5, { Size = UDim2.fromOffset(13, 13) }, Enum.EasingStyle.Back)
			end
			p.BackgroundColor3 = on and C.gold or C.black
			p.BackgroundTransparency = on and 0 or 0.4
		end
	end
	if round and not self.single then self.roundText.Text = "الجولة " .. round end
end

-- low = lower third of the screen, so it never covers the winner's face
function Hud:banner(ar, en, color, time, low)
	self.bannerId = (self.bannerId or 0) + 1
	local y = low and 0.72 or 0.27
	self.big.Position, self.bigSub.Position, self.rule.Position = UDim2.fromScale(0.5, y), UDim2.new(0.5, 0, y, 42), UDim2.new(0.5, 0, y, 37)
	local id = self.bannerId
	self.big.Text, self.big.TextColor3 = ar, color or C.text
	self.bigSub.Text = en or ""
	for _, l in { self.big, self.bigSub } do
		l.TextTransparency, l.TextStrokeTransparency = 1, 1
		Ui.tween(l, 0.18, { TextTransparency = 0, TextStrokeTransparency = 0.55 })
	end
	self.big.TextSize = 78
	Ui.tween(self.big, 0.28, { TextSize = 58 }, Enum.EasingStyle.Quart)
	self.rule.BackgroundColor3, self.rule.Size = color or C.gold, UDim2.fromOffset(0, 2)
	Ui.tween(self.rule, 0.5, { Size = UDim2.fromOffset(460, 2) }, Enum.EasingStyle.Quart)
	task.delay(time or 1.4, function()
		if self.bannerId ~= id then return end
		for _, l in { self.big, self.bigSub } do Ui.tween(l, 0.4, { TextTransparency = 1, TextStrokeTransparency = 1 }) end
		Ui.tween(self.rule, 0.35, { Size = UDim2.fromOffset(0, 2) })
	end)
end

-- key reminder along the bottom edge, for keyboards only
function Hud:legend(text, time)
	self.keysLine.Text = text
	Ui.tween(self.keysLine, 0.4, { TextTransparency = 0 })
	task.delay(time, function() Ui.tween(self.keysLine, 0.8, { TextTransparency = 1 }) end)
end

-- native: the words as spoken, shown small above the Arabic line
function Hud:subtitle(who, line, time, native)
	self.subs = self.subs + 1
	local id = self.subs
	self.sub.Text = (native and native ~= line and '<font size="15" color="#b0a496">' .. native .. "</font>\n" or "") .. '<font color="#e2ac5c">' .. who .. ":</font> " .. line
	Ui.tween(self.sub, 0.15, { TextTransparency = 0 })
	task.delay(time or 3, function() if self.subs == id then Ui.tween(self.sub, 0.4, { TextTransparency = 1 }) end end)
end

function Hud:note(text, color)
	self.noteLeft = 0.75
	self.sign.note.Text, self.sign.note.TextColor3 = text, color or C.text
	self.sign.note.TextSize = 25
	Ui.tween(self.sign.note, 0.16, { TextSize = 18 }, Enum.EasingStyle.Back)
end

function Hud:prompt(text, color)
	if text == self.promptNow then return end
	self.promptNow = text
	self.promptBox.Visible = text ~= nil
	if text then
		self.promptText.Text = text
		self.promptBox:FindFirstChildOfClass("UIStroke").Color = color or C.gold
	end
end

function Hud:hurt(power)
	self.painV = math.max(self.painV, 0.3 + 0.55 * power)
end
function Hud:letterbox(on)
	local h = on and 58 or 0
	if self.boxed == on then return end
	self.boxed = on
	Ui.tween(self.barsTop, 0.3, { Size = UDim2.new(1, 0, 0, h) })
	Ui.tween(self.barsLow, 0.3, { Size = UDim2.new(1, 0, 0, h) })
end

local function status(r, hero)
	local t = {}
	if hero.stack and r.stacks > 0 then t[#t + 1] = hero.stack.Ar .. " " .. r.stacks .. "/" .. hero.stack.max end
	if r.stance > 0 then t[#t + 1] = hero.stances[hero.stanceIds[r.stance]].Ar end
	if r.raging then t[#t + 1] = "غضب" .. (r.shield > 0 and " +" .. r.shield .. " درع" or "") end
	if r.burning then t[#t + 1] = "يحترق" end
	if r.bleeding then t[#t + 1] = "ينزف" end
	if r.winded then t[#t + 1] = "منهك" end
	return table.concat(t, "  •  ")
end

-- d: rows, foe (slot), project(worldPos) -> Vector2? in layout units, posOf(slot) -> Vector3, left (seconds), cine (bool)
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
	self.pain.set(math.max(self.painV > 0.02 and self.painV or 0, low > 0 and (0.2 + 0.32 * low) * (0.72 + 0.28 * math.sin(self.t * 6.5)) or 0))
	self.leave.Visible = not d.cine and not d.over
	local foe = d.foe and d.rows[d.foe]
	for key, r in { me = me, foe = foe or false } do
		local p = self.panels[key]
		p.frame.Visible = r ~= false and not d.cine and not d.over
		if r then
			local info = self.roster[r.slot]
			local hero = Heroes.ById[info.hero]
			p.name.Text = info.name .. "  -  " .. hero.Ar
			Ui.setBar(p.hp, r.hp / (info.hp or hero.hp), dt)
			Ui.setBar(p.st, r.sta / hero.st, dt)
			Ui.setBar(p.wr, r.wrath / 100, dt)
			p.st.fill.BackgroundColor3 = r.winded and C.dim or C.blue
			local full = r.wrath >= 100 and math.sin(self.t * 9) > 0
			p.wr.fill.BackgroundColor3 = full and C.white or C.gold
			p.info.Text = status(r, hero)
		end
	end
	for i, f in self.floats do
		local r = d.rows[i]
		local at = r and r.st ~= S.Dead and r.st ~= S.Executed and not d.cine and not d.over and d.project(d.posOf(i) + Vector3.new(0, 7.4, 0))
		-- the locked enemy already has a panel, so the small bar is only for everyone else
		f.frame.Visible = at ~= nil and at ~= false and i ~= d.foe
		if f.frame.Visible then
			f.frame.Position = UDim2.fromOffset(at.X, at.Y)
			Ui.setBar(f.bar, r.hp / (self.roster[i].hp or Heroes.ById[self.roster[i].hero].hp), dt)
		end
	end

	local sign = self.sign
	local alive = foe and foe.st ~= S.Dead and foe.st ~= S.Executed and me.st ~= S.Dead and not d.cine and not d.over
	local at = alive and d.project(d.posOf(d.foe) + Vector3.new(0, 4.1, 0))
	sign.frame.Visible = at ~= nil and at ~= false
	if not sign.frame.Visible then return end
	sign.frame.Position = UDim2.fromOffset(at.X, at.Y)
	local hero = Heroes.ById[self.roster[d.foe].hero]
	local move = foe.st == S.Attack and hero.moves[hero.moveIds[foe.move]]
	local wound = move and foe.wind > 0 and foe.t <= foe.wind + 0.03
	local body = move and (move.k == "bash" or move.k == "shot") -- cannot be guarded by direction
	-- the cue is moved earlier by the connection delay, so "white" means "press now" on any ping
	local lead = math.min(d.lead or 0, 0.3)
	local u = wound and math.clamp((foe.t + lead) / foe.wind, 0, 1) or 0
	local rest = wound and foe.wind - foe.t - lead or 9
	local threat = wound and Config.Mirror[foe.dir] or 0
	local full = foe.stance > 0 and hero.stances[hero.stanceIds[foe.stance]].full
	local mine = Heroes.ById[self.roster[self.you].hero]
	local myFull = me.stance > 0 and mine.stances[mine.stanceIds[me.stance]].full
	local parryNow = rest <= Config.Combat.ParryEarly + Config.Combat.Ease and rest >= Config.Combat.ParryLate
	self.cue = wound and not body and parryNow and threat or nil
	for dir = 1, 3 do
		local o, n = sign.outer[dir], sign.inner[dir]
		local hot = wound and (dir == threat or move.aoe and foe.ub) and not body
		local guards = Config.Mirror[foe.guard] == dir and foe.st ~= S.Stagger and foe.st ~= S.Parried or full
		o.f.BackgroundColor3 = guards and C.text or C.dim
		o.f.BackgroundTransparency = guards and 0.08 or 0.75
		o.fill.Size = UDim2.fromScale(hot and u or 0, 1)
		o.fill.BackgroundColor3 = foe.ub and C.orange or parryNow and C.white or C.red
		o.stroke.Color = hot and (foe.ub and C.orange or C.red) or C.black
		o.stroke.Thickness = hot and 3 or 1.5
		local held = me.guard == dir or myFull
		n.f.BackgroundColor3 = held and C.gold or C.dim
		n.f.BackgroundTransparency = held and 0 or 0.82
	end
	-- a filled core means "do not block": dodge a bash or shot, parry or dodge an unblockable
	sign.core.Visible = wound and (body or foe.ub) or foe.st == S.Grab
	if sign.core.Visible then
		local grab = foe.st == S.Grab
		sign.core.BackgroundColor3 = grab and C.red or C.orange
		local k = 20 + math.sin(self.t * 24) * 3 + u * 8
		sign.core.Size = UDim2.fromOffset(k, k)
	end
	self.noteLeft = (self.noteLeft or 0) - dt
	if self.noteLeft <= 0 then
		local text, col = "", C.text
		if foe.st == S.Grab then text, col = "امسك المسكة!", C.red
		elseif wound and body then text, col = "تفادى!", C.orange
		elseif wound and foe.ub then text, col = "ما تنصد", C.orange
		elseif wound and move.ud then text, col = "ما تتفادى", C.blue end
		sign.note.Text, sign.note.TextColor3 = text, col
	end
end

function Hud:close()
	self.root.Visible = false
	self:letterbox(false)
	self:prompt(nil)
end

return Hud
