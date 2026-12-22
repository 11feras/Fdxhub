-- OATHSTEEL main menu: a live 3D hall with the chosen hero, and five sections on top of it.
local Config = require(script.Parent.Parent.Shared.Config)
local Heroes = require(script.Parent.Parent.Shared.Heroes)
local Story = require(script.Parent.Parent.Shared.Story)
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

-- hooks: play(request), hero(id, skin), show(id, skin), quality(name), volume(bus, v), sens(v), cancel()
function Menu.new(hooks, touch)
	local layer = Ui.layer("OathMenu", 5)
	local self = setmetatable({ hooks = hooks, touch = touch, layer = layer, root = layer.root, sel = { hero = "Wukong", skin = 1, mode = "Duel", level = 1, online = false, faction = "Jade" }, vols = { Music = 0.6, Sfx = 1, Voice = 1 }, quality = touch and "Low" or "High", sens = 1, nav = {}, prof = { story = 0, wins = 0, losses = 0, trained = false } }, Menu)
	local root = layer.root
	self.shade = new("Frame", { Name = "Shade", Size = UDim2.new(0.68, 0, 1, 0), BackgroundColor3 = C.black, BackgroundTransparency = 0.25, Parent = root }, { new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(0.65, 0.4), NumberSequenceKeypoint.new(1, 1) }) }) })
	-- the left column starts under the Roblox top bar
	local y = math.max(touch and 14 or 24, layer.top - 6)
	local head1 = Ui.text({ Position = UDim2.fromOffset(34, y), Size = UDim2.fromOffset(300, 44), Text = "OATHSTEEL", FontFace = Ui.Title, TextSize = 42, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, Parent = root })
	local head2 = Ui.text({ Position = UDim2.fromOffset(34, y + 42), Size = UDim2.fromOffset(226, 28), Text = Config.GameNameAr, FontFace = Ui.Bold, TextSize = 22, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, Parent = root })
	local nav = new("Frame", { Position = UDim2.fromOffset(34, y + 82), Size = UDim2.fromOffset(222, 420), BackgroundTransparency = 1, Parent = root }, { Ui.list(8) })
	self.side = { head1, head2, nav }
	for i, s in SECTIONS do
		self.nav[s.id] = Ui.button({ Size = UDim2.new(1, 0, 0, touch and 64 or 66), En = s.En, Ar = s.Ar, LayoutOrder = i, Parent = nav, onClick = function() Audio.ui("click") self:open(s.id) end })
	end
	self.page = new("ScrollingFrame", { Position = UDim2.fromOffset(278, touch and 18 or 28), Size = UDim2.new(0, 500, 1, touch and -104 or -124), BackgroundColor3 = C.panel, BackgroundTransparency = 0.18, ScrollBarThickness = 5, ScrollBarImageColor3 = C.gold, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y, Parent = root }, { Ui.corner(4), Ui.stroke(C.line, 1, 0.3) })
	self.go = Ui.button({ Position = UDim2.new(0, 278, 1, touch and -74 or -84), Size = UDim2.fromOffset(500, 60), En = "FIGHT", Ar = "ابدأ القتال", primary = true, Parent = root, onClick = function() self:start() end })
	-- hero plate beside the live model
	local plate = new("Frame", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -30, 1, -24), Size = UDim2.new(1, -830, 0, 104), BackgroundTransparency = 1, Parent = root }, { new("UISizeConstraint", { MaxSize = Vector2.new(400, 200) }) })
	self.plate = plate
	self.record = Ui.text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -30, 0, math.max(20, layer.top + 2)), Size = UDim2.fromOffset(300, 24), Text = "", TextSize = 15, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0.7, TextWrapped = false, Parent = root })
	self.plateEn = Ui.text({ Size = UDim2.new(1, 0, 0, 38), Text = "", FontFace = Ui.Title, TextSize = 34, TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0.6, TextWrapped = false, Parent = plate })
	self.plateAr = Ui.text({ Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, 38), Text = "", FontFace = Ui.Bold, TextSize = 19, TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0.6, TextWrapped = false, Parent = plate })
	self.plateLine = Ui.text({ Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 64), Text = "", TextSize = 15, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Right, TextYAlignment = Enum.TextYAlignment.Top, TextStrokeTransparency = 0.7, Parent = plate })
	self:open("Play")
	return self
end

