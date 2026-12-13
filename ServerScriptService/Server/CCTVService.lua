--[[
	المكان: ServerScriptService > Server > CCTVService   (ModuleScript)
	نظام كاميرات المراقبة والإبلاغ عن الشذوذ:
	- كل كاميرا Part عليه Tag "CCTVCamera" (يبنيها MapBuilder).
	- شاشة المراقبة Part عليه Tag "CCTVTerminal" → ProximityPrompt يفتح الشاشة.
	- السيرفر يولّد شذوذاً حقيقياً (يراه كل الفريق في الكاميرات وفي الواقع)
	  من 4 أنواع: جسم غريب / حركة غير طبيعية / ظل متسلل / تسرب غاز.
	- البلاغ الصحيح يخفض هلوسة الفريق، الخاطئ يرفع هلوسة المبلّغ،
	  والشذوذ المُهمَل يرفع هلوسة الجميع.
]]

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Silhouette = require(Shared:WaitForChild("Silhouette"))

local CCTV = {}
local PlayerState, Coop
local rng = Random.new()
local active = {} -- [camId] = { Model, Type, SpawnTime, Tween }
local lastReport = {}

local CC = Config.CCTV

local function typeLabel(typeId)
	for _, t in ipairs(CC.Types) do
		if t.Id == typeId then
			return t.Label
		end
	end
	return typeId
end

function CCTV.GetCameras()
	local cams = {}
	for _, c in ipairs(CollectionService:GetTagged("CCTVCamera")) do
		if c:IsDescendantOf(workspace) then
			table.insert(cams, c)
		end
	end
	table.sort(cams, function(a, b)
		return (a:GetAttribute("CamId") or "") < (b:GetAttribute("CamId") or "")
	end)
	return cams
end

local function findCamera(camId)
	for _, c in ipairs(CCTV.GetCameras()) do
		if c:GetAttribute("CamId") == camId then
			return c
		end
	end
	return nil
end

---------------------------------------------------------------------
-- بناء الشذوذ
---------------------------------------------------------------------
local function basicPart(parent, props)
	local p = Instance.new("Part")
	if props.Shape then
		p.Shape = props.Shape
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		if k ~= "Shape" then
			p[k] = v
		end
	end
	p.Parent = parent
	return p
end

local function floorPointFor(cam)
	local look = cam.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.05 then
		flat = Vector3.new(0, 0, 1)
	end
	flat = flat.Unit
	local dist = rng:NextNumber(9, 16)
	local start = cam.Position + flat * dist + Vector3.new(rng:NextNumber(-3, 3), 0, 0)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude = { workspace.Facility.Anomalies }
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character then
			table.insert(exclude, plr.Character)
		end
	end
	params.FilterDescendantsInstances = exclude
	local result = workspace:Raycast(start, Vector3.new(0, -40, 0), params)
	local y = result and result.Position.Y or Config.FacilityY
	local point = Vector3.new(start.X, y, start.Z)
	-- الشذوذ يواجه الكاميرا
	local facing = Vector3.new(cam.Position.X, y, cam.Position.Z)
	if (facing - point).Magnitude < 0.1 then
		facing = point + Vector3.new(0, 0, -1)
	end
	return CFrame.lookAt(point, facing)
end

local Builders = {}

Builders.ForeignObject = function(model, base)
	local variant = rng:NextInteger(1, 3)
	if variant == 1 then
		-- خوذة عامل صفراء في مكان مستحيل
		basicPart(model, { Name = "Helmet", Shape = Enum.PartType.Ball, Size = Vector3.new(2.2, 2.2, 2.2), CFrame = base * CFrame.new(0, 0.5, 0), Color = Color3.fromRGB(230, 190, 30), Material = Enum.Material.SmoothPlastic })
		basicPart(model, { Name = "Brim", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, 2.8, 2.8), CFrame = base * CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(230, 190, 30) })
	elseif variant == 2 then
		-- دمية طفل جالسة
		basicPart(model, { Name = "DollBody", Size = Vector3.new(1, 1.2, 0.7), CFrame = base * CFrame.new(0, 0.6, 0), Color = Color3.fromRGB(190, 120, 140), Material = Enum.Material.Fabric })
		basicPart(model, { Name = "DollHead", Shape = Enum.PartType.Ball, Size = Vector3.new(0.9, 0.9, 0.9), CFrame = base * CFrame.new(0, 1.6, 0) * CFrame.Angles(0, 0, 0.4), Color = Color3.fromRGB(235, 215, 195) })
		for _, sx in ipairs({ -0.18, 0.18 }) do
			basicPart(model, { Name = "DollEye", Shape = Enum.PartType.Ball, Size = Vector3.new(0.12, 0.12, 0.12), CFrame = base * CFrame.new(sx, 1.68, -0.42), Color = Color3.new(0, 0, 0) })
		end
	else
		-- كرسي مقلوب على السقف تقريباً (معلّق)
		local c = base * CFrame.new(0, 7, 0) * CFrame.Angles(math.rad(180), 0, 0)
		basicPart(model, { Name = "ChairSeat", Size = Vector3.new(2, 0.3, 2), CFrame = c, Color = Color3.fromRGB(60, 60, 60), Material = Enum.Material.Metal })
		basicPart(model, { Name = "ChairBack", Size = Vector3.new(2, 2, 0.3), CFrame = c * CFrame.new(0, 1, 0.85), Color = Color3.fromRGB(60, 60, 60), Material = Enum.Material.Metal })
	end
	return nil
