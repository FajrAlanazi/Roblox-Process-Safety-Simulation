--[[
	المكان: StarterPlayer > StarterPlayerScripts > ClientModules > HUD   (ModuleScript)
	الواجهة الرئيسية: سجل المناوبة (المؤقت/المنطقة/الهدف)، المؤشرات الحيوية
	(الهلوسة/الأكسجين/فلتر القناع)، قائمة الفريق، الإشعارات، تأثير الاختناق.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Theme = require(Shared:WaitForChild("Theme"))
local SoundLib = require(Shared:WaitForChild("SoundLib"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Device = require(script.Parent:WaitForChild("Device"))

local make, label = Theme.make, Theme.label
local C = Theme.Colors

local HUD = {}
local player = Players.LocalPlayer
local gui, root, toastHolder, chokeFrames
local timerLabel, zoneLabel, objectiveLabel, stateLabel
local setHallu, setOxy, setFilter, halluTitle, maskLabel
local rosterFrame, rosterRows = nil, {}
local GLITCH_CHARS = { "▒", "░", "▓", "#", "%", "؟", "/", "\\" }

---------------------------------------------------------------------
-- أدوات
---------------------------------------------------------------------
local function scramble(text, amount)
	local out = {}
	for _, code in utf8.codes(text) do
		local ch = utf8.char(code)
		if ch ~= " " and math.random() < amount then
			table.insert(out, GLITCH_CHARS[math.random(1, #GLITCH_CHARS)])
		else
			table.insert(out, ch)
		end
	end
	return table.concat(out)
end
HUD.Scramble = scramble

local function segMeter(parent, y, title, segments, color)
	local holder = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 32), Position = UDim2.fromOffset(0, y), Parent = parent })
	local t = label({ Text = title, Size = UDim2.new(1, 0, 0, 13), TextSize = 13, TextColor3 = C.PhosphorDim, Parent = holder })
	local bar = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 12), Position = UDim2.fromOffset(0, 17), Parent = holder })
	local segs = {}
	for i = 1, segments do
		segs[i] = make("Frame", {
			Size = UDim2.new(1 / segments, -2, 1, 0),
			Position = UDim2.new((i - 1) / segments, 1, 0, 0),
			BackgroundColor3 = color,
			BackgroundTransparency = 0.85,
			BorderSizePixel = 0,
			Parent = bar,
		})
	end
	local function set(frac, overrideColor)
		local n = math.floor(math.clamp(frac, 0, 1) * segments + 0.5)
		for i, s in ipairs(segs) do
			s.BackgroundColor3 = overrideColor or color
			s.BackgroundTransparency = (i <= n) and 0.05 or 0.86
		end
	end
	return set, t
end

local function formatTime(seconds)
	seconds = math.max(0, math.floor(seconds))
	return string.format("%02d:%02d", math.floor(seconds / 60), seconds % 60)
end

---------------------------------------------------------------------
-- الإشعارات
---------------------------------------------------------------------
local KIND_COLORS = {
	info = C.Phosphor,
	ok = C.Phosphor,
	warn = C.Amber,
	danger = C.Danger,
}

function HUD.Notify(text, kind)
	local color = KIND_COLORS[kind or "info"] or C.Phosphor
	local toast = make("Frame", {
		BackgroundColor3 = C.Panel,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = -math.floor(os.clock() * 100),
		Parent = toastHolder,
	}, {
		Theme.corner(3),
		Theme.stroke(color, 1.5, 0.1),
		Theme.padding(8, 12, 8, 12),
	})
	make("Frame", { BackgroundColor3 = color, BorderSizePixel = 0, Size = UDim2.new(0, 3, 1, 0), Position = UDim2.new(1, 9, 0, 0), Parent = toast })
	local l = label({
		Text = text,
		TextColor3 = color,
		TextSize = 15,
		TextWrapped = true,
		Font = Theme.Fonts.UI,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = toast,
	})
	SoundLib.play("Click", { Volume = 0.25, PlaybackSpeed = kind == "danger" and 0.6 or 1.1 })
	task.delay(5.5, function()
		if toast.Parent then
			TweenService:Create(toast, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
			TweenService:Create(l, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
			task.wait(0.55)
			toast:Destroy()
		end
	end)
	-- حد أقصى 5 إشعارات
	local toasts = {}
	for _, ch in ipairs(toastHolder:GetChildren()) do
		if ch:IsA("Frame") then
			table.insert(toasts, ch)
		end
	end
	if #toasts > 5 then
		table.sort(toasts, function(a, b)
			return a.LayoutOrder > b.LayoutOrder
		end)
		toasts[1]:Destroy()
	end
end

---------------------------------------------------------------------
-- قائمة الفريق
---------------------------------------------------------------------
local function rebuildRoster()
	for _, row in pairs(rosterRows) do
		row.Frame:Destroy()
	end
	rosterRows = {}
	for i, p in ipairs(Players:GetPlayers()) do
		local f = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34), LayoutOrder = i, Parent = rosterFrame })
		local name = label({ Text = p.DisplayName, Size = UDim2.new(1, 0, 0, 17), TextSize = 15, Font = Theme.Fonts.UIBold, Parent = f })
		local status = label({ Text = "", Size = UDim2.new(1, 0, 0, 14), Position = UDim2.fromOffset(0, 18), TextSize = 12, TextColor3 = C.PhosphorDim, Parent = f })
		rosterRows[p] = { Frame = f, Name = name, Status = status }
	end
