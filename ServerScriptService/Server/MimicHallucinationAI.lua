--[[
	المكان: ServerScriptService > Server > MimicHallucinationAI   (ModuleScript)
	القرين / المنتحل — ذكاء محلي 100% (بدون HttpService ولا API):
	- يظهر عند هلوسة ≥ 60% بنسخة من أفاتار:
	    • اللاعب نفسه (الفردي دائماً، والجماعي بنسبة 40%) → يقف خلف الزجاج أو آخر الممر ويقلّد حركاتك بتأخير 1.5 ث
	    • أو أحد الزملاء باسم مشابه
	- لا يطارد ولا يمسك. يستدرج هندسياً:
	    • يقف عند صمام/لوحة خاطئة (حسب حالة المهام الآن) ويؤشر عليها
	    • أو يخلع "قناعه" أمامك وسط التسرب
	    • إذا اقتربت جداً: يميل رأسه بزاوية غريبة ثم يتلاشى لدخان أسود (على الكلاينت)
	- يحلل رسائلك في الشات عبر MimicIntentEngine ويرد حسب غرفتك ومهمتك وقناعك وتركيز الغاز.
	- قرين النفس يرسل لزملائك (إذا كانت هلوستهم ≥ 45%) رسائل وهمية تظهر وكأنها منك.
	- يراه المستهدف فقط (الكلاينتات الأخرى تخفيه محلياً).
]]

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Engine = require(script.Parent:WaitForChild("MimicIntentEngine"))

local Mimic = {}
local Registry
local MC = Config.Mimic
local rng = Random.new()
local active = {} -- [target] = entry
local nextAllowed = {}
local folder

local DANGER_ROOMS = { "AcidReactor", "XRFLab", "CollapsedTunnel", "Decompression", "ElectricalRoom", "MixingRoom" }

---------------------------------------------------------------------
-- أدوات
---------------------------------------------------------------------
local function chars(s)
	local t = {}
	for _, c in utf8.codes(s) do
		table.insert(t, utf8.char(c))
	end
	return t
end

local function similarName(name)
	local c = chars(name)
	if #c < 2 then
		return name .. "ـ"
	end
	local mode = rng:NextInteger(1, 3)
	if mode == 1 then
		local k = rng:NextInteger(1, #c - 1)
		c[k], c[k + 1] = c[k + 1], c[k]
	elseif mode == 2 then
		local k = rng:NextInteger(1, #c)
		table.insert(c, k, c[k])
	else
		table.insert(c, "ـ")
	end
	return table.concat(c)
end

local function roomAt(pos)
	for id, room in pairs(Registry.MapBuilder.Rooms) do
		local center = room.Model:GetAttribute("Center")
		local size = room.Model:GetAttribute("Size")
		if center and size then
			local d = pos - center
			if math.abs(d.X) <= size.X / 2 and math.abs(d.Y) <= size.Y / 2 + 2 and math.abs(d.Z) <= size.Z / 2 then
				return id, room
			end
		end
	end
	return nil, nil
end

local function roomName(id)
	local room = id and Registry.MapBuilder.GetRoom(id)
	return room and room.Model:GetAttribute("DisplayName") or "الممر الرئيسي"
end

local function nearestDanger(pos, exclude)
	local bestId, bestD = nil, math.huge
	for _, id in ipairs(DANGER_ROOMS) do
		local room = Registry.MapBuilder.GetRoom(id)
		if room and id ~= exclude then
			local d = (room.Model:GetAttribute("Center") - pos).Magnitude
			if d < bestD then
				bestId, bestD = id, d
			end
		end
	end
	return bestId
end

local function activeQuest()
	local qs = ReplicatedStorage:FindFirstChild("QuestState")
	if not qs then
		return nil
	end
	for _, id in ipairs({ "Q1", "Q2", "Q3" }) do
		if qs:GetAttribute(id) == "Active" then
			return id
		end
	end
	return nil
end

-- العنصر الخاطئ الأقرب (من وحدات المهام)
local function findLure(pos)
	local best, bestKind, bestD = nil, nil, MC.LureSearchRadius
	for _, m in pairs(Registry.QuestModules or {}) do
		if m.LureTarget then
			local ok, part, kind = pcall(m.LureTarget)
			if ok and part and part.Parent then
				local d = (part.Position - pos).Magnitude
				if d < bestD then
					best, bestKind, bestD = part, kind, d
				end
			end
		end
	end
	return best, bestKind
end

local function contextFor(target, entry)
	local root = Registry.PlayerState.GetRoot(target)
	local pos = root and root.Position or Vector3.zero
	local roomId = roomAt(pos)
	local dangerId = nearestDanger(pos, nil)
	local lurePart, lureKind = nil, nil
	if entry and entry.LurePart and entry.LurePart.Parent then
		lurePart, lureKind = entry.LurePart, entry.LureKind
	else
		lurePart, lureKind = findLure(pos)
	end
	local lureRoom = lurePart and roomAt(lurePart.Position)
	return {
		RoomId = roomId,
		RoomName = roomName(roomId),
		Masked = target:GetAttribute("MaskOn") == true,
		PPM = target:GetAttribute("GasPPM") or 0,
		ActiveQuest = activeQuest(),
		DangerRoomName = roomName(dangerId),
		LureKind = lureKind,
		LureRoomName = lureRoom and roomName(lureRoom) or roomName(dangerId),
		FakeName = entry and entry.FakeName or target.DisplayName,
		SelfMode = entry and entry.Mode == "Self" or false,
	}
end

---------------------------------------------------------------------
-- النسخة
---------------------------------------------------------------------
local function cloneAvatar(source)
	local char = source.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local model
	if hum then
		local ok, desc = pcall(function()
			return hum:GetAppliedDescription()
		end)
		if ok and desc then
			local ok2, m = pcall(function()
				return Players:CreateHumanoidModelFromDescription(desc, hum.RigType)
			end)
			if ok2 then
				model = m
			end
		end
	end
	if not model and source.UserId > 0 then
		local ok, m = pcall(function()
			return Players:CreateHumanoidModelFromUserId(source.UserId)
		end)
		if ok then
			model = m
		end
	end
	return model
end

local function rayParams(extra)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local list = { folder }
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	for _, e in ipairs(extra or {}) do
		table.insert(list, e)
	end
	params.FilterDescendantsInstances = list
	return params
end

local function floorAt(pos)
	local hit = workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -40, 0), rayParams())
	return hit and hit.Position.Y or Config.FacilityY