end

Builders.AbnormalMovement = function(model, base)
	local barrel = basicPart(model, {
		Name = "MovingBarrel",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(3.4, 2.4, 2.4),
		CFrame = base * CFrame.new(-3, 1.7, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(40, 70, 110),
		Material = Enum.Material.Metal,
	})
	local tween = TweenService:Create(barrel, TweenInfo.new(3.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
		CFrame = base * CFrame.new(3, 1.7, 0) * CFrame.Angles(0, 0, math.rad(90)) * CFrame.Angles(math.rad(25), 0, 0),
	})
	tween:Play()
	return tween
end

Builders.LurkingShadow = function(model, base)
	Silhouette.build(base * CFrame.new(rng:NextNumber(-2, 2), 0, 0), { Parent = model, Scale = rng:NextNumber(1.05, 1.3), Transparency = 0.08, Eyes = rng:NextNumber() < 0.5 })
	return nil
end

Builders.GasLeak = function(model, base)
	local pipe = basicPart(model, {
		Name = "LeakingPipe",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(4, 0.9, 0.9),
		CFrame = base * CFrame.new(0, 0.6, 0),
		Color = Color3.fromRGB(110, 70, 45),
		Material = Enum.Material.CorrodedMetal,
	})
	local smoke = Instance.new("Smoke")
	smoke.Color = Color3.fromRGB(200, 210, 120)
	smoke.Opacity = 0.35
	smoke.RiseVelocity = 3
	smoke.Size = 4
	smoke.Parent = pipe
	-- منطقة غاز حقيقية صغيرة
	local zone = basicPart(model, {
		Name = "AnomalyGasZone",
		Size = Vector3.new(12, 10, 12),
		CFrame = base * CFrame.new(0, 5, 0),
		Transparency = 1,
	})
	zone:SetAttribute("PPM", 65)
	zone:SetAttribute("Falloff", true)
	CollectionService:AddTag(zone, "GasZone")
	return nil
end

local function spawnAnomaly(forcedType, forcedCam)
	local cams = CCTV.GetCameras()
	local free = {}
	for _, c in ipairs(cams) do
		if not active[c:GetAttribute("CamId")] then
			table.insert(free, c)
		end
	end
	if #free == 0 then
		return nil
	end
	local cam = forcedCam or free[rng:NextInteger(1, #free)]
	local camId = cam:GetAttribute("CamId")
	local typeDef = CC.Types[rng:NextInteger(1, #CC.Types)]
	local typeId = forcedType or typeDef.Id

	local model = Instance.new("Model")
	model.Name = "Anomaly_" .. camId .. "_" .. typeId
	model:SetAttribute("CamId", camId)
	model:SetAttribute("Type", typeId)
	local base = floorPointFor(cam)
	local tween = Builders[typeId](model, base)
	model.Parent = workspace.Facility.Anomalies

	active[camId] = { Model = model, Type = typeId, SpawnTime = os.clock(), Tween = tween }
	ReplicatedStorage:SetAttribute("ActiveAnomalies", CCTV.CountActive())
	return camId, typeId
end
CCTV.SpawnAnomaly = spawnAnomaly

function CCTV.CountActive()
	local n = 0
	for _ in pairs(active) do
		n += 1
	end
	return n
end

local function removeAnomaly(camId)
	local a = active[camId]
	if not a then
		return
	end
	if a.Tween then
		a.Tween:Cancel()
	end
	if a.Model then
		a.Model:Destroy()
	end
	active[camId] = nil
	ReplicatedStorage:SetAttribute("ActiveAnomalies", CCTV.CountActive())
end

local function addStat(name, amount)
	ReplicatedStorage:SetAttribute(name, (ReplicatedStorage:GetAttribute(name) or 0) + (amount or 1))
end

---------------------------------------------------------------------
-- البلاغات
---------------------------------------------------------------------
local function onReport(player, camId, typeId)
	if typeof(camId) ~= "string" or typeof(typeId) ~= "string" then
		return { ok = false, msg = "بيانات غير صالحة" }
	end
	local now = os.clock()
	if lastReport[player] and now - lastReport[player] < CC.ReportCooldown then
		return { ok = false, msg = "لحظة... النظام يعالج البلاغ السابق." }
	end
	lastReport[player] = now
	if ReplicatedStorage:GetAttribute("GameState") ~= "Shift" then
		return { ok = false, msg = "نظام البلاغات غير متصل خارج المناوبة." }
	end
	local cam = findCamera(camId)
	if not cam then
		return { ok = false, msg = "الكاميرا غير موجودة." }
	end

	local a = active[camId]
	if a and a.Type == typeId then
		removeAnomaly(camId)
		addStat("AnomaliesReported")
		PlayerState.AddHallucinationAll(-CC.CorrectReward)
		PlayerState.Notify(nil, "✔ تم توثيق الشذوذ (" .. typeLabel(typeId) .. ") — CAM " .. camId .. " | بواسطة " .. player.DisplayName, "ok")
		local bindables = ServerStorage:FindFirstChild("GameBindables")
		if bindables then
			bindables.AnomalyResolved:Fire(camId, typeId, player)
		end
		return { ok = true, msg = "تم التوثيق. الصورة عادت طبيعية." }
	end

	addStat("WrongReports")
	PlayerState.AddHallucination(player, CC.WrongPenalty)
	if a then
		return { ok = false, msg = "يوجد شذوذ في هذه الكاميرا... لكن ليس من هذا النوع." }
	end
	return { ok = false, msg = "لا يوجد شذوذ مطابق. هل ما ظهر على الشاشة حقيقي؟" }
end

function CCTV.Reset()
	for camId in pairs(active) do
		removeAnomaly(camId)
	end
	active = {}
	ReplicatedStorage:SetAttribute("AnomaliesReported", 0)
	ReplicatedStorage:SetAttribute("AnomaliesMissed", 0)
	ReplicatedStorage:SetAttribute("WrongReports", 0)
	ReplicatedStorage:SetAttribute("ActiveAnomalies", 0)
end

---------------------------------------------------------------------
-- Init
---------------------------------------------------------------------
local function setupTerminal(part)
	if not part:IsA("BasePart") or part:FindFirstChild("CCTVPrompt") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "CCTVPrompt"
	prompt.ActionText = "تشغيل شاشة المراقبة"
	prompt.ObjectText = "CCTV — NORTHGUARD"
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	prompt.Triggered:Connect(function(player)
		Remotes.Event("OpenCCTV"):FireClient(player)
	end)
end

function CCTV.Init(playerState, coop)
	PlayerState = playerState
	Coop = coop
	ReplicatedStorage:SetAttribute("AnomaliesReported", 0)
	ReplicatedStorage:SetAttribute("AnomaliesMissed", 0)
	ReplicatedStorage:SetAttribute("WrongReports", 0)
	ReplicatedStorage:SetAttribute("ActiveAnomalies", 0)

	for _, part in ipairs(CollectionService:GetTagged("CCTVTerminal")) do
		setupTerminal(part)
	end
	CollectionService:GetInstanceAddedSignal("CCTVTerminal"):Connect(setupTerminal)

	Remotes.Func("ReportAnomaly").OnServerInvoke = onReport

	Players.PlayerRemoving:Connect(function(p)
		lastReport[p] = nil
	end)

	-- حلقة توليد الشذوذ
	task.spawn(function()
		local nextSpawn = nil
		while true do
			task.wait(1)
			if ReplicatedStorage:GetAttribute("GameState") == "Shift" then
				local now = os.clock()
				if not nextSpawn then
					nextSpawn = now + CC.FirstSpawnDelay
				end
				if now >= nextSpawn then
					nextSpawn = now + rng:NextNumber(CC.SpawnMin, CC.SpawnMax)
					if CCTV.CountActive() < CC.MaxActive then
						spawnAnomaly()
					end
				end
				-- الشذوذ المُهمَل
				for camId, a in pairs(active) do
					if now - a.SpawnTime >= CC.Lifetime then
						removeAnomaly(camId)
						addStat("AnomaliesMissed")
						PlayerState.AddHallucinationAll(CC.MissedPenalty)
						if Coop then
							Coop.Radio("أبو صالح", "...شيء تحرّك في الكاميرا " .. camId .. " ولم يبلّغ عنه أحد. الآن هو ليس في الكاميرا.", { Style = "Glitch" })
						end
					end
				end
			else
				nextSpawn = nil
			end
		end
	end)
end

return CCTV
