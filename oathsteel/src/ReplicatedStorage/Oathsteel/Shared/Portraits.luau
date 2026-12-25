-- Use the hero's existing skinned body and dye in a static, head-sized viewport.
-- Only the four visible cards exist. Optional image ids take precedence.
local Portraits = {}

function Portraits.mount(parent, id, skin, size, tone)
	local models = script.Parent.Parent:FindFirstChild("Models")
	local hero = models and models:FindFirstChild(id)
	local source = hero and hero:FindFirstChild("Body")
	local head = source and source:FindFirstChild("Head")
	local look = hero and hero:FindFirstChild("Look" .. skin)
	if not head or not look then return false end

	local view = Instance.new("ViewportFrame")
	view.Name, view.ZIndex = "Portrait", 13
	view.Size, view.Position = UDim2.fromOffset(size, size), UDim2.fromOffset(4, 4)
	view.BackgroundColor3, view.BorderSizePixel = tone:Lerp(Color3.fromRGB(17, 16, 21), 0.76), 0
	view.Ambient = Color3.fromRGB(155, 151, 160)
	view.LightColor = Color3.fromRGB(255, 235, 202)
	view.LightDirection = Vector3.new(-0.5, -0.6, 1).Unit
	local cut = Instance.new("UICorner")
	cut.CornerRadius, cut.Parent = UDim.new(0, 4), view

	local body = source:Clone()
	body.Anchored, body.CFrame = true, CFrame.new()
	look:Clone().Parent = body
	body.Parent = view
	local scale = hero:GetAttribute("Scale") or 1
	local at = head.CFrame.Position + Vector3.new(0, 0.24, 0) * scale
	local cam = Instance.new("Camera")
	cam.FieldOfView = 31
	cam.CFrame = CFrame.lookAt(at + Vector3.new(1.05, 0.36, -4.85) * scale, at)
	cam.Parent, view.CurrentCamera = view, cam
	view.Parent = parent
	return true
end

return Portraits
