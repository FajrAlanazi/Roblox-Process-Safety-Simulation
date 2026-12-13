--[[
	المكان: ServerScriptService > GameServer   (Script عادي — مو ModuleScript)
	نقطة تشغيل السيرفر: يبني الماب ويشغّل كل الأنظمة بالترتيب.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
require(Shared:WaitForChild("Remotes")) -- ينشئ كل الـ Remotes

---------------------------------------------------------------------
-- Bindables (للتواصل بين أنظمة السيرفر والأجزاء القادمة)
---------------------------------------------------------------------
local bindables = ServerStorage:FindFirstChild("GameBindables")
if not bindables then
	bindables = Instance.new("Folder")
	bindables.Name = "GameBindables"
	bindables.Parent = ServerStorage
end
for _, name in ipairs({ "ShiftStarted", "ShiftTimeUp", "EvidenceCollected", "AnomalyResolved", "QuestCompleted" }) do
	if not bindables:FindFirstChild(name) then
		local b = Instance.new("BindableEvent")
		b.Name = name
		b.Parent = bindables
	end
end

ReplicatedStorage:SetAttribute("GameState", "Boot")
ReplicatedStorage:SetAttribute("TeamSafetyViolations", 0)
ReplicatedStorage:SetAttribute("Objective", "")
ReplicatedStorage:SetAttribute("HostUserId", 0)

---------------------------------------------------------------------
-- تحميل الأنظمة
---------------------------------------------------------------------
local ServerFolder = ServerScriptService:WaitForChild("Server")
local Registry = require(ServerFolder:WaitForChild("ServiceRegistry"))
local MapBuilder = require(ServerFolder:WaitForChild("MapBuilder"))
local PlayerState = require(ServerFolder:WaitForChild("PlayerStateService"))
local Hallucination = require(ServerFolder:WaitForChild("HallucinationService"))
local DocumentService = require(ServerFolder:WaitForChild("DocumentService"))
local CCTVService = require(ServerFolder:WaitForChild("CCTVService"))
local CoopService = require(ServerFolder:WaitForChild("CoopService"))
-- الجزء الثاني والثالث
local QuestService = require(ServerFolder:WaitForChild("QuestService"))
local AbuSaleh = require(ServerFolder:WaitForChild("AbuSalehService"))
local MimicService = require(ServerFolder:WaitForChild("MimicHallucinationAI"))
local EndingManager = require(ServerFolder:WaitForChild("EndingManager"))
local QuestsFolder = ServerFolder:WaitForChild("Quests")
local Quest1 = require(QuestsFolder:WaitForChild("Quest1_ReliefValve"))
local Quest2 = require(QuestsFolder:WaitForChild("Quest2_LOTO"))
local Quest3 = require(QuestsFolder:WaitForChild("Quest3_XRF"))
local SideQuests = require(QuestsFolder:WaitForChild("SideQuests"))

Players.CharacterAutoLoads = true

-- السجل أولاً (كل الخدمات الجديدة تستخدمه)
Registry.Config = Config
Registry.MapBuilder = MapBuilder
Registry.PlayerState = PlayerState
Registry.Hallucination = Hallucination
Registry.Documents = DocumentService
Registry.CCTV = CCTVService
Registry.Coop = CoopService
Registry.Quest = QuestService
Registry.AbuSaleh = AbuSaleh
Registry.Mimic = MimicService
Registry.Endings = EndingManager
Registry.Bindables = bindables
Registry.QuestModules = { Q1 = Quest1, Q2 = Quest2, Q3 = Quest3, Side = SideQuests } -- يستخدمها القرين لإيجاد "العنصر الخاطئ"

MapBuilder.Build()
PlayerState.Init()
DocumentService.Init(PlayerState)
Hallucination.Init(PlayerState, CoopService)
CCTVService.Init(PlayerState, CoopService)
CoopService.Init(PlayerState, MapBuilder)

QuestService.Init(Registry)
Quest1.Init(Registry)
Quest2.Init(Registry)
Quest3.Init(Registry)
SideQuests.Init(Registry)
QuestService.Register("Q1", Quest1)
QuestService.Register("Q2", Quest2)
QuestService.Register("Q3", Quest3)
QuestService.Register("Side", SideQuests)
AbuSaleh.Init(Registry)
MimicService.Init(Registry)
EndingManager.Init(Registry)

-- تجهيز عناصر المهام على الماب الحالي
local function setupWorld()
	QuestService.SetupAll()
	AbuSaleh.Setup(QuestService)
	MimicService.Setup()
	EndingManager.Setup(QuestService)
end
setupWorld()

-- مناوبة جديدة بعد النهاية (زر القائد)
local resetting = false
function Registry.ResetAll()
	if resetting then
		return
	end
	resetting = true
	ReplicatedStorage:SetAttribute("GameState", "Boot")
	MimicService.Clear()
	CCTVService.Reset()
	MapBuilder.Build()
	DocumentService.Reset()
	PlayerState.ResetAll()
	setupWorld()
	CoopService.ResetToLobby()
	resetting = false
	print("[GameServer] مناوبة جديدة — العودة لغرفة الإيجاز.")
end

Registry.Ready = true

print("[GameServer] " .. Config.GameName .. " — كل الأنظمة جاهزة.")

---------------------------------------------------------------------
-- أوامر اختبار (تعمل داخل Roblox Studio فقط)
-- /hallu 80     → ضبط الهلوسة
-- /gas 300      → منطقة غاز حولك بتركيز معيّن
-- /anomaly      → توليد شذوذ فوري في الكاميرات
-- /start        → بدء النزول فوراً
-- /time 5       → جعل المتبقي 5 دقائق
-- /quest Q2     → إكمال مهمة أساسية فوراً
-- /evidence 5   → منح أدلة
-- /ending True  → تجربة نهاية (Bad / Gray / True / Secret)
-- /mimic        → رفع الهلوسة لظهور القرين
---------------------------------------------------------------------
if RunService:IsStudio() then
	local function command(alias, handler)
		local cmd = Instance.new("TextChatCommand")
		cmd.Name = "Debug_" .. alias
		cmd.PrimaryAlias = "/" .. alias
		cmd.Parent = TextChatService
		cmd.Triggered:Connect(function(textSource, text)
			local player = textSource and Players:GetPlayerByUserId(textSource.UserId)
			if player then
				local arg = string.match(text, "%s+(%S+)")
				handler(player, arg)
			end
		end)
	end

	command("hallu", function(p, arg)
		local v = tonumber(arg) or 0
		p:SetAttribute("Hallucination", 0)
		PlayerState.AddHallucination(p, v)
		PlayerState.Notify(p, "[DEBUG] الهلوسة = " .. v, "info")
	end)

	command("gas", function(p, arg)
		local root = PlayerState.GetRoot(p)
		if not root then
			return
		end
		local zone = Instance.new("Part")
		zone.Name = "DebugGas"
		zone.Anchored = true
		zone.CanCollide = false
		zone.CanQuery = false
		zone.CanTouch = false
		zone.Transparency = 1
		zone.Size = Vector3.new(20, 14, 20)
		zone.CFrame = CFrame.new(root.Position)
		zone:SetAttribute("PPM", tonumber(arg) or 150)
		game:GetService("CollectionService"):AddTag(zone, "GasZone")
		zone.Parent = workspace
		task.delay(60, function()
			zone:Destroy()
		end)
		PlayerState.Notify(p, "[DEBUG] منطقة غاز " .. (tonumber(arg) or 150) .. " ppm لمدة 60 ثانية", "info")
	end)

	command("anomaly", function(p)
		local camId, typeId = CCTVService.SpawnAnomaly()
		PlayerState.Notify(p, "[DEBUG] شذوذ: CAM " .. tostring(camId) .. " — " .. tostring(typeId), "info")
	end)

	command("start", function()
		CoopService.StartDescent()
	end)

	command("quest", function(p, arg)
		-- /quest Q1 | Q2 | Q3 → إكمال مهمة فوراً
		local id = arg or "Q1"
		if QuestService.Get(id) == "Locked" then
			QuestService.Activate(id)
		end
		QuestService.CompleteMain(id)
		PlayerState.Notify(p, "[DEBUG] أُكملت " .. id, "info")
	end)

	command("evidence", function(p, arg)
		-- /evidence 5 → منح عدد من الأدلة
		local ids = { "MajedNotebook", "SagoFarewell", "SalemShiftLog", "BlackRecorder", "RejectedLeakReport" }
		for k = 1, math.clamp(tonumber(arg) or 5, 0, 5) do
			DocumentService.Grant(nil, ids[k], true)
		end
		PlayerState.Notify(p, "[DEBUG] الأدلة = " .. DocumentService.GetEvidenceCount(), "info")
	end)

	command("ending", function(p, arg)
		-- /ending Bad | Gray | True | Secret
		EndingManager.Trigger(arg or "True", nil, { Chooser = p.DisplayName, ChooserUserId = p.UserId })
	end)

	command("mimic", function(p)
		p:SetAttribute("Hallucination", 0)
		PlayerState.AddHallucination(p, 70)
		PlayerState.Notify(p, "[DEBUG] الهلوسة 70 — القرين سيظهر قريباً", "info")
	end)

	command("time", function(p, arg)
		local minutes = tonumber(arg) or 5
		ReplicatedStorage:SetAttribute("ShiftEndTime", workspace:GetServerTimeNow() + minutes * 60)
		PlayerState.Notify(p, "[DEBUG] المتبقي " .. minutes .. " دقيقة", "info")
	end)
end
