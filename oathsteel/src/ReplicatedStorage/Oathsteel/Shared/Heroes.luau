-- OATHSTEEL: factions, heroes and full movesets. Every hero here is original to this game,
-- except the four Jade Court heroes, who come from public-domain Chinese classics
-- (Journey to the West, Investiture of the Gods) in our own design.
--
-- Move fields: t windup, r recovery, d damage, k kind, dir fixed direction (nil = follows guard),
-- ub unblockable, ud undodgeable, ha hyper armour, sup superior block, bleed/burn total damage,
-- lunge forward travel, range reach, arc half angle, push/pull studs, stun seconds, down knockdown,
-- heal share of damage, sap stamina, aoe hits all around, gain/need/spend stacks, soft soft-feints,
-- nxt chain table, enter stance after the move, a animation name.
-- Balance dials per hero: hp, and power, which scales all of that hero's damage.
local Heroes = {}

local function L(t, d, o)
	local m = { k = "light", t = t, d = d, r = 0.42, range = 9, lunge = 3.2, arc = 55, a = "swing" }
	for k, v in o or {} do m[k] = v end
	return m
end
local function H(t, d, o)
	local m = { k = "heavy", t = t, d = d, r = 0.62, range = 10, lunge = 4.6, arc = 65, a = "swing", feint = true }
	for k, v in o or {} do m[k] = v end
	return m
end
local function B(t, o)
	local m = { k = "bash", t = t, d = 0, r = 0.55, range = 7.6, lunge = 5, arc = 50, a = "bash", ub = true, stun = 0.55, dir = 1 }
	for k, v in o or {} do m[k] = v end
	return m
end

Heroes.Factions = {
	{ id = "Crown", En = "ORDER OF THE ASHEN CROWN", Ar = "رهبنة التاج الرمادي", color = { 196, 160, 92 }, blurbAr = "حرّاس مملكة احترقت، يقاتلون بالحديد والشمع والأجراس." },
	{ id = "Rime", En = "CHILDREN OF RIME", Ar = "أبناء الصقيع", color = { 128, 178, 204 }, blurbAr = "صيّادو الجليد والحيتان في أقصى الشمال." },
	{ id = "Lantern", En = "CRIMSON LANTERN ISLES", Ar = "جزر الفانوس القرمزي", color = { 206, 62, 50 }, blurbAr = "مبارزون يحرسون موتاهم بفوانيس لا تنطفئ." },
	{ id = "Jade", En = "COURT OF THE JADE SUMMIT", Ar = "بلاط قمة اليشم", color = { 74, 178, 124 }, blurbAr = "أبطال الأساطير الصينية القديمة، وعلى رأسهم سون ووكونغ." },
	{ id = "Tide", En = "THE FREE TIDE", Ar = "المدّ الحر", color = { 224, 134, 58 }, blurbAr = "قراصنة وفرسان صحراء ما يركعون لأي تاج." },
}

