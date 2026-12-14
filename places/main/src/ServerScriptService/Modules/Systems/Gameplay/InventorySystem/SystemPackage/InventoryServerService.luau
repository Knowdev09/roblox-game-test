--!strict

const Players = game:GetService("Players")

const Networker = require("@game/ReplicatedStorage/Packages/Networker")
const Signal = require("@game/ReplicatedStorage/Packages/Signal")

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const RateLimit = require("@game/ServerScriptService/Modules/Utilities/RateLimit")

const InventorySharedService = require("./InventorySharedService")

-- The client sends one request at a time and waits longer than this between.
const REQUEST_COOLDOWN = 0.05

--[[
	Builds the tool that shows an item on a character, or nil for an unknown
	item. Also returns how many studs it reaches above the middle of the head.
]]
export type ToolBuilder = (key: string, character: Model) -> (Tool?, number)

type Held = {
	Key: string,
	Tool: Tool,
	Connections: { RBXScriptConnection },
}

local Module = {}

-- Fires with the player and the key of items they just got.
Module.Added = Signal.new()

const held: { [Player]: Held? } = {}
local buildTool: ToolBuilder = function(_key, _character)
	return nil, 0
end
local isItem = function(_key: string): boolean
	return false
end

--[[
	Says which keys are items. Until it is set, nothing can be added.
]]
function Module:SetItemCheck(check: (key: string) -> boolean)
	isItem = check
end

function Module:SetToolBuilder(builder: ToolBuilder)
	buildTool = builder
end

local function getInventory(player: Player)
	const data = DataServerService:GetData(player)
	return if data then data.Inventory else nil
end

--[[
	How many of an item the player has. 0 while their data is loading.
]]
function Module:GetCount(player: Player, key: string): number
	const inventory = getInventory(player)
	const stack = if inventory then inventory.Stacks()[key] else nil
	return if stack then stack.Count else 0
end

--[[
	Gives the player some of an item. Returns false, giving nothing, for an
	unknown item or while their data is loading.
]]
function Module:Add(player: Player, key: string, count: number?): boolean
	const amount = count or 1
	assert(amount >= 1 and amount % 1 == 0, "Add needs a whole count of 1 or more")
	const inventory = getInventory(player)
	if not inventory or not isItem(key) then
		return false
	end
	const stack = inventory.Stacks()[key]
	inventory.Stacks[key]({
		Count = (if stack then stack.Count else 0) + amount,
		ObtainedAt = if stack then stack.ObtainedAt else os.time(),
	})
	Module.Added:Fire(player, key)
	return true
end

--[[
	Takes some of an item from the player. Returns false, taking nothing, when
	they have fewer. The last one also leaves the hotbar and the hand.
]]
function Module:Remove(player: Player, key: string, count: number?): boolean
	const amount = count or 1
	assert(amount >= 1 and amount % 1 == 0, "Remove needs a whole count of 1 or more")
	const inventory = getInventory(player)
	const stack = if inventory then inventory.Stacks()[key] else nil
	if not inventory or not stack or stack.Count < amount then
		return false
	end
	if stack.Count > amount then
		inventory.Stacks[key]({ Count = stack.Count - amount, ObtainedAt = stack.ObtainedAt })
		return true
	end

	if Module:GetHeld(player) == key then
		Module:PutAway(player)
	end
	const slot = InventorySharedService.findSlot(inventory.Hotbar(), key)
	if slot then
		inventory.Hotbar[slot](InventorySharedService.EmptySlot)
	end
	(inventory.Stacks[key] :: any)(nil)
	return true
end

--[[
	The key of the item in the player's hand, or nil.
]]
function Module:GetHeld(player: Player): string?
	const current = held[player]
	return if current then current.Key else nil
end

function Module:PutAway(player: Player)
	const current = held[player]
	if not current then
		return
	end
	held[player] = nil
	for _, connection in current.Connections do
		connection:Disconnect()
	end
	current.Tool:Destroy()
	player:SetAttribute(InventorySharedService.HeldAttribute, nil)
	player:SetAttribute(InventorySharedService.HeldTopAttribute, nil)
end

