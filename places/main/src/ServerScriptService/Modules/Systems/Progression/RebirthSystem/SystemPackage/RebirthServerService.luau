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
	Takes one part of the price once every requirement passed. It must not
	yield: the whole rebirth happens in one moment, so a player who leaves is
	saved either before it or after it, never halfway.
]]
export type Payment = (player: Player, cost: number) -> ()

local Module = setmetatable({}, RebirthSharedService)

-- Fires with the player and their new rebirth count after a rebirth, so
-- other systems wipe and reward. Listeners change data without yielding, for
-- the same reason payments do.
Module.Rebirthed = Signal.new()

const requirements: { [string]: Requirement } = {}
const payments: { [string]: Payment } = {}

function Module:RegisterRequirement(name: string, requirement: Requirement)
	requirements[name] = requirement
end

function Module:RegisterPayment(name: string, payment: Payment)
	payments[name] = payment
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
	for _, payment in payments do
		payment(player, cost)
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
