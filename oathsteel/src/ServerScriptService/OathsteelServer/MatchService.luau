-- OATHSTEEL: owns matches. Each match has one simulation stepped at 60 Hz, sends snapshots to its
-- own players only, and runs the round flow: intro, fight, round end, next round, result. In the big battles the rules
-- of the mode (Shared.Dominion, Shared.Elimination ...) decide when a round is over and who has won it.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Oathsteel"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Heroes = require(Shared.Heroes)
local Sim = require(Shared.CombatSim)
local Codec = require(Shared.NetCodec)
local Maps = require(Shared.Maps)
local Field = require(Shared.Field)
local Rules = {}
for name in Config.Big do Rules[name] = require(Shared[name]) end
local BotBrain = require(script.Parent.BotBrain)
local BotOrders = require(script.Parent.BotOrders)
local Trainer = require(script.Parent.Trainer)
local Partner = require(script.Parent.Partner)

local Match = {}
Match.__index = Match

-- a ground never changes, so all matches on it share one
local fields = {}
local function fieldOf(ground)
	if ground.siege then return Field.new(ground) end -- gates open in it
	fields[ground] = fields[ground] or Field.new(ground)
	return fields[ground]
end

-- seats: { {player=Player?, hero, skin, level, team?, power?, wrath?, name?}, ... }; without a team
-- they are filled 1,2,1,2... stand: the first team wins by staying alive for that many seconds.
-- rules: what the partner in the training arena does
function Match.new(id, modeName, seats, net, map, stand, rules)
	local mode = Config.Modes[modeName]
	map = Maps.fits(map, modeName) and map or Maps.of(modeName)[1]
	local ground = Maps.ground(map, modeName)
	local big = Config.Big[modeName]
	local self = setmetatable({
		id = id, mode = mode, modeName = modeName, net = net, seats = seats, bots = {}, slots = {}, fighters = {}, map = map, ground = ground,
		score = { 0, 0 }, round = 0, phase = "intro", clock = 0, acc = 0, snap = 0, time = 0, over = false, sent = 0,
		sim = Sim.new({ field = fieldOf(ground), sight = big and big.Sight or nil, revives = mode.Size > 1 }), stand = stand or nil,
	}, Match)
	if big then
		self.dom = Rules[modeName].new(self.sim, ground, os.time() * 7 + id * 131)
		self.captains = { BotOrders.new(self.dom, 1), BotOrders.new(self.dom, 2), big.Guests and BotOrders.new(self.dom, 3) }
	end
	-- the commander and the guardian of a siege sit behind the eight
	for _, x in big and big.Guests or {} do
		table.insert(seats, { hero = x.role == "commander" and ground.commander or ground.keeper, skin = 1, team = x.team, role = x.role, home = x.home, level = 6, name = x.role == "commander" and "THE COMMANDER" or "THE GUARDIAN" })
	end
	for i, seat in seats do
		seat.slot = i
		seat.team = seat.team or (i - 1) % 2 + 1
		local fid = "s" .. i
		seat.id = fid
		self.slots[fid] = i
		self.fighters[i] = self.sim:add(fid, seat.hero, seat.team, 0, 0, 0)
		if self.dom then self.dom:join(fid, seat.role) end
		if not seat.player and modeName == "Training" then
			self.trainer = Trainer.new(fid, seats[1].id, function(d) self:send("drill", d) end)
		elseif not seat.player and modeName == "Arena" then
			self.partner = Partner.new(fid, seats[1].id, rules, seat.level, os.time() * 31 + id * 101)
		elseif not seat.player then
			BotBrain.shape(self.fighters[i], self:recruit(seat, seat.level, os.time() * 31 + i * 7919 + id * 101).level)
		end
	end
	self.loading, self.patience = {}, self:solo() and Config.LoadAlone or Config.LoadTogether
	for _, seat in seats do if seat.player then self.loading[seat.player] = true end end
	self:startRound()
	return self
end

