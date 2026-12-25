-- OATHSTEEL curtain: covers every change of place. Before a match it shows who is fighting and a tip,
-- which also hides the moment the fighters are being built.
local Ui = require(script.Parent.UiKit)
local Glyph = require(script.Parent.Glyph)
local new, C = Ui.new, Ui.C
local Curtain = {}
Curtain.__index = Curtain

Curtain.Tips = {
	"You only block the side your guard points to. Watch for the red blade over the enemy.",
	"When the red blade flashes WHITE, press {heavy}. That is a parry. Parry a light attack and your next heavy is free.",
	"ORANGE means it cannot be blocked. Push a side and press {dodge}.",
	"If the enemy blocks everything, break the guard with {gb}, then press {heavy} for a free hit, or {gb} again to throw.",
	"{feint} cancels your own heavy. Use it on enemies who wait for the parry.",
	"With an empty green bar you are slow, and there are no feints, rolls or chains until it is full again. Step back and breathe.",
	"In danger? Press {dodge} twice with the stick pulled back and you roll away. It costs a lot of breath.",
	"A heavy from above has its own speed and strength. The list of moves tells you both.",
	"The two broken edges of the arena kill. Do not stand with your back to them.",
	"Kill with a heavy, then press {heavy} again for an execution. It gives health back.",
	"Alone against several enemies, every blow you take or stop fills the shield next to your health with gold. When it is full, press {wrath} for Revenge.",
	"Too hard or too easy? Open the menu with {menu} and change the bot strength at any time.",
	"Attack from a side the enemy is not guarding: the shining blade shows their guard.",
}
Curtain.Front = {}
Curtain.Front.Dominion = {
	"Stand in the ring of A or C until the colour is full. Then it earns points, twice as fast while you stay.",
	"The middle zone B belongs to the soldiers. Every one you cut down is worth a point and a little renown.",
	"Hold two zones and the points come by themselves. Do not all run to the same place.",
	"At 1000 points the other side BREAKS: whoever falls stays down. Finish them before they take a zone back.",
	"A friend lies on the ground? Stand next to them and press {gb} to help them up.",
	"An execution keeps the enemy away for longer, and nobody can help them up.",
	"Zones, soldiers and fallen enemies give renown. Renown opens your four feats, one after another.",
	"Two against one: point your guard to the side the red blade shows, whoever strikes.",
}
Curtain.Front.Skirmish = {
	"A kill is worth 35 points, and up to 30 more when no friend stands next to you.",
	"Stay alive: every further enemy you bring down without falling is worth more.",
	"The captain with the gold band leads the soldiers. He takes a few blows and is worth 25 points.",
	"Boosts lie in the field: press {gb} next to one. They make you stronger, harder to hurt, faster, or heal you.",
	"At 1000 points the other side BREAKS and nobody of it comes back.",
}
Curtain.Front.Elimination = {
	"You start in front of your own enemy. Whoever wins first helps the others.",
	"Nobody comes back in this round, but a friend can help you up. Press {gb} next to them.",
	"An execution keeps an enemy out for good: nobody can help them up.",
	"The first boosts appear after 20 seconds. Press {gb} next to one to take it.",
	"Outnumbered? Fill the gold shield with blocks and press {wrath}.",
}
Curtain.Front.Breach = {
	"The ram only moves while an attacker is beside it. With soldiers and no defender near it goes twice as fast.",
	"Defenders: turn the winch behind the gate with {gb}. The oil falls when the ram stands under it.",
	"Every blow against the ram counts: the less is left of it, the fewer lives the attackers have in the last yard.",
	"Hold the post of the archers and they shoot at the enemy near the ram.",
	"Whoever fells the guardian of the yard is healed, shielded and never gets tired for two minutes.",
	"The big crossbow finds its own aim. Press {gb} next to it, then it needs 25 seconds.",
}
Curtain.Front.Tribute = {
	"Offerings appear after 30 seconds. Press {gb} to lift one, carry it home and press {gb} at a shrine.",
	"Whoever carries an offering is slow and drops it at the first blow. Walk with your friend.",
	"The shrine of wrath makes your team strong, the shrine of shields protects it, the shrine of eyes shows every enemy.",
	"All three in your shrines starts the count. Guard them until it ends.",
	"Robbing a shrine takes three seconds. Let a friend keep the guards busy.",
}

