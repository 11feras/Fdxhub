-- OATHSTEEL client entry: wires the network, the camera and the frame loop to ClientCore.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local SoundService = game:GetService("SoundService")
local Root = game:GetService("ReplicatedStorage"):WaitForChild("Oathsteel")
local Remotes = Root:WaitForChild("Remotes")
for _, n in { "Lobby", "Intent", "Move", "Event", "Snapshot" } do Remotes:WaitForChild(n) end
workspace:WaitForChild("OathWorld")

task.spawn(function()
	-- the core scripts may not be ready on the first try
	for _ = 1, 20 do
		local ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
			StarterGui:SetCore("ResetButtonCallback", false)
			-- the game moves its own menu focus; the built-in one would steal the pad's buttons
			GuiService.AutoSelectGuiEnabled = false
			GuiService.GuiNavigationEnabled = false
		end)
		if ok then break end
		task.wait(0.5)
	end
end)

local player = Players.LocalPlayer
local controls = player:WaitForChild("PlayerScripts"):FindFirstChild("PlayerModule")
if controls then pcall(function() require(controls):GetControls():Disable() end) end

local camera = workspace.CurrentCamera
camera.CameraType = Enum.CameraType.Scriptable
camera:GetPropertyChangedSignal("CameraType"):Connect(function()
	if camera.CameraType ~= Enum.CameraType.Scriptable then camera.CameraType = Enum.CameraType.Scriptable end
end)

-- a small screen held in the hands gets large buttons and text, even with a mouse or pad connected
local held = UserInputService.TouchEnabled and (not UserInputService.MouseEnabled or camera.ViewportSize.Y < 760)
local core = require(Root.Client.ClientCore).start({
	camera = camera,
	touch = held,
	parent = workspace,
	audioParent = SoundService,
	send = {
		lobby = function(...) Remotes.Lobby:FireServer(...) end,
		intent = function(...) Remotes.Intent:FireServer(...) end,
		move = function(...) Remotes.Move:FireServer(...) end,
	},
})
Remotes.Event.OnClientEvent:Connect(function(name, data) core:event(name, data) end)
Remotes.Snapshot.OnClientEvent:Connect(function(b) core:snapshot(b) end)

local reported = 0
RunService:BindToRenderStep("Oathsteel", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local ok, err = xpcall(core.step, debug.traceback, core, dt)
	if not ok and reported < 5 then
		reported = reported + 1
		warn("[Oathsteel] frame failed: " .. tostring(err))
	end
end)
