--!strict

const MessagingService = game:GetService("MessagingService")
const TextService = game:GetService("TextService")

const Networker = require("@game/ReplicatedStorage/Packages/Networker")

const AdminServerService = require("../SystemPackage/AdminServerService")

const AdminConfig = require("./AdminConfig")

const TOPIC = "AdminAnnouncement"

local Module = {}

local network: Networker.Server? = nil

local function announce(text: string, seconds: number, name: string, userId: number)
	if network then
		network:fireAll("ReceiveAnnouncement", text, seconds, name, userId)
	end
end

-- The text as Roblox allows everyone to see it, or nil if it can't be checked.
local function filterAsync(admin: Player, text: string): string?
	-- Errors when Roblox's filter is down, and for an admin who just left.
	const ok, filtered = pcall(function()
		return TextService:FilterStringAsync(text, admin.UserId):GetNonChatStringForBroadcastAsync()
	end)
	return if ok then filtered else nil
end

-- Payload: Scope "Server" or "Global", Text, Seconds.
local function plan(admin: Player, payload: { [any]: unknown }): (AdminServerService.Plan?, string?)
	const scope, text, seconds = payload.Scope, payload.Text, payload.Seconds
	if
		(scope ~= "Server" and scope ~= "Global")
		or typeof(text) ~= "string"
		or typeof(seconds) ~= "number"
		or seconds ~= seconds
	then
		return nil, "Fill in the message and the time"
	end
	const length = utf8.len(text)
	if not length or length > AdminConfig.MaxAnnouncementLength or string.match(text, "^%s*$") then
		return nil, `Write 1 to {AdminConfig.MaxAnnouncementLength} characters`
	end
	const filtered = filterAsync(admin, text)
	if not filtered then
		return nil, "Roblox could not check the text. Try again"
	end

	const shownSeconds = math.clamp(seconds, 1, AdminConfig.MaxAnnouncementSeconds)
	const where = if scope == "Global" then "every server" else "this server"
	return {
		Detail = `Show "{filtered}" in {where} for {shownSeconds} s`,
		NeedsConfirm = scope == "Global",
		RunAsync = function(): (boolean, string)
			if scope == "Server" then
				announce(filtered, shownSeconds, admin.Name, admin.UserId)
				return true, "Announcement sent"
			end
			-- This server gets it through its own subscription, like the rest.
			const ok = pcall(function()
				MessagingService:PublishAsync(TOPIC, {
					Text = filtered,
					Seconds = shownSeconds,
					Name = admin.Name,
					UserId = admin.UserId,
				})
			end)
			return ok, if ok then "Announcement sent" else "Roblox could not send it. Try again"
		end,
	},
		nil
end

function Module:Init()
	network = Networker.server.new("Announcement", Module :: any, {})
	AdminServerService:RegisterAction("Announce", plan)
end

function Module:Start()
	task.spawn(function()
		-- Errors when messaging is down; this server then misses global ones.
		const ok, problem = pcall(function()
			MessagingService:SubscribeAsync(TOPIC, function(message: any)
				const data = message.Data
				announce(data.Text, data.Seconds, data.Name, data.UserId)
			end)
		end)
		if not ok then
			warn(`Global announcements are off here: {problem}`)
		end
	end)
end

return Module
