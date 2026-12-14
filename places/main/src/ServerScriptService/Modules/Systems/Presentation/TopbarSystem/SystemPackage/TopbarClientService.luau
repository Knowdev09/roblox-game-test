--!strict

const TopbarPlus = require("@game/ReplicatedStorage/Packages/TopbarPlus")

local Module = {}

--[[
	Creates a top bar icon. Any module can find it again with GetIcon(name).
]]
function Module:CreateIcon(name: string): TopbarPlus.Icon
	return TopbarPlus.new():setName(name)
end

function Module:GetIcon(name: string): TopbarPlus.Icon?
	return TopbarPlus.getIcon(name)
end

--[[
	Shows or hides every top bar icon at once.
]]
function Module:SetEnabled(isEnabled: boolean)
	TopbarPlus.setTopbarEnabled(isEnabled)
end

return Module
