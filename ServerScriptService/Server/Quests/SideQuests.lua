--[[
	المكان: ServerScriptService > Server > Quests > SideQuests   (ModuleScript)
	المهام الجانبية الخمس — كل واحدة تعطي دليلاً واحداً (5 أدلة للنهاية الحقيقية):
	  SQ1 غويانيا 1987: جهاز الكثافة → بصمات زرقاء مضيئة → خزانة ماجد (دفتره + رسمة ليان)
	  SQ2 ساغو 2006: الزحف تحت ستارة التهوية → 7 خوذات → رسالة الوداع، وسماعة الطوارئ تكذب
	  SQ3 توكايمورا 1999 + تكساس سيتي 2005: الدلو المنصهر والظلال المحترقة → 3 أوراق مناوبات سالم
	  SQ4 بايفورد دولفين 1983: موازنة ضغط 4 حجرات بالصمامات → فتح الحجرة → المسجل الأسود
	  SQ5 برومادينيو 2019 + أبيرفان 1966: الوقوف أمام زجاج صالة الطعام → تقرير التحذير المرفوض
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Silhouette = require(Shared:WaitForChild("Silhouette"))
local SC = Config.SideQuests

local Side = {}
local Quest, Registry
local data = {}

local CYAN = Color3.fromRGB(80, 200, 255)

local function paper(parent, name, cf)
	return Quest.NewPart(parent, {
		Name = name,
		Size = Vector3.new(1.3, 0.06, 1.8),
		CFrame = cf,
		Color = Color3.fromRGB(215, 205, 175),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
	})
end

function Side.Reset()
	data = {
		Handprints = {},
		HelmetsFound = 0,
		PagesFound = 0,
		Pressures = table.clone(SC.BayfordStart),
		Balanced = false,
		StandTime = 0,
		DrawerUnlocked = false,
	}
end

---------------------------------------------------------------------
-- SQ1 — غويانيا
---------------------------------------------------------------------
local function setupSQ1()
	local den, rst = Quest.Room("DensityRoom"), Quest.Room("BreakRoom")
	if not den or not rst then
		return
	end
	local gauge
	for _, d in ipairs(den.Model:GetDescendants()) do
		if CollectionService:HasTag(d, "DensityGauge") then
			gauge = d
		end
	end
	-- خزانة ماجد = رابع خزانة
	local lockers = {}
	for _, d in ipairs(rst.Model:GetChildren()) do
		if d.Name == "Locker" then
			table.insert(lockers, d)
		end
	end
	table.sort(lockers, function(a, b)
		return a.Position.X < b.Position.X
	end)
	local locker = lockers[4] or lockers[1]
	if locker then
		locker.Name = "Locker_Majed"
	end

	-- مسار البصمات: من الجهاز → باب الغرفة → الممر → باب الاستراحة → الخزانة
	local y = Config.FacilityY + 0.03
	local points = {}
	local function addSegment(a, b)
		local dist = (b - a).Magnitude
		local n = math.max(1, math.floor(dist / 3.2))
		for k = 0, n do
			table.insert(points, a:Lerp(b, k / n))
		end
	end
	local gaugePos = gauge and Vector3.new(gauge.Position.X, y, gauge.Position.Z) or Vector3.new(den.Info.cx, y, den.Info.cz)
	local denDoor = den.Model:GetAttribute("DoorPosition")
	local rstDoor = rst.Model:GetAttribute("DoorPosition")
	local half = Config.Corridor.Width / 2
	local laneZ = den.Info.sign * (half - 3)
	addSegment(gaugePos, Vector3.new(denDoor.X, y, denDoor.Z))
	addSegment(Vector3.new(denDoor.X, y, laneZ), Vector3.new(rstDoor.X, y, laneZ))
	if locker then
		addSegment(Vector3.new(rstDoor.X, y, rstDoor.Z), Vector3.new(locker.Position.X, y, locker.Position.Z - rst.Info.sign * 2))
	end
	local folder = Instance.new("Folder")
	folder.Name = "GoianiaHandprints"
	folder.Parent = rst.Model
	for idx, p in ipairs(points) do
		local nextP = points[idx + 1] or p + Vector3.new(1, 0, 0)
		local dir = nextP - p
		if dir.Magnitude < 0.01 then
			dir = Vector3.new(1, 0, 0)
		end
		local side = (idx % 2 == 0) and 0.4 or -0.4
		local cf = CFrame.lookAt(p, p + Vector3.new(dir.X, 0, dir.Z)) * CFrame.new(side, 0, 0)
		local print_ = Quest.NewPart(folder, {
			Name = "Handprint",
			Size = Vector3.new(0.7, 0.04, 1),
			CFrame = cf,
			Color = CYAN,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			Transparency = 1,
			CastShadow = false,
		})
		table.insert(data.Handprints, print_)
	end
	-- بصمات على الخزانة نفسها
	if locker then
		for k = 1, 3 do
			local hp = Quest.NewPart(folder, {
				Name = "Handprint",
				Size = Vector3.new(0.6, 0.8, 0.04),
				CFrame = locker.CFrame * CFrame.new((k - 2) * 0.5, (k - 2) * 0.6, -rst.Info.sign * 1.03),
				Color = CYAN,
				Material = Enum.Material.Neon,
				CanCollide = false,
				Transparency = 1,
			})
			table.insert(data.Handprints, hp)
		end
	end

	if gauge then
		Quest.Prompt(gauge, { Action = "فحص جهاز قياس الكثافة", Object = "Cs-137", Hold = 1.5 }, function(player, prompt)
			prompt.Enabled = false
			Quest.DiscoverSide("SQ1", "اتبعوا البصمات الزرقاء المضيئة")
			Registry.PlayerState.AddHallucination(player, 4)
			Quest.Notify(nil, "غطاء المصدر مكسور... وفي الظلام تظهر بصمات زرقاء مضيئة.", "warn")
			for i, hp in ipairs(data.Handprints) do
				task.delay(i * 0.04, function()
					hp.Transparency = 0.35
				end)
			end
			Quest.Radio("أبو صالح", "ماجد... كان يلمع إيده للأطفال في الاستراحة. ما كان أحد يعرف إنه سم.")
		end)
	end
	if locker then
		Quest.Prompt(locker, { Action = "فتح الخزانة رقم 4", Object = "ماجد", Hold = 1 }, function(player, prompt)
			if Quest.Get("SQ1") == "Hidden" then
				Quest.Notify(player, "الخزانة مقفلة بإحكام... شيء ما في غرفة قياس الكثافة قد يدلّكم.", "info")
				return
			end
			prompt.Enabled = false
			Registry.Documents.Grant(nil, "LayanDrawing", true)
			Quest.CompleteSide("SQ1", player, "MajedNotebook")
			Quest.Notify(nil, "داخل الدفتر رسمة طفلة... أُضيفت للأرشيف.", "info")
		end)
	end
end

---------------------------------------------------------------------
-- SQ2 — ساغو
---------------------------------------------------------------------
local function setupSQ2()
	local tun = Quest.Room("CollapsedTunnel")
	if not tun then
		return
	end
	local m, i = tun.Model, tun.Info
	local s = i.sign
	local curtain
	for _, d in ipairs(m:GetDescendants()) do
		if CollectionService:HasTag(d, "VentCurtain") then
			curtain = d
		end
	end
	if not curtain then
		return
	end
	curtain.CanCollide = true -- لا عبور إلا بالزحف

	local prompt = Quest.Prompt(curtain, { Action = "الزحف تحت ستارة التهوية", Object = "ستارة التهوية", Hold = 1, Distance = 7 }, function(player)
		local root = Registry.PlayerState.GetRoot(player)
		if not root then
			return
		end
		local rel = curtain.CFrame:PointToObjectSpace(root.Position)
		local targetSide = rel.Z > 0 and -1 or 1
		Quest.Effect(player, "Crawl", { Duration = 1.6 })
		Quest.DiscoverSide("SQ2", data.HelmetsFound .. "/" .. SC.SagoHelmets .. " خوذات")
		task.delay(0.8, function()
			local r = Registry.PlayerState.GetRoot(player)
			if r then
				r.CFrame = curtain.CFrame * CFrame.new(0, -(curtain.Size.Y / 2) + 3, targetSide * 4)
			end
		end)
	end)
	prompt.Name = "CrawlPrompt"

	-- الخوذات السبع خلف الستارة
	local behindStart = curtain.Position.Z + s * 3
	local rng = Random.new(2006)
	for k = 1, SC.SagoHelmets do
		local pos = Vector3.new(i.x0 + 3 + ((k - 1) % 4) * ((i.W - 6) / 3), i.y0 + 0.7, behindStart + s * (4 + math.floor((k - 1) / 4) * 8 + rng:NextNumber(0, 3)))
		local helmet = Quest.NewPart(m, {
			Name = "MinerHelmet",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(1.6, 1.6, 1.6),
			CFrame = CFrame.new(pos) * CFrame.Angles(rng:NextNumber(-0.5, 0.5), rng:NextNumber(0, 6), 0),
			Color = Color3.fromRGB(200, 160, 30),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
		})
		local lamp = Quest.NewPart(m, {
			Name = "HelmetLamp",
			Size = Vector3.new(0.4, 0.4, 0.2),
			CFrame = helmet.CFrame * CFrame.new(0, 0.3, -0.75),
			Color = Color3.fromRGB(255, 240, 180),
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
		local light = Instance.new("PointLight")
		light.Range = 5
		light.Brightness = 0.4
		light.Color = Color3.fromRGB(255, 230, 170)
		light.Parent = lamp
		Quest.Prompt(helmet, { Action = "فحص الخوذة", Object = "خوذة عامل " .. k, Hold = 0.6, Distance = 6 }, function(player, p)
			p.Enabled = false
			light.Enabled = false
			data.HelmetsFound += 1
			Quest.DiscoverSide("SQ2", data.HelmetsFound .. "/" .. SC.SagoHelmets .. " خوذات")
			if data.HelmetsFound >= SC.SagoHelmets then
				local letter = paper(m, "FarewellLetter", CFrame.new(i.cx, i.y0 + 0.05, behindStart + s * 22) * CFrame.Angles(0, 0.4, 0))
				Quest.Prompt(letter, { Action = "قراءة الورقة", Object = "ظهر تصريح عمل", Hold = 0.6 }, function(pl, pp)
					pp.Enabled = false
					Quest.CompleteSide("SQ2", pl, "SagoFarewell")
				end)
				Quest.Notify(nil, "سبع خوذات... وبينها ورقة مطوية على الأرض.", "warn")
			end
		end)
	end

	-- سماعة الطوارئ الكاذبة
	local speaker = Quest.NewPart(m, {
		Name = "EmergencySpeaker",
		Size = Vector3.new(1.4, 1, 1),
		CFrame = CFrame.new(i.cx, i.y0 + i.H - 1.5, behindStart + s * 2),
		Color = Color3.fromRGB(60, 60, 60),
		Material = Enum.Material.Metal,
	})
	data.Speaker = speaker
	local lies = {
		"...هنا غرفة الطوارئ. فريق الإنقاذ وصل. اثبتوا مكانكم.",
		"تم التأكد: جميع العمال بخير. الإنقاذ في الطريق.",
		"لا تتحركوا. الهواء آمن. الإنقاذ وصل... وصل... وصل...",
	}
	task.spawn(function()
		local idx = 0
		while speaker.Parent do
			task.wait(18)
			local inside = Quest.PlayersInRoom("CollapsedTunnel")
			if #inside > 0 and Quest.InShift() then
				idx = idx % #lies + 1
				Quest.Radio("سماعة الطوارئ", lies[idx], { Targets = inside, Channel = "PA", Style = "Glitch" })
				Quest.Effect(inside, "PAChime", { Position = speaker.Position })
			end
		end
	end)
end

---------------------------------------------------------------------
-- SQ3 — توكايمورا + تكساس سيتي
---------------------------------------------------------------------
local function setupSQ3()
	local mix = Quest.Room("MixingRoom")
	if not mix then
		return
	end
	local m, i = mix.Model, mix.Info
	local s = i.sign
	-- دلو منصهر يتوهج
	local bucket = m:FindFirstChild("SteelBucket")
	if bucket then
		bucket.CFrame = bucket.CFrame * CFrame.Angles(0, 0, math.rad(-12))
		bucket.Color = Color3.fromRGB(70, 50, 40)
		local glow = Quest.NewPart(m, {
			Name = "MoltenPool",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.1, 3.2, 3.2),
			CFrame = CFrame.new(bucket.Position.X, i.y0 + 0.05, bucket.Position.Z + 0.8) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(90, 140, 255),
			Material = Enum.Material.Neon,
			Transparency = 0.4,
			CanCollide = false,
		})
		local l = Instance.new("PointLight")
		l.Color = Color3.fromRGB(90, 140, 255)
		l.Range = 8
		l.Brightness = 0.8
		l.Parent = glow
	end
	-- ظلال محترقة على الجدار الخلفي
	for k = 0, 1 do
		local base = CFrame.lookAt(Vector3.new(i.cx - 5 + k * 7, i.y0, i.backZ - s * 0.55), Vector3.new(i.cx - 5 + k * 7, i.y0, i.cz))
		local sil = Silhouette.build(base, { Parent = m, Scale = 0.85 + k * 0.1, Transparency = 0.25 })
		sil.Name = "BurntShadow"
		for _, part in ipairs(sil:GetDescendants()) do
			if part:IsA("Part") then
				if part.Shape == Enum.PartType.Ball then
					-- الرأس الكروي يتحول لقرص مسطح على الجدار
					local d = part.Size.X
					part.Shape = Enum.PartType.Cylinder
					part.Size = Vector3.new(0.05, d, d)
					part.CFrame = part.CFrame * CFrame.Angles(0, math.rad(90), 0)
				else
					part.Size = Vector3.new(part.Size.X, part.Size.Y, 0.05)
				end
				part.Color = Color3.fromRGB(12, 10, 9)
			end
		end
	end
	-- أوراق سالم الثلاث
	local spots = {
		CFrame.new(i.x0 + 4, i.y0 + 0.05, i.frontZ + s * 6) * CFrame.Angles(0, 1.2, 0),
		CFrame.new(i.cx + 9, i.y0 + 0.05, i.cz + s * 4) * CFrame.Angles(0, -0.5, 0),
		CFrame.new(i.x0 + i.W - 3, i.y0 + 0.05, i.backZ - s * 3) * CFrame.Angles(0, 0.2, 0),
	}
	for k, cf in ipairs(spots) do
		local pg = paper(m, "SalemPage" .. k, cf)
		Quest.Prompt(pg, { Action = "أخذ ورقة المناوبة", Object = "صفحة " .. k .. "/3", Hold = 0.5, Distance = 6 }, function(player, p)
			p.Enabled = false
			pg.Transparency = 1
			data.PagesFound += 1
			Quest.DiscoverSide("SQ3", data.PagesFound .. "/3 أوراق مناوبات")
			if data.PagesFound >= 3 then
				Quest.CompleteSide("SQ3", player, "SalemShiftLog")
				Quest.Radio("أبو صالح", "سالم... قلت له يروح يرتاح. قال: إذا رحت مين يخلط؟ خلطوا عنه بالدلو.")
			end
		end)
	end
end

---------------------------------------------------------------------
-- SQ4 — بايفورد دولفين
---------------------------------------------------------------------
local boardLabels = {}

local function refreshBoard()
	for k, lbl in ipairs(boardLabels) do
		local v = data.Pressures[k]
		lbl.Text = string.format("CH-%d  %s  %d bar", k, string.rep("█", v) .. string.rep("░", SC.BayfordMax - v), v)
		lbl.TextColor3 = (v == SC.BayfordTarget) and Color3.fromRGB(150, 255, 170) or Color3.fromRGB(255, 190, 80)
	end
end

local function setupSQ4()
	local dcp = Quest.Room("Decompression")
	if not dcp then
		return
	end
	local m, i = dcp.Model, dcp.Info
	local s = i.sign
	-- لوحة الضغط
	local boardPos = Vector3.new(i.x0 + 6, i.y0 + 7, i.backZ - s * 0.6)
	local board = Quest.NewPart(m, {
		Name = "PressureBoard",
		Size = Vector3.new(9, 6, 0.3),
		CFrame = CFrame.lookAt(boardPos, boardPos + Vector3.new(0, 0, -s)),
		Color = Color3.fromRGB(15, 20, 16),
		Material = Enum.Material.SmoothPlastic,
	})
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 40
	sg.LightInfluence = 0.2
	sg.Parent = board
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 0.16)
	t.Font = Enum.Font.Code
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(150, 255, 170)
	t.Text = "CHAMBER PRESSURE — TARGET " .. SC.BayfordTarget .. " bar"
	t.Parent = sg
	boardLabels = {}
	for k = 1, 4 do
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Position = UDim2.fromScale(0.03, 0.18 + (k - 1) * 0.2)
		l.Size = UDim2.fromScale(0.94, 0.18)
		l.Font = Enum.Font.Code
		l.TextScaled = true
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.Parent = sg
		boardLabels[k] = l
	end
	refreshBoard()

	-- الصمامات: صمام k ينقل 1 bar من الحجرة k إلى الحجرة التالية (k+1، والرابع إلى الأول)
	for _, d in ipairs(m:GetDescendants()) do
		if CollectionService:HasTag(d, "PressureValve") then
			local k = d:GetAttribute("ValveIndex")
			local nextK = k % 4 + 1
			Quest.Prompt(d, { Action = string.format("تدوير الصمام V-%d (من %d إلى %d)", k, k, nextK), Object = "صمام معادلة", Hold = 0.8, Distance = 6 }, function(player)
				if data.Balanced then
					return
				end
				Quest.DiscoverSide("SQ4", "وازنوا ضغط الحجرات الأربع على " .. SC.BayfordTarget .. " bar")
				local p = data.Pressures
				if p[k] <= 0 then
					Quest.Notify(player, "الحجرة " .. k .. " فارغة.", "info")
					return
				end
				if p[nextK] + 1 > SC.BayfordMax then
					Registry.PlayerState.AddHallucination(player, 4)
					Quest.Notify(player, "⚠ ضغط زائد في الحجرة " .. nextK .. "! الجدار ينبعج...", "danger")
					Quest.Effect(Quest.PlayersInRoom("Decompression"), "Shake", { Strength = 0.7, Duration = 0.8 })
					return
				end
				p[k] -= 1
				p[nextK] += 1
				refreshBoard()
				d.CFrame = d.CFrame * CFrame.Angles(math.rad(45), 0, 0)
				local balanced = true
				for _, v in ipairs(p) do
					if v ~= SC.BayfordTarget then
						balanced = false
					end
				end
				if balanced then
					data.Balanced = true
					Quest.Step("SQ4", "الضغط متوازن — افتحوا الحجرة")
					Quest.Notify(nil, "✔ الضغط متوازن في الحجرات الأربع.", "ok")
				end
			end)
		end
	end

	local hatch = m:FindFirstChild("PressureHatch")
	data.Hatch = hatch
	if hatch then
		Quest.Prompt(hatch, { Action = "فتح الحجرة", Object = "مشبك الحجرة", Hold = 2 }, function(player, prompt)
			Quest.DiscoverSide("SQ4", "وازنوا ضغط الحجرات الأربع على " .. SC.BayfordTarget .. " bar")
			if not data.Balanced then
				Registry.PlayerState.AddViolation(player, "محاولة فتح حجرة تحت الضغط")
				local _, hum = Registry.PlayerState.GetRoot(player)
				if hum then
					hum:TakeDamage(25)
				end
				Quest.Effect(player, "Shake", { Strength = 1.2, Duration = 1 })
				Quest.Radio("أبو صالح", "لا! المشبك ما له قفل بيني... إذا انفتح تحت الضغط ما يبقى أحد. وازنوا الضغط أول.", { Style = "Glitch" })
				return
			end
			prompt.Enabled = false
			hatch.Transparency = 0.6
			hatch.CanCollide = false
			local rec = Quest.NewPart(m, {
				Name = "BlackRecorder",
				Size = Vector3.new(1.4, 0.8, 1),
				CFrame = hatch.CFrame * CFrame.new(0, -3.4, 0),
				Color = Color3.fromRGB(15, 15, 15),
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
			})
			Quest.Prompt(rec, { Action = "أخذ المسجل الأسود", Object = "DCP-REC-13", Hold = 0.8 }, function(pl, pp)
				pp.Enabled = false
				rec.Transparency = 1
				Quest.CompleteSide("SQ4", pl, "BlackRecorder")
			end)
		end)
	end
end

---------------------------------------------------------------------
-- SQ5 — برومادينيو + أبيرفان
---------------------------------------------------------------------
local function setupSQ5()
	local caf, sup = Quest.Room("Cafeteria"), Quest.Room("SupervisorOffice")
	if not caf then
		return
	end
	local m, i = caf.Model, caf.Info
	local s = i.sign
	local glassZ = i.backZ - s * 6
	local glass = Quest.NewPart(m, {
		Name = "MudGlass",
		Size = Vector3.new(i.W, i.H, 0.4),
		CFrame = CFrame.new(i.cx, i.y0 + i.H / 2, glassZ),
		Color = Color3.fromRGB(130, 150, 140),
		Material = Enum.Material.Glass,
		Transparency = 0.55,
	})
	Quest.NewPart(m, {
		Name = "Mud",
		Size = Vector3.new(i.W, i.H, 5.4),
		CFrame = CFrame.new(i.cx, i.y0 + i.H / 2, glassZ + s * 2.95),
		Color = Color3.fromRGB(85, 60, 38),
		Material = Enum.Material.Mud,
	})
	-- لاسلكيات تحت الطين ترن
	local rng = Random.new(2019)
	for k = 1, 5 do
		local r = Quest.NewPart(m, {
			Name = "BuriedRadio",
			Size = Vector3.new(0.6, 1.2, 0.4),
			CFrame = CFrame.new(i.x0 + 4 + (k - 1) * ((i.W - 8) / 4), i.y0 + rng:NextNumber(1, i.H - 3), glassZ + s * 0.5) * CFrame.Angles(0, 0, rng:NextNumber(-1, 1)),
			Color = Color3.fromRGB(25, 25, 25),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
		})
		local led = Quest.NewPart(m, {
			Name = "RadioLED",
			Size = Vector3.new(0.15, 0.15, 0.15),
			CFrame = r.CFrame * CFrame.new(0, 0.5, -s * 0.22),
			Color = Color3.fromRGB(255, 60, 40),
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
		local snd = Instance.new("Sound")
		snd.SoundId = "rbxasset://sounds/electronicpingshort.wav"
		snd.Looped = true
		snd.Volume = 0.35
		snd.PlaybackSpeed = 0.7 + k * 0.08
		snd.RollOffMaxDistance = 40
		snd.RollOffMinDistance = 4
		local eq = Instance.new("EqualizerSoundEffect")
		eq.HighGain = -25
		eq.MidGain = -4
		eq.LowGain = 2
		eq.Parent = snd
		snd.Parent = r
		task.delay(k * 0.37, function()
			if snd.Parent then
				snd:Play()
			end
		end)
		task.spawn(function()
			while led.Parent do
				led.Transparency = 0
				task.wait(0.15)
				led.Transparency = 0.9
				task.wait(0.6 + k * 0.1)
			end
		end)
	end
	data.CafeteriaGlass = glass

	-- درج مكتب المشرف
	if sup then
		local desk = sup.Model:FindFirstChild("SupervisorDesk")
		if desk then
			local drawer = Quest.NewPart(sup.Model, {
				Name = "LockedDrawer",
				Size = Vector3.new(2.4, 0.9, 0.3),
				CFrame = desk.CFrame * CFrame.new(1.8, 0.4, -sup.Info.sign * 1.85),
				Color = Color3.fromRGB(70, 52, 38),
				Material = Enum.Material.Wood,
			})
			Quest.Prompt(drawer, { Action = "سحب التقرير من الدرج", Object = "درج المشرف", Hold = 1.2 }, function(player, prompt)
				if not data.DrawerUnlocked then
					Quest.Notify(player, "الدرج مقفل... وكأنه ينتظر أن يسمع أحدٌ شيئاً أولاً.", "info")
					return
				end
				prompt.Enabled = false
				Quest.CompleteSide("SQ5", player, "RejectedLeakReport")
			end)
		end
	end
end

local function sq5Tick(dt)
	if data.DrawerUnlocked or not data.CafeteriaGlass or not data.CafeteriaGlass.Parent then
		return
	end
	local near = Quest.PlayersNear(data.CafeteriaGlass.Position - Vector3.new(0, data.CafeteriaGlass.Size.Y / 2 - 3, 0), 12)
	if #near > 0 then
		Quest.DiscoverSide("SQ5", "قفوا أمام الزجاج... واستمعوا")
		data.StandTime += dt
		Quest.Step("SQ5", string.format("الاستماع: %d/%d ث", math.floor(data.StandTime), SC.CafeteriaStandTime))
		if data.StandTime >= SC.CafeteriaStandTime then
			data.DrawerUnlocked = true
			Quest.Step("SQ5", "التقرير في درج مكتب المشرف SUP-09")
			Quest.Radio("أبو صالح", "كانوا يتغدّون... اللاسلكيات ما زالت ترن تحتهم. التقرير كان في درج المشرف. مرفوض. لأنه مكلف.", { Targets = near })
			Quest.Effect(near, "Flash", { Color = Color3.fromRGB(90, 60, 30), Duration = 1.2 })
		end
	else
		data.StandTime = math.max(0, data.StandTime - dt * 0.5)
	end
end

-- للقرين: فتح الحجرة قبل موازنة الضغط
function Side.LureTarget()
	if data.Hatch and data.Hatch.Parent and not data.Balanced and Quest and not Quest.IsDone("SQ4") then
		return data.Hatch, "SQ4"
	end
	return nil
end

---------------------------------------------------------------------
-- اكتشاف تلقائي عند دخول الغرف
---------------------------------------------------------------------
local DISCOVERY = {
	{ Room = "DensityRoom", Id = "SQ1", Text = "افحصوا جهاز قياس الكثافة" },
	{ Room = "CollapsedTunnel", Id = "SQ2", Text = "ستارة التهوية... هل يوجد أحد خلفها؟" },
	{ Room = "MixingRoom", Id = "SQ3", Text = "اجمعوا أوراق المناوبات المبعثرة (0/3)" },
	{ Room = "Decompression", Id = "SQ4", Text = "وازنوا ضغط الحجرات الأربع" },
	{ Room = "Cafeteria", Id = "SQ5", Text = "قفوا أمام الزجاج... واستمعوا" },
}

function Side.Setup(quest)
	Quest = quest
	setupSQ1()
	setupSQ2()
	setupSQ3()
	setupSQ4()
	setupSQ5()
end

function Side.Init(registry)
	Registry = registry
	Side.Reset()
	task.spawn(function()
		while true do
			task.wait(0.5)
			if Quest and Quest.InShift() then
				for _, d in ipairs(DISCOVERY) do
					if Quest.Get(d.Id) == "Hidden" and #Quest.PlayersInRoom(d.Room) > 0 then
						Quest.DiscoverSide(d.Id, d.Text)
					end
				end
				sq5Tick(0.5)
			end
		end
	end)
end

return Side
