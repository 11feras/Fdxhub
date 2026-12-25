-- OATHSTEEL button prompts. The game talks about actions ("heavy", "guard"...); this module turns an
-- action into the button of whatever the player is holding: PlayStation, Xbox, keyboard or touch.
local UserInputService = game:GetService("UserInputService")
local Ui = require(script.Parent.UiKit)
local new, C = Ui.new, Ui.C
local Glyph = { device = "keys", style = "Auto" }

local rgb = Color3.fromRGB
local WAYS = { "LEFT", "UP", "RIGHT", "DOWN" } -- the four feats, clockwise on the directional buttons
local PINK, SKY, ROSE, MINT, GREY = rgb(226, 148, 208), rgb(132, 178, 240), rgb(246, 112, 110), rgb(92, 214, 172), rgb(206, 208, 216)
-- shape, name, colour, sign. Shapes: cross, ring, box, tri, stick (5th: 1 pushed up, -1 pulled down), dpad,
-- pill (text on a rounded bar), key, pair (the two actions named in the 4th, side by side; 5th: the sign between)
local PS = {
	move = { "stick", "LEFT STICK", GREY, "L" }, guard = { "stick", "RIGHT STICK", GREY, "R" }, look = { "stick", "RIGHT STICK", GREY, "R" },
	light = { "pill", "R1", GREY }, heavy = { "pill", "R2", GREY }, gb = { "box", "SQUARE", PINK }, dodge = { "cross", "CROSS", SKY },
	feint = { "ring", "CIRCLE", ROSE }, special = { "pill", "L1", GREY }, wrath = { "tri", "TRIANGLE", MINT }, lock = { "pill", "L2", GREY },
	sprint = { "stick", "L3", GREY, "L3" }, target = { "stick", "R3", GREY, "R3" }, menu = { "pill", "SHARE", GREY },
	pick = { "cross", "CROSS", SKY }, back = { "ring", "CIRCLE", ROSE }, prev = { "pill", "L1", GREY }, next = { "pill", "R1", GREY },
	fire = { "pair", "R1, THEN R2", C.orange, { "light", "heavy" }, ">" }, up = { "stick", "LEFT STICK UP", GREY, "L", 1 }, full = { "stick", "RIGHT STICK DOWN", GREY, "R", -1 },
	zone = { "pair", "R1 + R2, OR L1 + R1", GREY, { "light", "heavy" } }, bash = { "pair", "LEFT STICK UP + SQUARE", PINK, { "up", "gb" } },
}
local XBOX = {
	move = PS.move, guard = PS.guard, look = PS.look, sprint = { "stick", "LEFT STICK CLICK", GREY, "LS" }, target = { "stick", "RIGHT STICK CLICK", GREY, "RS" },
	light = { "pill", "RB", GREY }, heavy = { "pill", "RT", GREY }, gb = { "letter", "X", SKY }, dodge = { "letter", "A", MINT },
	feint = { "letter", "B", ROSE }, special = { "pill", "LB", GREY }, wrath = { "letter", "Y", rgb(240, 200, 90) }, lock = { "pill", "LT", GREY },
	menu = { "pill", "VIEW", GREY }, pick = { "letter", "A", MINT }, back = { "letter", "B", ROSE }, prev = { "pill", "LB", GREY }, next = { "pill", "RB", GREY },
	fire = { "pair", "RB, THEN RT", C.orange, { "light", "heavy" }, ">" }, up = PS.up, full = PS.full, zone = { "pair", "RB + RT, OR LB + RB", GREY, { "light", "heavy" } }, bash = { "pair", "LEFT STICK UP + X", SKY, { "up", "gb" } },
}
local KEYS = {
	move = { "key", "WASD", GREY }, guard = { "key", "MOUSE", GREY }, look = { "key", "MOUSE", GREY }, light = { "key", "LEFT CLICK", GREY, "LMB" }, heavy = { "key", "RIGHT CLICK", GREY, "RMB" },
	gb = { "key", "E", GREY }, dodge = { "key", "SPACE", GREY }, feint = { "key", "Q", GREY }, special = { "key", "F", GREY }, wrath = { "key", "R", GREY },
	lock = { "key", "TAB", GREY }, target = { "key", "T", GREY }, sprint = { "key", "SHIFT", GREY }, menu = { "key", "M", GREY }, pick = { "key", "ENTER", GREY }, back = { "key", "BACKSPACE", GREY },
	prev = { "key", "Z", GREY }, next = { "key", "C", GREY },
	fire = { "pair", "LEFT CLICK, THEN RIGHT CLICK", C.orange, { "light", "heavy" }, ">" }, full = { "key", "C", GREY }, zone = { "key", "Z", GREY }, bash = { "pair", "SPACE FORWARD, THEN E", GREY, { "dodge", "gb" } },
}
local TOUCH = {
	move = { "word", "THE LEFT STICK", GREY, "STICK" }, guard = { "word", "THE GUARD PAD", C.gold, "GUARD" }, look = { "word", "A DRAG", GREY, "DRAG" }, light = { "word", "LIGHT", GREY }, heavy = { "word", "HEAVY", C.red },
	gb = { "word", "BREAK", C.orange }, dodge = { "word", "DODGE", C.blue }, feint = { "word", "FEINT", GREY }, special = { "word", "SKILL", C.gold }, wrath = { "word", "REVENGE", C.gold },
	lock = { "word", "LOCK", C.green }, target = { "word", "LOCK", C.green }, sprint = { "word", "PUSH THE STICK FAR", GREY, "PUSH" }, menu = { "word", "MENU", GREY },
	fire = { "pair", "LIGHT, THEN HEAVY", C.orange, { "light", "heavy" }, ">" }, full = { "word", "THE GUARD PAD, PULLED DOWN", C.gold, "FULL" }, zone = { "word", "ZONE", C.red }, bash = { "pair", "DODGE FORWARD, THEN BREAK", C.orange, { "dodge", "gb" } },
}

