--!strict
-- OATHSTEEL: shared tuning values. Times are seconds, distances are studs.
local Config = {}

Config.GameName = "OATHSTEEL"

Config.Tick = 1 / 60
Config.SnapshotRate = 30
Config.MoveSendRate = 30

-- Guard directions, always named from the fighter's own point of view.
Config.Dir = { Top = 1, Left = 2, Right = 3 }
Config.Mirror = { 1, 3, 2 } -- my Left is the enemy's Right when we face each other

Config.State = {
	Idle = 0,
	Attack = 1,
	Dodge = 2,
	Stagger = 3, -- hit reaction
	Recoil = 4, -- own attack was blocked
	Parried = 5,
	Grab = 6, -- guardbreak attempt
	Holding = 7,
	Held = 8,
	Thrown = 9,
	Execute = 10,
	Executed = 11,
	Dead = 12,
	Feint = 13,
	Down = 14,
	Wrath = 15,
	Revive = 16, -- helping a fallen friend up
	Cast = 17, -- calling on a feat
	Block = 18, -- the guard has just caught a blow
	Roll = 19,
	Take = 20, -- picking something up, or laying it down
}

-- The clock of the fight, the same for every hero, so it can be learned once.
Config.Combat = {
	-- parry
	ParryEarly = 0.30, -- the heavy button answers a blow from this long before it lands ...
	ParryLate = 0.10, -- ... until this long before it lands
	WindedEarly = 0.40, -- an exhausted fighter swings slowly and is read sooner
	ParryHold = 0.80, -- the weapon stays up after a parry: whatever lands within this time is parried too
	ParriedLight = 0.90, -- after a light was parried: time to start any heavy, which then lands
	ParriedHeavy = 0.60, -- after a heavy was parried: time to start a light
	PunishLight = 16, -- blows up to this strong count as light ones when a heavy was parried
	Ease = 0.07, -- people get this much more room at the late end of a parry, a dodge and a grab break; bots do not
	-- dodge and deflect
	DodgeTime = 0.62,
	DodgeIFrom = 0.166, DodgeITo = 0.30, -- nothing touches a fighter in this part of the dodge
	DodgeAttackFrom = 0.18,
	DeflectFrom = 0.10, DeflectTo = 0.30, -- a dodge into the blow turns it away in this part
	SideStep = 0.4, -- a dodge at least this much to the side counts as a side step; the rest goes forward or back
	RollPress = 0.35, -- the dodge button again within this time, stick back: a roll
	RollTime = 1.4, RollMove = 0.72, RollDistance = 18,
	-- guardbreak
	GrabTime = 0.40, -- from the press until the hand lands
	GrabFast = 0.30, -- the same straight out of a feint
	GrabAgain = 0.90, GrabMiss = 1.00, -- after a miss: until a dodge or another try, until the guard is back
	GrabBounce = 1.00, -- it met somebody who was striking or still shaken
	GrabHeavy = 0.433, GrabLight = 0.10, GrabWinded = 0.60, -- a heavy, a light and an exhausted blow this young are still caught
	GrabRange = 7.5,
	BreakWindow = 0.30, -- the victim may press guardbreak this long after being grabbed
	HoldTime = 0.80,
	Shaken = 0.40, ShakenBy = 0.433, -- both step apart after a broken grab; the one who broke free is ready first
	ThrowDistance = 14,
	ThrowTime = 0.75,
	WallStun = 1.2, -- thrown into a wall or into somebody
	KnockTime = 2.5, -- on the ground: thrown or parried without any breath left
	KnockOpen = 1.9, DownOpen = 0.5, -- a blow still reaches them there for this long; the same after an ordinary fall
	-- feint
	FeintLock = 0.40, -- no feint in the last part of a heavy windup
	FeintTime = 0.24,
	-- how long a blow shakes somebody: until the guard is back, until a dodge, until an own attack.
	-- 1 light blows, 2 zone attacks and heavies that open a chain, 3 heavies that end one
	Hit = { { 0.6, 0.5, 0.6 }, { 0.6, 0.7, 0.8 }, { 0.6, 0.9, 1.0 } },
	Block = { { 0.6, 0.6, 0.6 }, { 0.6, 0.7, 0.7 }, { 0.6, 0.8, 0.8 } },
	BashStun = 0.65, -- a bash opens the guard for exactly one light blow
	ReelMax = 3, -- shaken this often without a break, the next blows no longer move them
	-- the own blow afterwards
	ChainFrom = 0.25, ChainBash = 0.10, ChainMiss = 0.40, -- the next one of a chain, counted from the moment of contact
	OutLight = 0.30, OutHeavy = 0.50, -- a dodge out of it
	GuardBack = 0.20, -- the guard is back this long before the feet are
	RecoilLight = 0.70, -- a guard stopped the light
	RecoilChain = 0.30, -- and the chain goes on from here
	ChipHeavy = 0.16,
	ArmorTaken = 0.8,
	BufferTime = 0.28,
	ZoneMerge = 0.16, -- light and heavy this close together make one zone attack
	BraceSta = 14, -- stamina needed to raise the full guard
	GuardSwitch = 0.10, -- a new guard needs this long before it blocks
	ExecuteWindow = 1.6,
	ExecuteTime = 2.9,
	ExecuteHeal = 35,
	BodyRadius = 1.6,
	Spacing = 4.8, -- two standing fighters never come closer than this, so their models do not merge
	FrontLocked = 0.4, -- a stranger more than this to the side of your enemy is blocked left or right
	FrontFree = 1.05,
	PileSecond = 0.75, PileMore = 0.25, -- blows on somebody whom another fighter has already staggered
	Friendly = 0.2, -- a wide swing does this share of its damage to a friend in its way
	Bold = 1.15, Weak = 0.75, -- damage under a war banner, and after a dread roar
	Edge = 1.55, Stout = 0.65, -- damage dealt with the attack boost, and taken with the defence boost
	Load = 0.75, -- how fast somebody walks who carries an offering
	ReviveTime = 4,
	ReviveRange = 6.5,
	ReviveHealth = 0.5,
	RiseTime = 1.05, -- getting back up, from this moment of being knocked down
	RiseFrom = 0.45,
	CastTime = 0.6,
}

