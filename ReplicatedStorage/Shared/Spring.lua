--[[
	المكان: ReplicatedStorage > Shared > Spring   (ModuleScript)
	نابض فيزيائي خفيف (Damped Harmonic Spring) لاهتزاز الكاميرا والكشاف الناعم
	(كاميرات المراقبة CCTV والكشاف المحمول). يعمل مع Vector3 أو أرقام عادية.
]]

local Spring = {}
Spring.__index = Spring

function Spring.new(value)
	return setmetatable({
		pos = value,
		vel = value * 0,
		target = value,
	}, Spring)
end

function Spring:SetTarget(target)
	self.target = target
end

-- دفعة لحظية (مثل اصطدام أو خطوة) تضيف سرعة للنابض
function Spring:Shove(force)
	self.vel = self.vel + force
end

-- speed: صلابة النابض، damping: التخميد (1 = حرج، بدون اهتزاز زائد)
function Spring:Update(dt, speed, damping)
	speed = speed or 9
	damping = damping or 0.65
	local displacement = self.pos - self.target
	local accel = (-displacement * speed * speed) - (self.vel * (2 * damping * speed))
	self.vel = self.vel + accel * dt
	self.pos = self.pos + self.vel * dt
	return self.pos
end

return Spring
