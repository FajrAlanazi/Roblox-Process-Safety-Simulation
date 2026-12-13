--[[
	المكان: ServerScriptService > Server > Quests > Quest2_LOTO   (ModuleScript)
	المهمة 2 — تصريح العمل الضائع (مستوحاة من بايبر ألفا 1988)
	نظام LOTO تعاوني:
	  0) إيجاد تصريح العمل PTW-117 في غرفة التحكم وقراءته
	  1) فصل القاطع CB-3 في غرفة الكهرباء
	  2) تركيب قفل LOTO الشخصي (لازم تكون أداة القفل [3] مختارة)
	  3) اختبار انعدام الجهد
	  4) لاعب آخر يحوّل الصمام للمضخة الاحتياطية C في محطة المضخات
	     (قاعدة الشخصين عند وجود لاعبَين فأكثر — في الفردي نفس اللاعب)
	  5) صاحب القفل فقط يزيله، ثم إعادة توصيل القاطع لتشغيل المضخة الاحتياطية
	لمس الصمام قبل العزل = صعقة + مخالفة سلامة.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local QC = Config.Quests.LOTO

local Q2 = {}
local Quest, Registry
local breakerState = "ON" -- ON | OFF | LOCKED | VERIFIED | UNLOCKED_DONE
local valveSwitched = false
local lockOwner = nil
local breakerPrompt, valvePrompt, lever, lockModel, statusLabel
local pumpValvePart = nil

local LOTO_SLOT = 3 -- رقم خانة قفل LOTO في الشريط

local function teamFiles()
	return ReplicatedStorage:FindFirstChild("TeamFiles")
end

local function refreshBreaker()
	if not breakerPrompt then
		return
	end
	if breakerState == "ON" then
		breakerPrompt.ActionText = "فصل القاطع CB-3"
		breakerPrompt.HoldDuration = 1.2
	elseif breakerState == "OFF" then
		breakerPrompt.ActionText = "تركيب قفل LOTO الشخصي"
		breakerPrompt.HoldDuration = 1.5
	elseif breakerState == "LOCKED" then
		breakerPrompt.ActionText = "اختبار انعدام الجهد"
		breakerPrompt.HoldDuration = 2.5
	elseif breakerState == "VERIFIED" then
		breakerPrompt.ActionText = valveSwitched and "إزالة القفل (صاحبه فقط)" or "القفل مُركّب — بانتظار تحويل الصمام"
		breakerPrompt.HoldDuration = 1.5
	elseif breakerState == "UNLOCKED" then
		breakerPrompt.ActionText = "إعادة توصيل القاطع"
		breakerPrompt.HoldDuration = 1.2
	end
	if statusLabel then
		local map = {
			ON = "CB-3: ENERGIZED",
			OFF = "CB-3: OPEN — NOT LOCKED",
			LOCKED = "CB-3: LOCKED — VERIFY!",
			VERIFIED = "CB-3: ZERO ENERGY ✔",
			UNLOCKED = "CB-3: OPEN — UNLOCKED",
		}
		statusLabel.Text = (map[breakerState] or "") .. (lockOwner and ("\nLOCK: " .. lockOwner.DisplayName) or "")
		statusLabel.TextColor3 = (breakerState == "ON") and Color3.fromRGB(255, 90, 70) or Color3.fromRGB(150, 255, 170)
	end
	if lever then
		local base = lever:GetAttribute("BaseCFrame")
		if base then
			local down = breakerState ~= "ON"
			lever.CFrame = base * CFrame.Angles(down and math.rad(-60) or 0, 0, 0)
		end
	end
	if lockModel then
		local visible = breakerState == "LOCKED" or breakerState == "VERIFIED"
		for _, d in ipairs(lockModel:GetDescendants()) do
			if d:IsA("BasePart") then
				d.Transparency = visible and 0 or 1
			elseif d:IsA("SurfaceGui") then
				d.Enabled = visible
			end
		end
		local tag = lockModel:FindFirstChild("TagText", true)
		if tag then
			tag.Text = lockOwner and ("DANGER\n" .. lockOwner.DisplayName) or "DANGER"
		end
	end