-- One definition for the defender, prediction and the white timing cue.
function Config.directional(move)
	return move.k == "light" or move.k == "heavy"
end
-- ease: the room a person gets; two ticks of it are at the early end, where the network rounds the wrong way
function Config.canParry(move, remaining, ease, winded)
	local c = Config.Combat
	ease = ease or 0
	return Config.directional(move) and remaining >= c.ParryLate - ease and remaining <= (winded and c.WindedEarly or c.ParryEarly) + math.min(ease, 2 * Config.Tick)
end
-- the white flash: a press right now arrives inside that window for certain
function Config.parryCue(move, remaining, winded)
	local c = Config.Combat
	return Config.directional(move) and remaining >= c.ParryLate - c.Ease + 2 * Config.Tick and remaining <= (winded and c.WindedEarly or c.ParryEarly)
end
-- a heavy swing from the side goes on through everybody who stands in its way; a blow from above meets one
function Config.wide(move, dir)
	return move.aoe or move.k == "heavy" and dir ~= 1 and (move.a == "swing" or move.a == "cross" or move.a == "sweep") or false
end
-- the stamina a move costs
function Config.price(move)
	local st = Config.Stamina
	return move.cost or move.zone and st.Zone or move.k == "light" and st.Light or move.k == "heavy" and st.Heavy or st.Bash
end
-- when the guard of a shaken fighter is back, told from how long he is shaken and when he may dodge: a plain blow
-- gives it back sooner than the feet, a bash or a wall takes everything for the whole time
function Config.guardBack(st, len, dodge)
	return st ~= Config.State.Block and dodge >= len and len or math.min(Config.Combat.Hit[1][1], len)
end

-- how long somebody on the ground can still be struck, told from how long he lies there
function Config.lies(len)
	return math.min(len, len >= Config.Combat.KnockTime - 0.05 and Config.Combat.KnockOpen or Config.Combat.DownOpen)
