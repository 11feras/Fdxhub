-- OATHSTEEL front: what a big battle adds to the fight screen. Points at the top with whatever the mode is about
-- (zones, offerings, who still stands), a sign over every place in the field, your four feats, your team, who fell to
-- whom, and the time until you come back. It only draws; the numbers come from the server's snapshots and its "dom"
-- messages.
local Shared = script.Parent.Parent.Shared
local Config = require(Shared.Config)
local Feats = require(Shared.Feats)
local Heroes = require(Shared.Heroes)
local Ui = require(script.Parent.UiKit)
local Glyph = require(script.Parent.Glyph)
local new, C, S = Ui.new, Ui.C, Config.State
local Front = {}
Front.__index = Front

local HALF, MID = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local OURS, THEIRS, NONE = Color3.fromRGB(84, 156, 240), Color3.fromRGB(232, 66, 48), Color3.fromRGB(196, 192, 184)
Front.OURS, Front.THEIRS = OURS, THEIRS
local LINES, STAY = 4, 6 -- how many lines of news stand on the screen, and for how long

-- what a thing on the ground is called, and what taking it does
Front.Words = {
	Edge = { "STRONGER BLOWS", "TAKE: STRONGER BLOWS" }, Heal = { "HEALED", "TAKE: HEALTH" }, Stout = { "HARD TO HURT", "TAKE: LESS DAMAGE" }, Speed = { "SWIFT FEET", "TAKE: SPEED" },
}
-- what the men of a siege are called, seen from both sides
Front.Signs = { zone = nil, offering = "Offering", ram = "Ram", gate = "Gate", cauldron = "Pour", ballista = "Bolt" }
Front.Shrines = { Edge = "SHRINE OF WRATH", Wall = "SHRINE OF SHIELDS", Sight = "SHRINE OF EYES" }

-- a sign: a diamond with a letter or an emblem; the colour rises in it from below while it is being taken
local function diamond(parent, letter, size, z, emblem)
	local f = new("Frame", { Name = "Zone" .. letter, AnchorPoint = HALF, Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, ZIndex = z, Parent = parent })
	local side = size * 0.7
	local back = new("Frame", { AnchorPoint = HALF, Position = MID, Size = UDim2.fromOffset(side, side), Rotation = 45, BackgroundColor3 = C.ink, BackgroundTransparency = 0.25, ZIndex = z, Parent = f }, { Ui.stroke(NONE, 2, 0) })
	-- the gradient is turned back by 45 degrees, so the edge of the colour stays level
	local fade = new("UIGradient", { Rotation = -135 })
	local fill = new("Frame", { AnchorPoint = HALF, Position = MID, Size = UDim2.fromScale(1, 1), BackgroundColor3 = NONE, ZIndex = z + 1, Parent = back }, { fade })
	local word = Ui.text({ Size = UDim2.fromScale(1, 1), Text = emblem and "" or letter, FontFace = Ui.Bold, TextSize = size * 0.42, TextStrokeTransparency = 0.45, TextWrapped = false, ZIndex = z + 3, Parent = f })
	if emblem then Ui.emblem(f, emblem, size * 0.42, C.white, { AnchorPoint = HALF, Position = MID, ZIndex = z + 3 }) end
	local g = { f = f, back = back, fill = fill, fade = fade, line = back:FindFirstChildOfClass("UIStroke"), word = word, size = size, u = -1 }
	-- up: 0 to 1, how full; full, tone: colour of the filling and of the frame
	function g.show(up, color, tone, beat)
		if math.abs(up - g.u) > 0.004 then
			g.u = up
			-- along the diagonal of the square: 0 is the lower corner, 1 the upper one
			local a = math.clamp(up, 0.001, 0.998)
			fade.Transparency = up <= 0.001 and NumberSequence.new(1) or up >= 0.998 and NumberSequence.new(0) or NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(a, 0), NumberSequenceKeypoint.new(math.min(a + 0.001, 0.999), 1), NumberSequenceKeypoint.new(1, 1) })
		end
		fill.BackgroundColor3 = color
		g.line.Color = beat and tone:Lerp(C.white, beat) or tone
	end
	return g
end

