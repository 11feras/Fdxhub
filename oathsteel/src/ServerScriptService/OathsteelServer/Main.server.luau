-- OATHSTEEL server entry: lobby, matchmaking with bot fill, and the match loop.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Root = game:GetService("ReplicatedStorage"):WaitForChild("Oathsteel")
local Config = require(Root.Shared.Config)
local Heroes = require(Root.Shared.Heroes)
local Match = require(script.Parent.MatchService)
local Guard = require(script.Parent.Guard)
local Profile = require(script.Parent.Profile)
local ArtStore = require(script.Parent.ArtStore)
local Story = require(Root.Shared.Story)
local Maps = require(Root.Shared.Maps)
local Remotes = Root.Remotes

Players.CharacterAutoLoads = false -- the game draws its own warriors, never Roblox avatars
-- the arena is saved in the place; rebuild what is missing if someone deleted it or synced code only
local World = require(Root.Client.World)
local Land = require(Root.Client.Land)
if not workspace:FindFirstChild("OathWorld") then World.build()
elseif not workspace.OathWorld:GetAttribute("Land") then task.defer(World.land) end

Remotes.Art.OnServerInvoke = ArtStore.answer

local bad = Heroes.validate()
if #bad > 0 then warn("[Oathsteel] hero data problems: " .. table.concat(bad, "; ")) end

local function sendProfile(player)
	local p = Profile.get(player)
	if p then Remotes.Event:FireClient(player, "profile", { story = p.story, wins = p.wins, losses = p.losses, trained = p.trained, hero = p.hero, skin = p.skin, set = p.set, saved = Profile.saved(player) }) end
end

local losses = {} -- story defeats in a row on the same step, for this session
local net = {
	event = function(player, ...) Remotes.Event:FireClient(player, ...) end,
	snapshot = function(player, b) Remotes.Snapshot:FireClient(player, b) end,
	ping = function(player)
		local ok, p = pcall(player.GetNetworkPing, player)
		return ok and p or 0
	end,
	-- progress is written from the server's own result, never from a client message
	finished = function(m, winner)
		for _, seat in m.seats do
			if seat.player then
				local won = seat.team == winner
				if m.modeName == "Training" then Profile.trained(seat.player)
				elseif m.modeName == "Story" then
					local t = losses[seat.player]
					losses[seat.player] = not won and { step = m.story, n = (t and t.step == m.story and t.n or 0) + 1 } or nil
					if won then Profile.story(seat.player, m.story) end
				else Profile.result(seat.player, won) end
				sendProfile(seat.player)
			end
		end
	end,
}
local matches, matchOf, queues = {}, {}, {}
local nextId = 0
local waiting = {} -- players whose story request is waiting for their saved progress
local rng = Random.new()

