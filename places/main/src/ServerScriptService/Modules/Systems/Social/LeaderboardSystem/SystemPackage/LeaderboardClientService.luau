--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")
const Signal = require("@game/ReplicatedStorage/Packages/Signal")

export type Entry = {
	UserId: number,
	Value: number,
}

local Module = {}

-- Set by the server through Networker: the top entries of every stat.
Module.Boards = {} :: { [string]: { Entry } }
-- Fires whenever the server sends new boards.
Module.Changed = Signal.new()

--[[
	The top players of a stat, best first, as the server last sent.
]]
function Module:GetTop(statKey: string): { Entry }
	return Module.Boards[statKey] or {}
end

function Module:Start()
	-- Creating the client waits for the server's remotes.
	task.spawn(function()
		const network = Networker.client.new("Leaderboard", Module :: any)
		network:getServerChangedSignal("Boards"):Connect(function()
			Module.Changed:Fire()
		end)
	end)
end

return Module
