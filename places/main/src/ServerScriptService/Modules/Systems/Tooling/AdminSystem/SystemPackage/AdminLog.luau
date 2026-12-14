--!strict

--[[
	The record of every admin action: who, what and when. One data store key
	per day holds that day's entries, oldest first.
]]

const DataStoreService = game:GetService("DataStoreService")

const STORE_NAME = "AdminLog"
const ATTEMPTS = 3
const RETRY_SECONDS = 2

export type Entry = {
	-- os.time of the action.
	At: number,
	AdminId: number,
	AdminName: string,
	Action: string,
	Detail: string,
	Server: string,
}

local Module = {}

--[[
	Saves an entry. Returns false if Roblox's data stores could not take it.
	Yields.
]]
function Module.writeAsync(admin: Player, action: string, detail: string): boolean
	const now = os.time()
	const entry: Entry = {
		At = now,
		AdminId = admin.UserId,
		AdminName = admin.Name,
		Action = action,
		Detail = detail,
		Server = game.JobId,
	}
	print(`[Admin] {entry.AdminName} ({entry.AdminId}) {action}: {detail}`)
	const day = os.date("!%Y-%m-%d", now) :: string
	for attempt = 1, ATTEMPTS do
		-- Errors when data stores are down or throttled.
		const ok = pcall(function()
			DataStoreService:GetDataStore(STORE_NAME):UpdateAsync(day, function(entries: any)
				const all = entries or {}
				table.insert(all, entry)
				return all
			end)
		end)
		if ok then
			return true
		elseif attempt < ATTEMPTS then
			task.wait(RETRY_SECONDS)
		end
	end
	return false
end

return Module
