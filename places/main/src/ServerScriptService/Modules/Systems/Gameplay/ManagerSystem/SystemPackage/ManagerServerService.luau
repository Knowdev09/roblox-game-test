--!strict

const Players = game:GetService("Players")

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const RateLimit = require("@game/ServerScriptService/Modules/Utilities/RateLimit")

const ManagerSharedService = require("./ManagerSharedService")

const REQUEST_COOLDOWN = 0.2

type BoostKind = ManagerSharedService.BoostKind

--[[
	The highest floor the player has open, or 0 for none.
]]
export type FloorProvider = (player: Player) -> number

local Module = setmetatable({}, ManagerSharedService)

const random = Random.new()
local network: Networker.Server? = nil
-- The floor system sets this. Until then nobody has a floor to boost.
local getOpenFloors: FloorProvider = function(_player)
	return 0
end

local function getSaved(player: Player)
	const data = DataServerService:GetData(player)
	return if data then data.Managers else nil
end

function Module:SetFloorProvider(provider: FloorProvider)
	getOpenFloors = provider
end

function Module:IsFloorOpen(player: Player, floor: number): boolean
	return floor >= ManagerSharedService.FirstFloor
		and floor % 1 == 0
		and floor <= getOpenFloors(player)
end

--[[
	The key of the manager on a floor, or nil.
]]
function Module:GetAssigned(player: Player, floor: number): string?
	const saved = getSaved(player)
	return if saved then saved.Assigned()[tostring(floor)] else nil
end

--[[
	What the floor's manager multiplies by. 1 without a manager, for a kind it
	does not boost, and on a locked floor.
]]
function Module:GetMultiplier(player: Player, floor: number, kind: BoostKind): number
	const key = Module:GetAssigned(player, floor)
	const manager = if key then Module:GetManager(key) else nil
	if not manager or not Module:IsFloorOpen(player, floor) then
		return 1
	end
	return 1 + (manager.Boosts[kind] or 0)
end

--[[
	Puts a manager the player owns on one of their open floors. One that works
	on another floor moves. Returns false if it can't go there.
]]
function Module:Assign(player: Player, floor: number, key: string): boolean
	const saved = getSaved(player)
	if not saved or not Module:GetManager(key) or not Module:IsFloorOpen(player, floor) then
		return false
	end
	const assigned = Module.withAssigned(saved(), floor, key)
	if not assigned then
		return false
	end
	saved.Assigned(assigned)
	return true
end

--[[
	Takes the manager off a floor. The player keeps it.
]]
function Module:Release(player: Player, floor: number): boolean
	const saved = getSaved(player)
	if not saved or not saved.Assigned()[tostring(floor)] then
		return false
	end
	const assigned = table.clone(saved.Assigned())
	assigned[tostring(floor)] = nil
	saved.Assigned(assigned)
	return true
end

--[[
	Takes every manager off its floor. The player keeps them all.
]]
function Module:ReleaseAll(player: Player)
	const saved = getSaved(player)
	if saved then
		saved.Assigned({})
	end
end

-- Gives all the managers in one change of the data, so none can be missing.
local function give(player: Player, keys: { string }): boolean
	const saved = getSaved(player)
	if not saved then
		return false
	end
	const owned = table.clone(saved.Owned())
	for _, key in keys do
		owned[key] = (owned[key] or 0) + 1
	end
	saved.Owned(owned)
	if network then
		network:fire(player, "ReceiveManagers", keys)
	end
	return true
end

--[[
	Gives the player copies of one manager, free to assign. Returns false for
	an unknown manager or while their data is loading.
]]
function Module:Grant(player: Player, key: string, count: number): boolean
	if not Module:GetManager(key) or not (count >= 1 and count % 1 == 0) then
		return false
	end
	return give(player, table.create(count, key))
end

--[[
	Opens manager packs: rolls one manager for each and gives them all.
	Returns false, giving nothing, while the player's data is loading.
]]
function Module:OpenPacks(player: Player, count: number): boolean
	const managers = Module:GetPackManagers()
	if #managers == 0 or not getSaved(player) then
		return false
	end
	const keys = {}
	for _ = 1, count do
		table.insert(keys, Module.pick(managers, random:NextNumber()).Key)
	end
	return give(player, keys)
end

--[[
	Client request: put a manager on a floor.
]]
function Module:RequestAssign(player: Player, floor: unknown, key: unknown): boolean
	if
		typeof(floor) ~= "number"
		or typeof(key) ~= "string"
		or not RateLimit.allow(player, "Manager", REQUEST_COOLDOWN)
	then
		return false
	end
	return Module:Assign(player, floor, key)
end

--[[
	Client request: take the manager off a floor.
]]
function Module:RequestRelease(player: Player, floor: unknown): boolean
	if typeof(floor) ~= "number" or not RateLimit.allow(player, "Manager", REQUEST_COOLDOWN) then
		return false
	end
	return Module:Release(player, floor)
end

--[[
	Client request: the highest floor the player has open.
]]
function Module:RequestOpenFloors(player: Player): number
	return getOpenFloors(player)
end

function Module:Init()
	network = Networker.server.new(
		"Manager",
		Module :: any,
		{ Module.RequestAssign :: any, Module.RequestRelease, Module.RequestOpenFloors }
	)
end

function Module:Start()
	local function onPlayerAdded(player: Player)
		const data = DataServerService:WaitForDataAsync(player)
		if data then
			const saved = ManagerSharedService.normalize(data.Managers())
			-- A manager no longer in the game leaves its floor, but stays owned.
			for floor, key in saved.Assigned do
				if not Module:GetManager(key) then
					saved.Assigned[floor] = nil
				end
			end
			data.Managers(saved)
		end
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return Module
