--!strict

--[[
	Fills the map's leaderboard boards from the server's top lists. Each board
	is a model named after its stat ("CashBoard" shows "Cash") holding a
	SurfaceGui named Leaderboard with rows Row1, Row2, ... in Board/List.
]]

const Players = game:GetService("Players")

const InterfaceFormat = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/InterfaceFormat"
)

const LeaderboardClientService = require("../SystemPackage/LeaderboardClientService")

const BOARD_SUFFIX = "Board"
const EMPTY_NAME = "---"

local Module = {}

const names: { [number]: string } = {}
const avatars: { [number]: string } = {}

local function formatValue(statKey: string, value: number): string
	if statKey == "Cash" then
		return InterfaceFormat.formatCash(value)
	elseif statKey == "TimePlayed" then
		const hours = value // 3600
		return if hours > 0 then `{hours}h {value % 3600 // 60}m` else `{value // 60}m`
	end
	return tostring(value)
end

-- Both lookups reach Roblox's web API, which can fail; the row then keeps
-- the user id and a blank picture until the next refresh.
local function getNameAsync(userId: number): string
	if not names[userId] then
		const ok, name = pcall(function()
			return Players:GetNameFromUserIdAsync(userId)
		end)
		if ok then
			names[userId] = name
		end
	end
	return names[userId] or tostring(userId)
end

local function getAvatarAsync(userId: number): string
	if not avatars[userId] then
		const ok, image = pcall(function()
			return (
				Players:GetUserThumbnailAsync(
					userId,
					Enum.ThumbnailType.HeadShot,
					Enum.ThumbnailSize.Size100x100
				)
			)
		end)
		if ok then
			avatars[userId] = image
		end
	end
	return avatars[userId] or ""
end

local function fillBoardAsync(gui: SurfaceGui, statKey: string)
	const list = gui:FindFirstChild("Board") and (gui :: any).Board:FindFirstChild("List")
	if not list then
		return
	end
	const entries = LeaderboardClientService:GetTop(statKey)
	for _, row in list:GetChildren() do
		const rank = tonumber(string.match(row.Name, "^Row(%d+)$"))
		const background = rank and row:FindFirstChild("Background")
		if not rank or not background then
			continue
		end
		const entry = entries[rank]
		const nameLabel = background:FindFirstChild("PlayerName") :: TextLabel?
		const valueLabel = background:FindFirstChild("Value") :: TextLabel?
		const avatar = background:FindFirstChild("Avatar") :: ImageLabel?
		if nameLabel then
			nameLabel.Text = if entry then getNameAsync(entry.UserId) else EMPTY_NAME
		end
		if valueLabel then
			valueLabel.Text = if entry then formatValue(statKey, entry.Value) else ""
		end
		if avatar then
			avatar.Image = if entry then getAvatarAsync(entry.UserId) else ""
		end
	end
end

local function tryFillAsync(instance: Instance)
	if not instance:IsA("SurfaceGui") or instance.Name ~= "Leaderboard" then
		return
	end
	const board = instance:FindFirstAncestorWhichIsA("Model")
	const statKey = board and string.match(board.Name, `^(.+){BOARD_SUFFIX}$`)
	if statKey then
		fillBoardAsync(instance, statKey)
	end
end

local function refreshAsync()
	for _, instance in workspace:GetDescendants() do
		tryFillAsync(instance)
	end
end

function Module:Start()
	LeaderboardClientService.Changed:Connect(function()
		task.spawn(refreshAsync)
	end)
	-- With streaming on, a board can arrive after the lists do.
	workspace.DescendantAdded:Connect(function(instance)
		if instance:IsA("SurfaceGui") then
			-- Deferred, so the board's rows have arrived too.
			task.defer(tryFillAsync, instance)
		end
	end)
	task.spawn(refreshAsync)
end

return Module
