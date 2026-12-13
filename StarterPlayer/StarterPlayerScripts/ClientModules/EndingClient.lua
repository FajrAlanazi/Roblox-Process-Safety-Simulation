--[[
	المكان: StarterPlayer > StarterPlayerScripts > ClientModules > EndingClient   (ModuleScript)
	مشاهد النهايات الأربع + شاشة التوثيق التاريخي + بطاقة الختام (إحصائيات + مناوبة جديدة).
	كلها Frames ونصوص — بدون صور.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Theme = require(Shared:WaitForChild("Theme"))
local SoundLib = require(Shared:WaitForChild("SoundLib"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local History = require(Shared:WaitForChild("History"))
local Documents = require(Shared:WaitForChild("Documents"))
local Device = require(script.Parent:WaitForChild("Device"))

local make, label = Theme.make, Theme.label
local C = Theme.Colors

local Ending = {}
local player = Players.LocalPlayer
local gui, stage
local hooks, deps = {}, {}
local playing = false
local lastPayload = nil

local TITLES = {
	Bad = { "النهاية السيئة", "أرواح المنجم" },
	Gray = { "النهاية الرمادية", "مكافأة الصمت" },
	True = { "النهاية الحقيقية", "المناوبة انتهت" },
	Secret = { "النهاية السرية", "المرشد الجديد" },
}

local MINE_SOULS = { "ماجد", "سالم", "أبو صالح", "عمال النفق السبعة", "مناوبة 2011/03/15" }

---------------------------------------------------------------------
-- أدوات
---------------------------------------------------------------------
local function clear()
	for _, ch in ipairs(stage:GetChildren()) do
		ch:Destroy()
	end
end

local function black(color)
	return make("Frame", { Name = "Black", BackgroundColor3 = color or C.Black, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Parent = stage })
end

-- يعرض سطوراً واحداً تلو الآخر بأسلوب الآلة الكاتبة
local function showLines(parent, lines, opts)
	opts = opts or {}
	local holder = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = opts.Position or UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(900, 220), Parent = parent })
	Device.Attach(holder)
	local speakerLbl = label({ Size = UDim2.new(1, 0, 0, 26), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 18, TextColor3 = C.Amber, Font = Theme.Fonts.UIBold, Parent = holder })
	local l = label({
		Position = UDim2.fromOffset(0, 34),
		Size = UDim2.new(1, 0, 1, -34),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		TextSize = opts.TextSize or 26,
		Font = opts.Font or Theme.Fonts.UI,
		TextColor3 = opts.Color or C.Phosphor,
		Parent = holder,
	})
	for _, line in ipairs(lines) do
		local text, speaker = line, nil
		if type(line) == "table" then
			speaker, text = line[1], line[2]
		end
		speakerLbl.Text = speaker and ("◈ " .. speaker) or ""
		l.Text = text
		l.TextTransparency = 0
		l.MaxVisibleGraphemes = 0
		local n = utf8.len(text) or #text
		for k = 1, n do
			l.MaxVisibleGraphemes = k
			if k % 5 == 0 then
				SoundLib.play("Click", { Volume = 0.05, PlaybackSpeed = 2.2 })
			end
			task.wait(0.03)
		end
		l.MaxVisibleGraphemes = -1
		task.wait(opts.Hold or (2 + n * 0.03))
		TweenService:Create(l, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
		task.wait(0.45)
	end
	holder:Destroy()
end

local function titleCard(kind)
	local t = TITLES[kind] or { "", "" }
	local f = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(900, 160), Parent = stage })
	Device.Attach(f)
	local a = label({ Text = t[1], Size = UDim2.new(1, 0, 0, 60), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 54, Font = Theme.Fonts.UIBold, TextColor3 = kind == "Bad" and C.Danger or (kind == "True" and C.Phosphor or C.Amber), TextTransparency = 1, Parent = f })
	local b = label({ Text = t[2], Position = UDim2.fromOffset(0, 70), Size = UDim2.new(1, 0, 0, 36), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 30, Font = Theme.Fonts.Mono, TextColor3 = C.White, TextTransparency = 1, Parent = f })
	TweenService:Create(a, TweenInfo.new(1.5), { TextTransparency = 0 }):Play()
	task.wait(0.8)
	TweenService:Create(b, TweenInfo.new(1.5), { TextTransparency = 0 }):Play()
	task.wait(3.5)
	TweenService:Create(a, TweenInfo.new(1), { TextTransparency = 1 }):Play()
	TweenService:Create(b, TweenInfo.new(1), { TextTransparency = 1 }):Play()
	task.wait(1.1)
	f:Destroy()
end

local function elevatorBars(parent, speed)
	local cage = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ClipsDescendants = true, Parent = parent })
	local bars = {}
	for k = 1, 12 do
		bars[k] = make("Frame", { BackgroundColor3 = Color3.fromRGB(40, 44, 40), BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 10), Position = UDim2.fromScale(0, k / 12), Parent = cage })
	end
	local state = { Speed = speed or 0.6 }
	local t = 0
	local conn
	conn = RunService.RenderStepped:Connect(function(dt)
		if not cage.Parent then
			conn:Disconnect()
			return
		end
		t += dt * state.Speed
		for k, b in ipairs(bars) do
			b.Position = UDim2.fromScale(0, ((k / 12) + t) % 1)
		end
	end)
	return state, cage
