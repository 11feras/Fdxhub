--!strict
-- OATHSTEEL: feats, the help a hero earns with renown during Dominion. Each kind of hero has a row of
-- four; renown opens them one after the other. What they do is written in Dominion.luau.
local Feats = {}

export type Kind = { En: string, note: string, cd: number?, passive: boolean?, r: number?, delay: number?, time: number?, ground: boolean? }

-- cd: seconds until it can be used again; r, delay, time: size, warning and length of the ones that
-- happen on the ground
Feats.Kinds = {
	Mend = { En = "SECOND WIND", note = "Heals you by 35 over a few seconds", cd = 50 },
	Skin = { En = "IRON SKIN", note = "The next 35 damage do nothing", cd = 55 },
	Swift = { En = "SWIFT FEET", note = "You run faster for 12 seconds", cd = 40 },
	Knife = { En = "THROWN KNIFE", note = "Hits an enemy from far away", cd = 40 },
	Flask = { En = "FIRE FLASK", note = "Sets the ground in front of you on fire", cd = 60, r = 7, delay = 0.55, time = 5, ground = true },
	Banner = { En = "WAR BANNER", note = "Friends near it hit harder and heal", cd = 80, r = 13, delay = 0, time = 16, ground = true },
	Roar = { En = "DREAD ROAR", note = "Enemies near you lose stamina and hit softly", cd = 65, r = 16 },
	Medic = { En = "FIELD MEDIC", note = "You revive faster and with more health", passive = true },
	Reaper = { En = "REAPER", note = "Every soldier you cut down heals you", passive = true },
	Arrows = { En = "ARROW STORM", note = "Three volleys of arrows on the place ahead", cd = 105, r = 11, delay = 1.7, time = 2.4, ground = true },
	Stones = { En = "FALLING STONES", note = "A catapult strikes the place ahead", cd = 115, r = 10, delay = 2.3, time = 0.1, ground = true },
} :: { [string]: Kind }

-- a fixed order gives every kind a number, so messages stay short
Feats.Order = { "Mend", "Skin", "Swift", "Knife", "Flask", "Banner", "Roar", "Medic", "Reaper", "Arrows", "Stones" }

Feats.Sets = {
	Vanguard = { "Reaper", "Skin", "Banner", "Stones" },
	Heavy = { "Mend", "Skin", "Roar", "Stones" },
	Assassin = { "Swift", "Knife", "Flask", "Arrows" },
	Support = { "Medic", "Mend", "Banner", "Arrows" },
}
Feats.Class = {
	Quillon = "Vanguard", GaleReaper = "Vanguard", Wukong = "Vanguard", Saltcrow = "Vanguard", SamoomFaris = "Vanguard",
	Bellwarden = "Heavy", Portcullis = "Heavy", Floebreaker = "Heavy", BullKing = "Heavy", Anchorman = "Heavy",
	Sealhunter = "Assassin", EmberLantern = "Assassin", PaperCrane = "Assassin", Nezha = "Assassin", NightJasmine = "Assassin",
	Candlebearer = "Support", Runewife = "Support", Harpooner = "Support", IronJailer = "Support", IronFan = "Support",
}

function Feats.of(hero: string): { string }
	return (Feats.Sets :: any)[(Feats.Class :: any)[hero] or "Vanguard"]
end

return Feats
