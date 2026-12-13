--[[
	المكان: ServerScriptService > Server > Quests > Quest1_ReliefValve   (ModuleScript)
	المهمة 1 — صمام التنفيس المعطل (مستوحاة من بوبال 1984)
	الخطوات بالترتيب داخل قاعة المفاعل R-401:
	  1) تشغيل مضخة التبريد يدوياً (لوحة التبريد)
	  2) فتح صمام غاسل الغاز S-7 يدوياً
	  3) تحرير صمام التنفيس العالق RV-7
	- تركيز H2S يرتفع باستمرار حتى تكتمل المهمة، ويتجاوز 100 ppm → يختفي الصوت (خدعة شلّ الشم).
	- فتح RV-7 قبل تشغيل غاسل الغاز = تنفيس الغاز مباشرة (خطأ بوبال) → دفعة غاز قاتلة + مخالفة.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local QC = Config.Quests.ReliefValve

local Q1 = {}
local Quest
local zone, panelGui
local prompts = {}
local steps = { Cooling = false, Scrubber = false }
local ppm = 0
local burstUntil = 0
local warned100 = false
local running = false
local valvePart = nil

local function setZone(value)
	if zone then
		zone:SetAttribute("PPM", math.floor(value))
		zone:SetAttribute("Active", value > 0)
	end
end

local function updatePanel()
	if not panelGui then
		return
	end
	local l = panelGui:FindFirstChild("Status")
	if l then
		l.Text = string.format(
			"COOLING: %s\nSCRUBBER S-7: %s\nRV-7: %s",
			steps.Cooling and "RUN" or "OFF",
			steps.Scrubber and "OPEN" or "CLOSED",
			Quest and Quest.IsDone("Q1") and "RELIEVED" or "STUCK"
		)
	end
end

function Q1.Reset()
	steps = { Cooling = false, Scrubber = false }
	ppm = 0
	burstUntil = 0
	warned100 = false
	running = false
	prompts = {}
	valvePart = nil
	zone = nil
	panelGui = nil
end

function Q1.Setup(quest)
	Quest = quest
	local room = Quest.Room("AcidReactor")
	if not room then
		return
	end
	local m, info = room.Model, room.Info
	local s = info.sign

	-- منطقة الغاز تغطي القاعة كاملة
	zone = Quest.NewPart(m, {
		Name = "GasZone_R401",
		Size = Vector3.new(info.W, info.H, info.D),
		CFrame = CFrame.new(info.cx, info.y0 + info.H / 2, info.cz),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Tags = { "GasZone" },
		Attributes = { PPM = 0, Active = false, ZoneName = "قاعة المفاعل R-401" },
	})
	local haze = Instance.new("Smoke")
	haze.Name = "Haze"
	haze.Color = Color3.fromRGB(190, 200, 120)
	haze.Opacity = 0
	haze.RiseVelocity = 0.5
	haze.Size = 20
	haze.Parent = zone

	-- لوحة التبريد
	local panelPos = Vector3.new(info.x0 + 6, info.y0 + 3.5, info.backZ - s * 1.2)
	local panel = Quest.NewPart(m, {
		Name = "CoolingPanel",
		Size = Vector3.new(5, 5, 1),
		CFrame = CFrame.lookAt(panelPos, panelPos + Vector3.new(0, 0, -s)),
		Color = Color3.fromRGB(40, 70, 90),
		Material = Enum.Material.Metal,
	})
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 50
	sg.LightInfluence = 0.2
	sg.Parent = panel
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0.25, 0)
	title.Font = Enum.Font.Code
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(150, 255, 170)
	title.Text = "R-401 SAFETY SYSTEMS"
	title.Parent = sg
	local status = Instance.new("TextLabel")
	status.Name = "Status"
	status.BackgroundTransparency = 1
	status.Position = UDim2.fromScale(0, 0.28)
	status.Size = UDim2.new(1, 0, 0.7, 0)
	status.Font = Enum.Font.Code
	status.TextScaled = true
	status.TextColor3 = Color3.fromRGB(255, 200, 80)
	status.Parent = sg
	panelGui = sg
	updatePanel()

	local scrubber = m:FindFirstChild("Scrubber_S7")
	local valve = m:FindFirstChild("ReliefValve_RV7")
	valvePart = valve

	prompts.Cooling = Quest.Prompt(panel, { Action = "تشغيل مضخة التبريد يدوياً", Object = "لوحة التبريد", Hold = QC.CoolingHold, Enabled = false }, function(player, prompt)
		if steps.Cooling then
			return
		end
		steps.Cooling = true
		prompt.Enabled = false
		updatePanel()
		Quest.Step("Q1", "2/3 — افتحوا صمام غاسل الغاز S-7")
		Quest.Objective("افتحوا صمام غاسل الغاز S-7 يدوياً (العمود الطويل في القاعة)")
		Quest.Notify(nil, "✔ مضخة التبريد تعمل — بواسطة " .. player.DisplayName, "ok")
		Quest.Effect(Quest.PlayersInRoom("AcidReactor"), "Shake", { Strength = 0.4, Duration = 1.2 })
	end)

	if scrubber then
		prompts.Scrubber = Quest.Prompt(scrubber, { Action = "فتح صمام غاسل الغاز يدوياً", Object = "S-7", Hold = QC.ScrubberHold, Distance = 12, Enabled = false }, function(player, prompt)
			if steps.Scrubber then
				return
			end
			if not steps.Cooling then
				Quest.Notify(player, "الغاسل لا يعمل بدون تبريد — شغّلوا مضخة التبريد أولاً.", "warn")
				return
			end
			steps.Scrubber = true
			prompt.Enabled = false
			updatePanel()
			Quest.Step("Q1", "3/3 — حرّروا صمام التنفيس RV-7")
			Quest.Objective("حرّروا صمام التنفيس العالق RV-7 (الصمام الأحمر) — الغاز سيمرّ الآن عبر الغاسل")
			Quest.Notify(nil, "✔ غاسل الغاز S-7 مفتوح — بواسطة " .. player.DisplayName, "ok")
		end)
	end

	if valve then
		prompts.Valve = Quest.Prompt(valve, { Action = "تحرير صمام التنفيس العالق", Object = "RV-7", Hold = QC.ValveHold, Enabled = false }, function(player, prompt)
			if Quest.IsDone("Q1") then
				return
			end
			if not steps.Scrubber then
				-- خطأ بوبال: تنفيس الغاز بدون معالجة
				burstUntil = os.clock() + QC.WrongOrderBurstTime
				Q1._registry.PlayerState.AddViolation(player, "تنفيس الغاز عبر RV-7 قبل تشغيل غاسل الغاز")
				Quest.Radio("أبو صالح", "لا! بدون الغاسل الغاز يطلع كله علينا... هذا اللي صار في تلك الليلة. اطلعوا من القاعة وارجعوا بالترتيب!", { Style = "Glitch" })
				Quest.Effect(Quest.PlayersInRoom("AcidReactor"), "Shake", { Strength = 1, Duration = 2 })
				return
			end
			prompt.Enabled = false
			Q1.Complete(player)
		end)
	end
