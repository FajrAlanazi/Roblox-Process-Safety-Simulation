--[[
	المكان: ServerScriptService > Server > AbuSalehService   (ModuleScript)
	أبو صالح — كبير المهندسين المتوفى منذ 15 سنة:
	- يظهر كظل بخوذة خلف زجاج غرفة التحكم أو في عمق الغرف لثوانٍ ثم يختفي.
	- ظهور عشوائي متباعد أثناء المناوبة.
	- الفصل الثالث: بعد المهمة 3 يكتشف الفريق جثمانه في غرفة التحكم + دفتره الأخير،
	  ثم يُفتح المصعد للعودة.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Silhouette = require(Shared:WaitForChild("Silhouette"))

local AbuSaleh = {}
local Registry, Quest
local rng = Random.new()
local current = nil

local GHOST_ROOMS = { "ControlRoom", "BallMill", "AcidReactor", "SlurryPumps", "Cafeteria", "ElectricalRoom" }

local function ghostCFrame(roomId)
	local room = Registry.MapBuilder.GetRoom(roomId)
	if not room then
		return nil
	end
	local i = room.Info
	if roomId == "ControlRoom" then
		local glass = room.Model:FindFirstChild("ObservationGlass")
		if glass then
			local pos = Vector3.new(glass.Position.X + 2.5, i.y0, glass.Position.Z)
			return CFrame.lookAt(pos, Vector3.new(i.cx - 10, i.y0, i.cz))
		end
	end
	local pos = Vector3.new(i.x0 + rng:NextNumber(4, i.W - 4), i.y0, i.backZ - i.sign * 2.5)
	return CFrame.lookAt(pos, Vector3.new(i.cx, i.y0, i.frontZ))
end

function AbuSaleh.Appear(roomId, duration)
	if current and current.Parent then
		current:Destroy()
	end
	local cf = ghostCFrame(roomId)
	if not cf then
		return
	end
	local model = Silhouette.build(cf, {
		Name = "AbuSalehShade",
		Parent = Registry.MapBuilder.Folders.Dynamic,
		Scale = 1,
		Transparency = 0.45,
		Helmet = true,
		Eyes = false,
	})
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Color = Color3.fromRGB(30, 60, 40)
		end
	end
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(150, 255, 180)
	glow.Range = 7
	glow.Brightness = 0.6
	glow.Parent = model:FindFirstChild("Head")
	current = model
	task.spawn(function()
		local t0 = os.clock()
		while model.Parent and os.clock() - t0 < (duration or 4) do
			Silhouette.setTransparency(model, 0.35 + rng:NextNumber() * 0.4)
			task.wait(0.12)
		end
		for k = 1, 8 do
			Silhouette.setTransparency(model, 0.45 + k * 0.07)
			task.wait(0.05)
		end
		model:Destroy()
	end)
end

---------------------------------------------------------------------
-- الفصل الثالث: غرفة التحكم
---------------------------------------------------------------------
local function buildRemains(room)
	local i = room.Info
	local m = room.Model
	local s = i.sign
	local folder = Instance.new("Model")
	folder.Name = "AbuSalehRemains"
	folder.Parent = m
	-- جالس على الأرض مستنداً إلى الكونسول، والكرسي بجانبه فارغ
	local base = CFrame.lookAt(Vector3.new(i.cx - 5, i.y0, i.backZ - s * 7.6), Vector3.new(i.cx - 5, i.y0, i.frontZ))
	local coverall = Color3.fromRGB(150, 95, 50)
	local function piece(name, size, offset, color, shape)
		return Registry.MapBuilder.NewPart(folder, {
			Name = name,
			Shape = shape,
			Size = size,
			CFrame = base * offset,
			Color = color or coverall,
			Material = Enum.Material.Fabric,
			CanCollide = false,
		})
	end
	piece("Torso", Vector3.new(1.8, 2.4, 0.9), CFrame.new(0, 1.9, 0.6) * CFrame.Angles(math.rad(-15), 0, math.rad(6)))
	piece("LegL", Vector3.new(0.7, 0.7, 2.8), CFrame.new(-0.45, 0.4, -0.9))
	piece("LegR", Vector3.new(0.7, 0.7, 2.8), CFrame.new(0.45, 0.4, -0.9) * CFrame.Angles(0, 0.15, 0))
	piece("ArmL", Vector3.new(0.55, 2.2, 0.55), CFrame.new(-1.25, 1.5, 0.3) * CFrame.Angles(0.3, 0, 0.2))
	piece("ArmR", Vector3.new(0.55, 2.2, 0.55), CFrame.new(1.25, 1.2, -0.2) * CFrame.Angles(0.9, 0, -0.1))
	piece("Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(0.3, 3.5, 0.75) * CFrame.Angles(0, 0, 0.5), Color3.fromRGB(110, 100, 85), Enum.PartType.Ball)
	local helmet = piece("Helmet", Vector3.new(1.6, 1.6, 1.6), CFrame.new(-1.9, 0.6, -0.6), Color3.fromRGB(235, 235, 230), Enum.PartType.Ball)
	helmet.Material = Enum.Material.SmoothPlastic
	-- شارة الاسم
	local badge = piece("Badge", Vector3.new(0.8, 0.5, 0.05), CFrame.new(-0.4, 2.4, 0.1) * CFrame.Angles(math.rad(-15), 0, 0), Color3.fromRGB(230, 230, 220))
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 120
	sg.Parent = badge
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.GothamBold
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(30, 30, 30)
	t.Text = "م. أبو صالح\nكبير المهندسين"
	t.Parent = sg
	-- اللاسلكي ما زال بيده
	local radio = piece("Radio", Vector3.new(0.5, 1, 0.3), CFrame.new(1.4, 0.4, -1.2), Color3.fromRGB(30, 32, 30))
	radio.Material = Enum.Material.SmoothPlastic
	local led = piece("RadioLED", Vector3.new(0.12, 0.12, 0.12), CFrame.new(1.4, 0.95, -1.3), Color3.fromRGB(255, 120, 40))
	led.Material = Enum.Material.Neon
	-- دفتر السجل الأخير
	Registry.MapBuilder.DocumentPickup(m, "AbuSalehLastLog", CFrame.new(i.cx - 2, i.y0 + 3.45, i.backZ - s * 4.6) * CFrame.Angles(0, math.rad(10), 0))
	return folder
end

function AbuSaleh.ChapterThree()
	local room = Registry.MapBuilder.GetRoom("ControlRoom")
	if not room then
		return
	end
	Quest.Objective("الفصل الثالث: أبو صالح يطلب منكم الحضور إلى غرفة التحكم المركزية CTL-00")
	Quest.Radio("أبو صالح", "...أنهيتم الثلاث. تعالوا غرفة التحكم. فيه شي لازم تشوفونه... قبل ما تطلعون.")
	local remains = buildRemains(room)
	local found = false
	local torso = remains:FindFirstChild("Torso")
	Quest.Prompt(torso, { Action = "الاقتراب", Object = "...", Hold = 1.5, Distance = 7 }, function(player, prompt)
		if found then
			return
		end
		found = true
		prompt.Enabled = false
		ReplicatedStorage.QuestState:SetAttribute("BodyFound", true)
		Quest.Effect(nil, "Flash", { Color = Color3.fromRGB(0, 0, 0), Duration = 1.5 })
		task.spawn(function()
			Registry.Coop.RadioSequence({
				{ "أبو صالح", "...إيه. هذا أنا.", 5 },
				{ "أبو صالح", "تلك الليلة أرسلت الكل للمصعد وبقيت أوجّههم من هنا. المصعد طلع... وأنا ما طلعت.", 8 },
				{ "أبو صالح", "خمس عشرة سنة وأنا أوجّه مناوبات ما تجي. أنتم أول من سمعني.", 7 },
				{ "أبو صالح", "الأدلة اللي جمعتوها... هي صوتنا كلنا. لا تخلّونها تندفن مثلنا.", 7 },
				{ "أبو صالح", "المصعد يشتغل الحين. اجتمعوا كلكم عنده. لا تتركون أحد وراكم.", 6 },
			})
			if Registry.Endings then
				Registry.Endings.OpenElevator()
			end
		end)
		AbuSaleh.Appear("ControlRoom", 8)
	end)
end

function AbuSaleh.Setup(quest)
	Quest = quest
	current = nil
end

function AbuSaleh.Init(registry)
	Registry = registry
	-- ظهور عشوائي متباعد
	task.spawn(function()
		while true do
			task.wait(rng:NextNumber(110, 200))
			if ReplicatedStorage:GetAttribute("GameState") == "Shift" then
				AbuSaleh.Appear(GHOST_ROOMS[rng:NextInteger(1, #GHOST_ROOMS)], rng:NextNumber(3, 6))
			end
		end
	end)
end

return AbuSaleh
