--!strict

--[[
	Shows each player every luck source and its multiplier through a player
	attribute the HUD reads. A per-floor source (managers) shows its best floor.
]]

const HttpService = game:GetService("HttpService")
const Players = game:GetService("Players")

const FactoryServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FactorySystem/SystemPackage/FactoryServerService"
)

const FloorBonusServerService = require("../SystemPackage/FloorBonusServerService")
const REFRESH_SECONDS = 1
const BREAKDOWN_ATTRIBUTE = "LuckBreakdown"

local Module = {}

local function refresh(player: Player)
	local breakdown = {}
	for floor = FactoryServerService.FirstFloor, FactoryServerService:GetOpenFloors(player) do
		for name, multiplier in FloorBonusServerService:GetBreakdown(player, floor, "Luck") do
			breakdown[name] = math.max(breakdown[name] or 1, multiplier)
		end
	end
	-- Before the factory is built, still list every source.
	if next(breakdown) == nil then
		breakdown =
			FloorBonusServerService:GetBreakdown(player, FactoryServerService.FirstFloor, "Luck")
	end
	const encoded = HttpService:JSONEncode(breakdown)
	if player:GetAttribute(BREAKDOWN_ATTRIBUTE) ~= encoded then
		player:SetAttribute(BREAKDOWN_ATTRIBUTE, encoded)
	end
end

function Module:Start()
	task.spawn(function()
		while true do
			for _, player in Players:GetPlayers() do
				refresh(player)
			end
			task.wait(REFRESH_SECONDS)
		end
	end)
end

return Module
