--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const CashServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/CashSystem/SystemPackage/CashServerService"
)
const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const FactoryLayout = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FactorySystem/SystemPackage/FactoryLayout"
)
const FactoryServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FactorySystem/SystemPackage/FactoryServerService"
)
const InventoryServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/InventorySystem/SystemPackage/InventoryServerService"
)
const RateLimit = require("@game/ServerScriptService/Modules/Utilities/RateLimit")
const RewardServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/RewardSystem/SystemPackage/RewardServerService"
)

const MachineSharedService = require("./MachineSharedService")

const REQUEST_COOLDOWN = 0.5
const TRY_AGAIN = "Try again"
const TOO_FAR = "Too far away"
const NO_CASH = "You don't have enough cash"

local Module = setmetatable({}, MachineSharedService)

const random = Random.new()
local network: Networker.Server? = nil

local function isNearCapsules(player: Player): boolean
	for _, spot in FactoryLayout.CapsuleMachines do
		if FactoryServerService:IsNearSpot(player, spot) then
			return true
		end
	end
	return false
end

-- The brainrot given, and whether the player never had it.
local function openCapsule(player: Player): (string?, boolean)
	const data = DataServerService:GetData(player)
	const key = Module.rollCapsule(random:NextNumber(), random:NextNumber())
	const isNew = data ~= nil and not data.Index.Discovered()[key]
	if not InventoryServerService:Add(player, key) then
		return nil, false
	end
	return key, isNew
end

local function spin(player: Player): number?
	const index = Module.rollPrize(random:NextNumber())
	return if RewardServerService:Grant(player, Module.Prizes[index].Reward) then index else nil
end

--[[
	Client request: try to mutate the brainrot in the player's hand. Returns
	what stopped it, or nil and the brainrot's key afterward.
]]
function Module:RequestMutate(player: Player, key: unknown): (string?, string?)
	const data = DataServerService:GetData(player)
	if
		not data
		or typeof(key) ~= "string"
		or not RateLimit.allow(player, "Machine", REQUEST_COOLDOWN)
	then
		return TRY_AGAIN, nil
	elseif not FactoryServerService:IsNearSpot(player, FactoryLayout.MutationMachine) then
		return TOO_FAR, nil
	elseif
		InventoryServerService:GetHeld(player) ~= key
		or InventoryServerService:GetCount(player, key) == 0
	then
		return "Hold the brainrot you want to mutate", nil
	end
	const gold, diamond = Module.getMutateChances(key, data.Rebirths())
	if gold + diamond == 0 then
		return "This brainrot can't mutate further", nil
	elseif not CashServerService:SpendCash(player, Module.getMutatePrice(key)) then
		return NO_CASH, nil
	end

	const result = Module.rollMutation(key, data.Rebirths(), random:NextNumber())
	if result ~= key then
		InventoryServerService:Remove(player, key)
		InventoryServerService:Add(player, result)
		InventoryServerService:Hold(player, result)
	end
	return nil, result
end

--[[
	Client request: use today's free spin. Returns what stopped it, or nil and
	the number of the prize.
]]
function Module:RequestSpin(player: Player): (string?, number?)
	const data = DataServerService:GetData(player)
	if not data or not RateLimit.allow(player, "Machine", REQUEST_COOLDOWN) then
		return TRY_AGAIN, nil
	elseif not FactoryServerService:IsNearSpot(player, FactoryLayout.PrizeWheel) then
		return TOO_FAR, nil
	elseif Module.getSpinSecondsLeft(data.LastSpin(), os.time()) > 0 then
		return "The free spin isn't ready yet", nil
	end
	const index = spin(player)
	if not index then
		return TRY_AGAIN, nil
	end
	data.LastSpin(os.time())
	return nil, index
end

--[[
	Client request: open a capsule for cash. Returns what stopped it, or
	nil, the key of the brainrot and whether it is new to the player.
]]
function Module:RequestOpenCapsule(player: Player): (string?, string?, boolean?)
	const data = DataServerService:GetData(player)
	if not data or not RateLimit.allow(player, "Machine", REQUEST_COOLDOWN) then
		return TRY_AGAIN, nil
	elseif not isNearCapsules(player) then
		return TOO_FAR, nil
	elseif not CashServerService:SpendCash(player, Module.CapsulePrice) then
		return NO_CASH, nil
	end
	const key, isNew = openCapsule(player)
	if not key then
		CashServerService:AddCash(player, Module.CapsulePrice)
		return TRY_AGAIN, nil
	end
	return nil, key, isNew
end

--[[
	Gives a spin bought with Robux. Returns false when it could not be given.
]]
function Module:GrantSpin(player: Player): boolean
	const index = spin(player)
	if index and network then
		network:fire(player, "ReceivePrize", index)
	end
	return index ~= nil
end

--[[
	Gives a capsule bought with Robux. Returns false when it could not be given.
]]
function Module:GrantCapsule(player: Player): boolean
	const key, isNew = openCapsule(player)
	if key and network then
		network:fire(player, "ReceiveCapsule", key, isNew)
	end
	return key ~= nil
end

function Module:Init()
	network = Networker.server.new("Machine", Module :: any, {
		Module.RequestMutate :: any,
		Module.RequestSpin,
		Module.RequestOpenCapsule,
	})
end

return Module
