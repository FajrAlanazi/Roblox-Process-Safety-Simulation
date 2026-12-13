--[[
	المكان: StarterPlayer > StarterPlayerScripts > ClientModules > QuestClient   (ModuleScript)
	جانب الكلاينت للمهام:
	- كونسول مختبر XRF (المهمة 3): شاشة طرفية قديمة تكذب دائماً بـ STATUS: SAFE.
	  لا يوجد عدّاد — على الفريق أن يعدّ 8 ثوانٍ بنفسه.
	- مؤثرات المهام: اهتزاز الكاميرا، وميض، الزحف تحت الستارة، رنين سماعة الطوارئ.
	- تفعيل زر النهاية السرية محلياً عندما تصل الهلوسة 100%.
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
local Device = require(script.Parent:WaitForChild("Device"))

local make, label = Theme.make, Theme.label
local C = Theme.Colors

local QuestClient = {}
local player = Players.LocalPlayer
local hooks, deps = {}, {}
local fxGui, flashFrame
local xrfGui, xrfPanel, xrfLog, xrfProgress, xrfStatus, xrfBig
local xrfOpen = false
local busy = false
local shakeUntil, shakeStrength = 0, 0

---------------------------------------------------------------------
-- مؤثرات
---------------------------------------------------------------------
local function flash(color, duration)
	flashFrame.BackgroundColor3 = color or C.White
	flashFrame.BackgroundTransparency = 0.15
	TweenService:Create(flashFrame, TweenInfo.new(duration or 0.4), { BackgroundTransparency = 1 }):Play()
end
QuestClient.Flash = flash

function QuestClient.Blackout(duration)
	flashFrame.BackgroundColor3 = C.Black
	flashFrame.BackgroundTransparency = 0
	task.delay(duration or 1, function()
		TweenService:Create(flashFrame, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
	end)
end

local function crawl(duration)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	flashFrame.BackgroundColor3 = C.Black
	TweenService:Create(flashFrame, TweenInfo.new(0.35), { BackgroundTransparency = 0 }):Play()
	SoundLib.play("Swoosh", { Volume = 0.5, PlaybackSpeed = 0.5, Effects = { Equalizer = { Low = 6, Mid = 0, High = -20 } } })
	task.wait(0.4)
	if hum then
		hum.CameraOffset = Vector3.new(0, -2.2, 0)
	end
	TweenService:Create(flashFrame, TweenInfo.new(0.4), { BackgroundTransparency = 0.55 }):Play()
	task.wait((duration or 1.6) - 0.8)
	TweenService:Create(flashFrame, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
	if hum then
		TweenService:Create(hum, TweenInfo.new(0.8), { CameraOffset = Vector3.zero }):Play()
	end
end

---------------------------------------------------------------------
-- كونسول XRF
---------------------------------------------------------------------
local function log(text, color)
	local l = label({
		Text = text,
		Size = UDim2.new(1, -8, 0, 20),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextSize = 16,
		Font = Theme.Fonts.Mono,
		TextColor3 = color or C.Phosphor,
		LayoutOrder = math.floor(os.clock() * 1000),
		Parent = xrfLog,
	})
	local lines = {}
	for _, ch in ipairs(xrfLog:GetChildren()) do
		if ch:IsA("TextLabel") then
			table.insert(lines, ch)
		end
	end
	if #lines > 11 then
		table.sort(lines, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		lines[1]:Destroy()
	end
	return l
end

local function applyState(st)
	if not st then
		return
	end
	xrfStatus.Text = "STATUS: " .. (st.Status or "SAFE")
	xrfProgress.Text = string.format("SEQUENCE %d/%d    FAULTS: %d", st.Progress or 0, st.Total or 6, st.Malfunctions or 0)
end

local function sendCommand(cmd)
	if busy then
		return
	end
	busy = true
	log("> " .. cmd.Text, C.White)
	SoundLib.play("Click", { Volume = 0.4, PlaybackSpeed = 1.6 })
	local ok, res = pcall(function()
		return Remotes.Func("XRFCommand"):InvokeServer(cmd.Id)
	end)
	busy = false
	if not ok or type(res) ~= "table" then
		log("  LINK ERROR", C.Danger)
		return
	end
	applyState(res.State)
	if res.malfunction then
		log("  MALFUNCTION 54", C.Danger)
		log("  TREATMENT PAUSE — STATUS: SAFE", C.Phosphor) -- الكذبة
		xrfBig.Visible = true
		xrfBig.TextTransparency = 0
		TweenService:Create(xrfBig, TweenInfo.new(2.5), { TextTransparency = 1 }):Play()
		task.delay(2.6, function()
			xrfBig.Visible = false
		end)
		if deps.CRT then
			deps.CRT.Glitch(0.6, 1.4)
		end
		SoundLib.play("Ping", { Volume = 0.6, PlaybackSpeed = 0.4, Effects = { Distortion = 0.8 } })
	else
		log("  " .. (res.msg or "OK"), res.ok and C.Phosphor or C.Amber)
		if res.State and res.State.Done then
			log("  SOURCE RETRACTED — STATUS: SAFE", C.Phosphor)
			task.delay(2, QuestClient.CloseXRF)
		end
	end
end

local function buildXRF(playerGui)
	xrfGui = Theme.screenGui("XRFConsole", 25, playerGui)
	xrfGui.Enabled = false
	make("Frame", { BackgroundColor3 = C.Black, BackgroundTransparency = 0.35, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Active = true, Parent = xrfGui })
	-- هيكل الشاشة البيج القديمة
	local casing = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(880, 620),
		BackgroundColor3 = Color3.fromRGB(190, 182, 160),
		BorderSizePixel = 0,
		Parent = xrfGui,
	}, {
		Theme.corner(18),
		Theme.stroke(Color3.fromRGB(90, 85, 70), 3, 0),
		make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(215, 208, 186), Color3.fromRGB(150, 142, 120)) }),
	})
	Device.Attach(casing)
	xrfPanel = make("Frame", {
		Position = UDim2.fromOffset(30, 26),
		Size = UDim2.new(1, -60, 1, -130),
		BackgroundColor3 = Color3.fromRGB(4, 14, 7),
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = casing,
	}, { Theme.corner(14), Theme.stroke(Color3.fromRGB(30, 30, 25), 6, 0) })
	for y = 0, 1, 0.01 do
		make("Frame", { BackgroundColor3 = C.Black, BackgroundTransparency = 0.75, BorderSizePixel = 0, Position = UDim2.fromScale(0, y), Size = UDim2.new(1, 0, 0, 1), ZIndex = 5, Parent = xrfPanel })
	end
	label({ Text = "XRF-CTRL v2.3  (C) 1998 NORTHLAB SYSTEMS", Position = UDim2.fromOffset(16, 10), Size = UDim2.new(1, -32, 0, 20), TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, Parent = xrfPanel })
	xrfStatus = label({ Text = "STATUS: SAFE", Position = UDim2.fromOffset(16, 34), Size = UDim2.new(0.5, 0, 0, 32), TextSize = 30, TextXAlignment = Enum.TextXAlignment.Left, Parent = xrfPanel })
	xrfProgress = label({ Text = "", Position = UDim2.new(0.5, 0, 0, 40), Size = UDim2.new(0.5, -16, 0, 22), TextSize = 16, TextColor3 = C.PhosphorDim, Parent = xrfPanel })
	Theme.rule(xrfPanel, 72).Position = UDim2.fromOffset(16, 72)
	xrfLog = make("Frame", { Position = UDim2.fromOffset(16, 80), Size = UDim2.new(0.55, -16, 1, -90), BackgroundTransparency = 1, Parent = xrfPanel })
	make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2), Parent = xrfLog })
	-- الأوامر
	local cmds = make("Frame", { Position = UDim2.new(0.56, 0, 0, 80), Size = UDim2.new(0.44, -16, 1, -90), BackgroundTransparency = 1, Parent = xrfPanel })
	make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6), Parent = cmds })
	for k, cmd in ipairs(Config.Quests.XRF.Commands) do
		local b = Theme.button({
			Size = UDim2.new(1, 0, 0, 52),
			BackgroundColor3 = Color3.fromRGB(8, 30, 14),
			Text = "",
			LayoutOrder = k,
			Parent = cmds,
		}, { Theme.corner(3), Theme.stroke(C.PhosphorDim, 1, 0.2) })
		label({ Text = string.format("[%d] %s", k, cmd.Text), Position = UDim2.fromOffset(8, 4), Size = UDim2.new(1, -16, 0, 22), TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left, Parent = b })
		label({ Text = cmd.Ar, Position = UDim2.fromOffset(8, 26), Size = UDim2.new(1, -16, 0, 20), TextSize = 14, TextColor3 = C.PhosphorDim, Font = Theme.Fonts.UI, Parent = b })
		b.Activated:Connect(function()
			task.spawn(sendCommand, cmd)
		end)
	end
	xrfBig = label({ Text = "MALFUNCTION 54", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 0.3), TextSize = 64, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.Danger, Visible = false, ZIndex = 6, Parent = xrfPanel })
	-- أسفل الهيكل
	label({ Text = "NORTHLAB", Position = UDim2.new(0, 36, 1, -88), Size = UDim2.fromOffset(200, 24), TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(70, 65, 55), Font = Theme.Fonts.UIBold, Parent = casing })
	local close = Theme.button({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -30, 1, -22), Size = UDim2.fromOffset(200, 48), Text = Device.IsMobile() and "إغلاق الكونسول" or "إغلاق الكونسول [Q]", TextSize = 17, Font = Theme.Fonts.UIBold, TextColor3 = C.Ink, BackgroundColor3 = Color3.fromRGB(170, 160, 135), Modal = true, Parent = casing }, { Theme.corner(5), Theme.stroke(Color3.fromRGB(90, 85, 70), 2, 0) })
	close.Activated:Connect(function()
		QuestClient.CloseXRF()
	end)
	label({ Text = "⚠ لا يوجد عدّاد على الشاشة — عُدّوا بأنفسكم", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 36, 1, -30), Size = UDim2.fromOffset(420, 22), TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(110, 40, 30), Font = Theme.Fonts.UI, Parent = casing })
