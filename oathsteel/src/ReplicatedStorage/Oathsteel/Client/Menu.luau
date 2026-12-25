-- OATHSTEEL main menu: a live 3D hall with the chosen hero, and six pages on top of it. It works with a
-- finger, a mouse, arrow keys or a pad, and folds its tabs to the top on narrow or square screens.
local Config = require(script.Parent.Parent.Shared.Config)
local Heroes = require(script.Parent.Parent.Shared.Heroes)
local Story = require(script.Parent.Parent.Shared.Story)
local Drills = require(script.Parent.Parent.Shared.Drills)
local Maps = require(script.Parent.Parent.Shared.Maps)
local Feats = require(script.Parent.Parent.Shared.Feats)
local Ui = require(script.Parent.UiKit)
local Audio = require(script.Parent.AudioKit)
local Builder = require(script.Parent.HeroBuilder)
local Glyph = require(script.Parent.Glyph)
local Focus = require(script.Parent.Focus)
local Pause = require(script.Parent.Pause)
local new, C = Ui.new, Ui.C
local LEFT, RIGHT, TOP = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right, Enum.TextYAlignment.Top
local Menu = {}
Menu.__index = Menu

local SECTIONS = {
	{ id = "Play", En = "PLAY" },
	{ id = "Story", En = "STORY MODE", short = "STORY" },
	{ id = "Heroes", En = "HEROES" },
	{ id = "Style", En = "CUSTOMIZATION", short = "CUSTOMIZE" },
	{ id = "Learn", En = "HOW TO PLAY", short = "LEARN" },
	{ id = "Settings", En = "SETTINGS", short = "SETTINGS" },
}
local TAB = { Crown = "CROWN", Rime = "RIME", Lantern = "LANTERN", Jade = "JADE", Tide = "TIDE" }
local FAC = {}
for _, f in Heroes.Factions do FAC[f.id] = Color3.fromRGB(table.unpack(f.color)) end

-- hooks: play(request), hero(id, skin), show(id, skin), quality(name), set(name, value), cancel()
function Menu.new(hooks, touch)
	local layer = Ui.layer("OathMenu", 5)
	local self = setmetatable({
		hooks = hooks, touch = touch, layer = layer, root = layer.root, device = touch and "touch" or "keys", centre = 0.7,
		sel = { hero = "Wukong", skin = 1, mode = "Duel", online = false, faction = "Jade" },
		set = { Music = 0.6, Sfx = 1, Voice = 1, sens = 1, strength = Config.Strength.Default, lock = "Hold", icons = "Auto", models = "Auto", rumble = 1, dead = 0.2, swift = 1, hints = true },
		quality = touch and "Low" or "High", nav = {}, prof = { story = 0, wins = 0, losses = 0, trained = false },
	}, Menu)
	local root = layer.root
	self.shade = new("Frame", { Name = "Shade", Size = UDim2.new(0.74, 0, 1, 0), BackgroundColor3 = C.black, BackgroundTransparency = 0.25, Parent = root }, { new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(0.65, 0.4), NumberSequenceKeypoint.new(1, 1) }) }) })
	self.head = Ui.text({ Size = UDim2.fromOffset(300, 44), Text = "OATHSTEEL", FontFace = Ui.Title, TextSize = 42, TextXAlignment = LEFT, TextWrapped = false, Parent = root })
	self.tabs = new("Frame", { Name = "Tabs", BackgroundTransparency = 1, Parent = root })
	for i, s in SECTIONS do
		self.nav[s.id] = Ui.button({ Name = s.id, text = s.En, key = "tab" .. s.id, small = true, LayoutOrder = i, Parent = self.tabs, onClick = function() Audio.ui("click") self:open(s.id) end })
	end
	self.page = new("ScrollingFrame", { Name = "Page", BackgroundColor3 = C.panel, BackgroundTransparency = 0.14, ScrollBarThickness = 5, ScrollBarImageColor3 = C.gold, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y, Selectable = false, Parent = root }, { Ui.corner(4), Ui.stroke(C.line, 1, 0.3) })
	self.go = Ui.button({ text = "FIGHT", key = "go", primary = true, Parent = root, onClick = function() self:start() end })
	self.go.Main.TextSize = 24
	-- hero plate beside the live model, on a soft shadow so the words never fight with the armour
	self.foot = new("Frame", { Name = "Foot", AnchorPoint = Vector2.new(1, 1), Position = UDim2.fromScale(1, 1), BackgroundColor3 = C.black, Parent = root }, { new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 0.32), NumberSequenceKeypoint.new(1, 0.12) }) }) })
	self.plate = new("Frame", { AnchorPoint = Vector2.new(1, 1), BackgroundTransparency = 1, Parent = root })
	self.plateName = Ui.text({ Size = UDim2.new(1, 0, 0, 40), Text = "", FontFace = Ui.Title, TextSize = 34, TextXAlignment = RIGHT, TextStrokeTransparency = 0.5, TextWrapped = false, Parent = self.plate })
	self.plateWho = Ui.text({ Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 40), Text = "", FontFace = Ui.Bold, TextSize = 14, TextXAlignment = RIGHT, TextStrokeTransparency = 0.6, TextWrapped = false, Parent = self.plate })
	self.plateLine = Ui.text({ Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 62), Text = "", TextSize = 14, TextColor3 = C.dim, TextXAlignment = RIGHT, TextYAlignment = TOP, TextStrokeTransparency = 0.6, Parent = self.plate })
	self.wait = Ui.text({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 0, -4), Size = UDim2.new(1, 0, 0, 20), Text = "", FontFace = Ui.Bold, TextSize = 13, TextColor3 = C.gold, TextXAlignment = RIGHT, TextStrokeTransparency = 0.6, TextWrapped = false, Parent = self.plate })
	self.record = Ui.text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 16), Size = UDim2.fromOffset(240, 24), Text = "", FontFace = Ui.Bold, TextSize = 14, TextColor3 = C.dim, TextXAlignment = RIGHT, TextStrokeTransparency = 0.7, TextWrapped = false, Parent = root })
	self.help = new("Frame", { Name = "Help", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -22, 1, -14), Size = UDim2.fromOffset(300, 24), BackgroundTransparency = 1, Visible = false, Parent = root })
	layer.onFit = function() self:fit() end
	self:fit()
	self:open("Play")
	return self
