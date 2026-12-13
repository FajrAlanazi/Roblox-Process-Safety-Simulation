--[[
	المكان: ServerScriptService > Server > EndingManager   (ModuleScript)
	النهايات الأربع:
	  Bad    — 0-1 دليل، أو تجاوز السلامة (مخالفات كثيرة)، أو انتهاء الوقت قبل إكمال المهام:
	           يتعطل المصعد ويصبح الفريق جزءاً من أرواح المنجم.
	  Gray   — 2-3 أدلة (أو 4، أو 5 مع مخالفات): الخروج للسطح، الإدارة تطمس الأدلة وتكافئ بالصمت.
	  True   — 5 أدلة + التزام بالسلامة: جهات التحقيق تصل، أبو صالح يودّعهم، ثم شاشة التوثيق التاريخي.
	  Secret — مؤشر الهلوسة 100% داخل غرفة التحكم: الجلوس مكان أبو صالح واستلام اللاسلكي.
	الخروج: بعد المهام الثلاث + كشف غرفة التحكم، يجتمع الفريق عند المصعد ويضغط "استدعاء المصعد".
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local Endings = {}
local Registry, Quest
local EC = Config.Endings
local elevatorPrompt, chairPrompt
local ended = false

local function teamStats()
	local players = {}
	for _, p in ipairs(Players:GetPlayers()) do
		table.insert(players, {
			Name = p.DisplayName,
			Violations = p:GetAttribute("SafetyViolations") or 0,
			Deaths = p:GetAttribute("Deaths") or 0,
			PeakHallucination = math.floor(p:GetAttribute("PeakHallucination") or 0),
		})
	end
	local startT = ReplicatedStorage:GetAttribute("ShiftStartTime") or workspace:GetServerTimeNow()
	return {
		Evidence = Registry.Documents.GetEvidenceCount(),
		EvidenceTotal = Config.EvidenceTotal,
		Violations = ReplicatedStorage:GetAttribute("TeamSafetyViolations") or 0,
		AnomaliesReported = ReplicatedStorage:GetAttribute("AnomaliesReported") or 0,
		AnomaliesMissed = ReplicatedStorage:GetAttribute("AnomaliesMissed") or 0,
		MainDone = (Quest.IsDone("Q1") and 1 or 0) + (Quest.IsDone("Q2") and 1 or 0) + (Quest.IsDone("Q3") and 1 or 0),
		Minutes = math.floor((workspace:GetServerTimeNow() - startT) / 60),
		Players = players,
	}
end

function Endings.Decide(reason)
	local stats = teamStats()
	if reason == "TimeUp" and not Quest.AllMainDone() then
		return "Bad", stats
	end
	if stats.Evidence <= EC.BadMaxEvidence or stats.Violations >= EC.BadViolations then
		return "Bad", stats
	end
	if stats.Evidence >= EC.TrueEvidence and stats.Violations <= EC.TrueMaxViolations then
		return "True", stats
	end
	return "Gray", stats
end

function Endings.Trigger(kind, stats, extra)
	if ended then
		return
	end
	ended = true
	ReplicatedStorage:SetAttribute("EndingHandled", true)
	ReplicatedStorage:SetAttribute("EndingType", kind)
	ReplicatedStorage:SetAttribute("GameState", "Ending")
	stats = stats or teamStats()
	local payload = { Type = kind, Stats = stats }
	if extra then
		for k, v in pairs(extra) do
			payload[k] = v
		end
	end
	for _, p in ipairs(Players:GetPlayers()) do
		local root, hum = Registry.PlayerState.GetRoot(p)
		if hum then
			hum.WalkSpeed = 0
		end
		if root then
			root.Anchored = true
		end
	end
	Remotes.Event("EndingStart"):FireAllClients(payload)
	print("[EndingManager] النهاية: " .. kind)
end

---------------------------------------------------------------------
-- المصعد
---------------------------------------------------------------------
function Endings.OpenElevator()
	ReplicatedStorage.QuestState:SetAttribute("ElevatorReady", true)
	Quest.Objective("اجتمعوا كلكم عند المصعد في بداية الممر واستدعوه — الأدلة التي معكم ستحدد ما ينتظركم في الأعلى.")
	if elevatorPrompt then
		elevatorPrompt.Enabled = true
	end
end

local function onElevator(player)
	if ended or ReplicatedStorage:GetAttribute("GameState") ~= "Shift" then
		return
	end
	if not ReplicatedStorage.QuestState:GetAttribute("ElevatorReady") then
		Quest.Notify(player, "المصعد لا يستجيب... ما زال في المنشأة ما لم يُنجز.", "warn")
		return
	end
	-- لا أحد يُترك خلفاً
	local spawn = Registry.MapBuilder.FacilitySpawn
	local missing = {}
	for p in pairs(Registry.PlayerState.InShift) do
		local root = Registry.PlayerState.GetRoot(p)
		if p.Parent and root and (root.Position - spawn.Position).Magnitude > EC.ElevatorGatherRadius then
			table.insert(missing, p.DisplayName)
		end
	end
	if #missing > 0 then
		Quest.Notify(nil, "المصعد ينتظر الجميع — غير موجودين: " .. table.concat(missing, "، "), "warn")
		return
	end
	local kind, stats = Endings.Decide("Elevator")
	Endings.Trigger(kind, stats)
end

---------------------------------------------------------------------
-- النهاية السرية
---------------------------------------------------------------------
local function onChair(player)
	if ended or ReplicatedStorage:GetAttribute("GameState") ~= "Shift" then
		return
	end
	if (player:GetAttribute("Hallucination") or 0) < EC.SecretHallucination then
		return
	end
	local inRoom = false
	for _, p in ipairs(Quest.PlayersInRoom("ControlRoom")) do
		if p == player then
			inRoom = true
		end
	end
	if not inRoom then
		return
	end
	Endings.Trigger("Secret", teamStats(), { Chooser = player.DisplayName, ChooserUserId = player.UserId })
end

---------------------------------------------------------------------
-- إعادة اللعب
---------------------------------------------------------------------
local function onNewShift(player)
	if ReplicatedStorage:GetAttribute("GameState") ~= "Ending" then
		return
	end
	if ReplicatedStorage:GetAttribute("HostUserId") ~= player.UserId then
		return
	end
	if Registry.ResetAll then
		Registry.ResetAll()
	end
end

function Endings.Setup(quest)
	Quest = quest
	ended = false
	ReplicatedStorage:SetAttribute("EndingHandled", false)
	ReplicatedStorage:SetAttribute("EndingType", "")

	-- زر المصعد
	local corridor = Registry.MapBuilder.Folders.Corridor
	local door = corridor and corridor:FindFirstChild("ElevatorDoor")
	if door then
		elevatorPrompt = Quest.Prompt(door, { Action = "استدعاء المصعد", Object = "CAGE 2 ▲ السطح", Hold = 2, Distance = 12, Enabled = false }, onElevator)
		elevatorPrompt.Name = "ElevatorPrompt"
	end

	-- كرسي أبو صالح (يُفعَّل محلياً على كلاينت من وصلت هلوسته 100%)
	local ctl = Registry.MapBuilder.GetRoom("ControlRoom")
	local chair = ctl and ctl.Model:FindFirstChild("ChiefChair")
	if chair then
		chairPrompt = Quest.Prompt(chair, { Action = "الجلوس مكان أبو صالح", Object = "كرسي كبير المهندسين", Hold = 3, Distance = 7, Enabled = false }, onChair)
		chairPrompt.Name = "SecretChairPrompt"
	end
end

function Endings.Init(registry)
	Registry = registry
	local bindables = ServerStorage:WaitForChild("GameBindables")
	bindables.ShiftTimeUp.Event:Connect(function(reason)
		if ended then
			return
		end
		local kind, stats = Endings.Decide(reason or "TimeUp")
		Endings.Trigger(kind, stats)
	end)
	Remotes.Event("RequestNewShift").OnServerEvent:Connect(onNewShift)
end

return Endings
