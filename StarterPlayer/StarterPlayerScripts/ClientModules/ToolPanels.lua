--[[
	المكان: StarterPlayer > StarterPlayerScripts > ClientModules > ToolPanels   (ModuleScript)
	لوحات الأدوات المرسومة برمجياً:
	- كاشف الغاز GD-4 (شاشة LCD + صفير + خدعة تشبّع الحساس OR)
	- جهاز TDR (شاشة راسم موجات + قياس مسافة العطل في الكابل)
	- بطاقة قفل LOTO الشخصية
	- تلميح الكشاف
	- طبقة القناع (رؤية من خلال العدسات + تنفس)
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Theme = require(Shared:WaitForChild("Theme"))
local SoundLib = require(Shared:WaitForChild("SoundLib"))
local Device = require(script.Parent:WaitForChild("Device"))

local make, label = Theme.make, Theme.label
local C = Theme.Colors

local ToolPanels = {}
local player = Players.LocalPlayer
local gui, maskGui
local panels = {}
local current = nil

-- عناصر الكاشف
local ppmLabel, unitLabel, gasStatus, gasBarFill, alarmLed, satLabel
-- عناصر TDR
local tdrDots = {}
local tdrInfo, tdrCable
local TDR_POINTS = 64
-- القناع
local maskFilterLabel, fogFrame

---------------------------------------------------------------------
-- كاشف الغاز
---------------------------------------------------------------------
local function buildGasDetector(parent)
	local casing = make("Frame", {
		Name = "GasDetector",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -26, 1, -130),
		Size = UDim2.fromOffset(230, 300),
		BackgroundColor3 = C.Hazard,
		BorderSizePixel = 0,
		Visible = false,
		Parent = parent,
	}, {
		Theme.corner(22),
		Theme.stroke(Color3.fromRGB(50, 40, 5), 3, 0),
		make("UIGradient", { Rotation = 90, Color = Theme.cs({ 0, Color3.fromRGB(255, 225, 70) }, { 0.6, Color3.fromRGB(220, 175, 20) }, { 1, Color3.fromRGB(150, 110, 5) }) }),
	})
	-- مصدات مطاطية
	for _, pos in ipairs({ UDim2.fromOffset(-6, 30), UDim2.new(1, -8, 0, 30), UDim2.new(0, -6, 1, -90), UDim2.new(1, -8, 1, -90) }) do
		make("Frame", { Size = UDim2.fromOffset(14, 60), Position = pos, BackgroundColor3 = Color3.fromRGB(30, 30, 30), BorderSizePixel = 0, Parent = casing }, { Theme.corner(6) })
	end
	label({ Text = "H₂S MONITOR — GD-4", Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Color3.fromRGB(40, 30, 0), TextSize = 14, Font = Theme.Fonts.UIBold, Parent = casing })

	alarmLed = make("Frame", { Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(20, 12), BackgroundColor3 = Color3.fromRGB(80, 10, 10), BorderSizePixel = 0, Parent = casing }, {
		Theme.corner(1, true),
		Theme.stroke(Color3.fromRGB(30, 0, 0), 2, 0),
	})

	local lcd = make("Frame", {
		Position = UDim2.fromOffset(22, 40),
		Size = UDim2.new(1, -44, 0, 120),
		BackgroundColor3 = C.LCD,
		BorderSizePixel = 0,
		Parent = casing,
	}, {
		Theme.corner(6),
		Theme.stroke(Color3.fromRGB(30, 30, 20), 4, 0),
		make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(175, 200, 130), Color3.fromRGB(120, 145, 90)) }),
	})
	ppmLabel = label({ Text = "0", Position = UDim2.fromOffset(8, 6), Size = UDim2.new(1, -16, 0, 60), TextSize = 56, Font = Theme.Fonts.Mono, TextColor3 = C.LCDInk, TextXAlignment = Enum.TextXAlignment.Right, Parent = lcd })
	unitLabel = label({ Text = "ppm  H₂S", Position = UDim2.fromOffset(8, 64), Size = UDim2.new(1, -16, 0, 16), TextSize = 14, TextColor3 = C.LCDInk, TextXAlignment = Enum.TextXAlignment.Right, Parent = lcd })
	satLabel = label({ Text = "", Position = UDim2.fromOffset(8, 64), Size = UDim2.new(1, -16, 0, 16), TextSize = 12, TextColor3 = C.LCDInk, TextXAlignment = Enum.TextXAlignment.Left, Parent = lcd })
	local barBack = make("Frame", { Position = UDim2.fromOffset(10, 88), Size = UDim2.new(1, -20, 0, 14), BackgroundColor3 = Color3.fromRGB(110, 130, 80), BorderSizePixel = 0, Parent = lcd }, { Theme.stroke(C.LCDInk, 1, 0.3) })
	gasBarFill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.LCDInk, BorderSizePixel = 0, Parent = barBack })
	-- علامات العتبات
	for _, v in ipairs({ Config.Gas.WarningPPM, Config.Gas.DangerPPM, Config.Gas.OlfactoryParalysisPPM }) do
		make("Frame", { Position = UDim2.new(v / 200, 0, 0, -3), Size = UDim2.new(0, 1, 1, 6), BackgroundColor3 = C.LCDInk, BorderSizePixel = 0, Parent = barBack })
	end

	gasStatus = label({ Text = "SAFE", Position = UDim2.fromOffset(0, 172), Size = UDim2.new(1, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Color3.fromRGB(40, 30, 0), TextSize = 20, Font = Theme.Fonts.UIBold, Parent = casing })

	-- أزرار وشبكة سماعة
	for i = 0, 1 do
		make("Frame", { Position = UDim2.new(0.5, -60 + i * 76, 0, 206), Size = UDim2.fromOffset(44, 24), BackgroundColor3 = Color3.fromRGB(35, 35, 35), BorderSizePixel = 0, Parent = casing }, { Theme.corner(5) })
	end
	for i = 0, 4 do
		make("Frame", { Position = UDim2.new(0.5, -40, 0, 244 + i * 7), Size = UDim2.fromOffset(80, 3), BackgroundColor3 = Color3.fromRGB(60, 45, 0), BorderSizePixel = 0, Parent = casing }, { Theme.corner(1) })
	end
	return casing
end

---------------------------------------------------------------------
-- جهاز TDR
---------------------------------------------------------------------
local function buildTDR(parent)
	local body = make("Frame", {
		Name = "TDR",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -26, 1, -130),
		Size = UDim2.fromOffset(380, 260),
		BackgroundColor3 = Color3.fromRGB(42, 45, 50),
		BorderSizePixel = 0,
		Visible = false,
		Parent = parent,
	}, {
		Theme.corner(10),
		Theme.stroke(Color3.fromRGB(15, 15, 15), 3, 0),
		make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(80, 84, 90), Color3.fromRGB(30, 32, 36)) }),
	})
	label({ Text = "TDR-900  TIME DOMAIN REFLECTOMETER", Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -28, 0, 16), TextColor3 = C.Metal, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, Parent = body })

	local screen = make("Frame", {
		Position = UDim2.fromOffset(14, 30),
		Size = UDim2.new(1, -90, 0, 160),
		BackgroundColor3 = Color3.fromRGB(4, 16, 8),
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = body,
	}, { Theme.corner(4), Theme.stroke(Color3.fromRGB(10, 10, 10), 3, 0) })
	-- شبكة
	for i = 1, 9 do
		make("Frame", { Position = UDim2.new(i / 10, 0, 0, 0), Size = UDim2.new(0, 1, 1, 0), BackgroundColor3 = C.PhosphorDark, BorderSizePixel = 0, Parent = screen })
	end
	for i = 1, 5 do
		make("Frame", { Position = UDim2.new(0, 0, i / 6, 0), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = C.PhosphorDark, BorderSizePixel = 0, Parent = screen })
	end
	for i = 1, TDR_POINTS do
		tdrDots[i] = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new((i - 0.5) / TDR_POINTS, 0, 0.7, 0),
			Size = UDim2.fromOffset(4, 4),
			BackgroundColor3 = C.Phosphor,
			BorderSizePixel = 0,
			Parent = screen,
		}, { Theme.corner(1, true) })
	end
	label({ Text = "0m", Position = UDim2.new(0, 4, 1, -14), Size = UDim2.fromOffset(40, 12), TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.PhosphorDim, Parent = screen })
	label({ Text = "100m", Position = UDim2.new(1, -44, 1, -14), Size = UDim2.fromOffset(40, 12), TextSize = 10, TextColor3 = C.PhosphorDim, Parent = screen })

	-- مقابض
	for i = 0, 2 do
		make("Frame", { Position = UDim2.new(1, -60, 0, 40 + i * 48), Size = UDim2.fromOffset(36, 36), BackgroundColor3 = Color3.fromRGB(25, 25, 25), BorderSizePixel = 0, Parent = body }, {
			Theme.corner(1, true),
			Theme.stroke(C.Metal, 2, 0.3),
		})
	end

	tdrInfo = label({ Text = "", Position = UDim2.fromOffset(14, 196), Size = UDim2.new(1, -28, 0, 20), TextSize = 16, Font = Theme.Fonts.Mono, Parent = body })
	tdrCable = label({ Text = "", Position = UDim2.fromOffset(14, 220), Size = UDim2.new(1, -28, 0, 18), TextSize = 13, TextColor3 = C.PhosphorDim, Font = Theme.Fonts.UI, Parent = body })
	return body
