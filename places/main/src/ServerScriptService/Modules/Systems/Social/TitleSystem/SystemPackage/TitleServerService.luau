--!strict

const Players = game:GetService("Players")

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const RateLimit = require("@game/ServerScriptService/Modules/Utilities/RateLimit")

const TitleSharedService = require("./TitleSharedService")

-- How often every player's unlocks are checked again.
const REFRESH_SECONDS = 5
const EQUIP_COOLDOWN = 0.5
const SEEN_COOLDOWN = 0.5

export type Requirement = TitleSharedService.Requirement
export type RequirementCheck = (player: Player, requirement: Requirement) -> boolean

local Module = setmetatable({}, TitleSharedService)

const requirementChecks: { [string]: RequirementCheck } = {}

local function owns(player: Player, key: string): boolean
	const title = Module:GetTitle(key)
	if not title then
		return false
	end
	if not title.Requirement then
		return true
	end
	const data = DataServerService:GetData(player)
	return data ~= nil and data.Titles.Owned()[key] == true
end

local function showEquipped(player: Player)
	const data = DataServerService:GetData(player)
	const title = data and Module:GetTitle(data.Titles.Equipped())
	player:SetAttribute(Module.EQUIPPED_ATTRIBUTE, if title then title.Name else nil)
end

--[[
	Sets how requirements of one kind are checked.
]]
function Module:RegisterRequirement(kind: string, check: RequirementCheck)
	requirementChecks[kind] = check
end

--[[
	Unlocks every title whose requirement the player now meets. Unlocked
	titles stay unlocked.
]]
function Module:RefreshUnlocks(player: Player)
	const data = DataServerService:GetData(player)
	if not data then
		return
	end
	for _, title in Module:GetTitles() do
		const requirement = title.Requirement
		if not requirement or data.Titles.Owned()[title.Key] then
			continue
		end
		const check = requirementChecks[requirement.Kind]
		if check and check(player, requirement) then
			data.Titles.Owned[title.Key](true)
		end
	end
end

--[[
	Earnings multiplier from the player's equipped title.
]]
function Module:GetCashMultiplier(player: Player): number
	const data = DataServerService:GetData(player)
	const title = data and Module:GetTitle(data.Titles.Equipped())
	return if title then title.CashMultiplier else 1
end

--[[
	Client request: show an owned title.
]]
function Module:RequestEquip(player: Player, key: unknown): boolean
	if typeof(key) ~= "string" or not RateLimit.allow(player, "EquipTitle", EQUIP_COOLDOWN) then
		return false
	end
	const data = DataServerService:GetData(player)
	if not data or not owns(player, key) then
		return false
	end
	data.Titles.Equipped(key)
	showEquipped(player)
	return true
end

--[[
	Client request: the player looked at their titles, so none is new anymore.
]]
function Module:RequestMarkSeen(player: Player)
	const data = DataServerService:GetData(player)
	if not data or not RateLimit.allow(player, "MarkTitlesSeen", SEEN_COOLDOWN) then
		return
	end
	for key in data.Titles.Owned() do
		if not data.Titles.Seen()[key] then
			data.Titles.Seen[key](true)
		end
	end
end

local function onPlayerAddedAsync(player: Player)
	const data = DataServerService:WaitForDataAsync(player)
	if not data then
		return
	end
	-- A new player wears the first title everyone owns.
	if data.Titles.Equipped() == "" then
		for _, title in Module:GetTitles() do
			if not title.Requirement then
				data.Titles.Equipped(title.Key)
				break
			end
		end
	end
	Module:RefreshUnlocks(player)
	showEquipped(player)
end

function Module:Init()
	Networker.server.new(
		"Title",
		Module :: any,
		{ Module.RequestEquip :: any, Module.RequestMarkSeen } :: any
	)
end

function Module:Start()
	Players.PlayerAdded:Connect(onPlayerAddedAsync)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAddedAsync, player)
	end

	task.spawn(function()
		while true do
			task.wait(REFRESH_SECONDS)
			for _, player in Players:GetPlayers() do
				Module:RefreshUnlocks(player)
			end
		end
	end)
end

return Module