end

---------------------------------------------------------------------
-- شاشة التوثيق التاريخي (صفحات)
---------------------------------------------------------------------
function Ending.ShowHistory(onDone)
	local overlay = make("Frame", { Name = "History", BackgroundColor3 = C.Black, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ZIndex = 50, Parent = stage })
	local page = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.47), Size = UDim2.fromOffset(980, 600), BackgroundTransparency = 1, ZIndex = 51, Parent = overlay })
	Device.Attach(page)
	local pages = {}
	table.insert(pages, { Intro = true })
	for _, e in ipairs(History.Entries) do
		table.insert(pages, e)
	end
	table.insert(pages, { Closing = true })
	local index = 1

	local counter = label({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -76), Size = UDim2.fromOffset(300, 20), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 14, TextColor3 = C.PhosphorDim, ZIndex = 52, Parent = overlay })
	local nav = make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.fromOffset(520, 50), BackgroundTransparency = 1, ZIndex = 52, Parent = overlay })
	Device.Attach(nav)
	local prevB = Theme.button({ Size = UDim2.fromOffset(150, 46), Position = UDim2.fromOffset(0, 0), Text = "◄ السابق", TextSize = 18, Font = Theme.Fonts.UIBold, Modal = true, ZIndex = 53, Parent = nav }, { Theme.corner(4), Theme.stroke(C.PhosphorDim, 1.5, 0) })
	local nextB = Theme.button({ Size = UDim2.fromOffset(150, 46), Position = UDim2.new(1, -150, 0, 0), Text = "التالي ►", TextSize = 18, Font = Theme.Fonts.UIBold, ZIndex = 53, Parent = nav }, { Theme.corner(4), Theme.stroke(C.Phosphor, 1.5, 0) })
	local closeB = Theme.button({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(170, 46), Text = "إغلاق", TextSize = 18, Font = Theme.Fonts.UIBold, TextColor3 = C.Amber, ZIndex = 53, Parent = nav }, { Theme.corner(4), Theme.stroke(C.Amber, 1.5, 0) })

	local function render()
		for _, ch in ipairs(page:GetChildren()) do
			if not ch:IsA("UIScale") then
				ch:Destroy()
			end
		end
		local p = pages[index]
		counter.Text = index .. " / " .. #pages
		local function line(text, y, size, color, font, h)
			return label({ Text = text, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, h or (size + 10)), TextSize = size, TextColor3 = color, Font = font or Theme.Fonts.UI, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 52, Parent = page })
		end
		if p.Intro then
			line("التوثيق التاريخي", 80, 44, C.Amber, Theme.Fonts.UIBold)
			for k, t in ipairs(History.Intro) do
				line(t, 180 + k * 60, 26, C.Phosphor)
			end
		elseif p.Closing then
			for k, t in ipairs(History.Closing) do
				line(t, 140 + k * 70, k == #History.Closing and 24 or 30, k == #History.Closing and C.PhosphorDim or C.White, k == #History.Closing and Theme.Fonts.UI or Theme.Fonts.UIBold)
			end
		else
			line(p.Game, 0, 18, C.PhosphorDim)
			line(p.Disaster, 34, 40, C.Amber, Theme.Fonts.UIBold)
			line(p.Place .. "  —  " .. p.Date, 88, 20, C.White, Theme.Fonts.Mono)
			Theme.rule(page, 126, C.PhosphorDim, 0.4).ZIndex = 52
			line(p.What, 140, 21, C.Phosphor, Theme.Fonts.UI, 200)
			local y = 340
			if p.Note then
				line("ℹ " .. p.Note, y, 17, C.PhosphorDim, Theme.Fonts.UI, 70)
				y += 74
			end
			local lesson = line("الدرس: " .. p.Lesson, y, 22, C.White, Theme.Fonts.UIBold, 90)
			lesson.TextColor3 = Color3.fromRGB(255, 235, 190)
		end
		prevB.Visible = index > 1
		nextB.Text = index < #pages and "التالي ►" or "إنهاء ✔"
	end
	prevB.Activated:Connect(function()
		if index > 1 then
			index -= 1
			SoundLib.play("Swoosh", { Volume = 0.3 })
			render()
		end
	end)
	local function finish()
		overlay:Destroy()
		if onDone then
			onDone()
		end
	end
	nextB.Activated:Connect(function()
		SoundLib.play("Swoosh", { Volume = 0.3 })
		if index < #pages then
			index += 1
			render()
		else
			finish()
		end
	end)
	closeB.Activated:Connect(finish)
	render()
end

---------------------------------------------------------------------
-- بطاقة الختام
---------------------------------------------------------------------
local function endCard(payload)
	local kind = payload.Type
	local st = payload.Stats or {}
	local bg = black(Color3.fromRGB(4, 6, 5))
	local panel = Theme.panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(640, 560), Parent = bg })
	Device.Attach(panel)
	Theme.padding(18, 24, 18, 24).Parent = panel
	local t = TITLES[kind] or { "", "" }
	label({ Text = t[1] .. " — " .. t[2], Size = UDim2.new(1, 0, 0, 34), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 28, Font = Theme.Fonts.UIBold, TextColor3 = kind == "Bad" and C.Danger or C.Amber, Parent = panel })
	Theme.rule(panel, 44)
	local rows = {
		{ "الأدلة", string.format("%d / %d", st.Evidence or 0, st.EvidenceTotal or Config.EvidenceTotal) },
		{ "المهام الأساسية", string.format("%d / 3", st.MainDone or 0) },
		{ "مخالفات السلامة (الفريق)", tostring(st.Violations or 0) },
		{ "شذوذ موثّق / مُهمَل", string.format("%d / %d", st.AnomaliesReported or 0, st.AnomaliesMissed or 0) },
		{ "مدة المناوبة", string.format("%d دقيقة", st.Minutes or 0) },
	}
	for k, r in ipairs(rows) do
		label({ Text = r[1], Position = UDim2.fromOffset(0, 54 + (k - 1) * 30), Size = UDim2.new(0.6, 0, 0, 26), TextSize = 18, Font = Theme.Fonts.UI, Parent = panel })
		label({ Text = r[2], Position = UDim2.new(0, 0, 0, 54 + (k - 1) * 30), Size = UDim2.new(0.38, 0, 0, 26), TextXAlignment = Enum.TextXAlignment.Left, TextSize = 18, Font = Theme.Fonts.Mono, TextColor3 = C.White, Parent = panel })
	end
	Theme.rule(panel, 210)
	local y = 220
	for _, p in ipairs(st.Players or {}) do
		label({ Text = string.format("%s — مخالفات: %d · انقطاع: %d · أعلى هلوسة: %d%%", p.Name, p.Violations, p.Deaths, p.PeakHallucination), Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 22), TextSize = 15, TextColor3 = C.PhosphorDim, Font = Theme.Fonts.UI, Parent = panel })
		y += 26
	end
	if kind ~= "True" then
		local hint = kind == "Bad" and "ابحثوا عن الأدلة الخمسة والتزموا بإجراءات السلامة... المنجم يستحق أن يُسمع." or "خمسة أدلة كاملة مع التزام بالسلامة تكشف الحقيقة كاملة."
		label({ Text = hint, Position = UDim2.fromOffset(0, 360), Size = UDim2.new(1, 0, 0, 44), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, TextSize = 15, TextColor3 = C.Amber, Font = Theme.Fonts.UI, Parent = panel })
	end
	local hist = Theme.button({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -62), Size = UDim2.fromOffset(340, 46), Text = "📜 التوثيق التاريخي", TextSize = 19, Font = Theme.Fonts.UIBold, Modal = true, Parent = panel }, { Theme.corner(4), Theme.stroke(C.Phosphor, 1.5, 0) })
	hist.Activated:Connect(function()
		Ending.ShowHistory()
	end)
	local isHost = ReplicatedStorage:GetAttribute("HostUserId") == player.UserId
	local again = Theme.button({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6), Size = UDim2.fromOffset(340, 46), Text = isHost and "♛ مناوبة جديدة" or "بانتظار قائد الفريق لبدء مناوبة جديدة", TextSize = isHost and 19 or 14, Font = Theme.Fonts.UIBold, TextColor3 = C.Amber, AutoButtonColor = false, Parent = panel }, { Theme.corner(4), Theme.stroke(C.Amber, 1.5, isHost and 0 or 0.6) })
	again.Activated:Connect(function()
		if isHost then
			again.Text = "...جارٍ التجهيز"
			Remotes.Event("RequestNewShift"):FireServer()
		end
	end)
