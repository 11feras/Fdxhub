-- OATHSTEEL: owns matches. Each match has one simulation stepped at 60 Hz, sends snapshots to its
-- own players only, and runs the round flow: intro, fight, round end, next round, result.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Oathsteel"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Heroes = require(Shared.Heroes)
local Sim = require(Shared.CombatSim)
local Codec = require(Shared.NetCodec)
local BotBrain = require(script.Parent.BotBrain)

local Match = {}
Match.__index = Match

-- gaps in the arena wall where a throw means death; must match World.Ledges on the client
Match.Ledges = { { -0.42, 0.42 }, { 2.72, -2.72 } }

-- seats: { {player=Player?, hero, skin, level}, ... } two teams, filled 1,2,1,2...
function Match.new(id, modeName, seats, net)
	local mode = Config.Modes[modeName]
	local self = setmetatable({
		id = id, mode = mode, modeName = modeName, net = net, seats = seats, bots = {}, slots = {}, fighters = {},
		score = { 0, 0 }, round = 0, phase = "intro", clock = 0, acc = 0, snap = 0, time = 0, over = false,
		sim = Sim.new({ radius = Config.Arena.Radius, ledges = Match.Ledges }),
	}, Match)
	for i, seat in seats do
		seat.slot = i
		seat.team = (i - 1) % 2 + 1
		local fid = "s" .. i
		seat.id = fid
		self.slots[fid] = i
		self.fighters[i] = self.sim:add(fid, seat.hero, seat.team, 0, 0, 0)
		if not seat.player then self.bots[#self.bots + 1] = BotBrain.new(fid, seat.level or 2, os.time() * 31 + i * 7919 + id * 101) end
	end
	self:startRound()
	return self
end

function Match:send(...)
	for _, seat in self.seats do
		if seat.player then self.net.event(seat.player, ...) end
	end
end

function Match:roster()
	local out = {}
	for i, s in self.seats do
		out[i] = { slot = i, team = s.team, hero = s.hero, skin = s.skin or 1, name = s.player and s.player.DisplayName or Heroes.ById[s.hero].person, bot = s.player == nil }
	end
	return out
end

function Match:begin()
	for _, seat in self.seats do
		if seat.player then
			self.net.event(seat.player, "match", { mode = self.modeName, you = seat.slot, roster = self:roster(), score = self.score, round = self.round, intro = Config.IntroTime })
		end
	end
end

function Match:startRound()
	self.round = self.round + 1
	self.phase, self.clock = "intro", Config.IntroTime
	self.sim.frozen = true
	local per = self.mode.Size
	for i, seat in self.seats do
		local row = (i - 1) // 2
		local side = seat.team == 1 and 1 or -1
		local x = per > 1 and (row - (per - 1) / 2) * 7 or 0
		self.sim:reset(seat.id, x, side * Config.Arena.SpawnDistance, side == 1 and 0 or math.pi)
	end
	for _, seat in self.seats do
		local foe = self.sim:nearestEnemy(self.sim.f[seat.id])
		if foe then self.sim:lock(seat.id, foe.id) end
	end
	self.sim:drain()
	if self.round > 1 then self:send("round", { round = self.round, score = self.score, intro = Config.IntroTime }) end
end

function Match:alive(team)
	local n, hp = 0, 0
	for _, f in self.fighters do
		if f.team == team and not f.dead then
			n = n + 1
			hp = hp + f.hp / f.maxHp
		end
	end
	return n, hp
end

function Match:executing()
	for _, f in self.fighters do
		if f.st == Config.State.Execute or f.exec then return true end
	end
	return false
end

function Match:endRound(winner)
	self.phase, self.clock = "roundEnd", Config.RoundEndTime
	if winner > 0 then self.score[winner] = self.score[winner] + 1 end
	local need = math.ceil((self.mode.Rounds + 1) / 2)
	local final = winner > 0 and self.score[winner] >= need
	self.final = final
	for _, f in self.fighters do self.sim:setMove(f.id, 0, 0, false) end
	self:send(final and "result" or "roundEnd", { winner = winner, score = self.score })
end

function Match:tick(dt)
	if self.phase ~= "over" and self.phase ~= "intro" and self.phase ~= "roundEnd" then
		for _, b in self.bots do b:step(self.sim, dt) end
	end
	self.sim:step(dt)
	local ev = self.sim:drain()
	if #ev > 0 then
		local out = {}
		for _, e in ev do
			local c = table.clone(e)
			c.id, c.by, c.on = self.slots[e.id], e.by and self.slots[e.by], e.on and self.slots[e.on]
			out[#out + 1] = c
		end
		self:send("fx", out)
	end
	self.clock = self.clock - dt
	if self.phase == "intro" then
		if self.clock <= 0 then
			self.sim.frozen = false
			self.phase, self.clock = "fight", Config.RoundTime
			self:send("fight", { time = Config.RoundTime })
		end
	elseif self.phase == "fight" then
		local a, ha = self:alive(1)
		local b, hb = self:alive(2)
		if (a == 0 or b == 0) and not self:executing() then
			self:endRound(a > 0 and 1 or b > 0 and 2 or 0)
		elseif self.clock <= 0 and not self:executing() then
			self:endRound(ha > hb and 1 or hb > ha and 2 or 0)
		end
	elseif self.phase == "roundEnd" and self.clock <= 0 then
		if self.final then
			self.phase, self.over = "over", true
		else
			self:startRound()
		end
	end
end

function Match:step(dt)
	self.acc = math.min(self.acc + dt, 0.25)
	while self.acc >= Config.Tick and not self.over do
		self.acc = self.acc - Config.Tick
		self.time = self.time + Config.Tick
		self:tick(Config.Tick)
	end
	self.snap = self.snap + dt
	if self.snap >= 1 / Config.SnapshotRate then
		self.snap = self.snap % (1 / Config.SnapshotRate)
		local b = Codec.pack(self.sim, self.fighters, self.slots, self.time)
		for _, seat in self.seats do
			if seat.player then self.net.snapshot(seat.player, b) end
		end
	end
end

function Match:seatOf(player)
	for _, s in self.seats do
		if s.player == player then return s end
	end
	return nil
end

-- A leaving player's fighter is taken over by a bot, so nobody's match breaks.
function Match:leave(player)
	local seat = self:seatOf(player)
	if not seat then return end
	seat.player = nil
	self.sim:setMove(seat.id, 0, 0, false)
	self.bots[#self.bots + 1] = BotBrain.new(seat.id, 2, os.time())
	for _, s in self.seats do
		if s.player then return end
	end
	self.over = true
end

return Match
