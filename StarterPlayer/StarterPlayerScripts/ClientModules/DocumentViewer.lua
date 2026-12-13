--[[
	المكان: StarterPlayer > StarterPlayerScripts > ClientModules > DocumentViewer   (ModuleScript)
	عارض الملفات الورقية الإجرائي: ورقة مائلة بلون قديم + مشبك معدني + ثقوب تخريم
	+ بقعة قهوة + ختم أحمر + توقيع — كلها Frames. ويحتوي أرشيف الفريق (Binder).
	الجزء الثاني يضيف أنواع رسم جديدة عبر DocumentViewer.Renderers.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Theme = require(Shared:WaitForChild("Theme"))
local SoundLib = require(Shared:WaitForChild("SoundLib"))
local Documents = require(Shared:WaitForChild("Documents"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Device = require(script.Parent:WaitForChild("Device"))

local make, label = Theme.make, Theme.label
local C = Theme.Colors

local Doc = {}
local gui, backdrop, stage, closeBtn
local hooks = {}
local isOpen = false
local teamFiles

Doc.Renderers = {}

local function screenScale()
	local h = gui.AbsoluteSize.Y
	if h <= 0 then
		return 1
	end
	return math.clamp(h / 820, 0.42, 1.15)
end

---------------------------------------------------------------------
-- عناصر الورق المشتركة
---------------------------------------------------------------------
local function paperBase(parent, size, rotation)
	local holder = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		Rotation = rotation,
		Parent = parent,
	})
	make("UIScale", { Scale = screenScale(), Parent = holder })
	-- الظل
	make("Frame", {
		Position = UDim2.fromOffset(12, 14),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.Black,
		BackgroundTransparency = 0.5,
		BorderSizePixel = 0,
		ZIndex = 1,
		Parent = holder,
	}, { Theme.corner(2) })
	-- الورقة
	local paper = make("Frame", {
		Name = "Paper",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.Paper,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = holder,
	}, {
		Theme.corner(2),
		make("UIGradient", {
			Rotation = 0,
			Color = Theme.cs({ 0, C.PaperDark }, { 0.08, C.Paper }, { 0.9, C.Paper }, { 1, Color3.fromRGB(196, 180, 140) }),
		}),
	})
	-- اصفرار أعلى وأسفل
	make("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(150, 120, 60),
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = paper,
	}, {
		make("UIGradient", { Rotation = 90, Transparency = Theme.ns({ 0, 0.75 }, { 0.12, 1 }, { 0.85, 1 }, { 1, 0.7 }) }),
	})
	-- ثقوب التخريم
	for _, y in ipairs({ 0.28, 0.72 }) do
		make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, 20, y, 0),
			Size = UDim2.fromOffset(14, 14),
			BackgroundColor3 = Color3.fromRGB(18, 20, 18),
			BorderSizePixel = 0,
			ZIndex = 4,
			Parent = paper,
		}, { Theme.corner(1, true) })
	end
	-- بقعة قهوة (حلقة)
	local stain = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.2 + math.random() * 0.6, 0.55 + math.random() * 0.35),
		Size = UDim2.fromOffset(96, 96),
		BackgroundColor3 = Color3.fromRGB(150, 110, 60),
		BackgroundTransparency = 0.94,
		BorderSizePixel = 0,
		ZIndex = 4,
		Parent = paper,
	}, { Theme.corner(1, true) })
	Theme.stroke(Color3.fromRGB(130, 90, 45), 5, 0.72).Parent = stain
	-- طية
	make("Frame", {
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.new(1, 0, 0, 2),
		BackgroundColor3 = Color3.fromRGB(170, 150, 110),
		BackgroundTransparency = 0.6,
		BorderSizePixel = 0,
		ZIndex = 4,
		Parent = paper,
	})
	-- المشبك المعدني
	local clipBack = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 4),
		Size = UDim2.fromOffset(120, 34),
		BackgroundColor3 = C.Metal,
		BorderSizePixel = 0,
		ZIndex = 8,
		Parent = holder,
	}, {
		Theme.corner(5),
		Theme.stroke(Color3.fromRGB(60, 62, 66), 1.5, 0),
		make("UIGradient", { Rotation = 90, Color = Theme.cs({ 0, Color3.fromRGB(225, 228, 232) }, { 0.5, Color3.fromRGB(150, 154, 160) }, { 1, Color3.fromRGB(85, 88, 94) }) }),
	})
	local wire = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, 2),
		Size = UDim2.fromOffset(70, 34),
		BackgroundTransparency = 1,
		ZIndex = 7,
		Parent = clipBack,
	}, { Theme.corner(12) })
	Theme.stroke(Color3.fromRGB(120, 124, 130), 4, 0).Parent = wire
	make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.6),
		Size = UDim2.fromOffset(84, 6),
		BackgroundColor3 = Color3.fromRGB(70, 72, 78),
		BorderSizePixel = 0,
		ZIndex = 9,
		Parent = clipBack,
	}, { Theme.corner(3) })
	return holder, paper
