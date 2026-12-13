--[[
	المكان: ServerScriptService > Server > PlayerStateService   (ModuleScript)
	حالة كل لاعب (السيرفر هو المرجع): الهلوسة، الأكسجين، القناع، الفلتر، الكشاف،
	التعرض للغاز، مخالفات السلامة. كلها Attributes على الـ Player فتظهر لكل الكلاينتات.
]]

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local PlayerState = {}
PlayerState.InShift = {} -- [player] = true

local DEFAULTS = {
	Hallucination = 0,
	PeakHallucination = 0,
	ReachedFullHallucination = false,
	Oxygen = 100,
	MaskOn = false,
	MaskFilter = 100,
	Flashlight = false,
	EquippedSlot = 0,
	GasPPM = 0,
	Choking = false,
	Ready = false,
	SafetyViolations = 0,
	Deaths = 0,
	WatchingCCTV = false,
	CurrentRoom = "",
}

local lastMaskToggle = {}
local lastLightToggle = {}
local pendingDeathPenalty = {}
local exposureLatch = {}

---------------------------------------------------------------------
-- واجهة عامة تستخدمها باقي الأنظمة
---------------------------------------------------------------------
function PlayerState.Notify(target, text, kind)
	local ev = Remotes.Event("Notify")
	if target then
		ev:FireClient(target, text, kind or "info")
	else
		ev:FireAllClients(text, kind or "info")
	end
end

function PlayerState.AddHallucination(p, amount)
	if not p or not p.Parent then
		return 0
	end
	local cur = p:GetAttribute("Hallucination") or 0
	local new = math.clamp(cur + amount, 0, Config.Hallucination.Max)
	p:SetAttribute("Hallucination", new)
	if new > (p:GetAttribute("PeakHallucination") or 0) then
		p:SetAttribute("PeakHallucination", new)
	end
	if new >= Config.Hallucination.Max then
		p:SetAttribute("ReachedFullHallucination", true)
	end
	return new
end

function PlayerState.AddHallucinationAll(amount)
	for p in pairs(PlayerState.InShift) do
		PlayerState.AddHallucination(p, amount)
	end
end

function PlayerState.AddViolation(p, reason)
	p:SetAttribute("SafetyViolations", (p:GetAttribute("SafetyViolations") or 0) + 1)
	ReplicatedStorage:SetAttribute("TeamSafetyViolations", (ReplicatedStorage:GetAttribute("TeamSafetyViolations") or 0) + 1)
	PlayerState.Notify(p, "⚠ مخالفة سلامة مسجّلة: " .. reason, "danger")
	for other in pairs(PlayerState.InShift) do
		if other ~= p then
			PlayerState.Notify(other, "⚠ مخالفة سلامة في الفريق (" .. p.DisplayName .. ")", "warn")
		end
	end
end

function PlayerState.GetPPMAt(pos)
	local best = 0
	for _, zone in ipairs(CollectionService:GetTagged("GasZone")) do
		if zone:IsA("BasePart") and zone:IsDescendantOf(workspace) and zone:GetAttribute("Active") ~= false then
			local rel = zone.CFrame:PointToObjectSpace(pos)
			local h = zone.Size * 0.5
			if math.abs(rel.X) <= h.X and math.abs(rel.Y) <= h.Y and math.abs(rel.Z) <= h.Z then
				local ppm = zone:GetAttribute("PPM") or 0
				if zone:GetAttribute("Falloff") then
					local nx, nz = rel.X / h.X, rel.Z / h.Z
					local d = math.clamp(math.sqrt(nx * nx + nz * nz), 0, 1)
					ppm *= (1 - 0.7 * d)
				end
				if ppm > best then
					best = ppm
				end
			end
		end
	end
	return best
end

function PlayerState.GetRoot(p)
	local char = p.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if hum and root and hum.Health > 0 then
		return root, hum
	end
	return nil, nil
end

function PlayerState.IsMaskProtected(p)
	return p:GetAttribute("MaskOn") == true and (p:GetAttribute("MaskFilter") or 0) > 0
end

---------------------------------------------------------------------
-- القناع والكشاف على الشخصية (مرئيين للزملاء)
---------------------------------------------------------------------
local function weldTo(part, base, offset)
	part.CFrame = base.CFrame * offset
	local w = Instance.new("WeldConstraint")
	w.Part0 = base
	w.Part1 = part
	w.Parent = part
end

