--!strict

--[[
	Bans through Roblox's own ban system, which also keeps banned players out
	of every server. Roblox has no way for a game to list its bans, so each one
	made here is also kept in a data store for the admin's list.
]]

const DataStoreService = game:GetService("DataStoreService")
const Players = game:GetService("Players")

const AdminServerService = require("../SystemPackage/AdminServerService")

const AdminConfig = require("./AdminConfig")
const AdminPlayers = require("./AdminPlayers")

const STORE_NAME = "AdminBans"
-- shortcut: one key holds every ban, about 20,000 of them. Split it by user id
-- if the list ever gets near that.
const STORE_KEY = "Bans"
const DAY = 24 * 60 * 60
const PERMANENT = -1
const MAX_LISTED = 100

-- EndsAt is an os.time, or PERMANENT.
type Ban = { Name: string, Reason: string, BannedBy: string, BannedAt: number, EndsAt: number }

local Module = {}

-- Adds the user's ban to the list, or takes it off with nil. Expired ones go
-- at the same time. Returns false if it could not be saved.
local function saveAsync(userId: number, ban: Ban?): boolean
	-- Errors when data stores are down.
	const ok, problem = pcall(function()
		DataStoreService:GetDataStore(STORE_NAME):UpdateAsync(STORE_KEY, function(saved: any)
			const bans = {}
			for key, other in saved or {} do
				if other.EndsAt == PERMANENT or other.EndsAt > os.time() then
					bans[key] = other
				end
			end
			bans[tostring(userId)] = ban :: any
			return bans
		end)
	end)
	if not ok then
		warn(`The ban list could not be saved: {problem}`)
	end
	return ok
end

-- Payload: UserId or Username, Days (missing for a permanent ban), Reason,
-- which the player sees.
local function planBan(
	admin: Player,
	payload: { [any]: unknown }
): (AdminServerService.Plan?, string?)
	const days, reason = payload.Days, payload.Reason
	if
		days ~= nil
		and (
			typeof(days) ~= "number"
			or days % 1 ~= 0
			or not (days >= 1 and days <= AdminConfig.MaxBanDays)
		)
	then
		return nil, `Use 1 to {AdminConfig.MaxBanDays} days`
	end
	const length = if typeof(reason) == "string" then utf8.len(reason) else nil
	if not length or length < 1 or length > AdminConfig.MaxBanReasonLength then
		return nil, `Write a reason of 1 to {AdminConfig.MaxBanReasonLength} characters`
	end
	const target, problem = AdminPlayers.findAsync(payload)
	if not target then
		return nil, problem
	elseif AdminServerService:IsAdmin(target.UserId) then
		return nil, "Admins can't be banned"
	end

	const shownReason = reason :: string
	const duration = if typeof(days) == "number" then days * DAY else PERMANENT
	const howLong = if duration == PERMANENT then "for good" else `for {days} day(s)`
	return {
		Detail = `Ban {target.Name} ({target.UserId}) {howLong}: {shownReason}`,
		NeedsConfirm = true,
		RunAsync = function(): (boolean, string)
			-- Errors when Roblox refuses the ban, as it does in Studio.
			const ok, banProblem = pcall(function()
				Players:BanAsync({
					UserIds = { target.UserId },
					Duration = duration,
					DisplayReason = shownReason,
					PrivateReason = `By {admin.Name} ({admin.UserId}): {shownReason}`,
					ExcludeAltAccounts = false,
					ApplyToUniverse = true,
				})
			end)
			if not ok then
				warn(`Ban failed: {banProblem}`)
				return false, "Roblox refused the ban. Try again"
			end
			const now = os.time()
			const isListed = saveAsync(target.UserId, {
				Name = target.Name,
				Reason = shownReason,
				BannedBy = admin.Name,
				BannedAt = now,
				EndsAt = if duration == PERMANENT then PERMANENT else now + duration,
			})
			return true,
				if isListed
					then `{target.Name} is banned`
					else `{target.Name} is banned, but is missing from the ban list. Unban by username`
		end,
	},
		nil
end

-- Payload: UserId or Username. Works for bans missing from the list too.
local function planUnban(
	_admin: Player,
	payload: { [any]: unknown }
): (AdminServerService.Plan?, string?)
	const target, problem = AdminPlayers.findAsync(payload)
	if not target then
		return nil, problem
	end
	return {
		Detail = `Unban {target.Name} ({target.UserId})`,
		NeedsConfirm = true,
		RunAsync = function(): (boolean, string)
			-- Errors when Roblox refuses it, as it does in Studio.
			const ok, unbanProblem = pcall(function()
				Players:UnbanAsync({ UserIds = { target.UserId }, ApplyToUniverse = true })
			end)
			if not ok then
				warn(`Unban failed: {unbanProblem}`)
				return false, "Roblox refused the unban. Try again"
			end
			return true,
				if saveAsync(target.UserId, nil)
					then `{target.Name} is unbanned`
					else `{target.Name} is unbanned, but still shows in the ban list`
		end,
	},
		nil
end

function Module:Init()
	AdminServerService:RegisterAction("Ban", planBan)
	AdminServerService:RegisterAction("Unban", planUnban)
	-- Running bans whose username or user id contains Query, newest first. nil
	-- when the list can't be read.
	AdminServerService:RegisterView("Bans", function(_admin, payload)
		const query = if typeof(payload.Query) == "string" then string.lower(payload.Query) else ""
		-- Errors when data stores are down.
		const ok, saved = pcall(function()
			return DataStoreService:GetDataStore(STORE_NAME):GetAsync(STORE_KEY)
		end)
		if not ok then
			return nil
		end
		const found = {}
		for key, ban in (saved or {}) :: { [string]: Ban } do
			const isRunning = ban.EndsAt == PERMANENT or ban.EndsAt > os.time()
			if isRunning and string.find(`{string.lower(ban.Name)} {key}`, query, 1, true) then
				const row: any = table.clone(ban)
				row.UserId = tonumber(key)
				table.insert(found, row)
			end
		end
		table.sort(found, function(first, second)
			return first.BannedAt > second.BannedAt
		end)
		return table.move(found, 1, math.min(#found, MAX_LISTED), 1, {})
	end)
end

return Module