end

local function updateRoster()
	local myH = player:GetAttribute("Hallucination") or 0
	local spectral = myH >= Config.Hallucination.SpectralTeammatesThreshold
	for p, row in pairs(rosterRows) do
		if p.Parent then
			local isMe = p == player
			local nameText = p.DisplayName .. (isMe and "  (أنت)" or "")
			if spectral and not isMe then
				nameText = scramble(nameText, 0.35)
			end
			row.Name.Text = nameText
			local parts = {}
			table.insert(parts, p:GetAttribute("MaskOn") and "◉ قناع" or "○ بلا قناع")
			table.insert(parts, p:GetAttribute("Flashlight") and "☼ كشاف" or "· مظلم")
			if p:GetAttribute("WatchingCCTV") then
				table.insert(parts, "▣ كاميرات")
			end
			local oxy = p:GetAttribute("Oxygen") or 100
			local color = C.PhosphorDim
			if oxy < 40 then
				table.insert(parts, "!! اختناق")
				color = C.Danger
			elseif p:GetAttribute("Choking") then
				table.insert(parts, "! غاز")
				color = C.Amber
			end
			if ReplicatedStorage:GetAttribute("GameState") == "Lobby" then
				table.insert(parts, p:GetAttribute("Ready") and "✔ جاهز" or "… غير جاهز")
			end
			row.Status.Text = table.concat(parts, "  ")
			row.Status.TextColor3 = color
		end
	end
end

---------------------------------------------------------------------
-- تحديد المنطقة الحالية
---------------------------------------------------------------------
local function currentZone(pos)
	local facility = workspace:FindFirstChild("Facility")
	local rooms = facility and facility:FindFirstChild("Rooms")
	if rooms then
		for _, m in ipairs(rooms:GetChildren()) do
			local center, size = m:GetAttribute("Center"), m:GetAttribute("Size")
			if center and size then
				local d = pos - center
				if math.abs(d.X) <= size.X / 2 and math.abs(d.Y) <= size.Y / 2 + 2 and math.abs(d.Z) <= size.Z / 2 then
					return m:GetAttribute("DisplayName") or m.Name
				end
			end
		end
	end
	if pos.Y > Config.SurfaceY - 50 then
		return "مبنى السطح — غرفة الإيجاز"
	end
	return "الممر الرئيسي"
end

