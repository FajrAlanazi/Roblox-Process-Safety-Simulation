--[[
	المكان: StarterPlayer > StarterPlayerScripts > ClientModules > MimicHallucinationClient   (ModuleScript)
	جانب الكلاينت للقرين:
	- يخفي محلياً أي قرين غير مخصص لك.
	- سلوكيات (كلها محلية، بدون أي Asset خارجي — تحريك المفاصل Motor6D برمجياً):
	    Mirror  : يقلّد حركتك ومشيك وأنيميشن شخصيتك بتأخير 1.5 ث (خلف الزجاج / آخر الممر)
	    Point   : يؤشر بيده على صمام/لوحة خاطئة ويلوّح لك تقترب
	    MaskOff : يرفع يديه ويخلع "قناع الغاز" أمامك وسط التسرب ثم يتنفس بعمق
	- الاقتراب جداً: يميل رأسه بزاوية غريبة → يتلاشى لدخان أسود + تشويش خفيف بالشاشة.
	- الكشاف عليه: نفس التلاشي + نقص في الهلوسة.
	- الكلام: رسالة في الشات باسمه + فقاعة فوق رأسه + تشويش لاسلكي وطقطقة (بدون أنين).
	  النطق (إن توفر AudioTextToSpeech) يمر بفلتر لاسلكي، ومع المايك يُعاد صوت الزميل بتأخير وتشويه خفيف.
	- رسائل وهمية من زملائك (قرين النفس عندهم) تظهر في الشات وفقاعة فوق رؤوسهم.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local SoundLib = require(Shared:WaitForChild("SoundLib"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local MimicClient = {}
local player = Players.LocalPlayer
local deps = {}
local MC = Config.Mimic
local mine = {} -- [model] = entry
local GROUP = "Mimic"
local listenerReady = false

-- سجل حركة اللاعب (للتقليد المتأخر)
local history = {} -- { {t, cf, anims} }
local HISTORY_SECONDS = 4

---------------------------------------------------------------------
-- أدوات
---------------------------------------------------------------------
local function try(fn)
	local ok, res = pcall(fn)
	if ok then
		return res
	end
	return nil
end

local function setProp(inst, prop, value)
	pcall(function()
		inst[prop] = value
	end)
end

local function wire(source, target)
	return try(function()
		local w = Instance.new("Wire")
		w.SourceInstance = source
		w.TargetInstance = target
		w.Parent = target
		return w
	end)
end

local function findMotor(model, names)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Motor6D") then
			for _, n in ipairs(names) do
				if d.Name == n then
					return d
				end
			end
		end
	end
	return nil
end

local function generalChannel()
	local channels = TextChatService:FindFirstChild("TextChannels")
	return channels and channels:FindFirstChild("RBXGeneral")
end

local function escapeRich(s)
	return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function chatLine(name, text, color)
	local ch = generalChannel()
	if ch then
		pcall(function()
			ch:DisplaySystemMessage(string.format('<font color="#%s">%s:</font> %s', color or "E6C27A", escapeRich(name), escapeRich(text)))
		end)
	end
end

---------------------------------------------------------------------
-- الصوت: تشويش لاسلكي + طقطقة + (اختياري) TTS وصوت الزميل
---------------------------------------------------------------------
local function ensureListener()
	if listenerReady then
		return true
	end
	local ok = pcall(function()
		local cam = workspace.CurrentCamera
		local listener = Instance.new("AudioListener")
		listener.Name = "MimicListener"
		listener.AudioInteractionGroup = GROUP
		listener.Parent = cam
		local out = Instance.new("AudioDeviceOutput")
		out.Name = "MimicOutput"
		out.Parent = cam
		local w = Instance.new("Wire")
		w.SourceInstance = listener
		w.TargetInstance = out
		w.Parent = out
	end)
	listenerReady = ok
	return ok
end

-- فلتر "لاسلكي": تمرير نطاق ضيق + تشويش خفيف → إلى رأس القرين ثلاثي الأبعاد
local function buildRadioChain(entry)
	local head = entry.Model:FindFirstChild("Head")
	if not head or not ensureListener() then
		return nil
	end
	return try(function()
		local emitter = Instance.new("AudioEmitter")
		emitter.Name = "MimicThroat"
		emitter.AudioInteractionGroup = GROUP
		emitter.Parent = head
		local band = Instance.new("AudioFilter")
		setProp(band, "FilterType", Enum.AudioFilterType.Bandpass)
		setProp(band, "Frequency", 1800)
		setProp(band, "Q", 1.3)
		band.Parent = head
		local dist = Instance.new("AudioDistortion")
		setProp(dist, "Level", 0.35) -- تشويه خفيف
		dist.Parent = head
		wire(band, dist)
		wire(dist, emitter)
		return { Input = band, Head = head }
	end)
end

local function attachVoice(entry, sourceUserId)
	if entry.VoiceWired or not entry.Chain then
		return
	end
	local source = Players:GetPlayerByUserId(sourceUserId)
	if not source or source == player then
		return
	end
	local input = source:FindFirstChildOfClass("AudioDeviceInput")
	if not input then
		return
	end
	entry.VoiceWired = try(function()
		local echo = Instance.new("AudioEcho")
		setProp(echo, "DelayTime", MC.VoiceEchoDelay)
		setProp(echo, "Feedback", 0.2)
		setProp(echo, "WetLevel", 0)
		setProp(echo, "DryLevel", -80) -- النسخة المتأخرة فقط
		echo.Parent = entry.Chain.Head
		wire(input, echo)
		wire(echo, entry.Chain.Input)
		return true
	end) == true
end

local function radioStatic(head, duration)
	if not head then
		return
	end
	-- طقطقة فتح القناة
	SoundLib.new("Click", { Parent = head, Volume = 0.9, PlaybackSpeed = 0.75, RollOffMaxDistance = 70, Effects = { Distortion = 0.6 } }):Play()
	-- تشويش مستمر أثناء الكلام
	local hiss = SoundLib.new("Swoosh", {
		Parent = head,
		Looped = true,
		Volume = 0.32,
		PlaybackSpeed = 3.4,
		RollOffMaxDistance = 70,
		Effects = { Distortion = 1, Equalizer = { Low = -30, Mid = 6, High = 3 } },
	})
	hiss:Play()
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < duration and hiss.Parent do
			-- طقطقات عشوائية
			if math.random() < 0.45 then
				local c = SoundLib.new("Click", { Parent = head, Volume = 0.35, PlaybackSpeed = 2 + math.random() * 1.5, RollOffMaxDistance = 60, Effects = { Distortion = 0.9 } })
				c:Play()
				task.delay(1, function()
					c:Destroy()
				end)
			end
			hiss.Volume = 0.2 + math.random() * 0.2
			task.wait(0.12 + math.random() * 0.15)
		end
		hiss:Destroy()
		-- طقطقة إغلاق القناة
		if head.Parent then
			local c = SoundLib.new("Click", { Parent = head, Volume = 0.9, PlaybackSpeed = 1.4, RollOffMaxDistance = 70, Effects = { Distortion = 0.6 } })
			c:Play()
			task.delay(1, function()
				c:Destroy()
			end)
		end
	end)
end

local function speakTTS(entry, text)
	if not entry.Chain then
		return
	end
	try(function()
		local tts = Instance.new("AudioTextToSpeech")
		tts.Text = text
		setProp(tts, "Speed", 0.9)
		setProp(tts, "Volume", 1.3)
		tts.Parent = entry.Chain.Head
		wire(tts, entry.Chain.Input)
		task.spawn(function()
			pcall(function()
				tts:LoadAsync()
			end)
			pcall(function()
				tts:Play()
			end)
			task.wait(3 + (utf8.len(text) or 20) * 0.12)
			tts:Destroy()
		end)
	end)
end

---------------------------------------------------------------------
-- التلاشي (دخان أسود + ميلان الرأس)
---------------------------------------------------------------------
local function dissolve(entry, withTilt, reportRemote)
	if entry.Dissolving then
		return
	end
	entry.Dissolving = true
	local model = entry.Model
	task.spawn(function()
		if withTilt and entry.Neck then
			local base = entry.NeckC0
			for k = 1, 10 do
				entry.Neck.C0 = base * CFrame.Angles(0, math.rad(k * 3), math.rad(k * 8))
				task.wait(0.04)
			end
			task.wait(0.4)
		end
		if reportRemote then
			Remotes.Event(reportRemote):FireServer(model)
		end
		local hrp = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
		if hrp then
			local smoke = Instance.new("Smoke")
			smoke.Color = Color3.fromRGB(5, 5, 6)
			smoke.Opacity = 0.9
			smoke.RiseVelocity = 5
			smoke.Size = 3.5
			smoke.Parent = hrp
			task.delay(0.6, function()
				smoke.Enabled = false
			end)
		end
		if deps.CRT then
			deps.CRT.Glitch(0.35, 0.6)
		end
		SoundLib.play("Swoosh", { Volume = 0.45, PlaybackSpeed = 0.4, Effects = { Distortion = 0.7, Reverb = 4 } })
		for k = 1, 10 do
			for _, d in ipairs(model:GetDescendants()) do
				if d:IsA("BasePart") then
					d.LocalTransparencyModifier = k / 10
				end
			end
			local hum = model:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			end
			task.wait(0.07)
		end
	end)
end

---------------------------------------------------------------------
-- السلوكيات
---------------------------------------------------------------------
local function aimArm(entry, motor, origC0, worldDir)
	if not motor or not motor.Part0 then
		return
	end
	local localDir = motor.Part0.CFrame:VectorToObjectSpace(worldDir)
	if localDir.Magnitude < 0.01 then
		return
	end
	local rot = CFrame.fromRotationBetweenVectors(Vector3.new(0, -1, 0), localDir.Unit)
	motor.C0 = CFrame.new(origC0.Position) * rot * origC0.Rotation
end

local function sampleHistory(t)
	-- أقرب عيّنة في السجل لوقت t
	for i = #history, 1, -1 do
		if history[i].t <= t then
			return history[i]
		end
	end
	return history[1]
end

local function applyMirror(entry, now)
	local snap = sampleHistory(now - MC.MirrorDelay)
	if not snap or not entry.SpawnPlayerCF then
		return
	end
	local rel = entry.SpawnPlayerCF:ToObjectSpace(snap.cf)
	local offset = Vector3.new(rel.Position.X, 0, rel.Position.Z)
	if offset.Magnitude > MC.MirrorRadius then
		offset = offset.Unit * MC.MirrorRadius
	end
	local _, yaw, _ = rel:ToOrientation()
	entry.Model:PivotTo(entry.Anchor * CFrame.new(offset) * CFrame.Angles(0, yaw, 0))

	-- تقليد الأنيميشن (نفس أنيميشن شخصيتك، متأخرة)
	local animator = entry.Animator
	if animator and snap.anims then
		local wanted = {}
		for _, a in ipairs(snap.anims) do
			wanted[a.Id] = a
			local track = entry.Tracks[a.Id]
			if not track then
				track = try(function()
					local anim = Instance.new("Animation")
					anim.AnimationId = a.Id
					return animator:LoadAnimation(anim)
				end)
				entry.Tracks[a.Id] = track or false
			end
			if track then
				if not track.IsPlaying then
					track:Play(0.15)
				end
				track:AdjustSpeed(a.Speed)
			end
		end
		for id, track in pairs(entry.Tracks) do
			if track and not wanted[id] and track.IsPlaying then
				track:Stop(0.2)
			end
		end
	end
end

local function applyPoint(entry, now, root)
	if not entry.PointAt then
		return
	end
	local shoulder = entry.RightShoulder
	if shoulder and shoulder.Part0 then
		local from = shoulder.Part0.CFrame * entry.RightC0.Position
		local dir = (entry.PointAt - from)
		-- تلويح خفيف وكأنه يدعوك تقترب
		local wave = math.sin(now * 2.2) * 0.25
		dir = (dir.Unit + Vector3.new(0, wave, 0)).Unit
		aimArm(entry, shoulder, entry.RightC0, dir)
	end
	-- رأسه يلتفت لك أحياناً
	if entry.Neck and root then
		local lookYou = math.sin(now * 0.7) > 0.3
		local target = lookYou and root.Position or entry.PointAt
		local toT = entry.Neck.Part0.CFrame:VectorToObjectSpace((target - entry.Model:GetPivot().Position).Unit)
		local yaw = math.atan2(-toT.X, -toT.Z)
		entry.Neck.C0 = entry.NeckC0 * CFrame.Angles(0, math.clamp(yaw, -1, 1), 0)
	end
end

local function runMaskOff(entry)
	if entry.MaskSequence then
		return
	end
	entry.MaskSequence = true
	local model = entry.Model
	local head = model:FindFirstChild("Head")
	if not head then
		return
	end
	-- قناع محلي على وجه القرين
	local mask = Instance.new("Part")
	mask.Name = "FakeMask"
	mask.Size = Vector3.new(1.05, 0.85, 0.4)
	mask.Color = Color3.fromRGB(28, 30, 28)
	mask.Material = Enum.Material.SmoothPlastic
	mask.Anchored = true
	mask.CanCollide = false
	mask.CanQuery = false
	mask.CFrame = head.CFrame * CFrame.new(0, -0.12, -0.6)
	mask.Parent = model
	local filter = Instance.new("Part")
	filter.Shape = Enum.PartType.Cylinder
	filter.Size = Vector3.new(0.45, 0.55, 0.55)
	filter.Color = Color3.fromRGB(70, 75, 60)
	filter.Anchored = true
	filter.CanCollide = false
	filter.CanQuery = false
	filter.CFrame = mask.CFrame * CFrame.new(0, -0.2, -0.3) * CFrame.Angles(0, math.rad(90), 0)
	filter.Parent = model
	task.spawn(function()
		task.wait(1.2)
		-- رفع اليدين نحو الوجه
		for k = 1, 12 do
			local f = k / 12
			if entry.RightShoulder then
				entry.RightShoulder.C0 = entry.RightC0 * CFrame.Angles(math.rad(150 * f), 0, math.rad(-20 * f))
			end
			if entry.LeftShoulder then
				entry.LeftShoulder.C0 = entry.LeftC0 * CFrame.Angles(math.rad(150 * f), 0, math.rad(20 * f))
			end
			task.wait(0.04)
		end
		task.wait(0.5)
		-- خلع القناع ورميه
		SoundLib.play("Swoosh", { Volume = 0.4, PlaybackSpeed = 1.1 })
		local away = head.CFrame * CFrame.new(1.8, -1.2, -1.5)
		TweenService:Create(mask, TweenInfo.new(0.5), { CFrame = away }):Play()
		TweenService:Create(filter, TweenInfo.new(0.5), { CFrame = away * CFrame.new(0, -0.2, -0.3) * CFrame.Angles(0, math.rad(90), 0) }):Play()
		task.wait(0.55)
		local groundY = model:GetPivot().Position.Y - 2.8
		TweenService:Create(mask, TweenInfo.new(0.4, Enum.EasingStyle.Bounce), { CFrame = CFrame.new(away.Position.X, groundY, away.Position.Z) * CFrame.Angles(math.rad(80), 0, 0.4) }):Play()
		TweenService:Create(filter, TweenInfo.new(0.4, Enum.EasingStyle.Bounce), { CFrame = CFrame.new(away.Position.X + 0.4, groundY, away.Position.Z) }):Play()
		-- إنزال اليدين ثم تنفّس عميق مبالغ
		for k = 12, 1, -1 do
			local f = k / 12
			if entry.RightShoulder then
				entry.RightShoulder.C0 = entry.RightC0 * CFrame.Angles(math.rad(150 * f), 0, math.rad(-20 * f))
			end
			if entry.LeftShoulder then
				entry.LeftShoulder.C0 = entry.LeftC0 * CFrame.Angles(math.rad(150 * f), 0, math.rad(20 * f))
			end
			task.wait(0.03)
		end
		entry.Breathing = true
	end)
end

local function applyBreathing(entry, now)
	if entry.Breathing and entry.Neck then
		local b = math.sin(now * 1.6)
		entry.Neck.C0 = entry.NeckC0 * CFrame.Angles(math.rad(-12 * math.max(0, b)), 0, 0)
	end
end

---------------------------------------------------------------------
-- التسجيل والحلقة
---------------------------------------------------------------------
local function register(model)
	if model:GetAttribute("TargetUserId") ~= player.UserId then
		task.defer(function()
			model.Parent = nil
		end)
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local hum = model:FindFirstChildOfClass("Humanoid")
	local entry = {
		Model = model,
		Behavior = model:GetAttribute("Behavior") or "Point",
		Mode = model:GetAttribute("Mode"),
		Anchor = model:GetAttribute("AnchorCF") or model:GetPivot(),
		PointAt = model:GetAttribute("PointAt"),
		SpawnPlayerCF = root and root.CFrame or nil,
		Animator = hum and (hum:FindFirstChildOfClass("Animator") or try(function()
			local a = Instance.new("Animator")
			a.Parent = hum
			return a
		end)),
		Tracks = {},
		Neck = findMotor(model, { "Neck" }),
		RightShoulder = findMotor(model, { "RightShoulder", "Right Shoulder" }),
		LeftShoulder = findMotor(model, { "LeftShoulder", "Left Shoulder" }),
	}
	entry.NeckC0 = entry.Neck and entry.Neck.C0
	entry.RightC0 = entry.RightShoulder and entry.RightShoulder.C0
	entry.LeftC0 = entry.LeftShoulder and entry.LeftShoulder.C0
	entry.Chain = buildRadioChain(entry)
	mine[model] = entry
	if deps.CRT then
		deps.CRT.Glitch(0.2, 0.4)
	end
	model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(workspace) then
			mine[model] = nil
		end
	end)
end

local function onSpeak(payload)
	local model = payload.Model
	local entry = model and mine[model]
	if not entry or entry.Dissolving then
		return
	end
	local text = payload.Text or "..."
	local head = model:FindFirstChild("Head")
	-- رسالة في الشات باسمه + فقاعة
	chatLine(payload.FakeName or "؟", text)
	if head then
		pcall(function()
			TextChatService:DisplayBubble(head, text)
		end)
	end
	-- صوت: تشويش لاسلكي + طقطقة + نطق/صوت الزميل إن توفر
	radioStatic(head, 1.2 + (utf8.len(text) or 20) * 0.06)
	attachVoice(entry, payload.SourceUserId)
	speakTTS(entry, text)
end

local function onFakeChat(payload)
	-- رسالة وهمية تظهر وكأنها من زميلك
	chatLine(payload.Name or "؟", payload.Text or "...", "DCDCDC")
	local p = Players:GetPlayerByUserId(payload.FromUserId or 0)
	local head = p and p.Character and p.Character:FindFirstChild("Head")
	if head then
		pcall(function()
			TextChatService:DisplayBubble(head, payload.Text)
		end)
	end
end

local function step()
	local now = os.clock()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")

	-- سجل حركتك + أنيميشنك
	if root then
		local anims = nil
		local animator = hum and hum:FindFirstChildOfClass("Animator")
		if animator then
			anims = {}
			for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
				if track.Animation and track.Animation.AnimationId ~= "" then
					table.insert(anims, { Id = track.Animation.AnimationId, Speed = track.Speed })
				end
			end
		end
		table.insert(history, { t = now, cf = root.CFrame, anims = anims })
		while #history > 0 and now - history[1].t > HISTORY_SECONDS do
			table.remove(history, 1)
		end
	end

	local cam = workspace.CurrentCamera
	local cosLimit = math.cos(math.rad(MC.FlashlightAngle))
	for model, entry in pairs(mine) do
		if model.Parent and not entry.Dissolving then
			local pivot = model:GetPivot().Position
			-- الاقتراب جداً → ميلان الرأس ثم دخان أسود
			if root and (Vector3.new(pivot.X, root.Position.Y, pivot.Z) - root.Position).Magnitude <= MC.DissolveDistance then
				dissolve(entry, true, "MimicDissolve")
			else
				-- الكشاف
				if player:GetAttribute("Flashlight") == true then
					local head = model:FindFirstChild("Head")
					if head then
						local to = head.Position - cam.CFrame.Position
						if to.Magnitude <= MC.FlashlightRange and cam.CFrame.LookVector:Dot(to.Unit) >= cosLimit then
							local params = RaycastParams.new()
							params.FilterType = Enum.RaycastFilterType.Exclude
							params.FilterDescendantsInstances = { char, model }
							if not workspace:Raycast(cam.CFrame.Position, to, params) then
								dissolve(entry, false, "MimicLit")
							end
						end
					end
				end
				if not entry.Dissolving then
					if entry.Behavior == "Mirror" then
						applyMirror(entry, now)
					elseif entry.Behavior == "Point" then
						applyPoint(entry, now, root)
					elseif entry.Behavior == "MaskOff" then
						if root and (pivot - root.Position).Magnitude < 30 then
							runMaskOff(entry)
						end
						applyBreathing(entry, now)
					end
				end
			end
		end
	end
end

function MimicClient.Init(dependencies)
	deps = dependencies or {}
	for _, m in ipairs(CollectionService:GetTagged("Mimic")) do
		register(m)
	end
	CollectionService:GetInstanceAddedSignal("Mimic"):Connect(register)
	Remotes.Event("MimicSpeak").OnClientEvent:Connect(onSpeak)
	Remotes.Event("MimicFakeChat").OnClientEvent:Connect(onFakeChat)
	RunService.RenderStepped:Connect(function()
		local ok, err = pcall(step)
		if not ok then
			warn("[MimicHallucinationClient] " .. tostring(err))
		end
	end)
end

return MimicClient
