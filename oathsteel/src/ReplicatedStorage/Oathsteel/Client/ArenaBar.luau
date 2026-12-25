-- OATHSTEEL training arena on the screen: what the partner is doing with a way to change it at once, and a
-- card that tells what the last blow was, what it did, what it cost and how fast it was.
local Practice = require(script.Parent.Parent.Shared.Practice)
local Config = require(script.Parent.Parent.Shared.Config)
local Ui = require(script.Parent.UiKit)
local Glyph = require(script.Parent.Glyph)
local Moves = require(script.Parent.Moves)
local new, C = Ui.new, Ui.C
local LEFT = Enum.TextXAlignment.Left
local HALF = Vector2.new(0.5, 0.5)
local Bar = {}
Bar.__index = Bar

-- hooks: turn(key, by), again()
function Bar.new(root, layer, hooks)
	local self = setmetatable({ root = root, layer = layer, hooks = hooks, rules = Practice.clean(nil), sum = 0, hits = 0, last = -9, t = 0 }, Bar)
	self.box = new("Frame", { Name = "Arena", AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, ZIndex = 5, Parent = root })
	self.card = new("Frame", { Name = "Readout", BackgroundColor3 = C.ink, BackgroundTransparency = 0.3, Visible = false, ZIndex = 5, Parent = root }, { Ui.corner(4), Ui.stroke(C.line, 1, 0.3) })
	self.name = Ui.text({ Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -24, 0, 22), Text = "", FontFace = Ui.Bold, TextSize = 15, TextColor3 = C.gold, TextXAlignment = LEFT, TextWrapped = false, ZIndex = 6, Parent = self.card })
	self.cells = {}
	for i, k in { "DAMAGE", "STAMINA", "SPEED", "COMBO" } do
		local x, y = (i - 1) % 2, (i - 1) // 2
		local f = new("Frame", { Position = UDim2.new(x * 0.5, 12, 0, 30 + y * 36), Size = UDim2.new(0.5, -16, 0, 34), BackgroundTransparency = 1, ZIndex = 6, Parent = self.card })
		Ui.text({ Size = UDim2.new(1, 0, 0, 13), Text = k, FontFace = Ui.Bold, TextSize = 10, TextColor3 = C.dim, TextXAlignment = LEFT, TextWrapped = false, ZIndex = 6, Parent = f })
		self.cells[k] = Ui.text({ Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 0, 20), Text = "-", FontFace = Ui.Bold, TextSize = 17, TextXAlignment = LEFT, TextWrapped = false, ZIndex = 6, Parent = f })
	end
	self:layout("keys")
	return self
end

