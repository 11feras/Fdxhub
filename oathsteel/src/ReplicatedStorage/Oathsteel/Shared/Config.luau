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
}

Config.Combat = {
	ParryEarly = 0.24, -- earliest press before impact that still parries
	ParryLate = 0.02,
	Ease = 0.07, -- people get this much extra room on parry, deflect and grab break; bots do not
	DodgeTime = 0.62,
	DodgeIFrom = 0.08,
	DodgeITo = 0.36,
	DodgeAttackFrom = 0.18,
	SideStep = 0.4, -- a dodge at least this much to the side counts as a side step; the rest goes forward or back
	DeflectFrom = 0.05,
	DeflectTo = 0.24,
	GrabTime = 0.34, -- from the press until the hand lands
	GrabRecover = 0.62,
	GrabRange = 7.5,
	BreakWindow = 0.30, -- victim may press guardbreak this long after being grabbed
	HoldTime = 1.1,
	ThrowDistance = 14,
	ThrowTime = 0.75,
	WallStun = 1.1,
	FeintLock = 0.26, -- no feint in the last part of a heavy windup
	FeintTime = 0.24,
	RecoilLight = 0.52,
	RecoilChain = 0.2, -- after a blocked light the chain goes on from here
	RecoilHeavy = 0.36,
	ParriedLight = 1.05, -- off balance after a light was parried: time to start any heavy, which then lands
	ParriedHeavy = 0.78, -- after a heavy was parried: time to start a light
	PunishLight = 16, -- blows up to this strong count as light ones when a heavy was parried
	StaggerLight = 0.42,
	StaggerHeavy = 0.62,
	ChipHeavy = 0.16,
	ArmorTaken = 0.8,
	BufferTime = 0.28,
	ZoneMerge = 0.16, -- light and heavy this close together make one zone attack
	BraceSta = 14, -- stamina needed to raise the full guard
	GuardSwitch = 0.10, -- a new guard needs this long before it blocks
	ExecuteWindow = 1.6,
	ExecuteTime = 2.9,
	ExecuteHeal = 40,
	BodyRadius = 1.6,
	Spacing = 4.8, -- two standing fighters never come closer than this, so their models do not merge
	FrontLocked = 0.4, -- a stranger more than this to the side of your enemy is blocked left or right
	FrontFree = 1.05,
	PileSecond = 0.75, PileMore = 0.25, -- blows on somebody whom another fighter has already staggered
	Bold = 1.15, Weak = 0.75, -- damage under a war banner, and after a dread roar
	ReviveTime = 3,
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
function Config.canParry(move, remaining, ease)
	return Config.directional(move) and remaining >= Config.Combat.ParryLate and remaining <= Config.Combat.ParryEarly + (ease or 0)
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
	Regen = 17,
	RegenDelay = 0.9,
	Light = 9,
	Heavy = 13,
	Dodge = 13,
	Grab = 11,
	Feint = 9,
	Blocked = 6,
	ParryGain = 16,
	ParriedLoss = 18,
	WindedUntil = 0.4, -- winded fighters recover at this share of the bar
	WindedSlow = 1.22,
}

Config.Wrath = {
	Max = 100,
	PerDamage = 0.75,
	PerBlock = 7,
	PerParry = 12,
	Time = 8,
	Shield = 28,
	Damage = 1.15,
	Taken = 0.85,
	Blast = 9,
	CastTime = 0.5,
	PerEnemy = 0.6, -- every further enemy on you fills it this much faster
}

-- Accel, Brake and Build are how fast a body follows the stick (higher is snappier): feet push off at
-- once, a stop takes a short step, and a sprint builds up.
Config.Speed = { Forward = 8.6, Strafe = 7.4, Back = 6.4, Sprint = 17.5, Dodge = 17, Accel = 13, Brake = 11, Build = 4.5, Haste = 1.18 }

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
	Duel = { Teams = 2, Size = 1, Rounds = 3, En = "DUEL 1v1", note = "One on one, first to two rounds", Ready = true },
	Brawl = { Teams = 2, Size = 2, Rounds = 3, En = "BRAWL 2v2", note = "Two on two, first to two rounds", Ready = true },
	Dominion = { Teams = 2, Size = 4, Rounds = 1, En = "DOMINION 4v4", note = "Hold three zones, break the enemy team", Ready = true },
	Story = { Teams = 2, Size = 1, Rounds = 1, En = "STORY", Ready = true, Hidden = true },
	Training = { Teams = 2, Size = 1, Rounds = 1, En = "LESSONS", note = "A partner teaches you every move", Ready = true, Hidden = true },
	Arena = { Teams = 2, Size = 1, Rounds = 1, En = "TRAINING", note = "Any hero against any hero, and the other one does what you say", Ready = true, Hidden = true },
}
-- Dominion, four against four. Points come from zones and fallen soldiers; at Goal the other team breaks
-- and stays down until it takes ground back.
Config.Dominion = {
	Goal = 1000,
	ZoneWorth = 100, -- every zone you own counts this much, until you lose it
	Rate = 1, Boost = 1, -- points per second for A and C; a hero standing there adds the boost
	Soldier = 2, -- points for a soldier cut down by a hero
	Capture = 5.5, Drain = 3.5, -- seconds for one hero to fill a zone, and to wipe out the enemy's colour first
	Extra = 0.5, -- each further hero makes it this much faster, up to three
	Respawn = 12, Executed = 3,
	Heal = 3, HealAfter = 3, -- health per second in your own quiet zone, this long after the last blow
	Sight = 38, -- nobody can be locked on from further away
	TimeLimit = 900,
	Intro = 6,
	Wave = 9, Squad = 4, Most = 10, SoldierHp = 30, SoldierSpeed = 8, SoldierHit = 2,
	Renown = { 50, 120, 210, 320 }, -- opens feat 1 to 4
	Gain = { Soldier = 3, Zone = 20, Kill = 20, Assist = 10, Execute = 5, Revive = 15, Hold = 1 },
}
Config.RoundTime = 150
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
