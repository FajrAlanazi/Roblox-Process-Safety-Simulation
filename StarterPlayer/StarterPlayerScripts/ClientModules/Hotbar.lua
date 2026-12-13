--[[
	المكان: StarterPlayer > StarterPlayerScripts > ClientModules > Hotbar   (ModuleScript)
	شريط أدوات سفلي كلاسيكي بخانات مربعة. كل أيقونة مرسومة بالـ Frames
	(كشاف، كاشف غاز، قفل LOTO، ملفات، جهاز TDR) بدون أي صورة.
]]

local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Theme = require(Shared:WaitForChild("Theme"))
local SoundLib = require(Shared:WaitForChild("SoundLib"))
local Device = require(script.Parent:WaitForChild("Device"))

local make, label = Theme.make, Theme.label
local C = Theme.Colors

local Hotbar = {}
local gui, bar, nameLabel, hintLabel
local slots = {}
local selected = 0
local onChanged

local SLOT = 74
local GAP = 8

---------------------------------------------------------------------
-- رسم الأيقونات (مساحة 44×44)
---------------------------------------------------------------------
local function box(parent, size, pos, color, z, children)
	local f = make("Frame", {
		Size = UDim2.fromOffset(size.X, size.Y),
		Position = UDim2.fromOffset(pos.X, pos.Y),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		ZIndex = z or 2,
		Parent = parent,
	}, children)
	return f
end

local ICONS = {}

ICONS.Flashlight = function(f)
	-- شعاع
	box(f, Vector2.new(12, 26), Vector2.new(32, 9), Color3.fromRGB(255, 240, 180), 2, {
		make("UIGradient", { Rotation = 0, Transparency = Theme.ns({ 0, 0.35 }, { 1, 1 }) }),
	})
	-- الجسم
	box(f, Vector2.new(22, 11), Vector2.new(4, 17), C.MetalDark, 3, {
		Theme.corner(3),
		make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(180, 185, 190), Color3.fromRGB(55, 58, 62)) }),
	})
	-- الرأس
	box(f, Vector2.new(8, 17), Vector2.new(25, 14), C.Metal, 3, {
		Theme.corner(2),
		make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(210, 215, 220), Color3.fromRGB(80, 84, 90)) }),
	})
	-- العدسة
	box(f, Vector2.new(3, 13), Vector2.new(32, 16), Color3.fromRGB(255, 246, 200), 4)
	-- زر
	box(f, Vector2.new(4, 4), Vector2.new(12, 14), C.Danger, 4, { Theme.corner(1, true) })
end

ICONS.GasDetector = function(f)
	box(f, Vector2.new(26, 38), Vector2.new(9, 3), C.Hazard, 2, {
		Theme.corner(5),
		Theme.stroke(Color3.fromRGB(60, 50, 10), 1.5, 0),
		make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 225, 60), Color3.fromRGB(170, 130, 10)) }),
	})
	local screen = box(f, Vector2.new(18, 12), Vector2.new(13, 8), C.LCD, 3, { Theme.corner(2) })
	label({ Text = "H₂S", Size = UDim2.fromScale(1, 1), TextSize = 9, TextColor3 = C.LCDInk, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4, Parent = screen })
	box(f, Vector2.new(5, 5), Vector2.new(25, 23), C.Danger, 3, { Theme.corner(1, true) })
	for i = 0, 2 do
		box(f, Vector2.new(10, 2), Vector2.new(13, 27 + i * 3), Color3.fromRGB(40, 35, 10), 3)
	end
end

ICONS.LOTO = function(f)
	-- القوس المعدني
	local shackle = box(f, Vector2.new(17, 20), Vector2.new(13.5, 2), C.Metal, 2, {
		Theme.corner(9),
	})
	shackle.BackgroundTransparency = 1
	Theme.stroke(C.Metal, 3.5, 0).Parent = shackle
	-- الجسم الأحمر
	box(f, Vector2.new(24, 21), Vector2.new(10, 18), C.LotoRed, 3, {
		Theme.corner(3),
		make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(240, 60, 50), Color3.fromRGB(130, 10, 10)) }),
	})
	-- فتحة المفتاح
	box(f, Vector2.new(5, 5), Vector2.new(19.5, 23), Color3.fromRGB(15, 10, 10), 4, { Theme.corner(1, true) })
	box(f, Vector2.new(2, 6), Vector2.new(21, 27), Color3.fromRGB(15, 10, 10), 4)
	-- شريط أبيض
	box(f, Vector2.new(24, 2), Vector2.new(10, 35), Color3.fromRGB(230, 230, 230), 4)
end

ICONS.Files = function(f)
	local back = box(f, Vector2.new(26, 32), Vector2.new(11, 7), C.PaperDark, 2)
	back.Rotation = 9
	local front = box(f, Vector2.new(26, 32), Vector2.new(8, 8), C.Paper, 3, { Theme.stroke(C.InkFaded, 1, 0.4) })
	front.Rotation = -5
	for i = 0, 4 do
		box(front, Vector2.new(i == 0 and 12 or 18, 1), Vector2.new(4, 8 + i * 4), C.InkFaded, 4)
	end
	box(f, Vector2.new(10, 6), Vector2.new(16, 4), C.Metal, 5, { Theme.corner(2) })
end

