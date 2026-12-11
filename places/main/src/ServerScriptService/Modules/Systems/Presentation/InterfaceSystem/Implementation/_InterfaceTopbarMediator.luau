--!strict

const TopbarClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/TopbarSystem/SystemPackage/TopbarClientService"
)

const InterfaceClientService = require("../SystemPackage/InterfaceClientService")
const InterfaceLayout = require("../SystemPackage/InterfaceLayout")

const DailyRewardsLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/DailyRewards")
const SettingsLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Settings")
const TitlesLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Titles")

-- Top bar buttons (HUD design): each opens the window of the same name and
-- shows that window's header icon.
const TOPBAR_WINDOWS = {
	{ Name = "Settings", Caption = "Settings", Layout = SettingsLayout :: any },
	{ Name = "DailyRewards", Caption = "Daily Rewards", Layout = DailyRewardsLayout :: any },
	{ Name = "Titles", Caption = "Titles", Layout = TitlesLayout :: any },
}

local Module = {}

function Module:Start()
	for order, window in TOPBAR_WINDOWS do
		const iconNode = InterfaceLayout.find(window.Layout, `{window.Name}/Window/Icon`)
		assert(iconNode, "A topbar window's design needs a header icon")
		const properties = iconNode.Properties

		const icon = TopbarClientService:CreateIcon(window.Name)
		icon:setImage(properties.Image)
		icon:setCaption(window.Caption)
		icon:setOrder(order)
		-- The icon's image is one cell of the window's texture atlas.
		icon:modifyTheme({
			{ "IconImage", "ImageRectOffset", properties.ImageRectOffset or Vector2.zero },
			{ "IconImage", "ImageRectSize", properties.ImageRectSize },
		})
		icon:oneClick()
		icon.selected:Connect(function()
			InterfaceClientService:ToggleWindow(window.Name)
		end)
	end
end

return Module
