--!strict

const MarketplaceServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MarketplaceSystem/SystemPackage/MarketplaceServerService"
)

const MachineServerService = require("../SystemPackage/MachineServerService")

local Module = {}

function Module:Init()
	MarketplaceServerService:RegisterProductHandler(
		MachineServerService.SpinProduct,
		function(player: Player): boolean
			return MachineServerService:GrantSpin(player)
		end
	)
	MarketplaceServerService:RegisterProductHandler(
		MachineServerService.CapsuleProduct,
		function(player: Player): boolean
			return MachineServerService:GrantCapsule(player)
		end
	)
end

return Module