function Curtain.new()
	local layer = Ui.layer("OathCurtain", 40)
	local self = setmetatable({ layer = layer, shut = true, tip = math.random(#Curtain.Tips) }, Curtain)
	-- wider than the layout, so no scaling error can leave a bright line at the border
	self.back = new("Frame", { Position = UDim2.fromOffset(-20, -20), Size = UDim2.new(1, 40, 1, 40), BackgroundColor3 = C.ink, BackgroundTransparency = 0, Active = true, Parent = layer.root })
	self.card = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = layer.root })
	self:title()
	return self
end

function Curtain:title()
	self.card:ClearAllChildren()
	Ui.emblem(self.card, "Oath", 104, C.gold, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -116) })
	Ui.text({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -6), Size = UDim2.fromOffset(690, 90), Text = "OATHSTEEL", FontFace = Ui.Title, TextSize = 84, TextWrapped = false, Parent = self.card })
	Ui.text({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 54), Size = UDim2.fromOffset(690, 30), Text = "FIVE NATIONS. ONE BROKEN SWORD.", FontFace = Ui.Bold, TextSize = 16, TextColor3 = C.gold, TextWrapped = false, Parent = self.card })
	local track = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 96), Size = UDim2.fromOffset(260, 3), BackgroundColor3 = C.line, ClipsDescendants = true, Parent = self.card })
	self.bar = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.gold, Parent = track })
	self.share = 0
end

-- how far the loading is, 0 to 1; never goes back
function Curtain:progress(v)
	if not self.bar or not self.bar.Parent then return end
	self.share = math.max(self.share, math.clamp(v, 0, 1))
	self.bar.Size = UDim2.fromScale(self.share, 1)
end

