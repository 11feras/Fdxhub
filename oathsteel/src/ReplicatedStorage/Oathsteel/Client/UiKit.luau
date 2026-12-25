-- OATHSTEEL interface kit: one palette, one scale rule, a few building blocks.
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local Emblems = require(script.Parent.Parent.Shared.Emblems)
local Config = require(script.Parent.Parent.Shared.Config)
local Ui = {}

Ui.C = {
	ink = Color3.fromRGB(14, 12, 13), panel = Color3.fromRGB(24, 21, 22), raised = Color3.fromRGB(40, 35, 35), line = Color3.fromRGB(92, 78, 64),
	text = Color3.fromRGB(240, 232, 220), dim = Color3.fromRGB(176, 164, 150), gold = Color3.fromRGB(226, 172, 92), red = Color3.fromRGB(222, 62, 44),
	orange = Color3.fromRGB(255, 140, 36), blue = Color3.fromRGB(116, 176, 224), green = Color3.fromRGB(116, 190, 120), white = Color3.new(1, 1, 1), black = Color3.new(),
}
Ui.Title = Font.fromEnum(Enum.Font.Garamond)
Ui.Title.Bold = true
Ui.Body = Font.fromEnum(Enum.Font.GothamMedium)
Ui.Bold = Font.fromEnum(Enum.Font.GothamBold)
Ui.touch = false -- a small screen held in the hands: larger layout units
Ui.items = {} -- every button that can be chosen: gui -> { click, key, adjust, off }

function Ui.new(class, props, kids)
	local i = Instance.new(class)
	if i:IsA("GuiObject") then i.BorderSizePixel = 0 end
	if i:IsA("GuiButton") then i.AutoButtonColor = false end
	local parent
	for k, v in props or {} do
		if k == "Parent" then parent = v else i[k] = v end
	end
	for _, c in kids or {} do c.Parent = i end
	if parent then i.Parent = parent end
	return i
end
local new = Ui.new

function Ui.corner(r) return new("UICorner", { CornerRadius = UDim.new(0, r or 4) }) end
function Ui.stroke(color, t, a) return new("UIStroke", { Color = color or Ui.C.line, Thickness = t or 1, Transparency = a or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }) end
function Ui.pad(x, y) return new("UIPadding", { PaddingLeft = UDim.new(0, x), PaddingRight = UDim.new(0, x), PaddingTop = UDim.new(0, y or x), PaddingBottom = UDim.new(0, y or x) }) end
function Ui.list(gap, horizontal, align)
	return new("UIListLayout", { Padding = UDim.new(0, gap or 8), FillDirection = horizontal and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = align or Enum.HorizontalAlignment.Left })
end

function Ui.text(props)
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.TextColor3 = props.TextColor3 or Ui.C.text
	props.FontFace = props.FontFace or Ui.Body
	props.TextSize = props.TextSize or 18
	if props.TextWrapped == nil then props.TextWrapped = true end
	props.TextDirection = Enum.TextDirection.Auto
	return new("TextLabel", props)
end

-- The host decides where a layer is mounted; tests replace it with a surface in the 3D view.
function Ui.host(name, order)
	local g = new("ScreenGui", { Name = name, DisplayOrder = order, ResetOnSpawn = false, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets })
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
	pcall(function() pg.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor end)
	g.Parent = pg
	return g
end

-- One rule for every screen: a desktop shows at least 1180 x 720 layout units; a phone or a tablet at
-- least 700 x 470, so text and buttons keep a readable size on wide phones and on square foldables.
-- A television is watched from far away, so a console gets larger units too.
local okTen, ten = pcall(function() return GuiService:IsTenFootInterface() end)
Ui.far = okTen and ten == true
function Ui.fit(w, h)
	if Ui.touch then return math.min(h / 470, w / 700) end
	return Ui.far and math.min(h / 640, w / 1138) or math.min(h / 720, w / 1180)