end

local function stamp(parent, text, pos, rotation)
	local s = label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = pos,
		Size = UDim2.fromOffset(150, 52),
		Text = text,
		TextColor3 = Color3.fromRGB(190, 30, 30),
		TextTransparency = 0.18,
		TextSize = 32,
		Font = Theme.Fonts.UIBold,
		TextXAlignment = Enum.TextXAlignment.Center,
		Rotation = rotation,
		ZIndex = 10,
		Parent = parent,
	})
	Theme.corner(6).Parent = s
	Theme.stroke(Color3.fromRGB(190, 30, 30), 3.5, 0.25, Enum.ApplyStrokeMode.Border).Parent = s
	return s
end

---------------------------------------------------------------------
-- رسم تقرير / مذكرة
---------------------------------------------------------------------
local function renderPaper(doc, parent)
	local holder, paper = paperBase(parent, Vector2.new(540, 700), -1 - math.random() * 2.5)
	local Z = 6

	label({ Text = Config.CompanyName, Position = UDim2.fromOffset(40, 34), Size = UDim2.new(1, -80, 0, 20), TextColor3 = C.InkFaded, TextSize = 15, Font = Theme.Fonts.UIBold, ZIndex = Z, Parent = paper })
	label({ Text = doc.From or "", Position = UDim2.fromOffset(40, 56), Size = UDim2.new(1, -80, 0, 18), TextColor3 = C.InkFaded, TextSize = 13, Font = Theme.Fonts.UI, ZIndex = Z, Parent = paper })
	label({
		Text = (doc.Code or "") .. "    DATE: " .. (doc.Date or ""),
		Position = UDim2.fromOffset(40, 78),
		Size = UDim2.new(1, -80, 0, 16),
		TextColor3 = C.Ink,
		TextSize = 13,
		Font = Theme.Fonts.Typewriter,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = Z,
		Parent = paper,
	})
	local rule = Theme.rule(paper, 102, C.Ink, 0.4)
	rule.Position = UDim2.fromOffset(40, 102)
	rule.Size = UDim2.new(1, -80, 0, 2)
	rule.ZIndex = Z
	label({ Text = doc.Title or "", Position = UDim2.fromOffset(40, 112), Size = UDim2.new(1, -80, 0, 30), TextColor3 = C.Ink, TextSize = 23, Font = Theme.Fonts.UIBold, TextWrapped = true, ZIndex = Z, Parent = paper })

	local scroll = make("ScrollingFrame", {
		Position = UDim2.fromOffset(40, 152),
		Size = UDim2.new(1, -76, 1, -250),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = C.InkFaded,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ZIndex = Z,
		Parent = paper,
	})
	label({
		Text = table.concat(doc.Body or {}, "\n\n"),
		Size = UDim2.new(1, -10, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = C.Ink,
		TextSize = 17,
		LineHeight = 1.15,
		Font = Theme.Fonts.Typewriter,
		ZIndex = Z,
		Parent = scroll,
	})

	if doc.Footnote then
		label({ Text = doc.Footnote, Position = UDim2.new(0, 40, 1, -92), Size = UDim2.new(1, -80, 0, 20), TextColor3 = Color3.fromRGB(30, 50, 140), TextSize = 17, Font = Theme.Fonts.Hand, Rotation = -2, ZIndex = Z, Parent = paper })
	end
	label({ Text = "التوقيع: ____________", Position = UDim2.new(0, 40, 1, -62), Size = UDim2.new(0.5, 0, 0, 18), TextColor3 = C.InkFaded, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = Z, Parent = paper })
	label({ Text = doc.Signature or "", Position = UDim2.new(0.45, 0, 1, -66), Size = UDim2.new(0.5, -40, 0, 22), TextColor3 = Color3.fromRGB(25, 40, 110), TextSize = 19, Font = Theme.Fonts.Hand, ZIndex = Z, Parent = paper })

	if doc.Stamp then
		stamp(paper, doc.Stamp, UDim2.new(0, 120, 0, 150), -14)
	end
	if doc.IsEvidence then
		local tag = label({
			Text = "★ دليل",
			Position = UDim2.new(1, -110, 0, -6),
			Size = UDim2.fromOffset(90, 30),
			BackgroundTransparency = 0,
			BackgroundColor3 = C.Hazard,
			TextColor3 = C.Ink,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextSize = 16,
			Font = Theme.Fonts.UIBold,
			Rotation = 6,
			ZIndex = 11,
			Parent = paper,
		})
		Theme.corner(3).Parent = tag
	end
	return holder
end
Doc.Renderers.Memo = renderPaper
Doc.Renderers.Report = renderPaper

---------------------------------------------------------------------
-- دفتر بخط اليد (ماجد / رسالة الوداع / دفتر أبو صالح)
---------------------------------------------------------------------
local function renderNotebook(doc, parent)
	local holder, paper = paperBase(parent, Vector2.new(520, 680), 1 + math.random() * 2)
	paper.BackgroundColor3 = Color3.fromRGB(236, 232, 214)
	local Z = 6
	-- سطور الدفتر الزرقاء + هامش أحمر
	for y = 110, 640, 30 do
		make("Frame", { Position = UDim2.fromOffset(30, y), Size = UDim2.new(1, -50, 0, 1), BackgroundColor3 = Color3.fromRGB(120, 150, 200), BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 5, Parent = paper })
	end
	make("Frame", { Position = UDim2.new(1, -60, 0, 20), Size = UDim2.new(0, 2, 1, -40), BackgroundColor3 = Color3.fromRGB(200, 70, 70), BackgroundTransparency = 0.4, BorderSizePixel = 0, ZIndex = 5, Parent = paper })
	label({ Text = doc.Title or "", Position = UDim2.fromOffset(40, 40), Size = UDim2.new(1, -110, 0, 34), TextSize = 26, TextColor3 = Color3.fromRGB(30, 40, 110), Font = Theme.Fonts.Hand, ZIndex = Z, Parent = paper })
	label({ Text = (doc.From or "") .. "   " .. (doc.Date or ""), Position = UDim2.fromOffset(40, 76), Size = UDim2.new(1, -110, 0, 18), TextSize = 13, TextColor3 = C.InkFaded, ZIndex = Z, Parent = paper })
	local scroll = make("ScrollingFrame", {
		Position = UDim2.fromOffset(40, 112),
		Size = UDim2.new(1, -110, 1, -190),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = C.InkFaded,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ZIndex = Z,
		Parent = paper,
	})
	label({
		Text = table.concat(doc.Body or {}, "\n\n"),
		Size = UDim2.new(1, -8, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextSize = 21,
		LineHeight = 1.2,
		TextColor3 = Color3.fromRGB(35, 45, 120),
		Font = Theme.Fonts.Hand,
		Rotation = -0.6,
		ZIndex = Z,
		Parent = scroll,
	})
	label({ Text = "— " .. (doc.Signature or ""), Position = UDim2.new(0, 40, 1, -62), Size = UDim2.new(1, -110, 0, 26), TextSize = 22, TextColor3 = Color3.fromRGB(35, 45, 120), Font = Theme.Fonts.Hand, ZIndex = Z, Parent = paper })
	if doc.IsEvidence then
		local tag = label({ Text = "★ دليل", Position = UDim2.new(1, -110, 0, -6), Size = UDim2.fromOffset(90, 30), BackgroundTransparency = 0, BackgroundColor3 = C.Hazard, TextColor3 = C.Ink, TextXAlignment = Enum.TextXAlignment.Center, TextSize = 16, Font = Theme.Fonts.UIBold, Rotation = 6, ZIndex = 11, Parent = paper })
		Theme.corner(3).Parent = tag
	end
	return holder
end
Doc.Renderers.Notebook = renderNotebook

---------------------------------------------------------------------
-- رسمة طفلة بألوان شمعية (ليان)
---------------------------------------------------------------------
local function crayon(parent, size, pos, color, rot, round)
	local f = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(size.X, size.Y),
		Position = UDim2.fromOffset(pos.X, pos.Y),
		BackgroundColor3 = color,
		BackgroundTransparency = 0.12,
		BorderSizePixel = 0,
		Rotation = rot or 0,
		ZIndex = 6,
		Parent = parent,
	})
	if round then
		Theme.corner(1, true).Parent = f
	end
	return f
