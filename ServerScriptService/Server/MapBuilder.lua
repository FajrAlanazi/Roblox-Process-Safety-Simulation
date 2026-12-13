--[[
	المكان: ServerScriptService > Server > MapBuilder   (ModuleScript)
	يبني الماب بالكامل برمجياً: مبنى السطح + الممر الرئيسي + 14 غرفة + الإضاءة الفلورسنت
	+ كاميرات المراقبة + نقاط الملفات. ما تحتاج تبني أي شيء يدوياً.
	الأجزاء القادمة تضيف عناصر المهام داخل الغرف عن طريق MapBuilder.GetRoom(id).
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local MapBuilder = {}
MapBuilder.Rooms = {} -- [Id] = { Model, Info }
MapBuilder.LobbySpawn = nil
MapBuilder.FacilitySpawn = nil
MapBuilder.Folders = {}

local T = 1 -- سماكة الجدران
local camCounter = 0

local C = {
	Concrete = Color3.fromRGB(86, 90, 84),
	ConcreteDark = Color3.fromRGB(50, 54, 50),
	Floor = Color3.fromRGB(58, 60, 56),
	Ceiling = Color3.fromRGB(40, 42, 40),
	Metal = Color3.fromRGB(96, 100, 104),
	MetalDark = Color3.fromRGB(55, 58, 62),
	Rust = Color3.fromRGB(110, 70, 45),
	Hazard = Color3.fromRGB(220, 180, 30),
	Fixture = Color3.fromRGB(38, 40, 42),
	Tube = Color3.fromRGB(190, 255, 205),
	DeadTube = Color3.fromRGB(110, 115, 110),
	Paper = Color3.fromRGB(228, 218, 190),
	Wood = Color3.fromRGB(92, 70, 50),
	Glass = Color3.fromRGB(150, 190, 170),
	Red = Color3.fromRGB(170, 30, 25),
	Green = Color3.fromRGB(40, 160, 70),
}

---------------------------------------------------------------------
-- أدوات بناء
---------------------------------------------------------------------
local function newPart(parent, props)
	local p = Instance.new("Part")
	if props.Shape then
		p.Shape = props.Shape
	end
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.Concrete
	p.Color = C.Concrete
	for k, v in pairs(props) do
		if k ~= "Shape" and k ~= "Tags" and k ~= "Attributes" then
			p[k] = v
		end
	end
	if props.Tags then
		for _, tag in ipairs(props.Tags) do
			CollectionService:AddTag(p, tag)
		end
	end
	if props.Attributes then
		for k, v in pairs(props.Attributes) do
			p:SetAttribute(k, v)
		end
	end
	p.Parent = parent
	return p
end
MapBuilder.NewPart = newPart

-- أسطوانة عمودية (محور الأسطوانة في Roblox هو X، فندوّرها)
local function vCylinder(parent, name, height, diameter, pos, color, material)
	return newPart(parent, {
		Name = name,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(height, diameter, diameter),
		CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color or C.Metal,
		Material = material or Enum.Material.Metal,
	})
end
MapBuilder.VCylinder = vCylinder

-- لوحة نصية (SurfaceGui) على وجه Front للقطعة
local function sign(parent, text, sub, cf, size, opts)
	opts = opts or {}
	local p = newPart(parent, {
		Name = opts.Name or "Sign",
		Size = size,
		CFrame = cf,
		Color = opts.Color or Color3.fromRGB(22, 28, 24),
		Material = Enum.Material.Metal,
		CanCollide = false,
	})
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 50
	sg.LightInfluence = opts.LightInfluence or 0.35
	sg.Brightness = opts.Brightness or 1
	sg.Parent = p

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = sub and UDim2.new(1, -20, 0.62, 0) or UDim2.new(1, -20, 1, -10)
	title.Position = UDim2.new(0, 10, 0, 5)
	title.Font = opts.Font or Enum.Font.Code
	title.TextScaled = true
	title.TextColor3 = opts.TextColor or Color3.fromRGB(190, 255, 200)
	title.Text = text
	title.Parent = sg

	if sub then
		local s = Instance.new("TextLabel")
		s.BackgroundTransparency = 1
		s.Size = UDim2.new(1, -20, 0.3, 0)
		s.Position = UDim2.new(0, 10, 0.65, 0)
		s.Font = Enum.Font.Code
		s.TextScaled = true
		s.TextColor3 = opts.SubColor or Color3.fromRGB(240, 200, 60)
		s.Text = sub
		s.Parent = sg
	end
	return p, sg
end
MapBuilder.Sign = sign

-- جدار بفتحة باب في المنتصف (cf = مركز الجدار، الجدار ممتد على محور X المحلي)
local function wallWithDoor(parent, name, cf, length, height, doorW, doorH, color)
	local side = (length - doorW) / 2
	local yBottom = -height / 2
	newPart(parent, { Name = name .. "_L", Size = Vector3.new(side, height, T), CFrame = cf * CFrame.new(-(doorW / 2 + side / 2), 0, 0), Color = color })
	newPart(parent, { Name = name .. "_R", Size = Vector3.new(side, height, T), CFrame = cf * CFrame.new(doorW / 2 + side / 2, 0, 0), Color = color })
	local lintel = height - doorH
	if lintel > 0 then
		newPart(parent, { Name = name .. "_Top", Size = Vector3.new(doorW, lintel, T), CFrame = cf * CFrame.new(0, yBottom + doorH + lintel / 2, 0), Color = color })
	end
	-- إطار الباب بخطوط تحذيرية
	for _, sx in ipairs({ -1, 1 }) do
		newPart(parent, {
			Name = name .. "_Frame",
			Size = Vector3.new(0.4, doorH, T + 0.3),
			CFrame = cf * CFrame.new(sx * (doorW / 2 - 0.2), yBottom + doorH / 2, 0),
			Color = C.Hazard,
			Material = Enum.Material.Metal,
		})
	end
	newPart(parent, {
		Name = name .. "_FrameTop",
		Size = Vector3.new(doorW, 0.4, T + 0.3),
		CFrame = cf * CFrame.new(0, yBottom + doorH - 0.2, 0),
		Color = C.Hazard,
		Material = Enum.Material.Metal,
	})
end

-- إضاءة فلورسنت خضراء باهتة
local function fluoro(parent, pos, dead)
	newPart(parent, {
		Name = "FluoroHousing",
		Size = Vector3.new(6.4, 0.35, 1.6),
		CFrame = CFrame.new(pos),
		Color = C.Fixture,
		Material = Enum.Material.Metal,
		CastShadow = false,
		CanCollide = false,
	})
	local tube = newPart(parent, {
		Name = "FluoroTube",
		Size = Vector3.new(6, 0.25, 0.5),
		CFrame = CFrame.new(pos - Vector3.new(0, 0.28, 0)),
		Color = dead and C.DeadTube or C.Tube,
		Material = dead and Enum.Material.SmoothPlastic or Enum.Material.Neon,
		CastShadow = false,
		CanCollide = false,
		CanQuery = false,
	})
	local light = Instance.new("SurfaceLight")
	light.Face = Enum.NormalId.Bottom
	light.Angle = 110
	light.Range = 22
	light.Brightness = 1.4
	light.Color = Color3.fromRGB(170, 255, 190)
	light.Shadows = true
	light.Enabled = not dead
	light.Parent = tube
	tube:SetAttribute("BaseBrightness", 1.4)
	tube:SetAttribute("Dead", dead == true)
	CollectionService:AddTag(tube, "FluoroLight")
	return tube
end
MapBuilder.Fluoro = fluoro

local function crate(parent, pos, size)
	size = size or Vector3.new(4, 4, 4)
	return newPart(parent, { Name = "Crate", Size = size, CFrame = CFrame.new(pos + Vector3.new(0, size.Y / 2, 0)), Color = C.Wood, Material = Enum.Material.WoodPlanks })
end

local function barrel(parent, pos, color)
	return vCylinder(parent, "Barrel", 3.4, 2.4, pos + Vector3.new(0, 1.7, 0), color or Color3.fromRGB(40, 70, 110), Enum.Material.Metal)
end

local function documentPickup(parent, docId, cf)
	return newPart(parent, {
		Name = "Doc_" .. docId,
		Size = Vector3.new(1.4, 0.06, 1.9),
		CFrame = cf,
		Color = C.Paper,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		Tags = { "DocumentPickup" },
		Attributes = { DocId = docId },
	})
end
MapBuilder.DocumentPickup = documentPickup

-- كاميرا مراقبة
local function cctvCamera(parent, roomDef, pos, target)
	camCounter += 1
	local id = string.format("%02d", camCounter)
	local body = newPart(parent, {
		Name = "CCTVCam",
		Size = Vector3.new(1, 0.9, 1.8),
		CFrame = CFrame.lookAt(pos, target),
		Color = Color3.fromRGB(28, 28, 30),
		Material = Enum.Material.Metal,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
		Tags = { "CCTVCamera" },
		Attributes = { CamId = id, CamName = roomDef.Name, RoomId = roomDef.Id, RoomCode = roomDef.Code },
	})
	newPart(parent, {
		Name = "CamLED",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(0.18, 0.18, 0.18),
		CFrame = body.CFrame * CFrame.new(0.3, 0.3, -0.92),
		Color = Color3.fromRGB(255, 30, 30),
		Material = Enum.Material.Neon,
		CanCollide = false,
		CanQuery = false,
	})
	newPart(parent, {
		Name = "CamMount",
		Size = Vector3.new(0.3, 1.2, 0.3),
		CFrame = body.CFrame * CFrame.new(0, 0.9, 0.4),
		Color = C.MetalDark,
		Material = Enum.Material.Metal,
		CanCollide = false,
		CanQuery = false,
	})
	return body
end

---------------------------------------------------------------------
-- الإضاءة العامة (Analog Horror)
---------------------------------------------------------------------
function MapBuilder.SetupLighting()
	Lighting.Ambient = Color3.fromRGB(8, 12, 9)
	Lighting.OutdoorAmbient = Color3.fromRGB(6, 9, 7)
	Lighting.Brightness = 0
	Lighting.ClockTime = 0
	Lighting.GlobalShadows = true
	Lighting.EnvironmentDiffuseScale = 0.08
	Lighting.EnvironmentSpecularScale = 0.25
	Lighting.ExposureCompensation = -0.15

	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA("PostEffect") or child:IsA("Atmosphere") or child:IsA("Sky") then
			child:Destroy()
		end
	end

	local atmo = Instance.new("Atmosphere")
	atmo.Density = 0.42
	atmo.Offset = 0
	atmo.Color = Color3.fromRGB(22, 38, 27)
	atmo.Decay = Color3.fromRGB(8, 18, 12)
	atmo.Glare = 0
	atmo.Haze = 2.2
	atmo.Parent = Lighting

	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "GreenGrade"
	grade.TintColor = Color3.fromRGB(205, 255, 215)
	grade.Saturation = -0.35
	grade.Contrast = 0.18
	grade.Brightness = -0.02
	grade.Parent = Lighting

	local bloom = Instance.new("BloomEffect")
	bloom.Name = "FluoroBloom"
	bloom.Intensity = 0.7
	bloom.Size = 28
	bloom.Threshold = 1.1
	bloom.Parent = Lighting

	local sky = Instance.new("Sky")
	sky.StarCount = 600
	sky.CelestialBodiesShown = false
	sky.Parent = Lighting
end

---------------------------------------------------------------------
-- تجهيز محتوى كل غرفة (هيكل أساسي — الأجزاء القادمة تضيف تفاعلات المهام)
-- info: { cx, cz, sign, y0, W, D, H, x0, frontZ, backZ }
---------------------------------------------------------------------
local Dress = {}

Dress.SecurityRoom = function(m, info, def)
	local s = info.sign
	local deskZ = info.backZ - s * 4
	newPart(m, { Name = "Desk", Size = Vector3.new(14, 3, 4), CFrame = CFrame.new(info.cx, info.y0 + 1.5, deskZ), Color = C.MetalDark, Material = Enum.Material.Metal })
	for i = -1, 1 do
		local pos = Vector3.new(info.cx + i * 4.3, info.y0 + 4.6, deskZ + s * 0.8)
		local face = pos + Vector3.new(0, 0, -s)
		newPart(m, { Name = "MonitorCase", Size = Vector3.new(3.8, 2.8, 1.2), CFrame = CFrame.lookAt(pos, face), Color = Color3.fromRGB(45, 46, 42), Material = Enum.Material.SmoothPlastic })
		local screenPos = pos + Vector3.new(0, 0, -s * 0.62)
		local screen = newPart(m, {
			Name = i == 0 and "CCTVTerminal" or "MonitorScreen",
			Size = Vector3.new(3.2, 2.2, 0.05),
			CFrame = CFrame.lookAt(screenPos, screenPos + Vector3.new(0, 0, -s)),
			Color = Color3.fromRGB(40, 120, 60),
			Material = Enum.Material.Neon,
			Transparency = 0.15,
			Tags = i == 0 and { "CCTVTerminal" } or nil,
		})
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(120, 255, 150)
		light.Range = 8
		light.Brightness = 0.6
		light.Parent = screen
	end
	documentPickup(m, "AbuSalehMemo", CFrame.new(info.cx + 5.2, info.y0 + 3.04, deskZ - s * 0.6) * CFrame.Angles(0, math.rad(14), 0))
	newPart(m, { Name = "Chair", Size = Vector3.new(2.4, 2.2, 2.4), CFrame = CFrame.new(info.cx, info.y0 + 1.1, deskZ - s * 3.6), Color = Color3.fromRGB(30, 30, 30), Material = Enum.Material.Fabric })
	sign(m, "CCTV MONITORING", "المراقبة — اضغط E على الشاشة الوسطى", CFrame.lookAt(Vector3.new(info.cx, info.y0 + 9, info.backZ - s * 0.6), Vector3.new(info.cx, info.y0 + 9, info.cz)), Vector3.new(12, 2.2, 0.3))
end

Dress.ControlRoom = function(m, info)
	local s = info.sign
	local z = info.backZ - s * 5
	newPart(m, { Name = "Console", Size = Vector3.new(28, 3.4, 4.5), CFrame = CFrame.new(info.cx, info.y0 + 1.7, z), Color = C.MetalDark, Material = Enum.Material.Metal })
	for i = 1, 14 do
		local color = (i % 3 == 0) and C.Red or ((i % 3 == 1) and C.Green or C.Hazard)
		newPart(m, {
			Name = "Button",
			Size = Vector3.new(0.5, 0.2, 0.5),
			CFrame = CFrame.new(info.cx - 13 + i * 1.75, info.y0 + 3.5, z - s * 0.8),
			Color = color,
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
	end
	sign(m, "MIMIC PANEL — NORTHERN SECTOR", "R-401  ▸  S-7  ▸  RV-7  ▸  PMP-11", CFrame.lookAt(Vector3.new(info.cx, info.y0 + 8.5, info.backZ - s * 0.6), Vector3.new(info.cx, info.y0 + 8.5, info.cz)), Vector3.new(26, 6, 0.3), { Name = "MimicPanel" })
	newPart(m, { Name = "ChiefChair", Size = Vector3.new(2.6, 2.4, 2.6), CFrame = CFrame.new(info.cx, info.y0 + 1.2, z - s * 3.8), Color = Color3.fromRGB(60, 25, 20), Material = Enum.Material.Leather })
	-- زجاج غرفة التحكم (أبو صالح يظهر خلفه لاحقاً)
	newPart(m, {
		Name = "ObservationGlass",
		Size = Vector3.new(16, 6, 0.3),
		CFrame = CFrame.new(info.x0 + info.W - 10, info.y0 + 6, info.cz),
		Color = C.Glass,
		Material = Enum.Material.Glass,
		Transparency = 0.6,
	})
end

Dress.ElectricalRoom = function(m, info)
	local s = info.sign
	for i = 0, 5 do
		newPart(m, {
			Name = "MCC_Cabinet",
			Size = Vector3.new(4, 10, 3),
			CFrame = CFrame.new(info.x0 + 5 + i * 5, info.y0 + 5, info.backZ - s * 2),
			Color = Color3.fromRGB(120, 128, 120),
			Material = Enum.Material.Metal,
		})
	end
	newPart(m, {
		Name = "MainBreaker_CB3",
		Size = Vector3.new(4, 6, 1.5),
		CFrame = CFrame.new(info.x0 + info.W - 6, info.y0 + 4, info.backZ - s * 1.2),
		Color = Color3.fromRGB(70, 80, 70),
		Material = Enum.Material.Metal,
		Tags = { "BreakerPanel" },
		Attributes = { BreakerId = "CB-3" },
	})
	newPart(m, {
		Name = "CableTray",
		Size = Vector3.new(info.W - 4, 0.3, 2),
		CFrame = CFrame.new(info.cx, info.y0 + 11, info.backZ - s * 4),
		Color = C.MetalDark,
		Material = Enum.Material.DiamondPlate,
	})
	newPart(m, {
		Name = "CableRun_P201",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(info.W - 6, 0.6, 0.6),
		CFrame = CFrame.new(info.cx, info.y0 + 11.45, info.backZ - s * 4),
		Color = Color3.fromRGB(20, 20, 20),
		Material = Enum.Material.Rubber,
		Tags = { "CableRun" },
		Attributes = { FaultDistance = 37.5, CableName = "P-201 تغذية المضخة الاحتياطية", MaxRange = 100 },
	})
	sign(m, "DANGER 6.6kV", "خطر — كهرباء ضغط عالٍ", CFrame.lookAt(Vector3.new(info.cx, info.y0 + 12.4, info.backZ - s * 0.6), Vector3.new(info.cx, info.y0 + 12.4, info.cz)), Vector3.new(10, 2, 0.3), { TextColor = Color3.fromRGB(255, 80, 60) })
end

Dress.BallMill = function(m, info)
	local mill = newPart(m, {
		Name = "BallMill_1300ML02",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(40, 18, 18),
		CFrame = CFrame.new(info.cx, info.y0 + 11, info.cz),
		Color = C.Rust,
		Material = Enum.Material.CorrodedMetal,
	})
	for _, dx in ipairs({ -22, 22 }) do
		newPart(m, { Name = "Trunnion", Size = Vector3.new(4, 11, 10), CFrame = CFrame.new(info.cx + dx, info.y0 + 5.5, info.cz), Color = C.ConcreteDark })
	end
	newPart(m, {
		Name = "RingGear",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.5, 21, 21),
		CFrame = mill.CFrame * CFrame.new(10, 0, 0),
		Color = C.MetalDark,
		Material = Enum.Material.Metal,
	})
	sign(m, "BALL MILL 1300-ML-02", "طاحونة كرات — خارج الخدمة", CFrame.lookAt(Vector3.new(info.cx, info.y0 + 22, info.backZ - info.sign * 0.6), Vector3.new(info.cx, info.y0 + 22, info.cz)), Vector3.new(20, 3, 0.3))
	crate(m, Vector3.new(info.x0 + 6, info.y0, info.frontZ + info.sign * 6))
	barrel(m, Vector3.new(info.x0 + 10, info.y0, info.frontZ + info.sign * 5))
end

Dress.AcidReactor = function(m, info)
	vCylinder(m, "Reactor_R401", 22, 16, Vector3.new(info.cx, info.y0 + 11, info.cz), Color3.fromRGB(120, 125, 110), Enum.Material.Metal)
	vCylinder(m, "Scrubber_S7", 24, 5, Vector3.new(info.cx + 18, info.y0 + 12, info.cz + info.sign * 10), Color3.fromRGB(100, 110, 100), Enum.Material.CorrodedMetal)
	newPart(m, {
		Name = "ReliefValve_RV7",
		Size = Vector3.new(2, 2, 2),
		CFrame = CFrame.new(info.cx + 18, info.y0 + 3.5, info.cz + info.sign * 6),
		Color = C.Red,
		Material = Enum.Material.Metal,
		Tags = { "ReliefValve" },
	})
	newPart(m, {
		Name = "Pipe",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(18, 1.4, 1.4),
		CFrame = CFrame.new(info.cx + 9, info.y0 + 18, info.cz + info.sign * 5),
		Color = C.Rust,
		Material = Enum.Material.CorrodedMetal,
	})
	sign(m, "R-401  H₂SO₄", "مفاعل حمض الكبريتيك — خطر غاز H₂S", CFrame.lookAt(Vector3.new(info.cx, info.y0 + 24, info.backZ - info.sign * 0.6), Vector3.new(info.cx, info.y0 + 24, info.cz)), Vector3.new(18, 3, 0.3), { TextColor = Color3.fromRGB(255, 220, 90) })
end

Dress.SlurryPumps = function(m, info)
	for i = -1, 1 do
		local x = info.cx + i * 14
		newPart(m, { Name = "PumpBase", Size = Vector3.new(8, 1.5, 5), CFrame = CFrame.new(x, info.y0 + 0.75, info.cz), Color = C.ConcreteDark })
		newPart(m, {
			Name = "PumpMotor",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(5, 3.5, 3.5),
			CFrame = CFrame.new(x - 1, info.y0 + 3.3, info.cz),
			Color = Color3.fromRGB(40, 90, 60),
			Material = Enum.Material.Metal,
		})
		newPart(m, {
			Name = "PumpVolute",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(1.5, 4, 4),
			CFrame = CFrame.new(x + 2.8, info.y0 + 3.5, info.cz),
			Color = C.Rust,
			Material = Enum.Material.CorrodedMetal,
			Tags = i == 1 and { "StandbyPump" } or nil,
		})
	end
	sign(m, "SLURRY PUMPS PMP-11 A/B/C", "C = المضخة الاحتياطية", CFrame.lookAt(Vector3.new(info.cx, info.y0 + 14, info.backZ - info.sign * 0.6), Vector3.new(info.cx, info.y0 + 14, info.cz)), Vector3.new(20, 3, 0.3))
end

Dress.XRFLab = function(m, info)
	local s = info.sign
	for i = 0, 1 do
		newPart(m, { Name = "LabBench", Size = Vector3.new(12, 3, 3.5), CFrame = CFrame.new(info.x0 + 8 + i * 15, info.y0 + 1.5, info.frontZ + s * 5), Color = Color3.fromRGB(200, 200, 195), Material = Enum.Material.SmoothPlastic })
	end
	local chamberCenter = Vector3.new(info.cx + 8, info.y0 + 4.5, info.backZ - s * 7)
	newPart(m, { Name = "XRF_ChamberFloor", Size = Vector3.new(10, 0.3, 10), CFrame = CFrame.new(chamberCenter - Vector3.new(0, 4.4, 0)), Color = Color3.fromRGB(70, 75, 72), Material = Enum.Material.Metal })
	for _, off in ipairs({ Vector3.new(5, 0, 0), Vector3.new(-5, 0, 0) }) do
		newPart(m, { Name = "XRF_ChamberWall", Size = Vector3.new(0.3, 9, 10), CFrame = CFrame.new(chamberCenter + off), Color = C.Glass, Material = Enum.Material.Glass, Transparency = 0.55 })
	end
	newPart(m, { Name = "XRF_ChamberBack", Size = Vector3.new(10, 9, 0.3), CFrame = CFrame.new(chamberCenter + Vector3.new(0, 0, s * 5)), Color = C.MetalDark, Material = Enum.Material.Metal })
	newPart(m, { Name = "XRF_Emitter", Size = Vector3.new(2, 2, 2), CFrame = CFrame.new(chamberCenter + Vector3.new(0, 3, 0)), Color = Color3.fromRGB(60, 60, 64), Material = Enum.Material.Metal, Tags = { "XRFEmitter" } })
	local termPos = Vector3.new(info.x0 + 6, info.y0 + 4.2, info.backZ - s * 2.5)
	local _, sg = sign(m, "XRF-CTRL v2.3", "STATUS: SAFE", CFrame.lookAt(termPos, termPos + Vector3.new(0, 0, -s)), Vector3.new(4, 3, 0.3), { Name = "XRFTerminal", Color = Color3.fromRGB(10, 18, 12) })
	sg.Name = "XRFScreen"
	sign(m, "☢ RADIATION AREA", "منطقة إشعاع — مختبر الأشعة", CFrame.lookAt(Vector3.new(info.cx, info.y0 + 11, info.backZ - s * 0.6), Vector3.new(info.cx, info.y0 + 11, info.cz)), Vector3.new(14, 2.4, 0.3), { TextColor = Color3.fromRGB(255, 220, 60) })
end

Dress.DensityRoom = function(m, info)
	newPart(m, { Name = "DensityGauge", Size = Vector3.new(3, 4, 3), CFrame = CFrame.new(info.cx, info.y0 + 2, info.cz), Color = Color3.fromRGB(210, 180, 40), Material = Enum.Material.Metal, Tags = { "DensityGauge" } })
	for i = 0, 2 do
		newPart(m, { Name = "Shelf", Size = Vector3.new(8, 0.4, 2.5), CFrame = CFrame.new(info.x0 + 6, info.y0 + 2 + i * 2.5, info.backZ - info.sign * 1.6), Color = C.MetalDark, Material = Enum.Material.Metal })
	end
	sign(m, "Cs-137 SOURCE", "مصدر مشع — ممنوع اللمس", CFrame.lookAt(Vector3.new(info.cx, info.y0 + 9, info.backZ - info.sign * 0.6), Vector3.new(info.cx, info.y0 + 9, info.cz)), Vector3.new(10, 2, 0.3), { TextColor = Color3.fromRGB(255, 220, 60) })
end

Dress.BreakRoom = function(m, info)
	newPart(m, { Name = "Table", Size = Vector3.new(8, 0.5, 4), CFrame = CFrame.new(info.cx, info.y0 + 3, info.cz), Color = C.Wood, Material = Enum.Material.Wood })
	for _, off in ipairs({ Vector3.new(-3, 0, -3), Vector3.new(3, 0, -3), Vector3.new(-3, 0, 3), Vector3.new(3, 0, 3) }) do
		newPart(m, { Name = "Chair", Size = Vector3.new(1.8, 2, 1.8), CFrame = CFrame.new(info.cx + off.X, info.y0 + 1, info.cz + off.Z), Color = Color3.fromRGB(60, 60, 60), Material = Enum.Material.Metal })
	end
	for i = 0, 5 do
		newPart(m, { Name = "Locker", Size = Vector3.new(2.4, 7, 2), CFrame = CFrame.new(info.x0 + 4 + i * 2.6, info.y0 + 3.5, info.backZ - info.sign * 1.2), Color = Color3.fromRGB(70, 90, 100), Material = Enum.Material.Metal })
	end
end

Dress.Cafeteria = function(m, info)
	for i = -1, 1 do
		newPart(m, { Name = "LongTable", Size = Vector3.new(16, 0.5, 3.5), CFrame = CFrame.new(info.cx + i * 2, info.y0 + 3, info.cz + i * 8), Color = Color3.fromRGB(150, 150, 140), Material = Enum.Material.SmoothPlastic })
		for _, dz in ipairs({ -2.6, 2.6 }) do
			newPart(m, { Name = "Bench", Size = Vector3.new(16, 0.5, 1.2), CFrame = CFrame.new(info.cx + i * 2, info.y0 + 1.8, info.cz + i * 8 + dz), Color = C.MetalDark, Material = Enum.Material.Metal })
		end
	end
	newPart(m, { Name = "ServingCounter", Size = Vector3.new(4, 3.5, 20), CFrame = CFrame.new(info.x0 + info.W - 4, info.y0 + 1.75, info.cz), Color = Color3.fromRGB(170, 170, 160), Material = Enum.Material.Metal })
end

Dress.SupervisorOffice = function(m, info)
	newPart(m, { Name = "SupervisorDesk", Size = Vector3.new(8, 3, 3.5), CFrame = CFrame.new(info.cx, info.y0 + 1.5, info.backZ - info.sign * 4), Color = C.Wood, Material = Enum.Material.Wood, Tags = { "SupervisorDesk" } })
	for i = 0, 1 do
		newPart(m, { Name = "FilingCabinet", Size = Vector3.new(2.5, 5, 2.5), CFrame = CFrame.new(info.x0 + 3 + i * 3, info.y0 + 2.5, info.backZ - info.sign * 1.5), Color = Color3.fromRGB(90, 95, 90), Material = Enum.Material.Metal })
	end
end

Dress.MixingRoom = function(m, info)
	vCylinder(m, "MixingTank", 6, 6, Vector3.new(info.cx + 6, info.y0 + 3, info.cz), Color3.fromRGB(110, 110, 100), Enum.Material.CorrodedMetal)
	vCylinder(m, "SteelBucket", 1.8, 1.6, Vector3.new(info.cx - 4, info.y0 + 0.9, info.cz + 2), Color3.fromRGB(80, 70, 60), Enum.Material.CorrodedMetal)
end

Dress.Decompression = function(m, info)
	local s = info.sign
	newPart(m, {
		Name = "PressureHatch",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1, 8, 8),
		CFrame = CFrame.new(info.cx, info.y0 + 5, info.backZ - s * 0.4) * CFrame.Angles(0, math.rad(90), 0),
		Color = C.MetalDark,
		Material = Enum.Material.DiamondPlate,
	})
	for i = 0, 3 do
		newPart(m, {
			Name = "ValveWheel",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.3, 2.2, 2.2),
			CFrame = CFrame.new(info.x0 + 5 + i * 7, info.y0 + 4, info.frontZ + s * 2) * CFrame.Angles(0, math.rad(90), 0),
			Color = C.Red,
			Material = Enum.Material.Metal,
			Tags = { "PressureValve" },
			Attributes = { ValveIndex = i + 1 },
		})
	end
end

Dress.CollapsedTunnel = function(m, info)
	local s = info.sign
	local rng = Random.new(2006)
	for i = 1, 16 do
		local z = info.frontZ + s * rng:NextNumber(45, info.D - 2)
		local size = Vector3.new(rng:NextNumber(3, 8), rng:NextNumber(2, 6), rng:NextNumber(3, 7))
		newPart(m, {
			Name = "Rubble",
			Size = size,
			CFrame = CFrame.new(info.x0 + rng:NextNumber(3, info.W - 3), info.y0 + size.Y / 2 - 0.5, z) * CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber(0, 3), rng:NextNumber(-0.4, 0.4)),
			Color = Color3.fromRGB(70, 64, 56),
			Material = Enum.Material.Rock,
		})
	end
	for i = 1, 4 do
		local z = info.frontZ + s * (8 + i * 9)
		for _, dx in ipairs({ 1.5, info.W - 1.5 }) do
			newPart(m, { Name = "TimberPost", Size = Vector3.new(1, info.H, 1), CFrame = CFrame.new(info.x0 + dx, info.y0 + info.H / 2, z), Color = C.Wood, Material = Enum.Material.Wood })
		end
	end
	newPart(m, {
		Name = "VentCurtain",
		Size = Vector3.new(info.W - 2, info.H - 3, 0.2),
		CFrame = CFrame.new(info.cx, info.y0 + (info.H - 3) / 2 + 1.5, info.frontZ + s * 42),
		Color = Color3.fromRGB(150, 90, 40),
		Material = Enum.Material.Fabric,
		CanCollide = false,
		Transparency = 0.05,
		Tags = { "VentCurtain" },
	})
