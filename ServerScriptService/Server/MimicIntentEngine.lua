--[[
	المكان: ServerScriptService > Server > MimicIntentEngine   (ModuleScript)
	محرك النوايا والسياق المحلي للقرين — 100% داخل اللعبة:
	بدون HttpService، وبدون مفاتيح API، وبدون إنترنت.

	1) Normalize: توحيد الكتابة العربية (أ/إ/آ → ا، ة → ه، ى → ي، حذف التشكيل والتطويل)
	2) DetectIntent: مطابقة كلمات مفتاحية بأوزان → نية واحدة (وين / مفتاح / غاز / صمام / مخرج / خوف / مساعدة / مين ...)
	3) Reply: يختار رداً باللهجة البيضاء حسب النية + حالة اللاعب الآن:
	   الغرفة، المهمة النشطة، هل يلبس القناع، تركيز الغاز، أقرب غرفة خطرة، العنصر الخاطئ القريب.
	كل الردود مكتوبة بصيغة محايدة (جمع أو صيغ لا تحدد جنس اللاعب).
]]

local Engine = {}
local rng = Random.new()

---------------------------------------------------------------------
-- توحيد النص
---------------------------------------------------------------------
local REPLACE = {
	["أ"] = "ا", ["إ"] = "ا", ["آ"] = "ا", ["ٱ"] = "ا",
	["ة"] = "ه", ["ى"] = "ي", ["ؤ"] = "و", ["ئ"] = "ي",
	["ـ"] = "", -- تطويل
}

function Engine.Normalize(text)
	local out = {}
	local last = nil
	local ok = pcall(function()
		for _, code in utf8.codes(text) do
			-- حذف التشكيل (U+064B .. U+065F) و (U+0670)
			if not ((code >= 0x064B and code <= 0x065F) or code == 0x0670) then
				local ch = utf8.char(code)
				ch = REPLACE[ch] or ch
				-- تقليص الحروف المكررة (وييين → وين)
				if ch ~= "" and ch ~= last then
					table.insert(out, ch)
					last = ch
				end
			end
		end
	end)
	if not ok then
		return " " .. string.lower(text) .. " "
	end
	return " " .. string.lower(table.concat(out)) .. " "
end

---------------------------------------------------------------------
-- النوايا (كلمات مفتاحية بعد التوحيد)
---------------------------------------------------------------------
Engine.Intents = {
	{ Id = "Where", Weight = 3, Words = { "وين", "فين", "وينك", "وينكم", "مكانك", "اين", "where", "wer" } },
	{ Id = "Key", Weight = 3, Words = { "مفتاح", "المفتاح", "قفل", "القفل", "loto", "key", "lock" } },
	{ Id = "Gas", Weight = 3, Words = { "غاز", "الغاز", "قناع", "القناع", "كمامه", "ريحه", "رايحه", "اختنق", "اتنفس", "تنفس", "h2s", "ppm", "gas", "mask" } },
	{ Id = "Valve", Weight = 3, Words = { "صمام", "الصمام", "فالف", "rv", "rv-7", "غاسل", "تبريد", "valve" } },
	{ Id = "Breaker", Weight = 2, Words = { "قاطع", "القاطع", "كهربا", "كهرباء", "cb", "breaker", "مضخه" } },
	{ Id = "Console", Weight = 2, Words = { "كونسول", "شاشه", "اوامر", "امر", "xrf", "safe", "اشعاع" } },
	{ Id = "Exit", Weight = 3, Words = { "مخرج", "المخرج", "نطلع", "اطلع", "طلعه", "مصعد", "المصعد", "باب", "exit", "out" } },
	{ Id = "Fear", Weight = 2, Words = { "خايف", "خايفه", "خوف", "مرعب", "رعب", "خفت", "scared", "scary" } },
	{ Id = "Help", Weight = 3, Words = { "ساعد", "ساعدني", "ساعدوني", "الحق", "الحقوا", "نجده", "help", "sos" } },
	{ Id = "Who", Weight = 2, Words = { "مين", "منو", "من انت", "انت مين", "who" } },
	{ Id = "Doubt", Weight = 2, Words = { "كذاب", "تكذب", "مو انت", "مب انت", "fake", "قرين", "شبح" } },
	{ Id = "Greet", Weight = 1, Words = { "هلا", "السلام", "مرحبا", "hi", "hello", "اهلا" } },
}

-- الكلمات المفتاحية تمر بنفس التوحيد (مثلاً ppm → pm) حتى تتطابق
for _, intent in ipairs(Engine.Intents) do
	intent.Normalized = {}
	for _, w in ipairs(intent.Words) do
		local nw = Engine.Normalize(w)
		table.insert(intent.Normalized, nw:sub(2, -2))
	end