end

local function shock(player, reason)
	local _, hum = Registry.PlayerState.GetRoot(player)
	if hum then
		hum:TakeDamage(QC.ShockDamage)
	end
	Registry.PlayerState.AddViolation(player, reason)
	Registry.PlayerState.AddHallucination(player, 8)
	Quest.Effect(player, "Flash", { Color = Color3.fromRGB(200, 220, 255), Duration = 0.4 })
	Quest.Effect(player, "Shake", { Strength = 1, Duration = 0.8 })
end

function Q2.Reset()
	breakerState = "ON"
	valveSwitched = false
	lockOwner = nil
	breakerPrompt, valvePrompt, lever, lockModel, statusLabel = nil, nil, nil, nil, nil
	pumpValvePart = nil
end

function Q2.Setup(quest)
	Quest = quest
	-- تصريح العمل في غرفة التحكم
	local ctl = Quest.Room("ControlRoom")
	if ctl then
		local i = ctl.Info
		Registry.MapBuilder.DocumentPickup(ctl.Model, "WorkPermit", CFrame.new(i.cx - 8, i.y0 + 3.45, i.backZ - i.sign * 4.4) * CFrame.Angles(0, math.rad(-20), 0))
	end

	local elc = Quest.Room("ElectricalRoom")
	local breaker = elc and elc.Model:FindFirstChild("MainBreaker_CB3")
	if breaker then
		local s = elc.Info.sign
		local face = -s -- الوجه المقابل للغرفة
		lever = Quest.NewPart(elc.Model, {
			Name = "BreakerLever",
			Size = Vector3.new(0.5, 2, 0.5),
			CFrame = breaker.CFrame * CFrame.new(1.2, 0.8, face * 0.9) * CFrame.new(0, 0.6, 0),
			Color = Color3.fromRGB(20, 20, 20),
			Material = Enum.Material.Metal,
			CanCollide = false,
		})
		lever:SetAttribute("BaseCFrame", lever.CFrame)
		-- قفل LOTO الأحمر + البطاقة
		lockModel = Instance.new("Model")
		lockModel.Name = "LOTOLock"
		lockModel.Parent = elc.Model
		local body = Quest.NewPart(lockModel, {
			Name = "LockBody",
			Size = Vector3.new(0.7, 0.6, 0.35),
			CFrame = breaker.CFrame * CFrame.new(1.2, -0.6, face * 0.95),
			Color = Color3.fromRGB(200, 25, 25),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			Transparency = 1,
		})
		Quest.NewPart(lockModel, {
			Name = "Shackle",
			Size = Vector3.new(0.5, 0.45, 0.12),
			CFrame = body.CFrame * CFrame.new(0, 0.5, 0),
			Color = Color3.fromRGB(180, 185, 190),
			Material = Enum.Material.Metal,
			CanCollide = false,
			Transparency = 1,
		})
		local tagPart = Quest.NewPart(lockModel, {
			Name = "LockTag",
			Size = Vector3.new(0.9, 1.4, 0.05),
			CFrame = body.CFrame * CFrame.new(0, -1.1, 0),
			Color = Color3.fromRGB(240, 235, 225),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			Transparency = 1,
		})
		local sg = Instance.new("SurfaceGui")
		sg.Face = (face < 0) and Enum.NormalId.Front or Enum.NormalId.Back
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 80
		sg.Enabled = false
		sg.Parent = tagPart
		local t = Instance.new("TextLabel")
		t.Name = "TagText"
		t.BackgroundColor3 = Color3.fromRGB(200, 25, 25)
		t.Size = UDim2.fromScale(1, 1)
		t.Font = Enum.Font.GothamBold
		t.TextScaled = true
		t.TextColor3 = Color3.new(1, 1, 1)
		t.Text = "DANGER"
		t.Parent = sg

		-- شاشة حالة القاطع
		local scr = Instance.new("SurfaceGui")
		scr.Face = (face < 0) and Enum.NormalId.Front or Enum.NormalId.Back
		scr.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		scr.PixelsPerStud = 40
		scr.LightInfluence = 0.2
		scr.Parent = breaker
		statusLabel = Instance.new("TextLabel")
		statusLabel.BackgroundTransparency = 1
		statusLabel.Size = UDim2.fromScale(1, 0.45)
		statusLabel.Font = Enum.Font.Code
		statusLabel.TextScaled = true
		statusLabel.Parent = scr

		breakerPrompt = Quest.Prompt(breaker, { Action = "فصل القاطع CB-3", Object = "MAIN BREAKER CB-3", Hold = 1.2, Enabled = false }, function(player)
			Q2.OnBreaker(player)
		end)
	end

	local pmp = Quest.Room("SlurryPumps")
	if pmp then
		local valve = nil
		for _, d in ipairs(pmp.Model:GetDescendants()) do
			if CollectionService:HasTag(d, "StandbyPump") then
				valve = d
			end
		end
		pumpValvePart = valve
		if valve then
			valvePrompt = Quest.Prompt(valve, { Action = "تحويل الصمام إلى المضخة الاحتياطية C", Object = "PMP-11C", Hold = 3, Enabled = false }, function(player, prompt)
				Q2.OnValve(player, prompt)
			end)
		end
	end
	refreshBreaker()
