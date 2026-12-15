--!strict

--[[
	The tutorial's last step gives Tung Tung, and putting a manager on a floor
	finishes it.
]]

const Players = game:GetService("Players")

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const ManagerServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ManagerSystem/SystemPackage/ManagerServerService"
)

const TutorialServerService = require("../SystemPackage/TutorialServerService")
const TutorialSteps = require("./TutorialSteps")

local Module = {}

-- Gives the manager once the player reaches the last step, unless they own it.
local function grantIfDue(player: Player, data: any)
	const isOnLastStep = data.TutorialStep() == TutorialSteps.Count - 1
	if isOnLastStep and (data.Managers.Owned()[TutorialSteps.ManagerKey] or 0) < 1 then
		ManagerServerService:Grant(player, TutorialSteps.ManagerKey, 1)
	end
end

function Module:Start()
	local function onPlayerAdded(player: Player)
		const data = DataServerService:WaitForDataAsync(player)
		if not data then
			return
		end
		grantIfDue(player, data)
		data.TutorialStep.Changed(function()
			grantIfDue(player, data)
		end)
		data.Managers.Changed(function()
			TutorialServerService:Refresh(player)
		end)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return Module
