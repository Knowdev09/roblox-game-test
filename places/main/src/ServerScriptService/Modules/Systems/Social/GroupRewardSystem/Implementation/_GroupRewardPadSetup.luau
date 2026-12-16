--!strict

--[[
	The gift box on the map: stepping on its pad opens the group reward
	popup. A player who hasn't claimed it hears about it once, soon after
	joining.
]]

const Players = game:GetService("Players")

const DataClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataClientService"
)
const InterfaceClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/InterfaceClientService"
)

const PAD_NAME = "GroupRewardPad"
const WINDOW_NAME = "GroupReward"
-- Seconds between openings, so standing on the pad doesn't reopen it.
const REOPEN_SECONDS = 4
-- Seconds after the loading screen before the reminder.
const REMINDER_DELAY = 45

local lastOpened = -math.huge
const watched: { [BasePart]: true } = {}

local function onPadTouched(hit: BasePart)
	const character = Players.LocalPlayer.Character
	if not character or not hit:IsDescendantOf(character) then
		return
	end
	if os.clock() - lastOpened < REOPEN_SECONDS or InterfaceClientService:GetOpenWindow() then
		return
	end
	lastOpened = os.clock()
	InterfaceClientService:OpenWindow(WINDOW_NAME)
end

-- The map streams in, so pads are found as they arrive.
local function watch(instance: Instance)
	if instance.Name ~= PAD_NAME or not instance:IsA("BasePart") or watched[instance] then
		return
	end
	watched[instance] = true
	instance.Touched:Connect(onPadTouched)
	instance.Destroying:Connect(function()
		watched[instance] = nil
	end)
end

local Module = {}

function Module:Start()
	for _, descendant in workspace:GetDescendants() do
		watch(descendant)
	end
	workspace.DescendantAdded:Connect(watch)

	task.spawn(function()
		const data = DataClientService:WaitForDataAsync()
		InterfaceClientService:WaitForLoadingAsync()
		task.wait(REMINDER_DELAY)
		if not data.GroupRewardClaimed() then
			InterfaceClientService:Notify(
				"Info",
				"Join the group and like the game, then claim free cash at the gift box!"
			)
		end
	end)
end

return Module
