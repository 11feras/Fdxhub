-- For testing in Studio only, never part of the game: lets a tool on the server side look at the running client.
-- Needs a RemoteEvent ReplicatedStorage.OathProbe and `shared.oath = core` at the end of OathsteelClient.
local RS = game:GetService("ReplicatedStorage")
local ev = RS:WaitForChild("OathProbe")
local CS, AS, ES = game:GetService("CaptureService"), game:GetService("AssetService"), game:GetService("EncodingService")

local function say(id, text) ev:FireServer(id, "text", text:sub(1, 150000)) end
local function walk(path)
	local at = shared.oath
	for _, k in path do at = at[k] end
	return at
end
local function show(v, depth)
	local t = typeof(v)
	if t == "table" then
		if depth <= 0 then return "{...}" end
		local out, n = {}, 0
		for k, x in v do
			n += 1
			if n > 60 then out[#out + 1] = "..." break end
			out[#out + 1] = tostring(k) .. "=" .. show(x, depth - 1)
		end
		return "{" .. table.concat(out, ", ") .. "}"
	elseif t == "Instance" then return v:GetFullName() .. ":" .. v.ClassName end
	return tostring(v)
end
local function shot(id, wide)
	CS:CaptureScreenshot(function(uri)
		local ok, err = pcall(function()
			local img = AS:CreateEditableImageAsync(Content.fromUri(uri))
			local w, h = img.Size.X, img.Size.Y
			local raw = img:ReadPixelsBuffer(Vector2.zero, img.Size)
			local k = math.max(1, w / wide)
			local W, H = math.floor(w / k), math.floor(h / k)
			local out = buffer.create(W * H * 3)
			for y = 0, H - 1 do
				local line = math.floor((y + 0.5) * k) * w
				for x = 0, W - 1 do
					local c = buffer.readu32(raw, (line + math.floor((x + 0.5) * k)) * 4)
					local o = (y * W + x) * 3
					buffer.writeu16(out, o, bit32.band(c, 0xffff))
					buffer.writeu8(out, o + 2, bit32.extract(c, 16, 8))
				end
				if y % 60 == 59 then task.wait() end
			end
			img:Destroy()
			local s = buffer.tostring(ES:Base64Encode(ES:CompressBuffer(out, Enum.CompressionAlgorithm.Zstd, 5)))
			local n = math.ceil(#s / 150000)
			for i = 1, n do ev:FireServer(id, "part", s:sub((i - 1) * 150000 + 1, i * 150000), i, n, W, H, w, h) end
		end)
		if not ok then say(id, "shot failed: " .. tostring(err)) end
	end)
end
-- moments worth a picture
local function state(core, i) return core.rigs[i] and core.rigs[i].last and core.rigs[i].last.st end
local WHEN = {
	mybreak = function(c) return state(c, c.you) == 8 and c.rigs[c.you].last.t > 0.1 end,
	theirbreak = function(c) return c.foe and state(c, c.foe) == 8 and c.rigs[c.foe].last.t > 0.1 end,
	parry = function(c) return c.hud.sign.white > 0.75 end,
	threat = function(c) return c.hud.threat and not c.hud.now and c.hud.sign.bolts and c.hud.sign.bolts.Visible end,
	now = function(c) return c.hud.now end,
	toast = function(c) return c.toast.card ~= nil end,
	execute = function(c) return c.cine end,
}
-- plays by itself for a while: walks to the enemy, blocks some blows, strikes
local pilot = 0
local function fly(seconds, block)
	pilot += 1
	local me = pilot
	local stop = os.clock() + seconds
	local core = shared.oath
	local nextHit = 0
	while os.clock() < stop and pilot == me do
		task.wait(0.06)
		if core.state == "match" and core.phase == "fight" and core.pred then
			local f, foe = core.pred.f, core.foe and core.rigs[core.foe]
			local input = core.input
			if foe then
				local d = (Vector3.new(f.x, 0, f.z) - Vector3.new(foe.pos.X, 0, foe.pos.Z)).Magnitude
				input.stick1 = d > 7 and Vector2.new(0, -1) or Vector2.zero
				local t = core.hud.threat
				if t and math.random() < (block or 0.6) then input:setGuard(t) end
				if core.hud.now and input.guard == t and math.random() < 0.5 then input:act("heavy")
				elseif not t and d < 8.5 and os.clock() > nextHit then
					nextHit = os.clock() + 0.5 + math.random()
					input:setGuard(math.random(3))
					input:act(math.random() < 0.6 and "light" or "heavy")
				end
			else
				-- nobody near: look along the way to the zone that is not ours yet and walk
				local goal, best
				for i, z in core.front and core.front.o.zones or {} do
					local d = (z.x - f.x) ^ 2 + (z.z - f.z) ^ 2 + (i == core.pilotSkip and 1e6 or 0)
					if not best or d < best then goal, best = z, d end
				end
				if goal and best > 30 then
					local x, z = core.field:way(f.x, f.z, goal.x, goal.z)
					core.cam.yaw = math.atan2(-(x - f.x), -(z - f.z))
					input.stick1 = Vector2.new(0, -1)
				else input.stick1 = goal and Vector2.zero or Vector2.new(0, -1) end
				local n = 0
				for i, r in core.rigs do if r.team ~= core.team and (r.pos - Vector3.new(f.x, r.pos.Y, f.z)).Magnitude < 24 then n += 1 end end
				if n > 0 then input:wish(true) end
			end
		end
	end
	if pilot == me then core.input.stick1 = Vector2.zero end
end
ev.OnClientEvent:Connect(function(id, what, ...)
	local ok, err = pcall(function(...)
		if what == "shot" then
			local wide, when, patience = ...
			local stop = os.clock() + (patience or 20)
			local core = shared.oath
			while when and not WHEN[when](core) do
				if os.clock() > stop then return say(id, "it never came to " .. when) end
				task.wait()
			end
			if when then
				-- the picture is taken a little later, so the screen stands still until then
				local step = core.step
				core.step = function() end
				task.delay(0.7, function() core.step = nil assert(core.step == step) end)
				task.wait()
			end
			shot(id, wide)
		elseif what == "get" then
			local path, depth = ...
			say(id, show(walk(path), depth or 1))
		elseif what == "set" then
			local path, key, v = ...
			walk(path)[key] = v
			say(id, "set")
		elseif what == "call" then
			local path, name, args = ...
			local o = walk(path)
			say(id, show(table.pack(o[name](o, table.unpack(args or {}))), 2))
		elseif what == "light" then
			local L, set = game:GetService("Lighting"), ...
			for k, v in set do
				local class, prop = k:match("(%w+)%.(%w+)")
				if class then L:FindFirstChildOfClass(class)[prop] = v else L[k] = v end
			end
			say(id, "lit")
		elseif what == "run" then
			-- a module the server side has just written: it returns a function of the core
			local m = RS:WaitForChild((...), 10)
			say(id, show(table.pack(require(m)(shared.oath, select(2, ...))), 4))
		elseif what == "fly" then
			task.spawn(fly, ...)
			say(id, "flying")
		elseif what == "info" then
			local cam = workspace.CurrentCamera
			local U = game:GetService("UserInputService")
			local n, t0 = 0, os.clock()
			while os.clock() - t0 < 1.5 do game:GetService("RunService").RenderStepped:Wait() n += 1 end
			local parts, mesh = 0, 0
			for _, d in workspace:GetDescendants() do if d:IsA("BasePart") then parts += 1 if d:IsA("MeshPart") then mesh += 1 end end end
			say(id, show({ view = cam.ViewportSize, cam = cam.CFrame, fov = cam.FieldOfView, fps = n / 1.5, touch = U.TouchEnabled, mouse = U.MouseEnabled, pads = #U:GetConnectedGamepads(), parts = parts, mesh = mesh, core = shared.oath and shared.oath.state, phase = shared.oath and shared.oath.phase }, 2))
		end
	end, ...)
	if not ok then say(id, "failed: " .. tostring(err)) end
end)