end

local function renderDrawing(doc, parent)
	local holder, paper = paperBase(parent, Vector2.new(620, 480), -3 + math.random() * 2)
	paper.BackgroundColor3 = Color3.fromRGB(244, 240, 228)
	-- الشمس
	crayon(paper, Vector2.new(70, 70), Vector2.new(540, 80), Color3.fromRGB(250, 200, 40), 0, true)
	for k = 0, 7 do
		local a = k * math.pi / 4
		crayon(paper, Vector2.new(34, 5), Vector2.new(540 + math.cos(a) * 55, 80 + math.sin(a) * 55), Color3.fromRGB(250, 190, 30), math.deg(a))
	end
	-- العشب
	crayon(paper, Vector2.new(600, 14), Vector2.new(310, 420), Color3.fromRGB(70, 160, 70), -1)
	-- البيت
	crayon(paper, Vector2.new(150, 120), Vector2.new(130, 340), Color3.fromRGB(210, 110, 80), 2)
	crayon(paper, Vector2.new(120, 10), Vector2.new(95, 268), Color3.fromRGB(150, 50, 40), -32)
	crayon(paper, Vector2.new(120, 10), Vector2.new(165, 268), Color3.fromRGB(150, 50, 40), 32)
	crayon(paper, Vector2.new(34, 54), Vector2.new(130, 372), Color3.fromRGB(110, 70, 40), 0)
	-- بابا (بخوذة) ويداه تضيئان بالأزرق
	local px, py = 340, 320
	crayon(paper, Vector2.new(40, 40), Vector2.new(px, py - 85), Color3.fromRGB(240, 200, 160), 0, true)
	crayon(paper, Vector2.new(54, 22), Vector2.new(px, py - 105), Color3.fromRGB(240, 200, 40), 0, true)
	crayon(paper, Vector2.new(8, 80), Vector2.new(px, py - 25), Color3.fromRGB(220, 120, 40), 0)
	crayon(paper, Vector2.new(8, 60), Vector2.new(px - 16, py + 40), Color3.fromRGB(60, 60, 120), 15)
	crayon(paper, Vector2.new(8, 60), Vector2.new(px + 16, py + 40), Color3.fromRGB(60, 60, 120), -15)
	crayon(paper, Vector2.new(70, 7), Vector2.new(px - 36, py - 40), Color3.fromRGB(220, 120, 40), 25)
	crayon(paper, Vector2.new(70, 7), Vector2.new(px + 36, py - 40), Color3.fromRGB(220, 120, 40), -25)
	for _, side in ipairs({ -1, 1 }) do
		local glow = crayon(paper, Vector2.new(34, 34), Vector2.new(px + side * 70, py - 58), Color3.fromRGB(80, 200, 255), 0, true)
		glow.BackgroundTransparency = 0
		Theme.stroke(Color3.fromRGB(150, 230, 255), 4, 0.3).Parent = glow
		for r = 1, 4 do
			crayon(paper, Vector2.new(16, 3), Vector2.new(px + side * 70 + math.cos(r) * 26 * side, py - 58 + math.sin(r * 1.7) * 26), Color3.fromRGB(110, 210, 255), r * 40)
		end
	end
	-- ليان الصغيرة تمسك يده
	local lx, ly = 450, 350
	crayon(paper, Vector2.new(30, 30), Vector2.new(lx, ly - 55), Color3.fromRGB(240, 200, 160), 0, true)
	crayon(paper, Vector2.new(46, 50), Vector2.new(lx, ly - 10), Color3.fromRGB(230, 90, 150), 0)
	crayon(paper, Vector2.new(6, 30), Vector2.new(lx - 10, ly + 30), Color3.fromRGB(240, 200, 160), 0)
	crayon(paper, Vector2.new(6, 30), Vector2.new(lx + 10, ly + 30), Color3.fromRGB(240, 200, 160), 0)
	crayon(paper, Vector2.new(50, 6), Vector2.new(lx - 40, ly - 30), Color3.fromRGB(240, 200, 160), 20)
	-- عنوان الطفلة
	label({ Text = doc.Caption or "", Position = UDim2.fromOffset(30, 30), Size = UDim2.fromOffset(420, 40), TextSize = 30, TextColor3 = Color3.fromRGB(200, 60, 120), Font = Theme.Fonts.Hand, Rotation = -4, ZIndex = 7, Parent = paper })
	return holder