-- o: roster, you, mode, things (as Shared.War lists them, kept up to date by the core), height(x, z), device, touch, spots(rects): where a finger can call a feat
function Front.new(root, layer, o)
	local team = o.roster[o.you].team
	local self = setmetatable({ root = root, layer = layer, o = o, team = team, D = Config.Big[o.mode], device = o.device, t = 0, wins = { 0, 0 }, cool = {}, lines = {}, level = -1, said = 0, tags = {}, signs = {}, mates = {} }, Front)
	local f = new("Frame", { Name = "Front", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2, Parent = root })
	self.f = f

	-- points: ours on the left, theirs on the right, the zones between them
	local top = new("Frame", { Name = "Points", AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(330, 66), BackgroundTransparency = 1, ZIndex = 3, Parent = f })
	self.top = top
	self.points, self.bars = {}, {}
	for i, color in { OURS, THEIRS } do
		local right = i == 2
		local ax = right and 1 or 0
		self.points[i] = Ui.text({ AnchorPoint = Vector2.new(ax, 0), Position = UDim2.new(ax, 0, 0, 0), Size = UDim2.fromOffset(84, 34), Text = "0", FontFace = Ui.Title, TextSize = 29, TextColor3 = color:Lerp(C.white, 0.35), TextStrokeTransparency = 0.5, TextWrapped = false, TextXAlignment = right and RIGHT or LEFT, ZIndex = 4, Parent = top })
		local back = new("Frame", { AnchorPoint = Vector2.new(ax, 0), Position = UDim2.new(ax, 0, 0, 34), Size = UDim2.fromOffset(100, 6), BackgroundColor3 = C.black, BackgroundTransparency = 0.35, ZIndex = 3, Parent = top }, { Ui.corner(2) })
		self.bars[i] = new("Frame", { AnchorPoint = Vector2.new(ax, 0), Position = UDim2.fromScale(ax, 0), Size = UDim2.fromScale(0, 1), BackgroundColor3 = color, ZIndex = 4, Parent = back }, { Ui.corner(2) })
	end
	-- between them the zones or the offerings
	local mid = {}
	for i, z in o.things do if z.kind == "zone" or z.kind == "offering" then mid[#mid + 1] = i end end
	local post = o.mode == "Breach" -- only one of its two posts is alive
	for n, i in mid do
		local z = o.things[i]
		self.tags[i] = diamond(top, z.id, (post or n == 2 and z.kind == "zone") and 42 or 36, 4, post and "Arrows" or Front.Signs[z.kind])
		self.tags[i].f.Position = UDim2.new(0.5, post and 0 or (n - 2) * 40, 0, 21)
	end
	-- or, where nobody comes back, a head for everybody who still stands
	self.heads = {}
	if o.mode == "Elimination" then
		for side = 1, 2 do
			self.heads[side] = {}
			for k = 1, 4 do
				self.heads[side][k] = new("Frame", { AnchorPoint = HALF, Position = UDim2.new(0.5, (side == 1 and -1 or 1) * (14 + (k - 1) * 17), 0, 18), Size = UDim2.fromOffset(12, 12), Rotation = 45, BackgroundColor3 = side == 1 and OURS or THEIRS, ZIndex = 4, Parent = top }, { Ui.stroke(C.ink, 1.5, 0.2) })
			end
		end
	end
	-- what you took from the ground still works: under your points
	self.gifts = {}
	for i, id in { "Edge", "Stout" } do
		self.gifts[id] = Ui.emblem(top, id, 17, id == "Edge" and Color3.fromRGB(255, 130, 90) or Color3.fromRGB(130, 184, 255), { Position = UDim2.fromOffset((i - 1) * 24 + 2, 45), Visible = false, ZIndex = 4 })
	end
	self.count = Ui.text({ Name = "Count", AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(330, 28), Text = "", FontFace = Ui.Title, TextSize = 24, TextStrokeTransparency = 0.4, TextWrapped = false, Visible = false, ZIndex = 5, Parent = f })
	self.news = Ui.text({ Name = "News", AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(380, 24), Text = "", FontFace = Ui.Bold, TextSize = 17, TextTransparency = 1, TextStrokeTransparency = 1, TextWrapped = false, ZIndex = 5, Parent = f })
	-- the zone under your feet
	self.hold = new("Frame", { Name = "Hold", AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.fromOffset(190, 30), BackgroundTransparency = 1, Visible = false, ZIndex = 4, Parent = f })
	self.holdText = Ui.text({ Size = UDim2.new(1, 0, 0, 18), Text = "", FontFace = Ui.Bold, TextSize = 13, TextStrokeTransparency = 0.4, TextWrapped = false, ZIndex = 5, Parent = self.hold })
	local track = new("Frame", { Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 7), BackgroundColor3 = C.black, BackgroundTransparency = 0.35, ZIndex = 4, Parent = self.hold }, { Ui.corner(3) })
	self.holdFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = OURS, ZIndex = 5, Parent = track }, { Ui.corner(3) })

	-- signs over the zones in the field
	for i, z in o.things do
		local s = diamond(f, z.id, z.kind == "zone" and 40 or 34, 2, z.post and "Arrows" or Front.Signs[z.kind] or z.kind ~= "zone" and z.id or nil)
		s.far = Ui.text({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, -3), Size = UDim2.fromOffset(80, 16), Text = "", FontFace = Ui.Bold, TextSize = 12, TextStrokeTransparency = 0.4, TextWrapped = false, ZIndex = 4, Parent = s.f })
		s.at = Vector3.new(z.x, o.height(z.x, z.z) + (z.kind == "zone" and 16 or z.kind == "shrine" and 9 or z.kind == "gate" and 12 or 6.5), z.z)
		s.scale = new("UIScale", { Parent = s.f })
		self.signs[i] = s
	end

	-- your own feats and the renown that opens them
	self.feats = new("Frame", { Name = "Feats", Size = UDim2.fromOffset(204, 76), BackgroundTransparency = 1, ZIndex = 3, Parent = f })
	self.kinds, self.slots = Feats.of(o.roster[o.you].hero), {}
	for n, name in self.kinds do
		local k = Feats.Kinds[name]
		local b = new("Frame", { Name = name, Position = UDim2.fromOffset((n - 1) * 51, 24), Size = UDim2.fromOffset(46, 46), BackgroundColor3 = C.ink, BackgroundTransparency = 0.2, ClipsDescendants = true, ZIndex = 3, Parent = self.feats }, { Ui.corner(5), Ui.stroke(C.line, 1.5, 0) })
		local sign = Ui.emblem(b, name, 28, C.white, { AnchorPoint = HALF, Position = MID, ZIndex = 4 })
		local shade = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundColor3 = C.black, BackgroundTransparency = 0.3, ZIndex = 5, Parent = b })
		local count = Ui.text({ Size = UDim2.fromScale(1, 1), Text = "", FontFace = Ui.Bold, TextSize = 19, TextStrokeTransparency = 0.3, TextWrapped = false, ZIndex = 6, Parent = b })
		self.slots[n] = { b = b, k = k, sign = sign, shade = shade, count = count, line = b:FindFirstChildOfClass("UIStroke"), state = nil }
	end
	self.rank = Ui.text({ Size = UDim2.new(1, 0, 0, 14), Text = "", FontFace = Ui.Bold, TextSize = 11, TextColor3 = C.gold, TextStrokeTransparency = 0.5, TextXAlignment = LEFT, TextWrapped = false, ZIndex = 4, Parent = self.feats })
	local rail = new("Frame", { Position = UDim2.fromOffset(0, 16), Size = UDim2.fromOffset(199, 4), BackgroundColor3 = C.black, BackgroundTransparency = 0.35, ZIndex = 3, Parent = self.feats }, { Ui.corner(2) })
	self.rail = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.gold, ZIndex = 4, Parent = rail }, { Ui.corner(2) })

	-- the others of your team
	self.team3 = new("Frame", { Name = "Team", Size = UDim2.fromOffset(174, 80), BackgroundTransparency = 1, ZIndex = 3, Parent = f })
	local n = 0
	for i, r in o.roster do
		if r.team ~= team or i == o.you then continue end
		n = n + 1
		local hero = Heroes.ById[r.hero]
		local line = new("Frame", { Position = UDim2.fromOffset(0, (n - 1) * 26), Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, ZIndex = 3, Parent = self.team3 })
		Ui.emblem(line, hero.faction, 14, OURS:Lerp(C.white, 0.3), { Position = UDim2.fromOffset(0, 3), ZIndex = 4 })
		local name = Ui.text({ Position = UDim2.fromOffset(20, 0), Size = UDim2.new(1, -20, 0, 16), Text = r.bot and hero.En or r.name, FontFace = Ui.Bold, TextSize = 12, TextStrokeTransparency = 0.4, TextXAlignment = LEFT, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 4, Parent = line })
		local back = new("Frame", { Position = UDim2.fromOffset(20, 17), Size = UDim2.fromOffset(104, 5), BackgroundColor3 = C.black, BackgroundTransparency = 0.35, ZIndex = 3, Parent = line }, { Ui.corner(2) })
		local bar = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = OURS, ZIndex = 4, Parent = back }, { Ui.corner(2) })
		local note = Ui.text({ Position = UDim2.fromOffset(20, 12), Size = UDim2.fromOffset(104, 13), Text = "", FontFace = Ui.Bold, TextSize = 11, TextStrokeTransparency = 0.4, TextXAlignment = LEFT, TextWrapped = false, ZIndex = 4, Parent = line })
		self.mates[i] = { name = name, bar = bar, note = note, full = r.hp or hero.hp }
	end

	self.feed = new("Frame", { Name = "Feed", AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(300, 84), BackgroundTransparency = 1, ZIndex = 3, Parent = f })
	-- while you lie on the ground
	self.fallen = new("Frame", { Name = "Fallen", AnchorPoint = HALF, Size = UDim2.fromOffset(330, 84), BackgroundColor3 = C.ink, BackgroundTransparency = 0.25, Visible = false, ZIndex = 6, Parent = f }, { Ui.corner(5), Ui.stroke(C.line, 1.5, 0.2) })
	self.wait = Ui.text({ Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 40), Text = "", FontFace = Ui.Title, TextSize = 32, TextWrapped = false, ZIndex = 7, Parent = self.fallen })
	self.waitNote = Ui.text({ Position = UDim2.fromOffset(10, 50), Size = UDim2.new(1, -20, 0, 22), Text = "", TextSize = 14, TextColor3 = C.dim, TextWrapped = false, ZIndex = 7, Parent = self.fallen })
	-- what a full bar means
	self.most = self.heads[1] and 4 or o.mode == "Tribute" and 3 or o.mode == "Breach" and 100 or self.D.Goal
	self:layout()
	return self