end

local function nearestCable(pos)
	local best, bestDist = nil, 14
	for _, cable in ipairs(CollectionService:GetTagged("CableRun")) do
		if cable:IsA("BasePart") then
			local rel = cable.CFrame:PointToObjectSpace(pos)
			local h = cable.Size * 0.5
			local clamped = Vector3.new(math.clamp(rel.X, -h.X, h.X), math.clamp(rel.Y, -h.Y, h.Y), math.clamp(rel.Z, -h.Z, h.Z))
			local d = (rel - clamped).Magnitude
			if d < bestDist then
				best, bestDist = cable, d
			end
		end
	end
	return best
end

---------------------------------------------------------------------
-- بطاقة LOTO + تلميح الكشاف
---------------------------------------------------------------------
local function buildLOTO(parent)
	local tag = make("Frame", {
		Name = "LOTOTag",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -30, 1, -130),
		Size = UDim2.fromOffset(220, 300),
		BackgroundColor3 = Color3.fromRGB(245, 240, 230),
		BorderSizePixel = 0,
		Rotation = 3,
		Visible = false,
		Parent = parent,
	}, { Theme.corner(8), Theme.stroke(Color3.fromRGB(60, 60, 60), 2, 0) })
	-- فتحة التعليق
	make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(22, 22), BackgroundColor3 = Color3.fromRGB(25, 25, 25), BorderSizePixel = 0, Parent = tag }, {
		Theme.corner(1, true),
		Theme.stroke(C.Metal, 3, 0),
	})
	local header = make("Frame", { Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 0, 56), BackgroundColor3 = C.LotoRed, BorderSizePixel = 0, Parent = tag })
	label({ Text = "DANGER", Size = UDim2.fromScale(1, 0.6), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.White, TextSize = 30, Font = Theme.Fonts.UIBold, Parent = header })
	label({ Text = "خطر — ممنوع التشغيل", Position = UDim2.fromScale(0, 0.58), Size = UDim2.fromScale(1, 0.4), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.White, TextSize = 16, Font = Theme.Fonts.UIBold, Parent = header })
	label({ Text = "DO NOT OPERATE", Position = UDim2.fromOffset(0, 104), Size = UDim2.new(1, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.Ink, TextSize = 18, Font = Theme.Fonts.UIBold, Parent = tag })
	local owner = label({ Name = "Owner", Text = "", Position = UDim2.fromOffset(12, 140), Size = UDim2.new(1, -24, 0, 20), TextColor3 = C.Ink, TextSize = 15, Font = Theme.Fonts.Typewriter, Parent = tag })
	label({ Text = "مفتاح واحد لكل قفل.\nلا يُعار ولا يُزال إلا بيد صاحبه.", Position = UDim2.fromOffset(12, 168), Size = UDim2.new(1, -24, 0, 50), TextWrapped = true, TextColor3 = C.InkFaded, TextSize = 13, Font = Theme.Fonts.UI, Parent = tag })
	label({ Text = Device.StripKeys("[E] على القاطع لتركيب القفل"), Position = UDim2.fromOffset(12, 240), Size = UDim2.new(1, -24, 0, 18), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.LotoRed, TextSize = 14, Font = Theme.Fonts.UIBold, Parent = tag })
	owner.Text = "صاحب القفل: " .. player.DisplayName
	return tag
end

local function buildFlashHint(parent)
	local f = Theme.panel({ Name = "FlashHint", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -26, 1, -130), Size = UDim2.fromOffset(260, 70), Visible = false, Parent = parent })
	label({ Name = "State", Text = "", Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 24), TextSize = 20, Font = Theme.Fonts.UIBold, Parent = f })
	label({ Text = Device.IsMobile() and "زر الكشاف على اليمين — الضوء يُطمئن الفريق" or "[F] تشغيل / إطفاء — الضوء يُطمئن الفريق", Position = UDim2.fromOffset(12, 38), Size = UDim2.new(1, -24, 0, 20), TextSize = 13, TextColor3 = C.PhosphorDim, Font = Theme.Fonts.UI, Parent = f })
	return f
