-- Edit-mode rehearsal of the published game: runs the real server script and the real LocalScript
-- against stand-in remotes with lag, jitter and packet loss. Nothing here ships to players.
-- local live = require(game.ServerStorage.OathsteelLive:Clone())({ touch = true, lag = 0.09, loss = 0.1, slow = 0.02 })
-- live.run(3)  live.click("ابدأ القتال")  live.run(40, function(l) return l.core.state == "menu" end)
return function(o)
	o = o or {}
	local RS, SS, SP = game.ReplicatedStorage.Oathsteel, game.ServerScriptService.OathsteelServer, game.StarterPlayer.StarterPlayerScripts
	local function fresh(i) local p, c = i.Parent, i:Clone() i:Destroy() c.Parent = p return c end
	fresh(RS.Shared) fresh(RS.Client)
	for _, n in { "BotBrain", "Trainer", "Guard", "Profile", "MatchService" } do fresh(SS[n]) end
	local old = workspace:FindFirstChild("OathTest")
	if old then old:Destroy() end
	local T = Instance.new("Folder")
	T.Name, T.Parent = "OathTest", workspace
	local rng = Random.new(o.seed or 5)
	local l = { clock = 1000, warns = {}, sent = {}, got = {}, bytes = 0, lost = 0 }

	------------------------------------------------ stand-in engine objects
	local function signal()
		local s = { fns = {} }
		function s:Connect(fn) s.fns[#s.fns + 1] = fn return { Disconnect = function() table.remove(s.fns, table.find(s.fns, fn)) end } end
		function s:fire(...) for _, fn in table.clone(s.fns) do task.spawn(fn, ...) end end
		return s
	end
	-- copies a value the way a remote would, and refuses what a remote would mangle
	local function wire(v, at)
		local t = type(v)
		if t == "table" and not v.isPlayer then
			assert(getmetatable(v) == nil, "metatable sent at " .. at)
			local out, arr, named = {}, 0, 0
			for k, x in v do
				if type(k) == "number" then arr += 1 elseif type(k) == "string" then named += 1 else error("bad key sent at " .. at) end
				out[k] = wire(x, at .. "." .. tostring(k))
			end
			assert(arr == 0 or named == 0, "mixed table sent at " .. at)
			assert(arr == #v, "array with holes sent at " .. at)
			return out
		end
		assert(t ~= "function" and t ~= "thread", t .. " sent at " .. at)
		return v
	end
	local wireQ, last, posted = {}, {}, 0
	local function post(ch, reliable, fn)
		if not reliable and rng:NextNumber() < (o.loss or 0) then l.lost += 1 return end
		local at = l.clock + (o.lag or 0) + rng:NextNumber() * (o.jitter or 0)
		if reliable then at = math.max(at, last[ch] or 0) last[ch] = at end
		posted += 1
		wireQ[#wireQ + 1] = { at = at, n = posted, fn = fn }
	end
	local me = { isPlayer = true, GetNetworkPing = function() return 2 * (o.lag or 0) + (o.jitter or 0) end, Name = "Tester", DisplayName = "Tester", UserId = 1 }
	local ghost = { isPlayer = true, Name = "Ghost", DisplayName = "Ghost", UserId = 2 }
	me.Parent, ghost.Parent = workspace, workspace
	l.me, l.ghost = me, ghost
	local function remote(name, reliable)
		local r = { OnServerEvent = signal(), OnClientEvent = signal() }
		function r:FireServer(...)
			local a = wire({ ... }, name)
			local key = name .. "." .. (type(a[1]) == "string" and a[1] or "")
			l.sent[key] = (l.sent[key] or 0) + 1
			post("up", reliable, function() r.OnServerEvent:fire(me, unpack(a)) end)
		end
		function r:FireClient(who, ...)
			if who ~= me then return end
			local a = { ... }
			for i, v in a do a[i] = wire(v, name .. "[" .. i .. "]") end
			local key = name .. (type(a[1]) == "string" and "." .. a[1] or "")
			l.got[key] = (l.got[key] or 0) + 1
			if type(a[1]) == "buffer" then
				l.bytes += buffer.len(a[1])
				assert(buffer.len(a[1]) <= 1000, "snapshot is too large for an unreliable remote")
			end
			post("down", reliable, function() r.OnClientEvent:fire(unpack(a)) end)
		end
		return r
	end
	local remotes = { Lobby = remote("Lobby", true), Intent = remote("Intent", true), Move = remote("Move", false), Event = remote("Event", true), Snapshot = remote("Snapshot", false) }
	function remotes:WaitForChild(n) return assert(remotes[n], "missing remote " .. n) end
	for n, r in remotes do
		if type(r) == "table" then
			local real = assert(RS.Remotes:FindFirstChild(n), "remote missing in the place: " .. n)
			assert(real:IsA((n == "Move" or n == "Snapshot") and "UnreliableRemoteEvent" or "RemoteEvent"), "wrong class: " .. n)
		end
	end
	l.remotes = remotes
	local root = { Shared = RS.Shared, Client = RS.Client, Remotes = remotes }
	function root:WaitForChild(n) return root[n] end
	local heartbeat, bound = signal(), {}
	local services = {
		ReplicatedStorage = { WaitForChild = function() return root end },
		Players = { PlayerRemoving = signal(), PlayerAdded = signal(), GetPlayers = function() return { me, ghost } end,
			LocalPlayer = { WaitForChild = function() return { FindFirstChild = function() end } end } },
		RunService = { Heartbeat = heartbeat, BindToRenderStep = function(_, n, _, fn) bound[n] = fn end },
		StarterGui = { SetCoreGuiEnabled = function() end, SetCore = function() end },
		UserInputService = { TouchEnabled = o.touch == true, MouseEnabled = not o.touch },
	}
	l.services = services
	local fake = { GetService = function(_, n) return services[n] or game:GetService(n) end, BindToClose = function() end }
	local function entry(src, script)
		local mod = Instance.new("ModuleScript")
		mod.Source = "return function(game, script, os, warn)\n" .. src .. "\nend"
		mod.Parent = T
		require(mod)(fake, script, { clock = function() return l.clock end, time = os.time }, function(...)
			l.warns[#l.warns + 1] = table.concat({ ... }, " ")
		end)
	end

	------------------------------------------------ hooks for the test only
	local W, H = o.w or (o.touch and 1300 or 1280), o.h or (o.touch and 600 or 720)
	local cam = workspace.CurrentCamera
	local board = Instance.new("Part")
	board.Name, board.Anchored, board.CanCollide, board.Transparency, board.CastShadow = "Board", true, false, 1, false
	board.Size, board.CFrame, board.Parent = Vector3.new(W / 100, H / 100, 0.05), CFrame.new(0, -500, 0), T
	local C = RS.Client
	require(C.UiKit).host = function(name, order)
		local g = Instance.new("SurfaceGui")
		g.Name, g.SizingMode, g.CanvasSize, g.Face, g.LightInfluence, g.ZOffset = name, Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(W, H), Enum.NormalId.Back, 0, order
		g.Parent = board
		return g
	end
	require(C.MeshForge).TestDelay = o.slow
	require(SS.Guard).now = function() return l.clock end
	local Profile = require(SS.Profile)
	Profile.run = function() end
	l.Profile = Profile
	local Core = require(C.ClientCore)
	local start = Core.start
	Core.start = function(env)
		env.parent, env.audioParent = T, T
		env.project = function(w)
			local p, seen = cam:WorldToViewportPoint(w)
			if not seen then return nil end
			local v = cam.ViewportSize
			return Vector2.new((p.X - v.X / 2) / v.Y * H + W / 2, p.Y / v.Y * H)
		end
		l.core = start(env)
		l.core.now = function() return l.clock end
		return l.core
	end
	local MS = require(SS.MatchService)
	local new = MS.new
	MS.new = function(...) l.m = new(...) l.matches = (l.matches or 0) + 1 return l.m end
	if o.profile then
		local real = Profile.load
		Profile.load = function(p) local d = real(p) for k, v in o.profile do d[k] = v end return d end
	end
	local camType = cam.CameraType
	entry(SS.Main.Source, { Parent = SS })
	entry(SP.OathsteelClient.Source, SP.OathsteelClient)
	local Audio = require(C.AudioKit)
	for _, b in { "Sfx", "Voice", "Ambient" } do Audio.volume(b, 0) end
	Audio.musicLevel(0)

	------------------------------------------------ a stand-in thumb: the bot brain, but through the real input code
	local Bot = require(SS.BotBrain)
	function l.pilot(level)
		if not level then l.brain = nil return end
		l.brain = Bot.new(0, level, o.seed or 3)
	end
	local function drive(dt)
		local m, b = l.m, l.brain
		local seat = m and not m.over and m:seatOf(me)
		if not b or not seat or m.phase ~= "fight" or not l.core.ready then return end
		local input = l.core.input
		b.id = seat.id
		b:step(setmetatable({
			setGuard = function(_, _, d) input:setGuard(d) end,
			press = function(_, _, a) input:act(a) end,
			lock = function() if not l.core.foe and rng:NextNumber() < 0.05 then input.hooks.lock() end end,
			setMove = function(_, _, x, z, run)
				local a = CFrame.Angles(0, l.core.cam.yaw, 0)
				local w = Vector3.new(x, 0, z)
				input.stick1, input.padSprint = Vector2.new(w:Dot(a.RightVector), -w:Dot(a.LookVector)), run
			end,
		}, { __index = m.sim }), dt)
	end

	------------------------------------------------ driving
	function l.run(seconds, stop, dt)
		dt = dt or 1 / 60
		local fin, wall = l.clock + seconds, os.clock()
		while l.clock < fin do
			l.clock += dt
			table.sort(wireQ, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.n < b.n end)
			while wireQ[1] and wireQ[1].at <= l.clock do table.remove(wireQ, 1).fn() end
			if l.tick then l.tick(l, dt) end
			drive(dt)
			heartbeat:fire(dt)
			for _, fn in bound do fn(dt) end
			if #l.warns > 8 then error("too many warnings: " .. l.warns[1], 0) end
			if stop and stop(l) then return true, l.clock end
			-- let asynchronous model building go on at real speed
			if l.core.busy or l.core.state == "menu" or os.clock() - wall > 0.05 then task.wait() wall = os.clock() end
		end
		return false, l.clock
	end
	-- presses a button by the words on it, as a player would see it
	function l.find(text)
		local hit
		for _, b in board:GetDescendants() do
			if b:IsA("TextButton") then
				local seen, p = true, b
				while p and p ~= board do
					if p:IsA("GuiObject") and not p.Visible then seen = false end
					p = p.Parent
				end
				for _, t in b:GetChildren() do if seen and t:IsA("TextLabel") and t.Text == text then hit = b end end
			end
		end
		return hit
	end
	function l.board()
		board.CFrame = cam.CFrame * CFrame.new(0, 0, -(H / 200 / math.tan(math.rad(cam.FieldOfView / 2))) * 1.02)
	end
	l.gui, l.T = board, T
	function l.close()
		T:Destroy()
		cam.CameraType = camType
		for _, n in { "Music", "Sfx", "Voice", "Ambient" } do
			local g = game:GetService("SoundService"):FindFirstChild("Oath" .. n)
			if g then g:Destroy() end
		end
	end
	return l
end
