--!strict

--[[
	A Studio-only button that unlocks every brainrot in the Index, or empties
	the Index again when all are unlocked.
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
	const network = Networker.client.new("IndexTest", Module :: any)
	InterfaceClientService:MountScreen(function()
		return create("ScreenGui")({
			Name = "IndexTest",
			DisplayOrder = 100,

			create("TextButton")({
				AnchorPoint = Vector2.new(0, 1),
				BackgroundColor3 = Color3.fromRGB(150, 60, 200),
				FontFace = Font.fromName("Montserrat", Enum.FontWeight.Bold),
				Position = UDim2.new(0, 12, 1, -12),
				Size = UDim2.fromOffset(170, 36),
				Text = "TEST: Unlock / reset all",
				TextColor3 = Color3.new(1, 1, 1),
				TextSize = 13,
				Activated = function()
					const hasUnlocked = network:fetch("RequestToggleAll") == true
					InterfaceClientService:Notify(
						"Info",
						if hasUnlocked then "Unlocked every brainrot" else "Index reset"
					)
				end,

				create("UICorner")({}),
			}),
		})
	end)
end

return Module
