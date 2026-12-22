-- OATHSTEEL voices: every fighter speaks the language of their people. All lines are written for this
-- game. Each line is { spoken words, Arabic subtitle, how to say it with a Latin alphabet (optional) }.
--
-- Three ways to be heard, best first:
--   1. Voices.Recorded  - your own recordings: paste sound ids you own, for example
--      Voices.Recorded.Wukong = { intro = "rbxassetid://123", kill = "...", wrath = "...", cry = "..." }
--   2. Voices.Speech    - Roblox speech voices per language; languages without an id are not spoken by
--      a voice of another language, because that sounds wrong
--   3. a shout from the fighter, with the words shown as a subtitle
local Voices = {}
Voices.Recorded = {}
-- { male, female }. Italian reads Latin and German reads Norse; add the ids for the other languages
-- from the "artificial voices" list in the Roblox documentation.
Voices.Speech = { Latin = { "301", "302" }, Norse = { "201", "202" }, Japanese = nil, Chinese = nil, Arabic = nil }

local L = {}
local function hero(id, lang, female, pitch, speed, intro, kill, wrath, cry, english)
	L[id] = { lang = lang, female = female, pitch = pitch, speed = speed, intro = intro, kill = kill, wrath = wrath, cry = cry, voice = english }
end

------------------------------------------------ Order of the Ashen Crown: Latin
hero("Bellwarden", "Latin", false, -6, 0.85,
	{ "Quisque pulsus nomen est. Hac nocte tuum pulso.", "كل رنّة اسم، والليلة أرنّ اسمك." },
	{ "Campana silet.", "سكن الجرس." }, { "Audi caelum frangi!", "اسمع السماء وهي تنشقّ!" }, { "Ferrum!", "حديد!" })
hero("Candlebearer", "Latin", true, -1, 0.95,
	{ "Per urbem mortuam hanc flammam tuli.", "حملت هذه الشعلة وسط مدينة ميتة." },
	{ "Cera te tegat.", "خلّ الشمع يغطيك." }, { "Mecum arde!", "احترق معي!" }, { "Ignis!", "نار!" })
hero("Portcullis", "Latin", false, -7, 0.85,
	{ "Haec porta fortiori numquam patuit.", "هذه البوابة ما انفتحت لأقوى منك." },
	{ "Clausa est.", "مغلقة." }, { "Murus ambulat!", "السور يمشي!" }, { "Sta!", "قف!" })
hero("Quillon", "Latin", false, 2, 1.05,
	{ "Acies dimidium gladii est.", "النصل نصف السيف فقط." },
	{ "Lectio finita est.", "انتهى الدرس." }, { "Utraque manu!", "بكلتا اليدين!" }, { "Nunc!", "الآن!" })

------------------------------------------------ Children of Rime: Old Norse
hero("Floebreaker", "Norse", true, -5, 0.92,
	{ "Ek braut haf til at standa hér.", "كسرت بحراً لأقف هنا." },
	{ "Íss heldr því er hann tekr.", "الجليد لا يردّ ما يأخذ." }, { "Klofna!", "انشقّ!" }, { "Högg!", "ضربة!" })
hero("Sealhunter", "Norse", false, -3, 1.08,
	{ "Renn! Mér líka þeir er renna.", "اهرب! أحب الذين يهربون." },
	{ "Vetrarforði.", "مؤونة الشتاء." }, { "Ek finn þef þinn!", "أشمّ رائحتك!" }, { "Hlaup!", "انقضّ!" })
hero("Runewife", "Norse", true, 1, 0.88,
	{ "Endir þinn er þegar ristinn.", "نهايتك محفورة من قبل." },
	{ "Svá sem ritat var.", "كما كُتب." }, { "Vaknið, fornar rúnar!", "استيقظي يا رون الأقدمين!" }, { "Rúnar!", "رون!" })
hero("Harpooner", "Norse", false, -4, 0.95,
	{ "Stærri hefi ek dregit ór myrkara vatni.", "سحبت أكبر منك من ماء أظلم." },
	{ "Dreginn at landi.", "سُحب إلى الشاطئ." }, { "Nú kennir þú taugarinnar!", "الآن تحسّ بالحبل!" }, { "Drag!", "اسحب!" })

------------------------------------------------ Crimson Lantern Isles: Japanese
hero("EmberLantern", "Japanese", false, -4, 0.9,
	{ "灯籠を一つ。今朝、お前のために灯した。", "فانوس واحد، أشعلته لك هذا الصباح.", "Toro o hitotsu. Kesa, omae no tame ni tomoshita." },
	{ "静かに消えよ。", "انطفئ بهدوء.", "Shizuka ni kieyo." }, { "熾火よ、開け!", "تفتّحي أيتها الجمرة!", "Okibi yo, hirake!" }, { "斬る!", "أقطع!", "Kiru!" })
hero("PaperCrane", "Japanese", true, 3, 0.98,
	{ "そっと歩きなさい。雨が聞いている。", "امشِ بخفّة، المطر يسمع.", "Sotto arukinasai. Ame ga kiite iru." },
	{ "折り畳んだ。", "طُويت.", "Oritatanda." }, { "咲け!", "تفتّحي!", "Sake!" }, { "舞え!", "ارقصي!", "Mae!" })