end
-- is this fighter's weapon where it can stop something? r: a row of a snapshot
function Config.covered(r)
	local S = Config.State
	if r.running then return false end
	if r.st == S.Idle or r.st == S.Feint or r.st == S.Block then return true end
	if r.st == S.Stagger then return r.t >= Config.guardBack(r.st, r.len, r.wind) end
	return (r.st == S.Recoil or r.st == S.Attack and r.t > r.wind) and r.t >= r.len - Config.Combat.GuardBack
end
-- seconds that are left to land a blow this fighter can do nothing about; 0 when there are none
function Config.opening(r)
	local S = Config.State
	if r.st == S.Parried or r.st == S.Held then return math.max(0, r.len - r.t) end
	if r.st == S.Down then return math.max(0, Config.lies(r.len) - r.t) end
	-- a plain hit gives the guard back too soon; a bash or a wall does not
	if r.st == S.Stagger and r.wind >= r.len then return math.max(0, r.len - r.t) end
	return 0
end

-- Steel has weight: every contact moves both fighters a little. Studs and seconds.
Config.Knock = {
	Light = 0.8, Heavy = 2.2, -- a clean hit pushes the victim
	Block = 0.5, BlockHeavy = 1.5, -- a guard gives ground
	Recoil = 1.1, Parried = 2.4, -- the attacker is thrown back by a block or a parry
	Time = 0.22,
}

Config.Stamina = {
	Max = 120,
	Regen = 30, -- per second
	RegenDelay = 1.0, -- after an own blow
	DodgePause = 0.4, -- a dodge is free, it only stops the breath for this long
	Light = 12,
	Heavy = 12,
	Bash = 12,
	Zone = 20,
	Grab = 15,
	Feint = 10,
	Throw = 17, Thrown = 20, -- what a throw costs, and what it takes from the one who is thrown
	Roll = 50,
	WindedRegen = 24, -- an empty bar has to fill up completely before the fighter is whole again
	WindedSlow = 1.22,
}

-- Revenge. It fills only for somebody with more enemies on him than the one who strikes him has, in points per point
-- of damage that came at him; so never in a duel.
Config.Wrath = {
	Max = 100,
	Hit = 1, Block = 1, Deflect = 1, Parry = 1.2, Dodge = 0.25,
	PerEnemy = 0.25, -- the third and every further enemy fills it this much faster
	Quiet = 5, Drain = 15.5, -- nobody on him for this long: it empties, per second
	Reach = 20, -- an enemy this close who faces him counts
	Time = 8,
	Shield = 120,
	Damage = 1.3,
	CastTime = 0.9, GuardFrom = 0.1, -- calling on it is a parry on every side that knocks the attacker down
	Blast = 6, -- the ring of light around it
}

-- Accel, Brake and Build are how fast a body follows the stick (higher is snappier): feet push off at
-- once, a stop takes a short step, and a sprint builds up.
Config.Speed = { Forward = 7.2, Strafe = 6.8, Back = 4.6, Sprint = 23, Dodge = 24, Accel = 13, Brake = 11, Build = 3.6, Haste = 1.18 }

-- How strong the bots are, from 1 to 10. Slow stretches their windups, Might scales their damage; from
-- 5 up they fight by exactly the same rules as a person.
Config.Strength = {
	Default = 2,
	Levels = { 2, 5, 8 }, -- the three quick choices; the ten steps below are for fine tuning
	Names = { "Straw Dummy", "Recruit", "Squire", "Fighter", "Soldier", "Veteran", "Champion", "Master", "Warlord", "Oathbound" },
	Notes = {
		"Barely fights back. Hit it as much as you like.", "Slow swings and soft hits. Best place to start.", "Blocks now and then, still slow and gentle.",
		"Starts to string attacks together.", "Fights by your rules, with full damage.", "Blocks half of your attacks and dodges bashes.",
		"Parries, feints and punishes mistakes.", "Reads your guard and hits harder.", "Almost never blocks the wrong side.", "Reacts in a fifth of a second. Good luck.",
	},
	Slow = { 1.7, 1.5, 1.32, 1.15, 1, 1, 1, 1, 1, 1 },
	Might = { 0.45, 0.6, 0.75, 0.88, 1, 1, 1, 1.05, 1.1, 1.18 },
}