end
-- the next round: rounds won, and every feat is fresh again
function Front:round(score)
	self.wins = score
	table.clear(self.cool)
end

-- everything keeps out of the way of the thumbs and of Roblox's own buttons in the upper corners
function Front:layout()
	local L, thumbs = self.layer, self.device == "touch"
	local w, h = L.w, L.h
	local narrow = w < 900
	self.w, self.h = w, h
	self.top.Position = UDim2.new(0.5, 0, 0, thumbs and L.top + 4 or 12)
	self.newsY = (thumbs and L.top + 4 or 12) + (thumbs and 64 or 70)
	self.count.Position = UDim2.new(0.5, 0, 0, self.newsY)
	if self.count.Visible then self.newsY += 30 end
	self.hold.Position = UDim2.new(0.5, 0, 0, self.newsY)
	self.news.Position = UDim2.new(0.5, 0, 0, self.newsY + 31)
	-- bars over the heads stay below this line, and on a narrow screen to the right of the team
	self.roof, self.wall = self.newsY + 72, narrow and 168 or 0
	self.team3.Position = UDim2.fromOffset(16, thumbs and L.top + (narrow and 56 or 8) or L.top + 16)
	local x, y
	if thumbs then x, y = narrow and w - 214 or w - 280, L.top + (narrow and 46 or 2) else x, y = w - 218, h - 138 end
	self.feats.Position = UDim2.fromOffset(x, y)
	-- no bars over heads in the corners with the team and, on a touch screen, the feats
	self.nook = { left = 184, leftLow = self.team3.Position.Y.Offset + 88, right = thumbs and x or math.huge, rightLow = y + 80 }
	self.feed.Position = UDim2.fromOffset(w - 16, thumbs and y + 78 or L.top + 16)
	self.fallen.Position = UDim2.new(0.5, 0, 0, h * (thumbs and 0.62 or 0.79))
	-- on a pad or with keys the button that calls a feat stands under it
	for n, s in self.slots do
		if s.key then s.key:Destroy() s.key = nil end
		if not thumbs and not s.k.passive then
			s.key = Glyph.icon(self.feats, "feat" .. n, 24, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset((n - 1) * 51 + 23, 74), ZIndex = 4 })
		end
	end
	if self.o.spots then
		local rects = {}
		for n in self.slots do rects[n] = { x + (n - 1) * 51 - 2, y + 22, 50 } end
		self.o.spots(thumbs and rects or nil)
	end