end

-- نقطة أمام اللاعب لا تخترق الجدران
local function aheadOf(root, dist)
	local look = root.CFrame.LookVector
	local dir = Vector3.new(look.X, 0, look.Z)
	if dir.Magnitude < 0.1 then
		dir = Vector3.new(1, 0, 0)
	end
	dir = dir.Unit
	local hit = workspace:Raycast(root.Position, dir * dist, rayParams())
	local p = hit and (hit.Position - dir * 2.5) or (root.Position + dir * dist)
	return Vector3.new(p.X, floorAt(p), p.Z)
end

-- خلف أقرب زجاج (غرفة التحكم أو حجرة XRF)
local function behindGlass(root)
	local best, bestD = nil, 70
	local candidates = {}
	local ctl = Registry.MapBuilder.GetRoom("ControlRoom")
	if ctl and ctl.Model:FindFirstChild("ObservationGlass") then
		table.insert(candidates, ctl.Model.ObservationGlass)
	end
	local xrf = Registry.MapBuilder.GetRoom("XRFLab")
	if xrf then
		for _, d in ipairs(xrf.Model:GetChildren()) do
			if d.Name == "XRF_ChamberWall" then
				table.insert(candidates, d)
			end
		end
	end
	for _, g in ipairs(candidates) do
		local d = (g.Position - root.Position).Magnitude
		if d < bestD then
			best, bestD = g, d
		end
	end
	if not best then
		return nil
	end
	-- الجهة المقابلة من الزجاج بالنسبة للاعب
	local rel = best.CFrame:PointToObjectSpace(root.Position)
	local thinAxis = (best.Size.X < best.Size.Z) and "X" or "Z"
	local offset
	if thinAxis == "X" then
		offset = best.CFrame:VectorToWorldSpace(Vector3.new(rel.X > 0 and -3 or 3, 0, 0))
	else
		offset = best.CFrame:VectorToWorldSpace(Vector3.new(0, 0, rel.Z > 0 and -3 or 3))
	end
	local p = best.Position + offset
	return Vector3.new(p.X, floorAt(p), p.Z)
end

local function corridorEnd(root)
	local bounds = Registry.MapBuilder.CorridorBounds
	local look = root.CFrame.LookVector
	local x
	if bounds then
		local dir = look.X >= 0 and 1 or -1
		x = math.clamp(root.Position.X + dir * rng:NextNumber(30, 45), bounds.X0 + 4, bounds.X1 - 4)
	else
		x = root.Position.X + 35
	end
	local p = Vector3.new(x, Config.FacilityY, rng:NextNumber(-4, 4))
	return Vector3.new(p.X, floorAt(p), p.Z)
end

---------------------------------------------------------------------
-- الظهور
---------------------------------------------------------------------
local function despawn(target, reason)
	local entry = active[target]
	if not entry then
		return
	end
	active[target] = nil
	nextAllowed[target] = os.clock() + rng:NextNumber(MC.CooldownMin, MC.CooldownMax)
	local model = entry.Model
	if model and model.Parent then
		if reason == "Lit" or reason == "Dissolve" then
			task.delay(1.6, function()
				if model then
					model:Destroy()
				end
			end)
		else
			model:Destroy()
		end
	end
