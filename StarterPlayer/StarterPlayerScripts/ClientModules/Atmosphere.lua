--[[
	المكان: StarterPlayer > StarterPlayerScripts > ClientModules > Atmosphere   (ModuleScript)
	أجواء محلية: وميض لمبات الفلورسنت، هدير المنجم، قطرات، فحيح الغاز
	(مع خدعة شلّ حاسة الشم: الصوت يختفي فجأة عند التركيز القاتل)،
	وتأثيرات الصورة المرتبطة بالهلوسة.
]]

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local SoundLib = require(Shared:WaitForChild("SoundLib"))

local Atmosphere = {}
local player = Players.LocalPlayer
local halluBlur, halluGrade, gasGrade, baseGrade
local hiss, rumble
local lightsOutUntil = 0
local flickering = {}

local TUBE_ON = Color3.fromRGB(190, 255, 205)
local TUBE_OFF = Color3.fromRGB(70, 75, 70)

local function setTube(tube, on, brightnessMul)
	local light = tube:FindFirstChildOfClass("SurfaceLight")
	if light then
		light.Enabled = on
		light.Brightness = (tube:GetAttribute("BaseBrightness") or 1.4) * (brightnessMul or 1)
	end
	tube.Material = on and Enum.Material.Neon or Enum.Material.SmoothPlastic
	tube.Color = on and TUBE_ON or TUBE_OFF
end

local function flickerBurst(tube)
	if flickering[tube] or tube:GetAttribute("Dead") then
		return
	end
	flickering[tube] = true
	task.spawn(function()
		local pulses = math.random(2, 7)
		for _ = 1, pulses do
			if os.clock() < lightsOutUntil then
				break
			end
			setTube(tube, false)
			task.wait(math.random() * 0.12 + 0.03)
			setTube(tube, true, 0.6 + math.random() * 0.6)
			task.wait(math.random() * 0.2 + 0.04)
		end
		if os.clock() >= lightsOutUntil then
			setTube(tube, true, 1)
		end
		flickering[tube] = nil
	end)
end

function Atmosphere.LightsOut(duration)
	lightsOutUntil = os.clock() + duration
	for _, tube in ipairs(CollectionService:GetTagged("FluoroLight")) do
		if not tube:GetAttribute("Dead") then
			setTube(tube, false)
		end
	end
	SoundLib.play("Click", { Volume = 0.8, PlaybackSpeed = 0.5, Effects = { Reverb = 4 } })
	task.delay(duration, function()
		if os.clock() >= lightsOutUntil - 0.01 then
			for _, tube in ipairs(CollectionService:GetTagged("FluoroLight")) do
				if not tube:GetAttribute("Dead") then
					setTube(tube, true, 1)
				end
			end
			SoundLib.play("Click", { Volume = 0.6, PlaybackSpeed = 0.7, Effects = { Reverb = 3 } })
		end
	end)
end

-- يربط شدة الهلوسة بالصورة
function Atmosphere.SetHallucination(h)
	local k = h / 100
	halluBlur.Size = (h >= 80) and (2 + (h - 80) * 0.25) or 0
	halluGrade.Saturation = -0.1 - k * 0.55
	halluGrade.Contrast = k * 0.35
	halluGrade.TintColor = Color3.new(1 - k * 0.1, 1, 1 - k * 0.2)
	if rumble then
		rumble.PlaybackSpeed = 0.33 - k * 0.08
		rumble.Volume = 0.3 + k * 0.25
	end
end

function Atmosphere.Init()
	halluBlur = Instance.new("BlurEffect")
	halluBlur.Name = "HalluBlur"
	halluBlur.Size = 0
	halluBlur.Parent = Lighting

	-- طابع عام بارد وعالي التباين (أسلوب Retro PS2 / كاميرات المراقبة)، يبقى فعالاً طوال اللعب
	baseGrade = Instance.new("ColorCorrectionEffect")
	baseGrade.Name = "BaseGrade"
	baseGrade.Saturation = -0.12
	baseGrade.Contrast = 0.14
	baseGrade.Brightness = -0.02
	baseGrade.TintColor = Color3.fromRGB(222, 233, 245)
	baseGrade.Parent = Lighting

	halluGrade = Instance.new("ColorCorrectionEffect")
	halluGrade.Name = "HalluGrade"
	halluGrade.Saturation = -0.1
	halluGrade.Parent = Lighting

	gasGrade = Instance.new("ColorCorrectionEffect")
	gasGrade.Name = "GasGrade"
	gasGrade.TintColor = Color3.new(1, 1, 1)
	gasGrade.Parent = Lighting

	-- هدير المنجم المستمر
	rumble = SoundLib.new("Rumble", {
		Looped = true,
		Volume = 0.3,
		PlaybackSpeed = 0.33,
		Effects = { Reverb = 10, Equalizer = { Low = 6, Mid = -8, High = -30 } },
	})
	rumble:Play()

	-- فحيح الغاز
	hiss = SoundLib.new("Hiss", {
		Looped = true,
		Volume = 0,
		PlaybackSpeed = 2.4,
		Effects = { Equalizer = { Low = -20, Mid = -4, High = 6 }, Reverb = 2 },
	})
	hiss:Play()

	-- وميض اللمبات العشوائي
	task.spawn(function()
		while true do
			task.wait(0.25)
			if os.clock() >= lightsOutUntil then
				local tubes = CollectionService:GetTagged("FluoroLight")
				local h = player:GetAttribute("Hallucination") or 0
				local chance = 0.012 + (h / 100) * 0.03
				for _, tube in ipairs(tubes) do
					if math.random() < chance then
						flickerBurst(tube)
					end
				end
			end
		end
	end)

	-- قطرات وأنين معدني متباعد
	task.spawn(function()
		while true do
			task.wait(math.random(7, 16))
			if ReplicatedStorage:GetAttribute("GameState") == "Shift" then
				if math.random() < 0.7 then
					SoundLib.play("Ping", { Volume = 0.12, PlaybackSpeed = 0.35 + math.random() * 0.1, Effects = { Reverb = 9, Echo = 0.4 } })
				else
					SoundLib.play("Groan", { Volume = 0.15, PlaybackSpeed = 0.25, Effects = { Reverb = 12, Distortion = 0.3 } })
				end
			end
		end
	end)

	-- تحديث صوت الغاز (خدعة شلّ حاسة الشم)
	local G = Config.Gas
	task.spawn(function()
		while true do
			task.wait(0.1)
			local ppm = player:GetAttribute("GasPPM") or 0
			local target
			if ppm >= G.OlfactoryParalysisPPM then
				target = 0 -- الصوت يختفي فجأة رغم أن التركيز قاتل
			elseif ppm >= G.WarningPPM then
				target = math.clamp(ppm / G.OlfactoryParalysisPPM, 0.15, 1) * 0.55
			else
				target = 0
			end
			if ppm >= G.OlfactoryParalysisPPM then
				hiss.Volume = 0
			else
				hiss.Volume = hiss.Volume + (target - hiss.Volume) * 0.25
			end
			-- ضباب أصفر خفيف يبقى موجوداً (التلميح البصري الوحيد)
			local k = math.clamp(ppm / 300, 0, 1)
			gasGrade.TintColor = Color3.new(1, 1, 1 - k * 0.25)
			gasGrade.Saturation = -k * 0.2
		end
	end)

	player:GetAttributeChangedSignal("Hallucination"):Connect(function()
		Atmosphere.SetHallucination(player:GetAttribute("Hallucination") or 0)
	end)
	Atmosphere.SetHallucination(player:GetAttribute("Hallucination") or 0)
end

return Atmosphere
