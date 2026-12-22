-- OATHSTEEL voices. Every line was written for this game and is spoken in English.
--
-- Three ways to be heard, best first:
--   1. Voices.Recorded - your own recordings: paste sound ids you own, for example
--      Voices.Recorded.Wukong = { intro = "rbxassetid://123", kill = "...", wrath = "...", cry = "..." }
--   2. Roblox speech, one voice, pitch and pace per fighter
--   3. a shout from the fighter, with the words shown as a subtitle
local Voices = {}
Voices.Recorded = {}

local L = {}
-- voice: a Roblox English speech voice, "1" to "10"
local function hero(id, voice, pitch, speed, intro, kill, wrath, cry)
	L[id] = { voice = tostring(voice), pitch = pitch, speed = speed, intro = intro, kill = kill, wrath = wrath, cry = cry }
end

-- Order of the Ashen Crown
hero("Bellwarden", 7, -6, 0.88, "Every toll is a name. Tonight I ring yours.", "The bell is silent.", "Hear the sky break!", "Toll!")
hero("Candlebearer", 2, -1, 0.95, "I carried this flame through a dead city.", "Let the wax cover you.", "Burn with me!", "Fire!")
hero("Portcullis", 4, -7, 0.86, "This gate never opened for better men than you.", "Closed.", "The wall is walking!", "Halt!")
hero("Quillon", 5, 1, 1.04, "The edge is only half of a sword.", "Lesson over.", "Both hands, then!", "Now!")
-- Children of Rime
hero("Floebreaker", 3, -5, 0.92, "I broke a sea to stand here.", "The ice keeps what it takes.", "Split open!", "Crack!")
hero("Sealhunter", 9, -3, 1.08, "Run. I like the ones who run.", "Meat for the winter.", "I smell you!", "Bite!")
hero("Runewife", 6, 0, 0.88, "Your ending is already carved.", "As it was written.", "Old runes, wake up!", "Runes!")
hero("Harpooner", 4, -4, 0.96, "I have pulled bigger things out of darker water.", "Hauled ashore.", "Now you feel the rope!", "Pull!")
-- Crimson Lantern Isles
hero("EmberLantern", 5, -4, 0.9, "One lantern. I lit it for you this morning.", "Go out quietly.", "Embers, open!", "Cut!")
hero("PaperCrane", 8, 3, 0.98, "Walk softly. The rain is listening.", "Folded.", "Bloom!", "Dance!")
hero("IronJailer", 7, -9, 0.84, "Your cell is ready.", "Sentence served.", "Nobody leaves!", "Down!")
hero("GaleReaper", 6, 0, 1.02, "The wind chose me before you were born.", "Scatter.", "Rise, storm!", "Wind!")
-- Court of the Jade Summit
hero("Wukong", 9, 5, 1.16, "Heaven tried this already. Ask them how it went!", "Ha! Too slow!", "Grow! Grow! Grow!", "Take this!")
hero("Nezha", 1, 7, 1.1, "I was born twice. I lost my patience in between.", "Lotus and fire.", "Wheels of flame, up!", "Burn!")
hero("IronFan", 3, -2, 0.94, "One wave, and you will land a thousand miles away.", "How dull.", "Taste the mountain wind!", "Begone!")
hero("BullKing", 7, -10, 0.84, "Kneel, or I will stamp you into the ground!", "Flattened.", "When the bull is angry, mountains bow!", "Move!")
-- The Free Tide
hero("Saltcrow", 2, 2, 1.12, "My ship sank. My aim did not.", "Keep the coin. You will need it below.", "All guns, my darlings!", "Fire!")
hero("SamoomFaris", 5, -2, 0.95, "The desert has no walls. Neither does my sword.", "Return to the sand.", "Ride the burning wind!", "Take it!")
hero("NightJasmine", 8, -1, 0.98, "You smelled jasmine? That was the warning.", "Sleep.", "Bloom in the dark!", "Now!")
hero("Anchorman", 4, -8, 0.9, "Heavy? I carried it all the way here for you.", "Down you go.", "Drag the sea floor!", "Heave!")

Voices.Lines = L
Voices.Kinds = { "intro", "kill", "wrath", "cry" }

function Voices.of(id) return L[id].voice end
function Voices.recorded(id, kind)
	local r = Voices.Recorded[id]
	local s = r and r[kind]
	return s ~= nil and s ~= "" and s or nil
end

return Voices
