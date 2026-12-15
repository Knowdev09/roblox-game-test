--!strict

--[[
	Joining the group and claiming its reward raises luck for good.
]]

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const FloorBonusServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FloorBonusSystem/SystemPackage/FloorBonusServerService"
)

-- PLACEHOLDER: see the vault's Config To Ask note.
const GROUP_LUCK_MULTIPLIER = 1.5

local Module = {}

function Module:Init()
	FloorBonusServerService:RegisterBonus("Luck", "Group", function(player: Player): number
		const data = DataServerService:GetData(player)
		return if data and data.GroupRewardClaimed() then GROUP_LUCK_MULTIPLIER else 1
	end)
end

return Module
