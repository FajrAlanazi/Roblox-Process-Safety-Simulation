--[[
	المكان: ReplicatedStorage > Shared > Config   (ModuleScript)
	كل أرقام وإعدادات اللعبة في مكان واحد. عدّل هنا بدل ما تعدّل داخل السكربتات.
]]

local Config = {}

---------------------------------------------------------------------
-- عام
---------------------------------------------------------------------
Config.GameName = "The Last Shift: Northern Sector"
Config.GameNameAr = "المناوبة الأخيرة: القطاع الشمالي"
Config.CompanyName = "شركة الشمال للفوسفات والتعدين"
Config.MaxPlayers = 4
Config.ShiftDuration = 90 * 60 -- 90 دقيقة
Config.DescentDuration = 14 -- مدة مشهد نزول المصعد بالثواني
Config.FacilityDepthMeters = 350
Config.DisasterDate = "2011/03/15"
Config.FirstPerson = true -- منظور الشخص الأول (أنسب للرعب)

-- ارتفاعات البناء (Studs)
Config.SurfaceY = 1200 -- مبنى السطح (غرفة الإيجاز + المصعد)
Config.FacilityY = 0 -- أرضية المنشأة تحت الأرض

---------------------------------------------------------------------
-- الهلوسة
---------------------------------------------------------------------
Config.Hallucination = {
	Max = 100,
	WhisperThreshold = 25, -- همسات وخطوات وهمية
	DistortChatThreshold = 45, -- تشويش رسائل الزملاء
	SpectralTeammatesThreshold = 60, -- الزملاء يظهرون كأطياف
	HeavyThreshold = 80, -- تشوه شديد للرؤية
	SecretThreshold = 100, -- شرط النهاية السرية

	IsolationRadius = 28, -- إذا ما في زميل ضمن هذا النصف قطر = وحيد
	IsolationRate = 0.25, -- زيادة/ثانية لما تكون وحيد والكشاف مطفي
	IsolationLitFactor = 0.3, -- مضاعف الزيادة لو الكشاف شغال
	SoloFactor = 0.6, -- اللعب الفردي أخف
	TeamRecoveryRate = 0.35, -- نقص/ثانية لما تكون قريب من زميل
	GasRatePerPPM = 0.004, -- زيادة/ثانية لكل ppm بدون قناع
	DeathPenalty = 15,

	EventMinInterval = 25,
	EventMaxInterval = 55,
	SharedRadius = 40, -- مسافة الهلوسة الجماعية
	SharedCooldown = 75,
}

---------------------------------------------------------------------
-- الغاز H2S والقناع
---------------------------------------------------------------------
Config.Gas = {
	WarningPPM = 10,
	DangerPPM = 50,
	OlfactoryParalysisPPM = 100, -- خدعة "شلّ حاسة الشم": يختفي الصوت هنا
	LethalPPM = 500,
	OxygenDrainPer100PPM = 4, -- استنزاف الأكسجين/ثانية لكل 100 ppm
	OxygenRecoverRate = 6,
	DamagePerSecond = 8, -- ضرر عند نفاد الأكسجين
}

Config.Mask = {
	FilterDrainPerSecond = 0.6,
	ToggleCooldown = 1.2,
	RespawnMinFilter = 60,
}

---------------------------------------------------------------------
-- شريط الأدوات (Hotbar)
---------------------------------------------------------------------
Config.Slots = {
	{ Id = "Flashlight", Name = "كشاف", Key = Enum.KeyCode.One, Hint = "[F] تشغيل / إطفاء الكشاف" },
	{ Id = "GasDetector", Name = "كاشف غاز H₂S", Key = Enum.KeyCode.Two, Hint = "القراءة تتحدّث تلقائياً — الشاشة هي المرجع لا الأنف" },
	{ Id = "LOTO", Name = "قفل أمان LOTO", Key = Enum.KeyCode.Three, Hint = "[E] على القاطع لتركيب القفل" },
	{ Id = "Files", Name = "الملفات", Key = Enum.KeyCode.Four, Hint = "أرشيف الفريق والأدلة" },
	{ Id = "TDR", Name = "جهاز TDR", Key = Enum.KeyCode.Five, Hint = "يقيس مسافة العطل عند الاقتراب من كابل" },
}

Config.Keys = {
	Flashlight = Enum.KeyCode.F,
	Mask = Enum.KeyCode.G,
	CloseUI = Enum.KeyCode.Q,
	ToggleLobbyPanel = Enum.KeyCode.Tab,
}

