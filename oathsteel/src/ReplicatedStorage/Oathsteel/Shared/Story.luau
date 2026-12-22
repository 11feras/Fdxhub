-- OATHSTEEL story, "The Broken Oath": an original tale in six chapters. The player carries the hilt of
-- a sword that five peoples swore on; every shard is held by someone who blames someone else.
-- who: "narrator", "you" or a hero id. foes: { hero, skin, level, power (health scale), wrath }.
local Story = {}

Story.Chapters = {
	{ Ar = "رماد البوابة", En = "ASHES AT THE GATE", faction = "Crown", steps = {
		{ foes = { { hero = "Quillon", level = 1, power = 0.85 } }, before = {
			{ "narrator", "أقسمت خمس أمم على سيف واحد ألّا تتقاتل. وفي ليلة واحدة انكسر السيف، واحترقت القلعة التي تحفظه." },
			{ "narrator", "بقي المقبض وحده، وهو الآن في يدك. وكلما اقتربت من قطعة من النصل… ارتجف." },
			{ "Quillon", "أعرف هذا المقبض. كل من حمله قبلك وصل إلى هذه البوابة، ولم يعبرها أحد." },
			{ "you", "إذاً علّمني كيف سقطوا." },
		}, after = { { "Quillon", "لا بأس بهذه اليد. لكن قطعتنا ليست عندي… القطعة داخل الجرس." } } },
		{ foes = { { hero = "Bellwarden", level = 1, power = 0.95 } }, before = {
			{ "Bellwarden", "دققت هذا الجرس ليلة الحريق حتى تشقّق. لم يأتِ أحد." },
			{ "you", "ومن أشعل النار؟" },
			{ "Bellwarden", "رأيت سفناً بيضاء في الأفق. اسأل أهل الجليد، إن خرجت من هنا." },
		}, after = { { "narrator", "انشقّ الجرس، وسقطت منه القطعة الأولى. دافئة، كأنها خرجت من النار الآن." } } },
	} },
	{ Ar = "البحر الواقف", En = "THE STANDING SEA", faction = "Rime", steps = {
		{ foes = { { hero = "Harpooner", level = 1 } }, before = {
			{ "narrator", "شمالاً، حيث تجمّد البحر واقفاً، علّق أهل الصقيع قطعتهم فوق حفرة لا قاع لها." },
			{ "Harpooner", "سفننا كانت هناك تلك الليلة، صحيح. جئنا نطفئ النار، فاستقبلتنا السهام." },
			{ "you", "الجرس يقول غير ذلك." },
			{ "Harpooner", "الأجراس لا ترى. تعال أقرّب لك الصورة." },
		}, after = { { "Harpooner", "ضربتك تشبه ضربة رأيتها تلك الليلة. غريب." } } },
		{ foes = { { hero = "Runewife", level = 2, power = 0.75 } }, before = {
			{ "Runewife", "سألت الحروف عمّن كسر القَسَم. أعطتني اسماً لا أجرؤ على قراءته." },
			{ "you", "اقرئيه لي." },
			{ "Runewife", "بعد أن أرى إن كنت تستحق سماعه." },
		}, after = { { "Runewife", "الاسم محفور على المقبض، تحت يدك. لن تراه حتى يكتمل النصل." } } },
	} },
	{ Ar = "فوانيس لا تنطفئ", En = "LANTERNS THAT STAY LIT", faction = "Lantern", steps = {
		{ foes = { { hero = "PaperCrane", level = 2, power = 0.8 } }, before = {
			{ "narrator", "في الجزر القرمزية يُشعل فانوس لكل ميت. ومنذ ليلة الحريق وهم لا يجدون زيتاً يكفي." },
			{ "PaperCrane", "أحصيت من مات بسبب ذلك السيف. توقفت عند الألف، لأن الورق انتهى." },
			{ "you", "جئت لأصلحه." },
			{ "PaperCrane", "كلهم قالوا هذا." },
		}, after = { { "PaperCrane", "اعبر. لكن السجّان لا يسمع الاعتذار." } } },
		{ foes = { { hero = "IronJailer", level = 2, power = 0.7 } }, before = {
			{ "IronJailer", "عندي سجين منذ ليلة الحريق. لا يأكل ولا يتكلم، ولا يُفتح بابه." },
			{ "you", "أرني وجهه." },
			{ "IronJailer", "لا وجه له. لهذا أُغلق الباب، وسأغلقه عليك." },
		}, after = { { "narrator", "الزنزانة فارغة. على جدارها قطعة النصل الثالثة، وظلّ شخص لا يقف أمامه أحد." } } },
	} },
	{ Ar = "ملح ورمل", En = "SALT AND SAND", faction = "Tide", steps = {
		{ foes = { { hero = "SamoomFaris", level = 2, power = 0.85 } }, before = {
			{ "SamoomFaris", "عبر ظلّك واحتي قبل ثلاث ليالٍ. وحده، بلا صاحب." },
			{ "you", "وتركته يمضي؟" },
			{ "SamoomFaris", "الضيف ضيف. أما أنت فجئت بسلاح مرفوع." },
		}, after = { { "SamoomFaris", "ركب البحر مع القرصانة. وهي لا تحمل أحداً مجاناً." } } },
		{ foes = { { hero = "Saltcrow", level = 2, power = 0.85 } }, before = {
			{ "Saltcrow", "راكب بلا وجه، دفع لي بقطعة من سيف. لم أسأل، فالذهب أيضاً لا يتكلم." },
			{ "you", "أعطيني القطعة." },
			{ "Saltcrow", "أعطيك رصاصة، ثم نتفاهم على الباقي." },
		}, after = { { "Saltcrow", "نزل عند جبل اليشم. وقال إنه ينتظر من يحمل المقبض… ينتظرك أنت." } } },
	} },
	{ Ar = "قمة اليشم", En = "THE JADE SUMMIT", faction = "Jade", steps = {
		{ foes = { { hero = "BullKing", level = 2, power = 0.72 } }, before = {
			{ "BullKing", "صعد قبلك واحد له مشيتك نفسها. كسر سبعة أبواب ولم يلتفت." },
			{ "you", "هذا الذي أبحث عنه." },
			{ "BullKing", "إذاً ادفع ثمن الأبواب السبعة." },
		}, after = { { "BullKing", "اصعد. عند القمة من يضحك على كل هذا." } } },
		{ foes = { { hero = "Wukong", level = 3, power = 0.95 } }, before = {
			{ "Wukong", "أخيراً! خمس أمم تبحث عن لص، واللص يحمل المقبض في يده ويسأل الناس عنه!" },
			{ "you", "ماذا تقصد؟" },
			{ "Wukong", "القَسَم لا يكسره عدو. يكسره فقط آخر من أقسم عليه. تذكّر… أو دعني أذكّرك بعصاي!" },
		}, after = { { "Wukong", "القطعة الخامسة لك. والآن انزل إلى القلعة، فهناك من ينتظر أن تعترف." } } },
	} },
	{ Ar = "آخر من أقسم", En = "THE LAST TO SWEAR", faction = "Crown", steps = {
		{ foes = { { hero = "mirror", level = 3, power = 1.1, wrath = 100 } }, before = {
			{ "narrator", "اكتمل النصل، وظهر الاسم على المقبض: اسمك أنت." },
			{ "narrator", "كنت آخر حارس أقسم تلك الليلة. رأيت السفن فظننتها غزواً، ورفعت السيف أولاً." },
			{ "shadow", "أنا ما تركته خلفك حين هربت. حملت الذنب وحدي طوال هذا الطريق." },
			{ "you", "لن أهرب هذه المرة." },
		}, after = {
			{ "shadow", "إذاً… أقسم من جديد. وهذه المرة، ابقَ." },
			{ "narrator", "انطفأ الحريق أخيراً. ووقفت خمس أمم أمام سيف واحد، فيه خمسة شقوق ظاهرة، ليتذكر الجميع أن القَسَم يُكسر… ويُصلح." },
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
function Story.foes(index, hero, skin, losses)
	local out = {}
	local mercy = 1 - 0.1 * math.clamp(losses or 0, 0, 4)
	for i, f in Story.Steps[index].foes do
		local mirror = f.hero == "mirror"
		out[i] = { hero = mirror and hero or f.hero, skin = mirror and (skin % 3 + 1) or f.skin or 1, level = f.level, power = (f.power or 1) * mercy, wrath = f.wrath, name = mirror and "ظلّك" or nil }
	end
	return out
end

return Story