end

local function spawnFor(target)
	local root = Registry.PlayerState.GetRoot(target)
	if not root then
		return
	end
	local teammates = {}
	for p in pairs(Registry.PlayerState.InShift) do
		if p ~= target and p.Parent and p.Character then
			table.insert(teammates, p)
		end
	end
	local selfMode = #teammates == 0 or rng:NextNumber() < MC.SelfChanceCoop
	local source = selfMode and target or teammates[rng:NextInteger(1, #teammates)]
	local model = cloneAvatar(source)
	if not model then
		return
	end

	-- اختيار السلوك والمكان
	local behavior, pos, pointAt, lurePart, lureKind
	local inGas = (target:GetAttribute("GasPPM") or 0) >= Config.Gas.WarningPPM
	if target:GetAttribute("MaskOn") and inGas then
		behavior = "MaskOff"
		pos = aheadOf(root, rng:NextNumber(10, 14))
	elseif selfMode and rng:NextNumber() < 0.5 then
		-- قرين النفس: خلف الزجاج أو آخر الممر ويقلّدك
		behavior = "Mirror"
		pos = behindGlass(root) or corridorEnd(root)
	else
		lurePart, lureKind = findLure(root.Position)
		if lurePart then
			behavior = "Point"
			local toTarget = Vector3.new(root.Position.X - lurePart.Position.X, 0, root.Position.Z - lurePart.Position.Z)
			if toTarget.Magnitude < 0.1 then
				toTarget = Vector3.new(1, 0, 0)
			end
			local p = lurePart.Position + toTarget.Unit * 3.5 + Vector3.new(toTarget.Unit.Z, 0, -toTarget.Unit.X) * 2
			pos = Vector3.new(p.X, floorAt(p), p.Z)
			pointAt = lurePart.Position
		elseif selfMode then
			behavior = "Mirror"
			pos = behindGlass(root) or corridorEnd(root)
		else
			behavior = "Point"
			pos = corridorEnd(root)
			local dangerId = nearestDanger(pos, nil)
			local room = dangerId and Registry.MapBuilder.GetRoom(dangerId)
			pointAt = room and room.Model:GetAttribute("DoorPosition") + Vector3.new(0, 4, 0) or (pos + Vector3.new(10, 3, 0))
		end
	end

	local fakeName = selfMode and target.DisplayName or similarName(source.DisplayName)
	model.Name = "Mimic_" .. target.UserId
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayName = fakeName
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
		hum.NameDisplayDistance = 60
		hum.BreakJointsOnDeath = false
		hum.MaxHealth = math.huge
		hum.Health = math.huge
		hum.PlatformStand = true
	end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = true
			d.CanTouch = false
		end
	end
	local hrp = model:FindFirstChild("HumanoidRootPart")
	if hrp then
		hrp.Anchored = true
	end
	-- ارتفاع الوقوف فوق الأرض
	local hip = (hum and hum.HipHeight or 2) + (hrp and hrp.Size.Y / 2 or 1)
	local standPos = pos + Vector3.new(0, hip, 0)
	local anchor = CFrame.lookAt(standPos, Vector3.new(root.Position.X, standPos.Y, root.Position.Z))
	model:PivotTo(anchor)

	model:SetAttribute("TargetUserId", target.UserId)
	model:SetAttribute("SourceUserId", source.UserId)
	model:SetAttribute("FakeName", fakeName)
	model:SetAttribute("Mode", selfMode and "Self" or "Teammate")
	model:SetAttribute("Behavior", behavior)
	model:SetAttribute("AnchorCF", anchor)
	if pointAt then
		model:SetAttribute("PointAt", pointAt)
	end
	CollectionService:AddTag(model, "Mimic")
	model.Parent = folder

	active[target] = {
		Model = model,
		Source = source,
		FakeName = fakeName,
		Mode = selfMode and "Self" or "Teammate",
		Behavior = behavior,
		LurePart = lurePart,
		LureKind = lureKind,
		Spawned = os.clock(),
		NextSpeak = os.clock() + rng:NextNumber(3, 5),
		FakeChatsLeft = selfMode and MC.FakeChatPerSpawn or 0,
		NextFakeChat = os.clock() + rng:NextNumber(8, 15),
	}
end

---------------------------------------------------------------------
-- الكلام
---------------------------------------------------------------------
local function speak(target, entry, text)
	if not entry.Model or not entry.Model.Parent then
		return
	end
	Remotes.Event("MimicSpeak"):FireClient(target, {
		Model = entry.Model,
		Text = text,
		SourceUserId = entry.Source.UserId,
		FakeName = entry.FakeName,
		Mode = entry.Mode,
	})
end

local function onTargetChat(target, message)
	local entry = active[target]
	if not entry or type(message) ~= "string" or message:sub(1, 1) == "/" then
		return
	end
	local intent = Engine.DetectIntent(message)
	local ctx = contextFor(target, entry)
	local reply = Engine.Reply(intent, ctx)
	entry.NextSpeak = os.clock() + rng:NextNumber(MC.SpeakIntervalMin, MC.SpeakIntervalMax)
	task.delay(rng:NextNumber(MC.ReplyDelayMin, MC.ReplyDelayMax), function()
		if active[target] == entry then
			speak(target, entry, reply)
		end
	end)
end

local function sendFakeTeamChat(target, entry)
	local ctx = contextFor(target, entry)
	local line = Engine.FakeTeamLine(ctx)
	local ev = Remotes.Event("MimicFakeChat")
	for p in pairs(Registry.PlayerState.InShift) do
		if p ~= target and p.Parent and (p:GetAttribute("Hallucination") or 0) >= MC.FakeChatThreshold then
			ev:FireClient(p, { FromUserId = target.UserId, Name = target.DisplayName, Text = line })
		end
	end
end

---------------------------------------------------------------------
-- الحلقة
---------------------------------------------------------------------
local function tick()
	local now = os.clock()
	for target, entry in pairs(active) do
		local root = Registry.PlayerState.GetRoot(target)
		if not target.Parent or not entry.Model or not entry.Model.Parent or not root then
			despawn(target, "Gone")
		elseif now - entry.Spawned > MC.Lifetime or (target:GetAttribute("Hallucination") or 0) < MC.Threshold - 10 then
			despawn(target, "Timeout")
		else
			if now >= entry.NextSpeak then
				entry.NextSpeak = now + rng:NextNumber(MC.SpeakIntervalMin, MC.SpeakIntervalMax)
				speak(target, entry, Engine.Ambient(contextFor(target, entry)))
			end
			if entry.FakeChatsLeft > 0 and now >= entry.NextFakeChat then
				entry.FakeChatsLeft -= 1
				sendFakeTeamChat(target, entry)
			end
		end
	end

	if ReplicatedStorage:GetAttribute("GameState") ~= "Shift" then
		return
	end
	for target in pairs(Registry.PlayerState.InShift) do
		if target.Parent and not active[target] and (target:GetAttribute("Hallucination") or 0) >= MC.Threshold and now >= (nextAllowed[target] or 0) and not target:GetAttribute("WatchingCCTV") then
			spawnFor(target)
		end
	end
end

function Mimic.Clear()
	for target in pairs(active) do
		despawn(target, "Reset")
	end
	active = {}
	nextAllowed = {}
end

function Mimic.Setup()
	Mimic.Clear()
	folder = Instance.new("Folder")
	folder.Name = "Mimics"
	folder.Parent = Registry.MapBuilder.Folders.Facility
end

function Mimic.Init(registry)
	Registry = registry
	Mimic.Setup()

	local function hookPlayer(p)
		p.Chatted:Connect(function(msg)
			onTargetChat(p, msg)
		end)
	end
	for _, p in ipairs(Players:GetPlayers()) do
		hookPlayer(p)
	end
	Players.PlayerAdded:Connect(hookPlayer)
	Players.PlayerRemoving:Connect(function(p)
		despawn(p, "Gone")
		nextAllowed[p] = nil
	end)

	-- طرد بالكشاف
	Remotes.Event("MimicLit").OnServerEvent:Connect(function(player, model)
		local entry = active[player]
		if not entry or entry.Model ~= model or not player:GetAttribute("Flashlight") then
			return
		end
		local root = Registry.PlayerState.GetRoot(player)
		if not root or (model:GetPivot().Position - root.Position).Magnitude > MC.FlashlightRange + 5 then
			return
		end
		Registry.PlayerState.AddHallucination(player, -MC.BanishReward)
		despawn(player, "Lit")
	end)

	-- تلاشٍ عند الاقتراب (بدون أي ضرر)
	Remotes.Event("MimicDissolve").OnServerEvent:Connect(function(player, model)
		local entry = active[player]
		if not entry or entry.Model ~= model then
			return
		end
		local root = Registry.PlayerState.GetRoot(player)
		if not root or (model:GetPivot().Position - root.Position).Magnitude > MC.DissolveDistance + 6 then
			return
		end
		despawn(player, "Dissolve")
	end)

	task.spawn(function()
		while true do
			task.wait(0.5)
			local ok, err = pcall(tick)
			if not ok then
				warn("[MimicHallucinationAI] " .. tostring(err))
			end
		end
	end)
end

return Mimic