local function head(parent, ar, en, order)
	local f = new("Frame", { Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, LayoutOrder = order, Parent = parent })
	Ui.text({ Size = UDim2.fromScale(1, 1), Text = ar, FontFace = Ui.Bold, TextSize = 18, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false, Parent = f })
	Ui.text({ Size = UDim2.fromScale(1, 1), Text = en, FontFace = Ui.Title, TextSize = 15, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, Parent = f })
	return f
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
		b.Ar.TextSize, b.Ar.Position, b.Ar.Size = 13, UDim2.new(0, 2, 1, -25), UDim2.new(1, -4, 0, 24)
		Ui.emblem(b, f.id, 26, FAC[f.id]:Lerp(C.white, 0.25), { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), ZIndex = b.ZIndex + 1 })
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
	for i, id in { "Training", "Duel", "Brawl", "Conquest" } do
		local m = Config.Modes[id]
		local b = Ui.button({ Size = UDim2.new(0.25, -6, 1, 0), Ar = m.Ready and m.Ar or m.Ar .. " قريباً", En = m.En, small = true, LayoutOrder = i, Parent = modes, onClick = function()
			if not m.Ready then return end
			Audio.ui("click")
			self.sel.mode = id
			self:refresh()
		end })
		b.Ar.TextSize = 14
		Ui.mark(b, self.sel.mode == id)
		if not m.Ready then b.BackgroundTransparency, b.Ar.TextTransparency, b.En.TextTransparency = 0.6, 0.5, 0.5 end
	end
	if self.sel.mode == "Training" then
		para(p, "مدرّب يمشي معك خطوة خطوة: الحركة، الحراسة، الصد، الصد المثالي، التفادي، المسك والإجهاز. ما فيه وقت ولا خسارة.", 3, C.dim, 15)
		head(p, "الفصيل والبطل", "FACTION & HERO", 8)
		self:picker(p, 9)
		return
	end
	if not self.prof.trained and self.prof.wins + self.prof.losses == 0 then
		para(p, "أول مرة؟ ابدأ بـ «التدريب»، ياخذ منك دقيقتين.", 3, C.green, 15)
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
	head(p, "القَسَم المكسور", "THE BROKEN OATH", 1)
	para(p, "انكسر السيف الذي أقسمت عليه خمس أمم، وبقي مقبضه في يدك. اجمع القطع، واعرف من كسره.", 2, C.dim, 15)
	local cleared = self.prof.story
	para(p, ("التقدّم: %d من %d  •  بطلك: %s (غيّره من صفحة الأبطال)"):format(cleared, #Story.Steps, Heroes.ById[self.sel.hero].Ar), 3, C.gold, 15)
	if self.prof.saved == false then para(p, "الحفظ غير متاح الآن: تقدّمك يبقى لهذه الجلسة فقط.", 3, C.orange, 14) end
	self.sel.step = math.clamp(self.sel.step or cleared + 1, 1, math.min(cleared + 1, #Story.Steps))
	for c, ch in Story.Chapters do
		local open = cleared + 1 >= ch.first
		local line = new("Frame", { Size = UDim2.new(1, 0, 0, 58), BackgroundTransparency = 1, LayoutOrder = 3 + c, Parent = p })
		Ui.text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.44, 0, 0, 34), Text = c .. ". " .. ch.Ar, FontFace = Ui.Bold, TextSize = 18, TextColor3 = open and C.text or C.dim, TextXAlignment = Enum.TextXAlignment.Right, Parent = line })
		Ui.text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 32), Size = UDim2.new(0.44, 0, 0, 20), Text = ch.En, FontFace = Ui.Title, TextSize = 15, TextColor3 = open and FAC[ch.faction] or C.dim, TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false, Parent = line })
		for n, s in ch.steps do
			local i = s.index
			local can, done = i <= cleared + 1, i <= cleared
			local foe = s.foes[1].hero == "mirror" and "ظلّك" or Heroes.ById[s.foes[1].hero].Ar
			local b = Ui.button({ Size = UDim2.new(0.27, 0, 0, 56), Position = UDim2.new((n - 1) * 0.28, 0, 0, 2), Ar = can and foe or "مقفل", En = done and "WON" or can and "OPEN" or "LOCKED", small = true, Parent = line, onClick = function()
				if not can then return end
				Audio.ui("click")
				self.sel.step = i
				self:refresh()
			end })
			b.Ar.TextSize = 14
			Ui.mark(b, self.sel.step == i, FAC[ch.faction])
			if done then b.En.TextColor3 = C.green end
			if not can then b.BackgroundTransparency, b.Ar.TextTransparency = 0.6, 0.5 end
		end
	end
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
	local moved = self.section ~= nil and self.section ~= id
	self.section = id
	self:refresh(true)
	if moved then
		local at = UDim2.fromOffset(278, self.touch and 18 or 28)
		self.page.Position = at + UDim2.fromOffset(34, 0)
		Ui.tween(self.page, 0.24, { Position = at }, Enum.EasingStyle.Quart)
		Audio.ui("page")
	end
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
	self.go.Visible = self.section ~= "Settings"
	if self.section == "Story" then
		-- keep the chosen chapter in sight on short screens
		local s = Story.Steps[self.sel.step or 1]
		task.defer(function() self.page.CanvasPosition = Vector2.new(0, s.chapter >= 5 and 400 or 0) end)
	end
	if not self.busy then self:waiting(nil) end
	local r = self.prof
	self.record.Text = r.wins + r.losses > 0 and ("فوز %d  •  خسارة %d"):format(r.wins, r.losses) or ""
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
	if self.section == "Story" then return self:tell(s.step) end
	self:waiting(s.online and "نبحث عن خصم… اضغط للإلغاء" or "ندخل الحلبة…", s.online)
	self.hooks.play({ mode = s.mode, hero = s.hero, skin = s.skin, level = s.level, online = s.online })