end

function Q2.OnBreaker(player)
	if Quest.Get("Q2") ~= "Active" then
		return
	end
	local files = teamFiles()
	if breakerState == "ON" then
		if not (files and files:GetAttribute("WorkPermit")) then
			Quest.Notify(player, "لا عمل بدون تصريح: ابحثوا عن تصريح العمل PTW-117 في غرفة التحكم أولاً.", "warn")
			return
		end
		breakerState = "OFF"
		Quest.Step("Q2", "2/5 — ركّبوا قفل LOTO الشخصي على القاطع")
		Quest.Notify(nil, "القاطع CB-3 مفصول — بواسطة " .. player.DisplayName .. ". لم يُقفل بعد!", "warn")
		Quest.Effect(Quest.PlayersInRoom("ElectricalRoom"), "Flash", { Color = Color3.fromRGB(255, 255, 255), Duration = 0.15 })
	elseif breakerState == "OFF" then
		if player:GetAttribute("EquippedSlot") ~= LOTO_SLOT then
			Quest.Notify(player, "اختاروا أداة قفل LOTO من الشريط [3] أولاً.", "warn")
			return
		end
		breakerState = "LOCKED"
		lockOwner = player
		Quest.Step("Q2", "3/5 — اختبروا انعدام الجهد")
		Quest.Notify(nil, "🔒 قفل LOTO مُركّب — صاحب القفل: " .. player.DisplayName, "ok")
	elseif breakerState == "LOCKED" then
		breakerState = "VERIFIED"
		local multi = #Quest.ShiftPlayers() >= 2 and QC.TwoPersonRule
		Quest.Step("Q2", multi and "4/5 — عضو آخر يحوّل الصمام في محطة المضخات" or "4/5 — حوّلوا الصمام في محطة المضخات")
		Quest.Objective(multi and ("عضو غير " .. lockOwner.DisplayName .. " يحوّل الصمام إلى المضخة الاحتياطية C في محطة المضخات PMP-11") or "حوّلوا الصمام إلى المضخة الاحتياطية C في محطة المضخات PMP-11")
		Quest.Notify(nil, "✔ لا يوجد جهد — العزل مؤكّد. آمن للعمل على المضخة.", "ok")
	elseif breakerState == "VERIFIED" then
		if not valveSwitched then
			Quest.Notify(player, "القفل يبقى حتى ينتهي العمل على المضخة.", "info")
			return
		end
		if player ~= lockOwner then
			Quest.Notify(player, "هذا القفل يخص " .. (lockOwner and lockOwner.DisplayName or "عضواً آخر") .. " — لا يُزيله إلا صاحبه.", "danger")
			return
		end
		breakerState = "UNLOCKED"
		lockOwner = nil
		Quest.Step("Q2", "5/5 — أعيدوا توصيل القاطع")
		Quest.Notify(nil, "🔓 أُزيل القفل بيد صاحبه.", "info")
	elseif breakerState == "UNLOCKED" then
		breakerState = "ON"
		refreshBreaker()
		Q2.Complete(player)
		return
	end
	refreshBreaker()
