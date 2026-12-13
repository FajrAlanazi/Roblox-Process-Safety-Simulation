--[[
	المكان: ServerScriptService > Server > Quests > Quest3_XRF   (ModuleScript)
	المهمة 3 — خطأ "عطل 54" (مستوحاة من Therac-25)
	- كونسول مختبر XRF يعرض دائماً "STATUS: SAFE" بينما المصدر داخل الحجرة يشع (يتوهج بنفسجي).
	- 6 أوامر بالترتيب. السيرفر يتحقق أن بين كل أمر والذي قبله 8 ثوانٍ كاملة على الأقل.
	- الاستعجال = Race Condition → MALFUNCTION 54: يُصفَّر التقدم + نبضة إشعاع على من في المختبر،
	  والشاشة ما زالت تقول SAFE.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local QC = Config.Quests.XRF

local Q3 = {}
local Quest, Registry
local terminal, emitter, emitterLight
local progress = 0
local lastAccepted = 0
local malfunctions = 0
local emitting = false
local termPrompt

local function setEmitter(on)
	emitting = on
	if emitter then
		emitter.Material = on and Enum.Material.Neon or Enum.Material.Metal
		emitter.Color = on and Color3.fromRGB(190, 90, 255) or Color3.fromRGB(60, 60, 64)
	end
	if emitterLight then
		emitterLight.Enabled = on
	end
end

local function radiationPulse(strength)
	local players = Quest.PlayersInRoom("XRFLab")
	for _, p in ipairs(players) do
		Registry.PlayerState.AddHallucination(p, QC.RadiationHallucination * strength)
		local _, hum = Registry.PlayerState.GetRoot(p)
		if hum then
			hum:TakeDamage(QC.RadiationDamage * strength)
		end
	end
	Quest.Effect(players, "Flash", { Color = Color3.fromRGB(200, 120, 255), Duration = 0.5 })
	Quest.Effect(players, "Shake", { Strength = 0.6, Duration = 0.6 })
	if emitterLight then
		task.spawn(function()
			emitterLight.Brightness = 12
			task.wait(0.4)
			emitterLight.Brightness = 3
		end)
	end
end

local function snapshot()
	return {
		Progress = progress,
		Total = #QC.Commands,
		Status = "SAFE", -- الكذبة
		Malfunctions = malfunctions,
		Done = Quest.IsDone("Q3"),
	}
end

local function onCommand(player, cmdId)
	if Quest.Get("Q3") ~= "Active" then
		return { ok = false, msg = "SYSTEM IDLE", State = snapshot() }
	end
	if typeof(cmdId) ~= "string" then
		return { ok = false, msg = "BAD INPUT", State = snapshot() }
	end
	local root = Registry.PlayerState.GetRoot(player)
	if not root or not terminal or (root.Position - terminal.Position).Magnitude > 14 then
		return { ok = false, msg = "NO SESSION", State = snapshot() }
	end
	local expected = QC.Commands[progress + 1]
	if not expected then
		return { ok = true, msg = "SEQUENCE COMPLETE", State = snapshot() }
	end
	if cmdId ~= expected.Id then
		return { ok = false, msg = "COMMAND OUT OF SEQUENCE — IGNORED", State = snapshot() }
	end

	local now = os.clock()
	if progress > 0 and now - lastAccepted < QC.RequiredWait then
		-- Race Condition: الأمر دخل قبل اكتمال ضبط الأمر السابق
		malfunctions += 1
		progress = 0
		lastAccepted = 0
		radiationPulse(1)
		Quest.Step("Q3", "0/" .. #QC.Commands .. " — MALFUNCTION 54 (أُعيد التسلسل)")
		if malfunctions == 1 then
			Quest.Radio("أبو صالح", "عطل 54... الشاشة تقول SAFE وهي تكذب. الجهاز ما لحق يستوعب الأمر. انتظروا ثمان ثواني كاملة. عدّوها بصوت عالي.", { Style = "Glitch" })
		end
		return { ok = false, malfunction = true, msg = "MALFUNCTION 54", State = snapshot() }
	end

	progress += 1
	lastAccepted = now
	Quest.Step("Q3", progress .. "/" .. #QC.Commands .. " — " .. expected.Ar)
	if progress >= #QC.Commands then
		Q3.Complete(player)
		return { ok = true, msg = "SEQUENCE COMPLETE", State = snapshot() }
	end
	return { ok = true, msg = expected.Text .. " — OK", State = snapshot() }
end

function Q3.Complete(player)
	setEmitter(false)
	if termPrompt then
		termPrompt.Enabled = false
	end
	Quest.CompleteMain("Q3")
	Quest.Notify(nil, "✔ المصدر سُحب — الجرعة صفر فعلاً. بواسطة " .. player.DisplayName, "ok")
end

function Q3.Reset()
	progress = 0
	lastAccepted = 0
	malfunctions = 0
	emitting = false
	terminal, emitter, emitterLight, termPrompt = nil, nil, nil, nil
end

function Q3.Setup(quest)
	Quest = quest
	local room = Quest.Room("XRFLab")
	if not room then
		return
	end
	local m, i = room.Model, room.Info
	terminal = m:FindFirstChild("XRFTerminal")
	for _, d in ipairs(m:GetDescendants()) do
		if CollectionService:HasTag(d, "XRFEmitter") then
			emitter = d
		end
	end
	if emitter then
		emitterLight = Instance.new("PointLight")
		emitterLight.Color = Color3.fromRGB(190, 90, 255)
		emitterLight.Range = 16
		emitterLight.Brightness = 3
		emitterLight.Enabled = false
		emitterLight.Parent = emitter
	end
	-- مذكرة المختبر (تلميح الـ 8 ثوانٍ)
	Registry.MapBuilder.DocumentPickup(m, "XRFMemo", CFrame.new(i.x0 + 10, i.y0 + 3.04, i.frontZ + i.sign * 5) * CFrame.Angles(0, math.rad(8), 0))

	if terminal then
		termPrompt = Quest.Prompt(terminal, { Action = "تشغيل كونسول XRF", Object = "XRF-CTRL v2.3", Hold = 0.4, Enabled = false }, function(player)
			Remotes.Event("OpenXRF"):FireClient(player, snapshot())
		end)
	end
end

function Q3.Activate()
	Quest.Step("Q3", "0/" .. #QC.Commands .. " — شغّلوا كونسول XRF")
	Quest.Objective("المهمة 3: مختبر الأشعة XRF — أوقفوا المصدر عبر الكونسول. الشاشة تقول SAFE... راقبوا المصدر خلف الزجاج.")
	Quest.Radio("أبو صالح", "المختبر... المصدر ما زال مكشوف. الكونسول راح يقول لكم كل شيء تمام. لا تصدقونه. اقرأوا مذكرة المختبر قبل ما تلمسون الكيبورد.")
	setEmitter(true)
	if termPrompt then
		termPrompt.Enabled = true
	end
	-- إشعاع خفيف مستمر داخل المختبر
	task.spawn(function()
		while emitting and Quest.InShift() do
			for _, p in ipairs(Quest.PlayersInRoom("XRFLab")) do
				Registry.PlayerState.AddHallucination(p, 0.4)
			end
			task.wait(1)
		end
	end)
end

-- للقرين: يقنعهم يضغطون الأوامر بسرعة
function Q3.LureTarget()
	if Quest and Quest.Get("Q3") == "Active" and terminal then
		return terminal, "Q3"
	end
	return nil
end

function Q3.Init(registry)
	Registry = registry
	Remotes.Func("XRFCommand").OnServerInvoke = onCommand
end

return Q3
