-- OATHSTEEL menu inside a fight: bot strength, hints, the button list and the way out. Against bots the
-- fight really stops while it is open; against people it goes on.
local Ui = require(script.Parent.UiKit)
local Glyph = require(script.Parent.Glyph)
local Focus = require(script.Parent.Focus)
local Audio = require(script.Parent.AudioKit)
local Haptics = require(script.Parent.Haptics)
local Practice = require(script.Parent.Parent.Shared.Practice)
local Heroes = require(script.Parent.Parent.Shared.Heroes)
local new, C = Ui.new, Ui.C
local function rgb(h)
	for _, f in Heroes.Factions do if f.id == h.faction then return Color3.fromRGB(table.unpack(f.color)) end end
	return C.gold
end
local Pause = {}
Pause.__index = Pause

-- action, what it is, when to use it; the same list is the first page of HOW TO PLAY
Pause.Buttons = {
	{ "guard", "GUARD SIDE", "Point it at the red side to block" },
	{ "light", "LIGHT ATTACK", "Fast, little damage" },
	{ "heavy", "HEAVY ATTACK", "Slow, strong. On a white flash it PARRIES" },
	{ "fire", "FIRE STRIKE", "A light, then at once a heavy: it burns and cannot be blocked" },
	{ "zone", "ZONE ATTACK", "Hits everybody around you, costs much stamina" },
	{ "gb", "GUARDBREAK", "Beats a guard. Press it again to throw, or to escape one" },
	{ "bash", "BASH", "A shove that stops them. No guard holds it" },
	{ "dodge", "DODGE", "Into a blow it is a DEFLECT. Twice backwards: ROLL" },
	{ "full", "FULL GUARD", "Hold it: covers every side while stamina lasts" },
	{ "feint", "FEINT", "Cancels your own heavy" },
	{ "special", "SKILL", "The special move of your hero" },
	{ "wrath", "REVENGE", "Outnumbered, with the gold shield full: strike back" },
	{ "lock", "LOCK ON", "Face the enemy, or let go and run" },
	{ "sprint", "SPRINT", "Run, then attack for a charge" },
	{ "feat1", "FEATS 1 TO 4", "In 4 against 4: extra powers you earn with renown" },
}

-- a table of buttons with their meaning; cols = 1 or 2. Returns its height
function Pause.list(parent, props, wide, h, z)
	local cols = wide >= 620 and 2 or 1
	local rows = math.ceil(#Pause.Buttons / cols)
	local f = new("Frame", { Name = "Buttons", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, rows * h), ZIndex = z, Parent = parent })
	for k, v in props or {} do f[k] = v end
	for i, b in Pause.Buttons do
		local col, row = (i - 1) // rows, (i - 1) % rows
		local line = new("Frame", { BackgroundTransparency = 1, Position = UDim2.new(col / cols, 0, 0, row * h), Size = UDim2.new(1 / cols, -10, 0, h), ZIndex = z, Parent = f })
		local g = math.min(30, h - 8)
		local sign, w = Glyph.icon(line, b[1], g, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 39, 0.5, 0), ZIndex = z })
		if w > 76 then sign.Position = UDim2.new(0, w / 2 + 1, 0.5, 0) end -- two buttons side by side
		local x = math.max(84, w + 10)
		Ui.text({ Position = UDim2.fromOffset(x, h / 2 - 17), Size = UDim2.new(1, -x, 0, 18), Text = b[2], FontFace = Ui.Bold, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, ZIndex = z, Parent = line })
		Ui.text({ Position = UDim2.fromOffset(x, h / 2), Size = UDim2.new(1, -x, 0, 17), Text = b[3], TextSize = 12, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = z, Parent = line })
	end
	return rows * h
end

