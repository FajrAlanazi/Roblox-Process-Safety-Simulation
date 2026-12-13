--[[
	المكان: StarterPlayer > StarterPlayerScripts > ClientModules > CRTOverlay   (ModuleScript)
	فلتر شاشة CRT فوق كل شيء: Scanlines + شريط متدحرج + Vignette + إطار شاشة مقوّس
	+ وميض + تشويش (Noise) + Glitch. كله Frames و UIGradient بدون صور.
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Theme"))
local make = Theme.make
local C = Theme.Colors

local CRT = {}
local gui, scan, band, flicker, noiseHolder, glitchHolder
local intensity = 0.15
local extra = 0
local noiseBits = {}
local rebuildToken = 0
local NOISE_COUNT = 70

local function rebuildScanlines()
	rebuildToken += 1
	local token = rebuildToken
	task.delay(0.2, function()
		if token ~= rebuildToken then
			return
		end
		scan:ClearAllChildren()
		local h = gui.AbsoluteSize.Y
		if h <= 0 then
			return
		end
		for y = 0, h, 3 do
			make("Frame", {
				BackgroundColor3 = C.Black,
				BackgroundTransparency = 0.8,
				BorderSizePixel = 0,
				Position = UDim2.new(0, 0, 0, y),
				Size = UDim2.new(1, 0, 0, 1),
				Parent = scan,
			})
		end
	end)
end

local function edge(rotation, size, position, strength)
	local f = make("Frame", {
		Name = "Vignette",
		BackgroundColor3 = C.Black,
		BorderSizePixel = 0,
		Size = size,
		Position = position,
		Parent = gui,
	})
	make("UIGradient", {
		Rotation = rotation,
		Transparency = Theme.ns({ 0, strength }, { 0.55, 0.85 }, { 1, 1 }),
		Parent = f,
	})
	return f
end

function CRT.Init(playerGui)
	gui = Theme.screenGui("CRTOverlay", 100, playerGui)

	scan = make("Frame", { Name = "Scanlines", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rebuildScanlines)
	rebuildScanlines()

	-- Vignette من الأطراف الأربعة
	edge(90, UDim2.new(1, 0, 0.28, 0), UDim2.new(0, 0, 0, 0), 0.05)
	edge(270, UDim2.new(1, 0, 0.28, 0), UDim2.new(0, 0, 0.72, 0), 0.05)
	edge(0, UDim2.new(0.22, 0, 1, 0), UDim2.new(0, 0, 0, 0), 0.1)
	edge(180, UDim2.new(0.22, 0, 1, 0), UDim2.new(0.78, 0, 0, 0), 0.1)

	-- إطار الشاشة المقوّس
	local bezel = make("Frame", {
		Name = "Bezel",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(9, 9),
		Size = UDim2.new(1, -18, 1, -18),
		Parent = gui,
	})
	Theme.corner(0.045, true).Parent = bezel
	Theme.stroke(Color3.fromRGB(2, 4, 3), 20, 0.05).Parent = bezel

	-- شريط متدحرج
	band = make("Frame", {
		Name = "RollingBand",
		BackgroundColor3 = C.Phosphor,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 160),
		Parent = gui,
	})
	make("UIGradient", { Rotation = 90, Transparency = Theme.ns({ 0, 1 }, { 0.5, 0.955 }, { 1, 1 }), Parent = band })

	-- وميض أخضر خفيف
	flicker = make("Frame", {
		Name = "Flicker",
		BackgroundColor3 = C.Phosphor,
		BackgroundTransparency = 0.985,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
	})

	-- تشويش
	noiseHolder = make("Frame", { Name = "Noise", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })
	for i = 1, NOISE_COUNT do
		noiseBits[i] = make("Frame", {
			BackgroundColor3 = C.White,
			BackgroundTransparency = 0.6,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(4, 1),
			Visible = false,
			Parent = noiseHolder,
		})
	end

	glitchHolder = make("Frame", { Name = "Glitch", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })

	local t0 = os.clock()
	RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		local h = gui.AbsoluteSize.Y
		local total = h + 160
		if total > 0 then
			band.Position = UDim2.new(0, 0, 0, (t * 70) % total - 160)
		end
		local level = math.clamp(intensity + extra, 0, 1)
		flicker.BackgroundTransparency = 0.988 - math.random() * 0.012 * (0.4 + level)
		local visible = math.floor(level * NOISE_COUNT)
		for i, bit in ipairs(noiseBits) do
			if i <= visible then
				bit.Visible = true
				bit.Position = UDim2.fromScale(math.random(), math.random())
				bit.Size = UDim2.fromOffset(math.random(2, 10), math.random(1, 2))
				bit.BackgroundTransparency = 0.35 + math.random() * 0.5
			else
				bit.Visible = false
			end
		end
	end)
end

-- 0..1 : مستوى التشويش الأساسي (يربطه نظام الهلوسة)
function CRT.SetIntensity(x)
	intensity = math.clamp(x, 0, 1)
end

-- تشويش إضافي مؤقت (مثلاً داخل شاشة الكاميرات)
function CRT.SetExtra(x)
	extra = math.clamp(x, 0, 1)
end

-- Glitch: قضبان أفقية ملونة مزاحة
function CRT.Glitch(duration, strength)
	duration = duration or 0.3
	strength = strength or 1
	local bars = {}
	for _ = 1, math.floor(4 + 6 * strength) do
		local color = math.random() < 0.5 and Color3.fromRGB(80, 255, 140) or Color3.fromRGB(255, 60, 200)
		local bar = make("Frame", {
			BackgroundColor3 = color,
			BackgroundTransparency = 0.55 + math.random() * 0.3,
			BorderSizePixel = 0,
			Position = UDim2.new(math.random() * 0.1 - 0.05, 0, math.random(), 0),
			Size = UDim2.new(1.1, 0, 0, math.random(2, 22)),
			Parent = glitchHolder,
		})
		table.insert(bars, bar)
	end
	local t0 = os.clock()
	task.spawn(function()
		while os.clock() - t0 < duration do
			for _, bar in ipairs(bars) do
				bar.Position = UDim2.new(math.random() * 0.12 - 0.06, 0, bar.Position.Y.Scale + (math.random() - 0.5) * 0.02, 0)
			end
			task.wait(0.03)
		end
		for _, bar in ipairs(bars) do
			bar:Destroy()
		end
	end)
end

return CRT
