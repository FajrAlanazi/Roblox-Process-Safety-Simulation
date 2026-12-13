--[[
	المكان: ReplicatedStorage > Shared > Remotes   (ModuleScript)
	السيرفر ينشئ كل RemoteEvents/RemoteFunctions تلقائياً، والكلاينت ينتظرها.
	ما تحتاج تنشئ أي Remote يدوياً.
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = {}

local EVENTS = {
	"ToggleFlashlight", -- C→S
	"ToggleMask", -- C→S
	"EquipSlot", -- C→S
	"ReadyUp", -- C→S
	"ForceStart", -- C→S (قائد الفريق فقط)
	"CCTVState", -- C→S (هل اللاعب يشاهد الكاميرات)
	"OpenDocument", -- S→C
	"OpenCCTV", -- S→C
	"RadioMessage", -- S→C
	"HallucinationEvent", -- S→C
	"Notify", -- S→C
	"DescentCutscene", -- S→C
	"ScreenEffect", -- S→C
	-- الجزء الثاني والثالث
	"QuestEvent", -- S→C (مؤثرات المهام: اهتزاز، وميض، زحف...)
	"OpenXRF", -- S→C (فتح كونسول مختبر XRF)
	"MimicSpeak", -- S→C (كلام القرين)
	"MimicLit", -- C→S (الكشاف سُلّط على القرين)
	"MimicDissolve", -- C→S (اقترب اللاعب فتلاشى القرين)
	"MimicFakeChat", -- S→C (رسالة وهمية تظهر وكأنها من زميل)
	"EndingStart", -- S→C
	"RequestNewShift", -- C→S (القائد يبدأ مناوبة جديدة)
}

local FUNCTIONS = {
	"ReportAnomaly", -- C→S→C
	"XRFCommand", -- C→S→C
}

local folder

if RunService:IsServer() then
	folder = ReplicatedStorage:FindFirstChild("Remotes")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
	end
	for _, name in ipairs(EVENTS) do
		if not folder:FindFirstChild(name) then
			local r = Instance.new("RemoteEvent")
			r.Name = name
			r.Parent = folder
		end
	end
	for _, name in ipairs(FUNCTIONS) do
		if not folder:FindFirstChild(name) then
			local r = Instance.new("RemoteFunction")
			r.Name = name
			r.Parent = folder
		end
	end
else
	folder = ReplicatedStorage:WaitForChild("Remotes")
end

function Remotes.Event(name)
	return folder:WaitForChild(name, 15)
end

function Remotes.Func(name)
	return folder:WaitForChild(name, 15)
end

-- للأجزاء القادمة: تسجيل Remote جديد بدون تعديل هذا الملف
function Remotes.Register(name, className)
	if RunService:IsServer() then
		local existing = folder:FindFirstChild(name)
		if existing then
			return existing
		end
		local r = Instance.new(className or "RemoteEvent")
		r.Name = name
		r.Parent = folder
		return r
	end
	return folder:WaitForChild(name, 15)
end

return Remotes
