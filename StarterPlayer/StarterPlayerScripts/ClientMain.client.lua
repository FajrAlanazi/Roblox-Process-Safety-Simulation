--[[
	المكان: StarterPlayer > StarterPlayerScripts > ClientMain   (LocalScript)
	نقطة تشغيل الكلاينت: يحمّل كل الواجهات ويربط الأزرار.
	لازم يكون بجانبه مجلد اسمه ClientModules فيه كل الـ ModuleScripts.
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Spring = require(Shared:WaitForChild("Spring"))

local Modules = script.Parent:WaitForChild("ClientModules")
local CRT = require(Modules:WaitForChild("CRTOverlay"))
local Atmosphere = require(Modules:WaitForChild("Atmosphere"))
local HUD = require(Modules:WaitForChild("HUD"))
local Hotbar = require(Modules:WaitForChild("Hotbar"))
local ToolPanels = require(Modules:WaitForChild("ToolPanels"))
local DocumentViewer = require(Modules:WaitForChild("DocumentViewer"))
local CCTVSystem = require(Modules:WaitForChild("CCTVSystem"))
local RadioUI = require(Modules:WaitForChild("RadioUI"))
local LobbyUI = require(Modules:WaitForChild("LobbyUI"))
local HallucinationFX = require(Modules:WaitForChild("HallucinationFX"))
local TouchControls = require(Modules:WaitForChild("TouchControls"))
local QuestClient = require(Modules:WaitForChild("QuestClient"))
local QuestTracker = require(Modules:WaitForChild("QuestTracker"))
local MimicClient = require(Modules:WaitForChild("MimicHallucinationClient"))
local EndingClient = require(Modules:WaitForChild("EndingClient"))

---------------------------------------------------------------------
-- إخفاء واجهات Roblox الافتراضية غير المطلوبة
---------------------------------------------------------------------
task.spawn(function()
	for _ = 1, 30 do
		local ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
		end)
		if ok then
			break
		end
		task.wait(0.5)
	end
end)

if Config.FirstPerson then
	player.CameraMode = Enum.CameraMode.LockFirstPerson
end

---------------------------------------------------------------------
-- تجميد الحركة أثناء قراءة الملفات أو مشاهدة الكاميرات
---------------------------------------------------------------------
local freezeCount = 0
local savedSpeed, savedJump = 16, 7.2

local function setFrozen(on)
	freezeCount = math.max(0, freezeCount + (on and 1 or -1))
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	if freezeCount > 0 then
		if hum.WalkSpeed > 0 then
			savedSpeed = hum.WalkSpeed
		end
		if hum.JumpHeight > 0 then
			savedJump = hum.JumpHeight
		end
		hum.WalkSpeed = 0
		hum.JumpHeight = 0
	else
		hum.WalkSpeed = savedSpeed
		hum.JumpHeight = savedJump
	end
end

player.CharacterAdded:Connect(function(char)
	freezeCount = 0
	local hum = char:WaitForChild("Humanoid")
	hum.WalkSpeed = 12 -- مشي أبطأ يناسب أجواء الرعب
	savedSpeed = 12
end)

---------------------------------------------------------------------
-- تشغيل الأنظمة
---------------------------------------------------------------------
CRT.Init(playerGui)
Atmosphere.Init()
HUD.Init(playerGui)
RadioUI.Init(playerGui)
ToolPanels.Init(playerGui)

local function onSlotChanged(index, def)
	Remotes.Event("EquipSlot"):FireServer(index)
	ToolPanels.Show(def and def.Id or nil)
	if def and def.Id == "Files" then
		DocumentViewer.OpenBinder()
	end
end
Hotbar.Init(playerGui, onSlotChanged)

DocumentViewer.Init(playerGui, {
	OnOpen = function()
		setFrozen(true)
		TouchControls.SetVisible(false)
	end,
	OnClose = function()
		setFrozen(false)
		TouchControls.SetVisible(true)
		local _, def = Hotbar.GetSelected()
		if def and def.Id == "Files" then
			Hotbar.Deselect()
		end
	end,
})

CCTVSystem.Init(playerGui, {
	OnOpen = function()
		setFrozen(true)
		TouchControls.SetVisible(false)
		Hotbar.SetVisible(false)
		HUD.SetVisible(false)
		ToolPanels.Show(nil)
	end,
	OnClose = function()
		setFrozen(false)
		TouchControls.SetVisible(true)
		Hotbar.SetVisible(true)
		HUD.SetVisible(true)
		local _, def = Hotbar.GetSelected()
		ToolPanels.Show(def and def.Id or nil)
	end,
}, { CRT = CRT, HUD = HUD })

LobbyUI.Init(playerGui)

-- أزرار اللمس (جوال + آيباد) — لا تظهر على الكمبيوتر
TouchControls.Init(playerGui, {
	ToggleLobby = LobbyUI.TogglePanel,
})

-- المهام (الجزء الثاني)
QuestTracker.Init(playerGui)
QuestClient.Init(playerGui, {
	OnOpen = function()
		setFrozen(true)
		TouchControls.SetVisible(false)
	end,
	OnClose = function()
		setFrozen(false)
		TouchControls.SetVisible(true)
	end,
}, { CRT = CRT })

-- النهايات (الجزء الثالث)
EndingClient.Init(playerGui, {
	OnStart = function()
		if CCTVSystem.IsOpen() then
			CCTVSystem.Close()
		end
		if DocumentViewer.IsOpen() then
			DocumentViewer.Close()
		end
		QuestClient.CloseXRF()
		Hotbar.Deselect()
		HUD.SetVisible(false)
		Hotbar.SetVisible(false)
		QuestTracker.SetVisible(false)
		TouchControls.SetVisible(false)
	end,
	OnEnd = function()
		HUD.SetVisible(true)
		Hotbar.SetVisible(true)
		TouchControls.SetVisible(true)
	end,
}, { CRT = CRT, Doc = DocumentViewer })

HallucinationFX.Init({
	CRT = CRT,
	Atmosphere = Atmosphere,
	HUD = HUD,
	Radio = RadioUI,
}, playerGui)

-- القرين / المنتحل
MimicClient.Init({
	CRT = CRT,
})

---------------------------------------------------------------------
-- كشاف محلي يتبع الكاميرا (أدق من كشاف الرأس في منظور الشخص الأول)
-- كشاف الرأس على السيرفر يبقى ظاهراً للزملاء.
---------------------------------------------------------------------
local beamHolder = Instance.new("Part")
beamHolder.Name = "LocalFlashlight"
beamHolder.Anchored = true
beamHolder.CanCollide = false
beamHolder.CanQuery = false
beamHolder.CanTouch = false
beamHolder.Transparency = 1
beamHolder.Size = Vector3.new(0.2, 0.2, 0.2)
beamHolder.Parent = workspace
local localBeam = Instance.new("SpotLight")
localBeam.Face = Enum.NormalId.Front
localBeam.Angle = 46
localBeam.Range = 55
localBeam.Brightness = 2.6
localBeam.Color = Color3.fromRGB(255, 244, 214)
localBeam.Shadows = true
localBeam.Enabled = false
localBeam.Parent = beamHolder

local flashSpring = Spring.new(Vector3.new())
local lastLook = nil

RunService.RenderStepped:Connect(function(dt)
	local cam = workspace.CurrentCamera
	local on = player:GetAttribute("Flashlight") == true and not CCTVSystem.IsOpen()
	-- نابض فيزيائي: الكشاف يتأخر قليلاً عن دوران الرأس ثم يستقر (قبضة غير ثابتة تماماً)
	local look = cam.CFrame.LookVector
	if lastLook then
		local turn = look - lastLook
		flashSpring:Shove(Vector3.new(-turn.Y, turn.X, 0) * 6)
	end
	lastLook = look
	local sway = flashSpring:Update(dt, 10, 0.6)
	beamHolder.CFrame = cam.CFrame * CFrame.new(0.6, -0.6, 0) * CFrame.Angles(sway.X, sway.Y, 0)
	localBeam.Enabled = on
	if on then
		-- ارتعاش الكشاف مع الهلوسة
		local h = player:GetAttribute("Hallucination") or 0
		if h >= 50 and math.random() < (h - 50) / 2500 then
			localBeam.Brightness = 0.3
		else
			localBeam.Brightness = localBeam.Brightness + (2.6 - localBeam.Brightness) * 0.2
		end
	end
	-- إخفاء كشاف الرأس محلياً لتجنب ضوء مزدوج
	local head = player.Character and player.Character:FindFirstChild("Head")
	local headBeam = head and head:FindFirstChild("FlashlightBeam")
	if headBeam then
		headBeam.Enabled = false
	end
end)

---------------------------------------------------------------------
-- لوحة المفاتيح
---------------------------------------------------------------------
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if CCTVSystem.IsOpen() or EndingClient.IsPlaying() then
		return -- شاشة الكاميرات والنهايات لها أزرارها الخاصة
	end
	local kc = input.KeyCode
	if QuestClient.IsXRFOpen() then
		if kc == Config.Keys.CloseUI then
			QuestClient.CloseXRF()
		end
		return
	end

	if kc == Config.Keys.CloseUI then
		if DocumentViewer.IsOpen() then
			DocumentViewer.Close()
		end
		return
	end
	if kc == Config.Keys.ToggleLobbyPanel then
		LobbyUI.TogglePanel()
		return
	end
	if DocumentViewer.IsOpen() then
		return
	end

	for i, slot in ipairs(Config.Slots) do
		if kc == slot.Key then
			Hotbar.Select(i)
			return
		end
	end
	if kc == Config.Keys.Flashlight then
		Remotes.Event("ToggleFlashlight"):FireServer()
	elseif kc == Config.Keys.Mask then
		Remotes.Event("ToggleMask"):FireServer()
	end
end)

print("[ClientMain] الواجهات جاهزة.")