end

function QuestClient.OpenXRF(st)
	if xrfOpen then
		return
	end
	xrfOpen = true
	xrfGui.Enabled = true
	for _, ch in ipairs(xrfLog:GetChildren()) do
		if ch:IsA("TextLabel") then
			ch:Destroy()
		end
	end
	log("BOOT OK. INTERLOCKS: SOFTWARE")
	log("READY FOR COMMAND")
	applyState(st)
	SoundLib.play("Ping", { Volume = 0.3, PlaybackSpeed = 2 })
	if hooks.OnOpen then
		hooks.OnOpen()
	end
end

function QuestClient.CloseXRF()
	if not xrfOpen then
		return
	end
	xrfOpen = false
	xrfGui.Enabled = false
	if hooks.OnClose then
		hooks.OnClose()
	end
end

function QuestClient.IsXRFOpen()
	return xrfOpen
end

---------------------------------------------------------------------
-- النهاية السرية: تفعيل الزر محلياً
---------------------------------------------------------------------
local function updateSecretPrompt()
	local facility = workspace:FindFirstChild("Facility")
	local rooms = facility and facility:FindFirstChild("Rooms")
	local ctl = rooms and rooms:FindFirstChild("ControlRoom")
	local chair = ctl and ctl:FindFirstChild("ChiefChair")
	local prompt = chair and chair:FindFirstChild("SecretChairPrompt")
	if prompt then
		local h = player:GetAttribute("Hallucination") or 0
		prompt.Enabled = h >= Config.Endings.SecretHallucination and ReplicatedStorage:GetAttribute("GameState") == "Shift"
	end