end

---------------------------------------------------------------------
-- بناء غرفة
---------------------------------------------------------------------
local function buildRoom(roomsFolder, def, xStart, buildWestWall)
	local W, D, H = def.Width, def.Depth, def.Height or 14
	local half = Config.Corridor.Width / 2
	local s = def.Side == "N" and 1 or -1
	local y0 = Config.FacilityY
	local cx = xStart + W / 2
	local cz = s * (half + T + D / 2)
	local frontZ = s * (half + T) -- الوجه الداخلي للجدار الأمامي
	local backZ = s * (half + T + D) -- الوجه الداخلي للجدار الخلفي

	local m = Instance.new("Model")
	m.Name = def.Id
	m:SetAttribute("DisplayName", def.Name)
	m:SetAttribute("Code", def.Code)
	m:SetAttribute("Center", Vector3.new(cx, y0 + H / 2, cz))
	m:SetAttribute("Size", Vector3.new(W, H, D))
	m:SetAttribute("Side", def.Side)
	m.Parent = roomsFolder

	newPart(m, { Name = "Floor", Size = Vector3.new(W, 1, D + 2 * T), CFrame = CFrame.new(cx, y0 - 0.5, cz), Color = C.Floor, Material = Enum.Material.Concrete })
	newPart(m, { Name = "Ceiling", Size = Vector3.new(W, 1, D + 2 * T), CFrame = CFrame.new(cx, y0 + H + 0.5, cz), Color = C.Ceiling, Material = Enum.Material.Concrete })
	newPart(m, { Name = "BackWall", Size = Vector3.new(W, H, T), CFrame = CFrame.new(cx, y0 + H / 2, backZ + s * T / 2), Color = C.Concrete })
	wallWithDoor(m, "FrontWall", CFrame.new(cx, y0 + H / 2, s * (half + T / 2)), W, H, Config.Door.Width, Config.Door.Height, C.Concrete)
	newPart(m, { Name = "EastWall", Size = Vector3.new(T, H, D + 2 * T), CFrame = CFrame.new(xStart + W, y0 + H / 2, cz), Color = C.Concrete })
	if buildWestWall then
		newPart(m, { Name = "WestWall", Size = Vector3.new(T, H, D + 2 * T), CFrame = CFrame.new(xStart, y0 + H / 2, cz), Color = C.Concrete })
	end

	-- اللوحة فوق الباب (باتجاه الممر)
	local signPos = Vector3.new(cx, y0 + Config.Door.Height + 1.1, s * (half - 0.2))
	sign(m, def.Code, def.Name, CFrame.lookAt(signPos, signPos + Vector3.new(0, 0, -s)), Vector3.new(9, 2, 0.2), { Name = "DoorSign" })

	-- الإضاءة
	local cols = math.max(1, math.floor(W / 18))
	local rows = math.max(1, math.floor(D / 22))
	local dead = def.DeadLights or 0
	local idx = 0
	for r = 1, rows do
		for c = 1, cols do
			idx += 1
			local lx = xStart + (c - 0.5) * (W / cols)
			local lz = frontZ + s * ((r - 0.5) * (D / rows))
			fluoro(m, Vector3.new(lx, y0 + H - 0.2, lz), idx <= dead)
		end
	end

	-- منطقة الغرفة (لمعرفة مكان اللاعب)
	newPart(m, {
		Name = "Bounds",
		Size = Vector3.new(W, H, D),
		CFrame = CFrame.new(cx, y0 + H / 2, cz),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Tags = { "RoomBounds" },
		Attributes = { RoomId = def.Id, DisplayName = def.Name },
	})

	local info = { cx = cx, cz = cz, sign = s, y0 = y0, W = W, D = D, H = H, x0 = xStart, frontZ = frontZ, backZ = backZ }

	-- الكاميرا: في الزاوية الأمامية وتطل على عمق الغرفة
	if def.Camera then
		local camPos = Vector3.new(xStart + 2.2, y0 + H - 1.8, frontZ + s * 1.4)
		local target = Vector3.new(cx + W * 0.12, y0 + 1.5, cz + s * D * 0.15)
		cctvCamera(m, def, camPos, target)
	end

	if Dress[def.Id] then
		Dress[def.Id](m, info, def)
	end

	m:SetAttribute("DoorPosition", Vector3.new(cx, y0, s * half))
	MapBuilder.Rooms[def.Id] = { Model = m, Info = info, Def = def }
	return m
