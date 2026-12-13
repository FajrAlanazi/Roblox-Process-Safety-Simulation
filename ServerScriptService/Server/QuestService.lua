--[[
	المكان: ServerScriptService > Server > QuestService   (ModuleScript)
	العمود الفقري للمهام: حالة المهام (تُنسخ للكلاينت عبر ReplicatedStorage > QuestState)،
	تسلسل الفصول (المهمة 1 → 2 → 3 → كشف غرفة التحكم → المصعد)،
	وأدوات مساعدة تستخدمها كل المهام (ProximityPrompt، مؤثرات، لاعبون داخل غرفة...).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))

local Quest = {}
local Registry
local state
local modules = {} -- وحدات المهام المسجلة { Setup = fn, Reset = fn, Activate = fn }
local connections = {}

Quest.MainOrder = { "Q1", "Q2", "Q3" }
Quest.MainNames = {
	Q1 = "صمام التنفيس المعطل",
	Q2 = "تصريح العمل الضائع",
	Q3 = "عطل 54",
}
Quest.SideIds = { "SQ1", "SQ2", "SQ3", "SQ4", "SQ5" }
Quest.SideNames = {
	SQ1 = "البصمات الزرقاء",
	SQ2 = "الخوذات السبع",
	SQ3 = "مناوبات سالم",
	SQ4 = "المسجل الأسود",
	SQ5 = "تحت الطين",
}

---------------------------------------------------------------------
-- الحالة
---------------------------------------------------------------------
local function ensureState()
	state = ReplicatedStorage:FindFirstChild("QuestState")
	if not state then
		state = Instance.new("Folder")
		state.Name = "QuestState"
		state.Parent = ReplicatedStorage
	end
end

function Quest.ResetState()
	ensureState()
	for _, id in ipairs(Quest.MainOrder) do
		state:SetAttribute(id, "Locked")
		state:SetAttribute(id .. "_Step", "")
	end
	for _, id in ipairs(Quest.SideIds) do
		state:SetAttribute(id, "Hidden")
		state:SetAttribute(id .. "_Step", "")
	end
	state:SetAttribute("Chapter", 0)
	state:SetAttribute("ElevatorReady", false)
	state:SetAttribute("BodyFound", false)
end

function Quest.Get(id)
	return state:GetAttribute(id)
end

function Quest.Set(id, value)
	state:SetAttribute(id, value)
end

function Quest.Step(id, text)
	state:SetAttribute(id .. "_Step", text or "")
end

function Quest.IsDone(id)
	return state:GetAttribute(id) == "Done"
end

function Quest.AllMainDone()
	for _, id in ipairs(Quest.MainOrder) do
		if not Quest.IsDone(id) then
			return false
		end
	end
	return true
end

function Quest.InShift()
	return ReplicatedStorage:GetAttribute("GameState") == "Shift"
end

---------------------------------------------------------------------
-- أدوات
---------------------------------------------------------------------
function Quest.Objective(text)
	Registry.Coop.SetObjective(text)
end

function Quest.Radio(speaker, text, opts)
	Registry.Coop.Radio(speaker, text, opts)
end

function Quest.Notify(target, text, kind)
	Registry.PlayerState.Notify(target, text, kind)
end

-- مؤثر للكلاينت: targets = player | {players} | nil (الكل)
function Quest.Effect(targets, name, payload)
	local ev = Remotes.Event("QuestEvent")
	if targets == nil then
		ev:FireAllClients(name, payload or {})
	elseif typeof(targets) == "Instance" then
		ev:FireClient(targets, name, payload or {})
	else
		for _, p in ipairs(targets) do
			ev:FireClient(p, name, payload or {})
		end
	end
end

-- ProximityPrompt جاهز. opts: Action, Object, Hold, Distance, Name
function Quest.Prompt(part, opts, callback)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = opts.Name or "QuestPrompt"
	prompt.ActionText = opts.Action or "تفاعل"
	prompt.ObjectText = opts.Object or ""
	prompt.HoldDuration = opts.Hold or 0.5
	prompt.MaxActivationDistance = opts.Distance or 9
	prompt.RequiresLineOfSight = false
	prompt.Enabled = opts.Enabled ~= false
	prompt.Parent = part
	if callback then
		prompt.Triggered:Connect(function(player)
			if not Quest.InShift() and not opts.AllowOutsideShift then
				return
			end
			callback(player, prompt)
		end)
	end
	return prompt
end

