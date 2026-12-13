--[[
	المكان: ReplicatedStorage > Shared > Silhouette   (ModuleScript)
	يبني "ظل بشري" طويل ونحيل من قطع بسيطة (بدون Meshes).
	يستخدمه السيرفر (شذوذ الكاميرات) والكلاينت (هلوسات محلية).
	baseCF = نقطة على الأرض، والوجه باتجاه LookVector.
]]

local Silhouette = {}

local DARK = Color3.fromRGB(4, 4, 5)
local EYE = Color3.fromRGB(200, 255, 210)

local function piece(model, shape, size, cf, transparency, color, material)
	local p = Instance.new("Part")
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Color = color or DARK
	p.Material = material or Enum.Material.SmoothPlastic
	p.Transparency = transparency
	p.Parent = model
	return p
end

function Silhouette.build(baseCF, opts)
	opts = opts or {}
	local s = opts.Scale or 1
	local tr = opts.Transparency or 0.12
	local m = Instance.new("Model")
	m.Name = opts.Name or "Silhouette"

	-- الأرجل
	piece(m, nil, Vector3.new(0.6, 3.8, 0.6) * s, baseCF * CFrame.new(-0.45 * s, 1.9 * s, 0), tr)
	piece(m, nil, Vector3.new(0.6, 3.8, 0.6) * s, baseCF * CFrame.new(0.45 * s, 1.9 * s, 0), tr)
	-- الجذع
	piece(m, nil, Vector3.new(1.9, 3.1, 0.8) * s, baseCF * CFrame.new(0, 5.35 * s, 0), tr)
	-- أذرع طويلة بشكل غير طبيعي
	piece(m, nil, Vector3.new(0.5, 4.6, 0.5) * s, baseCF * CFrame.new(-1.3 * s, 4.7 * s, 0) * CFrame.Angles(0, 0, 0.07), tr)
	piece(m, nil, Vector3.new(0.5, 4.6, 0.5) * s, baseCF * CFrame.new(1.3 * s, 4.7 * s, 0) * CFrame.Angles(0, 0, -0.07), tr)
	-- الرقبة والرأس المائل
	piece(m, nil, Vector3.new(0.45, 0.7, 0.45) * s, baseCF * CFrame.new(0, 7.2 * s, 0), tr)
	local head = piece(m, Enum.PartType.Ball, Vector3.new(1.5, 1.5, 1.5) * s, baseCF * CFrame.new(0.15 * s, 8.1 * s, 0) * CFrame.Angles(0, 0, 0.28), tr)
	head.Name = "Head"

	if opts.Eyes then
		piece(m, Enum.PartType.Ball, Vector3.new(0.16, 0.16, 0.16) * s, head.CFrame * CFrame.new(-0.28 * s, 0.05 * s, -0.66 * s), 0, EYE, Enum.Material.Neon)
		piece(m, Enum.PartType.Ball, Vector3.new(0.16, 0.16, 0.16) * s, head.CFrame * CFrame.new(0.28 * s, 0.05 * s, -0.66 * s), 0, EYE, Enum.Material.Neon)
	end

	if opts.Helmet then
		-- خوذة عامل (للأشباح)
		piece(m, Enum.PartType.Ball, Vector3.new(1.75, 1.75, 1.75) * s, head.CFrame * CFrame.new(0, 0.3 * s, 0), math.min(tr + 0.1, 0.9), Color3.fromRGB(120, 110, 40))
	end

	m.Parent = opts.Parent
	return m
end

-- تغيير شفافية الظل بالكامل (للظهور والاختفاء التدريجي)
function Silhouette.setTransparency(model, t)
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.Material ~= Enum.Material.Neon then
			d.Transparency = t
		end
	end
end

return Silhouette
