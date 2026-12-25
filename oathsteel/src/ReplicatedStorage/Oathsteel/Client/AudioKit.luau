-- OATHSTEEL audio: layered metal, per-hero voices and an original generated score. Uses only sounds
-- that ship with the engine, so nothing has to be uploaded. To use your own music, put sound ids
-- you own in AudioKit.Tracks; recorded hero voices go in Voices.Recorded.
local SoundService = game:GetService("SoundService")
local AudioKit = {}

AudioKit.Tracks = { menu = "", fight = "" }

local S = "rbxasset://sounds/"
local F = {
	slash = S .. "swordslash.wav", lunge = S .. "swordlunge.wav", draw = S .. "unsheath.wav", steps = S .. "action_footsteps_plastic.mp3",
	splash = S .. "impact_water.mp3", hit = S .. "hit.wav", collide = S .. "collide.wav", grunt = S .. "uuhhh.mp3", ouch = S .. "ouch.ogg", effort = S .. "action_jump.mp3",
	cloth = S .. "action_get_up.mp3", bass = S .. "bass.wav", ping = S .. "electronicpingshort.wav", flash = S .. "flashbulb.wav", plunk = S .. "Kerplunk.wav",
	boom = S .. "Rocket shot.wav", blast = S .. "impact_explosion_03.mp3", land = S .. "action_jump_land.mp3", click = S .. "clickfast.wav", switch = S .. "switch.wav",
	ui = S .. "button.wav", wet = S .. "splat.wav", ghost = S .. "HalloweenGhost.wav", chain = S .. "Rubber band.wav", shot = S .. "Shoulder fired rocket.wav",
	air = S .. "action_falling.ogg",
}

local Voices = require(script.Parent.Voices)
AudioKit.Lines = Voices.Lines

local groups, pool, at = {}, {}, 0
local folder, host
local rng = Random.new()

function AudioKit.start(parent)
	folder = Instance.new("Folder")
	folder.Name = "OathAudio"
	folder.Parent = parent
	for _, n in { "Music", "Sfx", "Voice", "Ambient" } do
		local g = SoundService:FindFirstChild("Oath" .. n) or Instance.new("SoundGroup")
		g.Name, g.Volume = "Oath" .. n, 1
		g.Parent = SoundService
		groups[n] = g
	end
	if not groups.Sfx:FindFirstChildOfClass("ReverbSoundEffect") then
		local r = Instance.new("ReverbSoundEffect")
		r.DecayTime, r.WetLevel, r.DryLevel, r.Density, r.Diffusion = 1.7, -18, 0, 1, 1
		r.Parent = groups.Sfx
		local c = Instance.new("CompressorSoundEffect")
		c.Threshold, c.Ratio, c.Attack, c.Release, c.GainMakeup = -16, 4, 0.004, 0.12, 3
		c.Parent = groups.Sfx
		local m = Instance.new("ReverbSoundEffect")
		m.DecayTime, m.WetLevel, m.DryLevel = 4.5, -7, 0
		m.Parent = groups.Music
	end
	for i = 1, 28 do
		local p = Instance.new("Part")
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency, p.Size = true, false, false, false, 1, Vector3.new(0.1, 0.1, 0.1)
		p.Name = "Voice"
		p.Parent = folder
		local s = Instance.new("Sound")
		s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, 14, 150
		local e = Instance.new("EqualizerSoundEffect")
		e.Parent = s
		s.Parent = p
		pool[i] = { p, s, e }
	end
	host = Instance.new("Folder")
	host.Name = "Flat"
	host.Parent = folder
end

function AudioKit.volume(name, v)
	if groups[name] then groups[name].Volume = v end
end

-- o: pos, vol, rate, vary, low, high (EQ gain in dB), from (start offset), cut (stop after)
function AudioKit.play(name, o)
	if not folder then return end
	o = o or {}
	local p, s, e
	if o.pos then
		at = at % #pool + 1
		p, s, e = table.unpack(pool[at])
		p.Position = o.pos
		s:Stop()
	else
		s = Instance.new("Sound")
		e = nil
		s.Parent = host
		game:GetService("Debris"):AddItem(s, 8)
	end
	s.SoundId = o.id or F[name]
	s.SoundGroup = groups[o.group or "Sfx"]
	s.Volume = o.vol or 0.6
	s.PlaybackSpeed = (o.rate or 1) * (1 + rng:NextNumber(-1, 1) * (o.vary or 0.06))
	if e then e.LowGain, e.MidGain, e.HighGain = o.low or 0, o.mid or 0, o.high or 0 end
	s.TimePosition = o.from or 0
	s:Play()
	if o.cut then task.delay(o.cut, function() if s.Parent then s:Stop() end end) end
	return s
