-- OATHSTEEL story, "The Broken Oath": an original tale in six chapters. The player carries the hilt of
-- a sword that five peoples swore on; every shard is held by someone who blames someone else.
-- who: "narrator", "you", "shadow" or a hero id. foes: { hero, skin, shift (added to the bot strength the
-- player chose), power (health scale), wrath }.
local Story = {}

Story.Chapters = {
	{ En = "ASHES AT THE GATE", faction = "Crown", steps = {
		{ foes = { { hero = "Quillon", shift = -1, power = 0.85 } }, before = {
			{ "narrator", "Five nations swore on one sword that they would never fight again. In a single night the sword broke, and the castle that kept it burned." },
			{ "narrator", "Only the hilt was left, and now it is in your hand. Whenever a piece of the blade is near... it trembles." },
			{ "Quillon", "I know that hilt. Everyone who carried it before you reached this gate. Not one of them passed it." },
			{ "you", "Then teach me how they fell." },
		}, after = { { "Quillon", "Not a bad hand. But our shard is not with me... it is inside the bell." } } },
		{ foes = { { hero = "Bellwarden", shift = -1, power = 0.95 } }, before = {
			{ "Bellwarden", "I rang this bell on the night of the fire until it cracked. Nobody came." },
			{ "you", "Who started the fire?" },
			{ "Bellwarden", "I saw white ships on the horizon. Ask the people of the ice, if you walk out of here." },
		}, after = { { "narrator", "The bell splits, and the first shard falls out. It is warm, as if it had just left the fire." } } },
	} },
	{ En = "THE STANDING SEA", faction = "Rime", steps = {
		{ foes = { { hero = "Harpooner", shift = 0, power = 0.9 } }, before = {
			{ "narrator", "In the north, where the sea froze standing up, the Children of Rime hung their shard above a pit with no floor." },
			{ "Harpooner", "Our ships were there that night, true. We came to put the fire out, and arrows met us." },
			{ "you", "The bell tells it differently." },
			{ "Harpooner", "Bells cannot see. Come, I will pull the picture closer for you." },
		}, after = { { "Harpooner", "You strike like someone I saw that night. Strange." } } },
		{ foes = { { hero = "Runewife", shift = 0, power = 0.8 } }, before = {
			{ "Runewife", "I asked the runes who broke the oath. They gave me a name I dare not read." },
			{ "you", "Read it to me." },
			{ "Runewife", "After I see whether you deserve to hear it." },
		}, after = { { "Runewife", "The name is carved into the hilt, under your hand. You will not see it until the blade is whole." } } },
	} },
	{ En = "LANTERNS THAT STAY LIT", faction = "Lantern", steps = {
		{ foes = { { hero = "PaperCrane", shift = 0, power = 0.85 } }, before = {
			{ "narrator", "On the crimson isles they light a lantern for every death. Since the night of the fire they cannot find enough oil." },
			{ "PaperCrane", "I counted those who died because of that sword. I stopped at a thousand. I had run out of paper." },
			{ "you", "I came to mend it." },
			{ "PaperCrane", "They all said that." },
		}, after = { { "PaperCrane", "Pass. But the jailer does not listen to apologies." } } },
		{ foes = { { hero = "IronJailer", shift = 0, power = 0.75 } }, before = {
			{ "IronJailer", "I have held one prisoner since the night of the fire. It does not eat. It does not speak. Its door does not open." },
			{ "you", "Show me its face." },
			{ "IronJailer", "It has no face. That is why the door is shut, and why I will shut it on you." },
		}, after = { { "narrator", "The cell is empty. On its wall hangs the third shard, and the shadow of someone who is not there." } } },
	} },
	{ En = "SALT AND SAND", faction = "Tide", steps = {
		{ foes = { { hero = "SamoomFaris", shift = 1, power = 0.85 } }, before = {
			{ "SamoomFaris", "Your shadow crossed my oasis three nights ago. Alone, with nobody to cast it." },
			{ "you", "And you let it go?" },
			{ "SamoomFaris", "A guest is a guest. You came with a raised weapon." },
		}, after = { { "SamoomFaris", "It went to sea with the pirate. She carries nobody for free." } } },
		{ foes = { { hero = "Saltcrow", shift = 1, power = 0.85 } }, before = {
			{ "Saltcrow", "A passenger with no face paid me with a piece of a sword. I did not ask. Gold does not talk either." },
			{ "you", "Give me the shard." },
			{ "Saltcrow", "I will give you a bullet. We can discuss the rest after that." },
		}, after = { { "Saltcrow", "It got off at the jade mountain. It said it was waiting for whoever carries the hilt... it is waiting for you." } } },
	} },
	{ En = "THE JADE SUMMIT", faction = "Jade", steps = {
		{ foes = { { hero = "BullKing", shift = 1, power = 0.75 } }, before = {
			{ "BullKing", "Someone climbed up before you, with your very own walk. Broke seven doors and never looked back." },
			{ "you", "That is the one I am looking for." },
			{ "BullKing", "Then pay for the seven doors." },
		}, after = { { "BullKing", "Go up. At the summit sits the one who laughs at all of this." } } },
		{ foes = { { hero = "Wukong", shift = 2, power = 0.95 } }, before = {
			{ "Wukong", "At last! Five nations are hunting a thief, and the thief walks around with the hilt in hand, asking everyone about it!" },
			{ "you", "What do you mean?" },
			{ "Wukong", "No enemy can break the oath. Only the last one who swore it can. Remember... or let my staff remind you!" },
		}, after = { { "Wukong", "The fifth shard is yours. Now go down to the castle. Someone there is waiting for you to confess." } } },
	} },
	{ En = "THE LAST TO SWEAR", faction = "Crown", steps = {
		{ foes = { { hero = "mirror", shift = 2, power = 1.1, wrath = 100 } }, before = {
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

-- the opponents of a step; the last one is the player's own shadow. Every loss on the same step takes
-- a tenth off their health (four times at most), so nobody is stuck in a chapter.
function Story.foes(index, hero, skin, losses, strength)
	local out = {}
	local mercy = 1 - 0.1 * math.clamp(losses or 0, 0, 4)
	for i, f in Story.Steps[index].foes do
		local mirror = f.hero == "mirror"
		out[i] = { hero = mirror and hero or f.hero, skin = mirror and (skin % 3 + 1) or f.skin or 1, level = math.clamp((strength or 3) + f.shift, 1, 10), shift = f.shift, power = (f.power or 1) * mercy, wrath = f.wrath, name = mirror and "Your Shadow" or nil }
	end
	return out
end

return Story
