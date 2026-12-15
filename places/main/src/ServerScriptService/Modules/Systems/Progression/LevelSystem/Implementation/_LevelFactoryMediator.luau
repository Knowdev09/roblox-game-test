--!strict

--[[
	Selling brainrots earns experience, and each new floor needs a level.
]]

const FactoryServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FactorySystem/SystemPackage/FactoryServerService"
)

const LevelServerService = require("../SystemPackage/LevelServerService")

local Module = {}

-- A sale's experience grows with the digits of its price, so later floors
-- give more without the exponential prices running away.
local function experienceFor(earned: number): number
	return math.max(1, math.floor(math.log10(math.max(earned, 1))))
end

function Module:Init()
	FactoryServerService.Sold:Connect(function(player: Player, earned: number)
		LevelServerService:AddExperience(player, experienceFor(earned))
	end)
	FactoryServerService:SetFloorRequirement(function(player: Player, floor: number): string?
		const needed = LevelServerService.getFloorLevel(floor - FactoryServerService.FirstFloor)
		const level = LevelServerService:GetLevel(player) or 0
		return if level < needed then `Reach level {needed} to open Floor {floor}` else nil
	end)
end

return Module
