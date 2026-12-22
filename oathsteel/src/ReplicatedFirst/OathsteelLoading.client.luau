-- OATHSTEEL loading screen: replaces the default one and hands over to the in-game curtain, which
-- shows the same title, so the change cannot be seen.
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local player = game:GetService("Players").LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local function new(class, props)
	local i = Instance.new(class)
	for k, v in props do if k ~= "Parent" then i[k] = v end end
	i.Parent = props.Parent
	return i
end
local GOLD = Color3.fromRGB(226, 172, 92)
local gui = new("ScreenGui", { Name = "OathsteelLoading", DisplayOrder = 100, IgnoreGuiInset = true, ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, Parent = playerGui })
local back = new("Frame", { Position = UDim2.fromScale(-0.1, -0.1), Size = UDim2.fromScale(1.2, 1.2), BackgroundColor3 = Color3.fromRGB(14, 12, 13), BorderSizePixel = 0, Parent = gui })
local box = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(800, 300), BackgroundTransparency = 1, Parent = back })
local scale = new("UIScale", { Parent = box })
local title = Font.fromEnum(Enum.Font.Garamond)
title.Bold = true
new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -26), Size = UDim2.fromOffset(800, 90), BackgroundTransparency = 1, Text = "OATHSTEEL", FontFace = title, TextSize = 84, TextColor3 = Color3.fromRGB(240, 232, 220), Parent = box })
new("TextLabel", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 38), Size = UDim2.fromOffset(800, 40), BackgroundTransparency = 1, Text = "قَسَم الفولاذ", FontFace = Font.fromEnum(Enum.Font.GothamBold), TextSize = 28, TextColor3 = GOLD, Parent = box })
-- the sign of the oath, stroke by stroke (same numbers as Shared/Emblems, which may not have arrived yet)
for _, k in { { 0, 0.98, 0, -0.9, 1.1 }, { -0.74, 0.62, 0.3, -0.84, 1.1 }, { 0.74, 0.62, -0.3, -0.84, 1.1 }, { -0.3, -0.34, 0, -0.44, 1.5 }, { 0, -0.44, 0.3, -0.34, 1.5 } } do
	local dx, dy = (k[3] - k[1]) * 52, (k[2] - k[4]) * 52
	new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, (k[1] + k[3]) * 26, 0.5, -136 - (k[2] + k[4]) * 26), Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) + 7.3, 8.8 * k[5]), Rotation = math.deg(math.atan2(dy, dx)), BackgroundColor3 = GOLD, BorderSizePixel = 0, Parent = box })
end
local track = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 92), Size = UDim2.fromOffset(260, 3), BackgroundColor3 = Color3.fromRGB(60, 50, 44), BorderSizePixel = 0, ClipsDescendants = true, Parent = box })
local glint = new("Frame", { Size = UDim2.fromScale(0.3, 1), BackgroundColor3 = GOLD, BorderSizePixel = 0, Parent = track })
pcall(function() ReplicatedFirst:RemoveDefaultLoadingScreen() end)

local touch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
local t = 0
while t < 45 and not playerGui:FindFirstChild("OathCurtain") do
	t = t + RunService.RenderStepped:Wait()
	local v = gui.AbsoluteSize
	if v.X > 10 and v.Y > 10 then scale.Scale = math.min(v.Y / (touch and 600 or 720), v.X / (touch and 1040 or 1180)) end
	glint.Position = UDim2.fromScale(-0.3 + (t * 0.8 % 1) * 1.3, 0)
end
-- one more frame, so the curtain is drawn before this goes away
RunService.RenderStepped:Wait()
RunService.RenderStepped:Wait()
gui:Destroy()
