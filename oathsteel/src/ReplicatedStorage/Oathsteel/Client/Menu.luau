-- OATHSTEEL main menu: a live 3D hall with the chosen hero, and five sections on top of it.
local Config = require(script.Parent.Parent.Shared.Config)
local Heroes = require(script.Parent.Parent.Shared.Heroes)
local Ui = require(script.Parent.UiKit)
local Audio = require(script.Parent.AudioKit)
local Builder = require(script.Parent.HeroBuilder)
local new, C = Ui.new, Ui.C
local Menu = {}
Menu.__index = Menu

local SECTIONS = {
	{ id = "Play", En = "PLAY", Ar = "اللعب" },
	{ id = "Story", En = "STORY MODE", Ar = "وضع القصة" },
	{ id = "Heroes", En = "HEROES", Ar = "الأبطال" },
	{ id = "Custom", En = "CUSTOMIZATION", Ar = "التخصيص" },
	{ id = "Settings", En = "SETTINGS", Ar = "الإعدادات" },
}
local LEVELS = { { "Recruit", "مبتدئ" }, { "Veteran", "محارب" }, { "Oathbound", "محلَّف" } }
local FAC = {}
for _, f in Heroes.Factions do FAC[f.id] = Color3.fromRGB(table.unpack(f.color)) end

-- hooks: play(request), hero(id, skin), quality(name), volume(bus, v), sens(v), cancel()
function Menu.new(hooks, touch)
	local layer = Ui.layer("OathMenu", 5)
	local self = setmetatable({ hooks = hooks, touch = touch, layer = layer, root = layer.root, sel = { hero = "Wukong", skin = 1, mode = "Duel", level = 1, online = false, faction = "Jade" }, vols = { Music = 0.6, Sfx = 1, Voice = 1 }, quality = touch and "Low" or "High", sens = 1, nav = {} }, Menu)
	local root = layer.root
	new("Frame", { Name = "Shade", Size = UDim2.new(0.68, 0, 1, 0), BackgroundColor3 = C.black, BackgroundTransparency = 0.25, Parent = root }, { new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(0.65, 0.4), NumberSequenceKeypoint.new(1, 1) }) }) })
	Ui.text({ Position = UDim2.fromOffset(34, touch and 14 or 24), Size = UDim2.fromOffset(300, 48), Text = "OATHSTEEL", FontFace = Ui.Title, TextSize = 46, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, Parent = root })
	Ui.text({ Position = UDim2.fromOffset(34, touch and 58 or 70), Size = UDim2.fromOffset(226, 28), Text = Config.GameNameAr, FontFace = Ui.Bold, TextSize = 22, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, Parent = root })
	local nav = new("Frame", { Position = UDim2.fromOffset(34, touch and 104 or 124), Size = UDim2.fromOffset(222, 420), BackgroundTransparency = 1, Parent = root }, { Ui.list(10) })
	for i, s in SECTIONS do
		self.nav[s.id] = Ui.button({ Size = UDim2.new(1, 0, 0, touch and 68 or 66), En = s.En, Ar = s.Ar, LayoutOrder = i, Parent = nav, onClick = function() Audio.ui("click") self:open(s.id) end })
	end
	self.page = new("ScrollingFrame", { Position = UDim2.fromOffset(278, touch and 18 or 28), Size = UDim2.new(0, 500, 1, touch and -104 or -124), BackgroundColor3 = C.panel, BackgroundTransparency = 0.18, ScrollBarThickness = 5, ScrollBarImageColor3 = C.gold, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y, Parent = root }, { Ui.corner(4), Ui.stroke(C.line, 1, 0.3) })
	self.go = Ui.button({ Position = UDim2.new(0, 278, 1, touch and -74 or -84), Size = UDim2.fromOffset(500, 60), En = "FIGHT", Ar = "ابدأ القتال", primary = true, Parent = root, onClick = function() self:start() end })
	-- hero plate beside the live model
	local plate = new("Frame", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -30, 1, -24), Size = UDim2.fromOffset(330, 104), BackgroundTransparency = 1, Parent = root })
	self.plateEn = Ui.text({ Size = UDim2.new(1, 0, 0, 38), Text = "", FontFace = Ui.Title, TextSize = 34, TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0.6, TextWrapped = false, Parent = plate })
	self.plateAr = Ui.text({ Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, 38), Text = "", FontFace = Ui.Bold, TextSize = 19, TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0.6, TextWrapped = false, Parent = plate })
	self.plateLine = Ui.text({ Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 64), Text = "", TextSize = 15, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Right, TextYAlignment = Enum.TextYAlignment.Top, TextStrokeTransparency = 0.7, Parent = plate })
	self:open("Play")
	return self
