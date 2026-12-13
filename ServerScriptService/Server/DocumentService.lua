--[[
	المكان: ServerScriptService > Server > DocumentService   (ModuleScript)
	أي Part عليه Tag اسمه "DocumentPickup" و Attribute اسمه DocId يصير ملف قابل للفحص.
	الملفات تُحفظ في أرشيف مشترك للفريق (ReplicatedStorage > TeamFiles).
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared:WaitForChild("Remotes"))
local Documents = require(Shared:WaitForChild("Documents"))

local DocumentService = {}
local PlayerState
local teamFiles

function DocumentService.HasDocument(docId)
	return teamFiles:GetAttribute(docId) == true
end

function DocumentService.GetEvidenceCount()
	return teamFiles:GetAttribute("EvidenceCount") or 0
end

function DocumentService.Grant(player, docId, silent)
	local doc = Documents.Get(docId)
	if not doc then
		warn("[DocumentService] ملف غير معروف: " .. tostring(docId))
		return
	end
	if not teamFiles:GetAttribute(docId) then
		teamFiles:SetAttribute(docId, true)
		if doc.IsEvidence then
			teamFiles:SetAttribute("EvidenceCount", DocumentService.GetEvidenceCount() + 1)
			local bindables = ServerStorage:FindFirstChild("GameBindables")
			if bindables then
				bindables.EvidenceCollected:Fire(docId, player)
			end
			PlayerState.Notify(nil, "★ دليل جديد في الأرشيف: " .. doc.Title, "ok")
		elseif not silent then
			PlayerState.Notify(nil, "تمت إضافة ملف للأرشيف: " .. doc.Title, "info")
		end
	end
	if player then
		Remotes.Event("OpenDocument"):FireClient(player, docId)
	end
end

function DocumentService.Reset()
	for name in pairs(teamFiles:GetAttributes()) do
		teamFiles:SetAttribute(name, nil)
	end
	teamFiles:SetAttribute("EvidenceCount", 0)
end

local function setupPickup(part)
	if not part:IsA("BasePart") or part:FindFirstChild("DocPrompt") then
		return
	end
	local docId = part:GetAttribute("DocId")
	local doc = docId and Documents.Get(docId)
	if not doc then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "DocPrompt"
	prompt.ActionText = "فحص الملف"
	prompt.ObjectText = doc.Title
	prompt.HoldDuration = 0.35
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Style = Enum.ProximityPromptStyle.Default
	prompt.Parent = part
	prompt.Triggered:Connect(function(player)
		DocumentService.Grant(player, docId)
		prompt.ActionText = "إعادة القراءة"
	end)
end

function DocumentService.Init(playerState)
	PlayerState = playerState
	teamFiles = ReplicatedStorage:FindFirstChild("TeamFiles")
	if not teamFiles then
		teamFiles = Instance.new("Folder")
		teamFiles.Name = "TeamFiles"
		teamFiles.Parent = ReplicatedStorage
	end
	teamFiles:SetAttribute("EvidenceCount", 0)

	for _, part in ipairs(CollectionService:GetTagged("DocumentPickup")) do
		setupPickup(part)
	end
	CollectionService:GetInstanceAddedSignal("DocumentPickup"):Connect(setupPickup)
end

return DocumentService