end

---------------------------------------------------------------------
-- Init
---------------------------------------------------------------------
function QuestClient.Init(playerGui, h, d)
	hooks = h or {}
	deps = d or {}
	fxGui = Theme.screenGui("QuestFX", 92, playerGui)
	flashFrame = make("Frame", { BackgroundColor3 = C.White, BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Parent = fxGui })
	buildXRF(playerGui)

	Remotes.Event("OpenXRF").OnClientEvent:Connect(QuestClient.OpenXRF)
	Remotes.Event("QuestEvent").OnClientEvent:Connect(function(name, payload)
		payload = payload or {}
		if name == "Shake" then
			shakeUntil = os.clock() + (payload.Duration or 0.6)
			shakeStrength = payload.Strength or 0.5
			SoundLib.play("Rumble", { Volume = 0.5 * shakeStrength, PlaybackSpeed = 0.4, Effects = { Distortion = 0.3 } })
		elseif name == "Flash" then
			flash(payload.Color, payload.Duration)
		elseif name == "Crawl" then
			task.spawn(crawl, payload.Duration)
		elseif name == "PAChime" then
			if payload.Position then
				for k = 1, 3 do
					task.delay(k * 0.35, function()
						SoundLib.playAt("Ping", payload.Position, { Volume = 0.8, PlaybackSpeed = 0.9 - k * 0.1, RollOffMaxDistance = 80, Effects = { Distortion = 0.5, Reverb = 6 } })
					end)
				end
			end
		end
	end)

	-- اهتزاز الكاميرا
	RunService:BindToRenderStep("QuestShake", Enum.RenderPriority.Camera.Value + 2, function()
		if os.clock() < shakeUntil then
			local cam = workspace.CurrentCamera
			local s = shakeStrength * 0.15
			cam.CFrame = cam.CFrame * CFrame.Angles((math.random() - 0.5) * s, (math.random() - 0.5) * s, 0)
		end
	end)

	task.spawn(function()
		while true do
			task.wait(0.5)
			updateSecretPrompt()
		end
	end)
end

return QuestClient
