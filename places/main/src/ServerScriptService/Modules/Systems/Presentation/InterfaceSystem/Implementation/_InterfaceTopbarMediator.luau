--!strict

const UserInputService = game:GetService("UserInputService")

const Signal = require("@game/ReplicatedStorage/Packages/Signal")
const Vide = require("@game/ReplicatedStorage/Packages/vide")

const AdminClientService = require(
	"@game/ServerScriptService/Modules/Systems/Tooling/AdminSystem/SystemPackage/AdminClientService"
)
const TitleClientService = require(
	"@game/ServerScriptService/Modules/Systems/Social/TitleSystem/SystemPackage/TitleClientService"
)
const TopbarClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/TopbarSystem/SystemPackage/TopbarClientService"
)

const InterfaceClientService = require("../SystemPackage/InterfaceClientService")
const InterfaceLayout = require("../SystemPackage/InterfaceLayout")
const AdminWindow = require("./AdminWindow")
const InterfaceScreens = require("./InterfaceScreens")
const InterfaceWindowBindings = require("./InterfaceWindowBindings")
const PlayerList = require("./PlayerList")

const DailyRewardsLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/DailyRewards")
const SettingsLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Settings")
const TitlesLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Titles")

-- Top bar buttons (HUD design): each opens the window of the same name and
-- shows that window's header icon.
-- HasNews shows the "!" badge on the button.
const TOPBAR_WINDOWS: { TopbarWindow } = {
	{ Name = "Settings", Caption = "Settings", Layout = SettingsLayout :: any },
	{
		Name = "DailyRewards",
		Caption = "Daily Rewards",
		Layout = DailyRewardsLayout :: any,
		HasNews = InterfaceWindowBindings.hasDailyReward,
	},
	{
		Name = "Titles",
		Caption = "Titles",
		Layout = TitlesLayout :: any,
		HasNews = InterfaceWindowBindings.hasNewTitle,
	},
}
-- The badge made for small sizes; the HUD's has detail that blurs here.
const BADGE_IMAGE = "rbxassetid://94068073369355"
const BADGE_SIZE = 22
-- From the design: centered at (1, -4, 0, 6) on the icon.
const BADGE_POSITION = UDim2.new(1, -4 - BADGE_SIZE / 2, 0, 6 - BADGE_SIZE / 2)

type TopbarWindow = {
	Name: string,
	Caption: string,
	Layout: InterfaceLayout.Node,
	HasNews: (() -> boolean)?,
}

local Module = {}

-- TopbarPlus clears a notice when its icon is deselected unless it gets
-- another signal. This one never fires: the badge follows HasNews.
const neverClear = Signal.new()

--[[
	Shows our badge while hasNews(), in place of TopbarPlus's white notice
	bubble. Call it inside a vide scope.
]]
local function showBadge(icon: any, hasNews: () -> boolean)
	icon:modifyTheme({
		{ "Notice", "Position", BADGE_POSITION },
		{ "Notice", "Size", UDim2.fromOffset(BADGE_SIZE, BADGE_SIZE) },
		{ "Notice", "BackgroundTransparency", 1 },
		{ "NoticeLabel", "Visible", false },
	} :: { { any } })
	local isStyled = false
	-- Cached: the daily reward's countdown checks again every second.
	const isShown = Vide.derive(hasNews)
	Vide.effect(function()
		icon:clearNotices()
		if not isShown() then
			return
		end
		icon:notify(neverClear)
		if not isStyled then
			isStyled = true
			const notice = icon.notice
			notice:FindFirstChildOfClass("UIStroke").Enabled = false
			const image = Instance.new("ImageLabel")
			image.Name = "Badge"
			image.BackgroundTransparency = 1
			image.Image = BADGE_IMAGE
			image.Size = UDim2.fromScale(1, 1)
			image.ZIndex = notice.ZIndex
			image.Parent = notice
		end
	end)
end

-- An icon that shows a design's header icon and runs onPressed.
local function createIcon(
	name: string,
	caption: string,
	order: number,
	iconNode: InterfaceLayout.Node?,
	onPressed: () -> ()
): any
	assert(iconNode, "A topbar icon's design needs a header icon")
	const properties = iconNode.Properties

	const icon = TopbarClientService:CreateIcon(name)
	icon:setImage(properties.Image)
	icon:setCaption(caption)
	icon:setOrder(order)
	-- The icon's image is one cell of the window's texture atlas.
	icon:modifyTheme({
		{ "IconImage", "ImageRectOffset", properties.ImageRectOffset or Vector2.zero },
		{ "IconImage", "ImageRectSize", properties.ImageRectSize },
	})
	icon:oneClick()
	icon.selected:Connect(onPressed)
	return icon
end

local function addIcon(order: number, window: TopbarWindow)
	const icon = createIcon(
		window.Name,
		window.Caption,
		order,
		InterfaceLayout.find(window.Layout, `{window.Name}/Window/Icon`),
		function()
			InterfaceClientService:ToggleWindow(window.Name)
		end
	)
	const hasNews = window.HasNews
	if hasNews then
		-- The icon lasts the whole session, so the scope is never destroyed.
		Vide.root(function()
			showBadge(icon, hasNews)
		end)
	end
end

-- Builds the admin panel and its icon, for admins only. Hiding them protects
-- nothing: the server checks every request itself.
local function addAdminPanelAsync()
	const limits: AdminWindow.Limits? = AdminClientService:ViewAsync("Access", {})
	if not limits then
		return
	end
	InterfaceClientService:MountScreen(function()
		return InterfaceScreens.admin(AdminWindow.Layout, AdminWindow.bindings(limits))
	end)
	InterfaceClientService:MountScreen(function()
		return InterfaceScreens.imageWarmup(InterfaceScreens.imagesOf({ AdminWindow.Layout }))
	end)
	addIcon(
		#TOPBAR_WINDOWS + 2,
		{ Name = "Admin", Caption = "Admin Panel", Layout = AdminWindow.Layout }
	)
end

function Module:Start()
	for order, window in TOPBAR_WINDOWS do
		addIcon(order, window)
	end
	-- On the right, above the list it opens.
	createIcon(
		"PlayerList",
		"Players",
		#TOPBAR_WINDOWS + 1,
		InterfaceLayout.find(PlayerList.Layout, "Players/Header/Icon"),
		PlayerList.toggle
	):setRight()
	-- Roblox's own key for its list.
	UserInputService.InputBegan:Connect(function(input: InputObject, isHandled: boolean)
		if input.KeyCode == Enum.KeyCode.Tab and not isHandled then
			PlayerList.toggle()
		end
	end)
	task.spawn(addAdminPanelAsync)

	const isTitlesOpen = InterfaceClientService:IsWindowOpen("Titles")
	Vide.root(function()
		Vide.effect(function()
			if isTitlesOpen() and InterfaceWindowBindings.hasNewTitle() then
				TitleClientService:MarkSeen()
			end
		end)
	end)
end

return Module
