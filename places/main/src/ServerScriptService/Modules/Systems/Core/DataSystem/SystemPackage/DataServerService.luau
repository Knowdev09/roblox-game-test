--!strict

const DataServiceTyped = require("@game/ReplicatedStorage/Packages/DataServiceTyped")

const DataTemplate = require("../Implementation/DataTemplate")

const PROFILE_STORE_INDEX = "PlayerData"

type Data = DataTemplate.Data
type DataValue = DataServiceTyped.Value<Data>

local Module = {}

local playerData: DataServiceTyped.ServerPlayerData<Data>

function Module:Init()
	playerData = DataServiceTyped({
		template = DataTemplate,
		profileStoreIndex = PROFILE_STORE_INDEX,
	}).server
end

function Module:Start()
	-- Loading waits for Start so other systems can hook in during their Init.
	playerData.Service:init()
end

--[[
	Returns the player's data, or nil while it is still loading. Changes made
	through it save and replicate to that player's client.
]]
function Module:GetData(player: Player): DataValue?
	return (playerData :: any)[player]
end

--[[
	Returns the player's ProfileStore profile, or nil while it is loading.
	Use it only to force a save (Profile:Save and Profile.OnAfterSave).
]]
function Module:GetProfile(player: Player): any
	return playerData.Service:getProfile(player)
end

--[[
	Waits for the player's data to load. Returns nil if the player leaves first.
]]
function Module:WaitForDataAsync(player: Player): DataValue?
	return playerData.Service:waitForData(player)
end

return Module
