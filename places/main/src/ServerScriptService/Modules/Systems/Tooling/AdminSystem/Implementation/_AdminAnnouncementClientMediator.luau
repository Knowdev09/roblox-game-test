--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const InterfaceClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/InterfaceClientService"
)

local Module = {}

--[[
	Server message: show an admin's announcement, already filtered.
]]
function Module:ReceiveAnnouncement(text: string, seconds: number)
	InterfaceClientService:Notify("Announcement", text, seconds)
end

function Module:Start()
	-- Waits for the server's remotes.
	task.spawn(function()
		Networker.client.new("Announcement", Module :: any)
	end)
end

return Module