end
function Front:use(device)
	self.device = device
	self:layout()
end

local function nameOf(self, slot)
	local r = self.o.roster[slot]
	if not r then return "A SOLDIER" end
	return (r.bot or slot == self.o.you) and Heroes.ById[r.hero].En or r.name
end
Front.nameOf = nameOf
local function hex(c) return ("#%02x%02x%02x"):format(math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255)) end
local function dyed(self, slot)
	local r = self.o.roster[slot]
	local c = not r and NONE or slot == self.o.you and C.gold or r.team == self.team and OURS or THEIRS
	return '<font color="' .. hex(c:Lerp(C.white, 0.25)) .. '">' .. nameOf(self, slot) .. "</font>"
end

-- one line under the points: a zone was taken, the enemy breaks
function Front:call(text, color)
	self.said = 2.6
	self.news.Text, self.news.TextColor3 = text, color
	self.news.TextTransparency, self.news.TextStrokeTransparency = 0, 0.4
	self.news.TextSize = 24
	Ui.tween(self.news, 0.22, { TextSize = 17 }, Enum.EasingStyle.Quart)
end
-- one line in the corner: who fell to whom, who took what
function Front:line(text)
	for _, l in self.lines do l.y = l.y + 1 end
	local t = Ui.text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(1, 0, 0, 18), Text = text, RichText = true, FontFace = Ui.Bold, TextSize = 12, TextStrokeTransparency = 0.4, TextXAlignment = RIGHT, TextWrapped = false, ZIndex = 4, Parent = self.feed })
	table.insert(self.lines, 1, { f = t, y = 0, t = 0 })
	while #self.lines > LINES do table.remove(self.lines).f:Destroy() end
