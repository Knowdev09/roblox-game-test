--!strict

--[[
	Most of the tutorial happens in the factory: what the player does there, and
	what it earns, finishes steps.
]]

const Players = game:GetService("Players")

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const FactoryServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FactorySystem/SystemPackage/FactoryServerService"
)

const TutorialServerService = require("../SystemPackage/TutorialServerService")
const TutorialSteps = require("./TutorialSteps")

local Module = {}

local function isDone(player: Player, step: number, event: TutorialServerService.Event?): boolean
	const data = DataServerService:GetData(player)
	return data ~= nil
		and TutorialSteps.isDone(step, {
			Rebirths = data.Rebirths(),
			IsBuilt = data.Factory.Built(),
			TotalEarned = data.TotalEarned(),
			Hired = data.Factory.Hired(),
			HasManager = next(data.Managers.Assigned()) ~= nil,
			Action = if event then event.Name else nil,
			Argument = if event then event.Argument else nil,
		})
end

function Module:Init()
	TutorialServerService:SetCheck(TutorialSteps.Count, isDone)
	FactoryServerService.Progressed:Connect(
		function(player: Player, action: string, argument: unknown)
			TutorialServerService:Refresh(player, { Name = action, Argument = argument })
		end
	)
	FactoryServerService.Sold:Connect(function(player: Player)
		TutorialServerService:Refresh(player)
	end)
end

function Module:Start()
	local function onPlayerAdded(player: Player)
		if DataServerService:WaitForDataAsync(player) then
			TutorialServerService:Refresh(player)
		end
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return Module