end

local function head(parent, ar, en, order)
	return Ui.text({ Size = UDim2.new(1, 0, 0, 24), Text = ar .. '  <font size="13" color="#b0a496">' .. en .. "</font>", RichText = true, FontFace = Ui.Bold, TextSize = 18, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Right, LayoutOrder = order, Parent = parent })
end
local function row(parent, h, order, gap)
	return new("Frame", { Size = UDim2.new(1, 0, 0, h), BackgroundTransparency = 1, LayoutOrder = order, Parent = parent }, { Ui.list(gap or 8, true) })
end
local function para(parent, text, order, color, size)
	return Ui.text({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Text = text, TextSize = size or 16, TextColor3 = color or C.text, TextXAlignment = Enum.TextXAlignment.Right, LayoutOrder = order, Parent = parent })
end

-- five faction tabs and the four heroes of the open faction
function Menu:picker(p, order)
	local tabs = row(p, 58, order, 6)
	for i, f in Heroes.Factions do
		local b = Ui.button({ Size = UDim2.new(0.2, -5, 1, 0), Ar = f.Ar, small = true, LayoutOrder = i, Parent = tabs, onClick = function()
			Audio.ui("click")
			self.sel.faction = f.id
			self:choose(Heroes.ofFaction(f.id)[1].id)
		end })
		b.Ar.TextSize = 14
		Ui.mark(b, self.sel.faction == f.id, FAC[f.id])
	end
	local fac
	for _, f in Heroes.Factions do if f.id == self.sel.faction then fac = f end end
	para(p, fac.blurbAr, order + 1, C.dim, 14)
	local grid = new("Frame", { Size = UDim2.new(1, 0, 0, 148), BackgroundTransparency = 1, LayoutOrder = order + 2, Parent = p }, { new("UIGridLayout", { CellSize = UDim2.new(0.5, -4, 0, 70), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
	for i, h in Heroes.ofFaction(self.sel.faction) do
		local b = Ui.button({ En = h.En .. (h.featured and "  ★" or ""), Ar = h.Ar, small = true, LayoutOrder = i, Parent = grid, onClick = function()
			Audio.ui("click")
			self:choose(h.id)
		end })
		b.Ar.TextSize = 17
		Ui.mark(b, self.sel.hero == h.id, FAC[h.faction])
	end
end

local PAGES = {}
function PAGES.Play(self, p)
	head(p, "نوع القتال", "MODE", 1)
	local modes = row(p, 66, 2)
	for i, id in { "Duel", "Brawl", "Conquest" } do
		local m = Config.Modes[id]
		local b = Ui.button({ Size = UDim2.new(1 / 3, -6, 1, 0), Ar = m.Ready and m.Ar or m.Ar .. " - قريباً", En = m.En, small = true, LayoutOrder = i, Parent = modes, onClick = function()
			if not m.Ready then return end
			Audio.ui("click")
			self.sel.mode = id
			self:refresh()
		end })
		b.Ar.TextSize = 15
		Ui.mark(b, self.sel.mode == id)
		if not m.Ready then b.BackgroundTransparency, b.Ar.TextTransparency, b.En.TextTransparency = 0.6, 0.5, 0.5 end
	end
	head(p, "الخصم", "OPPONENT", 3)
	local foes = row(p, 50, 4)
	for i, o in { { false, "بوت ذكي" }, { true, "لاعبون أونلاين" } } do
		local b = Ui.button({ Size = UDim2.new(0.5, -4, 1, 0), Ar = o[2], LayoutOrder = i, small = true, Parent = foes, onClick = function() Audio.ui("click") self.sel.online = o[1] self:refresh() end })
		Ui.mark(b, self.sel.online == o[1])
	end
	if self.sel.online then
		para(p, "إذا ما لقينا لاعبين خلال " .. Config.QueueFill .. " ثانية يكمّل البوت مكانهم.", 5, C.dim, 14)
	end
	head(p, "مستوى البوت", "BOT LEVEL", 6)
	local lv = row(p, 54, 7)
	for i, l in LEVELS do
		local b = Ui.button({ Size = UDim2.new(1 / 3, -6, 1, 0), Ar = l[2], En = l[1], small = true, LayoutOrder = i, Parent = lv, onClick = function() Audio.ui("click") self.sel.level = i self:refresh() end })
		Ui.mark(b, self.sel.level == i)
	end
	head(p, "الفصيل والبطل", "FACTION & HERO", 8)
	self:picker(p, 9)
end
function PAGES.Story(self, p)
	head(p, "وضع القصة - قريباً", "STORY MODE", 1)
	para(p, "احترقت المملكة التي كانت تحفظ القَسَم، وانقسم نصله إلى خمس قطع. كل فصيل يحمل قطعة، وكل بطل يعتقد أن القَسَم له وحده.", 2)
	para(p, "هذا الوضع لسّه ما انبنى. الجاهز الآن: المبارزة 1 ضد 1 والاشتباك 2 ضد 2، مع البوتات أو أونلاين.", 3, C.dim)
	Ui.button({ Size = UDim2.new(1, 0, 0, 56), Ar = "روح للعب", En = "GO TO PLAY", LayoutOrder = 4, Parent = p, onClick = function() Audio.ui("click") self:open("Play") end })
end
function PAGES.Heroes(self, p)
	head(p, "اختر البطل", "CHOOSE A HERO", 1)
	self:picker(p, 2)
	local h = Heroes.ById[self.sel.hero]
	head(p, h.Ar, h.En, 6)
	para(p, h.roleAr, 7)
	para(p, ("الصحة %d   •   اللياقة %d   •   الصعوبة %s"):format(h.hp, h.st, string.rep("◆", h.level) .. string.rep("◇", 3 - h.level)), 8, C.dim)
	head(p, "أبرز الحركات", "SIGNATURE MOVES", 9)
	for i, e in h.list do
		local m = h.moves[e[1]] or h.stances[e[1]]
		local box = new("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = C.raised, BackgroundTransparency = 0.35, LayoutOrder = 9 + i, Parent = p }, { Ui.corner(3), Ui.pad(12, 8), Ui.list(2) })
		Ui.text({ Size = UDim2.new(1, 0, 0, 20), Text = m.En or e[1], FontFace = Ui.Title, TextSize = 19, TextColor3 = FAC[h.faction], TextXAlignment = Enum.TextXAlignment.Right, LayoutOrder = 1, Parent = box })
		para(box, e[2], 2, C.text, 15)
	end
end
function PAGES.Custom(self, p)
	head(p, "اختر البطل", "CHOOSE A HERO", 1)
	self:picker(p, 2)
	head(p, "الهيئة", "OUTFIT", 6)
	local r = row(p, 74, 7)
	for i = 1, 3 do
		local n = Builder.skinName(self.sel.hero, i)
		local b = Ui.button({ Size = UDim2.new(1 / 3, -6, 1, 0), En = n[1], Ar = n[2], small = true, LayoutOrder = i, Parent = r, onClick = function()
			Audio.ui("click")
			self.sel.skin = i
			self.hooks.hero(self.sel.hero, i)
			self:refresh()
		end })
		Ui.mark(b, self.sel.skin == i, FAC[self.sel.faction])
	end
	para(p, "كل الهيئات مفتوحة. الهيئة تغيّر ألوان الدرع والقماش والمعدن.", 8, C.dim, 14)
end
function PAGES.Settings(self, p)
	head(p, "جودة الرسوم", "GRAPHICS", 1)
	local r = row(p, 58, 2)
	for i, id in { "Low", "High", "Ultra" } do
		local q = Config.Quality[id]
		local locked = id == "Ultra" and self.touch
		local b = Ui.button({ Size = UDim2.new(1 / 3, -6, 1, 0), En = q.En, Ar = q.Ar, small = true, LayoutOrder = i, Parent = r, onClick = function()
			if locked then return end
			Audio.ui("click")
			self.quality = id
			self.hooks.quality(id)
			self:refresh()
		end })
		b.Ar.TextSize = 14
		Ui.mark(b, self.quality == id)
		if locked then b.BackgroundTransparency, b.Ar.TextTransparency, b.En.TextTransparency = 0.6, 0.5, 0.5 end
	end
	head(p, "الصوت", "SOUND", 3)
	local function step(order, label, get, set, lo, hi, by)
		local line = new("Frame", { Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, LayoutOrder = order, Parent = p })
		Ui.text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.42, 0, 1, 0), Text = label, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Right, Parent = line })
		local bar = new("Frame", { Position = UDim2.new(0, 56, 0.5, -5), Size = UDim2.new(0.58, -120, 0, 10), BackgroundColor3 = C.black, BackgroundTransparency = 0.4, Parent = line }, { Ui.corner(5) })
		local fill = new("Frame", { Size = UDim2.fromScale((get() - lo) / (hi - lo), 1), BackgroundColor3 = C.gold, Parent = bar }, { Ui.corner(5) })
		local function nudge(s)
			set(math.clamp(math.round((get() + s * by) * 100) / 100, lo, hi))
			fill.Size = UDim2.fromScale((get() - lo) / (hi - lo), 1)
			Audio.ui("click")
		end
		Ui.button({ Size = UDim2.fromOffset(46, 40), Position = UDim2.fromOffset(0, 2), Ar = "−", Parent = line, onClick = function() nudge(-1) end })
		Ui.button({ Size = UDim2.fromOffset(46, 40), Position = UDim2.new(0.58, -54, 0, 2), Ar = "+", Parent = line, onClick = function() nudge(1) end })
	end
	for i, v in { { "Music", "الموسيقى" }, { "Sfx", "المؤثرات" }, { "Voice", "أصوات الأبطال" } } do
		step(3 + i, v[2], function() return self.vols[v[1]] end, function(n) self.vols[v[1]] = n self.hooks.volume(v[1], n) end, 0, 1, 0.1)
	end
	if not self.touch then step(8, "حساسية الحراسة", function() return self.sens end, function(n) self.sens = n self.hooks.sens(n) end, 0.4, 2.4, 0.2) end
	head(p, "التحكم", "CONTROLS", 9)
	if self.touch then
		para(p, "العصا اليسار: الحركة، وادفعها للأمام بقوة للجري.\nالعجلة اليمين: اسحب فوق أو يسار أو يمين لاتجاه الحراسة والضربة.\nالأزرار: خفيفة، ثقيلة، مسك، تفادي، خدعة، مهارة، غضب، قفل.\nصد مثالي: وجّه الحراسة صح واضغط ثقيلة لحظة ما يبيضّ الاتجاه.", 10, C.text, 15)
	else
		para(p, "WASD حركة  •  Shift جري  •  حرّك الماوس لاتجاه الحراسة\nزر أيسر: خفيفة  •  زر أيمن: ثقيلة وصد مثالي  •  E مسك\nSpace تفادي  •  Q خدعة  •  F مهارة  •  R غضب  •  Tab قفل الهدف  •  M مرتين: انسحاب", 10, C.text, 15)
	end
end

function Menu:open(id)
	self.section = id
	self:refresh(true)
end
function Menu:refresh(top)
	local at = self.page.CanvasPosition
	self.page:ClearAllChildren()
	Ui.corner(4).Parent = self.page
	Ui.stroke(C.line, 1, 0.3).Parent = self.page
	Ui.pad(16, 14).Parent = self.page
	Ui.list(10).Parent = self.page
	PAGES[self.section](self, self.page)
	self.page.CanvasPosition = top and Vector2.zero or at
	for id, b in self.nav do Ui.mark(b, id == self.section) end
	local h = Heroes.ById[self.sel.hero]
	self.plateEn.Text, self.plateEn.TextColor3 = h.En, FAC[h.faction]:Lerp(C.white, 0.35)
	self.plateAr.Text = h.Ar
	self.plateLine.Text = "«" .. Audio.Lines[h.id].intro[2] .. "»"
	self.go.Visible = self.section ~= "Story" and self.section ~= "Settings"
end
function Menu:choose(id)
	if self.sel.hero ~= id then
		self.sel.hero, self.sel.skin, self.sel.faction = id, 1, Heroes.ById[id].faction
		self.hooks.hero(id, 1)
	end
	self:refresh()
end

function Menu:start()
	if self.busy then
		self:waiting(nil)
		self.hooks.cancel()
		return
	end
	Audio.ui("go")
	local s = self.sel
	self:waiting(s.online and "نبحث عن خصم… اضغط للإلغاء" or "ندخل الحلبة…", s.online)
	self.hooks.play({ mode = s.mode, hero = s.hero, skin = s.skin, level = s.level, online = s.online })
end
function Menu:waiting(text)
	self.busy = text ~= nil
	self.go.Ar.Text = text or "ابدأ القتال"
	self.go.En.Text = text and "OATHSTEEL" or "FIGHT"
end
function Menu:show(on)
	self.root.Visible = on
	if on then
		self:waiting(nil)
		self:refresh()
	end
end

return Menu