end

---------------------------------------------------------------------
-- الممر الرئيسي
---------------------------------------------------------------------
local function buildCorridor(folder, lengths)
	local y0 = Config.FacilityY
	local CW, CH = Config.Corridor.Width, Config.Corridor.Height
	local half = CW / 2
	local L = math.max(lengths.N, lengths.S)
	local x0, x1 = -16, L + 6
	local len = x1 - x0
	local cxm = (x0 + x1) / 2

	newPart(folder, { Name = "CorridorFloor", Size = Vector3.new(len, 1, CW + 2 * T), CFrame = CFrame.new(cxm, y0 - 0.5, 0), Color = C.Floor, Material = Enum.Material.Concrete })
	newPart(folder, { Name = "CorridorCeiling", Size = Vector3.new(len, 1, CW + 2 * T), CFrame = CFrame.new(cxm, y0 + CH + 0.5, 0), Color = C.Ceiling })

	-- خطوط أرضية تحذيرية
	for _, sz in ipairs({ -1, 1 }) do
		newPart(folder, { Name = "FloorStripe", Size = Vector3.new(len, 0.05, 0.6), CFrame = CFrame.new(cxm, y0 + 0.02, sz * (half - 1)), Color = C.Hazard, Material = Enum.Material.SmoothPlastic, CanCollide = false })
	end

	-- جدران جانبية قبل الغرف وبعدها
	for _, side in ipairs({ "N", "S" }) do
		local s = side == "N" and 1 or -1
		local wz = s * (half + T / 2)
		newPart(folder, { Name = "SideWall_West", Size = Vector3.new(-x0, CH, T), CFrame = CFrame.new(x0 / 2, y0 + CH / 2, wz), Color = C.Concrete })
		local endX = lengths[side]
		if x1 - endX > 0.1 then
			newPart(folder, { Name = "SideWall_East", Size = Vector3.new(x1 - endX, CH, T), CFrame = CFrame.new((endX + x1) / 2, y0 + CH / 2, wz), Color = C.Concrete })
		end
	end

	-- نهايات الممر
	newPart(folder, { Name = "WestEnd", Size = Vector3.new(T, CH, CW + 2 * T), CFrame = CFrame.new(x0 - T / 2, y0 + CH / 2, 0), Color = C.ConcreteDark })
	newPart(folder, { Name = "EastEnd", Size = Vector3.new(T, CH, CW + 2 * T), CFrame = CFrame.new(x1 + T / 2, y0 + CH / 2, 0), Color = C.ConcreteDark })

	-- أبواب المصعد (ديكور)
	for _, dz in ipairs({ -2.1, 2.1 }) do
		newPart(folder, { Name = "ElevatorDoor", Size = Vector3.new(0.4, 10, 4.2), CFrame = CFrame.new(x0 + 0.2, y0 + 5, dz), Color = C.Metal, Material = Enum.Material.DiamondPlate })
	end
	local eSignPos = Vector3.new(x0 + 0.5, y0 + 11.6, 0)
	sign(folder, "ELEVATOR CAGE 2", "المصعد الرئيسي — العمق 350 م", CFrame.lookAt(eSignPos, eSignPos + Vector3.xAxis), Vector3.new(10, 2.2, 0.2))
	local endSignPos = Vector3.new(x1 - 0.2, y0 + 8, 0)
	sign(folder, "SECTOR SEALED", "القطاع مغلق منذ 2011/03/15", CFrame.lookAt(endSignPos, endSignPos - Vector3.xAxis), Vector3.new(12, 3, 0.2), { TextColor = Color3.fromRGB(255, 90, 70) })

	-- إنارة الممر (كل رابع لمبة محروقة)
	local i = 0
	for x = x0 + 8, x1 - 4, Config.Corridor.LightSpacing do
		i += 1
		fluoro(folder, Vector3.new(x, y0 + CH - 0.2, 0), i % 4 == 0)
	end
	-- ضوء طوارئ أحمر في النهاية
	local emergency = newPart(folder, { Name = "EmergencyLight", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(x1 - 1, y0 + CH - 1.5, 0), Color = Color3.fromRGB(255, 40, 30), Material = Enum.Material.Neon, CanCollide = false })
	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 40, 30)
	pl.Range = 20
	pl.Brightness = 1.5
	pl.Parent = emergency
	CollectionService:AddTag(emergency, "EmergencyLight")

	-- أنابيب السقف
	for _, pz in ipairs({ -6.5, 6.5 }) do
		newPart(folder, { Name = "CeilingPipe", Shape = Enum.PartType.Cylinder, Size = Vector3.new(len, 1.2, 1.2), CFrame = CFrame.new(cxm, y0 + CH - 1.2, pz), Color = C.Rust, Material = Enum.Material.CorrodedMetal, CanCollide = false })
	end

	-- نقطة الظهور في المنشأة
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "FacilitySpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(6, 1, 6)
	spawn.CFrame = CFrame.lookAt(Vector3.new(x0 + 6, y0 + 0.5, 0), Vector3.new(x0 + 7, y0 + 0.5, 0))
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.AllowTeamChangeOnTouch = false
	spawn.Duration = 0
	spawn.Enabled = true
	spawn.Parent = folder
	MapBuilder.FacilitySpawn = spawn
	MapBuilder.CorridorBounds = { X0 = x0, X1 = x1, Half = half }
