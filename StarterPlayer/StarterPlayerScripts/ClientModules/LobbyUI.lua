--[[
	المكان: StarterPlayer > StarterPlayerScripts > ClientModules > LobbyUI   (ModuleScript)
	شاشة الإيجاز في السطح (قائمة الفريق + زر جاهز + زر القائد) ومشهد نزول المصعد
	350 متر (عداد عمق + قضبان قفص المصعد + اهتزاز + نصوص).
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

local Lobby = {}
local player = Players.LocalPlayer
local gui, panel, rosterList, readyBtn, startBtn, toggleHint
local cutsceneGui
local hiddenByUser = false

local function refreshRoster()
	for _, ch in ipairs(rosterList:GetChildren()) do
		if ch:IsA("Frame") then
			ch:Destroy()
		end
	end
	local host = ReplicatedStorage:GetAttribute("HostUserId")
	for i, p in ipairs(Players:GetPlayers()) do
		local row = make("Frame", { Size = UDim2.new(1, 0, 0, 30), BackgroundColor3 = C.PanelLight, BackgroundTransparency = 0.3, BorderSizePixel = 0, LayoutOrder = i, Parent = rosterList }, { Theme.corner(3) })
		local ready = p:GetAttribute("Ready") == true
		label({ Text = (p.UserId == host and "♛ " or "") .. p.DisplayName, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0.65, -10, 1, 0), TextSize = 16, Font = Theme.Fonts.UIBold, Parent = row })
		label({
			Text = ready and "✔ جاهز" or "… في الانتظار",
			Position = UDim2.new(0.65, 0, 0, 0),
			Size = UDim2.new(0.35, -10, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextSize = 15,
			TextColor3 = ready and C.Phosphor or C.Amber,
			Parent = row,
		})
	end
	for i = #Players:GetPlayers() + 1, Config.MaxPlayers do
		local row = make("Frame", { Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, LayoutOrder = i, Parent = rosterList })
		label({ Text = "— خانة شاغرة —", Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 14, TextColor3 = C.PhosphorDark, Parent = row })
	end
	local me = player:GetAttribute("Ready") == true
	readyBtn.Text = me and "✔ جاهز (ضغطة للإلغاء)" or "جاهز للنزول"
	readyBtn.TextColor3 = me and C.Bg or C.Phosphor
	readyBtn.BackgroundColor3 = me and C.Phosphor or C.Panel
	startBtn.Visible = host == player.UserId
end

local function updateVisibility()
	local state = ReplicatedStorage:GetAttribute("GameState")
	local inLobby = state == "Lobby" or state == "Boot"
	panel.Visible = inLobby and not hiddenByUser
	toggleHint.Visible = inLobby and hiddenByUser
	gui.Enabled = inLobby
end

function Lobby.TogglePanel()
	hiddenByUser = not hiddenByUser
	updateVisibility()
end

function Lobby.IsPanelOpen()
	return gui and gui.Enabled and panel.Visible
end

---------------------------------------------------------------------
-- مشهد النزول
---------------------------------------------------------------------
function Lobby.PlayDescent(duration)
	cutsceneGui.Enabled = true
	local root = cutsceneGui:FindFirstChild("Root")
	root:ClearAllChildren()
	local black = make("Frame", { BackgroundColor3 = C.Black, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = root })
	TweenService:Create(black, TweenInfo.new(0.8), { BackgroundTransparency = 0 }):Play()

	-- قضبان القفص (أفقية تتحرك للأعلى)
	local cage = make("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ClipsDescendants = true, Parent = black })
	local bars = {}
	for i = 1, 14 do
		bars[i] = make("Frame", { BackgroundColor3 = Color3.fromRGB(40, 44, 40), BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 10), Position = UDim2.fromScale(0, i / 14), Parent = cage }, {
			make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(80, 86, 80), Color3.fromRGB(15, 16, 15)) }),
		})
	end
	for x = 0.1, 0.9, 0.2 do
		make("Frame", { BackgroundColor3 = Color3.fromRGB(28, 30, 28), BorderSizePixel = 0, Size = UDim2.new(0, 14, 1, 0), Position = UDim2.fromScale(x, 0), Parent = cage })
	end
	-- ضوء القفص المتأرجح
	local lamp = make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(0.6, 0.7), BackgroundColor3 = Color3.fromRGB(180, 255, 200), BorderSizePixel = 0, Parent = black }, {
		make("UIGradient", { Rotation = 90, Transparency = Theme.ns({ 0, 0.75 }, { 1, 1 }) }),
	})

	local depth = label({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(600, 90), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 84, Font = Theme.Fonts.Mono, Text = "0 m", Parent = black })
	local line = label({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.56), Size = UDim2.fromOffset(900, 30), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 22, Font = Theme.Fonts.UI, TextColor3 = C.PhosphorDim, Text = "", Parent = black })
	local lines = {
		"مصعد المنجم الرئيسي — الكابينة 2",
		"آخر صيانة مسجّلة: 2011/03/14",
		"تحقّقوا من الأقنعة وكاشفات الغاز",
		"الإشارة على السطح... تضعف",
		Config.GameNameAr,
	}

	local rumble = SoundLib.new("Rumble", { Looped = true, Volume = 0.7, PlaybackSpeed = 0.25, Effects = { Distortion = 0.4, Reverb = 6 } })
	rumble:Play()

	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		local k = math.clamp(t / (duration - 1.5), 0, 1)
		local eased = k * k * (3 - 2 * k)
		depth.Text = string.format("-%d m", math.floor(eased * Config.FacilityDepthMeters))
		for i, b in ipairs(bars) do
			local y = ((i / 14) - t * (0.25 + eased * 0.9)) % 1
			b.Position = UDim2.fromScale(0, y)
		end
		lamp.Rotation = math.sin(t * 2.2) * 6
		local shake = math.floor(3 + eased * 5)
		black.Position = UDim2.fromOffset(math.random(-shake, shake), math.random(-shake, shake))
		local idx = math.clamp(math.floor(t / (duration / #lines)) + 1, 1, #lines)
		line.Text = lines[idx]
	end)

	task.delay(duration * 0.55, function()
		SoundLib.play("Click", { Volume = 1, PlaybackSpeed = 0.3, Effects = { Reverb = 8 } })
	end)

	task.delay(duration - 0.6, function()
		conn:Disconnect()
		rumble:Stop()
		rumble:Destroy()
		SoundLib.play("Splash", { Volume = 0.6, PlaybackSpeed = 0.4, Effects = { Reverb = 10 } })
		depth.Text = "-" .. Config.FacilityDepthMeters .. " m"
		line.Text = "القطاع الشمالي"
		TweenService:Create(black, TweenInfo.new(1.6), { BackgroundTransparency = 1 }):Play()
		for _, d in ipairs(black:GetDescendants()) do
			if d:IsA("TextLabel") then
				TweenService:Create(d, TweenInfo.new(1.6), { TextTransparency = 1 }):Play()
			elseif d:IsA("Frame") then
				TweenService:Create(d, TweenInfo.new(1.6), { BackgroundTransparency = 1 }):Play()
			end
		end
		task.wait(1.7)
		cutsceneGui.Enabled = false
	end)
end

---------------------------------------------------------------------
-- Init
---------------------------------------------------------------------
function Lobby.Init(playerGui)
	gui = Theme.screenGui("Lobby", 40, playerGui)
	panel = Theme.panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(600, 600), Parent = gui })
	Device.Attach(panel, Device.IsCompact() and 0.85 or 1)
	Theme.padding(20, 26, 20, 26).Parent = panel

	label({ Text = "THE LAST SHIFT", Size = UDim2.new(1, 0, 0, 44), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 44, Font = Theme.Fonts.Mono, Parent = panel })
	label({ Text = "NORTHERN SECTOR", Position = UDim2.fromOffset(0, 44), Size = UDim2.new(1, 0, 0, 22), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 20, Font = Theme.Fonts.Mono, TextColor3 = C.PhosphorDim, Parent = panel })
	label({ Text = Config.GameNameAr, Position = UDim2.fromOffset(0, 70), Size = UDim2.new(1, 0, 0, 24), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 20, Font = Theme.Fonts.UIBold, TextColor3 = C.Amber, Parent = panel })
	Theme.rule(panel, 104)
	label({
		Text = "منشأة معالجة وتعدين فوسفات على عمق 350 متر، أُغلقت قبل 15 سنة بعد كارثة صناعية. مهمّة الفريق: مناوبة واحدة مدتها 90 دقيقة. العمل الجماعي والالتزام بإجراءات السلامة هما طريق الخروج الوحيد.",
		Position = UDim2.fromOffset(0, 114),
		Size = UDim2.new(1, 0, 0, 76),
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextSize = 16,
		Font = Theme.Fonts.UI,
		TextColor3 = C.Phosphor,
		Parent = panel,
	})

	label({ Text = "فريق المناوبة (1 – " .. Config.MaxPlayers .. ")", Position = UDim2.fromOffset(0, 198), Size = UDim2.new(1, 0, 0, 20), TextSize = 15, TextColor3 = C.PhosphorDim, Parent = panel })
	rosterList = make("Frame", { Position = UDim2.fromOffset(0, 222), Size = UDim2.new(1, 0, 0, 4 * 34), BackgroundTransparency = 1, Parent = panel })
	Theme.list(Enum.FillDirection.Vertical, 4).Parent = rosterList

	label({
		Text = Device.IsMobile()
			and "الأدوات من الشريط السفلي — الكشاف والقناع من أزرار اليمين — زر (اللوحة) أعلى الشاشة لإخفاء هذه اللوحة"
			or "[1-5] الأدوات   [F] الكشاف   [G] القناع   [E] تفاعل   [Q] إغلاق النوافذ   [Tab] إخفاء هذه اللوحة",
		Position = UDim2.fromOffset(0, 372),
		Size = UDim2.new(1, 0, 0, 40),
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 14,
		TextColor3 = C.PhosphorDim,
		Font = Theme.Fonts.UI,
		Parent = panel,
	})

	readyBtn = Theme.button({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 424), Size = UDim2.fromOffset(320, 52), TextSize = 22, Font = Theme.Fonts.UIBold, Modal = true, Parent = panel }, {
		Theme.corner(4),
		Theme.stroke(C.Phosphor, 2, 0),
	})
	startBtn = Theme.button({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 486), Size = UDim2.fromOffset(320, 40), Text = "♛ بدء النزول الآن (القائد)", TextSize = 16, Font = Theme.Fonts.UI, TextColor3 = C.Amber, Parent = panel }, {
		Theme.corner(4),
		Theme.stroke(C.Amber, 1.5, 0.2),
	})
	label({ Text = "النزول يبدأ تلقائياً عندما يكون الجميع جاهزين.", Position = UDim2.fromOffset(0, 536), Size = UDim2.new(1, 0, 0, 18), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 13, TextColor3 = C.PhosphorDark, Font = Theme.Fonts.UI, Parent = panel })

	toggleHint = label({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 20), Size = UDim2.fromOffset(500, 24), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 16, Text = Device.IsMobile() and "زر (اللوحة) لإظهار الفريق والجاهزية" or "[Tab] إظهار لوحة الفريق والجاهزية", Visible = false, Parent = gui })

	readyBtn.MouseButton1Click:Connect(function()
		SoundLib.play("Click", { Volume = 0.5 })
		Remotes.Event("ReadyUp"):FireServer()
	end)
	startBtn.MouseButton1Click:Connect(function()
		SoundLib.play("Click", { Volume = 0.5, PlaybackSpeed = 0.7 })
		Remotes.Event("ForceStart"):FireServer()
	end)

	-- مشهد النزول
	cutsceneGui = Theme.screenGui("DescentCutscene", 90, playerGui)
	cutsceneGui.Enabled = false
	make("Frame", { Name = "Root", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = cutsceneGui })
	Remotes.Event("DescentCutscene").OnClientEvent:Connect(Lobby.PlayDescent)

	-- تحديثات
	local function hookPlayer(p)
		p:GetAttributeChangedSignal("Ready"):Connect(refreshRoster)
	end
	for _, p in ipairs(Players:GetPlayers()) do
		hookPlayer(p)
	end
	Players.PlayerAdded:Connect(function(p)
		hookPlayer(p)
		refreshRoster()
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(refreshRoster)
	end)
	ReplicatedStorage:GetAttributeChangedSignal("HostUserId"):Connect(refreshRoster)
	ReplicatedStorage:GetAttributeChangedSignal("GameState"):Connect(updateVisibility)
	refreshRoster()
	updateVisibility()
end

return Lobby
