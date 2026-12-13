--[[
	المكان: ServerScriptService > Server > ServiceRegistry   (ModuleScript)
	سجل مشترك لكل خدمات السيرفر. GameServer يعبّيه عند التشغيل،
	وسكربتات الجزء الثاني والثالث تستخدمه للوصول للخدمات:
		local Registry = require(ServerScriptService.Server.ServiceRegistry)
		Registry.WaitReady()
		Registry.Coop.Radio("أبو صالح", "...")
]]

local Registry = {}
Registry.Ready = false

function Registry.WaitReady()
	while not Registry.Ready do
		task.wait()
	end
	return Registry
end

return Registry
