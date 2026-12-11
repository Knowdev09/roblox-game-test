--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")
const Signal = require("@game/ReplicatedStorage/Packages/Signal")

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const RateLimit = require("@game/ServerScriptService/Modules/Utilities/RateLimit")

const RebirthSharedService = require("./RebirthSharedService")

const REBIRTH_COOLDOWN = 2

--[[
	A condition every rebirth needs, such as enough cash. Returns whether the
	player meets it for their next rebirth.
]]
export type Requirement = (player: Player, cost: number) -> boolean
--[[
	Pays for the rebirth once every requirement passed. Returns false if it
	could not be paid, which cancels the rebirth.
]]
export type Payment = (player: Player, cost: number) -> boolean

local Module = setmetatable({}, RebirthSharedService)

-- Fires with the player and their new rebirth count after a rebirth, so
-- other systems wipe and reward.
Module.Rebirthed = Signal.new()

const requirements: { [string]: Requirement } = {}
local payment: Payment = function(_player, _cost)
	return true
end

function Module:RegisterRequirement(name: string, requirement: Requirement)
	requirements[name] = requirement
end

function Module:SetPayment(newPayment: Payment)
	payment = newPayment
end

function Module:GetCost(player: Player): number?
	const data = DataServerService:GetData(player)
	return if data then Module.getCost(data.Rebirths(), Module:GetSettings()) else nil
end

--[[
	Client request: rebirth if every requirement is met.
]]
function Module:RequestRebirth(player: Player): boolean
	const data = DataServerService:GetData(player)
	const cost = Module:GetCost(player)
	if not data or not cost or not RateLimit.allow(player, "Rebirth", REBIRTH_COOLDOWN) then
		return false
	end
	for _, requirement in requirements do
		if not requirement(player, cost) then
			return false
		end
	end
	if not payment(player, cost) then
		return false
	end

	const rebirths = data.Rebirths(function(count: number)
		return count + 1
	end)
	Module.Rebirthed:Fire(player, rebirths)
	return true
end

function Module:Init()
	Networker.server.new("Rebirth", Module :: any, { Module.RequestRebirth } :: any)
end

return Module