-- sides: { mine = { {hero, name, color, sign}, ... }, foes = { ... }, note }
function Curtain:versus(sides)
	self.card:ClearAllChildren()
	local tight = self.layer.w < 980
	if sides.map then Ui.text({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.44, -100), Size = UDim2.new(0.8, 0, 0, 40), Text = sides.map, FontFace = Ui.Title, TextSize = 30, TextColor3 = C.gold, TextWrapped = false, Parent = self.card }) end
	for i, list in { sides.mine, sides.foes } do
		local right = i == 2
		local ax = right and 1 or 0
		local col = list[1].color
		local band = new("Frame", { AnchorPoint = Vector2.new(ax, 0.5), Position = UDim2.fromScale(ax, 0.44), Size = UDim2.new(0.47, 0, 0, 176), BackgroundColor3 = col, BackgroundTransparency = 0.25, Parent = self.card }, { new("UIGradient", { Rotation = right and 180 or 0, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }) }) })
		local sign = #list == 1 and (tight and 76 or 128) or 0
		if sign > 0 then
			Ui.emblem(band, list[1].sign, sign, col:Lerp(C.white, 0.35), { AnchorPoint = Vector2.new(ax, 0.5), Position = UDim2.new(ax, right and -24 or 24, 0.5, 0) })
		end
		local inset = sign > 0 and sign + (tight and 38 or 56) or 40
		local xa = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left
		for n, h in list do
			if #list > 2 then
				-- a whole team: one line for each, the hero large and the player small behind it
				local line = new("Frame", { Position = UDim2.fromOffset(right and 0 or 24, (n - 1) * 41 + 6), Size = UDim2.new(1, -24, 0, 41), BackgroundTransparency = 1, Parent = band })
				Ui.emblem(line, h.sign, 26, h.color:Lerp(C.white, 0.35), { AnchorPoint = Vector2.new(ax, 0.5), Position = UDim2.new(ax, 0, 0.5, 0) })
				local wide = self.layer.w * 0.47 - 24 - 36 - 40
				Ui.text({ Position = UDim2.fromOffset(right and 0 or 36, 0), Size = UDim2.new(1, -36, 0, 25), Text = h.hero, FontFace = Ui.Title, TextSize = math.min(22, wide / (#h.hero * 0.72)), TextXAlignment = xa, TextWrapped = false, Parent = line })
				Ui.text({ Position = UDim2.fromOffset(right and 0 or 36, 23), Size = UDim2.new(1, -36, 0, 14), Text = h.name, FontFace = Ui.Bold, TextSize = 11, TextColor3 = h.color:Lerp(C.white, 0.5), TextXAlignment = xa, TextWrapped = false, Parent = line })
				continue
			end
			local y = #list == 1 and 48 or (n - 1) * 78 + 18
			local text = new("Frame", { Position = UDim2.fromOffset(right and 0 or inset, y), Size = UDim2.new(1, -inset, 0, 84), BackgroundTransparency = 1, Parent = band })
			local room = self.layer.w * 0.5 - inset - 58 -- up to the edge of the diamond
			Ui.text({ Size = UDim2.new(1, 0, 0, 44), Text = h.hero, FontFace = Ui.Title, TextSize = math.min(#list == 1 and 40 or 28, room / (#h.hero * 0.72)), TextXAlignment = xa, TextWrapped = false, Parent = text })
			Ui.text({ Position = UDim2.fromOffset(0, #list == 1 and 44 or 38), Size = UDim2.new(1, 0, 0, 24), Text = h.name, FontFace = Ui.Bold, TextSize = 15, TextColor3 = col:Lerp(C.white, 0.5), TextXAlignment = xa, TextWrapped = false, Parent = text })
		end
		band.Position = band.Position + UDim2.fromOffset(right and 90 or -90, 0)
		Ui.tween(band, 0.4, { Position = UDim2.fromScale(ax, 0.44) }, Enum.EasingStyle.Quart)
	end
	local mark = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.44), Size = UDim2.fromOffset(58, 58), Rotation = 45, BackgroundColor3 = C.ink, ZIndex = 3, Parent = self.card }, { Ui.stroke(C.gold, 2.5, 0) })
	Ui.text({ Size = UDim2.fromScale(1, 1), Rotation = -45, Text = "VS", FontFace = Ui.Title, TextSize = 28, TextColor3 = C.gold, ZIndex = 4, Parent = mark })
	if sides.note then Ui.text({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.44, 100), Size = UDim2.new(0.9, 0, 0, 26), Text = sides.note, FontFace = Ui.Bold, TextSize = 15, TextColor3 = C.gold, Parent = self.card }) end
	self.word = Ui.text({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.44, 134), Size = UDim2.new(0.9, 0, 0, 20), Text = "", FontFace = Ui.Bold, TextSize = 12, TextColor3 = C.dim, Parent = self.card })
	local track = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.44, 160), Size = UDim2.fromOffset(220, 3), BackgroundColor3 = C.line, ClipsDescendants = true, Parent = self.card })
	self.glint = new("Frame", { Position = UDim2.fromScale(-0.3, 0), Size = UDim2.fromScale(0.3, 1), BackgroundColor3 = C.gold, Parent = track })
	local tips = Curtain.Front[sides.mode] or Curtain.Tips
	self.tip = self.tip % #tips + 1
	Ui.text({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -40), Size = UDim2.new(0.86, 0, 0, 56), Text = Glyph.text(tips[self.tip]), RichText = true, TextSize = 18, TextColor3 = C.text, Parent = self.card })
end

-- a word on what the screen is waiting for
function Curtain:say(text)
	if self.word and self.word.Parent then self.word.Text = text end
end
-- keeps a small light running, so a long wait never looks like a stopped game
function Curtain:step(clock)
	if self.shut and self.glint and self.glint.Parent then self.glint.Position = UDim2.fromScale(-0.3 + clock * 0.8 % 1 * 1.3, 0) end
end

-- hold = return only once the screen is dark
function Curtain:close(time, hold)
	self.shut = true
	self.back.Visible, self.back.Active = true, true
	Ui.tween(self.back, time or 0.2, { BackgroundTransparency = 0 })
	if hold then task.wait((time or 0.2) + 0.02) end
end
function Curtain:open(time)
	self.shut = false
	self.back.Active = false
	self.card:ClearAllChildren()
	Ui.tween(self.back, time or 0.4, { BackgroundTransparency = 1 })
	task.delay((time or 0.4) + 0.05, function() if not self.shut then self.back.Visible = false end end)
end

return Curtain
