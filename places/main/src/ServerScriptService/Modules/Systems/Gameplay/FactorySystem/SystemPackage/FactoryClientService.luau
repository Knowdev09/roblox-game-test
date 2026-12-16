--!strict

--[[
	The client's side of the factories: the state folders the server fills, and
	requests for the player's own factory.
]]

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const Networker = require("@game/ReplicatedStorage/Packages/Networker")
const Signal = require("@game/ReplicatedStorage/Packages/Signal")

const FactorySharedService = require("./FactorySharedService")

local Module = setmetatable({}, FactorySharedService)

-- Fires with a kind of toast and its text.
Module.Noticed = Signal.new()
-- Fires with a floor when the player wants to pick its manager.
Module.ManagerRequested = Signal.new()
-- Fires when the player uses a machine in the headquarters: "Mutate", "Spin"
-- or "Capsule".
Module.MachineRequested = Signal.new()
-- Fires with a plot and an item when the player wants someone's brainrot.
Module.StealRequested = Signal.new()
-- Fires with the name of something the player did in their own factory that
-- worked: an action, "Built", "Staff" or "Slots".
Module.Progressed = Signal.new()
-- Fires with a FactorySharedService.RollResult when the player's roll was
-- made, for the reels to play.
Module.Rolled = Signal.new()
-- Fires with a moment the factory drew ("PartDone", "Combine", "Land" or
-- "Sale"), where it happened, and whether it was the player's own doing, so it
-- may make a sound.
Module.Cued = Signal.new()

--[[
	What the prompt on another player's brainrot says, or nil for no prompt.
]]
export type StealText = (plotId: number, key: string) -> string?

local network: Networker.Client? = nil
local getStealText: StealText = function(_plotId, _key)
	return nil
end

function Module:SetStealText(provider: StealText)
	getStealText = provider
end

function Module:GetStealText(plotId: number, key: string): string?
	return getStealText(plotId, key)
end

--[[
	The folder with a state folder per plot, named by plot number. Yields until
	the server made it.
]]
function Module:WaitForFactoriesAsync(): Folder
	return ReplicatedStorage:WaitForChild(FactorySharedService.StateFolderName) :: Folder
end

--[[
	The state folder of the player's own factory, or nil while it loads.
]]
function Module:GetOwnState(): Folder?
	const root = ReplicatedStorage:FindFirstChild(FactorySharedService.StateFolderName)
	for _, state in if root then root:GetChildren() else {} do
		if state:GetAttribute("OwnerId") == Players.LocalPlayer.UserId then
			return state :: Folder
		end
	end
	return nil
end

--[[
	Asks the server to use something in the player's own factory, and shows
	what stopped it. Returns whether it worked. Yields.
]]
function Module:ActAsync(action: string, argument: (number | string)?): boolean
	if not network then
		return false
	end
	const problem = network:fetch("RequestAction", action, argument)
	if problem then
		Module.Noticed:Fire("Error", problem)
	end
	return problem == nil
end

--[[
	Called by the server.
]]
function Module:ReceiveNotice(kind: string, text: string)
	Module.Noticed:Fire(kind, text)
end

--[[
	Called by the server.
]]
function Module:ReceiveProgress(action: string)
	Module.Progressed:Fire(action)
end

--[[
	Called by the server.
]]
function Module:ReceiveRoll(result: FactorySharedService.RollResult)
	Module.Rolled:Fire(result)
end

function Module:Init()
	network = Networker.client.new("Factory", Module :: any)
end

return Module