end
local play = AudioKit.play

---------------------------------------------------------------- combat layers
local WEIGHT = { heavy2 = 0.62, pole = 0.86, sword2 = 0.92, sword1 = 1.05, shield = 0.95, offhand = 1.08, dual = 1.25 }

function AudioKit.swing(class, heavy, pos)
	local r = WEIGHT[class] or 1
	play(heavy and "lunge" or "slash", { pos = pos, vol = heavy and 0.5 or 0.38, rate = r * (heavy and 0.8 or 1.1), high = -4 })
end
-- staff: hard wood took the blow, so it knocks instead of ringing
function AudioKit.block(heavy, pos, staff)
	if staff then
		play("collide", { pos = pos, vol = heavy and 0.85 or 0.6, rate = heavy and 1.35 or 1.7, low = 4, high = -4 })
		play("click", { pos = pos, vol = 0.7, rate = heavy and 0.42 or 0.55, low = 4 })
		play("draw", { pos = pos, vol = 0.2, rate = 2.1, cut = 0.14 })
		return
	end
	play("draw", { pos = pos, vol = 0.5, rate = 1.9, cut = 0.22, high = 3 })
	play("hit", { pos = pos, vol = heavy and 0.75 or 0.5, rate = heavy and 0.75 or 1.05 })
	play("collide", { pos = pos, vol = heavy and 0.6 or 0.32, rate = heavy and 0.8 or 1.2, low = 3 })
end
function AudioKit.parry(pos)
	-- the blow itself, the scrape of the edges, and a blade that rings like a bell: tones that do not fit
	-- together, each a little later and softer than the one before
	play("hit", { pos = pos, vol = 1, rate = 0.62, low = 6 })
	play("collide", { pos = pos, vol = 0.5, rate = 1.5, high = 4 })
	play("draw", { pos = pos, vol = 1, rate = 1.42, high = 6 })
	play("draw", { pos = pos, vol = 0.55, rate = 2.35, high = 7 })
	for i, r in { 1.16, 1.83, 2.71, 3.9 } do
		task.delay((i - 1) * 0.012, function() play("ping", { pos = pos, vol = 0.2 - i * 0.03, rate = r, vary = 0.01, high = 4 }) end)
	end
	task.delay(0.09, function() play("draw", { pos = pos, vol = 0.3, rate = 2.1, high = 8, from = 0.05 }) end)
end
function AudioKit.hurt(heavy, pos)
	play("wet", { pos = pos, vol = heavy and 0.55 or 0.35, rate = heavy and 0.75 or 1.05, high = -8 })
	play("hit", { pos = pos, vol = heavy and 0.8 or 0.5, rate = heavy and 0.55 or 0.8, low = 5, high = -6 })
end
-- the thud of a staff on a body
function AudioKit.thud(heavy, pos)
	play("collide", { pos = pos, vol = heavy and 0.8 or 0.5, rate = heavy and 0.75 or 1.05, low = 6, high = -8 })
	play("land", { pos = pos, vol = heavy and 0.6 or 0.35, rate = heavy and 0.9 or 1.25, low = 4 })
	play("click", { pos = pos, vol = 0.4, rate = 0.5 })
end
-- one footfall cut from the walking loop. How the ground answers: rate, bass, treble, loudness
local M = Enum.Material
local GROUND = {
	stone = { 0.9, 3, -3, 1 }, snow = { 0.62, 5, -14, 1.15 }, grass = { 0.72, 2, -10, 0.9 }, wood = { 0.78, 8, -5, 1.2 },
}
local UNDER = {
	[M.Snow] = "snow", [M.Ice] = "stone", [M.Glacier] = "stone", [M.Grass] = "grass", [M.LeafyGrass] = "grass", [M.Ground] = "grass", [M.Mud] = "grass",
	[M.Sand] = "snow", [M.Wood] = "wood", [M.WoodPlanks] = "wood",
}
-- what lies under a foot
function AudioKit.under(pos)
	local ok, hit = pcall(function() return workspace:Raycast(pos + Vector3.new(0, 1.5, 0), Vector3.new(0, -5, 0)) end)
	return ok and hit and UNDER[hit.Material] or "stone"