end
Doc.Renderers.Drawing = renderDrawing

---------------------------------------------------------------------
-- جدول مناوبات (سالم — 29 يوماً)
---------------------------------------------------------------------
local function renderShiftLog(doc, parent)
	local holder, paper = paperBase(parent, Vector2.new(560, 700), -1.5)
	local Z = 6
	label({ Text = Config.CompanyName .. " — كشف حضور", Position = UDim2.fromOffset(40, 34), Size = UDim2.new(1, -80, 0, 20), TextSize = 15, TextColor3 = C.InkFaded, Font = Theme.Fonts.UIBold, ZIndex = Z, Parent = paper })
	label({ Text = doc.Title or "", Position = UDim2.fromOffset(40, 58), Size = UDim2.new(1, -80, 0, 28), TextSize = 22, TextColor3 = C.Ink, Font = Theme.Fonts.UIBold, ZIndex = Z, Parent = paper })
	label({ Text = (doc.Code or "") .. "   " .. (doc.Date or ""), Position = UDim2.fromOffset(40, 88), Size = UDim2.new(1, -80, 0, 16), TextSize = 13, TextColor3 = C.Ink, Font = Theme.Fonts.Typewriter, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = Z, Parent = paper })
	-- شبكة الأيام
	local days = doc.Days or 29
	local cols = 7
	local cell = 60
	local gx, gy = 50, 118
	for d = 1, 35 do
		local c = (d - 1) % cols
		local r = math.floor((d - 1) / cols)
		local box = make("Frame", {
			Position = UDim2.fromOffset(gx + c * (cell + 6), gy + r * 42),
			Size = UDim2.fromOffset(cell, 38),
			BackgroundColor3 = d <= days and Color3.fromRGB(220, 200, 170) or Color3.fromRGB(235, 228, 205),
			BorderSizePixel = 0,
			ZIndex = Z,
			Parent = paper,
		}, { Theme.stroke(C.InkFaded, 1, 0.4) })
		if d <= days then
			label({ Text = tostring(d), Position = UDim2.fromOffset(4, 2), Size = UDim2.fromOffset(20, 12), TextSize = 10, TextColor3 = C.InkFaded, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = Z + 1, Parent = box })
			label({ Text = "12س", Size = UDim2.fromScale(1, 1), TextSize = 15, TextColor3 = d >= 25 and Color3.fromRGB(170, 30, 30) or C.Ink, TextXAlignment = Enum.TextXAlignment.Center, Font = Theme.Fonts.Hand, ZIndex = Z + 1, Parent = box })
		end
	end
	label({
		Text = table.concat(doc.Body or {}, "\n"),
		Position = UDim2.fromOffset(40, gy + 5 * 42 + 14),
		Size = UDim2.new(1, -80, 0, 220),
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextSize = 16,
		LineHeight = 1.15,
		TextColor3 = C.Ink,
		Font = Theme.Fonts.Typewriter,
		ZIndex = Z,
		Parent = paper,
	})
	stamp(paper, "إجازة مرفوضة", UDim2.new(1, -120, 0, 90), 12)
	local tag = label({ Text = "★ دليل", Position = UDim2.new(1, -110, 0, -6), Size = UDim2.fromOffset(90, 30), BackgroundTransparency = 0, BackgroundColor3 = C.Hazard, TextColor3 = C.Ink, TextXAlignment = Enum.TextXAlignment.Center, TextSize = 16, Font = Theme.Fonts.UIBold, Rotation = 6, ZIndex = 11, Parent = paper })
	Theme.corner(3).Parent = tag
	return holder
