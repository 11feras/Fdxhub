-- OATHSTEEL story, "The Broken Oath": an original tale in six chapters. The player carries the hilt of
-- a sword that five peoples swore on; every shard is held by someone who blames someone else.
-- who: "narrator", "you", "shadow" or a hero id. foes and friends: { hero, skin, shift (added to the bot
-- strength the player chose), power (health scale), wrath }. En is the name of the mission, goal what to do;
-- stand: the mission is won by staying alive for that many seconds; boss: the last fight of a chapter, whose
-- enemy flies into a rage once half its health is gone. Every chapter has its own battlefield and light.
local Story = {}

Story.Chapters = {
	{ En = "ASHES AT THE GATE", faction = "Crown", map = "Causeway", steps = {
		{ En = "THE GATE", foes = { { hero = "Quillon", shift = -1, power = 0.85 } }, before = {
			{ "narrator", "Five nations swore on one sword that they would never fight again. In a single night the sword broke, and the castle that kept it burned." },
			{ "narrator", "Only the hilt was left, and now it is in your hand. Whenever a piece of the blade is near... it trembles." },
			{ "Quillon", "I know that hilt. Everyone who carried it before you reached this gate. Not one of them passed it." },
			{ "you", "Then teach me how they fell." },
		}, after = { { "Quillon", "Not a bad hand. But our shard is not with me... it is inside the bell." } } },
		{ En = "THE LAST ORDER", goal = "Defeat both guards", foes = { { hero = "Candlebearer", shift = -2, power = 0.5 }, { hero = "Portcullis", shift = -2, power = 0.5 } }, before = {
			{ "narrator", "Behind the gate two guards still keep the last order they were given: nobody goes near the bell." },
			{ "Candlebearer", "That night the candle burned down to my fingers. I did not let go. I will not let go now." },
			{ "Portcullis", "Two of us, one of you. Turn around while the door is open." },
			{ "you", "Then the two of you can hold it for me." },
		}, after = { { "Portcullis", "Go in. And be careful. He talks to that bell as if it answers." } } },
		{ En = "THE CRACKED BELL", boss = true, foes = { { hero = "Bellwarden", shift = -1, power = 0.95 } }, before = {
			{ "Bellwarden", "I rang this bell on the night of the fire until it cracked. Nobody came." },
			{ "you", "Who started the fire?" },
			{ "Bellwarden", "I saw white ships on the horizon. Ask the people of the ice, if you walk out of here." },
		}, after = { { "narrator", "The bell splits, and the first shard falls out. It is warm, as if it had just left the fire." } } },
	} },
	{ En = "THE STANDING SEA", faction = "Rime", map = "Frosthold", steps = {
		{ En = "WHITE SHIPS", foes = { { hero = "Harpooner", shift = 0, power = 0.9 } }, before = {
			{ "narrator", "In the north, where the sea froze standing up, the Children of Rime hung their shard above a pit with no floor." },
			{ "Harpooner", "Our ships were there that night, true. We came to put the fire out, and arrows met us." },
			{ "you", "The bell tells it differently." },
			{ "Harpooner", "Bells cannot see. Come, I will pull the picture closer for you." },
		}, after = { { "Harpooner", "You strike like someone I saw that night. Strange." } } },
		{ En = "THIN ICE", goal = "Stay alive until the ice closes", stand = 45, foes = { { hero = "Floebreaker", shift = 1, power = 1.7 } }, before = {
			{ "narrator", "The floe has broken loose and drifts toward the pit. In less than a minute the ice will close again. Until then there is no way off it, and you are not alone." },
			{ "Floebreaker", "I do not have to beat you. I only have to keep you here until you sink." },
			{ "you", "Then I only have to stay on my feet." },
		}, after = { { "Floebreaker", "The ice held you. I do not argue with ice." } } },
		{ En = "THE NAME IN THE RUNES", boss = true, foes = { { hero = "Runewife", shift = 0, power = 0.8 } }, before = {
			{ "Runewife", "I asked the runes who broke the oath. They gave me a name I dare not read." },
			{ "you", "Read it to me." },
			{ "Runewife", "After I see whether you deserve to hear it." },
		}, after = { { "Runewife", "The name is carved into the hilt, under your hand. You will not see it until the blade is whole." } } },
	} },
	{ En = "LANTERNS THAT STAY LIT", faction = "Lantern", map = "Moongarden", steps = {
		{ En = "THE COUNTER OF THE DEAD", foes = { { hero = "PaperCrane", shift = 0, power = 0.85 } }, before = {
			{ "narrator", "On the crimson isles they light a lantern for every death. Since the night of the fire they cannot find enough oil." },
			{ "PaperCrane", "I counted those who died because of that sword. I stopped at a thousand. I had run out of paper." },
			{ "you", "I came to mend it." },
			{ "PaperCrane", "They all said that." },
		}, after = { { "PaperCrane", "Pass. I will walk with you a while. For once I want to see a night without a new number." } } },
		{ En = "NO NEW LANTERNS", goal = "Win together with Paper Crane", friends = { { hero = "PaperCrane", shift = 1, power = 1.1 } }, foes = { { hero = "EmberLantern", shift = 0, power = 0.75 }, { hero = "GaleReaper", shift = 0, power = 0.75 } }, before = {
			{ "PaperCrane", "Two of my own want the count to go on. They say the dead get lonely." },
			{ "EmberLantern", "Every lantern needs a flame, Crane. Stand still and be one." },
			{ "GaleReaper", "The wind has already written both your names." },
			{ "you", "Tonight nobody gets a lantern." },
		}, after = { { "PaperCrane", "Two names I did not have to write. The jailer is next, and he does not listen to apologies." } } },
		{ En = "THE EMPTY CELL", boss = true, foes = { { hero = "IronJailer", shift = 0, power = 0.75 } }, before = {
			{ "IronJailer", "I have held one prisoner since the night of the fire. It does not eat. It does not speak. Its door does not open." },
			{ "you", "Show me its face." },
			{ "IronJailer", "It has no face. That is why the door is shut, and why I will shut it on you." },
		}, after = { { "narrator", "The cell is empty. On its wall hangs the third shard, and the shadow of someone who is not there." } } },
	} },
	{ En = "SALT AND SAND", faction = "Tide", map = "Causeway", mood = "sand", steps = {
		{ En = "THE GUEST AT THE OASIS", foes = { { hero = "SamoomFaris", shift = 1, power = 0.85 } }, before = {
			{ "SamoomFaris", "Your shadow crossed my oasis three nights ago. Alone, with nobody to cast it." },
			{ "you", "And you let it go?" },
			{ "SamoomFaris", "A guest is a guest. You came with a raised weapon." },
		}, after = { { "SamoomFaris", "It went to sea with the pirate. She carries nobody for free." } } },
		{ En = "THE CROW'S CREW", goal = "Defeat both sailors", foes = { { hero = "NightJasmine", shift = -1, power = 0.55 }, { hero = "Anchorman", shift = -1, power = 0.55 } }, before = {
			{ "narrator", "The ship lies at the end of a long stone pier. Somebody has put out all the lamps but one." },
			{ "NightJasmine", "The captain pays me for quiet nights. You are loud." },
			{ "Anchorman", "She sails at dawn. My work is to see that you do not." },
			{ "you", "Dawn is far enough away." },
		}, after = { { "Anchorman", "She is on deck. Tell her we tried." } } },
		{ En = "A PASSENGER WITHOUT A FACE", boss = true, foes = { { hero = "Saltcrow", shift = 1, power = 0.85 } }, before = {
			{ "Saltcrow", "A passenger with no face paid me with a piece of a sword. I did not ask. Gold does not talk either." },
			{ "you", "Give me the shard." },
			{ "Saltcrow", "I will give you a bullet. We can discuss the rest after that." },
		}, after = { { "Saltcrow", "It got off at the jade mountain. It said it was waiting for whoever carries the hilt... it is waiting for you." } } },
	} },
	{ En = "THE JADE SUMMIT", faction = "Jade", map = "Moongarden", mood = "dawn", steps = {
		{ En = "SEVEN DOORS", foes = { { hero = "BullKing", shift = 1, power = 0.75 } }, before = {
			{ "BullKing", "Someone climbed up before you, with your very own walk. Broke seven doors and never looked back." },
			{ "you", "That is the one I am looking for." },
			{ "BullKing", "Then pay for the seven doors." },
		}, after = { { "BullKing", "A fair price. Come, I will show you the stair. It is guarded by family." } } },
		{ En = "A FAMILY MATTER", goal = "Win together with the Bull Demon King", friends = { { hero = "BullKing", shift = 1, power = 1.1 } }, foes = { { hero = "IronFan", shift = 1, power = 0.75 }, { hero = "Nezha", shift = 1, power = 0.75 } }, before = {
			{ "IronFan", "Husband. A stranger broke seven doors, and you bring them to the eighth?" },
			{ "BullKing", "She is angry with me. Hit the boy first." },
			{ "Nezha", "Three heads, six arms, and still nobody asks whether I am busy." },
		}, after = { { "IronFan", "Go up, before I change my mind. Not you, husband. You stay here." }, { "BullKing", "At the summit sits the one who laughs at all of this. Hit him once for me." } } },
		{ En = "THE ONE WHO LAUGHS", boss = true, foes = { { hero = "Wukong", shift = 2, power = 0.85 } }, before = {
			{ "Wukong", "At last! Five nations are hunting a thief, and the thief walks around with the hilt in hand, asking everyone about it!" },
			{ "you", "What do you mean?" },
			{ "Wukong", "No enemy can break the oath. Only the last one who swore it can. Remember... or let my staff remind you!" },
		}, after = { { "Wukong", "The fifth shard is yours. Now go down to the castle. Someone there is waiting for you to confess." } } },
	} },
	{ En = "THE LAST TO SWEAR", faction = "Crown", map = "Causeway", mood = "vigil", steps = {
		{ En = "THE WITNESSES", goal = "Defeat both witnesses", foes = { { hero = "Quillon", shift = 0, power = 0.6 }, { hero = "Harpooner", shift = 0, power = 0.6 } }, before = {
			{ "narrator", "Word travels faster than you do. At the burned castle two people wait, who lost their friends in the fire." },
			{ "Quillon", "If that sword is mended, we will have to forgive somebody. I am not ready." },
			{ "Harpooner", "Now I know who you strike like. I remember the hand that cut our sails." },
			{ "you", "So do I. Let me through, and I will answer for it." },
		}, after = { { "Quillon", "Go in, then. Only one is left who can judge you." } } },
		{ En = "YOUR SHADOW", boss = true, foes = { { hero = "mirror", shift = 2, power = 1, wrath = 100 } }, before = {
			{ "narrator", "The blade is whole, and the name appears on the hilt. It is yours." },
			{ "narrator", "You were the last guard to swear that night. You saw the ships, took them for an invasion, and raised the sword first." },
			{ "shadow", "I am what you left behind when you ran. I carried the guilt alone, all this way." },
			{ "you", "I will not run this time." },
		}, after = {
			{ "shadow", "Then... swear again. And this time, stay." },
			{ "narrator", "The fire is out at last. Five nations stand before one sword with five visible cracks, so that everyone remembers: an oath can break... and an oath can be mended." },
		} },
	} },
}