end

---------------------------------------------------------------------
-- المشاهد
---------------------------------------------------------------------
local Scenes = {}

Scenes.Bad = function(payload)
	local bg = black()
	local state = elevatorBars(bg, 0.7)
	local rumble = SoundLib.play("Rumble", { Looped = true, Volume = 0.8, PlaybackSpeed = 0.3, Effects = { Distortion = 0.4 } })
	showLines(bg, { "المصعد يصعد...", "مئة وخمسون متراً..." }, { Hold = 1.4 })
	-- التوقف
	state.Speed = 0
	rumble:Stop()
	rumble:Destroy()
	SoundLib.play("Click", { Volume = 1, PlaybackSpeed = 0.2, Effects = { Reverb = 10, Distortion = 0.6 } })
	if deps.CRT then
		deps.CRT.Glitch(1.2, 2)
	end
	task.wait(1)
	SoundLib.play("Groan", { Volume = 0.8, PlaybackSpeed = 0.3, Effects = { Reverb = 12 } })
	showLines(bg, {
		"انقطع الكابل. الأنوار انطفأت واحداً بعد الآخر.",
		{ "أبو صالح", "...نفس الليلة. نفس المصعد. ما تغيّر شيء." },
		"لم يصل أحد إلى السطح.",
	}, { Color = C.Danger })
	-- قائمة أرواح المنجم
	local names = {}
	for _, n in ipairs(MINE_SOULS) do
		table.insert(names, n)
	end
	for _, p in ipairs((payload.Stats or {}).Players or {}) do
		table.insert(names, p.Name)
	end
	local list = make("Frame", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(700, 460), Parent = bg })
	Device.Attach(list)
	Theme.list(Enum.FillDirection.Vertical, 8).Parent = list
	label({ Text = "أرواح المنجم", Size = UDim2.new(1, 0, 0, 40), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 32, TextColor3 = C.Amber, Font = Theme.Fonts.UIBold, Parent = list })
	for _, n in ipairs(names) do
		local l = label({ Text = "◒  " .. n, Size = UDim2.new(1, 0, 0, 30), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 22, TextColor3 = C.PhosphorDim, TextTransparency = 1, Parent = list })
		TweenService:Create(l, TweenInfo.new(1), { TextTransparency = 0 }):Play()
		SoundLib.play("Ping", { Volume = 0.15, PlaybackSpeed = 0.35, Effects = { Reverb = 8 } })
		task.wait(0.9)
	end
	task.wait(3)
	list:Destroy()
