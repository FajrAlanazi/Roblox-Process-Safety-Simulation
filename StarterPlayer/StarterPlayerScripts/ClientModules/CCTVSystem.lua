--[[
	المكان: StarterPlayer > StarterPlayerScripts > ClientModules > CCTVSystem   (ModuleScript)
	شاشة كاميرات المراقبة: إطار شاشة قديمة + اسم الكاميرا + REC وامض + تاريخ الحادثة
	+ أسهم التنقل + قائمة الإبلاغ عن الشذوذ (4 أنواع) + تشويش عند التبديل.
	الكاميرا الحقيقية للعبة تنتقل لموقع كاميرا المراقبة فتشاهد العالم الفعلي.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Theme = require(Shared:WaitForChild("Theme"))
local SoundLib = require(Shared:WaitForChild("SoundLib"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Spring = require(Shared:WaitForChild("Spring"))
local Device = require(script.Parent:WaitForChild("Device"))

local make, label = Theme.make, Theme.label
local C = Theme.Colors

local CCTV = {}
local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local hooks = {}
local deps = {}
local rng = Random.new()
local camShake = Spring.new(Vector3.new())
local nextShake = 0

local gui, screenArea, camNameLabel, camIdLabel, recLabel, timeLabel, statusLabel, staticFrame, reportMenu, sendingBar, sendingFill
local cams = {}
local index = 1
local isOpen = false
local sending = false
local savedFOV = 70
local grade
local renderBound = false
local inputConn

local BEZEL = Color3.fromRGB(26, 28, 25)

local function refreshCams()
	cams = {}
	for _, c in ipairs(CollectionService:GetTagged("CCTVCamera")) do
		if c:IsDescendantOf(workspace) then
			table.insert(cams, c)
		end
	end
	table.sort(cams, function(a, b)
		return (a:GetAttribute("CamId") or "") < (b:GetAttribute("CamId") or "")
	end)
end

local function staticBurst(duration)
	staticFrame.Visible = true
	local t0 = os.clock()
	task.spawn(function()
		while os.clock() - t0 < duration do
			for _, bar in ipairs(staticFrame:GetChildren()) do
				bar.Position = UDim2.fromScale(0, math.random())
				bar.Size = UDim2.new(1, 0, 0, math.random(2, 40))
				bar.BackgroundTransparency = math.random() * 0.6
				local g = math.random(40, 200)
				bar.BackgroundColor3 = Color3.fromRGB(g, g, g)
			end
			task.wait(0.03)
		end
		staticFrame.Visible = false
	end)
	SoundLib.play("Swoosh", { Volume = 0.35, PlaybackSpeed = 2.2, Effects = { Distortion = 0.8 } })
end

local function showCam(i)
	if #cams == 0 then
		return
	end
	index = ((i - 1) % #cams) + 1
	local c = cams[index]
	camIdLabel.Text = "CAM " .. (c:GetAttribute("CamId") or "??")
	camNameLabel.Text = (c:GetAttribute("CamName") or "") .. "  [" .. (c:GetAttribute("RoomCode") or "") .. "]"
	statusLabel.Text = ""
	staticBurst(0.25)
end

local function closeReportMenu()
	reportMenu.Visible = false
end

local function sendReport(typeDef)
	if sending or #cams == 0 then
		return
	end
	sending = true
	closeReportMenu()
	local camId = cams[index]:GetAttribute("CamId")
	statusLabel.TextColor3 = C.Amber
	statusLabel.Text = "جاري إرسال التقرير: " .. typeDef.Label .. " — CAM " .. camId
	sendingBar.Visible = true
	sendingFill.Size = UDim2.fromScale(0, 1)
	local tween = TweenService:Create(sendingFill, TweenInfo.new(Config.CCTV.SendDuration, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) })
	tween:Play()
	SoundLib.play("Click", { Volume = 0.4, PlaybackSpeed = 0.9 })
	task.wait(Config.CCTV.SendDuration)
	local ok, result = pcall(function()
		return Remotes.Func("ReportAnomaly"):InvokeServer(camId, typeDef.Id)
	end)
	sendingBar.Visible = false
	sending = false
	if not ok or typeof(result) ~= "table" then
		statusLabel.TextColor3 = C.Danger
		statusLabel.Text = "فشل الاتصال بالخادم."
		return
	end
	statusLabel.TextColor3 = result.ok and C.Phosphor or C.Danger
	statusLabel.Text = (result.ok and "✔ " or "✕ ") .. (result.msg or "")
	if result.ok then
		staticBurst(0.6)
		SoundLib.play("Ping", { Volume = 0.4, PlaybackSpeed = 1.2 })
	else
		SoundLib.play("Ping", { Volume = 0.4, PlaybackSpeed = 0.5, Effects = { Distortion = 0.6 } })
		if deps.CRT then
			deps.CRT.Glitch(0.35, 0.8)
		end
	end
end

---------------------------------------------------------------------
-- بناء الواجهة
---------------------------------------------------------------------
local function buildGui(playerGui)
	gui = Theme.screenGui("CCTV", 30, playerGui)
	gui.Enabled = false

	-- إطار الشاشة: أربع قطع سميكة حول منطقة العرض
	local function bezel(size, pos)
		return make("Frame", { BackgroundColor3 = BEZEL, BorderSizePixel = 0, Size = size, Position = pos, Parent = gui }, {
			make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(46, 48, 44), Color3.fromRGB(16, 17, 15)) }),
		})
	end
	bezel(UDim2.new(1, 0, 0.06, 0), UDim2.fromScale(0, 0))
	local bottom = bezel(UDim2.new(1, 0, 0.17, 0), UDim2.fromScale(0, 0.83))
	bezel(UDim2.new(0.05, 0, 0.77, 0), UDim2.fromScale(0, 0.06))
	bezel(UDim2.new(0.05, 0, 0.77, 0), UDim2.fromScale(0.95, 0.06))

	screenArea = make("Frame", {
		Name = "Screen",
		BackgroundTransparency = 1,
		Position = UDim2.fromScale(0.05, 0.06),
		Size = UDim2.fromScale(0.9, 0.77),
		Parent = gui,
	}, { Theme.corner(18) })
	Theme.stroke(Color3.fromRGB(8, 8, 8), 10, 0).Parent = screenArea

	-- خطوط مسح أكثف داخل الشاشة
	for y = 0, 1, 0.012 do
		make("Frame", { BackgroundColor3 = C.Black, BackgroundTransparency = 0.82, BorderSizePixel = 0, Position = UDim2.fromScale(0, y), Size = UDim2.new(1, 0, 0, 2), Parent = screenArea })
	end
	-- زوايا التصويب
	local function corner(ax, ay)
		local f = make("Frame", { AnchorPoint = Vector2.new(ax, ay), Position = UDim2.new(ax, ax == 0 and 24 or -24, ay, ay == 0 and 24 or -24), Size = UDim2.fromOffset(40, 40), BackgroundTransparency = 1, Parent = screenArea })
		make("Frame", { Size = UDim2.new(1, 0, 0, 3), Position = UDim2.fromScale(0, ay), AnchorPoint = Vector2.new(0, ay), BackgroundColor3 = C.White, BackgroundTransparency = 0.3, BorderSizePixel = 0, Parent = f })
		make("Frame", { Size = UDim2.new(0, 3, 1, 0), Position = UDim2.fromScale(ax, 0), AnchorPoint = Vector2.new(ax, 0), BackgroundColor3 = C.White, BackgroundTransparency = 0.3, BorderSizePixel = 0, Parent = f })
	end
	corner(0, 0)
	corner(1, 0)
	corner(0, 1)
	corner(1, 1)

	camIdLabel = label({ Position = UDim2.fromOffset(78, 30), Size = UDim2.fromOffset(200, 30), TextSize = 30, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.White, Font = Theme.Fonts.Mono, TextStrokeTransparency = 0.5, Parent = screenArea })
	camNameLabel = label({ Position = UDim2.fromOffset(78, 62), Size = UDim2.new(0.6, 0, 0, 22), TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.White, Font = Theme.Fonts.UI, TextStrokeTransparency = 0.5, Parent = screenArea })
	recLabel = label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -78, 0, 30), Size = UDim2.fromOffset(120, 30), Text = "● REC", TextSize = 26, TextColor3 = Color3.fromRGB(255, 40, 40), Font = Theme.Fonts.Mono, TextStrokeTransparency = 0.6, Parent = screenArea })
	timeLabel = label({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -78, 0, 62), Size = UDim2.fromOffset(300, 22), TextSize = 18, TextColor3 = C.White, Font = Theme.Fonts.Mono, TextStrokeTransparency = 0.5, Parent = screenArea })
	statusLabel = label({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -30), Size = UDim2.new(0.8, 0, 0, 24), TextSize = 18, TextXAlignment = Enum.TextXAlignment.Center, Font = Theme.Fonts.UIBold, TextStrokeTransparency = 0.4, Parent = screenArea })

	-- تصغير نصوص الشاشة على الجوال
	if Device.IsCompact() then
		for _, l in ipairs({ camIdLabel, camNameLabel, recLabel, timeLabel, statusLabel }) do
			l.TextSize = math.floor(l.TextSize * 0.65)
			l.Position = UDim2.new(l.Position.X.Scale, math.floor(l.Position.X.Offset * 0.5), l.Position.Y.Scale, math.floor(l.Position.Y.Offset * 0.6))
		end
	end

	sendingBar = make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -62), Size = UDim2.fromOffset(360, 10), BackgroundColor3 = C.Black, BackgroundTransparency = 0.3, BorderSizePixel = 0, Visible = false, Parent = screenArea }, { Theme.stroke(C.Amber, 1, 0) })
	sendingFill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.Amber, BorderSizePixel = 0, Parent = sendingBar })

	staticFrame = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ClipsDescendants = true, Visible = false, ZIndex = 5, Parent = screenArea })
	for _ = 1, 26 do
		make("Frame", { BackgroundColor3 = C.White, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 6), ZIndex = 5, Parent = staticFrame })
	end

	-- لوحة التحكم السفلية
	label({ Text = "NORTHGUARD CCTV — MODEL 9", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0.05, 0, 0.5, 0), Size = UDim2.fromOffset(300, 20), TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(140, 145, 135), Parent = bottom })

	local controls = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(620, 56), BackgroundTransparency = 1, Parent = bottom })
	Theme.list(Enum.FillDirection.Horizontal, 12, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center).Parent = controls
	Device.Attach(controls, Device.IsTouch() and 1.1 or 1)

	local function ctrlButton(text, width, order, color, modal)
		local b = Theme.button({ Size = UDim2.fromOffset(width, 50), Text = text, TextSize = 18, Font = Theme.Fonts.UIBold, TextColor3 = color or C.Phosphor, BackgroundColor3 = Color3.fromRGB(14, 16, 13), LayoutOrder = order, Modal = modal == true, Parent = controls }, {
			Theme.corner(4),
			Theme.stroke(color or C.PhosphorDim, 1.5, 0.1),
		})
		return b
	end
	local touch = Device.IsMobile()
	local prev = ctrlButton(touch and "◄" or "◄  [A]", 110, 1)
	local report = ctrlButton(touch and "⚠ إبلاغ عن شذوذ" or "⚠ إبلاغ عن شذوذ  [R]", 230, 2, C.Amber)
	local nextB = ctrlButton(touch and "►" or "[D]  ►", 110, 3)
	local exit = ctrlButton(touch and "خروج" or "خروج [Q]", 120, 4, C.Danger, true)
	prev.MouseButton1Click:Connect(function()
		showCam(index - 1)
	end)
	nextB.MouseButton1Click:Connect(function()
		showCam(index + 1)
	end)
	report.MouseButton1Click:Connect(function()
		reportMenu.Visible = not reportMenu.Visible
	end)
	exit.MouseButton1Click:Connect(function()
		CCTV.Close()
	end)

	-- قائمة الإبلاغ
	reportMenu = Theme.panel({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.82, -10), Size = UDim2.fromOffset(380, 0), AutomaticSize = Enum.AutomaticSize.Y, Visible = false, Parent = gui })
	Theme.padding(12, 14, 12, 14).Parent = reportMenu
	Device.Attach(reportMenu, Device.IsTouch() and 1.1 or 1)
	Theme.list(Enum.FillDirection.Vertical, 6).Parent = reportMenu
	label({ Text = "CONTEXT REPORT", Size = UDim2.new(1, 0, 0, 18), TextSize = 13, Font = Theme.Fonts.Mono, TextColor3 = Color3.fromRGB(140, 145, 135), LayoutOrder = -1, Parent = reportMenu })
	label({ Text = "نوع الشذوذ المرصود:", Size = UDim2.new(1, 0, 0, 22), TextSize = 17, Font = Theme.Fonts.UIBold, TextColor3 = C.Amber, LayoutOrder = 0, Parent = reportMenu })
	for i, t in ipairs(Config.CCTV.Types) do
		local b = Theme.button({ Size = UDim2.new(1, 0, 0, 40), Text = i .. "  —  " .. t.Label, TextSize = 17, Font = Theme.Fonts.UI, BackgroundColor3 = C.PanelLight, LayoutOrder = i, Parent = reportMenu }, {
			Theme.corner(3),
			Theme.stroke(C.PhosphorDim, 1, 0.3),
		})
		b.MouseButton1Click:Connect(function()
			task.spawn(sendReport, t)
		end)
	end
	local cancel = Theme.button({ Size = UDim2.new(1, 0, 0, 32), Text = "إلغاء", TextSize = 15, TextColor3 = C.PhosphorDim, BackgroundTransparency = 1, LayoutOrder = 99, Parent = reportMenu })
	cancel.MouseButton1Click:Connect(closeReportMenu)
