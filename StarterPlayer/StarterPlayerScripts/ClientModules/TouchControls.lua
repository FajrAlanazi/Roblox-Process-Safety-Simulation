--[[
	المكان: StarterPlayer > StarterPlayerScripts > ClientModules > TouchControls   (ModuleScript)
	أزرار لمس للجوال والآيباد (تظهر تلقائياً على أي شاشة لمس):
	- زر الكشاف وزر القناع: عمود على اليمين فوق زر القفز الخاص بـ Roblox
	- زر "اللوحة" أعلى الشاشة في السطح (بديل مفتاح Tab)
	أما الأدوات فتُختار بالضغط على خانات الشريط السفلي، والتفاعل [E]
	يظهر تلقائياً كزر لمس عبر ProximityPrompt، والملفات والكاميرات لها أزرار إغلاق.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("Theme"))
local SoundLib = require(Shared:WaitForChild("SoundLib"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Device = require(script.Parent:WaitForChild("Device"))

local make, label = Theme.make, Theme.label
local C = Theme.Colors

local Touch = {}
local player = Players.LocalPlayer
local gui, column, lobbyBtn
local buttons = {}
local hidden = false

local function roundButton(name, glyph, caption, order, onTap)
	local btn = Theme.button({
		Name = name,
		Size = UDim2.fromOffset(72, 72),
		BackgroundColor3 = C.Panel,
		BackgroundTransparency = 0.15,
		LayoutOrder = order,
		Parent = column,
	}, {
		Theme.corner(1, true),
		make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(140, 140, 140)) }),
	})
	local stroke = Theme.stroke(C.PhosphorDim, 2.5, 0)
	stroke.Parent = btn
	local g = label({ Text = glyph, Size = UDim2.new(1, 0, 0.62, 0), Position = UDim2.fromScale(0, 0.06), TextSize = 30, TextXAlignment = Enum.TextXAlignment.Center, Font = Theme.Fonts.UIBold, Parent = btn })
	local cap = label({ Text = caption, Size = UDim2.new(1, 0, 0.3, 0), Position = UDim2.fromScale(0, 0.62), TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center, Font = Theme.Fonts.UIBold, Parent = btn })
	btn.Activated:Connect(function()
		SoundLib.play("Click", { Volume = 0.35, PlaybackSpeed = 1.2 })
		onTap()
	end)
	buttons[name] = { Button = btn, Stroke = stroke, Glyph = g, Caption = cap }
	return btn
end

local function setState(name, on)
	local b = buttons[name]
	if not b then
		return
	end
	b.Stroke.Color = on and C.Phosphor or C.PhosphorDim
	b.Stroke.Thickness = on and 3.5 or 2.5
	b.Glyph.TextColor3 = on and C.Phosphor or C.Amber
	b.Caption.TextColor3 = on and C.Phosphor or C.Amber
	b.Button.BackgroundColor3 = on and C.PanelLight or C.Panel
end

function Touch.SetVisible(v)
	hidden = not v
	if gui then
		gui.Enabled = v and Device.IsTouch()
	end
end

function Touch.Init(playerGui, hooks)
	hooks = hooks or {}
	if not Device.IsTouch() then
		return
	end
	gui = Theme.screenGui("TouchControls", 45, playerGui)

	column = make("Frame", {
		Name = "ActionColumn",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -24, 1, -150), -- فوق زر القفز
		Size = UDim2.fromOffset(72, 160),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Vertical,
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		Padding = UDim.new(0, 14),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = column,
	})
	Device.Attach(column, Device.IsCompact() and 1.15 or 1)

	roundButton("Flashlight", "☼", "كشاف", 1, function()
		Remotes.Event("ToggleFlashlight"):FireServer()
	end)
	roundButton("Mask", "◉", "قناع", 2, function()
		Remotes.Event("ToggleMask"):FireServer()
	end)

	-- زر لوحة السطح (بديل Tab)
	lobbyBtn = Theme.button({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 12),
		Size = UDim2.fromOffset(130, 42),
		Text = "☰ اللوحة",
		TextSize = 18,
		Font = Theme.Fonts.UIBold,
		Visible = false,
		Parent = gui,
	}, { Theme.corner(4), Theme.stroke(C.Phosphor, 1.5, 0.1) })
	Device.Attach(lobbyBtn)
	lobbyBtn.Activated:Connect(function()
		SoundLib.play("Click", { Volume = 0.35 })
		if hooks.ToggleLobby then
			hooks.ToggleLobby()
		end
	end)

	local acc = 0
	RunService.RenderStepped:Connect(function(dt)
		acc += dt
		if acc < 0.15 then
			return
		end
		acc = 0
		setState("Flashlight", player:GetAttribute("Flashlight") == true)
		setState("Mask", player:GetAttribute("MaskOn") == true)
		local state = ReplicatedStorage:GetAttribute("GameState")
		lobbyBtn.Visible = state == "Lobby" or state == "Boot"
		if not hidden then
			gui.Enabled = true
		end
	end)
end

return Touch
