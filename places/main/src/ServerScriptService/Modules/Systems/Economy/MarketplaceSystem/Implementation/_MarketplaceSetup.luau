--!strict

const MarketplaceSharedService = require("../SystemPackage/MarketplaceSharedService")

const MarketplaceConfig = require("./MarketplaceConfig")

local Module = {}

-- Runs on both realms: the client prompts by these ids, the server grants by them.
function Module:Init()
	for key, id in MarketplaceConfig.Passes do
		MarketplaceSharedService:RegisterPass(key, id)
	end
	for key, id in MarketplaceConfig.Products do
		MarketplaceSharedService:RegisterProduct(key, id)
	end
end

return Module
