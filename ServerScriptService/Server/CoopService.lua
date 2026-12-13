--[[
	المكان: ServerScriptService > Server > CoopService   (ModuleScript)
	نظام اللعب الجماعي (1 إلى 4 لاعبين):
	- حالة اللعبة: Lobby → Descent → Shift → ShiftOver
	- قائمة جاهزية + قائد الفريق (أول من دخل) يقدر يبدأ بالقوة.
	- مشهد نزول المصعد ثم نقل الفريق للمنشأة وبدء مؤقت الـ 90 دقيقة.
	- من يدخل أثناء المناوبة يظهر مباشرة تحت الأرض.
	- لاسلكي أبو صالح + الأهداف الحالية.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local Coop = {}
local PlayerState, MapBuilder
local joinOrder = {}
local startingCountdown = false

local function setState(s)
	ReplicatedStorage:SetAttribute("GameState", s)
end

local function getState()
	return ReplicatedStorage:GetAttribute("GameState")
end
Coop.GetState = getState

local function bindable(name)
	local folder = ServerStorage:FindFirstChild("GameBindables")
	return folder and folder:FindFirstChild(name)
end

---------------------------------------------------------------------
-- اللاسلكي والأهداف
---------------------------------------------------------------------
function Coop.SetObjective(text)
	ReplicatedStorage:SetAttribute("Objective", text)
end

-- opts: { Targets = {players}, Channel = "CH-4", Style = "Glitch" | nil }
function Coop.Radio(speaker, text, opts)
	opts = opts or {}
	local msg = { Speaker = speaker, Text = text, Channel = opts.Channel or "CH-4", Fake = false, Style = opts.Style }
	local ev = Remotes.Event("RadioMessage")
	if opts.Targets then
		for _, p in ipairs(opts.Targets) do
			if p.Parent then
				ev:FireClient(p, msg)
			end
		end
	else
		ev:FireAllClients(msg)
	end
end

-- lines = { {speaker, text, waitAfter}, ... }
function Coop.RadioSequence(lines, defaultGap)
	for _, line in ipairs(lines) do
		if getState() ~= "Shift" and getState() ~= "Descent" then
			return
		end
		Coop.Radio(line[1], line[2], line.Opts)
		task.wait(line[3] or defaultGap or 7)
	end
end

---------------------------------------------------------------------
-- القائد والجاهزية
---------------------------------------------------------------------
local function updateHost()
	local host = nil
	for _, p in ipairs(joinOrder) do
		if p.Parent == Players then
			host = p
			break
		end
	end
	ReplicatedStorage:SetAttribute("HostUserId", host and host.UserId or 0)
end

local function allReady()
	local list = Players:GetPlayers()
	if #list == 0 then
		return false
	end
	for _, p in ipairs(list) do
		if not p:GetAttribute("Ready") then
			return false
		end
	end
	return true
end

---------------------------------------------------------------------
-- النقل للمنشأة
---------------------------------------------------------------------
function Coop.SendToFacility(p, index)
	local spawn = MapBuilder.FacilitySpawn
	p.RespawnLocation = spawn
	PlayerState.InShift[p] = true
	local char = p.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root then
		local offset = ((index or 1) - 2.5) * 3
		root.CFrame = spawn.CFrame * CFrame.new(offset, 3.5, 0)
		root.AssemblyLinearVelocity = Vector3.zero
	else
		p:LoadCharacter()
	end
end

local function introRadio(solo)
	local lines = {
		{ "؟؟؟", "...ششش... ششش... هنا غرفة التحكم المركزية. هل يسمعني أحد؟", 6 },
		{ "أبو صالح", "هنا أبو صالح، كبير المهندسين. أخيراً أرسلوا مناوبة.", 6 },
		{ "أبو صالح", "خمس عشرة سنة وأنا أنتظر... لا تهتموا بكلامي. ركّزوا.", 7 },
		{ "أبو صالح", "القناع على الوجه دائماً [G]. كاشف الغاز لا يكذب... الأنوف هي التي تكذب.", 8 },
		{ "أبو صالح", "ابدؤوا بغرفة الأمن SEC-01. الكاميرات هناك ما زالت تعمل.", 7 },
		{ "أبو صالح", "إذا ظهر شيء غير طبيعي في الكاميرات — بلّغوا عنه. لا تفترضوا أنه حقيقي... ولا أنه غير حقيقي.", 8 },
	}
	if solo then
		table.insert(lines, { "أبو صالح", "وحدك؟... لا. لا أحد هنا وحده. الكشاف [F] يبقى مضاءً.", 6 })
	else
		table.insert(lines, { "أبو صالح", "ابقوا قريبين من بعض. هذا المكان يأكل من يمشي وحده.", 6 })
	end
	Coop.RadioSequence(lines)
end

local function timerLoop()
	local warnings = { [60] = false, [30] = false, [10] = false, [5] = false, [1] = false }
	while getState() == "Shift" do
		task.wait(1)
		local endTime = ReplicatedStorage:GetAttribute("ShiftEndTime") or 0
		local remaining = endTime - workspace:GetServerTimeNow()
		for minutes, done in pairs(warnings) do
			if not done and remaining <= minutes * 60 then
				warnings[minutes] = true
				PlayerState.Notify(nil, ("⏱ متبقٍ على نهاية المناوبة: %d دقيقة"):format(minutes), minutes <= 10 and "danger" or "warn")
			end
		end
		if remaining <= 0 then
			Coop.EndShift("TimeUp")
			break
		end
	end
end

function Coop.StartShift()
	setState("Shift")
	local now = workspace:GetServerTimeNow()
	ReplicatedStorage:SetAttribute("ShiftStartTime", now)
	ReplicatedStorage:SetAttribute("ShiftEndTime", now + Config.ShiftDuration)
	Coop.SetObjective("استمعوا للاسلكي — ثم توجّهوا إلى غرفة الأمن SEC-01")
	local ev = bindable("ShiftStarted")
	if ev then
		ev:Fire()
	end
	task.spawn(introRadio, #Players:GetPlayers() == 1)
	task.spawn(timerLoop)
end

function Coop.StartDescent()
	if getState() ~= "Lobby" then
		return
	end
	setState("Descent")
	Remotes.Event("DescentCutscene"):FireAllClients(Config.DescentDuration)
	task.delay(Config.DescentDuration - 1.5, function()
		for i, p in ipairs(Players:GetPlayers()) do
			Coop.SendToFacility(p, i)
		end
	end)
	task.delay(Config.DescentDuration, Coop.StartShift)
end

-- reason: "TimeUp" | أي سبب آخر يرسله EndingManager في الجزء الثالث
function Coop.EndShift(reason)
	if getState() ~= "Shift" then
		return
	end
	setState("ShiftOver")
	ReplicatedStorage:SetAttribute("ShiftEndReason", reason)
	local ev = bindable("ShiftTimeUp")
	if ev then
		ev:Fire(reason)
	end
	task.delay(0.5, function()
		if not ReplicatedStorage:GetAttribute("EndingHandled") then
			Coop.Radio("أبو صالح", "انتهت المناوبة... لكن المصعد لم يصل بعد.", { Style = "Glitch" })
			PlayerState.Notify(nil, "انتهت مدة المناوبة.", "warn")
		end
	end)
end

---------------------------------------------------------------------
-- محاولة البدء
---------------------------------------------------------------------
local function tryStart()
	if getState() ~= "Lobby" or startingCountdown then
		return
	end
	if allReady() then
		startingCountdown = true
		PlayerState.Notify(nil, "جميع أعضاء الفريق جاهزون — النزول خلال 3 ثوانٍ...", "ok")
		task.delay(3, function()
			startingCountdown = false
			if allReady() then
				Coop.StartDescent()
			end
		end)
	end
end

-- العودة لغرفة الإيجاز لمناوبة جديدة (يستدعيها GameServer بعد إعادة بناء الماب)
function Coop.ResetToLobby()
	startingCountdown = false
	setState("Lobby")
	ReplicatedStorage:SetAttribute("ShiftStartTime", nil)
	ReplicatedStorage:SetAttribute("ShiftEndTime", nil)
	ReplicatedStorage:SetAttribute("ShiftEndReason", nil)
	Coop.SetObjective("اقرأوا أمر المناوبة على الطاولة، ثم اضغطوا (جاهز)")
	for _, p in ipairs(Players:GetPlayers()) do
		p:SetAttribute("Ready", false)
		p.RespawnLocation = MapBuilder.LobbySpawn
		task.spawn(function()
			p:LoadCharacter()
		end)
	end
end

---------------------------------------------------------------------
-- Init
---------------------------------------------------------------------
function Coop.Init(playerState, mapBuilder)
	PlayerState = playerState
	MapBuilder = mapBuilder
	setState("Lobby")
	Coop.SetObjective("اقرأوا أمر المناوبة على الطاولة، ثم اضغطوا (جاهز)")

	local function onPlayerAdded(p)
		if #Players:GetPlayers() > Config.MaxPlayers then
			p:Kick("الفريق مكتمل — الحد الأقصى " .. Config.MaxPlayers .. " أعضاء.")
			return
		end
		table.insert(joinOrder, p)
		updateHost()
		local state = getState()
		if state == "Shift" or state == "Descent" then
			p.RespawnLocation = MapBuilder.FacilitySpawn
			PlayerState.InShift[p] = true
			task.delay(4, function()
				if p.Parent then
					PlayerState.Notify(nil, "انضمام " .. p.DisplayName .. " إلى المناوبة عبر المصعد.", "info")
				end
			end)
		else
			p.RespawnLocation = MapBuilder.LobbySpawn
		end
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, p in ipairs(Players:GetPlayers()) do
		onPlayerAdded(p)
	end

	Players.PlayerRemoving:Connect(function(p)
		for i, q in ipairs(joinOrder) do
			if q == p then
				table.remove(joinOrder, i)
				break
			end
		end
		task.defer(function()
			updateHost()
			tryStart()
		end)
	end)

	Remotes.Event("ReadyUp").OnServerEvent:Connect(function(p)
		if getState() ~= "Lobby" then
			return
		end
		p:SetAttribute("Ready", not p:GetAttribute("Ready"))
		tryStart()
	end)

	Remotes.Event("ForceStart").OnServerEvent:Connect(function(p)
		if getState() ~= "Lobby" then
			return
		end
		if ReplicatedStorage:GetAttribute("HostUserId") ~= p.UserId then
			PlayerState.Notify(p, "فقط قائد الفريق يمكنه بدء النزول.", "warn")
			return
		end
		Coop.StartDescent()
	end)
end

return Coop
