-- Edit-mode stage: runs the real server match and the real client together without pressing Play.
-- local stage = require(game.ServerStorage.OathsteelStage:Clone())()
-- stage.match("Duel", {"Wukong", "Saltcrow"})  stage.step(120)  stage.board()
return function(touch)
	local O = game.ReplicatedStorage.Oathsteel
	local SS = game.ServerScriptService.OathsteelServer
	local function fresh(i) local p, c = i.Parent, i:Clone() i:Destroy() c.Parent = p return c end
	fresh(O.Shared) fresh(O.Client) fresh(SS.BotBrain) fresh(SS.MatchService)
	local old = workspace:FindFirstChild("OathTest")
	if old then old:Destroy() end
	local T = Instance.new("Folder")
	T.Name, T.Parent = "OathTest", workspace
	local cam = workspace.CurrentCamera
	local W, H = touch and 1300 or 1280, touch and 600 or 720
	local board = Instance.new("Part")
	board.Name, board.Anchored, board.CanCollide, board.Transparency, board.CastShadow = "Board", true, false, 1, false
	board.Size, board.CFrame, board.Parent = Vector3.new(W / 100, H / 100, 0.05), CFrame.new(0, -500, 0), T
	local C = O.Client
	require(C.UiKit).host = function(name, order)
		local g = Instance.new("SurfaceGui")
		g.Name, g.SizingMode, g.CanvasSize, g.Face, g.LightInfluence, g.ZOffset = name, Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(W, H), Enum.NormalId.Back, 0, order
		g.Parent = board
		return g
	end
	local t = { clock = 100, log = {}, cam = cam, boardPart = board, bots = {} }
	local send = { lobby = function() end, intent = function() end, move = function() end }
	local core = require(C.ClientCore).start({ camera = cam, touch = touch, parent = T, audioParent = T, send = send, project = function(w)
		local p, seen = cam:WorldToViewportPoint(w)
		if not seen then return nil end
		local v = cam.ViewportSize
		return Vector2.new((p.X - v.X / 2) / v.Y * H + W / 2, p.Y / v.Y * H)
	end })
	t.core = core
	core.now = function() return t.clock end
	local Audio = require(C.AudioKit)
	for _, b in { "Sfx", "Voice", "Ambient" } do Audio.volume(b, 0) end
	Audio.musicLevel(0)
	local Bot = require(SS.BotBrain)
	function t.match(mode, heroes, skins, level)
		local seats = {}
		for i, h in heroes do seats[i] = { hero = h, skin = skins and skins[i] or 1, level = level or 2, player = i == 1 and { DisplayName = "Tester" } or nil } end
		local net = {
			event = function(_, name, data)
				t.log[name] = (t.log[name] or 0) + 1
				if name == "fx" then
					local o = {}
					for i, e in data do o[i] = table.clone(e) t.log["fx." .. e.e] = (t.log["fx." .. e.e] or 0) + 1 end
					data = o
				end
				core:event(name, data)
			end,
			snapshot = function(_, b) core:snapshot(b) end,
		}
		local m = require(SS.MatchService).new(1, mode, seats, net)
		t.m = m
		t.auto = Bot.new(m.seats[1].id, level or 2, 11)
		send.intent = function(k, v)
			if m.phase ~= "fight" then return end
			if k == "guard" then m.sim:setGuard(m.seats[1].id, v) elseif k == "act" then m.sim:press(m.seats[1].id, v) end
		end
		m:begin()
	end
	function t.step(n, stop, dt)
		dt = dt or 1 / 60
		for i = 1, n do
			t.clock = t.clock + dt
			if t.m and not t.m.over then
				if t.m.phase == "fight" and t.auto then t.auto:step(t.m.sim, dt) end
				t.m:step(dt)
			end
			core:step(dt)
			if stop and stop(t.m, core) then return i end
		end
		return n, true
	end
	function t.board()
		board.CFrame = cam.CFrame * CFrame.new(0, 0, -(H / 200 / math.tan(math.rad(cam.FieldOfView / 2))) * 1.02)
	end
	function t.close()
		T:Destroy()
		for _, n in { "Music", "Sfx", "Voice", "Ambient" } do
			local g = game:GetService("SoundService"):FindFirstChild("Oath" .. n)
			if g then g:Destroy() end
		end
	end
	return t
end
