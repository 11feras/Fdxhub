-- OATHSTEEL hero select: the five factions on top, the four heroes of the open one, and the chosen hero alive
-- in the hall. A finger, the mouse or the right stick turns them; a tap on a move makes them show it.
local Heroes = require(script.Parent.Parent.Shared.Heroes)
local Pictures = require(script.Parent.Parent.Shared.Portraits)
local Ui = require(script.Parent.UiKit)
local Audio = require(script.Parent.AudioKit)
local Builder = require(script.Parent.HeroBuilder)
local Glyph = require(script.Parent.Glyph)
local Focus = require(script.Parent.Focus)
local Moves = require(script.Parent.Moves)
local new, C = Ui.new, Ui.C
local LEFT, RIGHT, TOP = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right, Enum.TextYAlignment.Top
local HALF = Vector2.new(0.5, 0.5)
local Roster = {}
Roster.__index = Roster

local TAB = { Crown = "CROWN", Rime = "RIME", Lantern = "LANTERN", Jade = "JADE", Tide = "TIDE" }
local FAC = {}
for _, f in Heroes.Factions do FAC[f.id] = Color3.fromRGB(table.unpack(f.color)) end
local EASE = { "EASY", "MEDIUM", "HARD" }
local WEAPON = {
	bellmaul = "BELL MAUL", swordcenser = "SWORD AND CENSER", gateshield = "SWORD AND GATE SHIELD", longsword = "LONGSWORD", iceaxe = "ICE AXE", picks = "TWIN PICKS", runestaff = "RUNE STAFF",
	harpoon = "HARPOON", katana = "BURNING KATANA", umbrella = "BLADED UMBRELLA", mancatcher = "MANCATCHER", nagamaki = "NAGAMAKI", ruyi = "GOLDEN STAFF", firespear = "FIRE SPEAR", fans = "IRON FANS",
	trident = "TRIDENT", cutlasspistol = "CUTLASS AND PISTOL", saifshield = "SAIF AND SHIELD", khanjars = "TWIN KHANJARS", anchor = "SHIP'S ANCHOR",
}

-- hooks: show(id, skin), perform(move, stance). root and layer belong to the menu
function Roster.new(root, layer, hooks)
	return setmetatable({ root = root, layer = layer, hooks = hooks, on = false, turn = 0, centre = 0.5 }, Roster)
end

-- o: title, note, hero, skin, word (what the big button says), pick(id, skin), back()
function Roster:open(o)
	if self.on then self:shut() end
	self.o, self.on = o, true
	self.hero, self.skin = o.hero, o.skin or 1
	self.faction = Heroes.ById[o.hero].faction
	self.turn = 0
	self.box = new("Frame", { Name = "Roster", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 10, Parent = self.root })
	Focus.push(self.box, "pick" .. o.hero)
	self:draw()
	self.hooks.show(self.hero, self.skin)
end
function Roster:shut()
	if not self.on then return end
	self.on = false
	Focus.pop(self.box)
	self.box:Destroy()
	self.box, self.moves = nil, nil
end
function Roster:done()
	Audio.ui("go")
	local o, id, skin = self.o, self.hero, self.skin
	self:shut()
	o.pick(id, skin)
end
function Roster:leave()
	Audio.ui("click")
	local o = self.o
	self:shut()
	o.back()
end

function Roster:look(id, skin)
	if self.hero == id and (skin or self.skin) == self.skin then return end
	if self.hero ~= id then self.skin = 1 end
	self.hero, self.skin = id, skin or self.skin
	self.faction = Heroes.ById[id].faction
	self.turn = 0
	self.hooks.show(self.hero, self.skin)
	self:draw()
end
function Roster:nation(id)
	if self.faction == id then return end
	self:look(Heroes.ofFaction(id)[1].id)
end