function Quest.Room(id)
	return Registry.MapBuilder.GetRoom(id)
end

function Quest.NewPart(parent, props)
	return Registry.MapBuilder.NewPart(parent, props)
end

function Quest.ShiftPlayers()
	local list = {}
	for p in pairs(Registry.PlayerState.InShift) do
		if p.Parent then
			table.insert(list, p)
		end
	end
	return list
end

function Quest.PlayersInRoom(roomId, margin)
	local room = Quest.Room(roomId)
	local list = {}
	if not room then
		return list
	end
	margin = margin or 0
	local center = room.Model:GetAttribute("Center")
	local size = room.Model:GetAttribute("Size")
	for _, p in ipairs(Quest.ShiftPlayers()) do
		local root = Registry.PlayerState.GetRoot(p)
		if root then
			local d = root.Position - center
			if math.abs(d.X) <= size.X / 2 + margin and math.abs(d.Y) <= size.Y / 2 + 3 and math.abs(d.Z) <= size.Z / 2 + margin then
				table.insert(list, p)
			end
		end
	end
	return list
end

function Quest.PlayersNear(position, radius)
	local list = {}
	for _, p in ipairs(Quest.ShiftPlayers()) do
		local root = Registry.PlayerState.GetRoot(p)
		if root and (root.Position - position).Magnitude <= radius then
			table.insert(list, p)
		end
	end
	return list
end

function Quest.Track(conn)
	table.insert(connections, conn)
	return conn
end

---------------------------------------------------------------------
-- تسلسل الفصول
---------------------------------------------------------------------
function Quest.Activate(id)
	if state:GetAttribute(id) ~= "Locked" then
		return
	end
	state:SetAttribute(id, "Active")
	local m = modules[id]
	if m and m.Activate then
		task.spawn(m.Activate)
	end
end

function Quest.CompleteMain(id)
	if Quest.IsDone(id) then
		return
	end
	state:SetAttribute(id, "Done")
	Quest.Step(id, "✔ مكتملة")
	Quest.Notify(nil, "✔ مهمة مكتملة: " .. Quest.MainNames[id], "ok")
	local bindables = ServerStorage:FindFirstChild("GameBindables")
	if bindables then
		bindables.QuestCompleted:Fire(id)
	end
	state:SetAttribute("Chapter", (state:GetAttribute("Chapter") or 0) + 1)
	task.delay(4, function()
		if not Quest.InShift() then
			return
		end
		if id == "Q1" then
			Quest.Activate("Q2")
		elseif id == "Q2" then
			Quest.Activate("Q3")
		elseif id == "Q3" then
			if Registry.AbuSaleh then
				Registry.AbuSaleh.ChapterThree()
			end
		end
	end)
end

-- اكتشاف مهمة جانبية (تظهر في القائمة)
function Quest.DiscoverSide(id, stepText)
	if state:GetAttribute(id) == "Hidden" then
		state:SetAttribute(id, "Found")
		Quest.Notify(nil, "◇ قصة جديدة: " .. Quest.SideNames[id], "info")
	end
	if stepText then
		Quest.Step(id, stepText)
	end
end

function Quest.CompleteSide(id, player, docId)
	if Quest.IsDone(id) then
		return
	end
	state:SetAttribute(id, "Done")
	Quest.Step(id, "★ الدليل في الأرشيف")
	if docId then
		Registry.Documents.Grant(player, docId)
	end
end

---------------------------------------------------------------------
-- التسجيل والتهيئة
---------------------------------------------------------------------
function Quest.Register(id, module)
	modules[id] = module
end

-- تُستدعى بعد كل بناء للماب
function Quest.SetupAll()
	for _, c in ipairs(connections) do
		c:Disconnect()
	end
	connections = {}
	Quest.ResetState()
	for id, m in pairs(modules) do
		if m.Reset then
			m.Reset()
		end
		if m.Setup then
			local ok, err = pcall(m.Setup, Quest)
			if not ok then
				warn("[QuestService] فشل تجهيز " .. id .. ": " .. tostring(err))
			end
		end
	end
end

function Quest.Init(registry)
	Registry = registry
	ensureState()
	Quest.ResetState()

	local bindables = ServerStorage:WaitForChild("GameBindables")
	bindables.ShiftStarted.Event:Connect(function()
		-- المهمة 1 تبدأ بعد رسائل أبو صالح التعريفية
		task.delay(50, function()
			if Quest.InShift() then
				Quest.Activate("Q1")
			end
		end)
	end)
end

return Quest
