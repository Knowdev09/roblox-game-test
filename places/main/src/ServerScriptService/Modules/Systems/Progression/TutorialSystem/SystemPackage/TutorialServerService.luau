--!strict

--[[
	Moves each player through the tutorial's steps. What finishes a step comes
	from the game, through SetCheck.
]]

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)

--[[
	What a player just did, and on what. Nil when only their data changed.
]]
export type Event = { Name: string, Argument: unknown }
export type Check = (player: Player, step: number, event: Event?) -> boolean

local Module = {}

local stepCount = 0
local isStepDone: Check = function(_player, _step, _event)
	return false
end

--[[
	Says how many steps there are and what finishes each.
]]
function Module:SetCheck(count: number, check: Check)
	stepCount = count
	isStepDone = check
end

--[[
	Finishes every step in a row that is done now. Call it when something a
	step waits for may have happened.
]]
function Module:Refresh(player: Player, event: Event?)
	const data = DataServerService:GetData(player)
	if not data then
		return
	end
	const before = data.TutorialStep()
	local step = before
	while step < stepCount and isStepDone(player, step + 1, event) do
		step += 1
	end
	if step ~= before then
		data.TutorialStep(step)
	end
end

return Module
