--[[
	المكان: ReplicatedStorage > Shared > SoundLib   (ModuleScript)
	يستخدم فقط الأصوات المدمجة داخل محرك Roblox (rbxasset://sounds/...)
	بدون أي Asset IDs خارجية. نغيّر طابعها بالـ Pitch والمؤثرات لنصنع أجواء الرعب.
	لو صوت ما اشتغل على جهاز معيّن، اللعبة تكمل عادي بدون أخطاء.
]]

local SoundService = game:GetService("SoundService")

local SoundLib = {}

SoundLib.Ids = {
	Ping = "rbxasset://sounds/electronicpingshort.wav", -- صفير كاشف الغاز / نبض القلب
	Click = "rbxasset://sounds/clickfast.wav", -- أزرار ونقرات
	Swoosh = "rbxasset://sounds/swoosh.wav", -- قلب الورق / تشويش لاسلكي
	Step = "rbxasset://sounds/action_footsteps_plastic.mp3", -- خطوات وهمية
	Groan = "rbxasset://sounds/uuhhh.mp3", -- همسات وأنين (بعد خفض الطبقة)
	Hiss = "rbxasset://sounds/action_swim.mp3", -- فحيح الغاز (بعد رفع الطبقة)
	Rumble = "rbxasset://sounds/action_falling.mp3", -- هدير المنجم (بعد خفض الطبقة)
	Splash = "rbxasset://sounds/impact_water.mp3", -- قطرات / طين
}

local function applyEffects(sound, effects)
	if not effects then
		return
	end
	if effects.Reverb then
		local e = Instance.new("ReverbSoundEffect")
		e.DecayTime = effects.Reverb
		e.Density = 1
		e.Diffusion = 1
		e.WetLevel = -2
		e.DryLevel = -4
		e.Parent = sound
	end
	if effects.Distortion then
		local e = Instance.new("DistortionSoundEffect")
		e.Level = effects.Distortion
		e.Parent = sound
	end
	if effects.PitchShift then
		local e = Instance.new("PitchShiftSoundEffect")
		e.Octave = math.clamp(effects.PitchShift, 0.5, 2)
		e.Parent = sound
	end
	if effects.Echo then
		local e = Instance.new("EchoSoundEffect")
		e.Delay = effects.Echo
		e.Feedback = 0.45
		e.WetLevel = -4
		e.Parent = sound
	end
	if effects.Equalizer then
		local e = Instance.new("EqualizerSoundEffect")
		e.LowGain = effects.Equalizer.Low or 0
		e.MidGain = effects.Equalizer.Mid or 0
		e.HighGain = effects.Equalizer.High or 0
		e.Parent = sound
	end
	if effects.Tremolo then
		local e = Instance.new("TremoloSoundEffect")
		e.Depth = 1
		e.Frequency = effects.Tremolo
		e.Duty = 0.5
		e.Parent = sound
	end
end

-- إنشاء صوت بدون تشغيله
function SoundLib.new(name, props)
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = SoundLib.Ids[name] or name
	s.Volume = 0.5
	local parent = SoundService
	local effects = nil
	for k, v in pairs(props or {}) do
		if k == "Effects" then
			effects = v
		elseif k == "Parent" then
			parent = v
		else
			s[k] = v
		end
	end
	applyEffects(s, effects)
	s.Parent = parent
	return s
end

-- تشغيل صوت لمرة واحدة ثم حذفه
function SoundLib.play(name, props)
	local s = SoundLib.new(name, props)
	s:Play()
	if not s.Looped then
		s.Ended:Connect(function()
			s:Destroy()
		end)
		task.delay(20, function()
			if s.Parent then
				s:Destroy()
			end
		end)
	end
	return s
end

-- تشغيل صوت ثلاثي الأبعاد في موقع معيّن
function SoundLib.playAt(name, position, props)
	local holder = Instance.new("Part")
	holder.Name = "SoundEmitter"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.CFrame = CFrame.new(position)
	holder.Parent = workspace
	props = props or {}
	props.Parent = holder
	if props.RollOffMaxDistance == nil then
		props.RollOffMaxDistance = 80
	end
	local s = SoundLib.new(name, props)
	s:Play()
	local function cleanup()
		if holder.Parent then
			holder:Destroy()
		end
	end
	s.Ended:Connect(cleanup)
	task.delay(20, cleanup)
	return s, holder
end

return SoundLib