end
function AudioKit.step(pos, run)
	local kind = AudioKit.under(pos)
	local g = GROUND[kind]
	play("steps", { pos = pos, vol = (run and 0.3 or 0.16) * g[4], rate = g[1] * (run and 1.05 or 0.95), from = rng:NextInteger(0, 5) * 0.36, cut = 0.2, vary = 0.12, low = g[2], high = g[3] })
	-- armour moves with every step; dry snow and grass add a rustle of their own
	if run or kind == "snow" or kind == "grass" then play("cloth", { pos = pos, vol = run and 0.08 or 0.05, rate = kind == "snow" and 2.2 or 1.6, cut = 0.16 }) end
	if run then play("draw", { pos = pos, vol = 0.03, rate = 2.6, cut = 0.08, high = 4 }) end
	return kind
end
function AudioKit.one(kind, pos)
	if kind == "dodge" then play("cloth", { pos = pos, vol = 0.35, rate = 1.35, cut = 0.35 }) play("slash", { pos = pos, vol = 0.12, rate = 0.7, high = -8 })
	elseif kind == "roll" then -- cloth and armour go over the shoulder and come down again
		play("cloth", { pos = pos, vol = 0.5, rate = 0.95, cut = 0.6 })
		task.delay(0.18, function() play("land", { pos = pos, vol = 0.4, rate = 1.05, high = -4 }) play("draw", { pos = pos, vol = 0.1, rate = 1.5, cut = 0.2 }) end)
		task.delay(0.62, function() play("land", { pos = pos, vol = 0.3, rate = 1.3 }) end)
	elseif kind == "grab" then -- a body behind a shield runs into armour, and the guard cracks
		play("collide", { pos = pos, vol = 0.95, rate = 0.8, low = 7 })
		play("hit", { pos = pos, vol = 0.6, rate = 0.5, low = 5 })
		play("draw", { pos = pos, vol = 0.45, rate = 0.8, cut = 0.25, high = 3 })
	elseif kind == "break" then play("hit", { pos = pos, vol = 0.7, rate = 1.1 }) play("draw", { pos = pos, vol = 0.35, rate = 2, cut = 0.2 })
	elseif kind == "throw" then play("lunge", { pos = pos, vol = 0.35, rate = 0.6, high = -8 }) play("land", { pos = pos, vol = 0.6, rate = 0.8 })
	elseif kind == "clatter" then play("draw", { pos = pos, vol = 0.4, rate = 1.7, cut = 0.3 }) play("hit", { pos = pos, vol = 0.25, rate = 1.5 })
	elseif kind == "wall" then play("collide", { pos = pos, vol = 0.95, rate = 0.55, low = 7 }) play("land", { pos = pos, vol = 0.8, rate = 0.6 })
	elseif kind == "shot" then play("shot", { pos = pos, vol = 0.75, rate = 2.1, cut = 0.5 }) play("flash", { pos = pos, vol = 0.9, rate = 0.6 })
	elseif kind == "chain" then play("chain", { pos = pos, vol = 0.4, rate = 1.2 }) play("draw", { pos = pos, vol = 0.3, rate = 1.1, cut = 0.4 })
	elseif kind == "wrath" then play("blast", { pos = pos, vol = 0.9, rate = 0.8, low = 6 }) play("bass", { pos = pos, vol = 0.9, rate = 0.4 })
	elseif kind == "fire" then play("boom", { pos = pos, vol = 0.18, rate = 1.8, cut = 0.8, high = -8 })
	elseif kind == "warn" then play("draw", { pos = pos, vol = 0.4, rate = 2.7, cut = 0.16, high = 4 })
	elseif kind == "dry" then play("click", { pos = pos, vol = 0.6, rate = 0.8 })
	elseif kind == "reload" then play("switch", { pos = pos, vol = 0.5, rate = 1.1 })
	elseif kind == "fall" then play("land", { pos = pos, vol = 0.9, rate = 0.5, low = 6 })
	-- things that break: boards, clay, a piece that comes down somewhere, a bell
	elseif kind == "wood" then
		play("collide", { pos = pos, vol = 0.85, rate = 1.3, low = 5, high = -2 })
		play("hit", { pos = pos, vol = 0.55, rate = 0.85, high = -6 })
		for i = 1, 3 do task.delay(0.12 + i * 0.13, function() play("collide", { pos = pos, vol = 0.24 - i * 0.05, rate = rng:NextNumber(1.7, 2.4), cut = 0.2 }) end) end
	elseif kind == "clay" then
		play("flash", { pos = pos, vol = 0.6, rate = 0.8, high = -4 })
		play("collide", { pos = pos, vol = 0.45, rate = 2.1 })
		for i = 1, 3 do task.delay(0.1 + i * 0.1, function() play("click", { pos = pos, vol = 0.3, rate = rng:NextNumber(0.9, 1.6) }) end) end
	elseif kind == "knock" then play("collide", { pos = pos, vol = 0.16, rate = rng:NextNumber(1.6, 2.4), cut = 0.18 })
	elseif kind == "bell" then for i, q in { { 0.32, 0.8 }, { 0.64, 0.4 }, { 0.87, 0.3 }, { 1.3, 0.16 } } do task.delay(i * 0.004, function() play("ping", { pos = pos, vol = q[2], rate = q[1], vary = 0, low = 4 }) end) end play("collide", { pos = pos, vol = 0.5, rate = 0.8 })
	elseif kind == "stone" then play("collide", { pos = pos, vol = 0.4, rate = 1.1 }) play("draw", { pos = pos, vol = 0.35, rate = 1.9, cut = 0.2, high = 4 })
	elseif kind == "stance" then play("draw", { pos = pos, vol = 0.25, rate = 1.25, cut = 0.3 })
	elseif kind == "feint" then play("cloth", { pos = pos, vol = 0.22, rate = 1.7, cut = 0.2 })
	-- Dominion: feats, soldiers and helping hands
	elseif kind == "help" then play("cloth", { pos = pos, vol = 0.4, rate = 0.9, cut = 0.5 }) play("draw", { pos = pos, vol = 0.12, rate = 1.3, cut = 0.2 })
	elseif kind == "raise" then play("cloth", { pos = pos, vol = 0.5, rate = 1.1 }) play("bass", { pos = pos, vol = 0.5, rate = 1.5 })
	elseif kind == "cast" then play("lunge", { pos = pos, vol = 0.3, rate = 0.75, high = -6 })
	elseif kind == "Mend" then for i, r in { 1, 1.26, 1.5 } do task.delay(i * 0.09, function() play("bass", { pos = pos, vol = 0.4, rate = r * 1.3, vary = 0 }) end) end
	elseif kind == "Skin" then play("draw", { pos = pos, vol = 0.6, rate = 0.8, high = 3 }) play("collide", { pos = pos, vol = 0.6, rate = 0.7, low = 5 })
	elseif kind == "Swift" then play("slash", { pos = pos, vol = 0.4, rate = 0.55, high = -4 }) play("cloth", { pos = pos, vol = 0.4, rate = 1.5 })
	elseif kind == "Knife" then play("slash", { pos = pos, vol = 0.5, rate = 1.7 })
	elseif kind == "Flask" then play("lunge", { pos = pos, vol = 0.35, rate = 0.9 })
	elseif kind == "burst" then play("boom", { pos = pos, vol = 0.5, rate = 1.3, cut = 1.4, high = -6 }) play("plunk", { pos = pos, vol = 0.5, rate = 1.6 })
	elseif kind == "Banner" then play("land", { pos = pos, vol = 0.8, rate = 0.8, low = 4 }) play("bass", { pos = pos, vol = 0.7, rate = 0.75 })
	elseif kind == "Roar" then play("grunt", { pos = pos, vol = 1, rate = 0.42, low = 6 }) play("blast", { pos = pos, vol = 0.45, rate = 0.6, low = 6, high = -8 })
	elseif kind == "volley" then for i = 1, 4 do task.delay(i * 0.05, function() play("slash", { pos = pos, vol = 0.4, rate = rng:NextNumber(1.6, 2.3) }) end) end play("hit", { pos = pos, vol = 0.45, rate = 1.5 })
	elseif kind == "crash" then play("blast", { pos = pos, vol = 1, rate = 0.7, low = 7 }) play("collide", { pos = pos, vol = 1, rate = 0.4, low = 7 })
	elseif kind == "soldier" then play("draw", { pos = pos, vol = 0.14, rate = rng:NextNumber(1.8, 2.6), cut = 0.14 }) play("hit", { pos = pos, vol = 0.1, rate = 1.4 })
	elseif kind == "take" then play("cloth", { pos = pos, vol = 0.35, rate = 0.8, cut = 0.5 }) play("click", { pos = pos, vol = 0.2, rate = 0.7 })
	elseif kind == "boost" then for i, r in { 1, 1.34, 1.78 } do task.delay((i - 1) * 0.07, function() play("bass", { pos = pos, vol = 0.45, rate = r * 1.4, vary = 0 }) end) end play("draw", { pos = pos, vol = 0.35, rate = 1.5, cut = 0.4 })
	elseif kind == "casket" then play("land", { pos = pos, vol = 0.7, rate = 0.9 }) play("ping", { pos = pos, vol = 0.18, rate = 0.8 })
	elseif kind == "rammed" then play("boom", { pos = pos, vol = 0.9, rate = 0.62 }) play("land", { pos = pos, vol = 0.9, rate = 0.55 }) play("collide", { pos = pos, vol = 0.5, rate = 0.6 })
	elseif kind == "gate" then play("blast", { pos = pos, vol = 1, rate = 0.7 }) play("boom", { pos = pos, vol = 0.8, rate = 0.5 }) for i = 1, 4 do task.delay(i * 0.16, function() play("land", { pos = pos, vol = 0.8, rate = rng:NextNumber(0.5, 0.8) }) end) end
	elseif kind == "pour" then play("slash", { pos = pos, vol = 0.6, rate = 0.45 }) play("blast", { pos = pos, vol = 0.5, rate = 1.3 })
	elseif kind == "bolt" then play("draw", { pos = pos, vol = 0.7, rate = 0.7 }) play("slash", { pos = pos, vol = 0.7, rate = 0.6 }) play("land", { pos = pos, vol = 0.7, rate = 0.8 })
	elseif kind == "chop" then play("land", { pos = pos, vol = 0.6, rate = 1.25 }) play("hit", { pos = pos, vol = 0.35, rate = 0.8 })
	elseif kind == "clang" then play("collide", { pos = pos, vol = 0.5, rate = 1.5 }) play("ping", { pos = pos, vol = 0.25, rate = 1.2 })
	elseif kind == "cull" then play("wet", { pos = pos, vol = 0.3, rate = 1.1, high = -8 }) play("ouch", { pos = pos, vol = 0.22, rate = rng:NextNumber(0.8, 1.1) }) end