end

Scenes.Gray = function()
	local bg = black(Color3.fromRGB(28, 28, 28))
	local state = elevatorBars(bg, 0.7)
	showLines(bg, { "المصعد يصعد...", "ضوء النهار. هواء السطح البارد." }, { Color = Color3.fromRGB(220, 220, 220) })
	state.Speed = 0
	showLines(bg, {
		"في الصباح وصل مندوب الإدارة.",
		"جمع الأوراق كلها في صندوق، وابتسم.",
		{ "أبو صالح", "...حتى صوتي راح يدخل الصندوق." },
	}, { Color = Color3.fromRGB(200, 200, 200) })
	-- رسم خطاب الإدارة
	local doc = Documents.Get("ManagementNDA")
	if doc and deps.Doc and deps.Doc.Renderers and deps.Doc.Renderers.Memo then
		local holder = deps.Doc.Renderers.Memo(doc, bg)
		task.wait(7)
		if holder then
			holder:Destroy()
		end
	end
	showLines(bg, { "الأدلة أُتلفت. المنشأة ستُفتح من جديد.", "والمناوبة القادمة... لن تجد شيئاً." }, { Color = Color3.fromRGB(180, 180, 180) })
end

Scenes.True = function()
	local bg = black()
	local state = elevatorBars(bg, 0.6)
	showLines(bg, { "المصعد يصعد...", "على السطح أضواء زرقاء وحمراء." })
	state.Speed = 0
	showLines(bg, {
		"وصلت جهات التحقيق.",
		"الأدلة الخمسة سُلّمت باليد. لا صندوق، ولا اتفاقية صمت.",
		"فُتح ملف حادثة 2011/03/15 من جديد.",
	}, { Color = C.White })
	showLines(bg, {
		{ "أبو صالح", "...سمعتهم. الإشارة صافية لأول مرة من خمس عشرة سنة." },
		{ "أبو صالح", "ماجد، سالم، شباب النفق، وكل من كان تلك الليلة... صار لهم صوت." },
		{ "أبو صالح", "انتهت مناوبتي. شكراً لأنكم سمعتوا." },
		{ "أبو صالح", "...ارجعوا لأهلكم سالمين. هذا كل اللي كنا نبيه." },
	}, { Color = C.Phosphor })
	SoundLib.play("Ping", { Volume = 0.3, PlaybackSpeed = 0.6, Effects = { Reverb = 12 } })
	task.wait(1.5)
	local done = false
	Ending.ShowHistory(function()
		done = true
	end)
	while not done do
		task.wait(0.2)
	end