--[[
	Puts one of an item the player has in their hand, in place of what they
	held. The stack keeps its count: the tool only shows the item. Returns
	false when they don't have it or aren't alive.
]]
function Module:Hold(player: Player, key: string): boolean
	const character = player.Character
	const humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if
		not character
		or not humanoid
		or humanoid.Health <= 0
		or Module:GetCount(player, key) == 0
	then
		return false
	end
	if Module:GetHeld(player) == key then
		return true
	end
	Module:PutAway(player)
	const tool, top = buildTool(key, character)
	if not tool then
		return false
	end
	tool.Parent = character
	local function putAwayThis()
		const current = held[player]
		if current and current.Tool == tool then
			Module:PutAway(player)
		end
	end
	held[player] = {
		Key = key,
		Tool = tool,
		Connections = {
			humanoid.Died:Connect(putAwayThis),
			-- A respawn, or a client unequipping the tool by itself.
			tool.AncestryChanged:Connect(function()
				if tool.Parent ~= character then
					putAwayThis()
				end
			end),
		},
	}
	player:SetAttribute(InventorySharedService.HeldTopAttribute, top)
	player:SetAttribute(InventorySharedService.HeldAttribute, key)
	return true
end

-- The inventory of a player whose request may run now, else nil.
local function allowRequest(player: Player)
	const inventory = getInventory(player)
	return if inventory and RateLimit.allow(player, "Inventory", REQUEST_COOLDOWN)
		then inventory
		else nil
end

--[[
	Client request: hold one of an item.
]]
function Module:RequestHold(player: Player, key: unknown): boolean
	if typeof(key) ~= "string" or not allowRequest(player) then
		return false
	end
	return Module:Hold(player, key)
end

--[[
	Client request: put away what the player holds.
]]
function Module:RequestPutAway(player: Player): boolean
	if not allowRequest(player) then
		return false
	end
	Module:PutAway(player)
	return true
end

--[[
	Client request: put an item the player has in a hotbar slot.
]]
function Module:RequestSetSlot(player: Player, slot: unknown, key: unknown): boolean
	const inventory = allowRequest(player)
	if
		not inventory
		or not InventorySharedService.isSlot(slot)
		or typeof(key) ~= "string"
		or Module:GetCount(player, key) == 0
	then
		return false
	end
	inventory.Hotbar(InventorySharedService.withSlot(inventory.Hotbar(), slot :: number, key))
	return true
end

--[[
	Client request: swap what two hotbar slots hold. Either may be empty.
]]
function Module:RequestSwapSlots(player: Player, first: unknown, second: unknown): boolean
	const inventory = allowRequest(player)
	if
		not inventory
		or not InventorySharedService.isSlot(first)
		or not InventorySharedService.isSlot(second)
	then
		return false
	end
	inventory.Hotbar(
		InventorySharedService.withSwap(inventory.Hotbar(), first :: number, second :: number)
	)
	return true
end

--[[
	Client request: take an item off the hotbar.
]]
function Module:RequestClearSlot(player: Player, slot: unknown): boolean
	const inventory = allowRequest(player)
	if not inventory or not InventorySharedService.isSlot(slot) then
		return false
	end
	inventory.Hotbar[slot :: number](InventorySharedService.EmptySlot)
	return true
end

--[[
	Client request: mark an item the player has as a favorite, or unmark it.
	The mark outlives the stack, for when they get the item again.
]]
function Module:RequestFavorite(player: Player, key: unknown, isFavorite: unknown): boolean
	const inventory = allowRequest(player)
	if
		not inventory
		or typeof(key) ~= "string"
		or typeof(isFavorite) ~= "boolean"
		or Module:GetCount(player, key) == 0
	then
		return false
	end
	(inventory.Favorites[key] :: any)(if isFavorite then true else nil)
	return true
end

function Module:Init()
	Networker.server.new("Inventory", Module :: any, {
		Module.RequestHold :: any,
		Module.RequestPutAway,
		Module.RequestSetSlot,
		Module.RequestSwapSlots,
		Module.RequestClearSlot,
		Module.RequestFavorite,
	})
end

function Module:Start()
	local function onPlayerAdded(player: Player)
		const data = DataServerService:WaitForDataAsync(player)
		if data then
			data.Inventory(InventorySharedService.normalize(data.Inventory()))
		end
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		Module:PutAway(player)
	end)
end

return Module
