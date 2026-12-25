-- OATHSTEEL voices. Every line was written for this game. The fighters shout in the language of their
-- people: Latin for the Crown (read by an Italian voice), Old Norse for the Rime (a German one), Japanese
-- for the Lantern Isles, Chinese for the Jade Summit, English and Arabic for the Free Tide. The words on
-- the screen are always English.
--
-- Three ways to be heard, best first:
--   1. Voices.Recorded - your own recordings: paste sound ids you own, for example
--      Voices.Recorded.Wukong = { intro = "rbxassetid://123", kill = "...", wrath = "...", cry = "..." }
--   2. Roblox speech, one voice, pitch and pace per fighter
--   3. a shout from the fighter, with the words shown as a subtitle
local Voices = {}
Voices.Recorded = {}

local L = {}
-- voice: the id of a Roblox speech voice; own: the same four lines in the language of the fighter
local function hero(id, voice, pitch, speed, intro, kill, wrath, cry, own)
	L[id] = { voice = tostring(voice), pitch = pitch, speed = speed, intro = intro, kill = kill, wrath = wrath, cry = cry }
	L[id].own = own and { intro = own[1], kill = own[2], wrath = own[3], cry = own[4] } or L[id]
end

-- Order of the Ashen Crown
hero("Bellwarden", 301, -6, 0.88, "Every toll is a name. Tonight I ring yours.", "The bell is silent.", "Hear the sky break!", "Iron!",
	{ "Quisque pulsus nomen est. Hac nocte tuum pulso.", "Campana silet.", "Audi caelum frangi!", "Ferrum!" })
hero("Candlebearer", 302, -1, 0.95, "I carried this flame through a dead city.", "Let the wax cover you.", "Burn with me!", "Fire!",
	{ "Per urbem mortuam hanc flammam tuli.", "Cera te tegat.", "Mecum arde!", "Ignis!" })
hero("Portcullis", 301, -7, 0.86, "This gate never opened for better men than you.", "Closed.", "The wall is walking!", "Halt!",
	{ "Haec porta fortiori numquam patuit.", "Clausa est.", "Murus ambulat!", "Sta!" })
hero("Quillon", 301, 1, 1.04, "The edge is only half of a sword.", "Lesson over.", "Both hands, then!", "Now!",
	{ "Acies dimidium gladii est.", "Lectio finita est.", "Utraque manu!", "Nunc!" })
-- Children of Rime
hero("Floebreaker", 202, -5, 0.92, "I broke a sea to stand here.", "The ice keeps what it takes.", "Split open!", "Strike!",
	{ "Ek braut haf til at standa hér.", "Íss heldr því er hann tekr.", "Klofna!", "Högg!" })
hero("Sealhunter", 201, -3, 1.08, "Run. I like the ones who run.", "Meat for the winter.", "I smell you!", "Bite!",
	{ "Renn! Mér líka þeir er renna.", "Vetrarforði.", "Ek finn þef þinn!", "Bít!" })
hero("Runewife", 202, 0, 0.88, "Your ending is already carved.", "As it was written.", "Old runes, wake up!", "Runes!",
	{ "Endir þinn er þegar ristinn.", "Svá sem ritat var.", "Vaknið, fornar rúnar!", "Rúnar!" })
hero("Harpooner", 201, -4, 0.96, "I have pulled bigger things out of darker water.", "Hauled ashore.", "Now you feel the rope!", "Pull!",
	{ "Stærri hefi ek dregit ór myrkara vatni.", "Dreginn at landi.", "Nú kennir þú taugarinnar!", "Drag!" })
-- Crimson Lantern Isles
hero("EmberLantern", 701, -4, 0.9, "One lantern. I lit it for you this morning.", "Go out quietly.", "Embers, open!", "Cut!",
	{ "灯籠を一つ。今朝、お前のために灯した。", "静かに消えよ。", "熾火よ、開け!", "斬る!" })
hero("PaperCrane", 702, 3, 0.98, "Walk softly. The rain is listening.", "Folded.", "Bloom!", "Dance!",
	{ "そっと歩きなさい。雨が聞いている。", "折り畳んだ。", "咲け!", "舞え!" })
hero("IronJailer", 701, -9, 0.84, "Your cell is ready.", "Sentence served.", "Nobody leaves!", "Do not move!",
	{ "お前の牢は用意してある。", "刑は終わった。", "誰も逃がさん!", "動くな!" })
hero("GaleReaper", 702, 0, 1.02, "The wind chose me before you were born.", "Scatter.", "Rise, storm!", "Wind!",
	{ "お前が生まれる前から、風は私を選んでいた。", "散れ。", "嵐よ、起これ!", "風よ!" })
-- Court of the Jade Summit
hero("Wukong", 501, 5, 1.16, "Heaven tried this already. Ask them how it went!", "Ha! Too slow!", "Grow! Grow! Grow!", "Take this!",
	{ "天庭早就试过了,去问问他们结果如何!", "哈!太慢了!", "长!长!长!", "吃俺老孙一棒!" })
hero("Nezha", 501, 7, 1.1, "I was born twice. I lost my patience in between.", "Lotus and fire.", "Wheels of flame, up!", "Mind the spear!",
	{ "重生一次,我就没了耐心。", "莲花与烈火。", "风火轮,起!", "看枪!" })
hero("IronFan", 502, -2, 0.94, "One wave, and you will land a thousand miles away.", "How dull.", "Taste the mountain wind!", "Begone!",
	{ "一扇,你便在千里之外。", "真无趣。", "尝尝山风!", "去!" })
hero("BullKing", 501, -10, 0.84, "Kneel, or I will stamp you into the ground!", "Flattened.", "When the bull is angry, mountains bow!", "Move!",
	{ "跪下,不然就把你踩进地里!", "踏平了。", "老牛一怒,山也低头!", "滚开!" })
-- The Free Tide
hero("Saltcrow", 2, 2, 1.12, "My ship sank. My aim did not.", "Keep the coin. You will need it below.", "All guns, my darlings!", "Fire!")
hero("SamoomFaris", 801, -2, 0.95, "The desert has no walls. Neither does my sword.", "Return to the sand.", "Ride the burning wind!", "Take it!",
	{ "الصحراء بلا أسوار، وسيفي كذلك.", "عُد إلى الرمل.", "اركبوا ريح السَّموم!", "خُذها!" })
hero("NightJasmine", 802, -1, 0.98, "You smelled jasmine? That was the warning.", "Sleep.", "Bloom in the dark!", "Now!",
	{ "شممتَ الياسمين؟ كان ذلك التحذير.", "نَم.", "أزهِر في الظلام!", "الآن!" })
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
