--!strict

--[[
	A Studio-only button that gives the player ten random brainrots.
]]

const RunService = game:GetService("RunService")

const Networker = require("@game/ReplicatedStorage/Packages/Networker")
const Vide = require("@game/ReplicatedStorage/Packages/vide")

const InterfaceClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/InterfaceClientService"
)

const create = Vide.create

local Module = {}

function Module:Start()
	if not RunService:IsStudio() then
		return
	end
	const network = Networker.client.new("InventoryTest", Module :: any)
	InterfaceClientService:MountScreen(function()
		return create("ScreenGui")({
			Name = "InventoryTest",
			DisplayOrder = 100,

			create("TextButton")({
				AnchorPoint = Vector2.new(0, 1),
				BackgroundColor3 = Color3.fromRGB(150, 60, 200),
				FontFace = Font.fromName("Montserrat", Enum.FontWeight.Bold),
				-- Just above the Index test button.
				Position = UDim2.new(0, 12, 1, -54),
				Size = UDim2.fromOffset(140, 36),
				Text = "TEST: Give 10",
				TextColor3 = Color3.new(1, 1, 1),
				TextSize = 13,
				Activated = function()
					network:fire("RequestRandom")
				end,

				create("UICorner")({}),
			}),
		})
	end)
end

return Module