end

Scenes.Secret = function(payload)
	local bg = black()
	local chooser = payload.Chooser or "؟"
	local me = payload.ChooserUserId == player.UserId
	if me then
		showLines(bg, {
			"الكرسي ما زال دافئاً.",
			"اللاسلكي صار بيدك. الضوء البرتقالي يومض.",
			"وفهمت أخيراً لماذا لم يغادر أبو صالح.",
		})
	else
		showLines(bg, {
			"انقطع الاتصال بـ " .. chooser .. " في غرفة التحكم.",
			"المصعد صعد... بمقعد فارغ.",
		})
	end
	showLines(bg, {
		{ chooser .. " — CH-4", "...ششش... هنا غرفة التحكم المركزية. هل يسمعني أحد؟" },
		{ chooser .. " — CH-4", "أخيراً أرسلوا مناوبة. القناع على الوجه دائماً..." },
	}, { Color = C.Amber })
	showLines(bg, { "بعض المناوبات لا تنتهي.", "تتغيّر الأصوات فقط." }, { Color = C.PhosphorDim })
end

---------------------------------------------------------------------
-- تشغيل
---------------------------------------------------------------------
local function play(payload)
	if playing then
		return
	end
	playing = true
	lastPayload = payload
	gui.Enabled = true
	clear()
	if hooks.OnStart then
		hooks.OnStart()
	end
	local bg = black()
	bg.BackgroundTransparency = 1
	TweenService:Create(bg, TweenInfo.new(1.2), { BackgroundTransparency = 0 }):Play()
	task.wait(1.3)
	local ok, err = pcall(function()
		local scene = Scenes[payload.Type]
		if scene then
			scene(payload)
		end
		clear()
		black()
		titleCard(payload.Type)
	end)
	if not ok then
		warn("[EndingClient] " .. tostring(err))
	end
	clear()
	endCard(payload)
end

local function stop()
	playing = false
	lastPayload = nil
	if gui then
		clear()
		gui.Enabled = false
	end
	if hooks.OnEnd then
		hooks.OnEnd()
	end
end

function Ending.IsPlaying()
	return playing
end

function Ending.Init(playerGui, h, d)
	hooks = h or {}
	deps = d or {}
	gui = Theme.screenGui("Ending", 98, playerGui)
	gui.Enabled = false
	stage = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })

	Remotes.Event("EndingStart").OnClientEvent:Connect(function(payload)
		task.spawn(play, payload)
	end)
	ReplicatedStorage:GetAttributeChangedSignal("GameState"):Connect(function()
		local s = ReplicatedStorage:GetAttribute("GameState")
		if playing and (s == "Lobby" or s == "Boot") then
			stop()
		end
	end)
end

return Ending