end
Doc.Renderers.ShiftLog = renderShiftLog

---------------------------------------------------------------------
-- فتح / إغلاق
---------------------------------------------------------------------
local function clearStage()
	for _, ch in ipairs(stage:GetChildren()) do
		ch:Destroy()
	end
end

local function showShell()
	if not isOpen then
		isOpen = true
		if hooks.OnOpen then
			hooks.OnOpen()
		end
	end
	gui.Enabled = true
	backdrop.BackgroundTransparency = 1
	TweenService:Create(backdrop, TweenInfo.new(0.25), { BackgroundTransparency = 0.3 }):Play()
end

function Doc.Open(docId)
	local doc = Documents.Get(docId)
	if not doc then
		warn("[DocumentViewer] ملف غير موجود: " .. tostring(docId))
		return
	end
	showShell()
	clearStage()
	local renderer = Doc.Renderers[doc.Kind or "Memo"] or renderPaper
	local holder = renderer(doc, stage)
	-- حركة دخول
	holder.Position = UDim2.fromScale(0.5, 1.4)
	TweenService:Create(holder, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0.5, 0.49) }):Play()
	SoundLib.play("Swoosh", { Volume = 0.5, PlaybackSpeed = 1.2 })
end

function Doc.OpenBinder()
	showShell()
	clearStage()
	local panel = Theme.panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromOffset(560, 560), Parent = stage })
	make("UIScale", { Scale = screenScale(), Parent = panel })
	Theme.padding(16, 20, 16, 20).Parent = panel
	label({ Text = "أرشيف الفريق — الملفات المجمّعة", Size = UDim2.new(1, 0, 0, 26), TextSize = 22, Font = Theme.Fonts.UIBold, Parent = panel })
	local count = teamFiles:GetAttribute("EvidenceCount") or 0
	label({ Text = string.format("الأدلة: %d / %d", count, Config.EvidenceTotal), Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 18), TextSize = 15, TextColor3 = count >= Config.EvidenceTotal and C.Phosphor or C.Amber, Parent = panel })
	Theme.rule(panel, 56)
	local list = make("ScrollingFrame", {
		Position = UDim2.fromOffset(0, 64),
		Size = UDim2.new(1, 0, 1, -64),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = C.PhosphorDim,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = panel,
	})
	Theme.list(Enum.FillDirection.Vertical, 6).Parent = list
	local any = false
	for id, doc in pairs(Documents.List) do
		if teamFiles:GetAttribute(id) then
			any = true
			local btn = Theme.button({ Size = UDim2.new(1, -8, 0, 48), BackgroundColor3 = C.PanelLight, LayoutOrder = doc.IsEvidence and 0 or 1, Parent = list }, {
				Theme.corner(3),
				Theme.stroke(doc.IsEvidence and C.Hazard or C.PhosphorDim, 1, 0.2),
			})
			label({ Text = (doc.IsEvidence and "★ " or "▤ ") .. doc.Title, Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -20, 0, 22), TextSize = 16, Font = Theme.Fonts.UIBold, TextColor3 = doc.IsEvidence and C.Hazard or C.Phosphor, Parent = btn })
			label({ Text = (doc.Code or "") .. "  —  " .. (doc.Date or ""), Position = UDim2.fromOffset(10, 26), Size = UDim2.new(1, -20, 0, 16), TextSize = 12, TextColor3 = C.PhosphorDim, Parent = btn })
			btn.MouseButton1Click:Connect(function()
				Doc.Open(id)
			end)
		end
	end
	if not any then
		label({ Text = Device.StripKeys("لا توجد ملفات بعد. افحصوا الأوراق داخل المنشأة [E]."), Size = UDim2.new(1, 0, 0, 40), TextWrapped = true, TextColor3 = C.PhosphorDim, Font = Theme.Fonts.UI, Parent = list })
	end
	SoundLib.play("Click", { Volume = 0.4 })
