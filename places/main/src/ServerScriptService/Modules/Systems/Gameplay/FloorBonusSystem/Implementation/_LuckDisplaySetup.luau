--!strict

--[[
	Shows each player the luck that applies on every floor, and where it comes
	from, through player attributes the HUD reads. Per-floor bonuses (managers)
	are left out.
]]

const HttpService = game:GetService("HttpService")
const Players = game:GetService("Players")

const FloorBonusServerService = require("../SystemPackage/FloorBonusServerService")

-- Not a real floor, so only bonuses that apply on every floor count.
const ANY_FLOOR = 0
const REFRESH_SECONDS = 1
const BREAKDOWN_ATTRIBUTE = "LuckBreakdown"

local Module = {}

local function refresh(player: Player)
	const breakdown = FloorBonusServerService:GetBreakdown(player, ANY_FLOOR, "Luck")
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
