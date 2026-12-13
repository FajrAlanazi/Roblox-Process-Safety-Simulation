--[[
	المكان: StarterPlayer > StarterPlayerScripts > ClientModules > Device   (ModuleScript)
	اكتشاف الجهاز (جوال / كمبيوتر / تابلت) + تكبير وتصغير الواجهات تلقائياً حسب حجم الشاشة.
	كل لوحة تستدعي Device.Attach(frame) فتتعدّل تلقائياً عند تدوير الجوال أو تغيير حجم النافذة.
]]

local UserInputService = game:GetService("UserInputService")

local Device = {}
local attached = {}

-- جوال أو آيباد بدون كيبورد
function Device.IsMobile()
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

-- أي شاشة لمس (جوال، آيباد، حتى لو الآيباد موصول بكيبورد) → تظهر أزرار اللمس
function Device.IsTouch()
	return UserInputService.TouchEnabled
end

-- آيباد / تابلت: لمس + شاشة كبيرة
function Device.IsTablet()
	return Device.IsTouch() and not Device.IsCompact()
end

function Device.Viewport()
	local cam = workspace.CurrentCamera
	return cam and cam.ViewportSize or Vector2.new(1920, 1080)
end

-- شاشة صغيرة (جوال أفقي غالباً)
function Device.IsCompact()
	return Device.Viewport().Y < 600
end

function Device.GetScale()
	local v = Device.Viewport()
	local s = math.min(v.Y / 760, v.X / 1400)
	return math.clamp(s, 0.6, 1.1)
end

-- يضيف UIScale للعنصر ويحدّثه تلقائياً. mul = مضاعف إضافي (مثلاً 1.2 للأزرار على الجوال)
function Device.Attach(guiObject, mul)
	local ui = guiObject:FindFirstChildOfClass("UIScale")
	if not ui then
		ui = Instance.new("UIScale")
		ui.Parent = guiObject
	end
	mul = mul or 1
	ui.Scale = Device.GetScale() * mul
	table.insert(attached, { UI = ui, Mul = mul })
	return ui
end

local function refreshAll()
	local s = Device.GetScale()
	for i = #attached, 1, -1 do
		local a = attached[i]
		if a.UI.Parent then
			a.UI.Scale = s * a.Mul
		else
			table.remove(attached, i)
		end
	end
end

local function hookCamera()
	local cam = workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(refreshAll)
	end
end
hookCamera()
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	hookCamera()
	refreshAll()
end)

-- يحذف تلميحات الكيبورد مثل [F] من النص على الجوال
function Device.StripKeys(text)
	if not Device.IsMobile() or not text then
		return text
	end
	local out = string.gsub(text, "%s*%[[^%]]*%]%s*", " ")
	return out
end

return Device
