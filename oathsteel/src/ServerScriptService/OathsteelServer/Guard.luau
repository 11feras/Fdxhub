--!strict
-- OATHSTEEL: everything a client sends passes through here first. Clients only ever send intent;
-- positions, damage and results are decided by the simulation.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Oathsteel"):WaitForChild("Shared")
local Config = require(Shared.Config) :: any
local Heroes = require(Shared.Heroes) :: any
local Story = require(Shared.Story) :: any
local Maps = require(Shared.Maps) :: any
local Practice = require(Shared.Practice) :: any

local Guard = {}
Guard.now = os.clock -- tests run on their own clock

local ACTIONS = { light = true, heavy = true, gb = true, dodge = true, feint = true, special = true, wrath = true, zone = true, bash = true, full = true, open = true }
type Bucket = { tokens: number, at: number }
local buckets: { [Player]: { [string]: Bucket } } = {}

function Guard.allow(player: Player, kind: string, capacity: number, refill: number): boolean
	local mine = buckets[player]
	if not mine then
		mine = {}
		buckets[player] = mine
	end
	local now = Guard.now()
	local b = mine[kind]
	if not b then
		b = { tokens = capacity, at = now }
		mine[kind] = b
	end
	b.tokens = math.min(capacity, b.tokens + (now - b.at) * refill)
	b.at = now
	if b.tokens < 1 then return false end
	b.tokens -= 1
	return true
end

function Guard.forget(player: Player)
	buckets[player] = nil
end

local function finite(n: unknown): boolean
	return type(n) == "number" and n == n and math.abs(n) < 1e6
end

function Guard.action(a: unknown): string?
	return if type(a) == "string" and ACTIONS[a] then a else nil
end
function Guard.dir(d: unknown): number?
	return if d == 1 or d == 2 or d == 3 then d :: number else nil
end
function Guard.feat(n: unknown): number?
	return if n == 1 or n == 2 or n == 3 or n == 4 then n :: number else nil
end
function Guard.move(x: unknown, z: unknown): (number?, number?)
	if not finite(x) or not finite(z) then return nil, nil end
	return math.clamp(x :: number, -1, 1), math.clamp(z :: number, -1, 1)
end
function Guard.slot(s: unknown): number?
	return if finite(s) and (s :: number) % 1 == 0 and (s :: number) >= 0 and (s :: number) <= 16 then s :: number else nil
end

function Guard.strength(n: unknown): number?
	return if finite(n) and (n :: number) >= 1 and (n :: number) <= 10 then math.floor(n :: number) else nil
end

-- A lobby request: which mode, hero, skin, bot strength and whether to look for real opponents.
function Guard.request(r: any): any?
	if type(r) ~= "table" then return nil end
	local mode = type(r.mode) == "string" and Config.Modes[r.mode]
	if not mode or not mode.Ready then return nil end
	if type(r.hero) ~= "string" or not Heroes.ById[r.hero] then return nil end
	-- a story request names a step; whether it is unlocked is checked against the saved progress
	local story = nil
	if r.mode == "Story" then
		if not finite(r.story) or r.story % 1 ~= 0 or not Story.Steps[r.story] then return nil end
		story = r.story
	end
	local foe = type(r.foe) == "string" and Heroes.ById[r.foe] and r.foe or nil
	return {
		mode = r.mode,
		hero = r.hero,
		skin = (r.skin == 2 or r.skin == 3) and r.skin or 1,
		level = Guard.strength(r.level) or Config.Strength.Default,
		online = r.online == true and not mode.Hidden,
		foe = foe,
		foeSkin = (r.foeSkin == 2 or r.foeSkin == 3) and r.foeSkin or 1,
		rules = r.mode == "Arena" and Practice.clean(r.rules) or nil,
		story = story,
		-- the wished battlefield; nil lets the server pick one
		map = if type(r.map) == "string" and Maps.fits(r.map, r.mode) then r.map else nil,
	}
end

return Guard
