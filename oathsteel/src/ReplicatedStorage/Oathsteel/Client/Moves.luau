-- OATHSTEEL: everything a hero can do and how, read from the move tables themselves so it can never be out of
-- date; and one line of that list on the screen.
local Ui = require(script.Parent.UiKit)
local Glyph = require(script.Parent.Glyph)
local new, C = Ui.new, Ui.C
local LEFT = Enum.TextXAlignment.Left
local Moves = {}

-- the buttons of one move, or nil
local ORDER = { "light", "heavy", "special", "gb", "dodge" }
function Moves.how(h, id)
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
-- the whole list in the order it is learned: { buttons, name, move, id of the move, id of the stance }
local TAGS = { { "ub", "UNBLOCKABLE", C.orange }, { "ud", "UNDODGEABLE", C.blue }, { "ha", "HYPER ARMOUR", C.text }, { "bleed", "BLEED", C.red }, { "burn", "FIRE", C.orange }, { "down", "KNOCKDOWN", C.gold }, { "sup", "BLOCKS TOO", C.green } }
local PLAIN = { L1 = "LIGHT ATTACK", L2 = "SECOND LIGHT", L3 = "LIGHT CHAIN", H1 = "HEAVY ATTACK", H2 = "HEAVY CHAIN", H3 = "THIRD HEAVY" }
local function called(m) return m.En and m.En:upper() or PLAIN[m.id] or m.id:gsub("(%l)(%u)", "%1 %2"):upper() end
Moves.called = called
function Moves.kit(h)
	local out, M = {}, h.moves
	local function put(keys, ref)
		local stance = type(ref) == "table" and ref.stance or nil
		local m = type(ref) == "string" and M[ref] or stance and h.stances[stance]
		if m then out[#out + 1] = { keys, called(m), m, not stance and ref or nil, stance } end
	end
	local l2, h2 = M[M[h.open.light].nxt.light], M[M[h.open.heavy].nxt.heavy]
	put("{light}", h.open.light)
	put("{heavy}", h.open.heavy)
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

-- one line: the name, the buttons, what is special about it, what it does. click() may show the move
function Moves.row(parent, i, e, inner, click)
	local m = e[3]
	local box = new("TextButton", { Name = "move" .. i, Text = "", Size = UDim2.new(1, -4, 0, 46), BackgroundColor3 = C.raised, BackgroundTransparency = i % 2 == 0 and 0.7 or 0.5, LayoutOrder = i, ZIndex = 12, Parent = parent }, { Ui.corner(3) })
	box.Selectable = false
	-- the marks stand on the right of the name as long as there is room
	local x, tags = -6, 0
	for _, t in TAGS do
		local w = #t[2] * 6.6 + 10
		if m[t[1]] and -x + w < inner * 0.5 then
			Ui.text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, x, 0, 5), Size = UDim2.fromOffset(w, 15), Text = t[2], FontFace = Ui.Bold, TextSize = 9, TextColor3 = t[3], BackgroundTransparency = 0.5, BackgroundColor3 = C.black, TextWrapped = false, ZIndex = 13, Parent = box })
			x, tags = x - w - 4, tags + 1
		end
	end
	local room = inner - 16 + x
	Ui.text({ Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, x - 14, 0, 18), Text = e[2], FontFace = Ui.Bold, TextSize = math.min(14, room / (#e[2] * 0.68)), TextXAlignment = LEFT, TextWrapped = false, ZIndex = 13, Parent = box })
	-- from above some blows have a speed and a strength of their own: both are told
	local function both(a, b, unit)
		a, b = math.floor(a + 0.5), math.floor((b or a) + 0.5)
		return (a == b and tostring(a) or math.min(a, b) .. "-" .. math.max(a, b)) .. unit
	end
	local wide = inner >= 420
	local hurt = m.d and m.d > 0 and both(m.d, m.top and m.top.d, " DAMAGE") or nil
	local fast = wide and m.t and both(m.t * 1000, m.top and m.top.t * 1000, " MS") or nil
	local room2 = (hurt and 96 or 12) + (fast and 78 or 0)
	local line = Glyph.text(e[1])
	local plain = line:gsub("<[^>]+>", "")
	Ui.text({ Position = UDim2.fromOffset(10, 23), Size = UDim2.new(1, -room2 - 8, 0, 18), Text = line, RichText = true, TextSize = math.min(12, (inner - room2 - 12) / (#plain * 0.62)), TextColor3 = C.dim, TextXAlignment = LEFT, TextWrapped = false, ZIndex = 13, Parent = box })
	if hurt then Ui.text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 23), Size = UDim2.fromOffset(86, 18), Text = hurt, FontFace = Ui.Bold, TextSize = 11, TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false, ZIndex = 13, Parent = box }) end
	if fast then Ui.text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, hurt and -96 or -8, 0, 23), Size = UDim2.fromOffset(74, 18), Text = fast, FontFace = Ui.Bold, TextSize = 11, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false, ZIndex = 13, Parent = box }) end
	if click then
		box.Activated:Connect(click)
		Ui.track(box, { click = click, key = "move" .. i })
	end
	return box
end

return Moves