-- a hero for a bot; in a big match everybody is somebody else as long as there are heroes left
local function randomHero(seats)
	local taken, free = {}, {}
	for _, s in seats do taken[s.hero] = true end
	for _, h in Heroes.List do if not taken[h.id] then free[#free + 1] = h.id end end
	return #free > 0 and free[rng:NextInteger(1, #free)] or Heroes.List[rng:NextInteger(1, #Heroes.List)].id
end

-- one of the wishes, or any battlefield that fits; the training keeps to the first one, the story goes where the chapter is
local function pickMap(modeName, people)
	local wishes = {}
	for _, p in people do if Maps.fits(p.map, modeName) then wishes[#wishes + 1] = p.map end end
	if #wishes == 0 then wishes = Maps.of(modeName) end
	return Config.Modes[modeName].Hidden and wishes[1] or wishes[rng:NextInteger(1, #wishes)]
end

local function open(modeName, people, level, foe)
	local mode = Config.Modes[modeName]
	local seats = {}
	for _, p in people do seats[#seats + 1] = { player = p.player, hero = p.hero, skin = p.skin } end
	local own = people[1]
	if modeName == "Story" then
		local lost = losses[own.player]
		for _, f in Story.friends(own.story, level) do
			f.team = 1
			seats[#seats + 1] = f
		end
		for _, f in Story.foes(own.story, own.hero, own.skin, lost and lost.step == own.story and lost.n, level) do
			f.team = 2
			seats[#seats + 1] = f
		end
	elseif modeName == "Training" then
		seats[2] = { hero = "Quillon", skin = 1, team = 2, name = "Trainer" }
	elseif modeName == "Arena" then
		seats[2] = { hero = foe or randomHero(seats), skin = own.foeSkin, team = 2, level = level }
	end
	while #seats < mode.Teams * mode.Size do
		seats[#seats + 1] = { hero = (#seats == 1 and foe) or randomHero(seats), skin = rng:NextInteger(1, 3), level = level }
	end
	nextId = nextId + 1
	local step = modeName == "Story" and Story.Steps[own.story]
	local m = Match.new(nextId, modeName, seats, net, step and Story.Chapters[step.chapter].map or pickMap(modeName, people), step and step.stand, own.rules)
	m.story = own.story
	matches[nextId] = m
	for _, p in people do matchOf[p.player] = m end
	m:begin()
end

-- in a test in Studio the land of the newest match lies on the server as well (see Client.Land)
local STUDIO = RunService:IsStudio()
local laid = "Causeway"
local function lay()
	local last = 0
	for id in matches do last = math.max(last, id) end
	local m = matches[last]
	local key = m and m.map .. (m.ground.zones and "+" or "") or "Causeway"
	if key == laid then return end
	laid = key
	local models = Root:FindFirstChild("Models")
	Land.lay(m and m.map or "Causeway", m and m.modeName, models ~= nil and models:FindFirstChild("Grounds") ~= nil)
end

local function unqueue(player)
	for _, q in queues do
		for i = #q, 1, -1 do
			if q[i].player == player then table.remove(q, i) end
		end
	end
end

local function leave(player)
	unqueue(player)
	local m = matchOf[player]
	matchOf[player] = nil
	if m then m:leave(player) end
end

Remotes.Lobby.OnServerEvent:Connect(function(player, what, data)
	if what == "ping" then
		if type(data) == "number" and Guard.allow(player, "ping", 3, 1) then Remotes.Event:FireClient(player, "pong", data) end
		return
	end
	-- entering, stopping, resuming and leaving have their own budget: a busy menu must never freeze a fight
	if what == "pause" or what == "leave" or what == "ready" then
		if not Guard.allow(player, "room", 8, 3) then return end
	elseif not Guard.allow(player, "lobby", 8, 2) then
		return
	end
	if what == "play" then
		local r = Guard.request(data)
		if not r then return end
		if matchOf[player] then
			-- in the training arena the heroes can be changed at any moment: a new match takes the place of the old one
			if r.mode ~= "Arena" or matchOf[player].modeName ~= "Arena" then return end
			leave(player)
		end
		if r.story then
			-- saved progress may still be loading when an eager player presses the button
			if waiting[player] then return end
			waiting[player] = true
			for _ = 1, 80 do
				if Profile.get(player) or not player.Parent then break end
				task.wait(0.1)
			end
			waiting[player] = nil
			local p = Profile.get(player)
			if not player.Parent or matchOf[player] then return end
			if not p or r.story > p.story + 1 then
				net.event(player, "lobby", { left = true }) -- gives the menu back at once
				return
			end
		end
		unqueue(player)
		local ticket = { player = player, story = r.story, hero = r.hero, skin = r.skin, level = r.level, map = r.map, foeSkin = r.foeSkin, rules = r.rules, at = os.clock() }
		if r.online then
			local q = queues[r.mode] or {}
			queues[r.mode] = q
			q[#q + 1] = ticket
			net.event(player, "queued", { fill = Config.QueueFill })
		else
			open(r.mode, { ticket }, r.level, r.foe)
		end
	elseif what == "ready" then
		local m = matchOf[player]
		if m then m:loaded(player) end
	elseif what == "leave" then
		leave(player)
		net.event(player, "lobby", { left = true })
	elseif what == "hello" then
		Profile.load(player)
		sendProfile(player)
	elseif what == "settings" then
		Profile.settings(player, data)
	elseif what == "pause" then
		local m = matchOf[player]
		if m then m:pause(data == true) end
	elseif what == "strength" then
		local n, m = Guard.strength(data), matchOf[player]
		if n and m then m:setStrength(n) end
	elseif what == "rules" then
		local m = matchOf[player]
		if m and m.partner then m:setRules(data) end
	elseif what == "again" then
		local m = matchOf[player]
		if m then m:again() end
	end
end)

Remotes.Intent.OnServerEvent:Connect(function(player, kind, value, n, x, z)
	if not Guard.allow(player, "intent", 30, 24) then return end
	local m = matchOf[player]
	local seat = m and m:seatOf(player)
	if not seat then return end
	-- tells the player's own screen which of its button presses are already part of a snapshot
	if type(n) == "number" and n >= 0 and n <= 255 then m.sim.f[seat.id].ack = math.floor(n) end
	-- letting go of the full guard always counts, or it would still be up in the next round
	if kind == "act" and value == "open" then return m.sim:press(seat.id, "open") end
	if m.phase ~= "fight" or m.paused then return end
	if kind == "guard" then
		local d = Guard.dir(value)
		if d then m.sim:setGuard(seat.id, d) end
	elseif kind == "act" then
		local a = Guard.action(value)
		-- a dodge brings the stick with it: the last movement packet may be late or lost
		local mx, mz = Guard.move(x, z)
		if a == "dodge" and mx then m.sim:setMove(seat.id, mx, mz) end
		if a then m.sim:press(seat.id, a) end
	elseif kind == "feat" then
		local f = Guard.feat(value)
		if f and m.dom then m.dom:feat(seat.id, f) end
	elseif kind == "lock" then
		local s = Guard.slot(value)
		local target = s and s > 0 and m.seats[s]
		m.sim:lock(seat.id, target and target.id or nil)
	end
end)

Remotes.Move.OnServerEvent:Connect(function(player, x, z, sprint)
	if not Guard.allow(player, "move", 50, 45) then return end
	local mx, mz = Guard.move(x, z)
	local m = matchOf[player]
	local seat = m and m:seatOf(player)
	if not mx or not seat or m.phase ~= "fight" or m.paused then return end
	m.sim:setMove(seat.id, mx, mz, sprint == true)
end)

Players.PlayerRemoving:Connect(function(player)
	leave(player)
	Guard.forget(player)
	losses[player] = nil
	Profile.forget(player)
end)

Profile.run()

RunService.Heartbeat:Connect(function(dt)
	for modeName, q in queues do
		local mode = Config.Modes[modeName]
		local need = mode.Teams * mode.Size
		if #q >= need or (q[1] and os.clock() - q[1].at >= Config.QueueFill) then
			local people = {}
			for _ = 1, math.min(need, #q) do people[#people + 1] = table.remove(q, 1) end
			open(modeName, people, people[1].level)
		end
	end
	for id, m in matches do
		local ok, err = xpcall(m.step, debug.traceback, m, dt)
		if not ok then
			warn("[Oathsteel] match " .. id .. " stopped: " .. tostring(err))
			m.over = true
		end
		if m.over then
			matches[id] = nil
			for _, seat in m.seats do
				if seat.player and matchOf[seat.player] == m then
					matchOf[seat.player] = nil
					net.event(seat.player, "lobby")
				end
			end
		end
	end
	if STUDIO then lay() end
end)
