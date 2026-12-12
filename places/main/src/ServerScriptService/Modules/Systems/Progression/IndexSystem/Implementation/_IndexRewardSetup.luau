--!strict

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")

const IndexServerService = require("../SystemPackage/IndexServerService")
const IndexConfig = require("./IndexConfig")

local Module = {}

function Module:Init()
	IndexServerService:SetRewardResolver(function(entryKey)
		return if BrainrotCatalog.hasEntry(entryKey)
			then { Kind = "Cash", Amount = IndexConfig.DiscoveryCash }
			else nil
	end)
end

return Module
