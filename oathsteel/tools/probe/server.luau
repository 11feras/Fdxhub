-- For testing in Studio only, never part of the game: keeps what the probe on the client sends. See client.luau
local ev = game:GetService("ReplicatedStorage"):WaitForChild("OathProbe")
local out = Instance.new("Folder")
out.Name = "OathProbeOut"
out.Parent = game:GetService("ServerStorage")
ev.OnServerEvent:Connect(function(_, id, kind, data, i, n, w, h, W, H)
	local v = Instance.new("StringValue")
	v.Name = tostring(id) .. (i and "." .. i or "")
	v:SetAttribute("n", n) v:SetAttribute("w", w) v:SetAttribute("h", h) v:SetAttribute("W0", W) v:SetAttribute("H0", H)
	v.Value = data
	v.Parent = out
end)