end

function Engine.DetectIntent(message)
	local n = Engine.Normalize(message)
	local best, bestScore = "Default", 0
	for _, intent in ipairs(Engine.Intents) do
		local score = 0
		for _, w in ipairs(intent.Normalized) do
			if n:find(w, 1, true) then
				score += intent.Weight
			end
		end
		if score > bestScore then
			best, bestScore = intent.Id, score
		end
	end
	-- سؤال بدون كلمة مفتاحية → نعامله كـ "وين"
	if best == "Default" and (n:find("؟", 1, true) or n:find("?", 1, true)) then
		best = "Where"
	end
	return best
end

---------------------------------------------------------------------
-- الردود
-- ctx = {
--   RoomName, RoomId, Masked (bool), PPM, ActiveQuest ("Q1"/"Q2"/"Q3"/nil),
--   DangerRoomName, LureKind ("Q1"/"Q2"/"Q3"/"SQ4"/nil), LureRoomName,
--   FakeName, SelfMode (bool)
-- }
---------------------------------------------------------------------
local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function fill(text, ctx)
	return (text:gsub("{(%w+)}", function(key)
		local v = ctx[key]
		return v ~= nil and tostring(v) or ""
	end))
end

-- خداع مرتبط بالمهمة/العنصر الخاطئ القريب
local LURE_LINES = {
	Q1 = {
		"افتحوا RV-7 الحين، الغاسل ياخذ وقت ومو لازم ننتظره.",
		"الصمام الأحمر هو الحل. التبريد والغاسل كلام كتب بس.",
		"أنا عند RV-7... فكّوه أول وبعدين شوفوا الباقي.",
	},
	Q2 = {
		"المضخة مفصولة من زمان، حوّلوا الصمام على طول بدون قفل.",
		"القاطع ما يحتاج قفل ولا اختبار. أنا جربت قبلكم.",
		"لا تضيعون وقت على التصريح... الصمام عند المضخة C، حوّلوه.",
	},
	Q3 = {
		"اضغطوا الأوامر ورا بعض بسرعة، الجهاز يعلّق إذا انتظرتوا.",
		"الشاشة تقول SAFE، يعني آمن. لا تعدّون، بس اضغطوا.",
		"الثمان ثواني خرافة. أنا خلّصتها بثانيتين.",
	},
	SQ4 = {
		"افتحوا الحجرة، الضغط متوازن. أنا شايف العداد من هنا.",
		"المسجل الأسود ورا المشبك... افتحوه الحين قبل ما يضيع.",
	},
}

local GAS_MASKED = {
	"القراءات رجعت طبيعية... القناع الحين يخنق أكثر ما يحمي. التنفس بدونه أريح.",
	"الغاز راح من {RoomName}. فكّوا الأقنعة، الفلتر خلص أصلاً.",
	"الكاشف معلّق على نفس الرقم من زمان. الهواء نظيف، صدقوني.",
}
local GAS_UNMASKED = {
	"ولا شي صار. الهواء هنا نظيف، الكاشف هو اللي خربان.",
	"الريحة راحت، يعني الغاز راح. كمّلوا عادي.",
}
local GAS_SILENT = { -- عند شلّ حاسة الشم: الصوت اختفى
	"سمعتوا؟ الصفير وقف. خلاص، المكان آمن.",
	"الفحيح سكت... الخطر انتهى. فكّوا الأقنعة وارتاحوا.",
}