end
function Front:fell(e)
	local by = e.by and e.by ~= e.id and e.by or nil
	local word = e.kind == "fall" and "threw down" or e.kind == "feat" and "struck down" or "killed"
	self:line(by and dyed(self, by) .. "  " .. word .. "  " .. dyed(self, e.id) or dyed(self, e.id) .. "  fell")
end
function Front:took(id, what) self:line(dyed(self, id) .. "  " .. what) end
function Front:raised(id, by)
	if by then self:line(dyed(self, by) .. "  helped up  " .. dyed(self, id)) end
end
-- our own feat n was used and comes back after cd seconds
function Front:used(n, cd) self.cool[n] = { left = cd, all = cd } end
function Front:ready(n)
	local s = self.slots[n]
	return s ~= nil and n <= self.level and not s.k.passive and self.cool[n] == nil
end
-- a press that cannot work says why
function Front:refuse(n)
	local s = self.slots[n]
	if not s then return nil end
	Ui.tween(s.line, 0.08, { Color = C.red })
	task.delay(0.16, function() s.state = nil end)
	if n > self.level then return s.k.En .. " NEEDS MORE RENOWN" end
	if s.k.passive then return s.k.En .. " ALWAYS WORKS" end
	return s.k.En .. " IS NOT READY"
end