end

function Q2.OnValve(player, prompt)
	if Quest.Get("Q2") ~= "Active" or valveSwitched then
		return
	end
	if breakerState ~= "VERIFIED" then
		shock(player, "العمل على مضخة غير معزولة (بدون LOTO كامل)")
		Quest.Radio("أبو صالح", "وقّفوا! المضخة ما انعزلت. هذا بالضبط اللي صار لما ضاع التصريح... افصلوا، اقفلوا، اختبروا. بعدين المسوا.", { Style = "Glitch" })
		return
	end
	if QC.TwoPersonRule and #Quest.ShiftPlayers() >= 2 and player == lockOwner then
		Quest.Notify(player, "قاعدة الشخصين: صاحب القفل يبقى عند القاطع — عضو آخر يحوّل الصمام.", "warn")
		return
	end
	valveSwitched = true
	prompt.Enabled = false
	Quest.Step("Q2", "5/5 — صاحب القفل يزيله ثم يعيد التوصيل")
	Quest.Objective("صاحب القفل (" .. (lockOwner and lockOwner.DisplayName or "") .. ") يعود لغرفة الكهرباء ويزيل القفل، ثم أعيدوا توصيل القاطع")
	Quest.Notify(nil, "✔ الصمام على المضخة الاحتياطية C — بواسطة " .. player.DisplayName, "ok")
	refreshBreaker()
end

function Q2.Complete(player)
	Quest.CompleteMain("Q2")
	Quest.Effect(Quest.PlayersInRoom("SlurryPumps"), "Shake", { Strength = 0.5, Duration = 2 })
	Quest.Radio("أبو صالح", "المضخة الاحتياطية تدور... بأمان هالمرة. التصريح وصل، والقفل كان باسم صاحبه. لو كان هذا قبل...")
	if Registry.AbuSaleh then
		Registry.AbuSaleh.Appear("ElectricalRoom", 3)
	end
end

function Q2.Activate()
	Quest.Step("Q2", "1/5 — اقرأوا تصريح العمل PTW-117 ثم افصلوا CB-3")
	Quest.Objective("المهمة 2: اعزلوا المضخة P-201. التصريح في غرفة التحكم، والقاطع CB-3 في غرفة الكهرباء.")
	Quest.Radio("أبو صالح", "المضخات... لازم نحوّل للاحتياطية. لكن لا أحد يلمس شيء قبل ما يقرأ التصريح. تلك الليلة التصريح ضاع بين مناوبتين.")
	if breakerPrompt then
		breakerPrompt.Enabled = true
	end
	if valvePrompt then
		valvePrompt.Enabled = true
	end
	refreshBreaker()
end

-- للقرين: الصمام قبل اكتمال العزل = صعقة
function Q2.LureTarget()
	if Quest and Quest.Get("Q2") == "Active" and breakerState ~= "VERIFIED" and not valveSwitched and pumpValvePart then
		return pumpValvePart, "Q2"
	end
	return nil
end

function Q2.Init(registry)
	Registry = registry
end

return Q2
