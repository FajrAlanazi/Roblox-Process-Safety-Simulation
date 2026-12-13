--[[
	المكان: ReplicatedStorage > Shared > Theme   (ModuleScript)
	ألوان وخطوط الواجهة + دوال مساعدة لبناء الواجهات برمجياً بدون أي صور.
]]

local Theme = {}

Theme.Colors = {
	Bg = Color3.fromRGB(6, 10, 7),
	Panel = Color3.fromRGB(12, 18, 13),
	PanelLight = Color3.fromRGB(24, 34, 26),
	Phosphor = Color3.fromRGB(120, 255, 150),
	PhosphorDim = Color3.fromRGB(55, 130, 75),
	PhosphorDark = Color3.fromRGB(20, 50, 28),
	Amber = Color3.fromRGB(255, 176, 60),
	Danger = Color3.fromRGB(230, 50, 40),
	Paper = Color3.fromRGB(228, 218, 190),
	PaperDark = Color3.fromRGB(186, 168, 126),
	Ink = Color3.fromRGB(36, 32, 28),
	InkFaded = Color3.fromRGB(80, 72, 62),
	Metal = Color3.fromRGB(160, 165, 170),
	MetalDark = Color3.fromRGB(70, 74, 80),
	Fluoro = Color3.fromRGB(176, 255, 196),
	LotoRed = Color3.fromRGB(200, 28, 28),
	Hazard = Color3.fromRGB(240, 200, 20),
	LCD = Color3.fromRGB(150, 175, 110),
	LCDInk = Color3.fromRGB(25, 35, 20),
	Black = Color3.new(0, 0, 0),
	White = Color3.new(1, 1, 1),
}

Theme.Fonts = {
	Mono = Enum.Font.Code,
	Typewriter = Enum.Font.SpecialElite,
	UI = Enum.Font.GothamMedium,
	UIBold = Enum.Font.GothamBold,
	Hand = Enum.Font.Garamond,
	Arcade = Enum.Font.Arcade,
}

-- إنشاء أي Instance مع خصائصه وأبنائه
function Theme.make(className, props, children)
	local inst = Instance.new(className)
	local parent = nil
	if props then
		for k, v in pairs(props) do
			if k == "Parent" then
				parent = v
			else
				inst[k] = v
			end
		end
	end
	if children then
		for _, child in ipairs(children) do
			child.Parent = inst
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local make = Theme.make

function Theme.corner(radius, isScale)
	if isScale then
		return make("UICorner", { CornerRadius = UDim.new(radius, 0) })
	end
	return make("UICorner", { CornerRadius = UDim.new(0, radius or 4) })
end

function Theme.stroke(color, thickness, transparency, mode)
	return make("UIStroke", {
		Color = color or Theme.Colors.PhosphorDim,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
		ApplyStrokeMode = mode or Enum.ApplyStrokeMode.Border,
	})
end

-- NumberSequence من أزواج {الموضع، القيمة}
function Theme.ns(...)
	local kps = {}
	for _, pair in ipairs({ ... }) do
		table.insert(kps, NumberSequenceKeypoint.new(pair[1], pair[2]))
	end
	return NumberSequence.new(kps)
end

-- ColorSequence من أزواج {الموضع، اللون}
function Theme.cs(...)
	local kps = {}
	for _, pair in ipairs({ ... }) do
		table.insert(kps, ColorSequenceKeypoint.new(pair[1], pair[2]))
	end
	return ColorSequence.new(kps)
end

function Theme.gradient(c0, c1, rotation, transparency)
	local g = make("UIGradient", { Rotation = rotation or 90 })
	if typeof(c0) == "ColorSequence" then
		g.Color = c0
	elseif c0 then
		g.Color = ColorSequence.new(c0, c1 or c0)
	end
	if transparency then
		g.Transparency = transparency
	end
	return g
end

function Theme.padding(top, right, bottom, left)
	right = right or top
	bottom = bottom or top
	left = left or right
	return make("UIPadding", {
		PaddingTop = UDim.new(0, top),
		PaddingRight = UDim.new(0, right),
		PaddingBottom = UDim.new(0, bottom),
		PaddingLeft = UDim.new(0, left),
	})
end

function Theme.list(direction, padding, hAlign, vAlign)
	return make("UIListLayout", {
		FillDirection = direction or Enum.FillDirection.Vertical,
		Padding = UDim.new(0, padding or 4),
		HorizontalAlignment = hAlign or Enum.HorizontalAlignment.Center,
		VerticalAlignment = vAlign or Enum.VerticalAlignment.Top,
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
end

local function merge(base, props)
	for k, v in pairs(props or {}) do
		base[k] = v
	end
	return base
end

function Theme.label(props, children)
	return make("TextLabel", merge({
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Font = Theme.Fonts.Mono,
		TextColor3 = Theme.Colors.Phosphor,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Center,
		Text = "",
	}, props), children)
end

function Theme.button(props, children)
	return make("TextButton", merge({
		AutoButtonColor = false,
		BackgroundColor3 = Theme.Colors.Panel,
		BorderSizePixel = 0,
		Font = Theme.Fonts.Mono,
		TextColor3 = Theme.Colors.Phosphor,
		TextSize = 16,
		Text = "",
	}, props), children)
end

-- لوحة بطابع شاشة فوسفورية قديمة
function Theme.panel(props, children)
	local f = make("Frame", merge({
		BackgroundColor3 = Theme.Colors.Panel,
		BorderSizePixel = 0,
		BackgroundTransparency = 0.08,
	}, props), children)
	Theme.corner(3).Parent = f
	Theme.stroke(Theme.Colors.PhosphorDim, 1.5, 0.15).Parent = f
	Theme.gradient(Theme.Colors.PanelLight, Theme.Colors.Bg, 90).Parent = f
	return f
end

function Theme.screenGui(name, displayOrder, parent)
	return make("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = displayOrder or 1,
		Parent = parent,
	})
end

-- خط أفقي رفيع
function Theme.rule(parent, y, color, transparency)
	return make("Frame", {
		BackgroundColor3 = color or Theme.Colors.PhosphorDim,
		BackgroundTransparency = transparency or 0.3,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.new(0, 0, 0, y),
		Parent = parent,
	})
end

return Theme