hero("IronJailer", "Japanese", false, -9, 0.84,
	{ "お前の牢は用意してある。", "زنزانتك جاهزة.", "Omae no ro wa yoi shite aru." },
	{ "刑は終わった。", "نُفّذ الحكم.", "Kei wa owatta." }, { "誰も逃がさん!", "لا أحد يفلت مني!", "Dare mo nigasan!" }, { "動くな!", "لا تتحرك!", "Ugoku na!" })
hero("GaleReaper", "Japanese", true, 0, 1.02,
	{ "お前が生まれる前から、風は私を選んでいた。", "الريح اختارتني قبل أن تولد.", "Omae ga umareru mae kara, kaze wa watashi o erande ita." },
	{ "散れ。", "تبعثر.", "Chire." }, { "嵐よ、起これ!", "انهضي يا عاصفة!", "Arashi yo, okore!" }, { "風よ!", "يا ريح!", "Kaze yo!" })

------------------------------------------------ Court of the Jade Summit: Chinese
hero("Wukong", "Chinese", false, 5, 1.15,
	{ "天庭早就试过了,去问问他们结果如何!", "السماء جرّبت قبلك، اسألهم كيف انتهى!", "Tianting zao jiu shi guo le, qu wenwen tamen jieguo ruhe!" },
	{ "哈!太慢了!", "ها! بطيء جداً!", "Ha! Tai man le!" }, { "长!长!长!", "اكبري يا عصاي! اكبري!", "Zhang! Zhang! Zhang!" }, { "吃俺老孙一棒!", "خذها من عصا سون العجوز!", "Chi an Lao Sun yi bang!" })
hero("Nezha", "Chinese", false, 7, 1.12,
	{ "重生一次,我就没了耐心。", "وُلدت من جديد، فصرت قليل الصبر.", "Chongsheng yi ci, wo jiu mei le naixin." },
	{ "莲花与烈火。", "لوتس ونار.", "Lianhua yu liehuo." }, { "风火轮,起!", "انهضي يا عجلات النار والريح!", "Feng huo lun, qi!" }, { "看枪!", "احذر الرمح!", "Kan qiang!" })
hero("IronFan", "Chinese", true, -2, 0.95,
	{ "一扇,你便在千里之外。", "تلويحة واحدة وتصير على بعد ألف ميل.", "Yi shan, ni bian zai qian li zhi wai." },
	{ "真无趣。", "يا للملل.", "Zhen wuqu." }, { "尝尝山风!", "ذق ريح الجبل!", "Changchang shan feng!" }, { "去!", "ابتعد!", "Qu!" })
hero("BullKing", "Chinese", false, -10, 0.84,
	{ "跪下,不然就把你踩进地里!", "اركع، أو أدوسك حتى تغوص في الأرض!", "Gui xia, buran jiu ba ni cai jin di li!" },
	{ "踏平了。", "سُوّي بالأرض.", "Ta ping le." }, { "老牛一怒,山也低头!", "إذا غضب الثور انحنى له الجبل!", "Lao niu yi nu, shan ye ditou!" }, { "滚开!", "ابتعد عن طريقي!", "Gun kai!" })

------------------------------------------------ The Free Tide: English at sea, Arabic in the desert
hero("Saltcrow", "English", true, 2, 1.12,
	{ "My ship sank. My aim did not.", "غرقت سفينتي، وما غرق تصويبي." },
	{ "Keep the coin. You will need it below.", "احتفظ بالقطعة، تحتاجها في الأعماق." }, { "All guns, my darlings!", "كل المدافع يا أحبّتي!" }, { "Fire!", "نار!" }, "2")
hero("SamoomFaris", "Arabic", false, -2, 0.95,
	{ "الصحراء بلا أسوار، وسيفي كذلك.", "الصحراء بلا أسوار، وسيفي كذلك." },
	{ "عُد إلى الرمل.", "عُد إلى الرمل." }, { "اركبوا ريح السَّموم!", "اركبوا ريح السَّموم!" }, { "خُذها!", "خُذها!" })
hero("NightJasmine", "Arabic", true, -1, 1,
	{ "شممتَ الياسمين؟ كان ذلك التحذير.", "شممتَ الياسمين؟ كان ذلك التحذير." },
	{ "نَم.", "نَم." }, { "أزهِر في الظلام!", "أزهِر في الظلام!" }, { "الآن!", "الآن!" })
hero("Anchorman", "English", false, -8, 0.9,
	{ "Heavy? I carried it here for you.", "ثقيلة؟ حملتها إلى هنا لأجلك." },
	{ "Down you go.", "إلى القاع." }, { "Drag the sea floor!", "اجرف قاع البحر!" }, { "Heave!", "ارفع!" }, "7")

Voices.Lines = L
Voices.Kinds = { "intro", "kill", "wrath", "cry" }

-- which speech voice reads this fighter's lines, or nil when their language has none
function Voices.of(id)
	local h = L[id]
	local s = Voices.Speech[h.lang]
	return h.voice or s and s[h.female and 2 or 1]
end
function Voices.recorded(id, kind)
	local r = Voices.Recorded[id]
	local s = r and r[kind]
	return s ~= nil and s ~= "" and s or nil
end

return Voices