end
function Menu:waiting(text)
	self.busy = text ~= nil
	local story, train = self.section == "Story", self.section == "Play" and self.sel.mode == "Training"
	self.go.Ar.Text = text or story and "ابدأ الفصل" or train and "ابدأ التدريب" or "ابدأ القتال"
	self.go.En.Text = text and "OATHSTEEL" or story and "BEGIN" or train and "TRAIN" or "FIGHT"
end
---------------------------------------------------------------- saved profile
function Menu:choices()
	return { hero = self.sel.hero, skin = self.sel.skin, set = { Music = self.vols.Music, Sfx = self.vols.Sfx, Voice = self.vols.Voice, sens = self.sens, quality = self.quality } }
end
function Menu:profile(p, first)
	local moved = p.story ~= self.prof.story
	self.prof = p
	if first then
		self.sel.hero, self.sel.skin, self.sel.faction = p.hero, p.skin, Heroes.ById[p.hero].faction
		self.vols = { Music = p.set.Music, Sfx = p.set.Sfx, Voice = p.set.Voice }
		self.sens = p.set.sens
	end
	if moved then self.sel.step = nil end
	self:refresh()
end

---------------------------------------------------------------- story scenes
function Menu:chrome(on)
	for _, i in { self.shade, self.page, self.go, self.plate, self.record } do i.Visible = on end
	for _, i in self.side do i.Visible = on end
end
-- lines: { {who, text}, ... } spoken in the hall by the heroes themselves; then done()
function Menu:scene(lines, foe, done)
	self:chrome(false)
	local n, finished = 0, false
	local box = new("TextButton", { Text = "", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 20, Parent = self.root })
	local low = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -26), Size = UDim2.new(1, -120, 0, 152), BackgroundColor3 = C.ink, BackgroundTransparency = 0.2, ZIndex = 21, Parent = box }, { Ui.corner(4), Ui.stroke(C.line, 1, 0.2) })
	local who = Ui.text({ Position = UDim2.fromOffset(24, 12), Size = UDim2.new(1, -48, 0, 28), Text = "", FontFace = Ui.Bold, TextSize = 21, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 22, Parent = low })
	local say = Ui.text({ Position = UDim2.fromOffset(24, 44), Size = UDim2.new(1, -48, 0, 74), Text = "", TextSize = 22, TextXAlignment = Enum.TextXAlignment.Right, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 22, Parent = low })
	Ui.text({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 24, 1, -8), Size = UDim2.fromOffset(260, 20), Text = self.touch and "المس للمتابعة" or "اضغط للمتابعة", TextSize = 14, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 22, Parent = low })
	local function finish()
		if finished then return end
		finished = true
		box:Destroy()
		self.sceneNext = nil
		self:chrome(true)
		done()
	end
	local function nextLine()
		n = n + 1
		local l = lines[n]
		if not l then return finish() end
		local id = l[1]
		local h = Heroes.ById[id]
		who.Text = id == "narrator" and "" or id == "you" and "أنت" or id == "shadow" and "ظلّك" or h.Ar
		who.TextColor3 = h and FAC[h.faction]:Lerp(C.white, 0.3) or id == "shadow" and C.red or C.gold
		say.Text = l[2]
		say.TextTransparency = 1
		Ui.tween(say, 0.35, { TextTransparency = 0 })
		if id == "you" then self.hooks.show(self.sel.hero, self.sel.skin)
		elseif id == "shadow" then self.hooks.show(self.sel.hero, self.sel.skin % 3 + 1)
		elseif h then self.hooks.show(id, foe and foe.hero == id and foe.skin or 1) end
		Audio.ui("click")
	end
	Ui.button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -60, 0, math.max(24, self.layer.top + 4)), Size = UDim2.fromOffset(110, 42), Ar = "تخطّي", small = true, ZIndex = 23, Parent = box, onClick = finish })
	box.Activated:Connect(nextLine)
	self.sceneNext = nextLine
	nextLine()
