--!strict

--[[
	The server side of the Studio-only button that gives random brainrots.
	Outside Studio it creates no remote, so players can't reach it.
]]

const RunService = game:GetService("RunService")

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")

const InventoryServerService = require("../SystemPackage/InventoryServerService")

const GIFT_COUNT = 10

local Module = {}

const random = Random.new()

function Module:RequestRandom(player: Player)
	for _ = 1, GIFT_COUNT do
		const brainrot =
			BrainrotCatalog.Brainrots[random:NextInteger(1, #BrainrotCatalog.Brainrots)]
		const mutation =
			BrainrotCatalog.Mutations[random:NextInteger(1, #BrainrotCatalog.Mutations)]
		InventoryServerService:Add(
			player,
			BrainrotCatalog.entryKey(mutation :: BrainrotCatalog.Mutation, brainrot.Name)
		)
	end
end

function Module:Init()
	if RunService:IsStudio() then
		Networker.server.new("InventoryTest", Module :: any, { Module.RequestRandom :: any })
	end
end

return Module