local list = {}
local function hero(h) list[#list + 1] = h end

---------------------------------------------------------------- ORDER OF THE ASHEN CROWN
hero({
	id = "Bellwarden", faction = "Crown", En = "BELLWARDEN", person = "Aldric Vane", Ar = "حارس الجرس", level = 2,
	roleAr = "ثقيل: كل ضربة تزيد رنين الجرس، والرنين الكامل ما ينصد", hp = 126, power = 0.92, st = 120, speed = 0.92, weapon = "bellmaul",
	stack = { max = 3, En = "TOLL", Ar = "رنين" },
	open = { light = "L1", heavy = "H1", special = "Shoulder" }, dodge = { heavy = "Vault" }, sprint = "Charge",
	riposte = { light = "Knell", heavy = "Knell" },
	moves = {
		L1 = L(0.5, 11, { gain = 1, nxt = { light = "L2", heavy = "H2", special = "Shoulder" } }),
		L2 = L(0.5, 10, { gain = 1, nxt = { heavy = "H2", special = "Shoulder" } }),
		H1 = H(0.9, 27, { ha = 0.45, gain = 1, soft = { special = "Shoulder" }, nxt = { light = "L2", heavy = "H2" } }),
		H2 = H(0.95, 30, { ha = 0.4, need = 3, spend = true, a = "slam", nxt = { heavy = "Peal" } }),
		Peal = H(1.1, 34, { ub = true, aoe = true, a = "spin", range = 11, spend = true, r = 0.9 }),
		Shoulder = B(0.6, { gain = 1, nxt = { light = "L2", heavy = "H2" }, En = "Shoulder Toll", Ar = "دفعة الكتف" }),
		Vault = H(0.75, 20, { a = "slam", lunge = 7, dir = 1 }),
		Knell = H(0.55, 24, { gain = 2, a = "butt", dir = 1 }),
		Charge = H(0.6, 22, { ha = 0.1, down = true, a = "bash", lunge = 9, dir = 1 }),
	},
	list = { { "Shoulder", "دفعة كتف توقف الخصم وتفتح سلسلة" }, { "H2", "مع 3 رنّات تصير ضربة غير قابلة للصد" }, { "Peal", "دوران الجرس: يضرب كل من حوله" } },
	exec = "hammer",
})
hero({
	id = "Candlebearer", faction = "Crown", En = "CANDLEBEARER", person = "Isolde Marr", Ar = "حاملة الشموع", level = 2, female = true,
	roleAr = "هجين: سيف ومبخرة مشتعلة على سلسلة تحرق الخصم", hp = 136, power = 1.03, st = 125, speed = 1, weapon = "swordcenser",
	open = { light = "L1", heavy = "H1", special = "Censer" }, dodge = { light = "Wisp", special = "Censer" }, sprint = "Pilgrim",
	deflect = "Brand",
	moves = {
		L1 = L(0.46, 10, { nxt = { light = "L2", heavy = "H2", special = "Censer" } }),
		L2 = L(0.48, 9, { ud = true, nxt = { heavy = "H2", special = "Halo" } }),
		H1 = H(0.82, 24, { soft = { special = "Censer", light = "L2" }, nxt = { light = "L2", heavy = "H2", special = "Halo" } }),
		H2 = H(0.86, 26, { nxt = { special = "Halo" } }),
		Censer = { k = "shot", t = 0.7, d = 6, r = 0.6, range = 15, arc = 14, lunge = 0, a = "whip", ub = true, burn = 12, dir = 1, feint = true, nxt = { light = "L2" }, En = "Censer Cast", Ar = "رمية المبخرة" },
		Halo = H(1.0, 20, { ub = true, aoe = true, a = "spin", burn = 12, range = 11, r = 0.85, En = "Burning Halo", Ar = "الهالة المشتعلة" }),
		Wisp = L(0.5, 12, { burn = 5, lunge = 5 }),
		Brand = H(0.36, 14, { ub = true, burn = 16, a = "thrust" }),
		Pilgrim = H(0.55, 21, { a = "thrust", lunge = 9, dir = 1 }),
	},
	list = { { "Censer", "تضرب من بعيد وتشعل الخصم" }, { "Halo", "دوران ناري ما ينصد" }, { "Brand", "بعد الديفلكت: طعنة تترك حرق طويل" } },
	exec = "ignite",
})
hero({
	id = "Portcullis", faction = "Crown", En = "PORTCULLIS", person = "Rourke Hale", Ar = "بوابة الحديد", level = 1,
	roleAr = "دبابة: درع باب قلعة يصد كل الاتجاهات", hp = 149, power = 0.98, st = 130, speed = 0.88, weapon = "gateshield",
	open = { light = "L1", heavy = "H1", special = { stance = "Gate" } }, dodge = { special = "Ram" }, sprint = "Siege",
	riposte = { light = "Hinge", heavy = "Hinge" },
	stances = { Gate = { full = true, drain = 9, speed = 0.45, En = "SHUT GATE", Ar = "البوابة المغلقة", open = { light = "Hinge", heavy = "Drop", special = { stance = false } } } },
	moves = {
		L1 = L(0.52, 12, { a = "thrust", nxt = { light = "L2", heavy = "H2", special = "Ram" } }),
		L2 = L(0.5, 10, { a = "thrust", nxt = { heavy = "H2", special = "Ram" } }),
		H1 = H(0.88, 27, { ha = 0.5, soft = { special = "Ram" }, nxt = { light = "L2", heavy = "H2", special = "Ram" } }),
		H2 = H(0.94, 27, { ha = 0.4, soft = { special = "Ram" }, enter = "Gate" }),
		Ram = B(0.56, { push = 7, stun = 0.6, a = "shieldbash", nxt = { light = "L2", heavy = "Drop" }, En = "Gate Ram", Ar = "صدمة الدرع" }),
		Hinge = L(0.42, 13, { a = "shieldbash", stun = 0.55, dir = 1 }),
		Drop = H(1.0, 25, { ub = true, down = true, a = "shieldslam", dir = 1, En = "Falling Gate", Ar = "سقوط البوابة" }),
		Siege = B(0.5, { lunge = 11, push = 11, down = true, a = "shieldbash" }),
	},
	list = { { "Gate", "صد كامل من كل الجهات مقابل استنزاف اللياقة" }, { "Ram", "ضربة درع تدفع الخصم للخلف" }, { "Drop", "تهوي بالدرع وتطرحه أرضاً" } },
	exec = "gate",
})
hero({
	id = "Quillon", faction = "Crown", En = "QUILLON", person = "Theo Finch", Ar = "سيّد المقبض", level = 3,
	roleAr = "تقني: يقلب السيف ويضرب بالمقبض ليكسر توقّعك", hp = 134, power = 1.03, st = 125, speed = 1, weapon = "longsword",
	open = { light = "L1", heavy = "H1", special = { stance = "HalfSword" } }, dodge = { light = "Step", special = "Pommel" }, sprint = "Lance",
	riposte = { light = "Bind", heavy = "Mordhau" },
	stances = { HalfSword = { speed = 0.75, time = 2.2, En = "HALF-SWORD", Ar = "نصف السيف", open = { light = "Needle", heavy = "Mordhau", gb = "Lever", special = { stance = false } } } },
	moves = {
		L1 = L(0.48, 11, { nxt = { light = "L2", heavy = "H2", special = "Pommel" } }),
		L2 = L(0.46, 11, { nxt = { heavy = "H2", special = "Pommel" } }),
		H1 = H(0.8, 25, { soft = { light = "Needle", special = "Pommel" }, nxt = { light = "L2", heavy = "H2" } }),
		H2 = H(0.84, 28, { soft = { special = "Pommel" }, enter = "HalfSword" }),
		Pommel = B(0.52, { d = 4, sap = 14, a = "butt", nxt = { light = "Needle", heavy = "Mordhau" }, En = "Pommel Jolt", Ar = "صدمة المقبض" }),
		Needle = L(0.44, 13, { ud = true, a = "thrust", bleed = 6, En = "Needle", Ar = "الإبرة" }),
		Mordhau = H(1.0, 33, { ub = true, a = "slam", nxt = { light = "L2" }, En = "Reversed Hammer", Ar = "المطرقة المقلوبة" }),
		Lever = B(0.6, { down = true, a = "hook", stun = 0.9, En = "Lever Throw", Ar = "رمية العتلة" }),
		Bind = L(0.36, 15, { a = "thrust", sup = true }),
		Step = L(0.5, 13, { lunge = 5 }),
		Lance = H(0.55, 23, { a = "thrust", lunge = 10, dir = 1 }),
	},
	list = { { "HalfSword", "وقفة نصف السيف: 3 خيارات مختلفة" }, { "Mordhau", "ضربة بالمقبض المقلوب ما تنصد" }, { "Lever", "كسر دفاع من الوقفة يطرحه أرضاً" } },
	exec = "thrust",
})

---------------------------------------------------------------- CHILDREN OF RIME
hero({
	id = "Floebreaker", faction = "Rime", En = "FLOEBREAKER", person = "Hroda Isvein", Ar = "كاسرة الجليد", level = 2, female = true,
	roleAr = "ثقيلة: فأس ضخم بدرع صلابة وضربات أرضية", hp = 121, power = 0.91, st = 120, speed = 0.93, weapon = "iceaxe",
	open = { light = "L1", heavy = "H1", special = "Crack" }, dodge = { heavy = "Calve" }, sprint = "Avalanche",
	moves = {
		L1 = L(0.52, 12, { nxt = { light = "L2", heavy = "H2", special = "Crack" } }),
		L2 = L(0.52, 11, { a = "butt", stun = 0.5, nxt = { heavy = "H2", special = "Crack" } }),
		H1 = H(0.88, 28, { ha = 0.4, soft = { light = "L2" }, nxt = { light = "L2", heavy = "H2", special = "Crack" } }),
		H2 = H(0.92, 31, { ha = 0.35, nxt = { heavy = "Sunder", special = "Crack" } }),
		Sunder = H(1.05, 36, { ub = true, ha = 0.3, a = "slam", r = 0.85, En = "Sunder", Ar = "الفلق" }),
		Crack = { k = "bash", t = 0.78, d = 10, r = 0.7, range = 13, arc = 40, lunge = 2, a = "slam", ub = true, stun = 0.7, slow = 2.5, dir = 1, feint = true, nxt = { light = "L2", heavy = "H2" }, En = "Ice Crack", Ar = "شق الجليد" },
		Calve = H(0.7, 22, { ud = true, lunge = 6 }),
		Avalanche = H(0.62, 25, { ub = true, lunge = 11, a = "slam", dir = 1 }),
	},
	list = { { "Crack", "تضرب الأرض: موجة جليد تبطّئ الخصم" }, { "Sunder", "نهاية السلسلة: فلق غير قابل للصد" }, { "H1", "درع صلابة يكمل الضربة حتى لو انضربت" } },
	exec = "cleave",
})
hero({
	id = "Sealhunter", faction = "Rime", En = "SEALHUNTER", person = "Ulfar Kaldr", Ar = "صيّاد الفقمة", level = 2,
	roleAr = "قاتل سريع: معولا جليد يعلّقان في الخصم", hp = 110, power = 0.95, st = 130, speed = 1.08, weapon = "picks",
	open = { light = "L1", heavy = "H1", special = "Hook" }, dodge = { light = "Slip", heavy = "Rake", special = "Hook" }, sprint = "Pounce",
	deflect = "Gaff",
	moves = {
		L1 = L(0.44, 9, { nxt = { light = "L2", heavy = "H2", special = "Hook" } }),
		L2 = L(0.42, 9, { nxt = { light = "L3", heavy = "H2", special = "Hook" } }),
		L3 = L(0.42, 9, { bleed = 6, nxt = { heavy = "H2" } }),
		H1 = H(0.76, 22, { soft = { light = "L2", special = "Hook" }, nxt = { light = "L2", heavy = "H2" } }),
		H2 = H(0.78, 24, { ha = 0.4, bleed = 6, nxt = { light = "L3", heavy = "Frenzy" } }),
		Frenzy = H(0.95, 28, { ub = true, ha = 0.3, a = "cross", nxt = { light = "L2" }, En = "Frost Frenzy", Ar = "هيجان الصقيع" }),
		Hook = B(0.6, { d = 5, pull = 4, a = "hook", stun = 0.6, nxt = { light = "L3", heavy = "H2" }, En = "Ice Hook", Ar = "خطاف الجليد" }),
		Slip = L(0.46, 11, { lunge = 6 }),
		Rake = H(0.62, 18, { bleed = 8, lunge = 6 }),
		Gaff = L(0.3, 12, { ub = true, bleed = 14, a = "cross", stun = 0.7 }),
		Pounce = H(0.52, 20, { lunge = 12, a = "cross", dir = 1, bleed = 6 }),
	},
	list = { { "Hook", "يعلّق معوله ويسحبك له" }, { "Frenzy", "ضربتان متقاطعتان ما تنصد" }, { "Gaff", "ديفلكت مع نزيف قوي" } },
	exec = "dual",
})
hero({
	id = "Runewife", faction = "Rime", En = "RUNEWIFE", person = "Sigrun Ashlock", Ar = "ساحرة الرون", level = 3, female = true,
	roleAr = "داعمة: تنقش الرون بضرباتها وتفجّرها", hp = 129, power = 0.99, st = 130, speed = 0.98, weapon = "runestaff",
	stack = { max = 4, En = "RUNES", Ar = "رون" },
	open = { light = "L1", heavy = "H1", special = "Seal" }, dodge = { light = "Drift", special = "Gust" }, sprint = "Omen",
	riposte = { light = "Gust", heavy = "Doom" },
	moves = {
		L1 = L(0.48, 10, { gain = 1, range = 10.5, nxt = { light = "L2", heavy = "H2", special = "Gust" } }),
		L2 = L(0.48, 9, { gain = 1, a = "butt", nxt = { light = "L3", heavy = "H2", special = "Gust" } }),
		L3 = L(0.5, 10, { gain = 1, a = "thrust", ud = true }),
		H1 = H(0.84, 23, { gain = 1, range = 11, soft = { special = "Gust" }, nxt = { light = "L2", heavy = "H2" } }),
		H2 = H(0.88, 25, { gain = 1, range = 11, nxt = { special = "Seal" } }),
		Gust = B(0.58, { push = 8, range = 9, a = "palm", nxt = { light = "L3" }, En = "Winter Gust", Ar = "هبّة الشتاء" }),
		Seal = { k = "bash", t = 0.85, d = 8, r = 0.7, range = 12, arc = 45, lunge = 0, a = "slam", ub = true, stun = 0.6, spend = true, per = 5, healper = 4, dir = 1, feint = true, En = "Break the Runes", Ar = "تفجير الرون" },
		Doom = H(0.7, 26, { gain = 2, a = "slam", dir = 1 }),
		Drift = L(0.5, 11, { gain = 1, a = "thrust", lunge = 5 }),
		Omen = H(0.58, 21, { gain = 1, a = "slam", lunge = 10, dir = 1 }),
	},
	list = { { "L1", "كل إصابة تنقش رون على الخصم" }, { "Seal", "تفجّر الرون: ضرر وعلاج حسب عددها" }, { "Gust", "هبّة تدفع الخصم بعيد عن الحافة أو إليها" } },
	exec = "staff",
})
hero({
	id = "Harpooner", faction = "Rime", En = "HARPOONER", person = "Bjarke Tand", Ar = "صائد الحيتان", level = 1,
	roleAr = "متحكم بالمسافة: حربة بسلسلة تجيبك لين عنده", hp = 132, power = 1.03, st = 120, speed = 0.96, weapon = "harpoon",
	open = { light = "L1", heavy = "H1", special = "Cast" }, dodge = { light = "Jab", special = "Boot" }, sprint = "Breach",
	moves = {
		L1 = L(0.5, 10, { a = "thrust", range = 11.5, nxt = { light = "L2", heavy = "H2", special = "Boot" } }),
		L2 = L(0.48, 10, { a = "thrust", range = 11.5, bleed = 5, nxt = { heavy = "H2", special = "Boot" } }),
		H1 = H(0.84, 25, { range = 12, soft = { special = "Boot" }, nxt = { light = "L2", heavy = "H2" } }),
		H2 = H(0.9, 28, { range = 12, a = "thrust", bleed = 6, soft = { special = "Boot" } }),
		Cast = { k = "shot", t = 0.85, d = 9, r = 0.75, range = 24, arc = 9, lunge = 0, a = "throw", ub = true, pull = 14, stun = 0.75, dir = 1, feint = true, nxt = { light = "L2", heavy = "H2" }, En = "Harpoon Cast", Ar = "رمية الحربة" },
		Boot = B(0.52, { a = "kick", push = 5, nxt = { light = "L2" }, En = "Deck Boot", Ar = "ركلة السطح" }),
		Jab = L(0.5, 12, { a = "thrust", range = 11, lunge = 4 }),
		Breach = H(0.58, 23, { a = "thrust", lunge = 11, bleed = 6, dir = 1 }),
	},
	list = { { "Cast", "يرمي الحربة ويسحبك من بعيد" }, { "Boot", "ركلة تكسر الدفاع وتدفع" }, { "H2", "طعنة طويلة مع نزيف" } },
	exec = "impale",
})

---------------------------------------------------------------- CRIMSON LANTERN ISLES
hero({
	id = "EmberLantern", faction = "Lantern", En = "EMBER LANTERN", person = "Kagehira Ren", Ar = "فانوس الجمر", level = 3,
	roleAr = "مبارز سحبة: يغمد سيفه ثم يقطع بلمحة", hp = 130, power = 1.02, st = 125, speed = 1.05, weapon = "katana",
	open = { light = "L1", heavy = "H1", special = { stance = "Sheathed" } }, dodge = { light = "Afterglow", heavy = "Fall", special = { stance = "Sheathed" } }, sprint = "Horizon",
	deflect = "Cinder",
	stances = { Sheathed = { speed = 0.7, time = 3, noblock = true, charge = 1.0, En = "SHEATHED", Ar = "السيف المغمود", open = { light = "Flash", heavy = "Dawn", special = { stance = false } } } },
	moves = {
		L1 = L(0.45, 11, { nxt = { light = "L2", heavy = "H2", special = { stance = "Sheathed" } } }),
		L2 = L(0.44, 11, { nxt = { heavy = "H2", special = { stance = "Sheathed" } } }),
		H1 = H(0.78, 24, { soft = { light = "L2" }, nxt = { light = "L2", heavy = "H2", special = { stance = "Sheathed" } } }),
		H2 = H(0.82, 27, { enter = "Sheathed" }),
		Flash = L(0.4, 13, { a = "draw", ud = true, lunge = 5, range = 10, En = "Flash Draw", Ar = "سحبة البرق" }),
		Dawn = H(0.86, 32, { a = "draw", ub = true, lunge = 7, range = 11, En = "First Light", Ar = "أول الضوء" }),
		Afterglow = L(0.46, 12, { lunge = 6 }),
		Fall = H(0.66, 20, { lunge = 6 }),
		Cinder = L(0.28, 16, { a = "draw", ub = true, burn = 8 }),
		Horizon = H(0.5, 22, { a = "draw", lunge = 13 }),
	},
	list = { { "Sheathed", "يغمد السيف: بدون صد لكن ضرباته أخطر" }, { "Dawn", "سحبة ثقيلة غير قابلة للصد" }, { "Cinder", "ديفلكت مع جمر حارق" } },
	exec = "iai",
})
hero({
	id = "PaperCrane", faction = "Lantern", En = "PAPER CRANE", person = "Shiro Okiku", Ar = "الكركي الورقي", level = 3, female = true,
	roleAr = "مخادعة: مظلة بحافة شفرات، تفتحها درع وتطويها سيف", hp = 132, power = 1.07, st = 135, speed = 1.06, weapon = "umbrella",
	open = { light = "L1", heavy = "H1", special = { stance = "Open" } }, dodge = { light = "Feather", special = "Bloom" }, sprint = "Glide",
	riposte = { light = "Feather", heavy = "Whirl" },
	stances = { Open = { full = true, drain = 14, time = 1.6, speed = 0.8, En = "OPEN CANOPY", Ar = "المظلة المفتوحة", open = { light = "Bloom", heavy = "Whirl", special = { stance = false } } } },
	moves = {
		L1 = L(0.44, 9, { a = "thrust", nxt = { light = "L2", heavy = "H2", special = "Bloom" } }),
		L2 = L(0.44, 9, { nxt = { light = "L3", heavy = "H2", special = "Bloom" } }),
		L3 = L(0.46, 10, { ud = true, a = "spin", nxt = { heavy = "H2" } }),
		H1 = H(0.78, 22, { soft = { light = "L2", special = "Bloom" }, nxt = { light = "L2", heavy = "H2" } }),
		H2 = H(0.82, 24, { soft = { special = "Bloom" }, bleed = 6, nxt = { heavy = "Whirl" } }),
		Bloom = B(0.5, { a = "shieldbash", push = 4, sap = 10, nxt = { light = "L3", heavy = "Whirl" }, En = "Bloom", Ar = "التفتّح" }),
		Whirl = H(0.92, 26, { ub = true, aoe = true, a = "spin", bleed = 8, range = 10, En = "Razor Whirl", Ar = "دوامة الشفرات" }),
		Feather = L(0.44, 12, { a = "thrust", lunge = 6, bleed = 4 }),
		Glide = H(0.55, 20, { a = "slam", lunge = 12, dir = 1 }),
	},
	list = { { "Open", "تفتح المظلة وتصد كل الجهات للحظة" }, { "Whirl", "دوامة شفرات حولها" }, { "Bloom", "تفتحها بوجهك وتربك دفاعك" } },
	exec = "spin",
})
hero({
	id = "IronJailer", faction = "Lantern", En = "IRON JAILER", person = "Gendo Iwao", Ar = "السجّان الحديدي", level = 2,
	roleAr = "مصارع: عصا قبض تثبّت الخصم في مكانه", hp = 121, power = 0.9, st = 115, speed = 0.87, weapon = "mancatcher",
	open = { light = "L1", heavy = "H1", special = "Clamp" }, dodge = { special = "Stomp" }, sprint = "Arrest",
	passiveArmor = true,
	moves = {
		L1 = L(0.54, 12, { a = "thrust", range = 11, nxt = { light = "L2", heavy = "H2", special = "Clamp" } }),
		L2 = L(0.54, 11, { nxt = { heavy = "H2", special = "Clamp" } }),
		H1 = H(0.92, 27, { ha = 0.35, soft = { special = "Clamp" }, nxt = { light = "L2", heavy = "H2" } }),
		H2 = H(0.98, 32, { ha = 0.35, a = "slam", soft = { special = "Clamp" }, nxt = { special = "Stomp" } }),
		Clamp = { k = "grab", t = 0.75, d = 12, r = 0.95, range = 10, arc = 30, lunge = 5, a = "hook", ub = true, stun = 0.85, sap = 18, heal = 0.5, dir = 1, feint = true, nxt = { light = "L2", heavy = "Judgement" }, En = "Iron Clamp", Ar = "الكمّاشة" },
		Judgement = H(0.95, 30, { ub = true, a = "slam", dir = 1, ha = 0.2, En = "Judgement", Ar = "الحُكم" }),
		Stomp = B(0.66, { d = 6, aoe = true, range = 8, a = "kick", stun = 0.6, ha = 0.2, En = "Stomp", Ar = "الدهس" }),
		Arrest = B(0.55, { lunge = 11, down = true, a = "hook", ha = 0.1 }),
	},
	list = { { "Clamp", "يمسكك بالكمّاشة ويسترجع صحته ويسحب لياقتك" }, { "Judgement", "بعد المسكة: ضربة هائلة" }, { "Stomp", "دهسة تهز كل اللي حوله" } },
	exec = "crush",
})
hero({
	id = "GaleReaper", faction = "Lantern", En = "GALE REAPER", person = "Hayate Suzu", Ar = "حاصدة الريح", level = 2, female = true,
	roleAr = "توازن: ناغيماكي طويل بحركات تغيّر اتجاهها", hp = 140, power = 1.04, st = 125, speed = 1.02, weapon = "nagamaki",
	open = { light = "L1", heavy = "H1", special = "Shear" }, dodge = { light = "Sidewind", heavy = "Crosswind", special = "Shear" }, sprint = "Squall",
	moves = {
		L1 = L(0.48, 11, { range = 10.5, nxt = { light = "L2", heavy = "H2", special = "Shear" } }),
		L2 = L(0.48, 11, { range = 10.5, nxt = { light = "L3", heavy = "H2", special = "Shear" } }),
		L3 = L(0.5, 11, { range = 10.5, ud = true }),
		H1 = H(0.82, 25, { range = 11, soft = { light = "Redirect", gb = "Shear", special = "Shear" }, nxt = { light = "L2", heavy = "H2" } }),
		H2 = H(0.86, 28, { range = 11, soft = { light = "Redirect", special = "Shear" }, nxt = { heavy = "Typhoon" } }),
		Redirect = L(0.4, 12, { range = 10.5, En = "Turning Wind", Ar = "تبدّل الريح" }),
		Shear = B(0.54, { a = "butt", nxt = { light = "L3", heavy = "Typhoon" }, En = "Shaft Shear", Ar = "ضربة المقبض" }),
		Typhoon = H(1.0, 33, { ub = true, range = 12, a = "spin", aoe = true, r = 0.85, En = "Typhoon", Ar = "الإعصار" }),
		Sidewind = L(0.48, 13, { lunge = 5 }),
		Crosswind = H(0.66, 21, { lunge = 6, ud = true }),
		Squall = H(0.56, 23, { lunge = 12 }),
	},
	list = { { "Redirect", "تلغي الثقيلة إلى خفيفة باتجاه ثاني" }, { "Shear", "ضربة بمقبض السلاح تفتح الدفاع" }, { "Typhoon", "نهاية السلسلة: إعصار ما ينصد" } },
	exec = "cleave",
})

---------------------------------------------------------------- COURT OF THE JADE SUMMIT
hero({
	id = "Wukong", faction = "Jade", En = "SUN WUKONG", person = "The Monkey King", Ar = "سون ووكونغ - ملك القرود", level = 3, featured = true,
	roleAr = "بهلواني: عصا سحرية تطول وتقصر ووقفة السحابة", hp = 131, power = 1.09, st = 140, speed = 1.08, weapon = "ruyi",
	stack = { max = 5, En = "MISCHIEF", Ar = "شقاوة" },
	open = { light = "L1", heavy = "H1", special = { stance = "Cloud" } }, dodge = { light = "Tumble", heavy = "PillarDrop", special = { stance = "Cloud" } }, sprint = "Somersault",
	deflect = "Tail", riposte = { light = "Tail", heavy = "Grow" },
	stances = { Cloud = { speed = 1.15, time = 2.4, regen = 14, noblock = true, evade = true, En = "CLOUD STANCE", Ar = "وقفة السحابة", open = { light = "Skip", heavy = "Grow", gb = "Trip", special = { stance = false } } } },
	moves = {
		L1 = L(0.44, 10, { gain = 1, range = 10.5, nxt = { light = "L2", heavy = "H2", special = { stance = "Cloud" } } }),
		L2 = L(0.42, 10, { gain = 1, range = 10.5, a = "butt", nxt = { light = "L3", heavy = "H2", special = { stance = "Cloud" } } }),
		L3 = L(0.44, 10, { gain = 1, range = 10.5, a = "spin", nxt = { heavy = "H2", special = { stance = "Cloud" } } }),
		H1 = H(0.78, 24, { gain = 1, range = 11, soft = { light = "L2", gb = "Trip" }, nxt = { light = "L2", heavy = "H2", special = { stance = "Cloud" } } }),
		H2 = H(0.82, 25, { gain = 1, range = 11, a = "slam", enter = "Cloud" }),
		Skip = L(0.38, 11, { gain = 1, a = "thrust", range = 13, ud = true, En = "Reaching Rod", Ar = "العصا الممتدة" }),
		Grow = H(0.95, 27, { ub = true, a = "slam", range = 15, spend = true, per = 2, r = 0.8, big = true, En = "Pillar of the Sea", Ar = "عمود البحر" }),
		Trip = B(0.56, { a = "sweep", down = true, stun = 0.9, range = 10, En = "Sweeping Rod", Ar = "كنسة الأرجل" }),
		Tail = L(0.32, 14, { gain = 2, a = "spin", ub = true, stun = 0.6 }),
		Tumble = L(0.46, 11, { gain = 1, lunge = 6, a = "spin" }),
		PillarDrop = H(0.7, 20, { a = "slam", lunge = 7, dir = 1 }),
		Somersault = H(0.55, 22, { a = "slam", lunge = 14, dir = 1, ud = true }),
	},
	list = { { "Cloud", "وقفة السحابة: يتفادى ويسترجع لياقته ويفتح 3 حركات" }, { "Grow", "العصا تكبر وتهوي، وتقوى مع الشقاوة" }, { "Trip", "يكنس رجولك ويطيحك" } },
	exec = "pillar",
})
hero({
	id = "Nezha", faction = "Jade", En = "NEZHA", person = "The Lotus Marshal", Ar = "نيزا - قائد اللوتس", level = 2,
	roleAr = "سريع: رمح لهب وحلقة سماوية ترتد", hp = 126, power = 1.07, st = 130, speed = 1.1, weapon = "firespear",
	open = { light = "L1", heavy = "H1", special = "Ring" }, dodge = { light = "Wheel", special = "Ring" }, sprint = "Meteor",
	deflect = "Lotus",
	moves = {
		L1 = L(0.46, 9, { a = "thrust", range = 11, nxt = { light = "L2", heavy = "H2", special = "Ring" } }),
		L2 = L(0.44, 9, { a = "thrust", range = 11, nxt = { light = "L3", heavy = "H2", special = "Ring" } }),
		L3 = L(0.44, 10, { range = 11, burn = 6 }),
		H1 = H(0.8, 23, { range = 11.5, soft = { light = "L2", special = "Ring" }, nxt = { light = "L2", heavy = "H2" } }),
		H2 = H(0.84, 25, { range = 11.5, burn = 6, nxt = { heavy = "Pinwheel" } }),
		Pinwheel = H(0.96, 28, { ub = true, aoe = true, a = "spin", burn = 8, range = 11, En = "Fire Pinwheel", Ar = "مروحة النار" }),
		Ring = { k = "shot", t = 0.62, d = 7, r = 0.6, range = 18, arc = 10, lunge = 0, a = "throw", ub = true, stun = 0.6, dir = 1, feint = true, nxt = { light = "L3", heavy = "H2" }, En = "Heaven Ring", Ar = "حلقة السماء" },
		Wheel = L(0.44, 12, { a = "thrust", lunge = 8 }),
		Lotus = L(0.3, 15, { ub = true, a = "spin", burn = 10 }),
		Meteor = H(0.48, 22, { a = "thrust", lunge = 14, burn = 6, dir = 1 }),
	},
	list = { { "Ring", "يرمي الحلقة السماوية وتوقفك من بعيد" }, { "Pinwheel", "دوران نار ما ينصد" }, { "Wheel", "تفادي على عجلات اللهب مع طعنة" } },
	exec = "ignite",
})
hero({
	id = "IronFan", faction = "Jade", En = "PRINCESS IRON FAN", person = "Tie Shan", Ar = "أميرة المروحة الحديدية", level = 3, female = true,
	roleAr = "تحكم: مروحتان حديديتان وعواصف تدفعك للحافة", hp = 133, power = 1.07, st = 135, speed = 1.04, weapon = "fans",
	open = { light = "L1", heavy = "H1", special = "Gale" }, dodge = { light = "Petal", special = "Gale" }, sprint = "Zephyr",
	deflect = "Return", riposte = { light = "Petal", heavy = "Monsoon" },
	moves = {
		L1 = L(0.44, 9, { nxt = { light = "L2", heavy = "H2", special = "Gale" } }),
		L2 = L(0.42, 9, { nxt = { light = "L3", heavy = "H2", special = "Gale" } }),
		L3 = L(0.42, 9, { bleed = 5, a = "cross", nxt = { heavy = "H2" } }),
		H1 = H(0.76, 21, { soft = { light = "L2", special = "Gale" }, nxt = { light = "L2", heavy = "H2", special = "Gale" } }),
		H2 = H(0.8, 24, { a = "cross", bleed = 5, soft = { special = "Gale" }, nxt = { heavy = "Monsoon" } }),
		Gale = B(0.62, { range = 13, arc = 30, push = 10, lunge = 0, a = "palm", stun = 0.5, sap = 8, feint = true, nxt = { light = "L3" }, En = "Banana-Leaf Gale", Ar = "عاصفة ورقة الموز" }),
		Monsoon = H(0.98, 27, { ub = true, aoe = true, a = "spin", push = 6, range = 11, En = "Monsoon", Ar = "الرياح الموسمية" }),
		Petal = L(0.44, 11, { lunge = 6, a = "cross" }),
		Return = L(0.3, 13, { ub = true, push = 9, a = "palm", stun = 0.7 }),
		Zephyr = H(0.52, 20, { lunge = 12, a = "cross", dir = 1 }),
	},
	list = { { "Gale", "عاصفة من بعيد تدفع الخصم للجدار أو الحافة" }, { "Return", "تعكس الضربة وتطيّر المهاجم" }, { "Monsoon", "دوران يبعد الجميع" } },
	exec = "dual",
})
hero({
	id = "BullKing", faction = "Jade", En = "BULL DEMON KING", person = "Niu Mowang", Ar = "ملك الثيران", level = 1,
	roleAr = "عملاق: شوكة حربية وقرون تنطح", hp = 140, power = 0.91, st = 115, speed = 0.86, weapon = "trident",
	open = { light = "L1", heavy = "H1", special = "Gore" }, dodge = { special = "Gore" }, sprint = "Stampede",
	riposte = { light = "Gore", heavy = "Quake" },
	moves = {
		L1 = L(0.54, 12, { a = "thrust", range = 11, nxt = { light = "L2", heavy = "H2", special = "Gore" } }),
		L2 = L(0.54, 12, { range = 11, nxt = { heavy = "H2", special = "Gore" } }),
		H1 = H(0.94, 29, { ha = 0.35, range = 11.5, soft = { special = "Gore" }, nxt = { light = "L2", heavy = "H2", special = "Gore" } }),
		H2 = H(1.0, 33, { ha = 0.3, range = 11.5, nxt = { heavy = "Quake" } }),
		Quake = H(1.12, 36, { ub = true, ha = 0.25, a = "slam", aoe = true, range = 12, down = true, r = 1.0, dir = 1, En = "Mountain Quake", Ar = "زلزال الجبل" }),
		Gore = B(0.6, { d = 6, lunge = 7, push = 6, ha = 0.4, a = "headbutt", nxt = { light = "L2", heavy = "H2" }, En = "Gore", Ar = "النطحة" }),
		Stampede = B(0.52, { d = 14, lunge = 14, down = true, ha = 0.1, a = "headbutt", En = "Stampede", Ar = "الاندفاع" }),
	},
	list = { { "Gore", "نطحة بالقرون بدرع صلابة" }, { "Quake", "زلزال يطرح كل من حوله" }, { "Stampede", "من الركض: اندفاع يكسر أي وقفة" } },
	exec = "crush",
})

---------------------------------------------------------------- THE FREE TIDE
hero({
	id = "Saltcrow", faction = "Tide", En = "CAPTAIN SALTCROW", person = "Nerissa Vox", Ar = "القبطانة سولتكرو", level = 2, female = true, featured = true,
	roleAr = "قرصانة: سيف بحري ومسدس صوّان وسط الكمبو", hp = 134, st = 130, speed = 1.04, weapon = "cutlasspistol",
	stack = { max = 2, En = "POWDER", Ar = "بارود", start = 2, regen = 9 },
	open = { light = "L1", heavy = "H1", special = "Shot" }, dodge = { light = "Swagger", special = "Hip" }, sprint = "Boarding",
	riposte = { light = "Hip", heavy = "Broadside" },
	moves = {
		L1 = L(0.46, 10, { nxt = { light = "L2", heavy = "H2", special = "Shot" } }),
		L2 = L(0.44, 10, { nxt = { light = "L3", heavy = "H2", special = "Hip" } }),
		L3 = L(0.46, 10, { a = "butt", stun = 0.5, nxt = { heavy = "H2", special = "Hip" } }),
		H1 = H(0.8, 24, { soft = { special = "Hip", gb = "Heel" }, nxt = { light = "L2", heavy = "H2", special = "Hip" } }),
		H2 = H(0.84, 26, { soft = { special = "Hip", gb = "Heel" }, nxt = { special = "Broadside", light = "L3" } }),
		Shot = { k = "shot", t = 0.8, d = 20, r = 0.7, range = 32, arc = 6, lunge = 0, a = "shoot", ub = true, dir = 1, feint = true, use = 1, nxt = { light = "L2" }, En = "Aimed Shot", Ar = "طلقة مصوّبة" },
		Hip = { k = "shot", t = 0.5, d = 14, r = 0.6, range = 14, arc = 12, lunge = 0, a = "shoot", ub = true, dir = 1, use = 1, nxt = { light = "L3", heavy = "H2" }, En = "Hip Shot", Ar = "طلقة خاطفة" },
		Broadside = { k = "shot", t = 0.9, d = 30, r = 0.95, range = 10, arc = 25, lunge = 2, a = "shoot", ub = true, dir = 1, feint = true, use = 2, push = 8, down = true, En = "Broadside", Ar = "رشقة الجانب" },
		Heel = B(0.5, { a = "kick", push = 6, nxt = { light = "L3", special = "Hip" }, En = "Boot Heel", Ar = "كعب الجزمة" }),
		Swagger = L(0.46, 12, { lunge = 5 }),
		Boarding = H(0.52, 22, { lunge = 12, a = "slam", dir = 1 }),
	},
	list = { { "Shot", "طلقة مصوّبة من بعيد تستهلك بارود" }, { "Hip", "تلغي الثقيلة إلى طلقة مفاجئة" }, { "Broadside", "طلقتين مع بعض تطيّح الخصم" } },
	exec = "pistol",
})
hero({
	id = "SamoomFaris", faction = "Tide", En = "FARIS OF THE SAMOOM", person = "Rakan ibn Dhar", Ar = "فارس السَّموم", level = 2, featured = true,
	roleAr = "فارس عربي: سيف مقوّس ودَرَقة وخدع رملية", hp = 126, st = 130, speed = 1.03, weapon = "saifshield",
	open = { light = "L1", heavy = "H1", special = "Sand" }, dodge = { light = "Karr", special = "Daraqa" }, sprint = "Ghara",
	deflect = "Farr", riposte = { light = "Daraqa", heavy = "Qasim" },
	moves = {
		L1 = L(0.46, 10, { nxt = { light = "L2", heavy = "H2", special = "Daraqa" } }),
		L2 = L(0.46, 10, { nxt = { light = "L3", heavy = "H2", special = "Daraqa" } }),
		L3 = L(0.46, 11, { bleed = 5, nxt = { special = "Daraqa" } }),
		H1 = H(0.8, 25, { soft = { special = "Sand", light = "L2" }, nxt = { light = "L2", heavy = "H2", special = "Daraqa" } }),
		H2 = H(0.84, 27, { sup = true, soft = { special = "Sand" }, nxt = { heavy = "Qasim" } }),
		Qasim = H(0.96, 32, { ub = true, a = "slam", En = "Qasim - The Divider", Ar = "القاسم" }),
		Sand = B(0.5, { a = "palm", range = 10, stun = 0.5, sap = 16, slow = 1.6, lunge = 1, nxt = { light = "L2", heavy = "H2" }, En = "Handful of Samoom", Ar = "حفنة السموم" }),
		Daraqa = B(0.54, { a = "shieldbash", push = 4, nxt = { light = "L3", heavy = "Qasim" }, En = "Daraqa Bash", Ar = "صدمة الدرقة" }),
		Karr = L(0.46, 12, { lunge = 6 }),
		Farr = L(0.3, 15, { ub = true, bleed = 9 }),
		Ghara = H(0.5, 23, { lunge = 13, bleed = 6 }),
	},
	list = { { "Sand", "حفنة رمل تعمي وتبطّئ وتسحب اللياقة" }, { "Qasim", "الضربة القاسمة: ما تنصد" }, { "Farr", "كرّ وفرّ: ديفلكت مع نزيف" } },
	exec = "cleave",
})
hero({
	id = "NightJasmine", faction = "Tide", En = "NIGHT JASMINE", person = "Zahra al-Layl", Ar = "ياسمين الليل", level = 3, female = true,
	roleAr = "قاتلة: خنجران مسمومان وخطوات ظل", hp = 112, power = 1.04, st = 140, speed = 1.13, weapon = "khanjars",
	open = { light = "L1", heavy = "H1", special = { stance = "Shade" } }, dodge = { light = "Thorn", heavy = "Moonless", special = { stance = "Shade" } }, sprint = "Whisper",
	deflect = "Venom",
	stances = { Shade = { speed = 1.25, time = 1.4, evade = true, noblock = true, drain = 12, En = "SHADE", Ar = "الظل", open = { light = "Thorn", heavy = "Scent", special = { stance = false } } } },
	moves = {
		L1 = L(0.42, 8, { range = 8, nxt = { light = "L2", heavy = "H2", special = { stance = "Shade" } } }),
		L2 = L(0.4, 8, { range = 8, nxt = { light = "L3", heavy = "H2", special = { stance = "Shade" } } }),
		L3 = L(0.4, 8, { range = 8, bleed = 6, a = "cross", nxt = { heavy = "H2" } }),
		H1 = H(0.74, 20, { range = 8.5, bleed = 5, soft = { light = "L2", gb = "Scent" }, nxt = { light = "L2", heavy = "H2" } }),
		H2 = H(0.78, 22, { range = 8.5, bleed = 7, a = "cross", nxt = { special = { stance = "Shade" } } }),
		Thorn = L(0.4, 10, { ud = true, a = "thrust", bleed = 6, lunge = 6, En = "Thorn", Ar = "الشوكة" }),
		Moonless = H(0.6, 17, { bleed = 9, lunge = 7 }),
		Scent = { k = "grab", t = 0.6, d = 14, r = 0.8, range = 7.5, arc = 35, lunge = 6, a = "cross", ub = true, bleed = 14, stun = 0.8, dir = 1, feint = true, En = "Jasmine Scent", Ar = "عبق الياسمين" },
		Venom = L(0.28, 10, { ub = true, bleed = 18, a = "cross" }),
		Whisper = H(0.46, 18, { lunge = 13, bleed = 10, a = "cross", dir = 1 }),
	},
	list = { { "Shade", "تختفي بالظل: سرعة وتفادي لوقت قصير" }, { "Scent", "مسكة مسمومة ما تنصد" }, { "Venom", "ديفلكت بأقوى نزيف في اللعبة" } },
	exec = "dual",
})
hero({
	id = "Anchorman", faction = "Tide", En = "OLD ANCHOR", person = "Tobias Grell", Ar = "المرساة العجوز", level = 1,
	roleAr = "وحش بحري: مرساة سفينة على سلسلة", hp = 131, st = 115, speed = 0.87, weapon = "anchor",
	open = { light = "L1", heavy = "H1", special = "Heave" }, dodge = { heavy = "Keel" }, sprint = "Shipwreck",
	moves = {
		L1 = L(0.54, 10, { nxt = { light = "L2", heavy = "H2", special = "Heave" } }),
		L2 = L(0.54, 10, { a = "butt", stun = 0.5, nxt = { heavy = "H2", special = "Heave" } }),
		H1 = H(0.94, 25, { ha = 0.35, soft = { special = "Belly" }, nxt = { light = "L2", heavy = "H2", special = "Belly" } }),
		H2 = H(1.0, 30, { ha = 0.3, a = "slam", nxt = { heavy = "Maelstrom", special = "Belly" } }),
		Maelstrom = H(1.1, 27, { ub = true, aoe = true, ha = 0.2, a = "spin", range = 13, push = 6, r = 0.95, En = "Maelstrom", Ar = "الدوّامة" }),
		Heave = { k = "shot", t = 1.0, d = 11, r = 0.9, range = 17, arc = 13, lunge = 0, a = "throw", ub = true, ha = 0.5, down = true, dir = 1, feint = true, nxt = { light = "L2" }, En = "Heave Anchor", Ar = "رمي المرساة" },
		Belly = B(0.58, { ha = 0.4, push = 7, a = "bash", nxt = { light = "L2", heavy = "H2" }, En = "Barrel Belly", Ar = "صدمة الكرش" }),
		Keel = H(0.78, 24, { ha = 0.4, a = "slam", dir = 1 }),
		Shipwreck = H(0.62, 21, { ha = 0.1, lunge = 11, down = true, a = "slam", dir = 1 }),
	},
	list = { { "Heave", "يرمي المرساة بالسلسلة ويطيّحك" }, { "Maelstrom", "دوّامة المرساة حوله" }, { "Belly", "صدمة كرش بدرع صلابة" } },
	exec = "hammer",
})

Heroes.List = list
Heroes.ById = {}
for i, h in list do
	h.index = i
	h.moveIds = {}
	for name, m in h.moves do
		h.moveIds[#h.moveIds + 1] = name
		m.id = name
		m.d = math.floor(m.d * (h.power or 1) * 10 + 0.5) / 10
	end
	table.sort(h.moveIds)
	for n, name in h.moveIds do h.moves[name].index = n end
	h.stanceIds = {}
	for name, s in h.stances or {} do
		h.stanceIds[#h.stanceIds + 1] = name
		s.id = name
	end
	table.sort(h.stanceIds)
	for n, name in h.stanceIds do h.stances[name].index = n end
	Heroes.ById[h.id] = h
end

function Heroes.ofFaction(id)
	local out = {}
	for _, h in list do
		if h.faction == id then out[#out + 1] = h end
	end
	return out
end

-- Returns a list of problems in the data: every chain, stance and list entry must exist.
function Heroes.validate()
	local bad = {}
	for _, h in list do
		local function check(ref, where)
			if type(ref) == "table" then
				if ref.stance and not (h.stances and h.stances[ref.stance]) then bad[#bad + 1] = h.id .. ": stance " .. tostring(ref.stance) .. " in " .. where end
			elseif not h.moves[ref] then
				bad[#bad + 1] = h.id .. ": move " .. tostring(ref) .. " in " .. where
			end
		end
		for k, v in h.open do check(v, "open." .. k) end
		for k, v in h.dodge or {} do check(v, "dodge." .. k) end
		for k, v in h.riposte or {} do check(v, "riposte." .. k) end
		if h.sprint then check(h.sprint, "sprint") end
		if h.deflect then check(h.deflect, "deflect") end
		for name, m in h.moves do
			for k, v in m.nxt or {} do check(v, name .. ".nxt." .. k) end
			for k, v in m.soft or {} do check(v, name .. ".soft." .. k) end
			if m.enter then check({ stance = m.enter }, name .. ".enter") end
		end
		for name, s in h.stances or {} do
			for k, v in s.open do check(v, name .. ".open." .. k) end
		end
		for _, e in h.list do
			if not h.moves[e[1]] and not (h.stances and h.stances[e[1]]) then bad[#bad + 1] = h.id .. ": list " .. e[1] end
		end
	end
	return bad
end

return Heroes
