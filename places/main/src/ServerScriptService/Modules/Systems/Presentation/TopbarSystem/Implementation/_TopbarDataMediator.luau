--!strict

const DataClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataClientService"
)
const TopbarClientService = require("../SystemPackage/TopbarClientService")

const COINS_ICON_NAME = "Coins"

local Module = {}

function Module:Start()
	const coinsIcon = TopbarClientService:CreateIcon(COINS_ICON_NAME)
	coinsIcon:setLabel("Coins: ...")
	-- A display, not a button.
	coinsIcon:lock()

	task.spawn(function()
		const data = DataClientService:WaitForDataAsync()

		local function showCoins(coins: number)
			coinsIcon:setLabel(`Coins: {coins}`)
		end

		showCoins(data.Coins())
		data.Coins.Changed(showCoins)
	end)
end

return Module