end
function Ui.layer(name, order)
	local gui = Ui.host(name, order)
	local scale = new("UIScale", {})
	local root = new("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui }, { scale })
	local layer = { gui = gui, root = root, scale = scale, w = 1280, h = 720, top = 0, left = 0 }
	local function fit()
		local v = gui.AbsoluteSize
		if v.X < 10 or v.Y < 10 then return end
		local s = Ui.fit(v.X, v.Y)
		scale.Scale = s
		root.Size = UDim2.fromScale(1 / s, 1 / s)
		layer.w, layer.h = v.X / s, v.Y / s
		-- height of the Roblox top bar in layout units; nothing important sits under it
		layer.top = math.max(0, GuiService:GetGuiInset().Y) / s
		-- and how far the Roblox buttons reach in from the left there
		local ok, free = pcall(function() return GuiService.TopbarInset.Min.X end)
		layer.left = layer.top > 0 and (ok and free > 0 and free or 116) / s or 0
		if layer.onFit then layer.onFit(layer) end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	return layer
end

function Ui.tween(i, t, goal, style)
	local tw = TweenService:Create(i, TweenInfo.new(t, style or Enum.EasingStyle.Quad), goal)
	tw:Play()
	return tw
end

-- props: text, sub (a small second line), primary, small, onClick, key (its name for the menu focus),
-- adjust (called with -1 or 1 by left and right), plain (never takes the menu focus), plus any
-- TextButton property
function Ui.button(props)
	local C = Ui.C
	local click, text, sub, primary, small, key, adjust, plain = props.onClick, props.text, props.sub, props.primary, props.small, props.key, props.adjust, props.plain
	for _, k in { "onClick", "text", "sub", "primary", "small", "key", "adjust", "plain" } do props[k] = nil end
	props.Text = ""
	props.BackgroundColor3 = props.BackgroundColor3 or (primary and C.gold or C.raised)
	props.BackgroundTransparency = props.BackgroundTransparency or (primary and 0 or 0.15)
	local b = new("TextButton", props, { Ui.corner(3), Ui.stroke(primary and C.gold or C.line, 1, 0.2) })
	b.Selectable = false -- our own focus moves between buttons
	local col = primary and C.ink or C.text
	Ui.text({ Name = "Main", Size = sub and UDim2.new(1, -12, 0.56, 0) or UDim2.new(1, -10, 1, 0), Position = sub and UDim2.new(0, 6, 0.08, 0) or UDim2.fromOffset(5, 0), Text = text or "", FontFace = Ui.Bold, TextSize = small and 15 or 20, TextColor3 = col, Parent = b })
	if sub then Ui.text({ Name = "Sub", Size = UDim2.new(1, -12, 0.34, 0), Position = UDim2.new(0, 6, 0.59, 0), Text = sub, TextSize = small and 11 or 13, TextColor3 = primary and C.ink or C.dim, Parent = b }) end
	for _, t in b:GetChildren() do if t:IsA("TextLabel") then t.ZIndex = b.ZIndex + 1 end end
	local rest = b.BackgroundColor3
	b.MouseButton1Down:Connect(function() b.BackgroundColor3 = (b:GetAttribute("Rest") or rest):Lerp(C.white, 0.34) end)
	b.MouseButton1Up:Connect(function() Ui.tween(b, 0.22, { BackgroundColor3 = b:GetAttribute("Rest") or rest }) end)
	b.MouseEnter:Connect(function() if b.Active then if Ui.onHover and not Ui.touch then Ui.onHover() end Ui.tween(b, 0.12, { BackgroundColor3 = (b:GetAttribute("Rest") or rest):Lerp(C.white, 0.14) }) end end)
	b.MouseLeave:Connect(function() Ui.tween(b, 0.18, { BackgroundColor3 = b:GetAttribute("Rest") or rest }) end)
	if click then b.Activated:Connect(function() click(b) end) end
	if not plain then Ui.track(b, { click = click, key = key or text, adjust = adjust }) end
	return b
end
-- makes a button known to the menu focus for as long as it exists
function Ui.track(b, item)
	Ui.items[b] = item
	b.Destroying:Connect(function() Ui.items[b] = nil end)
end

-- one line with a name on the left and a value between two arrows; left and right on a pad change it.
-- o: label, value() -> text, nudge(-1 or 1), share() -> 0..1 for a filled bar (optional), order, key,
-- split: where the value begins (0.5), inner: how wide the line is, to fit long values
function Ui.stepper(parent, o)
	local C, z, at = Ui.C, o.z or 1, o.split or 0.5
	local line = new("TextButton", { Name = o.label, Text = "", Size = UDim2.new(1, 0, 0, 46), BackgroundColor3 = C.raised, BackgroundTransparency = 0.45, LayoutOrder = o.order or 0, ZIndex = z, Parent = parent }, { Ui.corner(3) })
	line.Selectable = false
	Ui.text({ Position = UDim2.fromOffset(12, 0), Size = UDim2.new(at, -12, 1, 0), Text = o.label, TextSize = o.inner and math.min(15, (o.inner * at - 14) / (#o.label * 0.7)) or 15, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = z + 1, Parent = line })
	local box = new("Frame", { Position = UDim2.new(at, 44, 0.5, -15), Size = UDim2.new(1 - at, -88, 0, 30), BackgroundColor3 = C.black, BackgroundTransparency = 0.5, ZIndex = z + 1, Parent = line }, { Ui.corner(3) })
	local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.gold, BackgroundTransparency = 0.35, ZIndex = z + 2, Parent = box }, { Ui.corner(3) })
	local val = Ui.text({ Size = UDim2.fromScale(1, 1), Text = "", FontFace = Ui.Bold, TextSize = 14, TextWrapped = false, ZIndex = z + 3, Parent = box })
	local function show()
		val.Text = o.value()
		if o.inner then val.TextSize = math.min(14, (o.inner * (1 - at) - 94) / (#val.Text * 0.7)) end
		fill.Size = UDim2.fromScale(o.share and math.clamp(o.share(), 0, 1) or 0, 1)
	end
	local function nudge(d)
		o.nudge(d)
		show()
	end
	Ui.button({ text = "<", plain = true, Position = UDim2.new(at, 2, 0.5, -18), Size = UDim2.fromOffset(38, 36), ZIndex = z + 1, Parent = line, onClick = function() nudge(-1) end })
	Ui.button({ text = ">", plain = true, Position = UDim2.new(1, -40, 0.5, -18), Size = UDim2.fromOffset(38, 36), ZIndex = z + 1, Parent = line, onClick = function() nudge(1) end })
	Ui.track(line, { key = o.key or o.label, adjust = nudge, click = function() nudge(1) end })
	show()
	return line
end

-- the bot strength dial: ten steps, a name and one line that says what to expect
Ui.StrengthHeight = 146
-- three levels to pick from, and ten fine steps under them
function Ui.strength(parent, o)
	local C, z, S = Ui.C, o.z or 1, Config.Strength
	local card = new("TextButton", { Name = "Strength", Text = "", Size = o.size or UDim2.new(1, 0, 0, Ui.StrengthHeight), Position = o.pos, BackgroundColor3 = C.raised, BackgroundTransparency = 0.4, LayoutOrder = o.order or 0, ZIndex = z, Parent = parent }, { Ui.corner(3), Ui.stroke(C.line, 1, 0.3) })
	card.Selectable = false
	Ui.text({ Position = UDim2.fromOffset(12, 8), Size = UDim2.new(0.5, 0, 0, 22), Text = "BOT STRENGTH", FontFace = Ui.Bold, TextSize = 15, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = z + 1, Parent = card })
	local name = Ui.text({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 8), Size = UDim2.new(0.5, 0, 0, 22), Text = "", FontFace = Ui.Bold, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false, ZIndex = z + 1, Parent = card })
	local note = Ui.text({ Position = UDim2.new(0, 12, 1, -28), Size = UDim2.new(1, -24, 0, 20), Text = "", TextSize = 13, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, ZIndex = z + 1, Parent = card })
	local pips = {}
	local levels = {}
	local row = new("Frame", { Position = UDim2.fromOffset(56, 80), Size = UDim2.new(1, -112, 0, 30), BackgroundTransparency = 1, ZIndex = z + 1, Parent = card })
	local function show()
		local n = o.get()
		name.Text = n .. "  " .. S.Names[n]:upper()
		note.Text = S.Notes[n]
		local heat = C.green:Lerp(C.gold, math.min(1, (n - 1) / 4)):Lerp(C.red, math.max(0, (n - 5) / 5))
		name.TextColor3 = heat
		for i, p in pips do
			p.BackgroundColor3 = i <= n and heat or C.black
			p.BackgroundTransparency = i <= n and 0 or 0.45
		end
		for i, b in levels do Ui.mark(b, S.Levels[i] == n, heat) end
	end
	local function set(n)
		n = math.clamp(n, 1, 10)
		if n ~= o.get() then o.set(n) end
		show()
	end
	for i, n in S.Levels do
		levels[i] = Ui.button({ text = "LEVEL " .. i, plain = true, small = true, Position = UDim2.new((i - 1) / 3, i == 1 and 8 or 4, 0, 36), Size = UDim2.new(1 / 3, -11, 0, 36), ZIndex = z + 1, Parent = card, onClick = function() set(n) end })
	end
	for i = 1, 10 do
		local b = new("TextButton", { Text = "", Position = UDim2.new((i - 1) / 10, 2, 0, 0), Size = UDim2.new(0.1, -4, 1, 0), ZIndex = z + 2, Parent = row }, { Ui.corner(3) })
		b.Selectable = false
		b.Activated:Connect(function() set(i) end)
		pips[i] = b
	end
	Ui.button({ text = "-", plain = true, Position = UDim2.fromOffset(8, 78), Size = UDim2.fromOffset(42, 34), ZIndex = z + 1, Parent = card, onClick = function() set(o.get() - 1) end })
	Ui.button({ text = "+", plain = true, Position = UDim2.new(1, -50, 0, 78), Size = UDim2.fromOffset(42, 34), ZIndex = z + 1, Parent = card, onClick = function() set(o.get() + 1) end })
	Ui.track(card, { key = "strength", adjust = function(d) set(o.get() + d) end })
	show()
	return card
end
-- shown, but not available
function Ui.lock(b)
	b.BackgroundTransparency = 0.6
	for _, t in b:GetChildren() do if t:IsA("TextLabel") then t.TextTransparency = 0.5 end end
	if Ui.items[b] then Ui.items[b].off = true end
end
-- one of our emblems, drawn from its strokes; size is the side of the square in layout units
function Ui.emblem(parent, id, size, color, props)
	local f = new("Frame", { Name = "Emblem", Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Parent = parent })
	for k, v in props or {} do if k ~= "Fade" then f[k] = v end end
	local h = size / 2
	for _, s in Emblems[id] do
		local dx, dy = (s[3] - s[1]) * h, (s[2] - s[4]) * h
		new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, (s[1] + s[3]) / 2 * h, 0.5, -(s[2] + s[4]) / 2 * h), Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) + size * 0.07, math.max(1.5, size * 0.085 * s[5])), Rotation = math.deg(math.atan2(dy, dx)), BackgroundColor3 = color, BackgroundTransparency = props and props.Fade or 0, ZIndex = f.ZIndex, Parent = f }, { Ui.corner(1) })
	end
	return f