local function maskPiece(parent, name, shape, size)
	local p = Instance.new("Part")
	p.Name = name
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.Color = Color3.fromRGB(28, 30, 28)
	p.Material = Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.Transparency = 1
	p.Parent = parent
	return p
end

local function buildMaskVisual(char, head)
	local folder = Instance.new("Folder")
	folder.Name = "GasMaskVisual"
	folder.Parent = char
	local face = maskPiece(folder, "MaskFace", nil, Vector3.new(1.05, 0.85, 0.35))
	weldTo(face, head, CFrame.new(0, -0.12, -0.55))
	local filter = maskPiece(folder, "MaskFilter", Enum.PartType.Cylinder, Vector3.new(0.45, 0.55, 0.55))
	filter.Color = Color3.fromRGB(70, 75, 60)
	weldTo(filter, head, CFrame.new(0, -0.35, -0.85) * CFrame.Angles(0, math.rad(90), 0))
	for _, sx in ipairs({ -0.22, 0.22 }) do
		local lens = maskPiece(folder, "MaskLens", Enum.PartType.Cylinder, Vector3.new(0.08, 0.32, 0.32))
		lens.Color = Color3.fromRGB(120, 200, 150)
		lens.Material = Enum.Material.Glass
		weldTo(lens, head, CFrame.new(sx, 0.1, -0.73) * CFrame.Angles(0, math.rad(90), 0))
	end
	return folder
end

local function setMaskVisible(p, visible)
	local char = p.Character
	local folder = char and char:FindFirstChild("GasMaskVisual")
	if not folder then
		return
	end
	for _, part in ipairs(folder:GetChildren()) do
		if part:IsA("BasePart") then
			part.Transparency = visible and (part.Material == Enum.Material.Glass and 0.4 or 0) or 1
		end
	end
end

local function onCharacter(p, char)
	p:SetAttribute("Oxygen", 100)
	p:SetAttribute("Flashlight", false)
	p:SetAttribute("MaskOn", false)
	p:SetAttribute("Choking", false)
	p:SetAttribute("GasPPM", 0)
	if (p:GetAttribute("MaskFilter") or 0) < Config.Mask.RespawnMinFilter then
		p:SetAttribute("MaskFilter", Config.Mask.RespawnMinFilter)
	end

	local head = char:WaitForChild("Head", 10)
	local hum = char:WaitForChild("Humanoid", 10)
	if not head or not hum then
		return
	end

	local beam = Instance.new("SpotLight")
	beam.Name = "FlashlightBeam"
	beam.Face = Enum.NormalId.Front
	beam.Angle = 48
	beam.Range = 45
	beam.Brightness = 2.6
	beam.Color = Color3.fromRGB(255, 244, 214)
	beam.Shadows = true
	beam.Enabled = false
	beam.Parent = head

	buildMaskVisual(char, head)

	if pendingDeathPenalty[p] then
		pendingDeathPenalty[p] = nil
		PlayerState.AddHallucination(p, Config.Hallucination.DeathPenalty)
		task.delay(2, function()
			PlayerState.Notify(p, "استيقظت عند المصعد... لكن شيئاً ما تغيّر في الرؤية.", "warn")
		end)
	end

	hum.Died:Connect(function()
		if PlayerState.InShift[p] then
			p:SetAttribute("Deaths", (p:GetAttribute("Deaths") or 0) + 1)
			pendingDeathPenalty[p] = true
			for other in pairs(PlayerState.InShift) do
				if other ~= p then
					PlayerState.Notify(other, "انقطع اتصال " .. p.DisplayName .. " باللاسلكي...", "danger")
				end
			end
		end
	end)
end

local function setupPlayer(p)
	for k, v in pairs(DEFAULTS) do
		p:SetAttribute(k, v)
	end
	p.CharacterAdded:Connect(function(char)
		onCharacter(p, char)
	end)
	if p.Character then
		task.spawn(onCharacter, p, p.Character)
	end
end