-- one line with an arrow on each side: the partner, or its defence. keys: the buttons that turn it
function Bar:line(y, w, h, key, text, tone, left, right)
	local thumbs = self.device == "touch"
	local f = new("Frame", { Position = UDim2.new(0.5, -w / 2, 0, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = C.ink, BackgroundTransparency = 0.3, ZIndex = 5, Parent = self.box }, { Ui.corner(4), Ui.stroke(tone, 1.2, 0.35) })
	local label = Ui.text({ AnchorPoint = HALF, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -92, 1, 0), Text = text, FontFace = Ui.Bold, TextSize = math.min(h * 0.5, (w - 96) / (#text * 0.68)), TextColor3 = tone, TextWrapped = false, ZIndex = 6, Parent = f })
	for i, by in { -1, 1 } do
		local act = right
		if i == 1 then act = left end
		if thumbs then
			local b = new("TextButton", { Text = i == 1 and "<" or ">", FontFace = Ui.Bold, TextSize = 22, TextColor3 = C.text, BackgroundColor3 = C.raised, BackgroundTransparency = 0.2, Position = i == 1 and UDim2.fromOffset(0, 0) or UDim2.new(1, -44, 0, 0), Size = UDim2.new(0, 44, 1, 0), ZIndex = 6, Parent = f }, { Ui.corner(4) })
			b.Selectable = false
			b.Activated:Connect(function() self.hooks.turn(key, by) end)
		elseif act then
			Glyph.icon(f, act, h - 8, { AnchorPoint = HALF, Position = i == 1 and UDim2.new(0, 22, 0.5, 0) or UDim2.new(1, -22, 0.5, 0), ZIndex = 6 })
		end
	end
	return label
end

function Bar:layout(device)
	self.device = device
	self.box:ClearAllChildren()
	local w, thumbs = self.layer.w, device == "touch"
	local bw = math.min(380, w - (thumbs and 330 or 40))
	local _, act = Practice.find(Practice.Acts, self.rules.act)
	local _, guard = Practice.find(Practice.Guards, self.rules.guard)
	self.box.Position = UDim2.new(0.5, 0, 0, thumbs and self.layer.top + 6 or 12)
	self.box.Size = UDim2.fromOffset(bw, 110)
	self:line(0, bw, thumbs and 38 or 34, "act", "OPPONENT: " .. act.En, C.gold, "feat1", "feat3")
	local fight = self.rules.act == "fight"
	if fight then
		Ui.text({ Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 0, 20), Text = act.note, FontFace = Ui.Bold, TextSize = math.min(12, bw / (#act.note * 0.6)), TextColor3 = C.dim, TextStrokeTransparency = 0.6, TextWrapped = false, ZIndex = 5, Parent = self.box })
	else
		self:line(thumbs and 43 or 39, bw, thumbs and 34 or 28, "guard", "DEFENCE: " .. guard.En, C.text, nil, "feat2")
	end
	-- everybody back to the start
	local y = fight and 64 or thumbs and 82 or 72
	if thumbs then
		local b = new("TextButton", { Text = "BACK TO START", FontFace = Ui.Bold, TextSize = 12, TextColor3 = C.dim, BackgroundColor3 = C.ink, BackgroundTransparency = 0.35, Position = UDim2.new(0.5, -70, 0, y), Size = UDim2.fromOffset(140, 28), ZIndex = 6, Parent = self.box }, { Ui.corner(4) })
		b.Selectable = false
		b.Activated:Connect(function() self.hooks.again() end)
	else
		local f, fw = Glyph.item(self.box, "feat4", "BACK TO START", 20, { ZIndex = 5 })
		f.Position = UDim2.new(0.5, -fw / 2, 0, y)
	end
	-- the card keeps to the left edge, above the stick of a touch screen
	self.card.Size = UDim2.fromOffset(thumbs and 176 or 212, 104)
	self.card.Position = thumbs and UDim2.new(0, 12, 0.3, 0) or UDim2.new(0, 22, 0.5, -52)
	-- names over the heads stay under all this
	self.bottom = self.box.Position.Y.Offset + y + (thumbs and 28 or 22) + 36
end

function Bar:set(rules)
	self.rules = rules
	self:layout(self.device)
end

local function cost(m) return math.floor((m.cost or m.k == "light" and Config.Stamina.Light or Config.Stamina.Heavy) + 0.5) end

-- mine: this happened to the enemy because of us
function Bar:see(e, hero, mine)
	if e.e == "start" and mine then
		local m = hero.moves[hero.moveIds[e.move]]
		if not m then return end
		self.card.Visible = true
		self.name.Text = Moves.called(m)
		self.name.TextSize = math.min(15, (self.card.Size.X.Offset - 24) / (#self.name.Text * 0.68))
		self.name.TextColor3 = e.ub and C.orange or C.gold
		self.cells.DAMAGE.Text, self.cells.DAMAGE.TextColor3 = "-", C.text
		self.cells.STAMINA.Text = tostring(cost(m))
		self.cells.SPEED.Text = math.floor(m.t * 1000 + 0.5) .. " MS"
	elseif e.e == "hit" and mine then
		if self.t - self.last > 1.6 then self.sum, self.hits = 0, 0 end
		self.sum, self.hits, self.last = self.sum + e.dmg, self.hits + 1, self.t
		self.cells.DAMAGE.Text, self.cells.DAMAGE.TextColor3 = tostring(e.dmg), C.green
		self.cells.COMBO.Text = self.hits > 1 and self.hits .. " / " .. self.sum or tostring(self.sum)
	elseif mine and (e.e == "block" or e.e == "parry" or e.e == "miss" or e.e == "superior" or e.e == "deflect") then
		self.cells.DAMAGE.Text, self.cells.DAMAGE.TextColor3 = e.e == "block" and "BLOCKED" or e.e == "miss" and "DODGED" or "PARRIED", C.red
	end
end
function Bar:step(dt) self.t = self.t + dt end

function Bar:show(on)
	self.box.Visible = on
	if not on then self.card.Visible = false end
end
function Bar:destroy()
	self.box:Destroy()
	self.card:Destroy()
end

return Bar