end

---------------------------------------------------------------------
-- طبقة القناع
---------------------------------------------------------------------
local function buildMaskOverlay(playerGui)
	maskGui = Theme.screenGui("MaskOverlay", 4, playerGui)
	maskGui.Enabled = false
	local dark = Color3.fromRGB(3, 5, 4)
	-- إطار العدستين: أطراف سوداء كثيفة
	local function edge(rot, size, pos, t0)
		local f = make("Frame", { BackgroundColor3 = dark, BorderSizePixel = 0, Size = size, Position = pos, Parent = maskGui })
		make("UIGradient", { Rotation = rot, Transparency = Theme.ns({ 0, t0 }, { 0.6, 0.6 }, { 1, 1 }), Parent = f })
	end
	edge(90, UDim2.new(1, 0, 0.3, 0), UDim2.new(0, 0, 0, 0), 0)
	edge(270, UDim2.new(1, 0, 0.38, 0), UDim2.new(0, 0, 0.62, 0), 0)
	edge(0, UDim2.new(0.2, 0, 1, 0), UDim2.new(0, 0, 0, 0), 0)
	edge(180, UDim2.new(0.2, 0, 1, 0), UDim2.new(0.8, 0, 0, 0), 0)
	-- الفاصل الأنفي بين العدستين
	local nose = make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.new(0.09, 0, 0.42, 0), BackgroundColor3 = dark, BorderSizePixel = 0, Parent = maskGui }, { Theme.corner(0.5, true) })
	make("UIGradient", { Rotation = 270, Transparency = Theme.ns({ 0, 0 }, { 0.7, 0.2 }, { 1, 1 }), Parent = nose })
	-- إطار عدسة دائري
	for _, x in ipairs({ 0.27, 0.73 }) do
		local ring = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(x, 0.46), Size = UDim2.fromScale(0.62, 1.05), BackgroundTransparency = 1, Parent = maskGui })
		Theme.corner(0.5, true).Parent = ring
		Theme.stroke(dark, 60, 0.15).Parent = ring
	end
	-- ضباب التنفس
	fogFrame = make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.new(1, 0, 0.45, 0), BackgroundColor3 = Color3.fromRGB(200, 220, 210), BackgroundTransparency = 1, BorderSizePixel = 0, Parent = maskGui })
	make("UIGradient", { Rotation = 270, Transparency = Theme.ns({ 0, 0.3 }, { 1, 1 }), Parent = fogFrame })
	maskFilterLabel = label({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -118), Size = UDim2.fromOffset(300, 18), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 14, TextColor3 = C.PhosphorDim, Parent = maskGui })