end

---------------------------------------------------------------------
-- فتح / إغلاق
---------------------------------------------------------------------
function CCTV.Open()
	if isOpen then
		return
	end
	refreshCams()
	if #cams == 0 then
		if deps.HUD then
			deps.HUD.Notify("لا توجد كاميرات متصلة.", "warn")
		end
		return
	end
	isOpen = true
	if hooks.OnOpen then
		hooks.OnOpen()
	end
	Remotes.Event("CCTVState"):FireServer(true)
	camera = workspace.CurrentCamera
	savedFOV = camera.FieldOfView
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 74
	grade.Enabled = true
	if deps.CRT then
		deps.CRT.SetExtra(0.25)
	end
	gui.Enabled = true
	reportMenu.Visible = false
	statusLabel.Text = ""
	showCam(index)
	SoundLib.play("Click", { Volume = 0.5, PlaybackSpeed = 0.6 })

	if not renderBound then
		renderBound = true
		camShake.pos, camShake.vel, camShake.target = Vector3.new(), Vector3.new(), Vector3.new()
		nextShake = os.clock() + rng:NextNumber(1, 2.5)
		RunService:BindToRenderStep("CCTVCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
			local c = cams[index]
			if c and c.Parent then
				local t = os.clock()
				-- اهتزاز نابضي ناعم (كاميرا مراقبة غير مثبّتة تماماً)
				if t >= nextShake then
					nextShake = t + rng:NextNumber(1.2, 3)
					camShake:Shove(Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1) * 0.6, 0) * 0.09)
				end
				local shake = camShake:Update(dt, 6, 0.55)
				camera.CFrame = c.CFrame * CFrame.new(0, 0, -1.1) * CFrame.Angles(math.sin(t * 0.3) * 0.01 + shake.Y, math.sin(t * 0.17) * 0.06 + shake.X, 0)
			end
			recLabel.Visible = math.floor(os.clock() * 1.6) % 2 == 0
			-- تاريخ الكارثة مع وقت يتقدّم
			local secs = math.floor(os.clock()) % 86400
			timeLabel.Text = string.format("%s  %02d:%02d:%02d", Config.DisasterDate, 3 + math.floor(secs / 3600) % 21, math.floor(secs / 60) % 60, secs % 60)
		end)
	end

	inputConn = UserInputService.InputBegan:Connect(function(input, gp)
		if gp or sending then
			return
		end
		local kc = input.KeyCode
		if kc == Enum.KeyCode.A or kc == Enum.KeyCode.Left then
			showCam(index - 1)
		elseif kc == Enum.KeyCode.D or kc == Enum.KeyCode.Right then
			showCam(index + 1)
		elseif kc == Enum.KeyCode.R then
			reportMenu.Visible = not reportMenu.Visible
		elseif kc == Config.Keys.CloseUI then
			CCTV.Close()
		elseif reportMenu.Visible then
			local map = { [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3, [Enum.KeyCode.Four] = 4 }
			local n = map[kc]
			if n and Config.CCTV.Types[n] then
				task.spawn(sendReport, Config.CCTV.Types[n])
			end
		end
	end)
end

function CCTV.Close()
	if not isOpen then
		return
	end
	isOpen = false
	if renderBound then
		RunService:UnbindFromRenderStep("CCTVCamera")
		renderBound = false
	end
	if inputConn then
		inputConn:Disconnect()
		inputConn = nil
	end
	gui.Enabled = false
	grade.Enabled = false
	if deps.CRT then
		deps.CRT.SetExtra(0)
	end
	camera.FieldOfView = savedFOV
	camera.CameraType = Enum.CameraType.Custom
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		camera.CameraSubject = hum
	end
	Remotes.Event("CCTVState"):FireServer(false)
	SoundLib.play("Click", { Volume = 0.4, PlaybackSpeed = 0.5 })
	if hooks.OnClose then
		hooks.OnClose()
	end
end

function CCTV.IsOpen()
	return isOpen
end

function CCTV.Init(playerGui, h, dependencies)
	hooks = h or {}
	deps = dependencies or {}
	grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "CCTVGrade"
	grade.Saturation = -0.8
	grade.Contrast = 0.45
	grade.Brightness = 0.04
	grade.TintColor = Color3.fromRGB(190, 215, 235)
	grade.Enabled = false
	grade.Parent = game:GetService("Lighting")
	buildGui(playerGui)
	Remotes.Event("OpenCCTV").OnClientEvent:Connect(CCTV.Open)
	player.CharacterAdded:Connect(function()
		if isOpen then
			CCTV.Close()
		end
	end)
end

return CCTV
