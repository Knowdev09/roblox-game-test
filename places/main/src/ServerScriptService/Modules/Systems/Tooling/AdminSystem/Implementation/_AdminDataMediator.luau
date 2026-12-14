--!strict

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const DataTemplate =
	require("@game/ServerScriptService/Modules/Systems/Core/DataSystem/Implementation/DataTemplate")

const AdminServerService = require("../SystemPackage/AdminServerService")

const AdminConfig = require("./AdminConfig")
const AdminPlayers = require("./AdminPlayers")
const resetPlayerData = require("./resetPlayerData")

const CHANGE_MESSAGE = "AdminData"
const RESET_PHRASE = "RESET"

-- Where each value an admin can set is saved. Keep the names in sync with
-- AdminConfig.DataLimits.
const PATHS: { [string]: { string } } = {
	Cash = { "Coins" },
	Rebirths = { "Rebirths" },
	PlayTime = { "PlayTime" },
	CashPotions = { "Potions", "Cash" },
	LuckPotions = { "Potions", "Luck" },
}

type Change = { Field: string?, Value: number?, IsReset: boolean? }

local Module = {}

local function readField(saved: any, field: string): number
	local value = saved
	for _, key in PATHS[field] do
		value = if typeof(value) == "table" then value[key] else nil
	end
	return if typeof(value) == "number" then value else 0
end

-- Returns false while the player's data is loading.
local function apply(player: Player, change: Change): boolean
	const data: any = DataServerService:GetData(player)
	if not data then
		return false
	end
	if change.IsReset then
		for key, value in resetPlayerData(data(), DataTemplate) do
			data[key](value)
		end
		-- Their tools and screens still show what they had.
		task.defer(function()
			player:Kick("An admin reset your progress. Join again to start over.")
		end)
	elseif change.Field and PATHS[change.Field] and change.Value then
		local node = data
		for _, key in PATHS[change.Field] do
			node = node[key]
		end
		node(change.Value)
	end
	return true
end

-- Changes a player here at once. Anyone else gets it when their data is next
-- loaded: no server may write the data of someone another server has loaded.
local function changeAsync(target: AdminPlayers.Target, change: Change): (boolean, string)
	if target.Player and apply(target.Player, change) then
		return true, `{target.Name}'s data was changed`
	end
	const isSent = DataServerService:SendMessageAsync(target.UserId, CHANGE_MESSAGE, change :: any)
	return isSent,
		if isSent
			then `{target.Name} gets the change within a minute, or when they next join`
			else "Roblox could not save it. Try again"
end

-- The player's data as it is now here, or as last saved. nil if they never
-- joined.
local function readAsync(target: AdminPlayers.Target): any
	const data: any = if target.Player then DataServerService:GetData(target.Player) else nil
	if data then
		return data()
	end
	const saved = DataServerService:ViewDataAsync(target.UserId)
	return saved
end

-- Payload: UserId or Username, Field, Value.
local function planSet(
	_admin: Player,
	payload: { [any]: unknown }
): (AdminServerService.Plan?, string?)
	const field, value = payload.Field, payload.Value
	const limit = if typeof(field) == "string" then AdminConfig.DataLimits[field] else nil
	if typeof(field) ~= "string" or not limit or not PATHS[field] then
		return nil, "Pick what to change"
	elseif typeof(value) ~= "number" or value % 1 ~= 0 or not (value >= 0 and value <= limit) then
		return nil, `Use a whole number from 0 to {limit}`
	end
	const target, problem = AdminPlayers.findAsync(payload)
	if not target then
		return nil, problem
	end
	const saved = readAsync(target)
	if not saved then
		return nil, `{target.Name} never played this game`
	end
	const was = readField(saved, field)
	return {
		Detail = `Set {field} of {target.Name} ({target.UserId}) from {was} to {value}`,
		NeedsConfirm = true,
		RunAsync = function(): (boolean, string)
			return changeAsync(target, { Field = field, Value = value })
		end,
	},
		nil
end

-- Payload: UserId or Username.
local function planReset(
	_admin: Player,
	payload: { [any]: unknown }
): (AdminServerService.Plan?, string?)
	const target, problem = AdminPlayers.findAsync(payload)
	if not target then
		return nil, problem
	elseif not readAsync(target) then
		return nil, `{target.Name} never played this game`
	end
	return {
		Detail = `Reset all progress of {target.Name} ({target.UserId}). This can't be undone`,
		NeedsConfirm = true,
		Phrase = RESET_PHRASE,
		RunAsync = function(): (boolean, string)
			return changeAsync(target, { IsReset = true })
		end,
	},
		nil
end

function Module:Init()
	AdminServerService:RegisterAction("SetData", planSet)
	AdminServerService:RegisterAction("ResetData", planReset)
	-- Each value an admin can set, as it is now. Payload: UserId or Username.
	AdminServerService:RegisterView("PlayerData", function(_admin, payload)
		const target = AdminPlayers.findAsync(payload)
		const saved = if target then readAsync(target) else nil
		if not target or not saved then
			return nil
		end
		const values = {}
		for field in PATHS do
			values[field] = readField(saved, field)
		end
		return {
			UserId = target.UserId,
			Name = target.Name,
			IsHere = target.Player ~= nil,
			Values = values,
		}
	end)
end

function Module:Start()
	DataServerService:HandleMessages(CHANGE_MESSAGE, apply :: any)
end

return Module
