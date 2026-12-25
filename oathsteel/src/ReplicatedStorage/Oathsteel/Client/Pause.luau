-- OATHSTEEL menu inside a fight: bot strength, hints, the button list and the way out. Against bots the
-- fight really stops while it is open; against people it goes on.
local Ui = require(script.Parent.UiKit)
local Glyph = require(script.Parent.Glyph)
local Focus = require(script.Parent.Focus)
local Audio = require(script.Parent.AudioKit)
local Haptics = require(script.Parent.Haptics)
local new, C = Ui.new, Ui.C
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
	{ "dodge", "DODGE", "Push a side too. Into a blow it is a DEFLECT" },
	{ "full", "FULL GUARD", "Hold it: covers every side while stamina lasts" },
	{ "feint", "FEINT", "Cancels your own heavy" },
	{ "special", "SKILL", "The special move of your hero" },
	{ "wrath", "REVENGE", "When the gold shield is full: armour and strength" },
	{ "lock", "LOCK ON", "Face the enemy, or let go and run" },
	{ "sprint", "SPRINT", "Run, then attack for a charge" },
	{ "feat1", "FEATS 1 TO 4", "In Dominion: extra powers you earn with renown" },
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
		local _, w = Glyph.icon(line, b[1], g, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 39, 0.5, 0), ZIndex = z })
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

-- hooks: close(), leave(), strength(n), hints(on), change(name, value), get() -> the settings
function Pause.new(hooks)
	local layer = Ui.layer("OathPause", 12)
	layer.root.Visible = false
	local body = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = layer.root })
	local self = setmetatable({ hooks = hooks, layer = layer, root = layer.root, body = body, on = false }, Pause)
	layer.onFit = function() if self.on then self:draw() end end
	return self
end

-- info: solo (the fight is stopped), bots (their strength can change)
function Pause:open(info)
	self.info, self.on = info, true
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
	-- left column: actions; right column (or below on a narrow screen): the buttons
	local colW = wide and 360 or w - 40
	local col = new("ScrollingFrame", { Position = UDim2.fromOffset(20, 60), Size = UDim2.new(0, colW, 1, -76), BackgroundTransparency = 1, ScrollBarThickness = 4, ScrollBarImageColor3 = C.gold, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y, ZIndex = 3, Parent = box }, { Ui.list(8), Ui.pad(4, 4) })
	Ui.button({ text = "RESUME", key = "resume", primary = true, Size = UDim2.new(1, 0, 0, 50), LayoutOrder = 1, ZIndex = 4, Parent = col, onClick = function() self.hooks.close() end })
	if info.bots then
		Ui.strength(col, { get = function() return self.hooks.get().strength end, set = function(n) self.hooks.strength(n) end, order = 2, z = 4 })
	end
	Ui.stepper(col, { label = "HINTS IN THE FIGHT", key = "hints", order = 3, z = 4, value = function() return self.hooks.get().hints and "ON" or "OFF" end, nudge = function() self.hooks.hints(not self.hooks.get().hints) end })
	if Glyph.device == "pad" then
		Ui.text({ Size = UDim2.new(1, 0, 0, 26), Text = "CONTROLLER SETTINGS", FontFace = Ui.Bold, TextSize = 14, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = 4, ZIndex = 4, Parent = col })
		Pause.pad(col, { get = self.hooks.get, change = self.hooks.change, order = 5, z = 4 })
	end
	Ui.button({ text = "LEAVE THE FIGHT", key = "leave", Size = UDim2.new(1, 0, 0, 46), LayoutOrder = 30, ZIndex = 4, Parent = col, onClick = function() self.hooks.leave() end })
	if wide then
		Pause.list(box, { Position = UDim2.fromOffset(402, 58), Size = UDim2.new(1, -420, 1, -70) }, 500, math.min(42, (h - 72) / #Pause.Buttons), 4)
	else
		Pause.list(col, { LayoutOrder = 31 }, colW, 40, 4)
	end
	if self.on then Focus.restore() end
end

return Pause