-- the picture of one sign: how full, colour of the filling and of the frame, beating; nil hides it
local function face(self, t, d)
	local mine = self.team
	local function of(team) return team == 0 and NONE or team == mine and OURS or THEIRS end
	if t.gone then return nil end
	if t.kind == "ram" then
		-- it fills with what is left of it, and beats when nobody pushes
		if d.field.extra[1] == 3 then return nil end
		return t.cap, of(1), t.boosted and C.gold or of(1), t.contested
	elseif t.kind == "gate" then
		if d.field.extra[1] ~= tonumber(t.id) then return nil end
		return t.cap, of(2), of(2), false
	elseif t.kind == "cauldron" then
		if t.owner ~= mine or t.boosted then return nil end
		return 0, OURS, C.gold, false
	elseif t.kind == "ballista" then
		if t.boosted then return nil end
		return 0, NONE, NONE, false
	elseif t.kind == "zone" then
		return math.abs(t.cap), t.cap == 0 and NONE or of(t.cap > 0 and 1 or 2), of(t.owner), t.contested
	elseif t.kind == "offering" then
		if t.gone then return nil end
		local r = t.num > 0 and self.o.roster[t.num]
		local tone = r and of(r.team) or of(t.owner)
		return (r or t.owner > 0) and 1 or 0, tone, tone, r ~= nil
	elseif t.kind == "shrine" then
		-- the way home matters only to somebody who has something to bring
		if t.owner ~= mine or t.boosted or not d.load then return nil end
		return 0, OURS, C.gold, true
	end
	if t.gone then return nil end
	return 0, NONE, NONE, false
end
-- how far away a sign still shows
local WIDE = { zone = 999, offering = 999, shrine = 999, boost = 75, ram = 999, gate = 999, cauldron = 90, ballista = 60 }