Config.Modes = {
	Duel = { Teams = 2, Size = 1, Rounds = 5, En = "DUEL 1v1", note = "One on one, first to three rounds", Ready = true },
	Brawl = { Teams = 2, Size = 2, Rounds = 5, En = "BRAWL 2v2", note = "Two on two, first to three rounds", Ready = true },
	Elimination = { Teams = 2, Size = 4, Rounds = 5, En = "ELIMINATION 4v4", note = "Nobody comes back. First to three rounds", Ready = true },
	Skirmish = { Teams = 2, Size = 4, Rounds = 1, En = "SKIRMISH 4v4", note = "Every fallen enemy counts. First to 1000 points", Ready = true },
	Dominion = { Teams = 2, Size = 4, Rounds = 1, En = "DOMINION 4v4", note = "Hold three zones, break the enemy team", Ready = true },
	Tribute = { Teams = 2, Size = 4, Rounds = 1, En = "TRIBUTE 4v4", note = "Bring three offerings to your shrines", Ready = true },
	Breach = { Teams = 2, Size = 4, Rounds = 1, En = "BREACH 4v4", note = "Bring the ram through two gates and kill the commander, or stop it", Ready = true },
	Story = { Teams = 2, Size = 1, Rounds = 1, En = "STORY", Ready = true, Hidden = true },
	Training = { Teams = 2, Size = 1, Rounds = 1, En = "LESSONS", note = "A partner teaches you every move", Ready = true, Hidden = true },
	Arena = { Teams = 2, Size = 1, Rounds = 1, En = "TRAINING", note = "Any hero against any hero, and the other one does what you say", Ready = true, Hidden = true },
}
-- Dominion, four against four. Points come from zones; at Goal the other team breaks and stays down until it takes
-- ground back. The other big battles below use the same numbers wherever they do not name their own.
Config.Dominion = {
	Goal = 1000,
	ZoneWorth = 100, -- every zone you own counts this much, until you lose it
	Rate = 0.9, Held = 1.5, -- points per second for A and C, and with one of your heroes standing there
	Mid = 1.5, -- the same for B, which nobody has to stand in
	Soldier = 1, -- points for a soldier cut down by a hero
	Capture = 5.5, Drain = 3.5, -- seconds for one hero to fill a zone, and to wipe out the enemy's colour first
	Extra = 0.5, -- each further hero makes it this much faster, up to three
	Respawn = 12, Executed = 3,
	Heal = 3, HealAfter = 3, -- health per second in your own quiet zone, this long after the last blow
	Sight = 38, -- nobody can be locked on from further away
	TimeLimit = 900,
	Intro = 6,
	Wave = 9, Squad = 4, Most = 10, SoldierHp = 30, SoldierSpeed = 8, SoldierHit = 2,
	Renown = { 50, 120, 210, 320 }, -- opens feat 1 to 4
	-- renown for what a hero does; Hold, Defend and Contest are per second inside an own, an own contested and a foreign zone
	Gain = { Soldier = 2, Zone = 10, Kill = 20, Assist = 10, Revive = 20, Hold = 0.7, Defend = 0.6, Contest = 0.5 },
	Reach = 5.5, -- things on the ground can be taken from this far away
	-- boosts lie on the ground from First on and come back Again seconds after somebody took one
	Boost = { First = 20, Again = 30, Take = 1, Time = 40, Heal = 20 },
}
local function big(t) return setmetatable(t, { __index = Config.Dominion }) :: any end
-- four against four without a way back, best of five
Config.Elimination = big({ TimeLimit = 240, Intro = 4 })
-- the points come from whoever falls. Alone: extra for a hero who fights without a friend beside him against one to
-- four enemies; Streak: extra for the second, third ... kill without falling
Config.Skirmish = big({
	Kill = 35, Alone = { 15, 20, 25, 30 }, Streak = { 0, 10, 15, 20, 25, 30 }, Near = 22,
	Soldier = 2, Captain = 25, CaptainHp = 90, CaptainEvery = 4, -- one captain with every fourth wave
	Respawn = 10,
})
-- three offerings, and three shrines for each team. All three in your own shrines start the count
Config.Tribute = big({
	TimeLimit = 600, Respawn = 8, PerOffering = 5, -- a team waits longer for every offering it already has
	First = 30, -- when the offerings appear
	Pick = 1.5, Place = 1, Steal = 3, -- seconds to lift one from the ground, to lay it into a shrine, to rob one
	Lost = 25, -- a dropped one goes back to where it came from after this long
	CountLong = 60, CountShort = 10,
	Wall = 25, WallAfter = 4, WallRate = 5, -- the shield of the second shrine, and how it grows back
	Home = 25, -- renown for an offering brought home
})
-- a siege. Team 1 brings a ram through two gates and kills the commander, team 2 stops it. Times are shorter than in a
-- long evening on a computer, so a match lasts about ten minutes
Config.Breach = big({
	TimeLimit = 900, Respawn = 12, Late = 24, Executed = 3, Sight = 38, -- Late: for the defenders of the last yard
	RamHp = 1900, RamSpeed = 1, Push = 13, -- studs a second, twice as fast with a hero and soldiers beside it and no defender
	Charge = 24, ChargeFast = 12, Hits = 3, -- seconds from one strike against a gate to the next; strikes a gate stands
	Winch = 5, WinchAgain = 30, Pour = 220, PourHero = 45, PourR = 7.5, PourAfter = 0.8, -- the cauldron over a gate
	Load = 1, LoadAgain = 25, Bolt = 38, BoltRam = 90, BoltFar = 62, -- the big crossbows
	Volley = 15, Rain = 14, RainR = 7, -- the archers of whoever holds their post
	Tickets = { { 0.66, 22 }, { 0.33, 15 }, { 0, 6 } }, -- lives of the attackers in the last yard, by what is left of the ram
	Most = 7, Squad = 4, Wave = 8,
	GuardianAgain = 150, GuardianTime = 120, GuardianShield = 50, GuardianGain = 40,
	-- fighters next to the two teams; tough: how much of a blow reaches them
	Guests = { { role = "commander", team = 2, tough = 0.42, home = 12 }, { role = "guardian", team = 3, tough = 0.34, home = 15 } },
})
-- every battle that is fought on a big field, with its numbers
Config.Big = { Breach = Config.Breach, Dominion = Config.Dominion, Elimination = Config.Elimination, Skirmish = Config.Skirmish, Tribute = Config.Tribute } :: { [string]: any }
Config.RoundTime = 300 -- then whoever has more health left wins the round
Config.IntroTime = 3 -- later rounds; the first one also has the entrance
Config.EntranceTime = 3.6
-- the first round waits until every screen has built its fighters, but not for ever
Config.LoadAlone = 150
Config.LoadTogether = 35
Config.RoundEndTime = 5
Config.QueueFill = 12 -- seconds before bots fill an online queue