---------------------------------------------------------------------
-- Init
---------------------------------------------------------------------
function HUD.Init(playerGui)
	gui = Theme.screenGui("HUD", 5, playerGui)
	root = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })

	local compact = Device.IsCompact()
	-- حاوية أعلى اليسار (تحت شريط Roblox العلوي) — على الجوال اللوحتان جنب بعض
	local topLeft = make("Frame", {
		Name = "TopLeft",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(16, 64),
		Size = compact and UDim2.fromOffset(670, 150) or UDim2.fromOffset(330, 300),
		Parent = root,
	})
	Device.Attach(topLeft)

	-- سجل المناوبة
	local shift = Theme.panel({ Name = "ShiftLog", Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(330, 150), Parent = topLeft })
	Theme.padding(10, 14, 10, 14).Parent = shift
	label({ Text = "◉ سجل المناوبة — NS-117", Size = UDim2.new(1, 0, 0, 16), TextSize = 14, TextColor3 = C.PhosphorDim, Parent = shift })
	timerLabel = label({ Text = "--:--", Size = UDim2.new(1, 0, 0, 34), Position = UDim2.fromOffset(0, 18), TextSize = 32, Font = Theme.Fonts.Mono, Parent = shift })
	stateLabel = label({ Text = "", Size = UDim2.new(0.5, 0, 0, 34), Position = UDim2.fromOffset(0, 18), TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = C.Amber, Parent = shift })
	zoneLabel = label({ Text = "", Size = UDim2.new(1, 0, 0, 16), Position = UDim2.fromOffset(0, 56), TextSize = 14, TextColor3 = C.Phosphor, Font = Theme.Fonts.UI, Parent = shift })
	Theme.rule(shift, 78)
	objectiveLabel = label({
		Text = "",
		Size = UDim2.new(1, 0, 0, 46),
		Position = UDim2.fromOffset(0, 84),
		TextSize = 14,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = C.Amber,
		Font = Theme.Fonts.UI,
		Parent = shift,
	})

	-- المؤشرات الحيوية
	local vitals = Theme.panel({
		Name = "Vitals",
		Position = compact and UDim2.fromOffset(340, 0) or UDim2.fromOffset(0, 160),
		Size = UDim2.fromOffset(330, 140),
		Parent = topLeft,
	})
	Theme.padding(10, 14, 10, 14).Parent = vitals
	setHallu, halluTitle = segMeter(vitals, 0, "مؤشر الهلوسة", 20, C.Phosphor)
	setOxy = segMeter(vitals, 38, "الأكسجين", 20, C.Phosphor)
	setFilter = segMeter(vitals, 76, "فلتر القناع", 20, C.Amber)
	maskLabel = label({ Text = "", Size = UDim2.new(1, 0, 0, 14), Position = UDim2.fromOffset(0, 108), TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right, Parent = vitals })

	-- قائمة الفريق (أعلى اليمين)
	local rosterPanel = Theme.panel({ Name = "Roster", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 64), Size = UDim2.fromOffset(280, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = root })
	Device.Attach(rosterPanel)
	Theme.padding(10, 14, 10, 14).Parent = rosterPanel
	label({ Text = "فريق المناوبة (" .. Config.MaxPlayers .. " كحد أقصى)", Size = UDim2.new(1, 0, 0, 16), TextSize = 13, TextColor3 = C.PhosphorDim, LayoutOrder = 0, Parent = rosterPanel })
	Theme.list(Enum.FillDirection.Vertical, 4, Enum.HorizontalAlignment.Right).Parent = rosterPanel
	rosterFrame = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, Parent = rosterPanel })
	Theme.list(Enum.FillDirection.Vertical, 6, Enum.HorizontalAlignment.Right).Parent = rosterFrame

	-- الإشعارات (يمين الوسط)
	-- على الجوال: الإشعارات في منتصف الشاشة حتى لا تغطي أزرار اللمس يميناً
	toastHolder = make("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = compact and Vector2.new(0.5, 0.5) or Vector2.new(1, 0.5),
		Position = compact and UDim2.fromScale(0.5, 0.42) or UDim2.new(1, -22, 0.52, 0),
		Size = UDim2.fromOffset(380, compact and 220 or 360),
		Parent = root,
	})
	Device.Attach(toastHolder)
	make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Bottom, Parent = toastHolder })

	-- تأثير الاختناق (حواف حمراء نابضة)
	chokeFrames = {}
	local function chokeEdge(rot, size, pos)
		local f = make("Frame", { BackgroundColor3 = Color3.fromRGB(120, 0, 0), BorderSizePixel = 0, Size = size, Position = pos, BackgroundTransparency = 1, Parent = gui })
		make("UIGradient", { Rotation = rot, Transparency = Theme.ns({ 0, 0 }, { 1, 1 }), Parent = f })
		table.insert(chokeFrames, f)
	end
	chokeEdge(90, UDim2.new(1, 0, 0.3, 0), UDim2.new(0, 0, 0, 0))
	chokeEdge(270, UDim2.new(1, 0, 0.3, 0), UDim2.new(0, 0, 0.7, 0))
	chokeEdge(0, UDim2.new(0.25, 0, 1, 0), UDim2.new(0, 0, 0, 0))
	chokeEdge(180, UDim2.new(0.25, 0, 1, 0), UDim2.new(0.75, 0, 0, 0))

	Players.PlayerAdded:Connect(rebuildRoster)
	Players.PlayerRemoving:Connect(function()
		task.defer(rebuildRoster)
	end)
	rebuildRoster()

	Remotes.Event("Notify").OnClientEvent:Connect(HUD.Notify)

	local acc, beatAcc = 0, 0
	RunService.RenderStepped:Connect(function(dt)
		local oxy = player:GetAttribute("Oxygen") or 100
		-- نبض الاختناق
		local pulse = (math.sin(os.clock() * 6) + 1) / 2
		local chokeLevel = math.clamp((45 - oxy) / 45, 0, 1)
		for _, f in ipairs(chokeFrames) do
			f.BackgroundTransparency = 1 - chokeLevel * (0.45 + pulse * 0.35)
		end
		if chokeLevel > 0 then
			beatAcc += dt
			if beatAcc >= 0.95 - chokeLevel * 0.4 then
				beatAcc = 0
				SoundLib.play("Ping", { Volume = 0.25 + chokeLevel * 0.3, PlaybackSpeed = 0.25, Effects = { Equalizer = { Low = 8, Mid = -6, High = -30 } } })
			end
		end

		acc += dt
		if acc < 0.2 then
			return
		end
		acc = 0

		local state = ReplicatedStorage:GetAttribute("GameState")
		if state == "Shift" then
			local remaining = (ReplicatedStorage:GetAttribute("ShiftEndTime") or 0) - workspace:GetServerTimeNow()
			timerLabel.Text = formatTime(remaining)
			timerLabel.TextColor3 = remaining < 600 and C.Danger or C.Phosphor
			stateLabel.Text = "-350 م"
		elseif state == "Descent" then
			timerLabel.Text = "▼▼▼"
			stateLabel.Text = "نزول"
		elseif state == "ShiftOver" then
			timerLabel.Text = "00:00"
			stateLabel.Text = "انتهت"
		else
			timerLabel.Text = formatTime(Config.ShiftDuration)
			stateLabel.Text = "السطح"
		end

		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp then
			zoneLabel.Text = "المنطقة: " .. currentZone(hrp.Position)
		end
		objectiveLabel.Text = "◆ " .. (ReplicatedStorage:GetAttribute("Objective") or "")

		local h = player:GetAttribute("Hallucination") or 0
		local hColor = h >= 80 and C.Danger or (h >= 50 and C.Amber or C.Phosphor)
		setHallu(h / 100, hColor)
		halluTitle.Text = (h >= 60) and scramble("مؤشر الهلوسة  " .. math.floor(h) .. "%", (h - 50) / 150) or ("مؤشر الهلوسة  " .. math.floor(h) .. "%")
		setOxy(oxy / 100, oxy < 40 and C.Danger or C.Phosphor)
		local filter = player:GetAttribute("MaskFilter") or 0
		setFilter(filter / 100, filter < 25 and C.Danger or C.Amber)
		local maskOn = player:GetAttribute("MaskOn")
		maskLabel.Text = Device.StripKeys(maskOn and "◉ القناع مُركّب  [G]" or "○ القناع غير مُركّب  [G]")
		maskLabel.TextColor3 = maskOn and C.Phosphor or C.Amber

		updateRoster()
	end)
end

function HUD.SetVisible(v)
	if gui then
		gui.Enabled = v
	end
end

return HUD