end

function Doc.Close()
	if not isOpen then
		return
	end
	isOpen = false
	clearStage()
	gui.Enabled = false
	SoundLib.play("Swoosh", { Volume = 0.3, PlaybackSpeed = 0.8 })
	if hooks.OnClose then
		hooks.OnClose()
	end
end

function Doc.IsOpen()
	return isOpen
end

function Doc.Init(playerGui, h)
	hooks = h or {}
	teamFiles = ReplicatedStorage:WaitForChild("TeamFiles")
	gui = Theme.screenGui("DocumentViewer", 20, playerGui)
	gui.Enabled = false
	backdrop = make("Frame", { BackgroundColor3 = C.Black, BackgroundTransparency = 0.3, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Active = true, Parent = gui })
	stage = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })
	closeBtn = Theme.button({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -26),
		Size = UDim2.fromOffset(220, 40),
		Text = Device.IsMobile() and "✕  إغلاق" or "✕  إغلاق  [Q]",
		TextSize = 18,
		Font = Theme.Fonts.UIBold,
		Modal = true, -- يحرّر الماوس في منظور الشخص الأول
		ZIndex = 20,
		Parent = gui,
	}, { Theme.corner(3), Theme.stroke(C.Phosphor, 1.5, 0.1) })
	closeBtn.MouseButton1Click:Connect(Doc.Close)

	Remotes.Event("OpenDocument").OnClientEvent:Connect(Doc.Open)
end

return Doc