local LOCK, PADS, SHAKE = { "Hold", "Toggle", "Always" }, { "Auto", "PlayStation", "Xbox" }, { 1, 0.5, 0 }
-- The rows of CONTROLLER SETTINGS, the same in the main menu and in the menu of a fight.
-- o: get() -> settings, change(name, value), redraw() after the button signs changed, order, z,
-- all (also show what every button does), wide
function Pause.pad(parent, o)
	local n = o.order
	local function row(label, key, value, nudge, share)
		Ui.stepper(parent, { label = label, order = n, key = "pad" .. key, z = o.z, value = function() return value(o.get()[key]) end, share = share and function() return share(o.get()[key]) end, nudge = function(d)
			Audio.ui("click")
			o.change(key, nudge(o.get()[key], d))
		end })
		n = n + 1
	end
	local function step(v, d, by, lo, hi) return math.clamp(math.round((v + d * by) * 100) / 100, lo, hi) end
	local function turn(list, v, d) return list[((table.find(list, v) or 1) - 1 + d) % #list + 1] end
	local function percent(v) return math.round(v * 100) .. "%" end
	row("GUARD STICK DEADZONE", "dead", percent, function(v, d) return step(v, d, 0.05, 0.05, 0.5) end, function(v) return (v - 0.05) / 0.45 end)
	row("GUARD STICK SENSITIVITY", "swift", percent, function(v, d) return step(v, d, 0.25, 0.5, 2) end, function(v) return (v - 0.5) / 1.5 end)
	row("LOCK-ON", "lock", function(v) return v == "Toggle" and "TOGGLE" or v == "Always" and "ALWAYS ON" or "HOLD" end, function(v, d) return turn(LOCK, v, d) end)
	row("VIBRATION", "rumble", function(v) return v <= 0.1 and "OFF" or v < 0.8 and "SOFT" or "ON" end, function(v, d)
		local to = turn(SHAKE, v <= 0.1 and 0 or v < 0.8 and 0.5 or 1, d)
		task.defer(function() Haptics.play("big") end) -- the hands feel what was chosen
		return to
	end)
	row("BUTTON SIGNS", "icons", function(v) return v:upper() end, function(v, d)
		if o.redraw then task.defer(o.redraw) end
		return turn(PADS, v, d)
	end)
	if o.all then
		-- what every button does, drawn for a pad even while the player holds something else
		local now = Glyph.device
		Glyph.device = "pad"
		pcall(Pause.list, parent, { LayoutOrder = n }, o.wide, 42, o.z + 1)
		Glyph.device = now
	end
end

-- The rows that say what the partner in the training arena does, the same in the menu and in the fight.
-- o: rules (changed in place), changed(), redraw(), dial(order), order, z, inner (how wide a line is)
function Pause.arena(parent, o)
	local r, n = o.rules, o.order
	local function done(again)
		Audio.ui("click")
		if o.changed then o.changed() end
		if again and o.redraw then task.defer(o.redraw) end
	end
	local function note(list, id)
		local _, x = Practice.find(list, id)
		return x.note
	end
	for _, row in Practice.Rows do
		local key, list = row[1], row[3]
		if r.act ~= "fight" or key == "act" then
			if not (key == "pace" and r.act == "stand") then
				Ui.stepper(parent, { label = row[2], order = n, key = "arena" .. key, z = o.z, split = 0.36, inner = o.inner, value = function() local _, x = Practice.find(list, r[key]) return x.En end, nudge = function(d)
					Practice.turn(r, key, d)
					done(true)
				end })
				n = n + 1
			end
			if key == "act" or key == "guard" then
				Ui.text({ Size = UDim2.new(1, 0, 0, 16), Text = note(list, r[key]) .. ".", TextSize = 12, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, LayoutOrder = n, ZIndex = o.z, Parent = parent })
				n = n + 1
			end
		end
	end
	if r.act == "fight" and o.dial then
		o.dial(n)
		n = n + 1
	end
	for _, s in Practice.Switches do
		Ui.stepper(parent, { label = s[2], order = n, key = "arena" .. s[1], z = o.z, value = function() return r[s[1]] and "ON" or "OFF" end, nudge = function()
			r[s[1]] = not r[s[1]]
			done()
		end })
		n = n + 1
	end
end

-- hooks: close(), leave(), strength(n), hints(on), change(name, value), get() -> the settings
function Pause.new(hooks)
	local layer = Ui.layer("OathPause", 12)
	layer.root.Visible = false
	local body = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = layer.root })
	local self = setmetatable({ hooks = hooks, layer = layer, root = layer.root, body = body, on = false }, Pause)
	layer.onFit = function() if self.on then self:draw() end end
	return self
end

