--!strict

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const InterfaceClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/InterfaceClientService"
)

local Module = {}

--[[
	Server message: show an admin's announcement, already filtered, with the
	admin's username.
]]
function Module:ReceiveAnnouncement(text: string, seconds: number, name: string?, userId: number?)
	const sender = if name and userId then { Name = name, UserId = userId } else nil
	InterfaceClientService:Notify("Announcement", text, seconds, sender)
end

function Module:Start()
	-- Waits for the server's remotes.
	task.spawn(function()
		Networker.client.new("Announcement", Module :: any)
	end)
end

return Module
