--[[
	المكان: StarterPlayer > StarterPlayerScripts > ClientModules > QuestTracker   (ModuleScript)
	قائمة المهام: الأساسية الثلاث (حالتها + الخطوة الحالية) والقصص الجانبية المكتشفة.
	على الكمبيوتر/الآيباد: لوحة ثابتة يسار الشاشة. على الجوال: زر "☰ المهام" ينزل القائمة.
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Theme = require(Shared:WaitForChild("Theme"))
local Device = require(script.Parent:WaitForChild("Device"))

local make, label = Theme.make, Theme.label
local C = Theme.Colors

local Tracker = {}
local gui, panel, toggleBtn, list
local rows = {}
local expanded = true

local MAIN = {
	{ Id = "Q1", Name = "1 · صمام التنفيس المعطل" },
	{ Id = "Q2", Name = "2 · تصريح العمل الضائع" },
	{ Id = "Q3", Name = "3 · عطل 54" },
}
local SIDE = {
	{ Id = "SQ1", Name = "البصمات الزرقاء" },
	{ Id = "SQ2", Name = "الخوذات السبع" },
	{ Id = "SQ3", Name = "مناوبات سالم" },
	{ Id = "SQ4", Name = "المسجل الأسود" },
	{ Id = "SQ5", Name = "تحت الطين" },
}

local function row(order, bold)
	local f = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order, Parent = list })
	local title = label({ Size = UDim2.new(1, 0, 0, 18), TextSize = 15, Font = bold and Theme.Fonts.UIBold or Theme.Fonts.UI, Parent = f })
	local step = label({ Position = UDim2.fromOffset(0, 18), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, TextSize = 13, TextColor3 = C.PhosphorDim, Font = Theme.Fonts.UI, Parent = f })
	return { Frame = f, Title = title, Step = step }
end

local function refresh()
	local qs = ReplicatedStorage:FindFirstChild("QuestState")
	local state = ReplicatedStorage:GetAttribute("GameState")
	gui.Enabled = (state == "Shift") and qs ~= nil
	if not qs then
		return
	end
	for _, m in ipairs(MAIN) do
		local r = rows[m.Id]
		local s = qs:GetAttribute(m.Id)
		if s == "Done" then
			r.Title.Text = "✔ " .. m.Name
			r.Title.TextColor3 = C.PhosphorDim
			r.Step.Text = ""
		elseif s == "Active" then
			r.Title.Text = "▶ " .. m.Name
			r.Title.TextColor3 = C.Amber
			r.Step.Text = qs:GetAttribute(m.Id .. "_Step") or ""
		else
			r.Title.Text = "▪ " .. m.Name
			r.Title.TextColor3 = C.PhosphorDark
			r.Step.Text = ""
		end
	end
	local doneSide, foundSide = 0, 0
	for _, sq in ipairs(SIDE) do
		local r = rows[sq.Id]
		local s = qs:GetAttribute(sq.Id)
		r.Frame.Visible = s ~= "Hidden"
		if s == "Done" then
			doneSide += 1
			r.Title.Text = "★ " .. sq.Name
			r.Title.TextColor3 = C.Hazard
			r.Step.Text = ""
		elseif s == "Found" then
			foundSide += 1
			r.Title.Text = "◇ " .. sq.Name
			r.Title.TextColor3 = C.Phosphor
			r.Step.Text = qs:GetAttribute(sq.Id .. "_Step") or ""
		end
	end
	rows.SideHeader.Title.Text = string.format("القصص الجانبية — أدلة %d/5", doneSide)
	rows.SideHeader.Step.Text = (doneSide + foundSide == 0) and "لم تُكتشف بعد... استكشفوا الغرف" or ""
	local final = rows.Final
	if qs:GetAttribute("ElevatorReady") then
		final.Frame.Visible = true
		final.Title.Text = "▲ المصعد جاهز"
		final.Title.TextColor3 = C.Phosphor
		final.Step.Text = "اجتمعوا كلكم عند المصعد"
	else
		final.Frame.Visible = false
	end
end

function Tracker.Init(playerGui)
	gui = Theme.screenGui("QuestTracker", 5, playerGui)
	local compact = Device.IsCompact()
	panel = Theme.panel({
		AnchorPoint = compact and Vector2.new(0.5, 0) or Vector2.new(0, 0),
		Position = compact and UDim2.new(0.5, 0, 0, 62) or UDim2.new(0, 16, 0.56, 0),
		Size = UDim2.fromOffset(330, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = not compact,
		Parent = gui,
	})
	Device.Attach(panel)
	Theme.padding(10, 14, 10, 14).Parent = panel
	label({ Text = "المهام", Size = UDim2.new(1, 0, 0, 20), TextSize = 16, TextColor3 = C.PhosphorDim, Font = Theme.Fonts.UIBold, Parent = panel })
	list = make("Frame", { Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = panel })
	make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4), Parent = list })
	for k, m in ipairs(MAIN) do
		rows[m.Id] = row(k, true)
	end
	rows.Final = row(4, true)
	rows.SideHeader = row(10, true)
	rows.SideHeader.Title.TextColor3 = C.PhosphorDim
	for k, sq in ipairs(SIDE) do
		rows[sq.Id] = row(10 + k, false)
	end

	if compact then
		expanded = false
		toggleBtn = Theme.button({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 12), Size = UDim2.fromOffset(140, 42), Text = "☰ المهام", TextSize = 18, Font = Theme.Fonts.UIBold, Parent = gui }, {
			Theme.corner(4),
			Theme.stroke(C.Phosphor, 1.5, 0.1),
		})
		Device.Attach(toggleBtn)
		toggleBtn.Activated:Connect(function()
			expanded = not expanded
			panel.Visible = expanded
		end)
	end

	local acc = 0
	RunService.RenderStepped:Connect(function(dt)
		acc += dt
		if acc >= 0.3 then
			acc = 0
			refresh()
		end
	end)
end

function Tracker.SetVisible(v)
	if gui then
		gui.Enabled = v
	end
end

return Tracker