-- info: solo (the fight is stopped), bots (their strength can change), arena ({ rules, hero, foe }: the training)
function Pause:open(info)
	self.info, self.on, self.choose = info, true, nil
	self.root.Visible = true
	self:draw()
	Focus.push(self.root, "resume")
end
function Pause:close()
	if not self.on then return end
	self.on = false
	self.root.Visible = false
	Focus.pop(self.root)
	self.body:ClearAllChildren()
end

function Pause:draw()
	local root, L, info = self.body, self.layer, self.info
	root:ClearAllChildren()
	local wide = L.w >= 980
	new("TextButton", { Text = "", Position = UDim2.fromOffset(-20, -20), Size = UDim2.new(1, 40, 1, 40), BackgroundColor3 = C.black, BackgroundTransparency = 0.35, Active = true, Parent = root }).Selectable = false
	local w, h = math.min(wide and 940 or 640, L.w - 24), math.min(wide and 580 or 640, L.h - 20)
	local box = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(w, h), BackgroundColor3 = C.panel, BackgroundTransparency = 0.04, ZIndex = 2, Parent = root }, { Ui.corner(6), Ui.stroke(C.gold, 1.5, 0.3) })
	-- on a small screen the box reaches the corner where Roblox keeps its own buttons
	local x = math.max(22, (L.h - h) / 2 + 12 < L.top and L.left + 12 - (L.w - w) / 2 or 0)
	Ui.text({ Position = UDim2.fromOffset(x, 12), Size = UDim2.new(1, -x - 22, 0, 40), Text = info.solo and "PAUSED" or "MENU", FontFace = Ui.Title, TextSize = 34, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3, Parent = box })
	if not info.solo then Ui.text({ Position = UDim2.fromOffset(x + 98, 20), Size = UDim2.new(1, -x - 118, 0, 26), Text = "The fight goes on!", TextSize = 15, TextColor3 = C.orange, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3, Parent = box }) end
	if self.choose then return self:heroes(box, w, h) end
	-- left column: actions; right column (or below on a narrow screen): the buttons
	local colW = wide and 360 or w - 40
	local col = new("ScrollingFrame", { Position = UDim2.fromOffset(20, 60), Size = UDim2.new(0, colW, 1, -76), BackgroundTransparency = 1, ScrollBarThickness = 4, ScrollBarImageColor3 = C.gold, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y, ZIndex = 3, Parent = box }, { Ui.list(8), Ui.pad(4, 4) })
	Ui.button({ text = "RESUME", key = "resume", primary = true, Size = UDim2.new(1, 0, 0, 50), LayoutOrder = 1, ZIndex = 4, Parent = col, onClick = function() self.hooks.close() end })
	local arena = info.arena
	if arena then
		for i, k in { "hero", "foe" } do
			local who = Heroes.ById[arena[k]]
			local b = Ui.button({ text = who.En, sub = i == 1 and "YOUR HERO: PRESS TO CHANGE" or "OPPONENT: PRESS TO CHANGE", key = "swap" .. k, small = true, Size = UDim2.new(1, 0, 0, 50), LayoutOrder = 1 + i, ZIndex = 4, Parent = col, onClick = function()
				Audio.ui("click")
				self.choose, self.nation = k, who.faction
				self:draw()
			end })
			b:SetAttribute("Rest", rgb(who):Lerp(C.ink, 0.6))
			b.BackgroundColor3 = b:GetAttribute("Rest")
		end
		Ui.button({ text = "BACK TO START", key = "again", small = true, Size = UDim2.new(1, 0, 0, 38), LayoutOrder = 4, ZIndex = 4, Parent = col, onClick = function() self.hooks.again() self.hooks.close() end })
		Pause.arena(col, { rules = arena.rules, order = 5, z = 4, inner = colW - 8, changed = function() self.hooks.rules(arena.rules) end, redraw = function() if self.on then self:draw() end end, dial = function(n)
			Ui.strength(col, { get = function() return self.hooks.get().strength end, set = function(v) self.hooks.strength(v) end, order = n, z = 4 })
		end })
	end
	if info.bots then
		Ui.strength(col, { get = function() return self.hooks.get().strength end, set = function(n) self.hooks.strength(n) end, order = 2, z = 4 })
	end
	Ui.stepper(col, { label = "HINTS IN THE FIGHT", key = "hints", order = 23, z = 4, value = function() return self.hooks.get().hints and "ON" or "OFF" end, nudge = function() self.hooks.hints(not self.hooks.get().hints) end })
	if Glyph.device == "pad" then
		Ui.text({ Size = UDim2.new(1, 0, 0, 26), Text = "CONTROLLER SETTINGS", FontFace = Ui.Bold, TextSize = 14, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 24, ZIndex = 4, Parent = col })
		Pause.pad(col, { get = self.hooks.get, change = self.hooks.change, order = 25, z = 4 })
	end
	Ui.button({ text = arena and "LEAVE THE TRAINING" or "LEAVE THE FIGHT", key = "leave", Size = UDim2.new(1, 0, 0, 46), LayoutOrder = 40, ZIndex = 4, Parent = col, onClick = function() self.hooks.leave() end })
	if wide then
		-- a low screen shows the list at a size that can be read, and lets the thumb move it
		local each = math.min(42, (h - 72) / #Pause.Buttons)
		local place = { Position = UDim2.fromOffset(402, 58), Size = UDim2.new(1, -420, 1, -70) }
		if each >= 32 then Pause.list(box, place, 500, each, 4)
		else
			local roll = new("ScrollingFrame", { BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = C.gold, CanvasSize = UDim2.fromOffset(0, #Pause.Buttons * 38), Selectable = false, ZIndex = 4, Parent = box })
			roll.Position, roll.Size = place.Position, place.Size
			Pause.list(roll, nil, 500, 38, 4)
		end
	else
		Pause.list(col, { LayoutOrder = 41 }, colW, 40, 4)
	end
	if self.on then Focus.restore() end
end

-- another hero for one side of the training, without leaving it
function Pause:heroes(box, w, h)
	local arena, who = self.info.arena, self.choose
	local small = w < 600
	Ui.text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 20), Size = UDim2.new(0.6, 0, 0, 26), Text = who == "foe" and "CHOOSE YOUR OPPONENT" or "CHOOSE YOUR HERO", FontFace = Ui.Bold, TextSize = small and 14 or 17, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false, ZIndex = 4, Parent = box })
	local tw = (w - 40 - 4 * 6) / 5
	for i, f in Heroes.Factions do
		local tone = Color3.fromRGB(table.unpack(f.color))
		local b = Ui.button({ text = f.id:upper(), key = "nation" .. f.id, small = true, Position = UDim2.fromOffset(20 + (i - 1) * (tw + 6), 62), Size = UDim2.fromOffset(tw, 60), ZIndex = 4, Parent = box, onClick = function()
			Audio.ui("page")
			self.nation = f.id
			self:draw()
		end })
		b.Main.Position, b.Main.Size, b.Main.TextSize = UDim2.new(0, 2, 1, -23), UDim2.new(1, -4, 0, 20), small and 11 or 13
		Ui.emblem(b, f.id, 28, tone:Lerp(C.white, 0.25), { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 7), ZIndex = 6 })
		Ui.mark(b, self.nation == f.id, tone)
	end
	local gh = math.min(140, (h - 62 - 70 - 64 - 24) / 2)
	for i, o in Heroes.ofFaction(self.nation) do
		local x, y = (i - 1) % 2, (i - 1) // 2
		local b = Ui.button({ text = o.En, sub = o.person, key = "swap" .. o.id, Position = UDim2.new(x * 0.5, x == 0 and 20 or 4, 0, 132 + y * (gh + 8)), Size = UDim2.new(0.5, -24, 0, gh), ZIndex = 4, Parent = box, onClick = function()
			Audio.ui("go")
			self.hooks.swap(who, o.id)
		end })
		b.Main.TextSize = math.min(18, (w / 2 - 40) / (#o.En * 0.7))
		Ui.mark(b, arena[who] == o.id, rgb(o))
	end
	Ui.button({ text = "BACK", key = "swapBack", Position = UDim2.new(0, 20, 1, -62), Size = UDim2.new(1, -40, 0, 46), ZIndex = 4, Parent = box, onClick = function()
		Audio.ui("click")
		self.choose = nil
		self:draw()
	end })
	Focus.restore("swap" .. arena[who])
end
-- circle: out of the hero list first, then out of the menu
function Pause:back()
	if not self.choose then return false end
	self.choose = nil
	self:draw()
	return true
end

return Pause
