-- OATHSTEEL server entry: lobby, matchmaking with bot fill, and the match loop.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Root = game:GetService("ReplicatedStorage"):WaitForChild("Oathsteel")
local Config = require(Root.Shared.Config)
local Heroes = require(Root.Shared.Heroes)
local Match = require(script.Parent.MatchService)
local Guard = require(script.Parent.Guard)
local Remotes = Root.Remotes

Players.CharacterAutoLoads = false -- the game draws its own warriors, never Roblox avatars
-- the arena is saved in the place; rebuild it if someone deleted it or synced code only
if not workspace:FindFirstChild("OathWorld") then require(Root.Client.World).build() end

local bad = Heroes.validate()
if #bad > 0 then warn("[Oathsteel] hero data problems: " .. table.concat(bad, "; ")) end

local net = {
	event = function(player, ...) Remotes.Event:FireClient(player, ...) end,
	snapshot = function(player, b) Remotes.Snapshot:FireClient(player, b) end,
}
local matches, matchOf, queues = {}, {}, {}
local nextId = 0
local rng = Random.new()

local function randomHero()
	return Heroes.List[rng:NextInteger(1, #Heroes.List)].id
end

local function open(modeName, people, level, foe)
	local mode = Config.Modes[modeName]
	local seats = {}
	for _, p in people do seats[#seats + 1] = { player = p.player, hero = p.hero, skin = p.skin } end
	while #seats < mode.Teams * mode.Size do
		seats[#seats + 1] = { hero = (#seats == 1 and foe) or randomHero(), skin = rng:NextInteger(1, 3), level = level }
	end
	nextId = nextId + 1
	local m = Match.new(nextId, modeName, seats, net)
	matches[nextId] = m
	for _, p in people do matchOf[p.player] = m end
	m:begin()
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
	if not Guard.allow(player, "lobby", 6, 1.5) then return end
	if what == "play" then
		local r = Guard.request(data)
		if not r or matchOf[player] then return end
		unqueue(player)
		local ticket = { player = player, hero = r.hero, skin = r.skin, level = r.level, at = os.clock() }
		if r.online then
			local q = queues[r.mode] or {}
			queues[r.mode] = q
			q[#q + 1] = ticket
			net.event(player, "queued", { fill = Config.QueueFill })
		else
			open(r.mode, { ticket }, r.level, r.foe)
		end
	elseif what == "leave" then
		leave(player)
		net.event(player, "lobby")
	end
end)

Remotes.Intent.OnServerEvent:Connect(function(player, kind, value)
	if not Guard.allow(player, "intent", 30, 24) then return end
	local m = matchOf[player]
	local seat = m and m:seatOf(player)
	if not seat or m.phase ~= "fight" then return end
	if kind == "guard" then
		local d = Guard.dir(value)
		if d then m.sim:setGuard(seat.id, d) end
	elseif kind == "act" then
		local a = Guard.action(value)
		if a then m.sim:press(seat.id, a) end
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
	if not mx or not seat or m.phase ~= "fight" then return end
	m.sim:setMove(seat.id, mx, mz, sprint == true)
end)

Players.PlayerRemoving:Connect(function(player)
	leave(player)
	Guard.forget(player)
end)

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
end)