end

-- a hero is still being made ready; the old one stands on the dais until then
function Menu:loading(on)
	self.wait.Text = on and "PUTTING ON THE ARMOUR ..." or ""
end

-- wide screens keep the tabs on the left; narrow and square ones move them to the top, so the hero
-- always has room to be seen
function Menu:fit()
	local w, h, bar = self.layer.w, self.layer.h, self.layer.top
	local wide = w >= 980
	self.wide = wide
	local hx = bar > 0 and self.layer.left + 12 or wide and 30 or 18 -- beside the Roblox buttons, not under them
	self.head.Position, self.head.TextSize = UDim2.fromOffset(hx, 10), wide and 34 or 32
	local px, py, pw, ph
	if wide then
		local y = math.max(64, bar + 8)
		local bh = math.clamp((h - y - 16 - 40) / 6, 40, 58)
		self.tabs.Position, self.tabs.Size = UDim2.fromOffset(26, y), UDim2.fromOffset(212, 6 * (bh + 8))
		for i, s in SECTIONS do
			local b = self.nav[s.id]
			b.Position, b.Size, b.Main.Text, b.Main.TextSize = UDim2.fromOffset(0, (i - 1) * (bh + 8)), UDim2.fromOffset(212, bh), s.En, 17
		end
		px, py, pw = 256, 16, math.clamp(w * 0.42, 440, 540)
	else
		local y = math.max(52, bar + 2)
		local bw = (w - 32 - 25) / 6
		self.tabs.Position, self.tabs.Size = UDim2.fromOffset(16, y), UDim2.fromOffset(w - 32, 40)
		for i, s in SECTIONS do
			local b = self.nav[s.id]
			b.Position, b.Size, b.Main.Text, b.Main.TextSize = UDim2.fromOffset((i - 1) * (bw + 5), 0), UDim2.fromOffset(bw, 40), s.short or s.En, 13
		end
		px, py, pw = 16, y + 50, math.clamp(w * 0.6, 380, 480)
	end
	-- the name of the game gives way to the Roblox buttons on its left and the page on its right
	if wide then self.head.TextSize = math.clamp((px - hx - 10) / 5.95, 18, 34) end
	ph = h - py - 82
	self.at = UDim2.fromOffset(px, py)
	self.page.Position, self.page.Size = self.at, UDim2.fromOffset(pw, ph)
	self.go.Position, self.go.Size = UDim2.fromOffset(px, h - 72), UDim2.fromOffset(pw, 56)
	local free = w - px - pw
	self.plate.Position, self.plate.Size = UDim2.new(1, -20, 1, -44), UDim2.fromOffset(math.min(420, free - 36), 104)
	self.foot.Size = UDim2.fromOffset(free, 190)
	self.inner = pw - 32
	self.centre = (px + pw + w) / 2 / w
	if self.section then self:refresh() end
end

function Menu:use(device)
	self.device = device
	self.help:ClearAllChildren()
	self.help.Visible = device == "pad"
	if device == "pad" then
		local x = 0
		for _, k in { { "back", "BACK" }, { "pick", "SELECT" }, { "next", "" }, { "prev", "PAGES" } } do
			local f, fw = Glyph.item(self.help, k[1], k[2], 22)
			if k[2] == "" then fw = fw - 8 end
			x = x + fw
			f.Position = UDim2.new(1, -x, 0, 0)
			x = x + (k[2] == "PAGES" and 0 or 10)
		end
	end
	if self.section and self.root.Visible then self:refresh() end
end

---------------------------------------------------------------- building blocks
local function head(parent, text, order)
	return Ui.text({ Size = UDim2.new(1, 0, 0, 20), Text = text, FontFace = Ui.Bold, TextSize = 14, TextColor3 = C.gold, TextXAlignment = LEFT, TextWrapped = false, LayoutOrder = order, Parent = parent })
end
local function row(parent, h, order, gap)
	return new("Frame", { Size = UDim2.new(1, 0, 0, h), BackgroundTransparency = 1, LayoutOrder = order, Parent = parent }, { Ui.list(gap or 6, true) })
end
local function para(parent, text, order, color, size)
	return Ui.text({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = Glyph.text(text), RichText = true, TextSize = size or 15, TextColor3 = color or C.text, TextXAlignment = LEFT, LayoutOrder = order, Parent = parent })
end
function Menu:dial(parent, order)
	return Ui.strength(parent, { order = order, get = function() return self.set.strength end, set = function(n) Audio.ui("click") self:change("strength", n) end })
end
function Menu:change(name, value)
	self.set[name] = value
	self.hooks.set(name, value)