end
-- horns over the whole field, two or three notes that say what happened without a look at the screen
local CALLS = {
	taken = { { 0, 0 }, { 0.2, 7 } }, lost = { { 0, 3 }, { 0.24, -4 } }, level = { { 0, 7 }, { 0.13, 12 } },
	breaking = { { 0, 0 }, { 0.26, 5 }, { 0.52, 12 } }, broken = { { 0, 0 }, { 0.34, -2 }, { 0.68, -5 } }, rally = { { 0, 5 }, { 0.2, 9 }, { 0.4, 12 } },
}
function AudioKit.horn(kind)
	for _, n in CALLS[kind] or {} do
		task.delay(n[1], function()
			play("bass", { vol = 0.75, rate = 2 ^ (n[2] / 12), vary = 0 })
			play("bass", { vol = 0.4, rate = 2 ^ ((n[2] + 7) / 12), vary = 0 })
		end)
	end
end
function AudioKit.ui(kind)
	if kind == "go" then
		play("draw", { vol = 0.6, rate = 0.9 })
		play("bass", { vol = 0.6, rate = 0.5 })
	elseif kind == "hover" then play("click", { vol = 0.08, rate = 1.4 })
	elseif kind == "guard" then play("cloth", { vol = 0.06, rate = 2.1, cut = 0.12 })
	elseif kind == "tick" then play("switch", { vol = 0.35, rate = 1.5, vary = 0 })
	elseif kind == "page" then play("cloth", { vol = 0.14, rate = 1.5, cut = 0.25 })
	elseif kind == "win" then
		for i, r in { 0.5, 0.63, 0.75, 1 } do task.delay((i - 1) * 0.13, function() play("bass", { vol = 0.5, rate = r, vary = 0, group = "Music" }) end) end
		play("draw", { vol = 0.6, rate = 1.1 })
	elseif kind == "lose" then
		for i, r in { 0.6, 0.5, 0.4 } do task.delay((i - 1) * 0.28, function() play("bass", { vol = 0.5, rate = r, vary = 0, group = "Music" }) end) end
	else play("switch", { vol = 0.25, rate = 0.9 }) end
