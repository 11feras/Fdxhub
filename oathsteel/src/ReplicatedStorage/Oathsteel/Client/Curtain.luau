-- OATHSTEEL curtain: covers every change of place. Before a match it shows who is fighting and a tip,
-- which also hides the moment the fighters are being built.
local Ui = require(script.Parent.UiKit)
local new, C = Ui.new, Ui.C
local Curtain = {}
Curtain.__index = Curtain

Curtain.Tips = {
	"حراستك تصد الجهة اللي توجّهها فقط. راقب المثلث فوق خصمك.",
	"لما يبيضّ الاتجاه اضغط ثقيلة: هذا هو الصد المثالي.",
	"المعيّن البرتقالي يعني لا تصد… تفادى.",
	"إذا وقف خصمك يصد طول الوقت، امسكه وارمه.",
	"الخدعة تلغي الضربة الثقيلة قبل ما توصل. استعملها ضد اللي يحب الصد المثالي.",
	"إذا فرغت طاقتك صرت بطيئاً. ابعد خطوة وتنفّس.",
	"الحافتان المكسورتان في الحلبة تقتلان. لا تعطهما ظهرك.",
	"أسقط خصمك بضربة ثقيلة، ثم اضغط مرة ثانية للإجهاز عليه.",
	"مقياس الغضب يمتلئ من الضرب والصد. فعّله لما تحتاج درعاً.",
}

function Curtain.new()
	local layer = Ui.layer("OathCurtain", 40)
	local self = setmetatable({ layer = layer, shut = true, tip = math.random(#Curtain.Tips) }, Curtain)
	-- wider than the layout, so no scaling error can leave a bright line at the border
	self.back = new("Frame", { Position = UDim2.fromOffset(-20, -20), Size = UDim2.new(1, 40, 1, 40), BackgroundColor3 = C.ink, BackgroundTransparency = 0, Active = true, Parent = layer.root })
	self.card = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = layer.root })
	self:title()
	return self
end

function Curtain:title()
	self.card:ClearAllChildren()
	Ui.emblem(self.card, "Oath", 104, C.gold, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -136) })
	Ui.text({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -26), Size = UDim2.fromOffset(800, 90), Text = "OATHSTEEL", FontFace = Ui.Title, TextSize = 84, TextWrapped = false, Parent = self.card })
	Ui.text({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 38), Size = UDim2.fromOffset(800, 40), Text = "قَسَم الفولاذ", FontFace = Ui.Bold, TextSize = 28, TextColor3 = C.gold, TextWrapped = false, Parent = self.card })
end

-- sides: { mine = { {Ar, En, name, color, sign}, ... }, foes = { ... } }
function Curtain:versus(sides)
	self.card:ClearAllChildren()
	for i, list in { sides.mine, sides.foes } do
		local right = i == 2
		local ax = right and 1 or 0
		local col = list[1].color
		local band = new("Frame", { AnchorPoint = Vector2.new(ax, 0.5), Position = UDim2.fromScale(ax, 0.44), Size = UDim2.new(0.46, 0, 0, 176), BackgroundColor3 = col, BackgroundTransparency = 0.25, Parent = self.card }, { new("UIGradient", { Rotation = right and 180 or 0, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }) }) })
		if #list == 1 then
			Ui.emblem(band, list[1].sign, 128, col:Lerp(C.white, 0.35), { AnchorPoint = Vector2.new(ax, 0.5), Position = UDim2.new(ax, right and -36 or 36, 0.5, 0) })
		end
		local inset = #list == 1 and 190 or 70
		local xa = right and Enum.TextXAlignment.Right or Enum.TextXAlignment.Left
		for n, h in list do
			local y = #list == 1 and 34 or (n - 1) * 84 + 8
			local text = new("Frame", { Position = UDim2.fromOffset(right and 0 or inset, y), Size = UDim2.new(1, -inset, 0, 108), BackgroundTransparency = 1, Parent = band })
			Ui.text({ Size = UDim2.new(1, 0, 0, 44), Text = h.Ar, FontFace = Ui.Bold, TextSize = #list == 1 and 38 or 27, TextXAlignment = xa, TextWrapped = false, Parent = text })
			Ui.text({ Position = UDim2.fromOffset(0, #list == 1 and 44 or 38), Size = UDim2.new(1, 0, 0, 28), Text = h.En, FontFace = Ui.Title, TextSize = #list == 1 and 24 or 18, TextColor3 = col:Lerp(C.white, 0.45), TextXAlignment = xa, TextWrapped = false, Parent = text })
			if #list == 1 then Ui.text({ Position = UDim2.fromOffset(0, 74), Size = UDim2.new(1, 0, 0, 24), Text = h.name, TextSize = 17, TextColor3 = C.dim, TextXAlignment = xa, TextWrapped = false, Parent = text }) end
		end
		band.Position = band.Position + UDim2.fromOffset(right and 90 or -90, 0)
		Ui.tween(band, 0.4, { Position = UDim2.fromScale(ax, 0.44) }, Enum.EasingStyle.Quart)
	end
	local mark = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.44), Size = UDim2.fromOffset(62, 62), Rotation = 45, BackgroundColor3 = C.ink, Parent = self.card }, { Ui.stroke(C.gold, 2.5, 0) })
	Ui.text({ Size = UDim2.fromScale(1, 1), Rotation = -45, Text = "ضد", FontFace = Ui.Bold, TextSize = 24, TextColor3 = C.gold, Parent = mark })
	self.tip = self.tip % #Curtain.Tips + 1
	Ui.text({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -44), Size = UDim2.new(0.8, 0, 0, 52), Text = sides.tip or Curtain.Tips[self.tip], TextSize = 19, TextColor3 = C.dim, Parent = self.card })
end

-- hold = return only once the screen is dark
function Curtain:close(time, hold)
	self.shut = true
	self.back.Visible, self.back.Active = true, true
	Ui.tween(self.back, time or 0.2, { BackgroundTransparency = 0 })
	if hold then task.wait((time or 0.2) + 0.02) end
end
function Curtain:open(time)
	self.shut = false
	self.back.Active = false
	self.card:ClearAllChildren()
	Ui.tween(self.back, time or 0.4, { BackgroundTransparency = 1 })
	task.delay((time or 0.4) + 0.05, function() if not self.shut then self.back.Visible = false end end)
end

return Curtain
