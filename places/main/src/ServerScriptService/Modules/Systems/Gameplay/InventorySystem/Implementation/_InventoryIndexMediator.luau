--!strict

--[[
	A brainrot counts in the Index once the player owns it, however they got
	it.
]]

const IndexServerService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/IndexSystem/SystemPackage/IndexServerService"
)

const InventoryServerService = require("../SystemPackage/InventoryServerService")

local Module = {}

function Module:Init()
	InventoryServerService.Added:Connect(function(player: Player, key: string)
		IndexServerService:Discover(player, key)
	end)
end

return Module