for i, w in WAYS do
	PS["feat" .. i] = { "dpad", "D-PAD " .. w, GREY, i }
	XBOX["feat" .. i] = PS["feat" .. i]
	KEYS["feat" .. i] = { "key", tostring(i), GREY }
	TOUCH["feat" .. i] = { "word", "FEAT " .. i, C.gold }
end

-- PlayStation or Xbox signs? The engine calls the lower button "Cross" on a PlayStation pad and the left
-- shoulder "LB" on an Xbox pad. A pad it does not know answers with neither: on a phone that is nearly always
-- a DualShock or DualSense, elsewhere an Xbox-like one. The player can also choose in CONTROLLER SETTINGS.
local function called(key, word)
	local ok, name = pcall(function() return UserInputService:GetStringForKeyCode(Enum.KeyCode[key]) end)
	return ok and type(name) == "string" and name:find(word) ~= nil
end
function Glyph.pad()
	if Glyph.style ~= "Auto" then return Glyph.style end
	if called("ButtonA", "Cross") or called("ButtonX", "Square") then return "PlayStation" end
	if called("ButtonL1", "LB") or called("ButtonR1", "RB") then return "Xbox" end
	return UserInputService.TouchEnabled and "PlayStation" or "Xbox"
end
function Glyph.map()
	if Glyph.device == "touch" then return TOUCH end
	if Glyph.device == "pad" then return Glyph.pad() == "Xbox" and XBOX or PS end
	return KEYS
end
function Glyph.name(action)
	local g = Glyph.map()[action]
	return g and g[2] or action:upper()
end
local function hex(c) return ("#%02x%02x%02x"):format(math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255)) end
-- "Press {heavy} now" becomes rich text with the right button name
function Glyph.text(s)
	return (s:gsub("{(%w+)}", function(a)
		local g = Glyph.map()[a]
		if not g then return a:upper() end
		return '<b><font color="' .. hex(g[3]) .. '">' .. g[2] .. "</font></b>"
	end))
end

local function bar(parent, x1, y1, x2, y2, w, color, z) -- a stroke between two points of a unit square
	local dx, dy = x2 - x1, y2 - y1
	return new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2), Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) + w, w), Rotation = math.deg(math.atan2(dy, dx)), BackgroundColor3 = color, ZIndex = z, Parent = parent }, { Ui.corner(w / 2) })