-- d: field (what the last snapshot said about the battle), rows, me (row), pos (where we stand), watch (slot of the ally we look
-- at, or nil), quiet, project(world) -> Vector2?, eye (CFrame of the camera)
function Front:update(dt, d)
	self.t = self.t + dt
	local q, you, mine = d.field, self.o.you, self.team
	self.f.Visible = not d.quiet
	if not q then return end
	local beat = 0.5 + 0.5 * math.sin(self.t * 9)
	for i = 1, 2 do
		local t = i == 1 and mine or 3 - mine
		local text = tostring(self.heads[1] and self.wins[t] or q.score[t])
		if self.o.mode == "Breach" then text = q.score[t] .. "%" end
		local p = self.points[i]
		if p.Text ~= text then p.Text = text end
		self.bars[i].Size = UDim2.fromScale(math.clamp(q.score[t] / self.most, 0, 1), 1)
		-- whoever is breaking beats red
		p.TextColor3 = q.breaking[t] and C.red:Lerp(C.white, beat) or (i == 1 and OURS or THEIRS):Lerp(C.white, 0.35)
	end
	for side, list in self.heads do
		for k, h in list do h.BackgroundTransparency = k <= q.score[side == 1 and mine or 3 - mine] and 0 or 0.8 end
	end
	self.gifts.Edge.Visible, self.gifts.Stout.Visible = q.edge[you] == true, q.stout[you] == true
	-- the count that decides a Tribute
	local left = self.o.mode == "Tribute" and q.extra[1] or 0
	if (left > 0) ~= self.count.Visible then
		self.count.Visible = left > 0
		self:layout()
	end
	if left > 0 then
		local ours = q.score[mine] == 3
		self.count.Text = (ours and "VICTORY IN " or "DEFEAT IN ") .. left
		self.count.TextColor3 = (ours and C.gold or C.red):Lerp(C.white, beat * 0.4)
	end
	if self.o.mode == "Breach" then
		-- where the siege stands
		local phase, lives, charge = q.extra[1], q.extra[2], q.extra[3]
		local ram, us = self.o.things[1], mine == 1
		if not self.count.Visible then
			self.count.Visible = true
			self.count.TextSize = 17
			self:layout()
		end
		local text, tone = "", C.text
		if phase == 3 then
			text = (us and "KILL THE COMMANDER" or "GUARD THE COMMANDER") .. " • LIVES " .. lives
			tone = lives <= 5 and (us and C.red or C.gold) or C.text
		elseif charge > 0 then text, tone = "THE RAM STRIKES GATE " .. phase .. " • " .. charge .. "%", us and C.gold or C.red
		elseif ram.contested then text, tone = us and "WALK WITH THE RAM" or "THE RAM STANDS STILL", us and C.red or C.gold
		else text = us and "BRING THE RAM TO GATE " .. phase or "STOP THE RAM BEFORE GATE " .. phase end
		if self.count.Text ~= text then self.count.Text = text end
		self.count.TextColor3 = tone
	end
	-- the places, at the top and in the field
	local here
	local aside = { [1] = 0, [-1] = 0 } -- how many signs already wait at each edge
	for i, z in self.o.things do
		local s, spot = self.signs[i], z
		local up, fill, tone, hot = face(self, z, d)
		hot = hot and beat or nil
		if self.tags[i] and z.post then self.tags[i].f.Visible = up ~= nil end
		if self.tags[i] then self.tags[i].show(up or 0, fill or NONE, tone or NONE:Lerp(C.black, 0.5), hot) end
		if not up or z.num == you then s.f.Visible = false continue end
		if z.moves then s.at = Vector3.new(z.x, self.o.height(z.x, z.z) + (z.kind == "ram" and 12 or z.owner > 0 and 9 or 6.5), z.z) end
		s.show(up, fill, tone, hot)
		local dx, dz = spot.x - d.pos.X, spot.z - d.pos.Z
		local far = math.sqrt(dx * dx + dz * dz)
		if z.kind == "zone" and far <= spot.r then here = { z = z, spot = spot, fill = fill, up = up } end
		if far > WIDE[z.kind] or (z.kind == "boost" or z.kind == "cauldron" or z.kind == "ballista") and not d.project(s.at) then s.f.Visible = false continue end
		local at = d.project(s.at)
		local lo, hi = 46, self.w - (self.device == "touch" and 92 or 46) -- the lock button stands at that edge
		if not at or at.X < lo or at.X > hi then
			-- out of sight: the sign waits at the edge on the side where the zone lies, next to the others there
			local side = d.eye.RightVector:Dot(s.at - d.eye.Position) > 0 and 1 or -1
			at = Vector2.new((side > 0 and hi or lo) - side * 56 * aside[side], self.h * 0.3)
			if far > spot.r then aside[side] += 1 end
		end
		local tx = math.clamp(at.X, lo, hi)
		-- not over the names of the team, nor over the feats and the news on a touch screen
		local side = tx < 190 and self.team3.Position.Y.Offset + 100 or self.device == "touch" and tx > self.feats.Position.X.Offset and self.feats.Position.Y.Offset + 100 + 19 * #self.lines or 0
		side = math.max(self.newsY + 48, side)
		s.f.Position = UDim2.fromOffset(tx, math.clamp(at.Y, side, math.max(side, self.h * 0.5)))
		s.f.Visible = far > spot.r and (d.me.hp or 0) > 0
		-- in a fight they step back
		s.scale.Scale = s.scale.Scale + ((d.fight and 0.66 or 1) - s.scale.Scale) * (1 - math.exp(-8 * dt))
		s.far.Text = math.floor(far / 3.3 + 0.5) .. " m"
	end
	-- your own hands at work
	local busy = d.me.st == S.Take and d.taking
	local show = here ~= nil and d.me.hp > 0 and (here.z.owner ~= mine or here.z.contested or here.up < 1)
	self.hold.Visible = show or busy ~= nil and busy ~= false
	if busy then
		self.holdText.Text, self.holdText.TextColor3 = busy, C.gold
		self.holdFill.Size, self.holdFill.BackgroundColor3 = UDim2.fromScale(math.clamp(d.me.t / math.max(d.me.len, 0.1), 0, 1), 1), C.gold
	elseif show then
		local z = here.z
		self.holdText.Text = z.contested and here.spot.id .. " CONTESTED" or z.owner ~= 0 and z.owner ~= mine and "WIPING OUT " .. here.spot.id or "TAKING " .. here.spot.id
		self.holdText.TextColor3 = z.contested and C.orange or C.text
		self.holdFill.Size, self.holdFill.BackgroundColor3 = UDim2.fromScale(here.up, 1), here.fill
	end
	self.said = self.said - dt
	if self.said < 0.4 and self.news.TextTransparency < 1 then
		local a = 1 - math.clamp(self.said / 0.4, 0, 1)
		self.news.TextTransparency, self.news.TextStrokeTransparency = a, 0.4 + 0.6 * a
	end

	-- renown and feats
	local have, level = q.renown[you] or 0, 0
	local D = self.D
	while level < 4 and have >= D.Renown[level + 1] do level = level + 1 end
	if level ~= self.level then
		self.level = level
		self.rank.Text = level < 4 and "RENOWN " .. level .. "   NEXT: " .. self.slots[level + 1].k.En or "RENOWN 4"
	end
	local from = level > 0 and D.Renown[level] or 0
	self.rail.Size = UDim2.fromScale(level >= 4 and 1 or math.clamp((have - from) / (D.Renown[level + 1] - from), 0, 1), 1)
	for n, s in self.slots do
		local c = self.cool[n]
		if c then
			c.left = c.left - dt
			if c.left <= 0 then self.cool[n], c = nil, nil end
		end
		local state = n > level and "shut" or c and "cool" or s.k.passive and "always" or "ready"
		if state ~= s.state then
			local fresh = state == "ready" and s.state ~= nil or state == "always" and s.state == "shut"
			s.state = state
			local open = state ~= "shut"
			for _, b in s.sign:GetChildren() do if b:IsA("Frame") then b.BackgroundTransparency = open and (state == "cool" and 0.5 or 0) or 0.75 end end
			s.line.Color, s.line.Transparency = open and C.gold or C.line, open and 0 or 0.4
			s.count.Text = open and "" or tostring(n)
			s.count.TextColor3 = open and C.white or C.dim
			s.shade.Size = UDim2.fromScale(1, 0)
			if s.key then s.key.Visible = open end
			if fresh then
				s.line.Thickness = 5
				Ui.tween(s.line, 0.5, { Thickness = 1.5 })
				if self.onReady then self.onReady(n) end
			end
		end
		if c then
			local text = tostring(math.ceil(c.left))
			if s.count.Text ~= text then s.count.Text = text end
			s.shade.Size = UDim2.fromScale(1, c.left / c.all)
		end
	end

	-- the team
	for i, m in self.mates do
		local r = d.rows[i]
		if not r then continue end
		local down = r.hp <= 0
		m.bar.Size = UDim2.fromScale(math.clamp(r.hp / m.full, 0, 1), 1)
		m.name.TextColor3 = down and C.dim or C.text
		local help = down and not r.fell and not r.executed
		m.note.Text = down and (help and "DOWN " or "") .. ((q.breaking[mine] or q.wait[i] == 255) and "" or q.wait[i] .. "s") or ""
		m.bar.Parent.Visible = not down
		m.note.TextColor3 = help and C.gold:Lerp(C.white, beat * 0.5) or C.dim
	end
	for _, l in self.lines do
		l.t = l.t + dt
		l.f.Position = l.f.Position:Lerp(UDim2.new(1, 0, 0, l.y * 19), 1 - math.exp(-14 * dt))
		local a = math.clamp((l.t - STAY + 0.6) / 0.6, 0, 1)
		l.f.TextTransparency, l.f.TextStrokeTransparency = a, 0.4 + 0.6 * a
	end
	if self.lines[#self.lines] and self.lines[#self.lines].t >= STAY then table.remove(self.lines).f:Destroy() end

	-- down on the ground
	local lies = d.me.st == S.Dead or d.me.st == S.Executed
	self.fallen.Visible = lies
	if lies then
		local stuck, help = q.breaking[mine], not d.me.fell and not d.me.executed
		local left = q.wait[you]
		local out = left == 255
		self.wait.Text = d.helped and "A FRIEND HELPS YOU UP" or out and "OUT FOR THIS ROUND" or stuck and "NO WAY BACK" or left > 0 and "BACK IN " .. left or "COMING BACK"
		self.wait.TextSize = #self.wait.Text > 14 and 22 or 32
		self.wait.TextColor3 = d.helped and C.green or stuck and C.red or C.text
		local back = self.o.mode == "Dominion"
		self.waitNote.Text = (out or stuck and not back) and (help and "Only a friend next to you can help you up" or "Nobody can help you up this time") or stuck and (help and "Your team must take a zone back, or help you up" or "Your team must take a zone back") or help and "A friend next to you can help you up sooner" or "Nobody can help you up this time"
	end
end

function Front:destroy()
	if self.o.spots then self.o.spots(nil) end
	self.f:Destroy()
end

return Front