-- a bot takes this seat; in a big battle it also gets a captain
function Match:recruit(seat, level, seed)
	local b = BotBrain.new(seat.id, level, seed)
	self.bots[#self.bots + 1] = b
	if self.captains then
		local p = seat.role and (seat.role == "commander" and self.ground.throne or self.ground.guardian)
		self.captains[seat.team]:enlist(b, p and { x = p.x, z = p.z, r = seat.home })
	end
	return b
end

-- only a player who is alone against bots may stop the clock or change how strong they are
function Match:solo()
	local n = 0
	for _, s in self.seats do if s.player then n = n + 1 end end
	return n == 1
end
function Match:pause(on)
	if on and (not self:solo() or self.phase == "over") then return end
	if (self.paused or false) == on then return end
	self.paused = on
	self:send("pause", { on = on })
end
function Match:setStrength(n)
	if not self:solo() then return end
	if self.partner then self.partner:setStrength(n) end
	for _, b in self.bots do
		local seat = self.seats[self.slots[b.id]]
		b:setStrength(n + (seat.role and 1 or seat.shift or 0))
		BotBrain.shape(self.sim.f[b.id], b.level)
	end
end

-- the training arena: new orders for the partner, or everybody back to the start
function Match:setRules(rules)
	if not self.partner then return end
	self.partner:tell(rules)
	self:send("rules", self.partner.rules)
end
function Match:again()
	if self.partner and self.phase == "fight" then self.partner:again(self.sim, self.spots) end
end

function Match:send(...)
	for _, seat in self.seats do
		if seat.player then self.net.event(seat.player, ...) end
	end
end

function Match:roster()
	local out = {}
	for i, s in self.seats do
		out[i] = { slot = i, team = s.team, role = s.role, hero = s.hero, skin = s.skin or 1, name = s.player and s.player.DisplayName or s.name or Heroes.ById[s.hero].person, bot = s.player == nil, hp = self.fighters[i].maxHp }
	end
	return out
end

function Match:begin()
	for _, seat in self.seats do
		if seat.player then
			self.net.event(seat.player, "match", { mode = self.modeName, map = self.map, you = seat.slot, roster = self:roster(), score = self.score, round = self.round, intro = self.clock, rules = self.partner and self.partner.rules })
		end
	end
end

-- a player's screen has built every fighter; the entrance starts for all at once, with the slowest one
function Match:loaded(player)
	if not self.loading then return end
	self.loading[player] = nil
	if next(self.loading) == nil then self:enter() end
end
function Match:enter()
	self.loading = nil
	self:send("enter", { round = self.round, intro = self.clock })
end

function Match:startRound()
	self.round = self.round + 1
	self.phase, self.clock = "intro", self.dom and self.dom.D.Intro or self.partner and 1.6 or self.round == 1 and Config.EntranceTime or Config.IntroTime
	self.sim.frozen = true
	if self.dom then
		-- in the first round everyone already stands where he starts
		if self.round > 1 then
			self.dom:restart()
			self:send("round", { round = self.round, score = self.score, intro = self.clock })
		end
		self.sim:drain()
		self.dom:drain()
		return
	end
	local size, placed = { 0, 0 }, { 0, 0 }
	for _, seat in self.seats do size[seat.team] = size[seat.team] + 1 end
	for _, seat in self.seats do
		local team = seat.team
		local side = team == 1 and 1 or -1
		local x = (placed[team] - (size[team] - 1) / 2) * 7
		placed[team] = placed[team] + 1
		self.spots = self.spots or {}
		self.spots[seat.id] = { x, side * (self.partner and math.min(self.ground.spawn, 7) or self.ground.spawn), side == 1 and 0 or math.pi }
		self.sim:reset(seat.id, table.unpack(self.spots[seat.id]))
		local f = self.sim.f[seat.id]
		-- story opponents may be tougher; health travels in one byte, so it is capped
		f.maxHp = math.min(250, math.floor(f.maxHp * (seat.power or 1)))
		f.hp, f.wrath = f.maxHp, seat.wrath or 0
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

-- a boss with half its health gone breaks free in a rage and fights a step harder from then on
function Match:rage()
	for _, seat in self.seats do
		local f = seat.boss and not seat.raged and self.sim.f[seat.id]
		if f and not f.dead and f.hp <= f.maxHp * 0.5 then
			if f.wrathT > 0 then
				seat.raged = true
				for _, b in self.bots do
					if b.id == seat.id then
						b:setStrength(math.min(10, b.level + 1))
						BotBrain.shape(f, b.level)
					end
				end
				self:send("rage", { slot = seat.slot })
			else
				f.wrath = 100
				self.sim:press(seat.id, "wrath")
			end
		end
	end
end

function Match:executing()
	for _, f in self.fighters do
		if f.st == Config.State.Execute or f.exec then return true end
	end
	return false
end

function Match:endRound(winner)
	self.phase, self.clock = "roundEnd", Config.RoundEndTime
	local final, table_ = true, self.dom and self:tally() or nil
	if self.dom and self.mode.Rounds == 1 then
		self.score = { self.dom.score[1], self.dom.score[2] }
	else
		if winner > 0 then self.score[winner] = self.score[winner] + 1 end
		final = winner > 0 and self.score[winner] >= math.ceil((self.mode.Rounds + 1) / 2)
	end
	self.final = final
	for _, f in self.fighters do self.sim:setMove(f.id, 0, 0, false) end
	self:send(final and "result" or "roundEnd", { winner = winner, score = self.score, tally = table_ })
	if final and self.net.finished then self.net.finished(self, winner) end
end

-- what everybody did, in slot order: kills, assists, deaths, zones, soldiers, revives, renown
function Match:tally()
	local out = {}
	for i, seat in self.seats do
		local w = self.dom.who[seat.id]
		if seat.role then continue end
		out[i] = { w.kills, w.assists, w.deaths, w.caps, w.culled, w.raised, math.floor(w.renown) }
	end
	return out
end
-- messages name slots, not the ids of the simulation
function Match:slotted(list)
	local out = {}
	for i, e in list do
		local c = table.clone(e)
		c.id, c.by, c.on = e.id and self.slots[e.id], e.by and (self.slots[e.by] or e.by), e.on and self.slots[e.on]
		out[i] = c
	end
	return out
end

function Match:tick(dt)
	if self.phase ~= "over" and self.phase ~= "intro" and self.phase ~= "roundEnd" then
		for _, c in self.captains or {} do c:step(dt) end
		for _, b in self.bots do b:step(self.sim, dt) end
		if self.trainer then self.trainer:step(self.sim, dt) end
		if self.partner and self.phase == "fight" then self.partner:step(self.sim, dt, self.spots) end
	end
	self.sim:step(dt)
	local ev = self.sim:drain()
	if self.trainer and self.phase == "fight" then self.trainer:watch(ev) end
	if #ev > 0 then self:send("fx", self:slotted(ev)) end
	if self.dom and self.phase == "fight" then
		self.dom:step(dt, ev)
		local said = self.dom:drain()
		if #said > 0 then self:send("dom", self:slotted(said)) end
	end
	self.clock = self.clock - dt
	if self.phase == "intro" then
		if self.clock <= 0 then
			self.sim.frozen = false
			self.phase, self.clock = "fight", self.dom and self.dom.D.TimeLimit or self.stand or Config.RoundTime
			self:send("fight", { time = self.clock })
		end
	elseif self.phase == "fight" and self.dom then
		if self.dom.winner then self:endRound(self.dom.winner) end
	elseif self.phase == "fight" and self.trainer then
		if self.trainer.finished and not self:executing() then self:endRound(1) end
	elseif self.phase == "fight" and self.partner then
		self.clock = Config.RoundTime -- it ends when the player has had enough
	elseif self.phase == "fight" then
		local a, ha = self:alive(1)
		local b, hb = self:alive(2)
		if (a == 0 or b == 0) and not self:executing() then
			self:endRound(a > 0 and 1 or b > 0 and 2 or 0)
		elseif self.clock <= 0 and not self:executing() then
			self:endRound((self.stand or ha > hb) and 1 or hb > ha and 2 or 0)
		else
			self:rage()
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
	if self.loading then
		self.patience = self.patience - dt
		if self.patience > 0 then return end
		self:enter()
	end
	if self.paused then return end
	self.acc = math.min(self.acc + dt, 0.25)
	while self.acc >= Config.Tick and not self.over do
		self.acc = self.acc - Config.Tick
		self.time = self.time + Config.Tick
		self:tick(Config.Tick)
	end
	-- people answer attacks they see late; the allowance uses the engine's own ping and is capped
	self.pingAt = (self.pingAt or 0) - dt
	if self.pingAt <= 0 then
		self.pingAt = 1
		for i, seat in self.seats do
			local f = self.fighters[i]
			f.ease = seat.player and Config.Combat.Ease or nil
			f.lag = seat.player and self.net.ping and math.clamp(self.net.ping(seat.player), 0, 0.2) or nil
		end
	end
	self.snap = self.snap + dt
	if self.snap >= 1 / Config.SnapshotRate then
		self.snap = self.snap % (1 / Config.SnapshotRate)
		-- soldiers move slowly: every second snapshot carries them
		self.sent = self.sent + 1
		local b = Codec.pack(self.sim, self.fighters, self.slots, self.time, self.dom, self.sent % 2 == 1)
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
	self:pause(false)
	self.pingAt = 0
	self.sim:setMove(seat.id, 0, 0, false)
	self:recruit(seat, 5, os.time())
	self:send("swap", { slot = seat.slot })
	self:loaded(player)
	for _, s in self.seats do
		if s.player then return end
	end
	self.over = true
end

return Match