-- flat list, so progress is one number: how many steps have been won
Story.Steps = {}
for c, ch in Story.Chapters do
	ch.first = #Story.Steps + 1
	for n, s in ch.steps do
		s.chapter, s.part = c, n
		Story.Steps[#Story.Steps + 1] = s
		s.index = #Story.Steps
	end
	ch.last = #Story.Steps
end

-- what the player has to do, in a few words
function Story.goal(s) return s.goal or s.boss and "Defeat " .. (s.foes[1].hero == "mirror" and "your shadow" or "the keeper of the shard") or "Win the duel" end
-- those who fight on the player's side
function Story.friends(index, strength)
	local out = {}
	for i, f in Story.Steps[index].friends or {} do
		out[i] = { hero = f.hero, skin = f.skin or 1, level = math.clamp((strength or 3) + f.shift, 1, 10), shift = f.shift, power = f.power }
	end
	return out
end

-- the opponents of a step; the last one is the player's own shadow. Every loss on the same step takes
-- a tenth off their health (four times at most), so nobody is stuck in a chapter.
function Story.foes(index, hero, skin, losses, strength)
	local out = {}
	local mercy = 1 - 0.1 * math.clamp(losses or 0, 0, 4)
	for i, f in Story.Steps[index].foes do
		local mirror = f.hero == "mirror"
		out[i] = { hero = mirror and hero or f.hero, skin = mirror and (skin % 3 + 1) or f.skin or 1, level = math.clamp((strength or 3) + f.shift, 1, 10), shift = f.shift, power = (f.power or 1) * mercy, wrath = f.wrath, boss = Story.Steps[index].boss, name = mirror and "Your Shadow" or nil }
	end
	return out
end

return Story
