--!strict

const BoostServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/BoostSystem/SystemPackage/BoostServerService"
)
const MarketplaceServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MarketplaceSystem/SystemPackage/MarketplaceServerService"
)

const FloorBonusServerService = require("../SystemPackage/FloorBonusServerService")

-- PLACEHOLDER: see the vault's Config To Ask note.
const DOUBLE_LUCK_MULTIPLIER = 2

local Module = {}

function Module:Init()
	FloorBonusServerService:RegisterBonus("Luck", "LuckPotion", function(player: Player): number
		return BoostServerService:GetMultiplier(player, "Luck")
	end)
	FloorBonusServerService:RegisterBonus("Luck", "DoubleLuckPass", function(player: Player): number
		return if MarketplaceServerService:OwnsPass(player, "DoubleLuck")
			then DOUBLE_LUCK_MULTIPLIER
			else 1
	end)
end

return Module