end
-- two soft beats, felt more than heard
function AudioKit.heart(v)
	play("collide", { vol = 0.22 + 0.25 * v, rate = 0.36, vary = 0, cut = 0.16 })
	task.delay(0.19, function() play("collide", { vol = 0.14 + 0.18 * v, rate = 0.31, vary = 0, cut = 0.16 }) end)
end
function AudioKit.drum(big)
	play("collide", { vol = big and 0.9 or 0.45, rate = big and 0.32 or 0.42, group = "Music", vary = 0.02 })
	if big then play("bass", { vol = 0.8, rate = 0.3, group = "Music", vary = 0 }) end
end

---------------------------------------------------------------- voices
local speech, out = {}, nil
local speechOff, fails, queue, working = false, 0, {}, false -- two failed loads in a row turn speech off instead of flooding Output
local function speaker(heroId, kind)
	local key = heroId .. kind
	if speech[key] ~= nil then return speech[key] end
	local L = AudioKit.Lines[heroId]
	speech[key] = false
	pcall(function()
		if not out then
			out = Instance.new("AudioDeviceOutput")
			out.Parent = folder
		end
		local t = Instance.new("AudioTextToSpeech")
		pcall(function() t.AutoLocalize = false end) -- the words are already in the right language
		t.Text, t.VoiceId, t.Pitch, t.Speed, t.Volume = L.own[kind], Voices.of(heroId), L.pitch, L.speed, 1.6
		t.Parent = folder
		local w = Instance.new("Wire")
		w.SourceInstance, w.TargetInstance = t, out
		w.Parent = t
		local r = t:LoadAsync()
		if r == Enum.AssetFetchStatus.Success then
			speech[key] = t
			fails = 0
		else
			fails = fails + 1
			speechOff = fails >= 2
			t:Destroy()
		end
	end)
	return speech[key]