end

---------------------------------------------------------------------
-- مبنى السطح (غرفة الإيجاز)
---------------------------------------------------------------------
local function buildLobby(folder)
	local y0 = Config.SurfaceY
	local W, D, H = 60, 40, 16
	newPart(folder, { Name = "LobbyFloor", Size = Vector3.new(W, 1, D), CFrame = CFrame.new(0, y0 - 0.5, 0), Color = Color3.fromRGB(70, 72, 66), Material = Enum.Material.Concrete })
	newPart(folder, { Name = "LobbyCeiling", Size = Vector3.new(W, 1, D), CFrame = CFrame.new(0, y0 + H + 0.5, 0), Color = C.Ceiling })
	newPart(folder, { Name = "LobbyWallN", Size = Vector3.new(W, H, T), CFrame = CFrame.new(0, y0 + H / 2, D / 2 + T / 2), Color = C.Concrete })
	newPart(folder, { Name = "LobbyWallS", Size = Vector3.new(W, H, T), CFrame = CFrame.new(0, y0 + H / 2, -D / 2 - T / 2), Color = C.Concrete })
	newPart(folder, { Name = "LobbyWallE", Size = Vector3.new(T, H, D), CFrame = CFrame.new(W / 2 + T / 2, y0 + H / 2, 0), Color = C.Concrete })
	newPart(folder, { Name = "LobbyWallW", Size = Vector3.new(T, H, D), CFrame = CFrame.new(-W / 2 - T / 2, y0 + H / 2, 0), Color = C.Concrete })

	for x = -18, 18, 18 do
		for z = -10, 10, 20 do
			fluoro(folder, Vector3.new(x, y0 + H - 0.2, z), false)
		end
	end

	-- لوحة الإيجاز
	local boardPos = Vector3.new(0, y0 + 8, D / 2 - 0.3)
	local board = newPart(folder, { Name = "BriefingBoard", Size = Vector3.new(30, 10, 0.3), CFrame = CFrame.lookAt(boardPos, boardPos - Vector3.zAxis), Color = Color3.fromRGB(14, 22, 16), Material = Enum.Material.SmoothPlastic })
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 40
	sg.LightInfluence = 0.2
	sg.Parent = board
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, -40, 0.25, 0)
	t.Position = UDim2.new(0, 20, 0, 10)
	t.Font = Enum.Font.Code
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(150, 255, 170)
	t.Text = Config.GameName
	t.Parent = sg
	local list = {}
	for _, r in ipairs(Config.Rooms) do
		table.insert(list, r.Code .. "  " .. r.Name)
	end
	local b = Instance.new("TextLabel")
	b.BackgroundTransparency = 1
	b.Size = UDim2.new(1, -40, 0.7, 0)
	b.Position = UDim2.new(0, 20, 0.28, 0)
	b.Font = Enum.Font.Code
	b.TextScaled = true
	b.TextWrapped = true
	b.TextColor3 = Color3.fromRGB(110, 200, 130)
	b.TextXAlignment = Enum.TextXAlignment.Right
	b.TextYAlignment = Enum.TextYAlignment.Top
	b.Text = "خريطة القطاع الشمالي — العمق 350 م\n" .. table.concat(list, "   |   ")
	b.Parent = sg

	-- أبواب المصعد
	for _, dz in ipairs({ -2.6, 2.6 }) do
		newPart(folder, { Name = "LobbyElevatorDoor", Size = Vector3.new(0.4, 11, 5.2), CFrame = CFrame.new(-W / 2 + 0.2, y0 + 5.5, dz), Color = C.Metal, Material = Enum.Material.DiamondPlate })
	end
	local esp = Vector3.new(-W / 2 + 0.5, y0 + 12.6, 0)
	sign(folder, "CAGE 2 ▼ 350m", "مصعد المنجم — النزول", CFrame.lookAt(esp, esp + Vector3.xAxis), Vector3.new(10, 2.2, 0.2))

	-- طاولة الإيجاز + أمر المناوبة
	newPart(folder, { Name = "BriefingTable", Size = Vector3.new(10, 3, 5), CFrame = CFrame.new(0, y0 + 1.5, 6), Color = C.MetalDark, Material = Enum.Material.Metal })
	documentPickup(folder, "ShiftOrder", CFrame.new(1.5, y0 + 3.04, 6) * CFrame.Angles(0, math.rad(-8), 0))
	-- أقنعة معلقة (ديكور)
	for i = 0, 3 do
		newPart(folder, { Name = "MaskHook", Size = Vector3.new(1.2, 1.4, 0.6), CFrame = CFrame.new(W / 2 - 0.6, y0 + 6, -9 + i * 6), Color = Color3.fromRGB(30, 32, 30), Material = Enum.Material.SmoothPlastic })
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.CFrame = CFrame.lookAt(Vector3.new(0, y0 + 0.5, -8), Vector3.new(0, y0 + 0.5, 10))
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.AllowTeamChangeOnTouch = false
	spawn.Duration = 0
	spawn.Parent = folder
	MapBuilder.LobbySpawn = spawn