---------------------------------------------------------------------
-- كاميرات المراقبة والشذوذ
---------------------------------------------------------------------
Config.CCTV = {
	SpawnMin = 70,
	SpawnMax = 120,
	FirstSpawnDelay = 60,
	Lifetime = 80, -- لو ما انبلغ عنه خلال هذه المدة = عقوبة
	MaxActive = 3,
	ReportCooldown = 3,
	CorrectReward = 8, -- نقص هلوسة لكل الفريق
	WrongPenalty = 6, -- زيادة هلوسة للمبلّغ
	MissedPenalty = 10, -- زيادة هلوسة لكل الفريق
	SendDuration = 1.6, -- مدة "إرسال التقرير"
	Types = {
		{ Id = "ForeignObject", Label = "جسم غريب" },
		{ Id = "AbnormalMovement", Label = "حركة غير طبيعية" },
		{ Id = "LurkingShadow", Label = "ظل متسلل (Intruder)" },
		{ Id = "GasLeak", Label = "تسرب غاز" },
	},
}

---------------------------------------------------------------------
-- تخطيط المنشأة (يتولد برمجياً بالكامل)
-- Side: N = شمال الممر ، S = جنوب الممر
---------------------------------------------------------------------
Config.Corridor = { Width = 18, Height = 14, LightSpacing = 16 }
Config.Door = { Width = 8, Height = 10 }

Config.Rooms = {
	-- الجهة الشمالية
	{ Id = "SecurityRoom", Name = "غرفة الأمن والمراقبة", Code = "SEC-01", Side = "N", Width = 36, Depth = 30, Height = 14, Camera = true, DeadLights = 0 },
	{ Id = "ControlRoom", Name = "غرفة التحكم المركزية", Code = "CTL-00", Side = "N", Width = 44, Depth = 34, Height = 14, Camera = true, DeadLights = 1 },
	{ Id = "ElectricalRoom", Name = "غرفة الكهرباء MCC", Code = "ELC-03", Side = "N", Width = 40, Depth = 30, Height = 14, Camera = true, DeadLights = 0 },
	{ Id = "BallMill", Name = "قاعة الطحن 1300-ML-02", Code = "MIL-02", Side = "N", Width = 72, Depth = 60, Height = 26, Camera = true, DeadLights = 2 },
	{ Id = "XRFLab", Name = "مختبر الأشعة XRF", Code = "LAB-05", Side = "N", Width = 40, Depth = 34, Height = 14, Camera = true, DeadLights = 0 },
	{ Id = "DensityRoom", Name = "غرفة قياس كثافة الخام", Code = "DEN-06", Side = "N", Width = 32, Depth = 28, Height = 14, Camera = true, DeadLights = 1 },
	{ Id = "BreakRoom", Name = "استراحة العمال", Code = "RST-07", Side = "N", Width = 34, Depth = 28, Height = 14, Camera = true, DeadLights = 1 },

	-- الجهة الجنوبية
	{ Id = "Cafeteria", Name = "صالة الطعام", Code = "CAF-08", Side = "S", Width = 56, Depth = 40, Height = 14, Camera = true, DeadLights = 1 },
	{ Id = "SupervisorOffice", Name = "مكتب المشرف", Code = "SUP-09", Side = "S", Width = 28, Depth = 24, Height = 12, Camera = false, DeadLights = 0 },
	{ Id = "AcidReactor", Name = "مفاعل حمض الكبريتيك", Code = "R-401", Side = "S", Width = 64, Depth = 56, Height = 28, Camera = true, DeadLights = 1 },
	{ Id = "SlurryPumps", Name = "محطة مضخات الطين", Code = "PMP-11", Side = "S", Width = 52, Depth = 40, Height = 18, Camera = true, DeadLights = 1 },
	{ Id = "MixingRoom", Name = "غرفة الخلط اليدوي", Code = "MIX-12", Side = "S", Width = 34, Depth = 28, Height = 14, Camera = true, DeadLights = 1 },
	{ Id = "Decompression", Name = "غرفة معادلة الضغط", Code = "DCP-13", Side = "S", Width = 34, Depth = 30, Height = 14, Camera = true, DeadLights = 0 },
	{ Id = "CollapsedTunnel", Name = "النفق المنهار — قطاع 7", Code = "TUN-07", Side = "S", Width = 24, Depth = 80, Height = 12, Camera = true, DeadLights = 2 },
}

---------------------------------------------------------------------
-- الأدلة
---------------------------------------------------------------------
Config.EvidenceTotal = 5