---------------------------------------------------------------------
-- تحديث دوري: الغاز، الأكسجين، الفلتر
---------------------------------------------------------------------
local function updatePlayer(p, dt)
	local root, hum = PlayerState.GetRoot(p)
	if not root then
		return
	end
	local G = Config.Gas
	local ppm = PlayerState.GetPPMAt(root.Position)
	p:SetAttribute("GasPPM", math.floor(ppm + 0.5))

	local maskOn = p:GetAttribute("MaskOn") == true
	local filter = p:GetAttribute("MaskFilter") or 0
	if maskOn and ppm >= G.WarningPPM and filter > 0 then
		filter = math.max(0, filter - Config.Mask.FilterDrainPerSecond * dt * (1 + ppm / 200))
		p:SetAttribute("MaskFilter", filter)
		if filter <= 0 then
			PlayerState.Notify(p, "فلتر القناع مستنفد! اخرجوا من منطقة الغاز فوراً.", "danger")
		end
	end
	local protected = maskOn and filter > 0

	local oxygen = p:GetAttribute("Oxygen") or 100
	if ppm >= G.DangerPPM and not protected then
		oxygen = math.max(0, oxygen - (ppm / 100) * G.OxygenDrainPer100PPM * dt)
		PlayerState.AddHallucination(p, ppm * Config.Hallucination.GasRatePerPPM * dt)
		p:SetAttribute("Choking", true)
	else
		oxygen = math.min(100, oxygen + G.OxygenRecoverRate * dt)
		p:SetAttribute("Choking", false)
	end
	p:SetAttribute("Oxygen", oxygen)
	if oxygen <= 0 then
		hum:TakeDamage(G.DamagePerSecond * dt)
	end

	-- مخالفة: التواجد بدون قناع في تركيز خطر (تُحسب مرة لكل تعرض)
	if ppm < G.OlfactoryParalysisPPM then
		exposureLatch[p] = nil
	elseif not maskOn and not exposureLatch[p] and PlayerState.InShift[p] then
		exposureLatch[p] = true
		PlayerState.AddViolation(p, "التواجد بدون قناع في تركيز H₂S خطِر")
	end
end

function PlayerState.ResetAll()
	PlayerState.InShift = {}
	pendingDeathPenalty = {}
	exposureLatch = {}
	for _, p in ipairs(Players:GetPlayers()) do
		for k, v in pairs(DEFAULTS) do
			p:SetAttribute(k, v)
		end
	end
	ReplicatedStorage:SetAttribute("TeamSafetyViolations", 0)
end

---------------------------------------------------------------------
-- Init
---------------------------------------------------------------------
function PlayerState.Init()
	Players.PlayerAdded:Connect(setupPlayer)
	for _, p in ipairs(Players:GetPlayers()) do
		setupPlayer(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		PlayerState.InShift[p] = nil
		lastMaskToggle[p] = nil
		lastLightToggle[p] = nil
		pendingDeathPenalty[p] = nil
		exposureLatch[p] = nil
	end)

	Remotes.Event("ToggleFlashlight").OnServerEvent:Connect(function(p)
		local now = os.clock()
		if lastLightToggle[p] and now - lastLightToggle[p] < 0.2 then
			return
		end
		lastLightToggle[p] = now
		local on = not p:GetAttribute("Flashlight")
		p:SetAttribute("Flashlight", on)
		local head = p.Character and p.Character:FindFirstChild("Head")
		local beam = head and head:FindFirstChild("FlashlightBeam")
		if beam then
			beam.Enabled = on
		end
	end)

	Remotes.Event("ToggleMask").OnServerEvent:Connect(function(p)
		local now = os.clock()
		if lastMaskToggle[p] and now - lastMaskToggle[p] < Config.Mask.ToggleCooldown then
			return
		end
		lastMaskToggle[p] = now
		local on = not p:GetAttribute("MaskOn")
		p:SetAttribute("MaskOn", on)
		setMaskVisible(p, on)
		if not on and (p:GetAttribute("GasPPM") or 0) >= Config.Gas.OlfactoryParalysisPPM and not exposureLatch[p] then
			exposureLatch[p] = true
			PlayerState.AddViolation(p, "خلع القناع داخل تركيز H₂S قاتل")
		end
	end)

	Remotes.Event("EquipSlot").OnServerEvent:Connect(function(p, slot)
		if typeof(slot) ~= "number" then
			return
		end
		slot = math.floor(slot)
		if slot < 0 or slot > #Config.Slots then
			return
		end
		p:SetAttribute("EquippedSlot", slot)
	end)

	Remotes.Event("CCTVState").OnServerEvent:Connect(function(p, watching)
		p:SetAttribute("WatchingCCTV", watching == true)
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.25 then
			return
		end
		local step = acc
		acc = 0
		for _, p in ipairs(Players:GetPlayers()) do
			updatePlayer(p, step)
		end
	end)
end

return PlayerState
