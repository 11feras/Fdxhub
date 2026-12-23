-- For testing in Studio only: questions to the running client and pictures of its screen, asked from the server side.
-- ask(what, ...), snap(name, wide), hang(name, x, y, w, h): the picture appears on workspace.OathWall
local ES, AS = game:GetService("EncodingService"), game:GetService("AssetService")
local ev, out = game:GetService("ReplicatedStorage").OathProbe, game:GetService("ServerStorage"):WaitForChild("OathProbeOut")
local T = {}
local n0 = 0
local wall = Instance.new("Part")
wall.Name, wall.Anchored, wall.Position, wall.Size = "OathWall", true, Vector3.new(0, 4000, 0), Vector3.new(46, 30, 0.2)
wall.Material, wall.Color = Enum.Material.SmoothPlastic, Color3.new(0, 0, 0)
local decal = Instance.new("Decal")
decal.Face, decal.Parent = Enum.NormalId.Front, wall
wall.Parent = workspace
-- one question to the client, one answer
function T.ask(what, ...)
	n0 += 1
	local id = "q" .. n0
	ev:FireClient(game:GetService("Players"):GetPlayers()[1], id, what, ...)
	local v = out:WaitForChild(id, 12)
	return v and v.Value or "no answer"
end
-- runs a few lines on the client: `core` is the game there, `...` the rest
function T.run(code, ...)
	n0 += 1
	local m = Instance.new("ModuleScript")
	m.Name = "OathProbeCode" .. n0
	m.Source = "return function(core, ...)\n" .. code .. "\nend"
	m.Parent = game:GetService("ReplicatedStorage")
	local a = T.ask("run", m.Name, ...)
	m:Destroy()
	return a
end
T.pics = {}
-- takes a picture of the client's screen and keeps it under a name
function T.snap(name, wide, when, patience)
	n0 += 1
	local id = "p" .. n0
	ev:FireClient(game:GetService("Players"):GetPlayers()[1], id, "shot", wide or 920, when, patience)
	local first
	for _ = 1, 10 * ((patience or 0) + 15) do
		first = out:FindFirstChild(id .. ".1")
		if first or out:FindFirstChild(id) then break end
		task.wait(0.1)
	end
	if not first then local e = out:FindFirstChild(id) return "failed " .. (e and e.Value or "nothing") end
	local n, w, h = first:GetAttribute("n"), first:GetAttribute("w"), first:GetAttribute("h")
	local all = {}
	for i = 1, n do local v = out:WaitForChild(id .. "." .. i, 10) all[i] = v.Value v:Destroy() end
	local raw = ES:DecompressBuffer(ES:Base64Decode(buffer.fromstring(table.concat(all))), Enum.CompressionAlgorithm.Zstd)
	local px = buffer.create(w * h * 4)
	for i = 0, w * h - 1 do
		buffer.writeu16(px, i * 4, buffer.readu16(raw, i * 3))
		buffer.writeu8(px, i * 4 + 2, buffer.readu8(raw, i * 3 + 2))
		buffer.writeu8(px, i * 4 + 3, 255)
	end
	T.pics[name] = { px, w, h }
	return w .. "x" .. h
end
-- a kept picture as text for the tools outside: "PIC<name>,<w>,<h>,<base64>CIP", three planes of small steps, zstd
function T.out(name)
	local p = T.pics[name]
	local n = p[2] * p[3]
	local b = buffer.create(n * 3)
	for c = 0, 2 do
		local last = 0
		for i = 0, n - 1 do
			local v = bit32.band(buffer.readu8(p[1], i * 4 + c), 0xfc)
			buffer.writeu8(b, c * n + i, (v - last) % 256)
			last = v
		end
	end
	return "PIC" .. name .. "," .. p[2] .. "," .. p[3] .. "," .. buffer.tostring(ES:Base64Encode(ES:CompressBuffer(b, Enum.CompressionAlgorithm.Zstd, 9))) .. "CIP"
end
-- shows a kept picture (or a part of it) on the wall in front of the server's camera
function T.hang(name, x, y, w, h)
	local p = T.pics[name]
	x, y, w, h = x or 0, y or 0, w or p[2], h or p[3]
	w, h = math.min(w, p[2] - x), math.min(h, p[3] - y)
	local px = buffer.create(w * h * 4)
	for r = 0, h - 1 do buffer.copy(px, r * w * 4, p[1], ((y + r) * p[2] + x) * 4, w * 4) end
	local img = AS:CreateEditableImage({ Size = Vector2.new(w, h) })
	img:WritePixelsBuffer(Vector2.zero, Vector2.new(w, h), px)
	wall.Size = w / h > 1.4 and Vector3.new(46, 46 * h / w, 0.2) or Vector3.new(32.9 * w / h, 32.9, 0.2)
	local d = wall:FindFirstChildOfClass("Decal")
	d.TextureContent = Content.fromObject(img)
	if T.last then T.last:Destroy() end
	T.last = img
	return w, h
end
return T