end
-- draws the button for an action; h is its height in layout units. Returns the frame and its width.
function Glyph.icon(parent, action, h, props)
	local g = Glyph.map()[action] or { "word", action:upper(), GREY }
	if g[1] == "pair" then
		local f = new("Frame", { Name = "Glyph", BackgroundTransparency = 1, Parent = parent })
		for k, v in props or {} do f[k] = v end
		local s = h * 0.86
		local _, a = Glyph.icon(f, g[4][1], s, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5), ZIndex = f.ZIndex })
		Ui.text({ Position = UDim2.fromOffset(a, 0), Size = UDim2.new(0, h * 0.4, 1, 0), Text = g[5] or "+", FontFace = Ui.Bold, TextSize = h * 0.5, TextWrapped = false, ZIndex = f.ZIndex, Parent = f })
		local _, b = Glyph.icon(f, g[4][2], s, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, a + h * 0.4, 0.5, 0), ZIndex = f.ZIndex })
		f.Size = UDim2.fromOffset(a + b + h * 0.4, h)
		return f, a + b + h * 0.4
	end
	local kind, label, color = g[1], tostring(g[4] or g[2]), g[3]
	local round = kind == "cross" or kind == "ring" or kind == "box" or kind == "tri" or kind == "letter" or kind == "stick" or kind == "dpad"
	local size = h * 0.42
	local w = round and h or math.max(h * 1.25, #label * size * 0.74 + h * 0.5)
	local f = new("Frame", { Name = "Glyph", Size = UDim2.fromOffset(w, h), BackgroundColor3 = rgb(26, 24, 28), BackgroundTransparency = 0.05, Parent = parent })
	for k, v in props or {} do f[k] = v end
	local z = f.ZIndex + 1
	Ui.corner(round and h / 2 or kind == "pill" and h * 0.34 or h * 0.18).Parent = f
	Ui.stroke(kind == "word" and color or rgb(118, 112, 110), math.max(1, h * 0.045), 0.1).Parent = f
	local m, r, t = h / 2, h * 0.2, math.max(1.5, h * 0.075)
	if kind == "cross" then
		bar(f, m - r, m - r, m + r, m + r, t, color, z) bar(f, m - r, m + r, m + r, m - r, t, color, z)
	elseif kind == "ring" or kind == "box" then
		local s = kind == "ring" and r * 2.35 or r * 2.05
		new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(s, s), BackgroundTransparency = 1, ZIndex = z, Parent = f }, { Ui.corner(kind == "ring" and s / 2 or 1), Ui.stroke(color, t, 0) })
	elseif kind == "tri" then
		local a, b, c = { m, m - r * 1.25 }, { m - r * 1.2, m + r * 0.85 }, { m + r * 1.2, m + r * 0.85 }
		bar(f, a[1], a[2], b[1], b[2], t, color, z) bar(f, b[1], b[2], c[1], c[2], t, color, z) bar(f, c[1], c[2], a[1], a[2], t, color, z)
	elseif kind == "dpad" then
		-- the cross of directional buttons with one arm lit
		for i = 1, 4 do
			local x, y = i == 1 and -1 or i == 3 and 1 or 0, i == 2 and -1 or i == 4 and 1 or 0
			local a, b = h * 0.24, h * 0.2
			new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, x * h * 0.21, 0.5, y * h * 0.21), Size = UDim2.fromOffset(y == 0 and a or b, y == 0 and b or a), BackgroundColor3 = i == g[4] and C.gold or rgb(96, 92, 96), ZIndex = z, Parent = f }, { Ui.corner(2) })
		end
	else
		if kind == "stick" then new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.68, 0.68), BackgroundColor3 = rgb(62, 58, 62), ZIndex = z, Parent = f }, { Ui.corner(h / 2) }) end
		if g[5] then
			-- the way the stick is pushed: an arrow head on its rim
			local y, tip = m - g[5] * h * 0.27, m - g[5] * h * 0.44
			bar(f, m - r, y, m, tip, t * 1.2, C.gold, z + 2) bar(f, m + r, y, m, tip, t * 1.2, C.gold, z + 2)
		end
		Ui.text({ Size = UDim2.fromScale(1, 1), Text = label, FontFace = Ui.Bold, TextSize = kind == "letter" and h * 0.54 or size, TextColor3 = color, TextWrapped = false, ZIndex = z + 1, Parent = f })
	end
	return f, w
end
-- a button and what it does, side by side; returns the frame and its width
function Glyph.item(parent, action, label, h, props)
	local f = new("Frame", { Name = action, BackgroundTransparency = 1, Parent = parent })
	for k, v in props or {} do f[k] = v end
	local _, w = Glyph.icon(f, action, h, { ZIndex = f.ZIndex })
	local size = math.max(12, h * 0.52)
	local tw = #label * size * 0.68 + 6
	Ui.text({ Position = UDim2.fromOffset(w + 6, 0), Size = UDim2.fromOffset(tw, h), Text = label, FontFace = Ui.Bold, TextSize = size, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, TextStrokeTransparency = 0.6, ZIndex = f.ZIndex, Parent = f })
	f.Size = UDim2.fromOffset(w + 6 + tw, h)
	return f, w + 6 + tw
end

return Glyph