end

---------------------------------------------------------------------
-- عرض لوحة حسب الأداة
---------------------------------------------------------------------
function ToolPanels.Show(slotId)
	current = slotId
	for id, panel in pairs(panels) do
		panel.Visible = (id == slotId)
	end
end

function ToolPanels.Init(playerGui)
	gui = Theme.screenGui("ToolPanels", 7, playerGui)
	panels.GasDetector = buildGasDetector(gui)
	panels.TDR = buildTDR(gui)
	panels.LOTO = buildLOTO(gui)
	panels.Flashlight = buildFlashHint(gui)
	buildMaskOverlay(playerGui)
	for _, panel in pairs(panels) do
		Device.Attach(panel)
		if Device.IsTouch() then
			-- يسار عمود أزرار اللمس
			panel.Position = UDim2.new(1, -110, 1, -130)
		end
	end
	maskFilterLabel.Text = ""

	local G = Config.Gas
	local beepAcc, ledOn, breathAcc, uiAcc = 0, false, 0, 0
	local tdrNoiseSeed = 0

	RunService.RenderStepped:Connect(function(dt)
		local ppm = player:GetAttribute("GasPPM") or 0
		local saturated = ppm >= G.OlfactoryParalysisPPM

		-- الصفير: يعمل دائماً (الجهاز على الحزام) — ويتوقف عند التشبع (الخدعة)
		local interval = nil
		if not saturated then
			if ppm >= G.DangerPPM then
				interval = 0.28
			elseif ppm >= G.WarningPPM then
				interval = 0.9
			end
		end
		beepAcc += dt
		if interval and beepAcc >= interval then
			beepAcc = 0
			ledOn = not ledOn
			SoundLib.play("Ping", { Volume = 0.35, PlaybackSpeed = ppm >= G.DangerPPM and 1.9 or 1.5 })
		elseif not interval then
			ledOn = false
		end

		uiAcc += dt
		if uiAcc >= 0.08 then
			uiAcc = 0
			-- كاشف الغاز
			if current == "GasDetector" then
				if saturated then
					ppmLabel.Text = (math.floor(os.clock() * 2) % 2 == 0) and "OR" or "---"
					satLabel.Text = "SENSOR SAT."
					gasStatus.Text = "· · ·"
					gasBarFill.Size = UDim2.fromScale(1, 1)
				else
					ppmLabel.Text = tostring(ppm)
					satLabel.Text = ""
					gasBarFill.Size = UDim2.fromScale(math.clamp(ppm / 200, 0, 1), 1)
					if ppm >= G.DangerPPM then
						gasStatus.Text = "!! DANGER !!"
					elseif ppm >= G.WarningPPM then
						gasStatus.Text = "WARNING"
					else
						gasStatus.Text = "SAFE"
					end
				end
				alarmLed.BackgroundColor3 = ledOn and Color3.fromRGB(255, 40, 30) or Color3.fromRGB(80, 10, 10)
			end

			-- TDR
			if current == "TDR" then
				local char = player.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				local cable = hrp and nearestCable(hrp.Position)
				tdrNoiseSeed += 1
				local spikeIndex = nil
				if cable then
					local maxRange = cable:GetAttribute("MaxRange") or 100
					local fault = cable:GetAttribute("FaultDistance") or 50
					spikeIndex = math.clamp(math.floor(fault / maxRange * TDR_POINTS + 0.5), 4, TDR_POINTS)
					tdrInfo.Text = string.format("FAULT @ %.1f m   |   المسافة إلى العطل", fault)
					tdrInfo.TextColor3 = C.Amber
					tdrCable.Text = "الكابل: " .. (cable:GetAttribute("CableName") or cable.Name)
				else
					tdrInfo.Text = "NO SIGNAL — لا يوجد كابل قريب"
					tdrInfo.TextColor3 = C.PhosphorDim
					tdrCable.Text = "يلزم الاقتراب من مسار كابل لقياس الانعكاس"
				end
				for i, dot in ipairs(tdrDots) do
					local y = 0.72 + (math.random() - 0.5) * 0.03
					if i <= 3 then
						y = 0.72 - (4 - i) * 0.12 -- نبضة الإطلاق
					end
					if spikeIndex then
						local d = math.abs(i - spikeIndex)
						if d <= 2 then
							y = 0.72 - (3 - d) * 0.17
						end
						if i > spikeIndex + 2 then
							y = 0.78 + (math.random() - 0.5) * 0.08
						end
					end
					dot.Position = UDim2.new((i - 0.5) / TDR_POINTS, 0, y, 0)
				end
			end

			-- تلميح الكشاف
			if current == "Flashlight" then
				local on = player:GetAttribute("Flashlight")
				local s = panels.Flashlight:FindFirstChild("State")
				s.Text = on and "☼ الكشاف: يعمل" or "· الكشاف: مطفأ"
				s.TextColor3 = on and C.Phosphor or C.Amber
			end
		end

		-- طبقة القناع
		local maskOn = player:GetAttribute("MaskOn") == true
		maskGui.Enabled = maskOn
		if maskOn then
			breathAcc += dt
			local cycle = 3.6
			local phase = (breathAcc % cycle) / cycle
			fogFrame.BackgroundTransparency = 1 - math.max(0, math.sin(phase * math.pi * 2)) * 0.28
			if breathAcc >= cycle then
				breathAcc = 0
				SoundLib.play("Swoosh", { Volume = 0.22, PlaybackSpeed = 0.45, Effects = { Equalizer = { Low = 4, Mid = 0, High = -18 } } })
			end
			local filter = player:GetAttribute("MaskFilter") or 0
			maskFilterLabel.Text = string.format("فلتر القناع: %d%%", math.floor(filter))
			maskFilterLabel.TextColor3 = filter < 25 and C.Danger or C.PhosphorDim
		end
	end)
end

return ToolPanels