end
-- a row of buttons where one is chosen
function Menu:choice(parent, h, order, list, now, pick)
	local r = row(parent, h, order)
	for i, o in list do
		local b = Ui.button({ Size = UDim2.new(1 / #list, -6 * (#list - 1) / #list, 1, 0), text = o[2], sub = o[3], key = o[1], small = true, LayoutOrder = i, Parent = r, onClick = function()
			Audio.ui("click")
			pick(o[1])
		end })
		Ui.mark(b, now == o[1])
		if o.off then Ui.lock(b) end
	end
	return r
end

-- five faction tabs and the four heroes of the open faction
function Menu:picker(p, order)
	local tabs = row(p, 56, order, 5)
	for i, f in Heroes.Factions do
		local b = Ui.button({ Size = UDim2.new(0.2, -4, 1, 0), text = TAB[f.id], key = "fac" .. f.id, small = true, LayoutOrder = i, Parent = tabs, onClick = function()
			Audio.ui("click")
			self.sel.faction = f.id
			self:choose(Heroes.ofFaction(f.id)[1].id)
		end })
		b.Main.TextSize, b.Main.Position, b.Main.Size = 11, UDim2.new(0, 2, 1, -22), UDim2.new(1, -4, 0, 20)
		Ui.emblem(b, f.id, 26, FAC[f.id]:Lerp(C.white, 0.25), { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), ZIndex = b.ZIndex + 1 })
		Ui.mark(b, self.sel.faction == f.id, FAC[f.id])
	end
	local fac
	for _, f in Heroes.Factions do if f.id == self.sel.faction then fac = f end end
	para(p, fac.blurb, order + 1, C.dim, 13)
	local grid = new("Frame", { Size = UDim2.new(1, 0, 0, 122), BackgroundTransparency = 1, LayoutOrder = order + 2, Parent = p }, { new("UIGridLayout", { CellSize = UDim2.new(0.5, -4, 0, 57), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
	for i, h in Heroes.ofFaction(self.sel.faction) do
		local ease = h.level == 1 and "EASY" or h.level == 2 and "MEDIUM" or "HARD"
		local b = Ui.button({ text = h.En, sub = ease, key = "hero" .. h.id, small = true, LayoutOrder = i, Parent = grid, onClick = function()
			Audio.ui("click")
			self:choose(h.id)
		end })
		b.Main.TextSize = math.min(15, self.inner / 2 / (#h.En * 0.68))
		Ui.mark(b, self.sel.hero == h.id, FAC[h.faction])
	end
end

-- how a move is done, read from the move tables themselves so it can never be out of date
local ORDER = { "light", "heavy", "special", "gb", "dodge" }
local function how(h, id)
	local function find(t)
		for _, a in ORDER do
			local ref = t and t[a]
			if ref == id or type(ref) == "table" and ref.stance == id then return a end
		end
		return nil
	end
	local a = find(h.open)
	if a then return "Press {" .. a .. "}" end
	a = find(h.dodge)
	if a then return "{dodge}, then {" .. a .. "}" end
	if h.deflect == id then return "{dodge} into the blow, then {light}" end
	a = find(h.riposte)
	if a then return "After a parry, {" .. a .. "}" end
	if h.sprint == id then return "{sprint}, then {heavy}" end
	for _, s in h.stances or {} do
		a = find(s.open)
		if a then return s.En .. ", then {" .. a .. "}" end
	end
	for _, name in h.moveIds do
		local m = h.moves[name]
		a = find(m.nxt)
		if a then return (m.k == "light" and "{light}" or "{heavy}") .. ", then {" .. a .. "}" end
	end
	for _, name in h.moveIds do
		a = find(h.moves[name].soft)
		if a then return "{heavy}, then {" .. a .. "} before it lands" end
	end
	return nil
end
Menu.how = how
-- everything a hero can do, in the order it is learned: { buttons, name, move }
local TAGS = { { "ub", "UNBLOCKABLE", C.orange }, { "ud", "UNDODGEABLE", C.blue }, { "ha", "HYPER ARMOUR", C.text }, { "bleed", "BLEED", C.red }, { "burn", "FIRE", C.orange }, { "down", "KNOCKDOWN", C.gold }, { "sup", "BLOCKS TOO", C.green } }
local function called(m) return (m.En or m.id:gsub("(%l)(%u)", "%1 %2")):upper() end
local function kit(h)
	local out, M = {}, h.moves
	local function put(keys, ref)
		local m = type(ref) == "string" and M[ref] or type(ref) == "table" and ref.stance and h.stances[ref.stance]
		if m then out[#out + 1] = { keys, called(m), m } end
	end
	local l2, h2 = M[M[h.open.light].nxt.light], M[M[h.open.heavy].nxt.heavy]
	if l2.nxt.light then put("{light}  {light}  {light}", l2.nxt.light) end
	put("{fire}", "Fire")
	put("{light}  {light}  {heavy}", l2.nxt.heavy)
	put("{heavy}  {heavy}", h2.id)
	if h2.nxt and h2.nxt.heavy then put("{heavy}  {heavy}  {heavy}", h2.nxt.heavy) end
	put("{special}", h.open.special)
	put("{bash}", h.bash)
	put("{zone}", h.zone)
	put("Hold {full}", { stance = h.full })
	put("{dodge} to a side, {light}", h.dodge.light)
	put("{dodge} to a side, {heavy}", h.dodge.heavy)
	put("{dodge}, then {special}", h.dodge.special)
	put("{sprint}, then {heavy}", h.sprint)
	if h.deflect == "grab" then out[#out + 1] = { "{dodge} into the blow, {light}", "DEFLECT: SEIZE", {} } else put("{dodge} into the blow, {light}", h.deflect) end
	for _, a in { "light", "heavy" } do
		if h.riposte and h.riposte[a] then put("After a parry, {" .. a .. "}", h.riposte[a]) end
	end
	for _, s in h.stances do
		for _, a in ORDER do
			if type(s.open[a]) == "string" then put(s.En .. ", {" .. a .. "}", s.open[a]) end
		end
	end
	return out
end
Menu.kit = kit

---------------------------------------------------------------- pages
local PAGES = {}
function PAGES.Play(self, p)
	local fresh = not self.prof.trained and self.prof.wins + self.prof.losses == 0
	if fresh then
		local b = Ui.button({ Size = UDim2.new(1, 0, 0, 66), text = "NEW HERE? LEARN TO FIGHT", sub = "Two minutes, one button at a time", key = "learn", LayoutOrder = 1, Parent = p, onClick = function()
			self.sel.mode = "Training"
			self:start()
		end })
		b:SetAttribute("Rest", C.green:Lerp(C.ink, 0.45))
		b.BackgroundColor3 = b:GetAttribute("Rest")
	end
	head(p, "MODE", 2)
	for r, pair in { { "Dominion", "Duel" }, { "Brawl", "Training" } } do
		local list = {}
		for i, id in pair do list[i] = { id, Config.Modes[id].En } end
		self:choice(p, 44, 2 + r, list, self.sel.mode, function(id) self.sel.mode = id self:refresh() end)
	end
	para(p, Config.Modes[self.sel.mode].note .. ".", 5, C.dim, 13)
	if self.sel.mode ~= "Training" then
		head(p, "BATTLEFIELD", 6)
		local list = { { "map", "RANDOM" } }
		for _, id in Maps.of(self.sel.mode) do list[#list + 1] = { "map" .. id, (Maps.ById[id].En:gsub("^THE ", "")) } end
		local now = self.sel.map and Maps.fits(self.sel.map, self.sel.mode) and self.sel.map or ""
		local line = self:choice(p, 40, 7, list, "map" .. now, function(id) self.sel.map = id ~= "map" and id:sub(4) or nil self:refresh() end)
		for _, b in line:GetChildren() do if b:IsA("TextButton") then b.Main.TextSize = math.min(15, (self.inner / #list - 22) / 8.2) end end
		if now ~= "" then para(p, Maps.ById[now].note .. ".", 8, C.dim, 13) end
		head(p, "OPPONENT", 9)
		self:choice(p, 44, 10, { { "bot", "BOTS" }, { "people", "ONLINE PLAYERS" } }, self.sel.online and "people" or "bot", function(id) self.sel.online = id == "people" self:refresh() end)
		if self.sel.online then para(p, "If not enough people are found in " .. Config.QueueFill .. " seconds, bots take the free places.", 11, C.dim, 13) end
		self:dial(p, 12)
	end
	head(p, "YOUR HERO", 13)
	self:picker(p, 14)
	if self.sel.mode == "Dominion" then
		-- what this hero brings to the big battle
		head(p, "THEIR FEATS", 18)
		for n, name in Feats.of(self.sel.hero) do
			local k = Feats.Kinds[name]
			local line = new("Frame", { Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = C.raised, BackgroundTransparency = 0.5, LayoutOrder = 18 + n, Parent = p }, { Ui.corner(3) })
			Ui.emblem(line, name, 24, C.gold, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), ZIndex = 2 })
			Ui.text({ Position = UDim2.fromOffset(46, 3), Size = UDim2.new(1, -54, 0, 18), Text = n .. ".  " .. k.En, FontFace = Ui.Bold, TextSize = 13, TextXAlignment = LEFT, TextWrapped = false, ZIndex = 2, Parent = line })
			Ui.text({ Position = UDim2.fromOffset(46, 20), Size = UDim2.new(1, -54, 0, 16), Text = k.note, TextSize = 12, TextColor3 = C.dim, TextXAlignment = LEFT, TextWrapped = false, ZIndex = 2, Parent = line })
		end
	end
end
function PAGES.Story(self, p)
	head(p, "THE BROKEN OATH", 1)
	para(p, "Five nations swore on one sword. It broke, and only its hilt is left, in your hand. Find the pieces, and who broke it.", 2, C.dim, 14)
	local cleared = self.prof.story
	para(p, ("Won: %d of %d     Your hero: %s"):format(cleared, #Story.Steps, Heroes.ById[self.sel.hero].En), 3, C.text, 14)
	if self.prof.saved == false then para(p, "Saving is not available right now, so progress lasts only for this visit.", 4, C.orange, 13) end
	self:dial(p, 5)
	self.sel.step = math.clamp(self.sel.step or cleared + 1, 1, math.min(cleared + 1, #Story.Steps))
	for c, ch in Story.Chapters do
		local open = cleared + 1 >= ch.first
		local card = new("Frame", { Size = UDim2.new(1, 0, 0, 100), BackgroundColor3 = C.raised, BackgroundTransparency = 0.55, LayoutOrder = 5 + c, Parent = p }, { Ui.corner(3) })
		Ui.text({ Position = UDim2.fromOffset(10, 5), Size = UDim2.new(1, -20, 0, 24), Text = c .. ".  " .. ch.En, FontFace = Ui.Title, TextSize = 18, TextColor3 = open and FAC[ch.faction]:Lerp(C.white, 0.3) or C.dim, TextXAlignment = LEFT, TextWrapped = false, Parent = card })
		for n, s in ch.steps do
			local i = s.index
			local can, done = i <= cleared + 1, i <= cleared
			local foe = s.stand and "SURVIVE" or s.friends and "2 AGAINST 2" or #s.foes > 1 and "1 AGAINST 2" or s.foes[1].hero == "mirror" and "YOUR SHADOW" or Heroes.ById[s.foes[1].hero].En
			local w = 1 / #ch.steps
			local b = Ui.button({ Size = UDim2.new(w, -10, 0, 60), Position = UDim2.new((n - 1) * w, 5, 0, 33), text = can and s.En or "LOCKED", sub = done and "WON" or can and (s.boss and "BOSS: " .. foe or foe) or s.boss and "BOSS" or "MISSION " .. n, key = "step" .. i, small = true, Parent = card, onClick = function()
				if not can then return end
				Audio.ui("click")
				self.sel.step = i
				self:refresh()
			end })
			b.Main.TextSize = 12
			if s.boss and can and not done then b.Sub.TextColor3 = C.red end
			Ui.mark(b, self.sel.step == i, FAC[ch.faction])
			if done then b.Sub.TextColor3 = C.green end
			if not can then Ui.lock(b) end
		end
	end
end
function PAGES.Heroes(self, p)
	head(p, "CHOOSE A HERO", 1)
	self:picker(p, 2)
	local h = Heroes.ById[self.sel.hero]
	head(p, h.En .. "  /  " .. h.person:upper(), 6)
	para(p, h.role, 7)
	local bars = new("Frame", { Size = UDim2.new(1, 0, 0, 66), BackgroundTransparency = 1, LayoutOrder = 8, Parent = p })
	for i, s in { { "HEALTH", h.hp / 150, C.green }, { "STAMINA", h.st / 140, C.blue }, { "SPEED", (h.speed - 0.7) / 0.45, C.gold } } do
		Ui.text({ Position = UDim2.fromOffset(0, (i - 1) * 22), Size = UDim2.fromOffset(80, 20), Text = s[1], FontFace = Ui.Bold, TextSize = 12, TextColor3 = C.dim, TextXAlignment = LEFT, Parent = bars })
		local b = new("Frame", { Position = UDim2.fromOffset(86, (i - 1) * 22 + 5), Size = UDim2.new(1, -90, 0, 10), BackgroundColor3 = C.black, BackgroundTransparency = 0.5, Parent = bars }, { Ui.corner(5) })
		new("Frame", { Size = UDim2.fromScale(math.clamp(s[2], 0.08, 1), 1), BackgroundColor3 = s[3], Parent = b }, { Ui.corner(5) })
	end
	head(p, "SIGNATURE MOVES", 9)
	for i, e in h.list do
		local m = h.moves[e[1]] or h.stances[e[1]]
		local box = new("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C.raised, BackgroundTransparency = 0.45, LayoutOrder = 9 + i, Parent = p }, { Ui.corner(3), Ui.pad(12, 8), Ui.list(3) })
		Ui.text({ Size = UDim2.new(1, 0, 0, 20), Text = (m.En or e[1]):upper(), FontFace = Ui.Title, TextSize = 18, TextColor3 = FAC[h.faction]:Lerp(C.white, 0.2), TextXAlignment = LEFT, LayoutOrder = 1, Parent = box })
		local key = how(h, e[1])
		if key then para(box, key, 2, C.text, 14) end
		para(box, e[2] .. ".", 3, C.dim, 13)
	end
	head(p, "FULL MOVESET", 20)
	for i, e in kit(h) do
		local box = new("Frame", { Size = UDim2.new(1, 0, 0, 46), BackgroundColor3 = C.raised, BackgroundTransparency = i % 2 == 0 and 0.75 or 0.55, LayoutOrder = 20 + i, Parent = p }, { Ui.corner(3) })
		Ui.text({ Position = UDim2.fromOffset(12, 4), Size = UDim2.new(1, -24, 0, 19), Text = e[2], FontFace = Ui.Bold, TextSize = 14, TextXAlignment = LEFT, TextWrapped = false, Parent = box })
		Ui.text({ Position = UDim2.fromOffset(12, 23), Size = UDim2.new(1, -24, 0, 18), Text = Glyph.text(e[1]), RichText = true, TextSize = 13, TextColor3 = C.dim, TextXAlignment = LEFT, TextWrapped = false, Parent = box })
		local x = -10
		for _, t in TAGS do
			if e[3][t[1]] and x > -190 then
				local w = #t[2] * 7.4 + 12
				Ui.text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, x, 0, 6), Size = UDim2.fromOffset(w, 16), Text = t[2], FontFace = Ui.Bold, TextSize = 10, TextColor3 = t[3], BackgroundTransparency = 0.5, BackgroundColor3 = C.black, TextWrapped = false, Parent = box })
				x = x - w - 5
			end
		end
	end
end
function PAGES.Style(self, p)
	head(p, "CHOOSE A HERO", 1)
	self:picker(p, 2)
	head(p, "OUTFIT", 6)
	local list = {}
	for i = 1, 3 do list[i] = { "skin" .. i, Builder.skinName(self.sel.hero, i):upper() } end
	self:choice(p, 60, 7, list, "skin" .. self.sel.skin, function(id)
		self.sel.skin = tonumber(id:sub(5))
		self.hooks.hero(self.sel.hero, self.sel.skin)
		self:refresh()
	end)
	para(p, "Every outfit is open. It changes the colours of armour, cloth and metal.", 8, C.dim, 13)
end
function PAGES.Learn(self, p)
	Ui.button({ Size = UDim2.new(1, 0, 0, 56), text = "START TRAINING", sub = #Drills .. " short lessons with a partner", key = "learn", LayoutOrder = 1, Parent = p, onClick = function()
		self.sel.mode = "Training"
		self:start()
	end })
	head(p, "THE THREE RULES", 2)
	for i, r in {
		{ C.red, "RED: BLOCK", "One blade of the sign over the enemy turns red. Point your guard, the small gold blade, to that side with {guard}." },
		{ C.white, "WHITE: PARRY", "The red blade flashes white just before it lands. Press {heavy} at that moment. Parry a LIGHT attack and your next {heavy} is free." },
		{ C.orange, "ORANGE: DODGE", "It cannot be blocked. Push {move} to a side and press {dodge}." },
	} do
		local box = new("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C.raised, BackgroundTransparency = 0.45, LayoutOrder = 2 + i, Parent = p }, { Ui.corner(3), Ui.pad(12, 8), Ui.list(2), Ui.stroke(r[1], 1.5, 0.35) })
		Ui.text({ Size = UDim2.new(1, 0, 0, 20), Text = r[2], FontFace = Ui.Bold, TextSize = 15, TextColor3 = r[1], TextXAlignment = LEFT, LayoutOrder = 1, Parent = box })
		para(box, r[3], 2, C.text, 14)
	end
	head(p, "HOW TO WIN", 6)
	para(p, "Attack from a side the enemy is NOT guarding. The shining blade of the sign is the side they guard.\n\nEnemy blocks everything? Break the guard with {gb}, then press {heavy}, or {gb} again to throw.\n\nSomebody breaks yours? Press {gb} the moment it lands.\n\nGreen bar empty? You are slow now. Back away and breathe.", 7, C.text, 14)
	head(p, "DOMINION 4v4", 8)
	para(p, "Three zones: A, B and C. Stand in a ring until its colour is full.\n\nA and C earn points while they are yours. In B two armies meet: every soldier you cut down is worth " .. Config.Dominion.Soldier .. " points.\n\nAt " .. Config.Dominion.Goal .. " points the other side BREAKS and nobody of them comes back. They rally by taking a zone.\n\nPress {gb} next to a fallen friend to help them up.\n\nRenown opens four feats. Call them with {feat1} {feat2} {feat3} {feat4}.", 9, C.text, 14)
	head(p, "ALL BUTTONS", 10)
	Pause.list(p, { LayoutOrder = 11 }, self.inner, 42, 2)
end
function PAGES.Settings(self, p)
	local s = self.set
	head(p, "GRAPHICS", 1)
	local list = {}
	for i, id in { "Low", "High", "Ultra" } do
		local q = Config.Quality[id]
		list[i] = { id, q.En, q.note, off = id == "Ultra" and self.touch }
	end
	self:choice(p, 70, 2, list, self.quality, function(id)
		if id == "Ultra" and self.touch then return end
		self.quality = id
		self.hooks.quality(id)
		self:refresh()
	end)
	local function cycle(label, key, order, ids, names)
		Ui.stepper(p, { label = label, order = order, key = "set" .. key, value = function() return names[table.find(ids, s[key])] end, nudge = function(d)
			Audio.ui("click")
			self:change(key, ids[(table.find(ids, s[key]) - 1 + d) % #ids + 1])
		end })
	end
	local function level(label, key, order, lo, hi, by)
		Ui.stepper(p, { label = label, order = order, key = "set" .. key, value = function() return math.round(s[key] * 100) .. "%" end, share = function() return (s[key] - lo) / (hi - lo) end, nudge = function(d)
			self:change(key, math.clamp(math.round((s[key] + d * by) * 100) / 100, lo, hi))
			Audio.ui("click")
		end })
	end
	-- only matters on devices that show the heroes wrong
	cycle("3D MODELS", "models", 3, { "Auto", "Jointed", "Simple" }, { "AUTO", "JOINTED", "SIMPLE" })
	head(p, "CONTROLLER SETTINGS", 4)
	Pause.pad(p, { get = function() return s end, change = function(k, v) self:change(k, v) end, redraw = function() self:refresh() end, order = 5, z = 1, all = true, wide = self.inner })
	head(p, "FIGHT", 20)
	self:dial(p, 21)
	cycle("HINTS IN THE FIGHT", "hints", 22, { true, false }, { "ON", "OFF" })
	if not self.touch then level("MOUSE GUARD SPEED", "sens", 23, 0.4, 2.4, 0.2) end
	head(p, "SOUND", 24)
	level("MUSIC", "Music", 25, 0, 1, 0.1)
	level("EFFECTS", "Sfx", 26, 0, 1, 0.1)
	level("VOICES", "Voice", 27, 0, 1, 0.1)
end

---------------------------------------------------------------- moving through the pages
function Menu:open(id)
	local moved = self.section ~= nil and self.section ~= id
	self.section = id
	self:refresh(true)
	if moved then
		self.page.Position = self.at + UDim2.fromOffset(34, 0)
		Ui.tween(self.page, 0.24, { Position = self.at }, Enum.EasingStyle.Quart)
		Audio.ui("page")
	end
end
function Menu:refresh(top)
	local at = self.page.CanvasPosition
	self.page:ClearAllChildren()
	Ui.corner(4).Parent = self.page
	Ui.stroke(C.line, 1, 0.3).Parent = self.page
	Ui.pad(16, 14).Parent = self.page
	Ui.list(8).Parent = self.page
	PAGES[self.section](self, self.page)
	self.page.CanvasPosition = top and Vector2.zero or at
	for id, b in self.nav do Ui.mark(b, id == self.section) end
	local h = Heroes.ById[self.sel.hero]
	self.plateName.Text, self.plateName.TextColor3 = h.En, FAC[h.faction]:Lerp(C.white, 0.35)
	self.plateName.TextSize = math.min(34, self.plate.Size.X.Offset / (#h.En * 0.76))
	self.plateWho.Text = h.person:upper()
	self.plateLine.Text = '"' .. Audio.Lines[h.id].intro .. '"'
	self.go.Visible = self.section ~= "Settings" and self.section ~= "Learn"
	if self.section == "Story" and top then
		-- keep the chosen chapter in sight on short screens
		local s = Story.Steps[self.sel.step or 1]
		task.defer(function() self.page.CanvasPosition = Vector2.new(0, s.chapter >= 3 and 228 + (s.chapter - 1) * 108 or 0) end)
	end
	if not self.busy then self:waiting(nil) end
	local r = self.prof
	self.record.Text = r.wins + r.losses > 0 and ("WON %d     LOST %d"):format(r.wins, r.losses) or ""
	if self.root.Visible then Focus.restore() end
end
function Menu:choose(id)
	if self.sel.hero ~= id then
		self.sel.hero, self.sel.skin, self.sel.faction = id, 1, Heroes.ById[id].faction
		self.hooks.hero(id, 1)
	end
	self:refresh()
end

-- pad and arrow keys. what: move, pick, back, prev, next, scroll
function Menu:ui(what, v)
	if what == "move" then
		if Focus.move(v) then Audio.ui("hover") end
	elseif what == "pick" then
		if self.sceneNext and Focus.key ~= "skip" then self.sceneNext() else Focus.press() end
	elseif what == "scroll" then
		self.page.CanvasPosition = Vector2.new(0, math.max(0, self.page.CanvasPosition.Y + v))
	elseif what == "back" then
		if self.sceneSkip then self.sceneSkip()
		elseif self.cardBack then self.cardBack()
		elseif self.busy then self:start()
		elseif self.section ~= "Play" then self:open("Play") Focus.restore("go") end
	elseif (what == "prev" or what == "next") and not self.sceneNext and not self.cardBack then
		local at = 1
		for i, s in SECTIONS do if s.id == self.section then at = i end end
		self:open(SECTIONS[(at - 1 + (what == "next" and 1 or -1)) % #SECTIONS + 1].id)
		Focus.restore(self.go.Visible and "go" or "tab" .. self.section)
	end
end

function Menu:start()
	if self.busy then
		self:waiting(nil)
		self.hooks.cancel()
		return
	end
	Audio.ui("go")
	local s = self.sel
	if self.section == "Story" then return self:tell(s.step) end
	local online = s.online and s.mode ~= "Training"
	self:waiting(online and "SEARCHING...  PRESS TO CANCEL" or "ENTERING THE ARENA...")
	self.hooks.play({ mode = s.mode, hero = s.hero, skin = s.skin, level = self.set.strength, online = online, map = s.map and Maps.fits(s.map, s.mode) and s.map or nil })
end
function Menu:waiting(text)
	self.busy = text ~= nil
	local main = self.go.Main
	main.Text = text or self.section == "Story" and "BEGIN" or self.section == "Play" and self.sel.mode == "Training" and "START TRAINING" or "FIGHT"
	main.TextSize = text and 17 or 24
end

---------------------------------------------------------------- saved profile
function Menu:choices()
	local set = table.clone(self.set)
	set.quality = self.quality
	return { hero = self.sel.hero, skin = self.sel.skin, set = set }
end
function Menu:profile(p, first)
	local moved = p.story ~= self.prof.story
	self.prof = p
	if first then
		self.sel.hero, self.sel.skin, self.sel.faction = p.hero, p.skin, Heroes.ById[p.hero].faction
		for k in self.set do
			if p.set[k] ~= nil then self.set[k] = p.set[k] end
		end
	end
	if moved then self.sel.step = nil end
	self:refresh()
end

---------------------------------------------------------------- story scenes
function Menu:chrome(on)
	for _, i in { self.shade, self.head, self.tabs, self.page, self.go, self.foot, self.plate, self.record } do i.Visible = on end
	self.help.Visible = on and self.device == "pad"
	if on then self:refresh() end
end
-- lines: { {who, text}, ... } spoken in the hall by the heroes themselves; then done()
function Menu:scene(lines, foe, done)
	self:chrome(false)
	local n, finished = 0, false
	local box = new("TextButton", { Text = "", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 20, Parent = self.root })
	box.Selectable = false
	local low = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -20), Size = UDim2.new(1, self.wide and -160 or -32, 0, 150), BackgroundColor3 = C.ink, BackgroundTransparency = 0.12, ZIndex = 21, Parent = box }, { Ui.corner(5), Ui.stroke(C.line, 1, 0.2) })
	local who = Ui.text({ Position = UDim2.fromOffset(22, 10), Size = UDim2.new(1, -44, 0, 26), Text = "", FontFace = Ui.Bold, TextSize = 17, TextColor3 = C.gold, TextXAlignment = LEFT, ZIndex = 22, Parent = low })
	local say = Ui.text({ Position = UDim2.fromOffset(22, 38), Size = UDim2.new(1, -44, 0, 78), Text = "", TextSize = 19, TextXAlignment = LEFT, TextYAlignment = TOP, ZIndex = 22, Parent = low })
	if self.device == "touch" then
		Ui.text({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -20, 1, -8), Size = UDim2.fromOffset(200, 20), Text = "TAP TO CONTINUE", FontFace = Ui.Bold, TextSize = 12, TextColor3 = C.dim, TextXAlignment = RIGHT, ZIndex = 22, Parent = low })
	else
		local f, fw = Glyph.item(low, "pick", "CONTINUE", 22, { ZIndex = 22 })
		f.Position = UDim2.new(1, -fw - 10, 1, -30)
	end
	local function finish()
		if finished then return end
		finished = true
		Focus.pop(box)
		box:Destroy()
		self.sceneNext, self.sceneSkip = nil, nil
		self:chrome(true)
		done()
	end
	local function nextLine()
		n = n + 1
		local l = lines[n]
		if not l then return finish() end
		local id = l[1]
		local h = Heroes.ById[id]
		who.Text = id == "narrator" and "" or id == "you" and "YOU" or id == "shadow" and "YOUR SHADOW" or h.En
		who.TextColor3 = h and FAC[h.faction]:Lerp(C.white, 0.3) or id == "shadow" and C.red or C.gold
		say.Text = l[2]
		say.TextTransparency = 1
		Ui.tween(say, 0.35, { TextTransparency = 0 })
		if id == "you" then self.hooks.show(self.sel.hero, self.sel.skin)
		elseif id == "shadow" then self.hooks.show(self.sel.hero, self.sel.skin % 3 + 1)
		elseif h then self.hooks.show(id, foe and foe.hero == id and foe.skin or 1) end
		Audio.ui("click")
	end
	Ui.button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 20), Size = UDim2.fromOffset(110, 42), text = "SKIP", key = "skip", small = true, ZIndex = 23, Parent = box, onClick = finish })
	box.Activated:Connect(nextLine)
	self.sceneNext, self.sceneSkip = nextLine, finish
	Focus.push(box, "none")
	Focus.set(nil)
	Focus.key = nil
	nextLine()
end
function Menu:tell(step)
	local s = Story.Steps[step]
	if not s or step > self.prof.story + 1 then return end
	self:scene(s.before, s.foes[1], function()
		self:waiting("ENTERING THE ARENA...")
		self.hooks.play({ mode = "Story", story = step, hero = self.sel.hero, skin = self.sel.skin, level = self.set.strength, online = false })
	end)
end

---------------------------------------------------------------- after a match
function Menu:outcome(r, request)
	local story = r.mode == "Story" and request and request.story
	if story and r.won then
		self.section = "Story"
		return self:scene(Story.Steps[story].after, Story.Steps[story].foes[1], function()
			self.hooks.show(self.sel.hero, self.sel.skin)
			self:card(r, request)
		end)
	end
	self:card(r, request)
end
-- both teams side by side: kills, helped kills, deaths, zones, soldiers
function Menu:tally(box, r)
	for side = 1, 2 do
		local team = side == 1 and r.team or 3 - r.team
		local color = side == 1 and Color3.fromRGB(120, 178, 245) or Color3.fromRGB(255, 96, 78)
		local f = new("Frame", { Position = UDim2.new(side == 1 and 0 or 0.5, side == 1 and 20 or 8, 0, 90), Size = UDim2.new(0.5, -28, 0, 112), BackgroundColor3 = C.raised, BackgroundTransparency = 0.5, ZIndex = 22, Parent = box }, { Ui.corner(3) })
		local function cell(y, k, text, tone)
			Ui.text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6 - (5 - k) * 31, 0, y), Size = UDim2.fromOffset(31, 18), Text = text, FontFace = Ui.Bold, TextSize = 11, TextColor3 = tone, TextWrapped = false, ZIndex = 23, Parent = f })
		end
		Ui.text({ Position = UDim2.fromOffset(8, 4), Size = UDim2.new(1, -170, 0, 18), Text = side == 1 and "YOUR TEAM" or "THE ENEMY", FontFace = Ui.Bold, TextSize = 11, TextColor3 = color, TextXAlignment = LEFT, TextWrapped = false, ZIndex = 23, Parent = f })
		for k, t in { "KILL", "HELP", "FELL", "ZONE", "MEN" } do cell(4, k, t, C.dim) end
		local n = 0
		for i, who in r.roster do
			if who.team ~= team then continue end
			local y, t = 24 + n * 21, r.tally[i]
			n = n + 1
			local me = i == r.you
			Ui.text({ Position = UDim2.fromOffset(8, y), Size = UDim2.new(1, -172, 0, 18), Text = (who.bot or me) and Heroes.ById[who.hero].En or who.name, FontFace = Ui.Bold, TextSize = 12, TextColor3 = me and C.gold or C.text, TextXAlignment = LEFT, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 23, Parent = f })
			for k = 1, 5 do cell(y, k, tostring(t[k]), me and C.gold or C.text) end
		end
	end
end
function Menu:card(r, request)
	local story = r.mode == "Story" and request and request.story
	local train = r.mode == "Training"
	local ended = story == #Story.Steps and r.won
	local dial = not train and not ended and not (request and request.online)
	local cover = new("TextButton", { Text = "", Position = UDim2.fromOffset(-20, -20), Size = UDim2.new(1, 40, 1, 40), BackgroundColor3 = C.black, BackgroundTransparency = 0.4, ZIndex = 20, Parent = self.root })
	cover.Selectable = false
	local list = r.tally and 116 or 0 -- room for what everybody did
	local box = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(math.min(r.tally and 700 or 540, self.layer.w - 40), (dial and 264 + Ui.StrengthHeight or 252) + (list > 0 and list - 38 or 0)), BackgroundColor3 = C.panel, BackgroundTransparency = 0.03, ZIndex = 21, Parent = cover }, { Ui.corner(6), Ui.stroke(r.won and C.gold or C.line, 2, 0) })
	local title = train and "YOU ARE READY" or r.draw and "DRAW" or r.won and "VICTORY" or "DEFEAT"
	local sub = train and "Now try a real duel against a weak bot." or ended and "The story is over. The oath is whole again."
		or story and (r.won and (Story.Steps[story].boss and "Chapter complete: " .. Story.Chapters[Story.Steps[story].chapter].En or Story.Steps[story].En) or "Every try makes this enemy a little weaker. Go again.")
		or ("%d : %d"):format(r.score[1], r.score[2])
	if r.tally then self:tally(box, r) end
	Ui.text({ Position = UDim2.fromOffset(20, r.tally and 8 or 20), Size = UDim2.new(1, -40, 0, 56), Text = title, FontFace = Ui.Title, TextSize = 50, TextColor3 = r.won and C.gold or C.text, ZIndex = 22, Parent = box })
	Ui.text({ Position = UDim2.fromOffset(20, r.tally and 60 or 80), Size = UDim2.new(1, -40, 0, r.tally and 24 or 46), Text = sub, TextSize = 17, TextColor3 = C.dim, ZIndex = 22, Parent = box })
	if dial then
		Ui.strength(box, { pos = UDim2.fromOffset(20, 134 + (list > 0 and list - 38 or 0)), size = UDim2.new(1, -40, 0, Ui.StrengthHeight), z = 22, get = function() return self.set.strength end, set = function(n) Audio.ui("click") self:change("strength", n) end })
	end
	local nextStep = story and r.won and story < #Story.Steps and story + 1
	local acts = {}
	if nextStep then acts[#acts + 1] = { "NEXT MISSION", function() self.section, self.sel.step = "Story", nextStep self:refresh() self:tell(nextStep) end }
	elseif train then acts[#acts + 1] = { "FIRST DUEL", function() self.sel.mode, self.sel.online = "Duel", false self:open("Play") self:start() end }
	elseif request and not ended then
		acts[#acts + 1] = { "AGAIN", function()
			self:waiting(request.online and "SEARCHING...  PRESS TO CANCEL" or "ENTERING THE ARENA...")
			local again = table.clone(request)
			again.level = self.set.strength
			self.hooks.play(again)
		end }
	end
	acts[#acts + 1] = { "MENU", function() end }
	local function close(fn)
		Audio.ui("click")
		self.cardBack = nil
		Focus.pop(cover)
		cover:Destroy()
		self.cover = nil
		self:refresh()
		fn()
	end
	for i, a in acts do
		Ui.button({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(#acts == 1 and 0.5 or i == 1 and 0.73 or 0.27, 0, 1, -24), Size = UDim2.new(0.44, 0, 0, 60), text = a[1], key = i == 1 and "first" or a[1], primary = i == 1, ZIndex = 22, Parent = box, onClick = function() close(a[2]) end })
	end
	self.cardBack = function() close(function() end) end
	self.cover, self.acts = cover, acts
	Focus.push(cover, "first")
end

function Menu:show(on)
	if not on and self.cover then
		Focus.pop(self.cover)
		self.cover:Destroy()
		self.cover, self.cardBack = nil, nil
	end
	if self.root.Visible ~= on or not self.shown then
		self.shown = true
		self.root.Visible = on
		if on then Focus.push(self.root, "go") else Focus.pop(self.root) end
	end
	if on then
		self:waiting(nil)
		self:refresh()
	end
end

return Menu
