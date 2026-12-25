-- OATHSTEEL toast: a dark card that slides in from the right edge when a controller is connected or lost,
-- with the outline of that controller, or with two lines of news.
local Ui = require(script.Parent.UiKit)
local Sprites = require(script.Parent.Sprites)
local Glyph = require(script.Parent.Glyph)
local new, C = Ui.new, Ui.C
local Toast = {}
Toast.__index = Toast

function Toast.new()
	local layer = Ui.layer("OathToast", 40)
	return setmetatable({ layer = layer, id = 0 }, Toast)
end

-- kind: "PlayStation" or "Xbox"; on: connected or lost
function Toast:pad(kind, on)
	self.id = self.id + 1
	local id = self.id
	if self.card then self.card:Destroy() end
	-- a wide screen has room for the direction buttons in front, like a console shows it
	local cross = self.layer.w >= 1150 and 78 or 0
	local wide, high = 304 + cross, 68
	-- the card runs under the edge of the screen, so only its left corners look round
	local card = new("Frame", { Name = "Toast", AnchorPoint = Vector2.new(0, 1), Size = UDim2.fromOffset(wide + 12, high), Position = UDim2.new(1, 20, 1, -46), BackgroundColor3 = Color3.fromRGB(20, 20, 21), BackgroundTransparency = 0.12, ZIndex = 20, Parent = self.layer.root }, { Ui.corner(5), Ui.stroke(Color3.fromRGB(150, 146, 140), 1.2, 0.35) })
	self.card = card
	local icon = Sprites.image(kind == "Xbox" and "PadXbox" or "PadPS", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12 + cross, 0.5, 0), Size = UDim2.fromOffset(74, 52), ZIndex = 21, ImageTransparency = on and 0 or 0.45, Parent = card })
	if not icon then
		-- plain drawing: a body, two grips and two sticks
		local f = new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 15 + cross, 0.5, 0), Size = UDim2.fromOffset(68, 40), BackgroundTransparency = 1, ZIndex = 21, Parent = card })
		new("Frame", { Position = UDim2.fromOffset(6, 4), Size = UDim2.fromOffset(56, 26), BackgroundTransparency = 1, ZIndex = 21, Parent = f }, { Ui.corner(12), Ui.stroke(C.white, 2, 0) })
		for _, x in { 20, 48 } do new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, 20), Size = UDim2.fromOffset(9, 9), BackgroundColor3 = C.white, ZIndex = 21, Parent = f }, { Ui.corner(9) }) end
	end
	new("Frame", { Position = UDim2.new(0, cross > 0 and cross or 95, 0.5, -20), Size = UDim2.fromOffset(1, 40), BackgroundColor3 = C.white, BackgroundTransparency = 0.6, ZIndex = 21, Parent = card })
	if cross > 0 then
		for i, d in { { 0, -1 }, { -1, 0 }, { 0, 1 }, { 1, 0 } } do
			new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 39 + d[1] * 13, 0.5, d[2] * 13), Size = UDim2.fromOffset(d[1] == 0 and 11 or 14, d[1] == 0 and 14 or 11), BackgroundColor3 = C.white, BackgroundTransparency = i == 4 and 0 or 1, ZIndex = 21, Parent = card }, { Ui.corner(3), Ui.stroke(C.white, 1.3, 0.1) })
		end
	end
	Ui.text({ Name = "Head", Position = UDim2.fromOffset(106 + cross, 11), Size = UDim2.fromOffset(196, 24), Text = on and "Controller Connected" or "Controller Disconnected", FontFace = Ui.Bold, TextSize = 15.5, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, ZIndex = 21, Parent = card })
	Ui.text({ Name = "Kind", Position = UDim2.fromOffset(106 + cross, 34), Size = UDim2.fromOffset(196, 20), Text = kind == "Xbox" and "Xbox controller" or "PlayStation controller", TextSize = 13, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, ZIndex = 21, Parent = card })
	self:slide(card, id, wide, on and 3.6 or 4.5)
end
-- two lines of news
function Toast:say(head, text)
	self.id = self.id + 1
	if self.card then self.card:Destroy() end
	local wide, high = 330, 64
	local card = new("Frame", { Name = "Toast", AnchorPoint = Vector2.new(0, 1), Size = UDim2.fromOffset(wide + 12, high), Position = UDim2.new(1, 20, 1, -46), BackgroundColor3 = Color3.fromRGB(20, 20, 21), BackgroundTransparency = 0.12, ZIndex = 20, Parent = self.layer.root }, { Ui.corner(5), Ui.stroke(Color3.fromRGB(150, 146, 140), 1.2, 0.35) })
	self.card = card
	new("Frame", { Position = UDim2.new(0, 14, 0.5, -20), Size = UDim2.fromOffset(3, 40), BackgroundColor3 = C.gold, ZIndex = 21, Parent = card })
	Ui.text({ Name = "Head", Position = UDim2.fromOffset(28, 10), Size = UDim2.fromOffset(wide - 40, 24), Text = head, FontFace = Ui.Bold, TextSize = 15.5, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, ZIndex = 21, Parent = card })
	Ui.text({ Name = "Text", Position = UDim2.fromOffset(28, 33), Size = UDim2.fromOffset(wide - 40, 20), Text = text, TextSize = 13, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, ZIndex = 21, Parent = card })
	self:slide(card, self.id, wide, 5)
end
function Toast:slide(card, id, wide, time)
	Ui.tween(card, 0.35, { Position = UDim2.new(1, -wide, 1, -46) }, Enum.EasingStyle.Quart)
	task.delay(time, function()
		if self.id ~= id then return end
		Ui.tween(card, 0.3, { Position = UDim2.new(1, 20, 1, -46) })
		task.wait(0.32)
		if self.id == id then
			card:Destroy()
			self.card = nil
		end
	end)
end

return Toast