Config.Arena = { Center = Vector3.new(0, 0, 0), Radius = 40, FloorY = 0, SpawnDistance = 11 }
Config.Stage = Vector3.new(0, 0, 420) -- live main menu set

-- every level is open on every device. Fine: how many fighters wear their full detail at once, the nearest first;
-- Reach: how far from the camera they still do; Depth: a soft background in the fight; Rim: light behind the fighters
Config.Quality = {
	Low = { En = "LOW", note = "For older phones", Particles = 0.35, Shadows = false, Segments = 8, Fine = 0, Reach = 0, Depth = false, Rim = false },
	High = { En = "HIGH", note = "Balanced, spares the battery", Particles = 0.8, Shadows = true, Segments = 12, Fine = 2, Reach = 26, Depth = false, Rim = true },
	Ultra = { En = "ULTRA", note = "The best picture, on every device", Particles = 1.3, Shadows = true, Segments = 18, Fine = 4, Reach = 40, Depth = true, Rim = true },
}
Config.Look = "Ultra" -- what everybody starts with
-- only for players who never chose a level: below Rate frames a second, twice in a row over Span seconds of fighting,
-- the picture goes one step down
Config.Smooth = { Rate = 24, Span = 6, Down = { Ultra = "High", High = "Low" } }

return Config
