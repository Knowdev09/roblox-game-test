--!strict

const Players = game:GetService("Players")

const AdminServerService = require("../SystemPackage/AdminServerService")

const AdminConfig = require("./AdminConfig")
const AdminPlayers = require("./AdminPlayers")

local Module = {}

function Module:Init()
	for _, userId in AdminConfig.AdminIds do
		AdminServerService:AddAdmin(userId)
	end

	-- The limits the panel shows. Only admins get an answer, so this also tells
	-- the client to offer the panel.
	AdminServerService:RegisterView("Access", function()
		return {
			MaxAnnouncementLength = AdminConfig.MaxAnnouncementLength,
			MaxAnnouncementSeconds = AdminConfig.MaxAnnouncementSeconds,
		}
	end)
	AdminServerService:RegisterView("Events", function()
		return AdminConfig.Events
	end)
	-- Everyone here whose name contains Query, and the user with exactly that
	-- username anywhere on Roblox.
	AdminServerService:RegisterView("Players", function(_admin, payload)
		const query = if typeof(payload.Query) == "string" then string.lower(payload.Query) else ""
		const found = {}
		const seen = {}
		for _, player in Players:GetPlayers() do
			const names = string.lower(`{player.Name} {player.DisplayName}`)
			if string.find(names, query, 1, true) then
				seen[player.UserId] = true
				table.insert(found, {
					UserId = player.UserId,
					Name = player.Name,
					DisplayName = player.DisplayName,
				})
			end
		end
		if query ~= "" then
			const target = AdminPlayers.findAsync({ Username = query })
			if target and not seen[target.UserId] then
				table.insert(
					found,
					{ UserId = target.UserId, Name = target.Name, DisplayName = target.Name }
				)
			end
		end
		return found
	end)
end

return Module