ICONS.TDR = function(f)
	local body = box(f, Vector2.new(38, 28), Vector2.new(3, 8), Color3.fromRGB(45, 48, 52), 2, {
		Theme.corner(4),
		Theme.stroke(Color3.fromRGB(20, 20, 20), 1.5, 0),
	})
	local screen = box(f, Vector2.new(26, 17), Vector2.new(6, 11), Color3.fromRGB(5, 20, 10), 3, { Theme.corner(2) })
	box(screen, Vector2.new(22, 1), Vector2.new(2, 12), C.Phosphor, 4)
	box(screen, Vector2.new(2, 9), Vector2.new(15, 4), C.Phosphor, 4)
	box(screen, Vector2.new(2, 4), Vector2.new(6, 9), C.Phosphor, 4)
	box(f, Vector2.new(5, 5), Vector2.new(34, 12), C.Metal, 3, { Theme.corner(1, true) })
	box(f, Vector2.new(5, 5), Vector2.new(34, 21), C.Metal, 3, { Theme.corner(1, true) })
	label({ Text = "TDR", Size = UDim2.fromOffset(26, 8), Position = UDim2.fromOffset(6, 29), TextSize = 8, TextColor3 = C.Metal, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3, Parent = f })
	return body
end

---------------------------------------------------------------------
-- منطق الشريط
---------------------------------------------------------------------
local function refresh()
	for i, s in ipairs(slots) do
		local active = i == selected
		TweenService:Create(s.Stroke, TweenInfo.new(0.12), {
			Color = active and C.Phosphor or C.PhosphorDim,
			Thickness = active and 3 or 1.5,
		}):Play()
		TweenService:Create(s.Button, TweenInfo.new(0.12), {
			BackgroundColor3 = active and C.PanelLight or C.Panel,
			Position = UDim2.fromOffset(s.BaseX, active and -8 or 0),
		}):Play()
		s.Key.TextColor3 = active and C.Phosphor or C.PhosphorDim
	end
	local def = Config.Slots[selected]
	nameLabel.Text = def and def.Name or ""
	if Device.IsMobile() then
		hintLabel.Text = def and Device.StripKeys(def.Hint) or "اضغط على أداة — أزرار الكشاف والقناع على يمين الشاشة"
	else
		hintLabel.Text = def and def.Hint or "[1-5] الأدوات   [F] الكشاف   [G] القناع   [E] تفاعل"
	end
end

function Hotbar.Select(i)
	if i == selected then
		i = 0
	end
	selected = i
	SoundLib.play("Click", { Volume = 0.3, PlaybackSpeed = 1.3 })
	refresh()
	if onChanged then
		onChanged(selected, Config.Slots[selected])
	end
end

function Hotbar.Deselect()
	if selected ~= 0 then
		selected = 0
		refresh()
		if onChanged then
			onChanged(0, nil)
		end
	end
end

function Hotbar.GetSelected()
	return selected, Config.Slots[selected]
end

function Hotbar.SetVisible(v)
	if gui then
		gui.Enabled = v
	end
end

function Hotbar.Init(playerGui, callback)
	onChanged = callback
	gui = Theme.screenGui("Hotbar", 6, playerGui)

	local count = #Config.Slots
	local width = count * SLOT + (count - 1) * GAP
	bar = make("Frame", {
		Name = "Bar",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -22),
		Size = UDim2.fromOffset(width, SLOT),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	-- على الجوال/الآيباد الخانات أكبر قليلاً لتناسب الأصابع
	Device.Attach(bar, Device.IsTouch() and 1.2 or 1)
	if Device.IsTouch() then
		bar.Position = UDim2.new(0.5, 0, 1, -14)
	end

	-- خلفية الشريط
	local back = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, 10),
		Size = UDim2.new(1, 28, 1, 20),
		BackgroundColor3 = C.Bg,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		ZIndex = 0,
		Parent = bar,
	}, { Theme.corner(4), Theme.stroke(C.PhosphorDark, 1, 0.2) })
	back.Name = "Backing"

	nameLabel = label({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, -30),
		Size = UDim2.fromOffset(width, 22),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 20,
		Font = Theme.Fonts.UIBold,
		Parent = bar,
	})
	hintLabel = label({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, -12),
		Size = UDim2.fromOffset(width + 200, 16),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextSize = 13,
		TextColor3 = C.PhosphorDim,
		Font = Theme.Fonts.UI,
		Parent = bar,
	})

	for i, def in ipairs(Config.Slots) do
		local x = (i - 1) * (SLOT + GAP)
		local btn = Theme.button({
			Name = "Slot" .. i,
			Size = UDim2.fromOffset(SLOT, SLOT),
			Position = UDim2.fromOffset(x, 0),
			BackgroundColor3 = C.Panel,
			Parent = bar,
		}, { Theme.corner(4) })
		local stroke = Theme.stroke(C.PhosphorDim, 1.5, 0)
		stroke.Parent = btn
		make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 150, 150)), Parent = btn })
		local key = label({
			Text = tostring(i),
			Size = UDim2.fromOffset(16, 16),
			Position = UDim2.fromOffset(5, 3),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextSize = 13,
			TextColor3 = C.PhosphorDim,
			ZIndex = 5,
			Parent = btn,
		})
		local icon = make("Frame", {
			Name = "Icon",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.52),
			Size = UDim2.fromOffset(44, 44),
			BackgroundTransparency = 1,
			Parent = btn,
		})
		if ICONS[def.Id] then
			ICONS[def.Id](icon)
		end
		btn.MouseButton1Click:Connect(function()
			Hotbar.Select(i)
		end)
		slots[i] = { Button = btn, Stroke = stroke, Key = key, BaseX = x }
	end
	refresh()
end

return Hotbar
