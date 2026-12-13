--[[
	المكان: StarterPlayer > StarterPlayerScripts > ClientModules > HallucinationFX   (ModuleScript)
	تأثيرات الهلوسة المحلية (يراها اللاعب المصاب فقط):
	- الزملاء يتحولون لأطياف سوداء بحواف خضراء + أسماؤهم مشوشة (≥ 60)
	- رسائل الدردشة من الزملاء تصل مشوّهة (≥ 45)
	- همسات، خطوات خلفك، أشباح في نهاية الممر، انطفاء الأنوار،
	  لاسلكي كاذب، إشعارات كاذبة، ظلام مفاجئ، نداء بالاسم.
	- تشوّه مجال الرؤية عند المستويات العالية (≥ 80)
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local TextChatService = game:GetService("TextChatService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Theme = require(Shared:WaitForChild("Theme"))
local SoundLib = require(Shared:WaitForChild("SoundLib"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Silhouette = require(Shared:WaitForChild("Silhouette"))

local FX = {}
local player = Players.LocalPlayer
local deps = {}
local HC = Config.Hallucination
local spectralOn = false
local spectralApplied = {} -- [character] = { Highlight, DisplayType }
local blackoutGui
local phantomFolder

local function getH()
	return player:GetAttribute("Hallucination") or 0
end

local function myRoot()
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end

local function rayParams()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local list = { phantomFolder }
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	params.FilterDescendantsInstances = list
	return params
end

---------------------------------------------------------------------
-- تشويه النص (UTF-8)
---------------------------------------------------------------------
local NOISE = { "▒", "░", "#", "…", "ـ", "؟" }
local function distort(text, amount)
	local out = {}
	for _, code in utf8.codes(text) do
		local ch = utf8.char(code)
		local r = math.random()
		if ch ~= " " and r < amount then
			table.insert(out, NOISE[math.random(1, #NOISE)])
		elseif ch ~= " " and r < amount * 1.4 then
			table.insert(out, ch .. ch)
		else
			table.insert(out, ch)
		end
	end
	return table.concat(out)
end

---------------------------------------------------------------------
-- الزملاء كأطياف
---------------------------------------------------------------------
local function applySpectral(char, on)
	if not char then
		return
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if on then
		if spectralApplied[char] then
			return
		end
		local hl = Instance.new("Highlight")
		hl.Name = "SpectralHighlight"
		hl.FillColor = Color3.fromRGB(0, 0, 0)
		hl.FillTransparency = 0.15
		hl.OutlineColor = Color3.fromRGB(150, 255, 180)
		hl.OutlineTransparency = 0.35
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.Adornee = char
		hl.Parent = char
		local prevDisplay = hum and hum.DisplayDistanceType
		if hum then
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
		for _, d in ipairs(char:GetDescendants()) do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = 0.45
			end
		end
		spectralApplied[char] = { Highlight = hl, Display = prevDisplay }
	else
		local data = spectralApplied[char]
		if not data then
			return
		end
		if data.Highlight then
			data.Highlight:Destroy()
		end
		if hum and data.Display then
			hum.DisplayDistanceType = data.Display
		end
		for _, d in ipairs(char:GetDescendants()) do
			if d:IsA("BasePart") then
				d.LocalTransparencyModifier = 0
			end
		end
		spectralApplied[char] = nil
	end
end

local function updateSpectral()
	local want = getH() >= HC.SpectralTeammatesThreshold
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player and p.Character then
			applySpectral(p.Character, want)
			if want then
				-- رمش عشوائي للطيف
				local data = spectralApplied[p.Character]
				if data and data.Highlight then
					data.Highlight.FillTransparency = math.random() < 0.08 and 0.9 or 0.15
				end
			end
		end
	end
	for char in pairs(spectralApplied) do
		if not char.Parent then
			spectralApplied[char] = nil
		end
	end
	spectralOn = want
end

---------------------------------------------------------------------
-- الأحداث
---------------------------------------------------------------------
local Events = {}

Events.Whisper = function()
	local root = myRoot()
	if not root then
		return
	end
	local angle = math.random() * math.pi * 2
	local pos = root.Position + Vector3.new(math.cos(angle) * 9, 2, math.sin(angle) * 9)
	SoundLib.playAt("Groan", pos, { Volume = 0.55, PlaybackSpeed = 0.55 + math.random() * 0.2, RollOffMaxDistance = 40, Effects = { Reverb = 6, PitchShift = 1.3, Tremolo = 7 } })
	if deps.CRT then
		deps.CRT.Glitch(0.15, 0.4)
	end
end

Events.FakeFootsteps = function()
	task.spawn(function()
		for i = 1, 7 do
			local root = myRoot()
			if not root then
				return
			end
			local behind = root.Position - root.CFrame.LookVector * (10 - i * 0.6) + Vector3.new(0, -2, 0)
			SoundLib.playAt("Step", behind, { Volume = 0.7, PlaybackSpeed = 0.8 + math.random() * 0.1, RollOffMaxDistance = 40, Effects = { Reverb = 3 } })
			task.wait(0.46)
		end
	end)
end

Events.LightsFlicker = function()
	if deps.Atmosphere then
		deps.Atmosphere.LightsOut(1.2 + math.random() * 0.8)
	end
end

Events.PhantomFigure = function(payload)
	local root = myRoot()
	if not root then
		return
	end
	local params = rayParams()
	local pos = payload.Position
	if not pos then
		local cam = workspace.CurrentCamera
		local look = cam.CFrame.LookVector
		local dir = Vector3.new(look.X, 0, look.Z)
		if dir.Magnitude < 0.1 then
			dir = root.CFrame.LookVector
		end
		dir = dir.Unit
		local dist = math.random(18, 30)
		local hit = workspace:Raycast(root.Position, dir * dist, params)
		pos = hit and (hit.Position - dir * 2.5) or (root.Position + dir * dist)
	end
	local down = workspace:Raycast(pos + Vector3.new(0, 6, 0), Vector3.new(0, -30, 0), params)
	local floorY = down and down.Position.Y or Config.FacilityY
	local base = Vector3.new(pos.X, floorY, pos.Z)
	local facing = Vector3.new(root.Position.X, floorY, root.Position.Z)
	if (facing - base).Magnitude < 0.1 then
		facing = base + Vector3.new(1, 0, 0)
	end
	local model = Silhouette.build(CFrame.lookAt(base, facing), {
		Parent = phantomFolder,
		Scale = 1.1 + math.random() * 0.2,
		Transparency = 0.1,
		Eyes = true,
		Helmet = payload.Helmet == true,
	})
	local duration = payload.Duration or 3
	local t0 = os.clock()
	task.spawn(function()
		local seenAt = nil
		while model.Parent and os.clock() - t0 < duration do
			local cam = workspace.CurrentCamera
			local toModel = (base + Vector3.new(0, 5, 0)) - cam.CFrame.Position
			local dot = cam.CFrame.LookVector:Dot(toModel.Unit)
			if dot > 0.96 and not payload.Shared then
				-- يختفي عند النظر إليه مباشرة
				seenAt = seenAt or os.clock()
				if os.clock() - seenAt > 0.35 then
					break
				end
			end
			task.wait(0.05)
		end
		Silhouette.setTransparency(model, 0.6)
		task.wait(0.08)
		model:Destroy()
		SoundLib.play("Swoosh", { Volume = 0.25, PlaybackSpeed = 0.4, Effects = { Reverb = 5 } })
	end)
end

Events.FakeRadio = function(payload)
	if deps.Radio then
		deps.Radio.Push({ Speaker = "أبو صالح", Channel = "CH-4", Text = payload.Text or "...", Fake = true })
	end
end

Events.FalseHUD = function(payload)
	if deps.HUD then
		deps.HUD.Notify(payload.Text or "✔ المنطقة آمنة", "ok")
	end
	task.delay(4, function()
		if deps.CRT then
			deps.CRT.Glitch(0.25, 0.7)
		end
	end)
end

Events.Blackout = function(payload)
	local d = payload.Duration or 1.2
	blackoutGui.Enabled = true
	local f = blackoutGui:FindFirstChild("Black")
	f.BackgroundTransparency = 0
	Events.Whisper()
	task.delay(d, function()
		TweenService:Create(f, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		task.wait(0.45)
		blackoutGui.Enabled = false
	end)
end

Events.NameCall = function(payload)
	if deps.Radio then
		deps.Radio.Push({ Speaker = "؟؟؟", Channel = "CH-0", Text = payload.Text or "...", Fake = true, Style = "Glitch" })
	end
end

---------------------------------------------------------------------
-- Init
---------------------------------------------------------------------
function FX.Init(dependencies, playerGui)
	deps = dependencies or {}

	phantomFolder = Instance.new("Folder")
	phantomFolder.Name = "LocalHallucinations"
	phantomFolder.Parent = workspace

	blackoutGui = Theme.screenGui("Blackout", 95, playerGui)
	blackoutGui.Enabled = false
	Theme.make("Frame", { Name = "Black", BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Parent = blackoutGui })

	Remotes.Event("HallucinationEvent").OnClientEvent:Connect(function(id, payload)
		local handler = Events[id]
		if handler then
			handler(payload or {})
		end
	end)

	-- الهلوسة ← فلتر CRT
	local function onH()
		local h = getH()
		if deps.CRT then
			deps.CRT.SetIntensity(0.12 + (h / 100) * 0.7)
		end
	end
	player:GetAttributeChangedSignal("Hallucination"):Connect(onH)
	onH()

	-- تشويه رسائل الدردشة الواردة من الزملاء
	local ok = pcall(function()
		TextChatService.OnIncomingMessage = function(message)
			local h = getH()
			local source = message.TextSource
			if h >= HC.DistortChatThreshold and source and source.UserId ~= player.UserId then
				local props = Instance.new("TextChatMessageProperties")
				local amount = math.clamp((h - HC.DistortChatThreshold) / 80, 0.08, 0.55)
				props.Text = distort(message.Text, amount)
				return props
			end
			return nil
		end
	end)
	if not ok then
		warn("[HallucinationFX] TextChatService غير مفعّل — تشويه الدردشة معطّل.")
	end

	-- تحديث الأطياف كل 0.4 ثانية
	task.spawn(function()
		while true do
			task.wait(0.4)
			updateSpectral()
		end
	end)

	-- تشوّه مجال الرؤية عند المستويات العالية
	local wobbleActive = false
	RunService.RenderStepped:Connect(function()
		local h = getH()
		local cam = workspace.CurrentCamera
		if cam.CameraType ~= Enum.CameraType.Scriptable and h >= HC.HeavyThreshold then
			wobbleActive = true
			local k = (h - HC.HeavyThreshold) / (100 - HC.HeavyThreshold)
			cam.FieldOfView = 70 + math.sin(os.clock() * 1.7) * (2 + k * 6)
		elseif wobbleActive and cam.CameraType ~= Enum.CameraType.Scriptable then
			wobbleActive = false
			cam.FieldOfView = 70
		end
	end)

	-- عند خروج لاعب نظّف آثاره
	Players.PlayerRemoving:Connect(function(p)
		if p.Character then
			spectralApplied[p.Character] = nil
		end
	end)
end

FX.Distort = distort

return FX
