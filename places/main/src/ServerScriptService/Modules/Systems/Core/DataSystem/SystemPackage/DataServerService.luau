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
	Reads anyone's saved data as it was last saved, without loading it for
	play, and the messages still waiting for them. The data is nil for someone
	who never joined, and may miss fields added since they last did. Yields,
	for as long as Roblox's data stores are down.
]]
function Module:ViewDataAsync(userId: number): (any, { { key: string, data: any } })
	const profile = (playerData.Service :: any):asyncGetProfile(userId)
	const messages = {}
	if not profile then
		return nil, messages
	end
	profile:MessageHandler(function(message)
		table.insert(messages, message)
	end)
	return profile.Data, messages
end

--[[
	Sends a message to a player's saved data, whether they are in this server,
	another one, or offline (they get it when they next join). Returns false
	if it could not be stored.
]]
function Module:SendMessageAsync(userId: number, key: string, message: { [string]: any }): boolean
	return (playerData.Service :: any):sendGlobalMessage(key, userId, message)
end

--[[
	Handles messages sent with SendMessageAsync, once the player's data is
	loaded. A handler that returns false gets the message again next time.
	Call it from Start, once per key.
]]
function Module:HandleMessages(
	key: string,
	handler: (player: Player, message: { [string]: any }) -> boolean
)
	playerData.Service:addGlobalCallback(key, handler :: any)
end

--[[
	Waits for the player's data to load. Returns nil if the player leaves first.
]]
function Module:WaitForDataAsync(player: Player): DataValue?
	return playerData.Service:waitForData(player)
end

return Module
