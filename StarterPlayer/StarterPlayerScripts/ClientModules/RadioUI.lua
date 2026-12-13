--[[
	المكان: StarterPlayer > StarterPlayerScripts > ClientModules > RadioUI   (ModuleScript)
	ترجمة رسائل اللاسلكي بأسلوب آلة كاتبة + جهاز لاسلكي مرسوم + تشويش.
	الرسائل الكاذبة (هلوسة) تبدو مطابقة تقريباً، مع ارتعاش خفيف في اسم المتحدث.
]]

local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("Theme"))
local SoundLib = require(Shared:WaitForChild("SoundLib"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Device = require(script.Parent:WaitForChild("Device"))

local make, label = Theme.make, Theme.label
local C = Theme.Colors

local Radio = {}
local gui, panel, speakerLabel, textLabel, led
local queue = {}
local running = false

local function buildRadioIcon(parent)
	local body = make("Frame", { Position = UDim2.fromOffset(14, 16), Size = UDim2.fromOffset(36, 56), BackgroundColor3 = Color3.fromRGB(30, 32, 30), BorderSizePixel = 0, Parent = parent }, {
		Theme.corner(5),
		Theme.stroke(C.PhosphorDark, 1.5, 0),
		make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(70, 74, 70), Color3.fromRGB(20, 22, 20)) }),
	})
	make("Frame", { Position = UDim2.fromOffset(24, -14), Size = UDim2.fromOffset(4, 16), BackgroundColor3 = Color3.fromRGB(40, 40, 40), BorderSizePixel = 0, Parent = body }, { Theme.corner(2) })
	for i = 0, 3 do
		make("Frame", { Position = UDim2.fromOffset(7, 8 + i * 5), Size = UDim2.fromOffset(22, 2), BackgroundColor3 = Color3.fromRGB(15, 15, 15), BorderSizePixel = 0, Parent = body })
	end
	led = make("Frame", { Position = UDim2.fromOffset(13, 36), Size = UDim2.fromOffset(10, 10), BackgroundColor3 = Color3.fromRGB(60, 20, 10), BorderSizePixel = 0, Parent = body }, { Theme.corner(1, true) })
end

local function showOne(msg)
	local text = msg.Text or ""
	local speaker = msg.Speaker or "؟؟؟"
	local channel = msg.Channel or "CH-4"
	speakerLabel.Text = "◈ " .. speaker .. " — " .. channel
	speakerLabel.TextColor3 = msg.Fake and Color3.fromRGB(255, 190, 90) or C.Amber
	textLabel.Text = text
	textLabel.MaxVisibleGraphemes = 0
	panel.Visible = true
	panel.Position = UDim2.new(0.5, 0, 1, -110)
	TweenService:Create(panel, TweenInfo.new(0.25), { Position = UDim2.new(0.5, 0, 1, -128) }):Play()

	SoundLib.play("Swoosh", { Volume = 0.45, PlaybackSpeed = 2.6, Effects = { Distortion = 0.85, Equalizer = { Low = -20, Mid = 4, High = 0 } } })

	local total = utf8.len(text) or #text
	local glitchy = msg.Style == "Glitch" or msg.Fake
	for i = 1, total do
		textLabel.MaxVisibleGraphemes = i
		led.BackgroundColor3 = (i % 4 < 2) and Color3.fromRGB(255, 120, 40) or Color3.fromRGB(60, 20, 10)
		if msg.Fake and math.random() < 0.05 then
			speakerLabel.Text = "◈ ؟؟؟ — " .. channel
			task.delay(0.08, function()
				speakerLabel.Text = "◈ " .. speaker .. " — " .. channel
			end)
		end
		if i % 6 == 0 then
			SoundLib.play("Click", { Volume = 0.06, PlaybackSpeed = 2 + math.random() * 0.6 })
		end
		task.wait(glitchy and (0.03 + math.random() * 0.05) or 0.035)
	end
	textLabel.MaxVisibleGraphemes = -1
	led.BackgroundColor3 = Color3.fromRGB(60, 20, 10)
	task.wait(2.2 + total * 0.035)
	TweenService:Create(panel, TweenInfo.new(0.3), { Position = UDim2.new(0.5, 0, 1, -100) }):Play()
	task.wait(0.3)
	panel.Visible = false
end

local function run()
	running = true
	while #queue > 0 do
		local msg = table.remove(queue, 1)
		showOne(msg)
		task.wait(0.2)
	end
	running = false
end

function Radio.Push(msg)
	table.insert(queue, msg)
	if not running then
		task.spawn(run)
	end
end

function Radio.Init(playerGui)
	gui = Theme.screenGui("Radio", 8, playerGui)
	panel = Theme.panel({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -128),
		Size = UDim2.fromOffset(680, 92),
		Visible = false,
		Parent = gui,
	})
	Device.Attach(panel)
	buildRadioIcon(panel)
	speakerLabel = label({ Position = UDim2.fromOffset(64, 8), Size = UDim2.new(1, -80, 0, 20), TextSize = 16, Font = Theme.Fonts.UIBold, TextColor3 = C.Amber, Parent = panel })
	textLabel = label({
		Position = UDim2.fromOffset(64, 30),
		Size = UDim2.new(1, -80, 0, 54),
		TextSize = 19,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Font = Theme.Fonts.UI,
		TextColor3 = C.Phosphor,
		Parent = panel,
	})
	Remotes.Event("RadioMessage").OnClientEvent:Connect(Radio.Push)
end

return Radio
