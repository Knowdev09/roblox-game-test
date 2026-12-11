--!strict

const Players = game:GetService("Players")

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)

const LeaderboardServerService = require("../SystemPackage/LeaderboardServerService")

-- How often play time is added up.
const PLAY_TIME_STEP = 10

local Module = {}

local function stat(name: "TotalEarned" | "Rebirths" | "PlayTime")
	return function(player: Player): number?
		const data = DataServerService:GetData(player)
		return if data then data[name]() else nil
	end
end

-- Board names match the map's leaderboards: Top Cash, Top Rebirths, Time Played.
function Module:Init()
	LeaderboardServerService:RegisterStat("Cash", stat("TotalEarned"))
	LeaderboardServerService:RegisterStat("Rebirths", stat("Rebirths"))
	LeaderboardServerService:RegisterStat("TimePlayed", stat("PlayTime"))
end

function Module:Start()
	task.spawn(function()
		while true do
			task.wait(PLAY_TIME_STEP)
			for _, player in Players:GetPlayers() do
				const data = DataServerService:GetData(player)
				if data then
					data.PlayTime(function(seconds: number)
						return seconds + PLAY_TIME_STEP
					end)
				end
			end
		end
	end)
end

return Module
