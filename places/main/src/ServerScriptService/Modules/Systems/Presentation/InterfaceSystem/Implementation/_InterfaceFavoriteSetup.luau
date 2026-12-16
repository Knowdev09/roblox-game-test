--!strict

--[[
	Asks the player to favorite the game once per session, after a while of
	play, once the tutorial is over and no window is open.
]]

const TutorialClientService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/TutorialSystem/SystemPackage/TutorialClientService"
)

const InterfaceClientService = require("../SystemPackage/InterfaceClientService")

-- Seconds of play after the loading screen before asking.
const ASK_AFTER = 15 * 60
const RECHECK_SECONDS = 5

local Module = {}

function Module:Start()
	task.spawn(function()
		InterfaceClientService:WaitForLoadingAsync()
		task.wait(ASK_AFTER)
		while TutorialClientService:GetGuide() or InterfaceClientService:GetOpenWindow() do
			task.wait(RECHECK_SECONDS)
		end
		InterfaceClientService:OpenWindow("Favorite")
	end)
end

return Module