end

function Q1.Complete(player)
	Quest.CompleteMain("Q1")
	updatePanel()
	Quest.Notify(nil, "✔ RV-7 تحرّر — الغاز يُعالَج عبر الغاسل. بواسطة " .. player.DisplayName, "ok")
	Quest.Radio("أبو صالح", "...سمعتوا؟ هذا صوت الصمام يتنفّس. لو كان يشتغل قبل خمس عشرة سنة... خلّوني ساكت. أحسنتم.")
	if Q1._registry.AbuSaleh then
		Q1._registry.AbuSaleh.Appear("AcidReactor", 4)
	end
	-- خفض التركيز تدريجياً
	task.spawn(function()
		while ppm > 0 do
			ppm = math.max(0, ppm - 20)
			setZone(ppm)
			task.wait(1)
		end
		setZone(0)
	end)
end

function Q1.Activate()
	Quest.Step("Q1", "1/3 — شغّلوا مضخة التبريد في R-401")
	Quest.Objective("المهمة 1: تسرب H₂S في قاعة المفاعل R-401 — شغّلوا التبريد، ثم غاسل الغاز، ثم حرّروا RV-7. القناع إجباري.")
	Quest.Radio("أبو صالح", "قاعة المفاعل... الحساسات تصرخ مثل تلك الليلة. القناع على الوجه. التبريد أولاً، بعده الغاسل، بعده الصمام. الترتيب مهم.")
	for _, p in pairs(prompts) do
		p.Enabled = true
	end
	ppm = QC.StartPPM
	running = true
	local haze = zone and zone:FindFirstChild("Haze")
	task.spawn(function()
		while running and not Quest.IsDone("Q1") do
			if not Quest.InShift() then
				break
			end
			local rate = steps.Cooling and QC.RampPerSecond * 0.5 or QC.RampPerSecond
			ppm = math.min(QC.MaxPPM, ppm + rate)
			local effective = ppm
			if os.clock() < burstUntil then
				effective = QC.WrongOrderBurstPPM
			end
			setZone(effective)
			if haze then
				haze.Opacity = math.clamp(effective / 1500, 0.02, 0.3)
			end
			if not warned100 and ppm >= Config.Gas.OlfactoryParalysisPPM then
				warned100 = true
				Quest.Radio("أبو صالح", "إذا سكت الصفير فجأة... لا تفرحون. الغاز ما راح. أنوفكم هي اللي انطفت. شوفوا شاشة الكاشف.")
			end
			task.wait(1)
		end
		if haze then
			haze.Opacity = 0
		end
	end)
end

-- للقرين: العنصر الخاطئ تشغيله الآن (RV-7 قبل الغاسل = خطأ بوبال)
function Q1.LureTarget()
	if Quest and Quest.Get("Q1") == "Active" and not steps.Scrubber and valvePart then
		return valvePart, "Q1"
	end
	return nil
end

function Q1.Init(registry)
	Q1._registry = registry
end

return Q1
