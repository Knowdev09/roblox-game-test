--!strict

--[[
	The server side of the Studio-only Index test button. Outside Studio it
	creates no remote, so players can't reach it.
]]

const RunService = game:GetService("RunService")

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const IndexServerService = require("../SystemPackage/IndexServerService")

local Module = {}

--[[
	Discovers every entry, or empties the Index when nothing was left to
	discover. Returns whether it discovered any.
]]
function Module:RequestToggleAll(player: Player): boolean
	local hasDiscovered = false
	for _, mutation in BrainrotCatalog.Mutations do
		for _, brainrot in BrainrotCatalog.Brainrots do
			const entryKey =
				BrainrotCatalog.entryKey(mutation :: BrainrotCatalog.Mutation, brainrot.Name)
			if IndexServerService:Discover(player, entryKey) then
				hasDiscovered = true
			end
		end
	end
	const data = DataServerService:GetData(player)
	if data and not hasDiscovered then
		data.Index.Discovered({})
		data.Index.Claimed({})
	end
	return hasDiscovered
end

function Module:Init()
	if RunService:IsStudio() then
		Networker.server.new("IndexTest", Module :: any, { Module.RequestToggleAll :: any })
	end
end

return Module
