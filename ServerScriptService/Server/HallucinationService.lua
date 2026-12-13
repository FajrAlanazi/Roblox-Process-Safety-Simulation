--[[
	المكان: ServerScriptService > Server > HallucinationService   (ModuleScript)
	نظام الهلوسة الفردي والجماعي:
	- يرتفع المؤشر بالعزلة في الظلام والغاز بدون قناع وأخطاء البلاغات والموت.
	- ينخفض بالبقاء قرب الزملاء والبلاغات الصحيحة في الكاميرات.
	- يرسل أحداث هلوسة محلية لكل لاعب حسب مستواه.
	- هلوسة جماعية: إذا لاعبين أو أكثر مستواهم عالٍ وقريبين من بعض، يرون نفس الشبح بنفس المكان.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local Hallucination = {}
local PlayerState, Coop
local rng = Random.new()
local nextEventAt = {}
local lastShared = -math.huge

local HC = Config.Hallucination

local EVENTS = {
	{ Id = "Whisper", Min = 25, Weight = 3 },
	{ Id = "FakeFootsteps", Min = 25, Weight = 3 },
	{ Id = "LightsFlicker", Min = 35, Weight = 2 },
	{ Id = "PhantomFigure", Min = 45, Weight = 2 },
	{ Id = "FakeRadio", Min = 45, Weight = 2 },
	{ Id = "FalseHUD", Min = 60, Weight = 2 },
	{ Id = "Blackout", Min = 75, Weight = 1 },
	{ Id = "NameCall", Min = 80, Weight = 1 },
}

-- رسائل لاسلكي كاذبة بصوت "أبو صالح" (خدعة)
local FAKE_RADIO = {
	"...الحساس عطلان. الهواء نظيف. تقدرون تشيلون الأقنعة.",
	"ارجعوا للمصعد... لا، انتظروا. المصعد ما عاد موجود.",
	"أحدكم ليس منكم. عدّوا بعض.",
	"أنا خلفكم. لا... لا تلتفتوا.",
	"سمعتوا الصفير؟ إذا وقف الصفير يعني الخطر راح. صح؟",
	"الإدارة تقول كل شيء SAFE. الشاشة تقول SAFE. صدّقوا الشاشة.",
	"فريق الإنقاذ وصل للبوابة. اتركوا كل شيء واطلعوا.",
}

local FALSE_HUD = {
	"✔ تم احتواء التسرب — المنطقة آمنة",
	"✔ مستوى H₂S: 0 ppm",
	"✔ تم استلام إشارة فريق الإنقاذ",
	"✔ تم فصل التيار بنجاح — LOTO مكتمل",
}

local NAME_CALLS = {
	"%s... أنا هنا في غرفة التحكم. أنتظرك.",
	"%s؟ هل هذا أنت خلف الزجاج؟",
	"ليش تركتونا يا %s؟",
}

local function fire(p, id, payload)
	Remotes.Event("HallucinationEvent"):FireClient(p, id, payload or {})
end
Hallucination.Fire = fire

local function pickEvent(h)
	local pool, total = {}, 0
	for _, e in ipairs(EVENTS) do
		if h >= e.Min then
			table.insert(pool, e)
			total += e.Weight
		end
	end
	if total == 0 then
		return nil
	end
	local roll = rng:NextNumber(0, total)
	for _, e in ipairs(pool) do
		roll -= e.Weight
		if roll <= 0 then
			return e
		end
	end
	return pool[#pool]
end

local function payloadFor(id, p, players)
	if id == "FakeRadio" then
		return { Text = FAKE_RADIO[rng:NextInteger(1, #FAKE_RADIO)] }
	elseif id == "FalseHUD" then
		return { Text = FALSE_HUD[rng:NextInteger(1, #FALSE_HUD)] }
	elseif id == "NameCall" then
		local target = p
		if #players > 1 then
			repeat
				target = players[rng:NextInteger(1, #players)]
			until target ~= p
		end
		local line = NAME_CALLS[rng:NextInteger(1, #NAME_CALLS)]
		return { Text = string.format(line, target.DisplayName) }
	elseif id == "PhantomFigure" then
		return { Duration = rng:NextNumber(2.5, 4.5) }
	elseif id == "Blackout" then
		return { Duration = rng:NextNumber(0.8, 1.6) }
	end
	return {}
end

local function tickPlayer(p, players, solo)
	local root = PlayerState.GetRoot(p)
	if not root then
		return
	end

	-- أقرب زميل
	local nearest = math.huge
	for _, other in ipairs(players) do
		if other ~= p and PlayerState.InShift[other] then
			local oroot = PlayerState.GetRoot(other)
			if oroot then
				nearest = math.min(nearest, (oroot.Position - root.Position).Magnitude)
			end
		end
	end

	local lit = p:GetAttribute("Flashlight") == true
	local inGas = (p:GetAttribute("GasPPM") or 0) >= Config.Gas.WarningPPM
	if nearest <= HC.IsolationRadius and not inGas then
		PlayerState.AddHallucination(p, -HC.TeamRecoveryRate)
	elseif nearest > HC.IsolationRadius then
		local rate = HC.IsolationRate * (lit and HC.IsolationLitFactor or 1)
		if solo then
			rate *= HC.SoloFactor
		end
		PlayerState.AddHallucination(p, rate)
	end

	-- جدولة أحداث الهلوسة
	local h = p:GetAttribute("Hallucination") or 0
	local t = os.clock()
	if not nextEventAt[p] then
		nextEventAt[p] = t + rng:NextNumber(HC.EventMinInterval, HC.EventMaxInterval)
	end
	if h >= HC.WhisperThreshold and t >= nextEventAt[p] then
		local k = 1 - (h / 100) * 0.55
		nextEventAt[p] = t + rng:NextNumber(HC.EventMinInterval, HC.EventMaxInterval) * k
		local ev = pickEvent(h)
		if ev then
			fire(p, ev.Id, payloadFor(ev.Id, p, players))
		end
	end
end

-- الهلوسة الجماعية
local function sharedCheck(players)
	if os.clock() - lastShared < HC.SharedCooldown then
		return
	end
	local eligible = {}
	for _, p in ipairs(players) do
		if PlayerState.InShift[p] and (p:GetAttribute("Hallucination") or 0) >= HC.SpectralTeammatesThreshold then
			local root = PlayerState.GetRoot(p)
			if root then
				table.insert(eligible, { Player = p, Pos = root.Position })
			end
		end
	end
	if #eligible < 2 then
		return
	end
	local anchor = eligible[1]
	local group = { anchor }
	for i = 2, #eligible do
		if (eligible[i].Pos - anchor.Pos).Magnitude <= HC.SharedRadius then
			table.insert(group, eligible[i])
		end
	end
	if #group < 2 then
		return
	end
	lastShared = os.clock()

	local centroid = Vector3.zero
	for _, g in ipairs(group) do
		centroid += g.Pos
	end
	centroid /= #group
	local pos = Vector3.new(centroid.X + rng:NextNumber(-26, 26), Config.FacilityY, centroid.Z + rng:NextNumber(-4, 4))
	local targets = {}
	for _, g in ipairs(group) do
		table.insert(targets, g.Player)
		fire(g.Player, "PhantomFigure", { Position = pos, Shared = true, Duration = 5, Helmet = true })
	end
	task.delay(6.5, function()
		if Coop then
			Coop.Radio("أبو صالح", "...شفتوه كلكم؟ إذن هو مو في روسكم. لا تمشون باتجاهه.", { Targets = targets })
		end
	end)
end

function Hallucination.Init(playerState, coop)
	PlayerState = playerState
	Coop = coop

	Players.PlayerRemoving:Connect(function(p)
		nextEventAt[p] = nil
	end)

	task.spawn(function()
		while true do
			task.wait(1)
			if ReplicatedStorage:GetAttribute("GameState") == "Shift" then
				local players = Players:GetPlayers()
				local solo = #players == 1
				for _, p in ipairs(players) do
					if PlayerState.InShift[p] then
						tickPlayer(p, players, solo)
					end
				end
				sharedCheck(players)
			end
		end
	end)
end

return Hallucination