end
-- Roblox reads about six lines a minute for each player, so the lines that are heard first are asked for first
local asked, RANK = {}, { intro = 1, cry = 2, kill = 3, wrath = 4 }
local function patience()
	local now = os.clock()
	while asked[1] and now - asked[1] > 62 do table.remove(asked, 1) end
	return #asked >= 6 and 62 - (now - asked[1]) or 0
end
function AudioKit.warm(heroId)
	if speechOff or not Voices.of(heroId) then return end
	for _, k in Voices.Kinds do
		if not Voices.recorded(heroId, k) and speech[heroId .. k] == nil then queue[#queue + 1] = { heroId, k, #queue } end
	end
	table.sort(queue, function(a, b)
		local x, y = RANK[a[2]], RANK[b[2]]
		return x < y or x == y and a[3] < b[3]
	end)
	if working then return end
	working = true
	task.spawn(function()
		while #queue > 0 and not speechOff do
			local rest = patience()
			if rest > 0 then
				task.wait(math.min(rest, 5)) -- somebody else's first words may come in between
				continue
			end
			local q = table.remove(queue, 1)
			if speech[q[1] .. q[2]] == nil then
				asked[#asked + 1] = os.clock()
				speaker(q[1], q[2])
				task.wait(0.3)
			end
		end
		table.clear(queue)
		working = false
	end)
end
local function tone(heroId)
	return 2 ^ (AudioKit.Lines[heroId].pitch / 16)
end
-- Speaks an original line. Returns its words; if speech is not available the hero grunts instead.
function AudioKit.say(heroId, kind, pos)
	local L = AudioKit.Lines[heroId]
	local key = heroId .. kind
	local t, own = speech[key], Voices.recorded(heroId, kind)
	if own then
		play("effort", { id = own, pos = pos, vol = 1, vary = 0, group = "Voice" })
	elseif t then
		pcall(function()
			t.Volume = 1.6 * groups.Voice.Volume
			t.TimePosition = 0
			t:Play()
		end)
	else
		play("effort", { pos = pos, vol = 0.5, rate = tone(heroId) * 0.8, group = "Voice" })
	end
	return L[kind]
end
function AudioKit.grunt(heroId, kind, pos)
	local r, own = tone(heroId), Voices.recorded(heroId, kind)
	if own then play("effort", { id = own, pos = pos, vol = 0.9, group = "Voice" })
	elseif kind == "hurt" then play("ouch", { pos = pos, vol = 0.45, rate = r * 1.02, group = "Voice" })
	elseif kind == "die" then play("grunt", { pos = pos, vol = 0.65, rate = r * 0.72, group = "Voice" })
	else play("effort", { pos = pos, vol = 0.3, rate = r * 0.9, group = "Voice" }) end
end

---------------------------------------------------------------- original score and ambience
-- A slow lament in D for the menu, war drums for the last breath of a round. Each voice is a row of
-- { step, semitone, length } over a 32 step bar.
local SCORE = {
	menu = {
		beat = 0.46,
		low = { { 1, -14 }, { 9, -18 }, { 17, -9 }, { 25, -11 } },
		mid = { { 1, 0 }, { 4, 3 }, { 7, 7 }, { 9, 6 }, { 12, 3 }, { 17, 5 }, { 20, 3 }, { 23, 2 }, { 25, 3 }, { 29, -2 } },
		alt = { { 1, 7 }, { 5, 10 }, { 9, 8 }, { 15, 7 }, { 17, 12 }, { 21, 10 }, { 25, 7 }, { 28, 5 }, { 31, 3 } },
		drum = { [1] = 0.4, [17] = 0.28, [31] = 0.16 },
	},
	fight = {
		beat = 0.23,
		low = { { 1, -14 }, { 17, -14 }, { 25, -11 } },
		mid = {},
		alt = {},
		drum = { [1] = 0.5, [4] = 0.22, [7] = 0.3, [9] = 0.42, [13] = 0.22, [15] = 0.3, [17] = 0.5, [20] = 0.22, [23] = 0.3, [25] = 0.42, [27] = 0.25, [29] = 0.3, [31] = 0.38 },
	},
}
local music = { name = nil, want = nil, vol = 0, step = 0, clock = 0, bar = 0, level = 0.55, track = nil }

local function note(semi, vol, len)
	local s = play("bass", { vol = vol, rate = 2 ^ (semi / 12), vary = 0, group = "Music" })
	if s and len then task.delay(len, function() if s.Parent then game:GetService("TweenService"):Create(s, TweenInfo.new(0.5), { Volume = 0 }):Play() end end) end
end

function AudioKit.music(name)
	music.want = name
end
function AudioKit.musicLevel(v)
	music.level = v
end

local bed
function AudioKit.ambience(on)
	if on and not bed then
		-- distant fire bed: heavily filtered air, quiet on purpose (no wind howl, no machine hum)
		bed = Instance.new("Sound")
		bed.SoundId, bed.Looped, bed.Volume, bed.PlaybackSpeed, bed.SoundGroup = F.splash, true, 0.05, 0.35, groups.Ambient
		local e = Instance.new("EqualizerSoundEffect")
		e.LowGain, e.MidGain, e.HighGain = -6, -10, -4
		e.Parent = bed
		bed.Parent = host
	end
	if bed then
		if on then bed:Play() else bed:Stop() end
	end
end

function AudioKit.update(dt)
	if music.name ~= music.want then
		music.vol = math.max(0, music.vol - dt / 1.8) -- soft fade before anything changes
		if music.vol <= 0 then
			music.name, music.step, music.clock, music.bar = music.want, 0, 0, 0
			if music.track then music.track:Destroy() music.track = nil end
			local id = music.name and AudioKit.Tracks[music.name] or ""
			if id ~= "" then
				local t = Instance.new("Sound")
				t.SoundId, t.Looped, t.Volume, t.SoundGroup = id, true, 0.6, groups.Music
				t.Parent = host
				t:Play()
				music.track = t
			end
		end
	elseif music.name then
		music.vol = math.min(1, music.vol + dt / 2.5)
	end
	if groups.Music then groups.Music.Volume = music.vol * music.level end
	local sc = music.name and SCORE[music.name]
	if not sc or music.track then return end
	music.clock = music.clock - dt
	if music.clock > 0 then return end
	music.clock = sc.beat
	music.step = music.step % 32 + 1
	if music.step == 1 then music.bar = music.bar + 1 end
	local st = music.step
	for _, n in sc.low do if n[1] == st then note(n[2], 0.55) end end
	for _, n in (music.bar % 2 == 0 and sc.alt or sc.mid) do if n[1] == st then note(n[2], 0.2, 0.7) end end
	local d = sc.drum[st]
	if d and (music.name == "fight" or music.bar > 1) then play("collide", { vol = d, rate = 0.34, vary = 0.03, group = "Music" }) end
end

return AudioKit