end

---------------------------------------------------------------------
-- منطقة غاز تجريبية خفيفة (لتجربة كاشف الغاز في الجزء الأول)
---------------------------------------------------------------------
local function buildDemoGas(folder)
	local reactor = MapBuilder.Rooms.AcidReactor
	if not reactor then
		return
	end
	local door = reactor.Model:GetAttribute("DoorPosition")
	local zone = newPart(folder, {
		Name = "GasZone_DoorLeak",
		Size = Vector3.new(16, 12, 14),
		CFrame = CFrame.new(door + Vector3.new(0, 6, 0)),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Tags = { "GasZone" },
		Attributes = { PPM = 28, Falloff = true, ZoneName = "تسرب خفيف — باب R-401" },
	})
	local smoke = Instance.new("Smoke")
	smoke.Color = Color3.fromRGB(190, 200, 120)
	smoke.Opacity = 0.08
	smoke.RiseVelocity = 1
	smoke.Size = 6
	smoke.Parent = zone
end

---------------------------------------------------------------------
-- البناء الكامل
---------------------------------------------------------------------
function MapBuilder.Build()
	local old = workspace:FindFirstChild("Facility")
	if old then
		old:Destroy()
	end
	local baseplate = workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end
	local defaultSpawn = workspace:FindFirstChild("SpawnLocation")
	if defaultSpawn then
		defaultSpawn:Destroy()
	end

	local facility = Instance.new("Folder")
	facility.Name = "Facility"
	local rooms = Instance.new("Folder")
	rooms.Name = "Rooms"
	rooms.Parent = facility
	local corridor = Instance.new("Folder")
	corridor.Name = "Corridor"
	corridor.Parent = facility
	local lobby = Instance.new("Folder")
	lobby.Name = "Lobby"
	lobby.Parent = facility
	local anomalies = Instance.new("Folder")
	anomalies.Name = "Anomalies"
	anomalies.Parent = facility
	local dynamic = Instance.new("Folder")
	dynamic.Name = "Dynamic"
	dynamic.Parent = facility
	MapBuilder.Folders = { Facility = facility, Rooms = rooms, Corridor = corridor, Lobby = lobby, Anomalies = anomalies, Dynamic = dynamic }

	MapBuilder.SetupLighting()

	local x = { N = 0, S = 0 }
	local first = { N = true, S = true }
	camCounter = 0
	for _, def in ipairs(Config.Rooms) do
		buildRoom(rooms, def, x[def.Side], first[def.Side])
		first[def.Side] = false
		x[def.Side] += def.Width
	end
	buildCorridor(corridor, x)
	buildLobby(lobby)
	buildDemoGas(dynamic)

	facility.Parent = workspace
	print(("[MapBuilder] تم بناء المنشأة: %d غرفة، %d كاميرا"):format(#Config.Rooms, camCounter))
end

function MapBuilder.GetRoom(id)
	return MapBuilder.Rooms[id]
end

return MapBuilder
