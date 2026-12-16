--!strict

const Players = game:GetService("Players")
const TextService = game:GetService("TextService")

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const ManagerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ManagerSystem/SystemPackage/ManagerServerService"
)
const RateLimit = require("@game/ServerScriptService/Modules/Utilities/RateLimit")

const ProfileSharedService = require("./ProfileSharedService")

type Card = ProfileSharedService.Card
type Profile = ProfileSharedService.Profile

const VIEW_COOLDOWN = 0.5
const SAVE_COOLDOWN = 2

local Module = setmetatable({}, ProfileSharedService)

local function publishAsync(player: Player)
	const data = DataServerService:WaitForDataAsync(player)
	if not data then
		return
	end
	for _, field in ProfileSharedService.PublicFields do
		const value = (data :: any)[field]
		player:SetAttribute(field, value())
		value.Changed(function(new: number)
			player:SetAttribute(field, new)
		end)
	end
end

local function count(set: { [string]: any }): number
	local total = 0
	for _ in set do
		total += 1
	end
	return total
end

local function countOwned(owned: { [string]: number }): number
	local total = 0
	for key, copies in owned do
		if copies > 0 and ManagerServerService:GetManager(key) then
			total += 1
		end
	end
	return total
end

-- The showcase, then the most valuable other brainrots the player has.
local function brainrotCards(saved: any): { Card }
	const stacks = saved.Inventory.Stacks
	const cards: { Card } = {}
	for _, key in saved.Profile.Showcase do
		if key ~= "" and stacks[key] and #cards < ProfileSharedService.LIST_LENGTH then
			table.insert(cards, { Key = key, Amount = BrainrotCatalog.worth(key) or 0 })
		end
	end
	const others: { Card } = {}
	for key in stacks do
		if not table.find(saved.Profile.Showcase, key) and BrainrotCatalog.getEntry(key) then
			table.insert(others, { Key = key, Amount = BrainrotCatalog.worth(key) or 0 })
		end
	end
	table.sort(others, function(a: Card, b: Card)
		return a.Amount > b.Amount
	end)
	for _, card in others do
		if #cards >= ProfileSharedService.LIST_LENGTH then
			break
		end
		table.insert(cards, card)
	end
	return cards
end

-- Managers the player owns, those boosting most first.
local function managerCards(saved: any): { Card }
	const cards: { Card } = {}
	for key, copies in saved.Managers.Owned do
		if copies > 0 and ManagerServerService:GetManager(key) then
			table.insert(cards, { Key = key, Amount = copies })
		end
	end
	local function strength(card: Card): number
		const manager = ManagerServerService:GetManager(card.Key)
		if not manager then
			return 0
		end
		local total = 0
		for _, boost in manager.Boosts do
			total += boost :: number
		end
		return total
	end
	table.sort(cards, function(a: Card, b: Card)
		return strength(a) > strength(b)
	end)
	while #cards > ProfileSharedService.LIST_LENGTH do
		table.remove(cards)
	end
	return cards
end

--[[
	Client request: the profile of a player in this server, or nil.
]]
function Module:RequestProfile(player: Player, userId: unknown): Profile?
	if typeof(userId) ~= "number" or not RateLimit.allow(player, "ViewProfile", VIEW_COOLDOWN) then
		return nil
	end
	const target = Players:GetPlayerByUserId(userId)
	const data = if target then DataServerService:GetData(target) else nil
	if not target or not data then
		return nil
	end
	const saved = {
		Level = data.Level(),
		Rebirths = data.Rebirths(),
		TotalEarned = data.TotalEarned(),
		PlayTime = data.PlayTime(),
		Index = data.Index(),
		Inventory = data.Inventory(),
		Managers = data.Managers(),
		Profile = data.Profile(),
	}
	return {
		UserId = target.UserId,
		Level = saved.Level,
		Rebirths = saved.Rebirths,
		TotalEarned = saved.TotalEarned,
		PlayTime = saved.PlayTime,
		Found = count(saved.Index.Discovered),
		ManagersOwned = countOwned(saved.Managers.Owned),
		Bio = saved.Profile.Bio,
		BannerColor = saved.Profile.BannerColor,
		Brainrots = brainrotCards(saved),
		Managers = managerCards(saved),
	}
end

-- The bio as other players may see it, or nil when filtering failed.
local function filterBioAsync(player: Player, bio: string): string?
	if bio == "" then
		return ""
	end
	-- FilterStringAsync and the broadcast read throw when the filter service
	-- is down; an unfiltered bio is never saved.
	const ok, filtered = pcall(function()
		return TextService:FilterStringAsync(bio, player.UserId):GetNonChatStringForBroadcastAsync()
	end)
	return if ok then filtered else nil
end

-- The showcase slots as a clean list, or nil when any slot is not "" or an
-- owned brainrot, or one is picked twice.
local function readShowcase(value: unknown, stacks: { [string]: any }): { string }?
	if typeof(value) ~= "table" then
		return nil
	end
	const slots: { string } = {}
	for index = 1, ProfileSharedService.SHOWCASE_SLOTS do
		const key = (value :: any)[index]
		if
			typeof(key) ~= "string" or (key ~= "" and (not stacks[key] or table.find(slots, key)))
		then
			return nil
		end
		slots[index] = key
	end
	return slots
end

--[[
	Client request: saves the player's bio (filtered), banner color and
	showcase. Returns whether it saved.
]]
function Module:RequestSave(
	player: Player,
	bio: unknown,
	banner: unknown,
	showcase: unknown
): boolean
	if
		typeof(bio) ~= "string"
		or (utf8.len(bio) or math.huge) > ProfileSharedService.BIO_LENGTH
		or typeof(banner) ~= "number"
		or banner % 1 ~= 0
		or banner < 1
		or banner > #ProfileSharedService.BannerColors
		or not RateLimit.allow(player, "SaveProfile", SAVE_COOLDOWN)
	then
		return false
	end
	const data = DataServerService:GetData(player)
	const slots = if data then readShowcase(showcase, data.Inventory().Stacks) else nil
	if not data or not slots then
		return false
	end
	const filtered = filterBioAsync(player, string.match(bio, "^%s*(.-)%s*$") or "")
	if not filtered or not player.Parent then
		return false
	end
	data.Profile({
		Bio = filtered,
		BannerColor = banner,
		Showcase = slots,
	})
	return true
end

function Module:Init()
	Networker.server.new(
		"Profile",
		Module :: any,
		{ Module.RequestProfile :: any, Module.RequestSave :: any }
	)
	Players.PlayerAdded:Connect(publishAsync)
	for _, player in Players:GetPlayers() do
		task.spawn(publishAsync, player)
	end
end

return Module