end
function Menu:tell(step)
	local s = Story.Steps[step]
	if not s or step > self.prof.story + 1 then return end
	self:scene(s.before, s.foes[1], function()
		self:waiting("ندخل الحلبة…")
		self.hooks.play({ mode = "Story", story = step, hero = self.sel.hero, skin = self.sel.skin, level = 2, online = false })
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
function Menu:card(r, request)
	local story = r.mode == "Story" and request and request.story
	local cover = new("TextButton", { Text = "", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.black, BackgroundTransparency = 0.45, ZIndex = 20, Parent = self.root })
	local box = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(520, 270), BackgroundColor3 = C.panel, BackgroundTransparency = 0.05, ZIndex = 21, Parent = cover }, { Ui.corner(5), Ui.stroke(r.won and C.gold or C.line, 2, 0) })
	local train = r.mode == "Training"
	local title = train and "صرت جاهزاً" or r.draw and "تعادل" or r.won and "النصر لك" or "هذه المرة سقطت"
	local ended = story == #Story.Steps and r.won
	local sub = train and "جرّب الآن مبارزة ضد بوت «مبتدئ»." or ended and "انتهت القصة. القَسَم عاد كاملاً." or story and (r.won and Story.Chapters[Story.Steps[story].chapter].Ar or "كل محاولة تُضعف خصمك قليلاً. ارجع له.") or ("النتيجة  %d - %d"):format(math.max(r.score[1], r.score[2]), math.min(r.score[1], r.score[2]))
	Ui.text({ Position = UDim2.fromOffset(20, 26), Size = UDim2.new(1, -40, 0, 56), Text = title, FontFace = Ui.Bold, TextSize = 40, TextColor3 = r.won and C.gold or C.text, ZIndex = 22, Parent = box })
	Ui.text({ Position = UDim2.fromOffset(20, 88), Size = UDim2.new(1, -40, 0, 50), Text = sub, TextSize = 19, TextColor3 = C.dim, ZIndex = 22, Parent = box })
	local nextStep = story and r.won and story < #Story.Steps and story + 1
	local acts = {}
	if nextStep then acts[#acts + 1] = { "النزال التالي", "NEXT", function() self.section, self.sel.step = "Story", nextStep self:refresh() self:tell(nextStep) end }
	elseif train then acts[#acts + 1] = { "إلى المبارزة", "DUEL", function() self.sel.mode, self.sel.level, self.sel.online = "Duel", 1, false self:open("Play") self:start() end }
	elseif request and not ended then
		acts[#acts + 1] = { "مرة ثانية", "AGAIN", function()
			self:waiting(request.online and "نبحث عن خصم… اضغط للإلغاء" or "ندخل الحلبة…")
			self.hooks.play(request)
		end }
	end
	acts[#acts + 1] = { "القائمة", "MENU", function() end }
	for i, a in acts do
		Ui.button({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(#acts == 1 and 0.5 or i == 1 and 0.73 or 0.27, 0, 1, -28), Size = UDim2.fromOffset(220, 66), Ar = a[1], En = a[2], primary = i == 1, ZIndex = 22, Parent = box, onClick = function()
			Audio.ui("click")
			cover:Destroy()
			a[3]()
		end })
	end
	self.cover, self.acts = cover, acts
end

function Menu:show(on)
	if not on and self.cover then self.cover:Destroy() self.cover = nil end
	self.root.Visible = on
	if on then
		self:waiting(nil)
		self:refresh()
	end
end

return Menu
