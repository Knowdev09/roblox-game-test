--!strict

--[[
	Steals brainrots from other players' factories for Robux. The server saves
	which brainrot a player is buying before the purchase prompt opens, and the
	purchase gives that kind even when the brainrot itself is gone by then.
]]

const Players = game:GetService("Players")

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const FactoryServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FactorySystem/SystemPackage/FactoryServerService"
)
const InventoryServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/InventorySystem/SystemPackage/InventoryServerService"
)
const PlotServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/PlotSystem/SystemPackage/PlotServerService"
)
const RateLimit = require("@game/ServerScriptService/Modules/Utilities/RateLimit")

const StealSharedService = require("./StealSharedService")

const REQUEST_COOLDOWN = 0.5

-- The brainrot a player is buying, while it may still be there.
type Target = { PlotId: number, ItemId: number, OwnerId: number, Key: string }

local Module = setmetatable({}, StealSharedService)

local network: Networker.Server? = nil
-- By thief, then by product.
const targets: { [Player]: { [string]: Target } } = {}

local ownsPass = function(_player: Player): boolean
	return false
end

--[[
	Says who has the pass that steals from further above.
]]
function Module:SetPassCheck(check: (player: Player) -> boolean)
	ownsPass = check
end

--[[
	Client request: steal a brainrot the player stands at. Returns what stopped
	it, or nil and the product to buy.
]]
function Module:RequestSteal(player: Player, plotId: unknown, itemId: unknown): (string?, string?)
	const data = DataServerService:GetData(player)
	if
		not data
		or typeof(plotId) ~= "number"
		or typeof(itemId) ~= "number"
		or not RateLimit.allow(player, "Steal", REQUEST_COOLDOWN)
	then
		return "Try again", nil
	end
	const owner = PlotServerService:GetOwner(plotId)
	const ownerData = if owner then DataServerService:GetData(owner) else nil
	const item = FactoryServerService:FindItem(plotId, itemId)
	if not owner or owner == player or not ownerData or not item then
		return "This brainrot is gone", nil
	elseif not FactoryServerService:IsNearItem(player, plotId, item) then
		return "Too far away", nil
	elseif not Module.canReach(ownerData.Rebirths(), data.Rebirths(), ownsPass(player)) then
		return "Rebirth too low", nil
	end

	const product = Module.getProduct(
		BrainrotCatalog.worth(item.Key) or 0,
		Module.getBestOwnWorth(data.Factory.Floors())
	)
	data.PendingSteals[product](item.Key)
	targets[player] = targets[player] or {}
	targets[player][product] = {
		PlotId = plotId,
		ItemId = itemId,
		OwnerId = owner.UserId,
		Key = item.Key,
	}
	return nil, product
end

-- Takes the brainrot from its owner, unless it is gone or someone else has
-- the plot now.
local function takeFromOwner(thief: Player, target: Target)
	const owner = PlotServerService:GetOwner(target.PlotId)
	if
		owner
		and owner.UserId == target.OwnerId
		and FactoryServerService:FindItem(target.PlotId, target.ItemId)
		and FactoryServerService:RemoveItem(target.PlotId, target.ItemId)
		and network
	then
		network:fire(owner, "ReceiveTheft", thief.DisplayName, target.Key)
	end
end

--[[
	Gives what a bought steal product stands for. Returns false when the player
	never asked for one, or their data is not loaded.
]]
function Module:Grant(player: Player, product: string): boolean
	const data = DataServerService:GetData(player)
	-- Kept after the purchase: a second one of the same product, bought before
	-- this one was handled, still has something to give.
	const key = if data then data.PendingSteals()[product] else nil
	if not key or not InventoryServerService:Add(player, key) then
		return false
	end
	const playerTargets = targets[player]
	const target = if playerTargets then playerTargets[product] else nil
	if target then
		playerTargets[product] = nil
		takeFromOwner(player, target)
	end
	return true
end

function Module:Init()
	network = Networker.server.new("Steal", Module :: any, { Module.RequestSteal } :: any)
	Players.PlayerRemoving:Connect(function(player: Player)
		targets[player] = nil
	end)
end

return Module