end

-- colour that lives on the four edges of the screen; set strength from 0 to 1
function Ui.edges(parent, color, z)
	local e = { v = 0 }
	for i, d in { { 0, 0, 1, 0.2, 90 }, { 0, 1, 1, 0.24, -90 }, { 0, 0, 0.15, 1, 0 }, { 1, 0, 0.15, 1, 180 } } do
		e[i] = new("Frame", { AnchorPoint = Vector2.new(d[1], d[2]), Position = UDim2.fromScale(d[1], d[2]), Size = UDim2.fromScale(d[3], d[4]), BackgroundColor3 = color, BackgroundTransparency = 1, ZIndex = z, Parent = parent }, { new("UIGradient", { Rotation = d[5], Transparency = NumberSequence.new(0, 1) }) })
	end
	function e.set(v)
		if math.abs(v - e.v) < 0.01 and v > 0 or v == e.v then return end
		e.v = v
		for i = 1, 4 do e[i].BackgroundTransparency = 1 - v end
	end
	return e
end

function Ui.mark(b, on, color)
	local C = Ui.C
	local rest = on and (color or C.gold):Lerp(C.ink, 0.55) or C.raised
	b:SetAttribute("Rest", rest)
	b.BackgroundColor3 = rest
	local s = b:FindFirstChildOfClass("UIStroke") or b:FindFirstChild("UIStroke")
	s.Color, s.Thickness, s.Transparency = on and (color or C.gold) or C.line, on and 2 or 1, on and 0 or 0.3
end

function Ui.bar(props, color)
	props.BackgroundColor3, props.BackgroundTransparency = Ui.C.black, 0.4
	local back = new("Frame", props, { Ui.corner(2), Ui.stroke(Ui.C.black, 1, 0.3) })
	local lag = new("Frame", { Name = "Lag", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Ui.C.white, BackgroundTransparency = 0.35, Parent = back }, { Ui.corner(2) })
	local fill = new("Frame", { Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = color, Parent = back }, { Ui.corner(2), new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 170)) }) })
	return { frame = back, fill = fill, lag = lag, v = 1, l = 1 }
end
function Ui.setBar(b, v, dt)
	v = math.clamp(v, 0, 1)
	b.v = v
	b.l = v > b.l and v or b.l + (v - b.l) * (1 - math.exp(-3.5 * dt))
	b.fill.Size, b.lag.Size = UDim2.fromScale(v, 1), UDim2.fromScale(b.l, 1)
end

return Ui