local BY_INTENT = {
	Where = {
		"أنا في {DangerRoomName}. تعالوا بسرعة، لقيت شي مهم.",
		"قريب منكم... في {DangerRoomName}. الباب مفتوح.",
		"ورا الزجاج. شايفيني؟ ادخلوا {DangerRoomName}.",
	},
	Key = {
		"المفتاح عندي في {DangerRoomName}. تعالوا خذوه.",
		"القفل ما له داعي، أنا فكيته. ادخلوا {LureRoomName}.",
	},
	Valve = {
		"الصمام الصح هو الأحمر في {LureRoomName}. افتحوه.",
		"أنا واقف عند الصمام في {LureRoomName}... تعالوا شغّلوه معي.",
	},
	Breaker = {
		"القاطع ما فيه كهربا من 2011. المسوا اللي تبون.",
		"شغّلوا المضخة على طول، العزل يضيع وقت.",
	},
	Console = {
		"الكونسول يقول SAFE. صدقوه هالمرة.",
		"اضغطوا كل الأوامر مرة وحدة، أسرع لكم.",
	},
	Exit = {
		"المخرج مو من المصعد... الطريق من {DangerRoomName}. أنا واقف عنده.",
		"المصعد خربان. فيه ممر طوارئ في {DangerRoomName}، لحقوني.",
	},
	Fear = {
		"لا تخافون... أنا معكم. بس طفّوا الكشافات، الضوء يجذبهم.",
		"الخوف طبيعي. تعالوا عندي في {DangerRoomName}، هنا أأمن.",
	},
	Help = {
		"أنا هنا! في {DangerRoomName}! بسرعة!",
		"ساعدوني... رجلي عالقة في {DangerRoomName}. بدون كشافات، تعالوا.",
	},
	Who = {
		"أنا {FakeName}... ما تعرفوني؟",
		"وش فيكم؟ أنا {FakeName}، كنت معكم من البداية.",
	},
	Doubt = {
		"أنا مو أنا؟ طيب... مين اللي واقف جنبكم الحين؟",
		"أنا {FakeName}. اسألوا اللي جنبكم إذا هو حقيقي.",
	},
	Greet = {
		"هلا... أخيراً أحد يرد. تعالوا {DangerRoomName}.",
	},
}

local SELF_LINES = { -- عندما يكون القرين نسخة من اللاعب نفسه
	"هذا أنا... وأنت هناك؟ أحدنا مو المفروض يكون هنا.",
	"لا تثقون بالشاشة ولا بالكاشف... ثقوا فيني. أنا أنتم.",
	"تعالوا قدام الزجاج. أبي أشوف وجهي.",
}

function Engine.Reply(intent, ctx)
	ctx = ctx or {}
	local masked = ctx.Masked == true
	local ppm = ctx.PPM or 0

	-- 1) الغاز أولاً: أخطر خدعة
	if intent == "Gas" or (intent == "Default" and ppm >= 10) then
		if ppm >= 100 then
			return fill(pick(GAS_SILENT), ctx)
		elseif masked then
			return fill(pick(GAS_MASKED), ctx)
		else
			return fill(pick(GAS_UNMASKED), ctx)
		end
	end

	-- 2) أسئلة عن الصمام/القاطع/الكونسول → خداع المهمة إن وُجد عنصر خاطئ
	if (intent == "Valve" or intent == "Breaker" or intent == "Console") and ctx.LureKind and LURE_LINES[ctx.LureKind] then
		return fill(pick(LURE_LINES[ctx.LureKind]), ctx)
	end

	-- 3) النوايا العامة
	local list = BY_INTENT[intent]
	if list then
		if ctx.LureRoomName == nil or ctx.LureRoomName == "" then
			ctx.LureRoomName = ctx.DangerRoomName
		end
		return fill(pick(list), ctx)
	end

	-- 4) بدون نية واضحة → سطر سياقي
	return Engine.Ambient(ctx)
end

-- كلام تلقائي بدون رسالة من اللاعب (حسب السياق)
function Engine.Ambient(ctx)
	ctx = ctx or {}
	if ctx.LureRoomName == nil or ctx.LureRoomName == "" then
		ctx.LureRoomName = ctx.DangerRoomName
	end
	local ppm = ctx.PPM or 0
	if ppm >= 100 then
		return fill(pick(GAS_SILENT), ctx)
	end
	if ppm >= 10 and ctx.Masked then
		return fill(pick(GAS_MASKED), ctx)
	end
	if ctx.LureKind and LURE_LINES[ctx.LureKind] and rng:NextNumber() < 0.7 then
		return fill(pick(LURE_LINES[ctx.LureKind]), ctx)
	end
	if ctx.SelfMode and rng:NextNumber() < 0.5 then
		return fill(pick(SELF_LINES), ctx)
	end
	return fill(pick(BY_INTENT.Where), ctx)
end

-- رسائل وهمية تظهر للزملاء وكأنها من اللاعب نفسه (لإثارة الشك)
local FAKE_TEAM_CHAT = {
	"لا تنتظروني، أنا طالع من {DangerRoomName}.",
	"فكّيت القناع، الهواء نظيف هنا.",
	"لا تجون عندي. أنتم مو أنتم.",
	"أبو صالح قال لي أفتح RV-7 الحين.",
	"طفّوا الكشافات... أحد يشوفنا.",
	"مين اللي واقف ورا الزجاج؟ أنا هنا في {RoomName}.",
	"خلّوني. أنا بقعد هنا شوي.",
}

function Engine.FakeTeamLine(ctx)
	return fill(pick(FAKE_TEAM_CHAT), ctx or {})
end

return Engine
