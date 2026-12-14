--!strict

--[[
	The player's inventory as the UI shows it: the server's copy, with the
	changes the server has not answered yet on top. A change shows at once and
	goes away again if the server refuses it.
]]

const Players = game:GetService("Players")

const Networker = require("@game/ReplicatedStorage/Packages/Networker")
const Signal = require("@game/ReplicatedStorage/Packages/Signal")
const Vide = require("@game/ReplicatedStorage/Packages/vide")

const DataClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataClientService"
)

const InventorySharedService = require("./InventorySharedService")

const source = Vide.source

-- Longer than the server's cooldown, so it never drops an honest request.
const REQUEST_GAP = 0.08

type Stack = InventorySharedService.Stack

-- What one request changes, as the values it leads to rather than a step, so
-- showing it on top of a server copy that already has it changes nothing.
type Change = {
	Hotbar: { string }?,
	-- "" for an empty hand.
	Held: string?,
	Favorite: { Key: string, IsFavorite: boolean }?,
	Send: () -> boolean,
}

local Module = {}

-- Fires with an item's key when the player gets more of it.
Module.Added = Signal.new()

const stacks = source({} :: { [string]: Stack })
const serverHotbar =
	source(table.create(InventorySharedService.HotbarSize, InventorySharedService.EmptySlot))
const serverFavorites = source({} :: { [string]: boolean })
const serverHeld = source("")
-- Oldest first. The first one is with the server.
const pending = source({} :: { Change })
local isSending = false
local network: Networker.Client? = nil

local function removePending(change: Change)
	const remaining = table.clone(pending())
	const index = table.find(remaining, change)
	if index then
		table.remove(remaining, index)
		pending(remaining)
	end
end

local function sendAllAsync()
	isSending = true
	while true do
		const change = pending()[1]
		if not change then
			break
		end
		-- fetch errors when the server's handler does.
		const isSent, isAccepted = pcall(change.Send)
		if isSent and isAccepted then
			-- The changed data arrives beside the answer, maybe a moment later.
			task.wait()
		end
		removePending(change)
		task.wait(REQUEST_GAP)
	end
	isSending = false
end

local function request(change: Change)
	const queue = {}
	for index, queued in pending() do
		-- Holding something else replaces a hold that was not sent yet.
		if index == 1 or not (change.Held and queued.Held) then
			table.insert(queue, queued)
		end
	end
	table.insert(queue, change)
	pending(queue)
	if not isSending then
		task.spawn(sendAllAsync)
	end
end

local function fetch(method: string, ...: any): boolean
	return (network :: Networker.Client):fetch(method, ...) == true
end

--[[
	Every stack by item key. Stacks that did not change stay the same table.
	Read this and the getters below inside a binding to follow them.
]]
function Module:GetStacks(): { [string]: Stack }
	return stacks()
end

--[[
	The item key in each hotbar slot, "" for an empty one.
]]
function Module:GetHotbar(): { string }
	local hotbar = serverHotbar()
	for _, change in pending() do
		hotbar = change.Hotbar or hotbar
	end
	return hotbar
end

function Module:GetFavorites(): { [string]: boolean }
	const favorites = table.clone(serverFavorites())
	for _, change in pending() do
		if change.Favorite then
			favorites[change.Favorite.Key] = change.Favorite.IsFavorite or nil
		end
	end
	return favorites
end

--[[
	The key of the item in the player's hand, or "".
]]
function Module:GetHeld(): string
	local key = serverHeld()
	for _, change in pending() do
		key = change.Held or key
	end
	return key
end

function Module:Hold(key: string)
	request({
		Held = key,
		Send = function()
			return fetch("RequestHold", key)
		end,
	})
end

function Module:PutAway()
	request({
		Held = "",
		Send = function()
			return fetch("RequestPutAway")
		end,
	})
end

function Module:SetSlot(slot: number, key: string)
	request({
		Hotbar = InventorySharedService.withSlot(Module:GetHotbar(), slot, key),
		Send = function()
			return fetch("RequestSetSlot", slot, key)
		end,
	})
end

function Module:SwapSlots(first: number, second: number)
	request({
		Hotbar = InventorySharedService.withSwap(Module:GetHotbar(), first, second),
		Send = function()
			return fetch("RequestSwapSlots", first, second)
		end,
	})
end

function Module:ClearSlot(slot: number)
	const hotbar = table.clone(Module:GetHotbar())
	hotbar[slot] = InventorySharedService.EmptySlot
	request({
		Hotbar = hotbar,
		Send = function()
			return fetch("RequestClearSlot", slot)
		end,
	})
end

function Module:SetFavorite(key: string, isFavorite: boolean)
	request({
		Favorite = { Key = key, IsFavorite = isFavorite },
		Send = function()
			return fetch("RequestFavorite", key, isFavorite)
		end,
	})
end

local function readStacks(saved: { [string]: Stack }, isFirst: boolean)
	const previous = stacks()
	const current = {}
	const added = {}
	local hasChanged = false
	for key, stack in saved do
		const known = previous[key]
		if known and known.Count == stack.Count and known.ObtainedAt == stack.ObtainedAt then
			current[key] = known
			continue
		end
		current[key] = table.freeze(table.clone(stack))
		hasChanged = true
		if not isFirst and stack.Count > (if known then known.Count else 0) then
			table.insert(added, key)
		end
	end
	for key in previous do
		hasChanged = hasChanged or current[key] == nil
	end
	if hasChanged then
		stacks(current)
	end
	for _, key in added do
		Module.Added:Fire(key)
	end
end

function Module:Start()
	network = Networker.client.new("Inventory", Module :: any)

	const player = Players.LocalPlayer
	local function readHeld()
		serverHeld(player:GetAttribute(InventorySharedService.HeldAttribute) or "")
	end
	readHeld()
	player:GetAttributeChangedSignal(InventorySharedService.HeldAttribute):Connect(readHeld)

	task.spawn(function()
		const data = DataClientService:WaitForDataAsync()
		local function read(isFirst: boolean)
			const inventory = data.Inventory()
			readStacks(inventory.Stacks, isFirst)
			serverHotbar(table.clone(inventory.Hotbar))
			serverFavorites(table.clone(inventory.Favorites))
		end
		read(true)
		data.Inventory.Changed(function()
			read(false)
		end)
	end)
end

return Module