-- pad and arrow keys while this screen is open
function Roster:ui(what, v)
	if what == "move" then
		if Focus.move(v) then
			Audio.ui("hover")
			-- walking over the heroes shows them at once
			local id = Focus.key and Focus.key:match("^pick(.+)$")
			if id and Heroes.ById[id] and id ~= self.hero then
				self:look(id)
			end
		end
	elseif what == "pick" then
		if Focus.key == "pick" .. self.hero then self:done() else Focus.press() end
	elseif what == "back" then self:leave()
	elseif what == "prev" or what == "next" then
		local at = 1
		for i, f in Heroes.Factions do if f.id == self.faction then at = i end end
		Audio.ui("page")
		self:nation(Heroes.Factions[(at - 1 + (what == "next" and 1 or -1)) % #Heroes.Factions + 1].id)
		Focus.restore("pick" .. self.hero)
	elseif what == "scroll" then
		if self.moves then self.moves.CanvasPosition = Vector2.new(0, math.max(0, self.moves.CanvasPosition.Y + v)) end
	elseif what == "turn" then
		self.turn = self.turn + v
	end
end

function Roster:draw()
	if not self.on then return end
	local box, L, h = self.box, self.layer, Heroes.ById[self.hero]
	local at = self.moves and self.movesOf == self.hero and self.moves.CanvasPosition or Vector2.zero
	box:ClearAllChildren()
	local w, hh = L.w, L.h
	local tone = FAC[h.faction]
	local wide = w >= 900
	local thumbs = self.device == "touch"

	-- soft shadows behind the words, an open middle for the hero
	new("Frame", { Size = UDim2.new(1, 0, 0, 150), BackgroundColor3 = C.black, BackgroundTransparency = 0.1, ZIndex = 10, Parent = box }, { new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) }) }) })
	new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 170), BackgroundColor3 = C.black, BackgroundTransparency = 0.1, ZIndex = 10, Parent = box }, { new("UIGradient", { Rotation = -90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) }) }) })
	-- a drag anywhere in the open middle turns the hero
	local drag = new("TextButton", { Name = "Turn", Text = "", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 10, Parent = box })
	drag.Selectable = false
	drag.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then self.grip = i.Position.X end
	end)
	drag.InputChanged:Connect(function(i)
		if self.grip and (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseMovement) then
			self.turn = self.turn + (i.Position.X - self.grip) * 0.011
			self.grip = i.Position.X
		end
	end)
	drag.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then self.grip = nil end
	end)

	local tx = L.top > 0 and L.left + 12 or 20
	local ty = 8
	Ui.text({ Position = UDim2.fromOffset(tx, ty), Size = UDim2.new(1, -tx - 150, 0, 36), Text = self.o.title, FontFace = Ui.Title, TextSize = 30, TextXAlignment = LEFT, TextStrokeTransparency = 0.5, TextWrapped = false, ZIndex = 12, Parent = box })
	Ui.button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, ty), Size = UDim2.fromOffset(110, 36), text = "BACK", key = "rosterBack", small = true, ZIndex = 12, Parent = box, onClick = function() self:leave() end })

	-- factions
	local y1 = math.max(ty + 42, L.top + 4)
	local bw = (w - 32 - 4 * 6) / 5
	for i, f in Heroes.Factions do
		local on = f.id == self.faction
		local b = Ui.button({ Position = UDim2.fromOffset(16 + (i - 1) * (bw + 6), y1), Size = UDim2.fromOffset(bw, 46), text = TAB[f.id], key = "nation" .. f.id, small = true, ZIndex = 12, Parent = box, onClick = function()
			Audio.ui("page")
			self:nation(f.id)
		end })
		local name = b.Main
		name.TextXAlignment, name.TextSize = LEFT, wide and 16 or 13
		name.Position, name.Size = UDim2.fromOffset(wide and 52 or 40, 0), UDim2.new(1, wide and -56 or -42, 1, 0)
		Ui.emblem(b, f.id, wide and 32 or 26, FAC[f.id]:Lerp(C.white, on and 0.45 or 0.15), { AnchorPoint = HALF, Position = UDim2.new(0, wide and 28 or 22, 0.5, 0), ZIndex = 13 })
		Ui.mark(b, on, FAC[f.id])
	end
	local y2 = y1 + 54
	local low = hh - 14

	-- the four heroes of the faction
	local list = Heroes.ofFaction(self.faction)
	local pw = wide and math.clamp(w * 0.31, 300, 380) or 282
	local cw, ch = wide and 216 or (w - 32 - 24) / 4, wide and math.min(96, (low - y2 - 24) / 4) or 84
	for i, o in list do
		local on = o.id == self.hero
		local pos = wide and UDim2.fromOffset(16, y2 + (i - 1) * (ch + 8)) or UDim2.fromOffset(16 + (i - 1) * (cw + 8), low - ch)
		local b = new("TextButton", { Name = "pick" .. o.id, Text = "", Position = pos, Size = UDim2.fromOffset(cw, ch), BackgroundColor3 = C.raised, BackgroundTransparency = 0.12, ClipsDescendants = false, ZIndex = 12, Parent = box }, { Ui.corner(4), Ui.stroke(C.line, 1, 0.3) })
		b.Selectable = false
		local face = Pictures[o.id]
		local side = math.min(ch - 8, wide and 88 or 50)
		if face then
			new("ImageLabel", { Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(side, side), BackgroundTransparency = 1, Image = face, ZIndex = 13, Parent = b }, { Ui.corner(3) })
		elseif not Pictures.mount(b, o.id, on and self.skin or 1, side, tone) then
			Ui.emblem(b, o.faction, side * 0.62, FAC[o.faction]:Lerp(C.white, on and 0.4 or 0.1), { AnchorPoint = HALF, Position = UDim2.fromOffset(4 + side / 2, 4 + side / 2), ZIndex = 13 })
		end
		local x = wide and side + 14 or side + 6
		local long = wide and #o.En > 11 and o.En:find(" ") ~= nil -- two lines
		local size = long and 13 or math.min(15, (cw - (wide and x + 8 or 12)) / (#o.En * 0.7))
		Ui.text({ Position = wide and UDim2.fromOffset(x, 6) or UDim2.fromOffset(6, ch - 24), Size = wide and UDim2.new(1, -x - 6, 0, ch * 0.5) or UDim2.new(1, -10, 0, 20), Text = o.En, FontFace = Ui.Bold, TextSize = size, TextColor3 = on and C.white or C.text, TextXAlignment = LEFT, TextWrapped = long, ZIndex = 13, Parent = b })
		for k = 1, 3 do
			local full = k <= o.level
			new("Frame", { AnchorPoint = HALF, Position = wide and UDim2.fromOffset(x + 6 + (k - 1) * 17, ch * 0.5 + 16) or UDim2.fromOffset(x + 12 + (k - 1) * 17, ch * 0.34), Size = UDim2.fromOffset(9, 9), Rotation = 45, BackgroundColor3 = full and C.gold or C.black, BackgroundTransparency = full and 0 or 0.4, ZIndex = 13, Parent = b }, { Ui.stroke(C.gold, 1, 0.4) })
		end
		local function press()
			if self.hero == o.id then return end
			Audio.ui("click")
			self:look(o.id)
			Focus.restore("pick" .. o.id)
		end
		b.Activated:Connect(press)
		Ui.track(b, { click = press, key = "pick" .. o.id })
		Ui.mark(b, on, FAC[o.faction])
	end

	-- who that is and everything they can do
	local px = w - pw - 16
	local gh = 52
	local bottom = wide and low or low - ch - 10
	local ph = bottom - y2 - (wide and 0 or gh + 8)
	local info = new("Frame", { Name = "Info", Position = UDim2.fromOffset(px, y2), Size = UDim2.fromOffset(pw, ph), BackgroundColor3 = C.panel, BackgroundTransparency = 0.16, ZIndex = 11, Parent = box }, { Ui.corner(4), Ui.stroke(tone, 1.2, 0.4) })
	local short = ph < 380
	Ui.text({ Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -28, 0, 30), Text = h.En, FontFace = Ui.Title, TextSize = math.min(28, (pw - 28) / (#h.En * 0.74)), TextColor3 = tone:Lerp(C.white, 0.35), TextXAlignment = LEFT, TextWrapped = false, ZIndex = 12, Parent = info })
	local second = h.person:upper() .. "  /  " .. (WEAPON[h.weapon] or h.weapon:upper())
	Ui.text({ Position = UDim2.fromOffset(14, 36), Size = UDim2.new(1, -28, 0, 16), Text = second, FontFace = Ui.Bold, TextSize = math.min(12, (pw - 28) / (#second * 0.7)), TextColor3 = C.dim, TextXAlignment = LEFT, TextWrapped = false, ZIndex = 12, Parent = info })
	local y = 56
	Ui.text({ Position = UDim2.fromOffset(14, y), Size = UDim2.new(1, -28, 0, short and 32 or 50), Text = h.role, TextSize = short and 12 or 13, TextXAlignment = LEFT, TextYAlignment = TOP, ZIndex = 12, Parent = info })
	y = y + (short and 36 or 54)
	local third = (pw - 28 - 16) / 3
	for i, s in { { "HEALTH", h.hp / 150, C.green }, { "STAMINA", h.st / 140, C.blue }, { "SPEED", (h.speed - 0.7) / 0.45, C.gold } } do
		local x = 14 + (i - 1) * (third + 8)
		Ui.text({ Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(third, 12), Text = s[1], FontFace = Ui.Bold, TextSize = 10, TextColor3 = C.dim, TextXAlignment = LEFT, TextWrapped = false, ZIndex = 12, Parent = info })
		local b = new("Frame", { Position = UDim2.fromOffset(x, y + 14), Size = UDim2.fromOffset(third, 7), BackgroundColor3 = C.black, BackgroundTransparency = 0.4, ZIndex = 12, Parent = info }, { Ui.corner(3) })
		new("Frame", { Size = UDim2.fromScale(math.clamp(s[2], 0.08, 1), 1), BackgroundColor3 = s[3], ZIndex = 13, Parent = b }, { Ui.corner(3) })
	end
	y = y + 27
	local ease = EASE[h.level]
	Ui.text({ Position = UDim2.fromOffset(14, y), Size = UDim2.new(1, -28, 0, 16), Text = ease .. "   /   TAP A MOVE TO SEE IT", FontFace = Ui.Bold, TextSize = 11, TextColor3 = C.gold, TextXAlignment = LEFT, TextWrapped = false, ZIndex = 12, Parent = info })
	y = y + 20
	local page = new("ScrollingFrame", { Name = "Moves", Position = UDim2.fromOffset(8, y), Size = UDim2.new(1, -16, 1, -y - 8), BackgroundTransparency = 1, ScrollBarThickness = 4, ScrollBarImageColor3 = C.gold, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y, Selectable = false, ZIndex = 12, Parent = info }, { Ui.list(4), Ui.pad(4, 2) })
	self.moves, self.movesOf = page, self.hero
	for i, e in Moves.kit(h) do
		Moves.row(page, i, e, pw - 40, function() self.hooks.perform(e[4], e[5]) end)
	end
	page.CanvasPosition = at

	-- the outfit and the big button, under the hero
	local mx, mw
	if wide then mx, mw = 16 + cw + 14, px - 14 - (16 + cw + 14) else mx, mw = 16, px - 10 - 16 end
	self.centre = (mx + mw / 2) / w
	local gw = math.min(mw, 330)
	local go = wide and { mx + (mw - gw) / 2, low - gh, gw } or { px, bottom - gh, pw }
	Ui.button({ Position = UDim2.fromOffset(go[1], go[2]), Size = UDim2.fromOffset(go[3], gh), text = self.o.word or "SELECT", key = "rosterGo", primary = true, ZIndex = 12, Parent = box, onClick = function() self:done() end })
	local oy = wide and low - gh - 46 or bottom - 44
	local ow = math.min(mw, 330)
	local fit = new("TextButton", { Name = "Outfit", Text = "", Position = UDim2.fromOffset(mx + (mw - ow) / 2, oy), Size = UDim2.fromOffset(ow, 38), BackgroundColor3 = C.panel, BackgroundTransparency = 0.2, ZIndex = 12, Parent = box }, { Ui.corner(4), Ui.stroke(C.line, 1, 0.3) })
	fit.Selectable = false
	Ui.text({ AnchorPoint = HALF, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -92, 1, 0), Text = "OUTFIT " .. self.skin .. "/3:  " .. Builder.skinName(self.hero, self.skin):upper(), FontFace = Ui.Bold, TextSize = 13, TextWrapped = false, ZIndex = 13, Parent = fit })
	local function dress(by)
		Audio.ui("click")
		self.skin = (self.skin - 1 + by) % 3 + 1
		self.hooks.show(self.hero, self.skin)
		self:draw()
	end
	Ui.button({ text = "<", plain = true, Position = UDim2.fromOffset(0, 0), Size = UDim2.new(0, 42, 1, 0), ZIndex = 13, Parent = fit, onClick = function() dress(-1) end })
	Ui.button({ text = ">", plain = true, Position = UDim2.new(1, -42, 0, 0), Size = UDim2.new(0, 42, 1, 0), ZIndex = 13, Parent = fit, onClick = function() dress(1) end })
	Ui.track(fit, { key = "rosterFit", adjust = dress, click = function() dress(1) end })
	-- how to turn the hero
	if not thumbs and self.device == "pad" then
		local f, fw = Glyph.item(box, "look", "TURN", 20, { ZIndex = 12 })
		f.Position = UDim2.fromOffset(mx + (mw - fw) / 2, oy - 26)
	else
		Ui.text({ Position = UDim2.fromOffset(mx, oy - 22), Size = UDim2.fromOffset(mw, 18), Text = "DRAG TO TURN", FontFace = Ui.Bold, TextSize = 11, TextColor3 = C.dim, TextStrokeTransparency = 0.6, TextWrapped = false, ZIndex = 12, Parent = box })
	end
	Focus.restore()
end

return Roster