---------------------------------------------------------------------
-- المهام الأساسية
---------------------------------------------------------------------
Config.Quests = {
	-- المهمة 1: صمام التنفيس (بوبال)
	ReliefValve = {
		StartPPM = 60, -- تركيز H2S عند بداية المهمة داخل قاعة المفاعل
		RampPerSecond = 1.6, -- ارتفاع التركيز كل ثانية
		MaxPPM = 340,
		WrongOrderBurstPPM = 520, -- عقوبة فتح RV-7 قبل تشغيل غاسل الغاز
		WrongOrderBurstTime = 12,
		CoolingHold = 2.5,
		ScrubberHold = 4,
		ValveHold = 6,
	},
	-- المهمة 2: LOTO (بايبر ألفا)
	LOTO = {
		ShockDamage = 35,
		TwoPersonRule = true, -- مع لاعبين أو أكثر: من يحوّل الصمام ≠ صاحب القفل
	},
	-- المهمة 3: عطل 54 (Therac-25)
	XRF = {
		RequiredWait = 8, -- ثوانٍ كاملة بين كل أمر
		RadiationHallucination = 12,
		RadiationDamage = 15,
		Commands = {
			{ Id = "SHUTTER", Text = "SHUTTER CLOSE", Ar = "إغلاق الحاجب" },
			{ Id = "STANDBY", Text = "MODE SET STANDBY", Ar = "وضع الاستعداد" },
			{ Id = "CURRENT", Text = "BEAM CURRENT 0", Ar = "تصفير تيار الحزمة" },
			{ Id = "INTERLOCK", Text = "INTERLOCK RESET", Ar = "إعادة ضبط القفل البيني" },
			{ Id = "RETRACT", Text = "SOURCE RETRACT", Ar = "سحب المصدر" },
			{ Id = "VERIFY", Text = "VERIFY ZERO DOSE", Ar = "التحقق من انعدام الجرعة" },
		},
	},
}

Config.SideQuests = {
	BayfordStart = { 9, 4, 8, 3 }, -- ضغط الحجرات الأربع (المجموع 24 → الهدف 6 لكل حجرة)
	BayfordTarget = 6,
	BayfordMax = 9,
	CafeteriaStandTime = 10, -- ثوانٍ أمام زجاج صالة الطعام
	SagoHelmets = 7,
}

---------------------------------------------------------------------
-- القرين / المنتحل
---------------------------------------------------------------------
Config.Mimic = {
	Threshold = 60, -- يظهر عند هلوسة 60% فأكثر
	CooldownMin = 45,
	CooldownMax = 90,
	Lifetime = 45,
	SpeakIntervalMin = 9, -- كلام تلقائي حسب السياق
	SpeakIntervalMax = 15,
	ReplyDelayMin = 1.5, -- "يكتب..." قبل الرد على رسالة اللاعب
	ReplyDelayMax = 3,
	SelfChanceCoop = 0.4, -- في الجماعي: احتمال أن يكون القرين نسخة من اللاعب نفسه (الفردي = دائماً)
	MirrorDelay = 1.5, -- تأخير تقليد حركات اللاعب (ثوانٍ)
	MirrorRadius = 6, -- أقصى إزاحة أثناء التقليد حول نقطة ظهوره
	DissolveDistance = 5, -- الاقتراب لهذه المسافة = يميل رأسه ويتلاشى لدخان أسود
	FlashlightRange = 45,
	FlashlightAngle = 22, -- درجة
	BanishReward = 5, -- نقص هلوسة عند طرده بالكشاف
	LureSearchRadius = 90, -- البحث عن صمام/لوحة خاطئة قرب اللاعب
	FakeChatThreshold = 45, -- الزميل يرى رسائل وهمية "منك" إذا هلوسته ≥ هذا الرقم
	FakeChatPerSpawn = 1,
	VoiceEchoDelay = 1.6, -- تأخير إعادة صوت الزميل من المايك (ثوانٍ)
}

---------------------------------------------------------------------
-- النهايات
---------------------------------------------------------------------
Config.Endings = {
	TrueEvidence = 5,
	TrueMaxViolations = 1, -- "التزام بالسلامة": مخالفة واحدة كحد أقصى للفريق
	BadMaxEvidence = 1,
	BadViolations = 5, -- تجاوز السلامة: 5 مخالفات فأكثر = نهاية سيئة
	ElevatorGatherRadius = 30,
	SecretHallucination = 100,
}

return Config
