--!strict
-- OATHSTEEL: shared tuning values. Times are seconds, distances are studs.
local Config = {}

Config.GameName = "OATHSTEEL"
Config.GameNameAr = "قَسَم الفولاذ"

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
}

Config.Combat = {
	ParryEarly = 0.24, -- earliest press before impact that still parries
	ParryLate = 0.02,
	Ease = 0.07, -- people get this much extra room on parry, deflect and grab break; bots do not
	DodgeTime = 0.62,
	DodgeIFrom = 0.08,
	DodgeITo = 0.36,
	DodgeAttackFrom = 0.18,
	DeflectFrom = 0.05,
	DeflectTo = 0.24,
	GrabTime = 0.38,
	GrabRecover = 0.62,
	GrabRange = 7.5,
	BreakWindow = 0.30, -- victim may press guardbreak this long after being grabbed
	HoldTime = 1.0,
	ThrowDistance = 14,
	ThrowTime = 0.75,
	WallStun = 1.1,
	FeintLock = 0.26, -- no feint in the last part of a heavy windup
	FeintTime = 0.24,
	RecoilLight = 0.52,
	RecoilHeavy = 0.36,
	ParriedLight = 0.72,
	ParriedHeavy = 0.95,
	StaggerLight = 0.42,
	StaggerHeavy = 0.62,
	ChipHeavy = 0.16,
	ArmorTaken = 0.8,
	BufferTime = 0.28,
	GuardSwitch = 0.10, -- a new guard needs this long before it blocks
	ExecuteWindow = 1.6,
	ExecuteTime = 2.9,
	ExecuteHeal = 40,
	BodyRadius = 1.6,
	Spacing = 4.8, -- two standing fighters never come closer than this, so their models do not merge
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
}

Config.Speed = { Forward = 8.4, Strafe = 7.0, Back = 6.2, Sprint = 17, Dodge = 17 }

Config.Modes = {
	Duel = { Teams = 2, Size = 1, Rounds = 3, En = "DUEL 1v1", Ar = "مبارزة 1 ضد 1", Ready = true },
	Brawl = { Teams = 2, Size = 2, Rounds = 3, En = "BRAWL 2v2", Ar = "اشتباك 2 ضد 2", Ready = true },
	Conquest = { Teams = 2, Size = 4, Rounds = 1, En = "BANNERS 4v4", Ar = "الرايات 4 ضد 4", Ready = false },
	Story = { Teams = 2, Size = 1, Rounds = 1, En = "STORY", Ar = "القصة", Ready = true, Hidden = true },
	Training = { Teams = 2, Size = 1, Rounds = 1, En = "TRAINING", Ar = "التدريب", Ready = true, Hidden = true },
}
Config.RoundTime = 150
Config.IntroTime = 3 -- later rounds; the first one also has the entrance
Config.EntranceTime = 5.2
Config.RoundEndTime = 5
Config.QueueFill = 12 -- seconds before bots fill an online queue

Config.Arena = { Center = Vector3.new(0, 0, 0), Radius = 40, FloorY = 0, SpawnDistance = 11 }
Config.Stage = Vector3.new(0, 0, 420) -- live main menu set

Config.Quality = {
	Low = { En = "LOW (Mobile)", Ar = "منخفضة (للجوال)", Particles = 0.35, CapeSegments = 1, Shadows = false, Segments = 8 },
	High = { En = "HIGH", Ar = "عالية", Particles = 0.8, CapeSegments = 3, Shadows = true, Segments = 12 },
	Ultra = { En = "ULTRA (PC only)", Ar = "ألترا (للبي سي فقط)", Particles = 1.3, CapeSegments = 4, Shadows = true, Segments = 18 },
}

return Config
