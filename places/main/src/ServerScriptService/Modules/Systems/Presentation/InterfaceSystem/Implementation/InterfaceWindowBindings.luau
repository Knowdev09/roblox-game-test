--!strict

--[[
	Fills the windows with the player's data and wires their buttons to the
	game systems. The windows show the design's sample contents until
	connect() hands over the player's data.
]]

const AvatarEditorService = game:GetService("AvatarEditorService")
const Players = game:GetService("Players")
const PolicyService = game:GetService("PolicyService")
const TweenService = game:GetService("TweenService")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const BoostClientService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/BoostSystem/SystemPackage/BoostClientService"
)
const CodesClientService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/CodesSystem/SystemPackage/CodesClientService"
)
const DailyRewardClientService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/DailyRewardSystem/SystemPackage/DailyRewardClientService"
)
const GroupRewardClientService = require(
	"@game/ServerScriptService/Modules/Systems/Social/GroupRewardSystem/SystemPackage/GroupRewardClientService"
)
const MarketplaceClientService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MarketplaceSystem/SystemPackage/MarketplaceClientService"
)
const OfflineEarningsClientService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/OfflineEarningsSystem/SystemPackage/OfflineEarningsClientService"
)
const IndexClientService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/IndexSystem/SystemPackage/IndexClientService"
)
const LevelSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/LevelSystem/SystemPackage/LevelSharedService"
)
const RebirthClientService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/RebirthSystem/SystemPackage/RebirthClientService"
)
const SettingsClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/SettingsSystem/SystemPackage/SettingsClientService"
)
const TitleClientService = require(
	"@game/ServerScriptService/Modules/Systems/Social/TitleSystem/SystemPackage/TitleClientService"
)

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")

const GiftPickerLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/GiftPicker")
const IndexLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Index")
const ShopLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Shop")
const ShopStarterPackOwnedLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/ShopStarterPackOwned")

const IndexConfig = require(
	"@game/ServerScriptService/Modules/Systems/Progression/IndexSystem/Implementation/IndexConfig"
)
const MarketplaceConfig = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MarketplaceSystem/Implementation/MarketplaceConfig"
)
const cashBundleAmount = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MarketplaceSystem/Implementation/cashBundleAmount"
)

const InterfaceClientService = require("../SystemPackage/InterfaceClientService")
const InterfaceFormat = require("../SystemPackage/InterfaceFormat")
const InterfaceLayout = require("../SystemPackage/InterfaceLayout")
const EditProfileWindow = require("./EditProfileWindow")
const FloorManagerWindow = require("./FloorManagerWindow")
const ProfileWindow = require("./ProfileWindow")
const FloorsWindow = require("./FloorsWindow")
const InterfaceParts = require("./InterfaceParts")
const MachineWindows = require("./MachineWindows")

const DailyRewardSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/DailyRewardSystem/SystemPackage/DailyRewardSharedService"
)
const OfflineEarningsSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/OfflineEarningsSystem/SystemPackage/OfflineEarningsSharedService"
)
const ManagerSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ManagerSystem/SystemPackage/ManagerSharedService"
)
const RebirthBrainrots = require(
	"@game/ServerScriptService/Modules/Systems/Progression/RebirthSystem/Implementation/RebirthBrainrots"
)
const RebirthConfig = require(
	"@game/ServerScriptService/Modules/Systems/Progression/RebirthSystem/Implementation/RebirthConfig"
)
const RebirthSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/RebirthSystem/SystemPackage/RebirthSharedService"
)
const RewardTypes =
	require("@game/ServerScriptService/Modules/Systems/Core/RewardSystem/SystemPackage/RewardTypes")
const TitleSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Social/TitleSystem/SystemPackage/TitleSharedService"
)

const RARITY_COLORS = InterfaceParts.RarityColors
const MYTHIC_GRADIENT = InterfaceParts.MythicGradient
const grayWhen = InterfaceParts.grayWhen
const nodeAt = InterfaceParts.nodeAt

const action = Vide.action
const changed = Vide.changed
const cleanup = Vide.cleanup
const create = Vide.create
const derive = Vide.derive
const source = Vide.source
const values = Vide.values

-- Data fields the windows show, mirrored into sources by connect().
const MIRRORED_FIELDS = {
	"Coins",
	"Rebirths",
	"TotalEarned",
	"DailyReward",
	"GroupRewardClaimed",
	"OfflineEarnings",
	"Settings",
	"Titles",
	"Potions",
	"Index",
	"Inventory",
	"Managers",
	"BestIncome",
	"Factory",
	"LastSpin",
	"Level",
	"StarterPackBought",
}
const SETTING_KEYS = { "Music", "SoundEffects", "LowGraphics", "HideOtherPlots", "Notifications" }
-- Roblox fonts draw this private-use character as the Robux symbol.
const ROBUX = utf8.char(0xE002)
-- Every title row shows Title1's background: the export drew each row from
-- its own atlas cut, which differ, cut Title5's short (Bugs #11), and drew
-- none for Masters (6) and VIP (7).
const COPIED_TITLE_ROWS = { 2, 3, 4, 5, 6, 7 }
const POTION_DOSE_MINUTES = MarketplaceConfig.PotionDoseSeconds // 60
-- Packs in each bundle of the Manager Pack card.
const PACK_BUNDLES = { 1, 3, 5 }
const DAILY_DAYS = 7
const ERROR_COLOR = Color3.fromRGB(255, 95, 95)
const CODES_CARD_WIDTH = 592
-- The Gift Picker's search box in the Global tab, from the Figma design.
const GLOBAL_SEARCH_WIDTH = 324
-- Covers the near-black picture box of the Index card art, which would hide
-- the pictures' black stroke and the silhouettes.
const INDEX_PLATE_COLOR = Color3.fromRGB(98, 108, 128)
const INDEX_PLATE_POSITION = UDim2.fromOffset(11, 11)
const INDEX_PLATE_SIZE = UDim2.fromOffset(114, 106)
-- Keeps long names off the card's border.
const INDEX_NAME_INSET = 6
-- Names longer than this use the design's smaller name text.
const LONG_NAME_LENGTH = 12
-- Lets the window finish opening, so the scroll is seen and measures right.
const SCROLL_DELAY = 0.3
const SCROLL_TWEEN = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

const CODE_MESSAGES = {
	Redeemed = "Code redeemed!",
	Invalid = "That code doesn't exist",
	AlreadyRedeemed = "You already used that code",
	Expired = "That code has expired",
	TryAgain = "Slow down, try again",
}
-- Shown in the Gift Picker's Global tab while it has nobody to list.
const FIND_HINTS: { [string]: string } = {
	Idle = "Type a username and press Find",
	Searching = "Searching...",
	Self = "That's you! Find a friend instead",
	NotFound = "Nobody on Roblox has that username",
	TryAgain = "Couldn't search right now, try again",
}
const GIFT_ERRORS: { [string]: string } = {
	Self = "You can't send a gift to yourself",
	NotFound = "Couldn't find that player anymore",
	TryAgain = "Couldn't start the gift, try again",
}
const GROUP_MESSAGES = {
	Claimed = "Reward claimed!",
	NotInGroup = "Join the group first, then claim",
	AlreadyClaimed = "You already claimed this",
	TryAgain = "Slow down, try again",
}

type Bindings = InterfaceLayout.Bindings
type Node = InterfaceLayout.Node
type Reward = RewardTypes.Reward
type Requirement = TitleSharedService.Requirement

local Module = {}

-- The rebirth animation to play now, or nil.
Module.RebirthPlay = source(nil :: { From: number, To: number }?)

-- The player's data, by field, once loaded. nil until then.
const fields: { [string]: Vide.Source<any> } = {}
for _, field in MIRRORED_FIELDS do
	fields[field] = source(nil :: any)
end
-- os.time, ticking every second, for countdowns.
const now = source(os.time())
-- Robux prices by "Pass:Key" or "Product:Key", filled in by connect().
const prices = source({} :: { [string]: number })
-- Passes this player owns (bought, gifted or in a bundle), kept by connect().
const ownedPasses = source({} :: { [string]: boolean })
-- The gift product the gift picker sells.
const giftProduct = source("GiftVIP")
-- Roblox forbids selling random items to some players. True until connect()
-- learns that this player may buy them.
const arePacksBlocked = source(true)

const PRICED_PASSES = { "VIP", "DoubleCash", "DoubleLuck", "Steal", "Masters" }
const PRICED_PRODUCTS = {
	"CashPotion15",
	"CashPotion30",
	"LuckPotion15",
	"LuckPotion30",
	"Cash5",
	"Cash30",
	"Cash120",
	"StarterPack",
	"OfflineEarnings2x",
	"GiftVIP",
	"GiftDoubleCash",
	"GiftDoubleLuck",
	"GiftMasters",
	"GiftSteal",
	"ManagerPack1",
	"ManagerPack3",
	"ManagerPack5",
	"GiftManagerPack1",
	"GiftManagerPack3",
	"GiftManagerPack5",
	"GiftCash5",
	"GiftCash30",
	"GiftCash120",
	"SpinAgain",
	"MysteryCapsule",
}
-- Where each pass's card sits in the Shop design, for the gift picker's
-- header.
const PASS_CARDS: { [string]: string } = {
	VIP = "Shop/Window/List/BundleRow/VIP/Background",
	Masters = "Shop/Window/List/BundleRow/Masters/Background",
	DoubleCash = "Shop/Window/List/PassRow1/DoubleCash/Background",
	DoubleLuck = "Shop/Window/List/PassRow1/DoubleLuck/Background",
	Steal = "Shop/Window/List/PassRow2/Steal/Background",
}
const PACK_CARD = "Shop/Window/List/PackRow/ManagerPack/Background"

local function field(name: string): any
	return fields[name]()
end

local function isStarterPackBought(): boolean
	return field("StarterPackBought") == true
end

local function notify(kind: "Success" | "Error" | "Info", text: string)
	InterfaceClientService:Notify(kind, text)
end

-- A price label's text: the Robux price once known, "..." until then.
local function priceText(kind: "Pass" | "Product", key: string): () -> string
	return function()
		const price = prices()[`{kind}:{key}`]
		return if price then `{ROBUX} {price}` else "..."
	end
end

MachineWindows.configure({
	Coins = function()
		return field("Coins") or 0
	end,
	Rebirths = function()
		return field("Rebirths") or 0
	end,
	LastSpin = function()
		return field("LastSpin") or 0
	end,
	Now = now,
	IsBlocked = arePacksBlocked,
	Price = function(product: string): string
		return priceText("Product", product)()
	end,
})

--[[
	A button label's box across the whole button width, keeping the design's
	height: the design sets it over the button's face, above the dark bottom
	lip, so the text centers on the face. As scale of the holder's height, so
	it holds when the holder is resized.
]]
local function faceBox(layout: Node, holderPath: string): { Position: UDim2, Size: UDim2 }
	const holderHeight = (nodeAt(layout, holderPath).Properties.Size :: UDim2).Y.Offset
	const label = nodeAt(layout, `{holderPath}/Button/Label`).Properties
	return {
		Position = UDim2.fromScale(0, (label.Position :: UDim2).Y.Offset / holderHeight),
		Size = UDim2.fromScale(1, (label.Size :: UDim2).Y.Offset / holderHeight),
	}
end

--[[
	Binds a Robux buy button's label to text. The price carries the Robux
	character, so the design's Robux icon is hidden and the label spans the
	button.
]]
local function bindRobuxButton(
	bindings: Bindings,
	layout: Node,
	buttonPath: string,
	text: () -> string
)
	if InterfaceLayout.find(layout, `{buttonPath}/Icon`) then
		bindings[`{buttonPath}/Icon`] = { Visible = false }
	end
	const box = faceBox(layout, (string.gsub(buttonPath, "/Button$", "")))
	bindings[`{buttonPath}/Label`] = {
		Position = box.Position,
		Size = box.Size,
		Text = text,
	}
end

local function formatDuration(seconds: number): string
	const hours = seconds // 3600
	const minutes = seconds % 3600 // 60
	return string.format("%02d:%02d:%02d", hours, minutes, seconds % 60)
end

local function formatReward(reward: Reward): string
	if reward.Kind == "Cash" then
		return InterfaceFormat.formatCash(reward.Amount)
	elseif reward.Kind == "Boost" then
		return `{reward.Amount // 60}m 2x {reward.Key}`
	elseif reward.Kind == "Brainrot" then
		const entry = BrainrotCatalog.getEntry(reward.Key or "")
		return if entry then `{entry.Mutation} {entry.Name}` else "Brainrot"
	end
	return reward.Kind
end

local function formatRequirement(requirement: Requirement): string
	if requirement.Kind == "TotalEarned" then
		return `Earn {InterfaceFormat.formatCash(requirement.Amount or 0)}`
	elseif requirement.Kind == "Rebirths" then
		return `Reach Rebirth {requirement.Amount}`
	elseif requirement.Kind == "Pass" then
		return `Own the {requirement.Key} pass`
	end
	return "Locked"
end

-- Where a state's look sits in the atlas, taken from a design part drawn in
-- that state.
local function rectOf(layout: Node, path: string): Vector2
	return nodeAt(layout, path).Properties.ImageRectOffset :: Vector2
end

--[[
	Makes a window's list scroll to one of its items when OpenWindow asks for
	that section.
]]
local function scrollsToSections(window: string): any
	return action(function(list: Instance)
		const frame = list :: ScrollingFrame
		const connection = InterfaceClientService.SectionRequested:Connect(
			function(name: string, section: string)
				const header = frame:FindFirstChild(section)
				if name ~= window or not header or not header:IsA("GuiObject") then
					return
				end
				task.wait(SCROLL_DELAY)
				const offset = header.AbsolutePosition.Y - frame.AbsolutePosition.Y
				TweenService:Create(frame, SCROLL_TWEEN, {
					CanvasPosition = Vector2.new(0, frame.CanvasPosition.Y + offset),
				}):Play()
			end
		)
		cleanup(function()
			connection:Disconnect()
		end)
	end)
end

local function promptProduct(key: string)
	if not MarketplaceClientService:PromptProduct(key) then
		notify("Info", "Not for sale yet")
	end
end

local function promptPass(key: string)
	if not MarketplaceClientService:PromptPass(key) then
		notify("Info", "Not for sale yet")
	end
end

local function claimState(): DailyRewardSharedService.ClaimState
	const daily = field("DailyReward")
	return DailyRewardSharedService.getClaimState(
		if daily then daily.Claimed else 0,
		if daily then daily.LastClaim else 0,
		now(),
		DailyRewardSharedService:GetSettings()
	)
end

--[[
	Whether today's daily reward is ready to claim.
]]
function Module.hasDailyReward(): boolean
	return field("DailyReward") ~= nil and claimState().CanClaim
end

local function dailyRewards(layout: Node): Bindings
	local function isWaiting(): boolean
		return field("DailyReward") ~= nil and not claimState().CanClaim
	end

	const claim = grayWhen(nodeAt(layout, "DailyRewards/Window/Claim/Button").Properties, isWaiting)
	claim.Activated = function()
		const day = DailyRewardClientService:ClaimAsync()
		if day then
			notify("Success", `Day {day} reward claimed!`)
		else
			notify("Error", "Come back later for your next reward")
		end
	end

	const bindings: Bindings = {
		["DailyRewards/Window/Claim/Button"] = claim,
		["DailyRewards/Window/Timer"] = {
			Text = function()
				if not field("DailyReward") then
					return ""
				end
				const state = claimState()
				return if state.CanClaim
					then "Your reward is ready!"
					else `Next reward in {formatDuration(state.SecondsLeft)}`
			end,
		},
	}
	const days = "DailyRewards/Window/Days"
	-- The design draws day 2 claimed, day 3 as today and day 4 still to come.
	const claimedNode = nodeAt(layout, `{days}/Day2/Background`)
	const claimedRect = claimedNode.Properties.ImageRectOffset :: Vector2
	const todayRect = rectOf(layout, `{days}/Day3/Background`)
	const futureRect = rectOf(layout, `{days}/Day4/Background`)
	const tickNode = nodeAt(layout, `{days}/Day2/Background/Claimed`)
	-- The tick sits this far in from the card's right edge.
	const tickInset = (nodeAt(layout, `{days}/Day2`).Properties.Size :: UDim2).X.Offset
		- (tickNode.Properties.Position :: UDim2).X.Offset

	const rewards = DailyRewardSharedService:GetSettings().Rewards
	for day = 1, DAILY_DAYS do
		const path = `{days}/Day{day}/Background`
		if rewards[day] then
			bindings[`{path}/Reward`] = {
				Text = function()
					const reward = table.clone(rewards[day])
					if ownedPasses().VIP then
						reward.Amount *= MarketplaceConfig.VipDailyRewardMultiplier
					end
					return formatReward(reward)
				end,
			}
		end

		local function isClaimed(): boolean
			return field("DailyReward") ~= nil and day < claimState().NextDay
		end
		local function isToday(): boolean
			return field("DailyReward") ~= nil and day == claimState().NextDay
		end

		const background: { [any]: any } = {}
		-- A wider card (the last day) has its own art, which has no states.
		if
			nodeAt(layout, path).Properties.ImageRectSize == claimedNode.Properties.ImageRectSize
		then
			background.ImageRectOffset = function()
				return if isClaimed()
					then claimedRect
					elseif isToday() then todayRect
					else futureRect
			end
		end
		if InterfaceLayout.find(layout, `{path}/Claimed`) then
			bindings[`{path}/Claimed`] = { Visible = isClaimed }
		else
			const cardWidth = (nodeAt(layout, `{days}/Day{day}`).Properties.Size :: UDim2).X.Offset
			table.insert(
				background,
				InterfaceLayout.render(tickNode, {
					[""] = {
						Position = UDim2.fromOffset(
							cardWidth - tickInset,
							(tickNode.Properties.Position :: UDim2).Y.Offset
						),
						Visible = isClaimed,
					},
				})
			)
		end
		bindings[path] = background
	end
	return bindings
end

local function groupReward(layout: Node): Bindings
	const claimPath = "GroupRewardPopup/Window/Claim/Button"
	local function isClaimed(): boolean
		return field("GroupRewardClaimed") == true
	end
	const claim = grayWhen(nodeAt(layout, claimPath).Properties, isClaimed)
	claim.Activated = function()
		const outcome = GroupRewardClientService:ClaimAsync()
		notify(if outcome == "Claimed" then "Success" else "Error", GROUP_MESSAGES[outcome])
		if outcome == "Claimed" then
			InterfaceClientService:CloseWindow()
		end
	end
	return {
		[claimPath] = claim,
		[`{claimPath}/Label`] = {
			Text = function()
				return if isClaimed() then "Claimed" else "Claim"
			end,
		},
	}
end

local function favorite(): Bindings
	return {
		["FavoritePopup/Window/Favorite/Button"] = {
			Activated = function()
				AvatarEditorService:PromptSetFavorite(game.PlaceId, Enum.AvatarItemType.Asset, true)
				InterfaceClientService:CloseWindow()
			end,
		},
		["FavoritePopup/Window/Later/Button"] = {
			Activated = function()
				InterfaceClientService:CloseWindow()
			end,
		},
	}
end

local function offlineEarnings(layout: Node): Bindings
	const bindings: Bindings = {
		["OfflineEarnings/Window/Amount"] = {
			Text = function()
				const offline = field("OfflineEarnings")
				return InterfaceFormat.formatCash(if offline then offline.Pending else 0)
			end,
		},
		["OfflineEarnings/Window/Away"] = {
			Text = `while you were away ({OfflineEarningsSharedService:GetSettings().MaxSeconds // 3600}h max)`,
		},
		["OfflineEarnings/Window/Collect/Button"] = {
			Activated = function()
				if OfflineEarningsClientService:CollectAsync() then
					InterfaceClientService:CloseWindow()
				end
			end,
		},
		["OfflineEarnings/Window/Collect2x/Button"] = {
			Activated = function()
				promptProduct("OfflineEarnings2x")
			end,
		},
	}
	bindRobuxButton(bindings, layout, "OfflineEarnings/Window/Collect2x/Button", function()
		return `2x  {priceText("Product", "OfflineEarnings2x")()}`
	end)
	return bindings
end

local function rebirth(layout: Node): Bindings
	local function rebirths(): number
		return field("Rebirths") or 0
	end
	local function cost(): number
		return RebirthSharedService.getCost(rebirths(), RebirthSharedService:GetSettings())
	end
	local function hasCash(): boolean
		return (field("Coins") or 0) >= cost()
	end
	const mutation = RebirthConfig.BrainrotMutation
	const brainrotCount = RebirthConfig.BrainrotCount
	const requiredBrainrots =
		`{brainrotCount} {mutation} brainrot{if brainrotCount == 1 then "" else "s"}`
	local function brainrots(): number
		const inventory = field("Inventory")
		return if inventory then RebirthBrainrots.count(inventory.Stacks, mutation) else 0
	end
	local function hasBrainrots(): boolean
		return brainrots() >= brainrotCount
	end
	local function neededLevel(): number
		return LevelSharedService.getRebirthLevel(rebirths(), LevelSharedService:GetSettings())
	end
	local function isLevelShort(): boolean
		return (field("Level") or 1) < neededLevel()
	end
	local function luckPercent(count: number): number
		return math.round(count * RebirthConfig.LuckPerRebirth * 100)
	end
	const requirements = "Rebirth/Window/Requirements/List"
	const brainrotPath = `{requirements}/Brainrot/Background`
	const rewards = "Rebirth/Window/Rewards/List"
	const path = `{requirements}/Cash/Background`
	-- The design draws the cash row met and the brainrot row not met.
	const metColor = nodeAt(layout, `{path}/Progress`).Properties.TextColor3
	const unmetColor =
		nodeAt(layout, `{requirements}/Brainrot/Background/Progress`).Properties.TextColor3
	const metRect = rectOf(layout, `{path}/State`)
	const unmetRect = rectOf(layout, `{requirements}/Brainrot/Background/State`)
	return {
		[`{path}/State`] = {
			ImageRectOffset = function()
				return if hasCash() then metRect else unmetRect
			end,
		},
		[`{brainrotPath}/State`] = {
			ImageRectOffset = function()
				return if hasBrainrots() then metRect else unmetRect
			end,
		},
		[`{brainrotPath}/Text`] = {
			Text = requiredBrainrots,
		},
		[`{brainrotPath}/Progress`] = {
			Text = function()
				return `{brainrots()} / {brainrotCount}`
			end,
			TextColor3 = function()
				return if hasBrainrots() then metColor else unmetColor
			end,
		},
		["Rebirth/Window/Subtitle"] = {
			Text = function()
				const text = `Rebirth {rebirths()}  >  {rebirths() + 1}`
				return if isLevelShort() then `{text}  (needs Lv {neededLevel()})` else text
			end,
		},
		[`{path}/Text`] = {
			Text = function()
				return `{InterfaceFormat.formatCash(cost())} cash`
			end,
		},
		[`{path}/Progress`] = {
			Text = function()
				return `{InterfaceFormat.formatCash(field("Coins") or 0)} / {InterfaceFormat.formatCash(
					cost()
				)}`
			end,
			TextColor3 = function()
				return if hasCash() then metColor else unmetColor
			end,
		},
		["Rebirth/Window/Rewards/List/StarterCash/Background/Text"] = {
			Text = `{InterfaceFormat.formatCash(RebirthSharedService:GetSettings().StarterCash)} cash`,
		},
		[`{rewards}/Luck/Background/Text`] = {
			Text = `+{luckPercent(1)}% luck`,
		},
		[`{rewards}/Luck/Background/Progress`] = {
			Text = function()
				return `+{luckPercent(rebirths())}%  >  +{luckPercent(rebirths() + 1)}%`
			end,
		},
		-- Only the first rebirth unlocks diamond brainrots.
		[`{rewards}/Unlock`] = {
			Visible = function()
				return rebirths() == 0
			end,
		},
		["Rebirth/Window/Rebirth/Button"] = {
			Activated = function()
				InterfaceClientService:Confirm(
					`Rebirth? It uses up all your cash, your factory and {requiredBrainrots}.`,
					function()
						const before = rebirths()
						if RebirthClientService:RebirthAsync() then
							InterfaceClientService:CloseWindow()
							Module.RebirthPlay({ From = before, To = before + 1 })
						elseif isLevelShort() then
							notify("Error", `Reach level {neededLevel()} to rebirth`)
						else
							notify("Error", "You can't rebirth yet")
						end
					end
				)
			end,
		},
	}
end

local function settings(layout: Node): Bindings
	const bindings: Bindings = {}
	-- The design draws Music on and Low Graphics off.
	const list = "Settings/Window/List"
	const onRect = rectOf(layout, `{list}/Music/Background/Toggle/Button`)
	const offRect = rectOf(layout, `{list}/LowGraphics/Background/Toggle/Button`)
	for _, key in SETTING_KEYS do
		local function isOn(): boolean
			const settingValues = field("Settings")
			return settingValues ~= nil and settingValues[key] == true
		end
		const path = `Settings/Window/List/{key}/Background/Toggle/Button`
		bindings[path] = {
			Activated = function()
				SettingsClientService:Set(key, not isOn())
			end,
			ImageRectOffset = function()
				return if isOn() then onRect else offRect
			end,
		}
		bindings[`{path}/Label`] = {
			Text = function()
				return if isOn() then "ON" else "OFF"
			end,
		}
	end
	return bindings
end

--[[
	Whether the player unlocked a title since they last opened Titles.
]]
function Module.hasNewTitle(): boolean
	const data = field("Titles")
	if data then
		for key in data.Owned do
			if not data.Seen[key] then
				return true
			end
		end
	end
	return false
end

local function titles(layout: Node): Bindings
	const bindings: Bindings = {}
	-- The design draws title 1 equipped, title 2 ready to equip and title 4
	-- locked (with a lock icon beside a narrower label).
	const list = "Titles/Window/List"
	const plainRect = rectOf(layout, `{list}/Title1/Background/Equip/Button`)
	const equipRect = rectOf(layout, `{list}/Title2/Background/Equip/Button`)
	const lockNode = nodeAt(layout, `{list}/Title4/Background/Equip/Button/Icon`)
	const fullRow = nodeAt(layout, `{list}/Title1/Background`).Properties
	for _, row in COPIED_TITLE_ROWS do
		bindings[`{list}/Title{row}/Background`] = {
			Image = fullRow.Image,
			ImageRectOffset = fullRow.ImageRectOffset,
			ImageRectSize = fullRow.ImageRectSize,
		}
	end
	const plainLabel = nodeAt(layout, `{list}/Title1/Background/Equip/Button/Label`).Properties
	const lockedLabel = nodeAt(layout, `{list}/Title4/Background/Equip/Button/Label`).Properties
	for row, title in TitleSharedService:GetTitles() do
		local function isOwned(): boolean
			const data = field("Titles")
			return title.Requirement == nil or (data ~= nil and data.Owned[title.Key] == true)
		end
		local function isEquipped(): boolean
			const data = field("Titles")
			return data ~= nil and data.Equipped == title.Key
		end
		const path = `Titles/Window/List/Title{row}/Background`
		bindings[`{path}/Name`] = { Text = title.Name }
		bindings[`{path}/Boost`] = {
			Text = function()
				if not isOwned() and title.Requirement then
					return formatRequirement(title.Requirement)
				end
				const percent = math.floor((title.CashMultiplier - 1) * 100 + 0.5)
				return if percent > 0 then `+{percent}% cash` else "No boost"
			end,
		}
		local function isLocked(): boolean
			return not isOwned()
		end
		const button: { [any]: any } = {
			Activated = function()
				if isOwned() and not isEquipped() then
					TitleClientService:EquipAsync(title.Key)
				end
			end,
			ImageRectOffset = function()
				return if isOwned() and not isEquipped() then equipRect else plainRect
			end,
		}
		if InterfaceLayout.find(layout, `{path}/Equip/Button/Icon`) then
			bindings[`{path}/Equip/Button/Icon`] = { Visible = isLocked }
		else
			table.insert(
				button,
				InterfaceLayout.render(lockNode, { [""] = { Visible = isLocked } })
			)
		end
		bindings[`{path}/Equip/Button`] = button
		bindings[`{path}/Equip/Button/Label`] = {
			Text = function()
				return if isEquipped() then "Equipped" elseif isOwned() then "Equip" else "Locked"
			end,
			Position = function()
				return if isLocked() then lockedLabel.Position else plainLabel.Position
			end,
			Size = function()
				return if isLocked() then lockedLabel.Size else plainLabel.Size
			end,
		}
	end
	return bindings
end

-- What the gift picker's header shows for a gift product: the icon and name
-- of its Shop card.
local function giftLook(giftKey: string): { Icon: { [string]: any }, Name: string }
	const pass = MarketplaceConfig.PassGifts[giftKey]
	if pass then
		return {
			Icon = nodeAt(ShopLayout, `{PASS_CARDS[pass]}/Icon`).Properties,
			Name = nodeAt(ShopLayout, `{PASS_CARDS[pass]}/Title`).Properties.Text,
		}
	end
	const product = MarketplaceConfig.ProductGifts[giftKey]
	const packs = MarketplaceConfig.ManagerPacks[product]
	if packs then
		return {
			Icon = nodeAt(ShopLayout, `{PACK_CARD}/Bundle{packs}/Icon`).Properties,
			Name = if packs == 1 then "Manager Pack" else `{packs} Manager Packs`,
		}
	end
	const card = `Shop/Window/List/CashRow/{product}/Background`
	return {
		Icon = nodeAt(ShopLayout, `{card}/Icon`).Properties,
		Name = nodeAt(ShopLayout, `{card}/Minutes`).Properties.Text,
	}
end

local function openGiftPicker(giftKey: string)
	giftProduct(giftKey)
	InterfaceClientService:OpenWindow("GiftPicker")
end

type GlobalSearch = {
	Status: MarketplaceClientService.FindOutcome | "Idle" | "Searching",
	Gift: string,
	Receiver: MarketplaceClientService.GiftReceiver?,
}

type GiftRowProps = {
	UserId: number,
	Name: string,
	DisplayName: string,
	LayoutOrder: () -> number,
	IsOwner: () -> boolean,
	Activated: () -> (),
}

--[[
	A Gift Picker row. Someone who already owns the pass shows Owns it, on the
	design's gray button.
]]
local function giftRow(props: GiftRowProps): Instance
	const rows = "GiftPicker/Window/Players"
	const giftButton = nodeAt(GiftPickerLayout, `{rows}/Player1/Background/Gift/Button`).Properties
	const ownedButton = nodeAt(GiftPickerLayout, `{rows}/Player3/Background/Gift/Button`).Properties
	const giftLabel =
		nodeAt(GiftPickerLayout, `{rows}/Player1/Background/Gift/Button/Label`).Properties
	const ownedLabel =
		nodeAt(GiftPickerLayout, `{rows}/Player3/Background/Gift/Button/Label`).Properties
	local function pick(whenOwned: any, otherwise: any): () -> any
		return function()
			return if props.IsOwner() then whenOwned else otherwise
		end
	end

	return InterfaceLayout.render(nodeAt(GiftPickerLayout, `{rows}/Player1`), {
		[""] = { Name = props.Name, LayoutOrder = props.LayoutOrder },
		["Background/Avatar"] = {
			Image = `rbxthumb://type=AvatarHeadShot&id={props.UserId}&w=150&h=150`,
		},
		["Background/DisplayName"] = { Text = props.DisplayName },
		["Background/Username"] = { Text = `@{props.Name}` },
		["Background/Gift/Button"] = {
			Activated = props.Activated,
			ImageRectOffset = pick(ownedButton.ImageRectOffset, giftButton.ImageRectOffset),
		},
		["Background/Gift/Button/Icon"] = { Visible = pick(false, true) },
		["Background/Gift/Button/Label"] = {
			Position = pick(ownedLabel.Position, giftLabel.Position),
			Size = pick(ownedLabel.Size, giftLabel.Size),
			Text = pick("Owns it", "Gift"),
			TextColor3 = pick(ownedLabel.TextColor3, giftLabel.TextColor3),
			TextSize = pick(ownedLabel.TextSize, giftLabel.TextSize),
		},
	})
end

--[[
	Picks who gets the gift giftProduct() names. This Server lists every other
	player here, filtered by the search box; Global finds anyone on Roblox by
	exact username. The X goes back to the Shop.
]]
local function giftPicker(layout: Node): Bindings
	const window = "GiftPicker/Window"
	const isGlobal = source(false)
	const search = source("")

	const others = source({} :: { Player })
	local function refresh()
		const list = {}
		for _, player in Players:GetPlayers() do
			if player ~= Players.LocalPlayer then
				table.insert(list, player)
			end
		end
		others(list)
	end
	cleanup(Players.PlayerAdded:Connect(refresh))
	cleanup(Players.PlayerRemoving:Connect(function()
		task.defer(refresh)
	end))
	refresh()

	local function shown(): { Player }
		const query = string.lower(search())
		const list = {}
		for _, player in others() do
			if
				query == ""
				or string.find(string.lower(player.DisplayName), query, 1, true)
				or string.find(string.lower(player.Name), query, 1, true)
			then
				table.insert(list, player)
			end
		end
		return list
	end

	-- The Global tab's last search: who already owns a gift depends on the
	-- gift, so it counts only for the one it was made for.
	const IDLE: GlobalSearch = { Status = "Idle", Gift = "" }
	const lastSearch = source(IDLE)
	local function currentSearch(): GlobalSearch
		const current = lastSearch()
		return if current.Gift == giftProduct() then current else IDLE
	end

	local function find()
		const giftKey = giftProduct()
		if string.match(search(), "^%s*$") then
			lastSearch(IDLE)
			return
		end
		const searching: GlobalSearch = { Status = "Searching", Gift = giftKey }
		lastSearch(searching)
		const status, receiver = MarketplaceClientService:FindReceiverAsync(giftKey, search())
		-- A newer search, or a switch of tabs, replaces this one.
		if lastSearch() == searching then
			lastSearch({ Status = status, Gift = giftKey, Receiver = receiver })
		end
	end

	-- One at a time: the server remembers only the last receiver asked for.
	local isStarting = false
	local function giveTo(
		userId: number,
		displayName: string,
		isOwner: () -> boolean
	): MarketplaceClientService.GiftOutcome
		if isStarting then
			return "TryAgain"
		end
		local outcome: MarketplaceClientService.GiftOutcome = "Owned"
		if not isOwner() then
			isStarting = true
			outcome = MarketplaceClientService:PromptGiftAsync(giftProduct(), userId)
			isStarting = false
		end
		if outcome == "Owned" then
			notify("Info", `{displayName} already owns this`)
		elseif outcome ~= "Ready" then
			notify("Error", GIFT_ERRORS[outcome])
		end
		return outcome
	end

	const playerRows = values(shown, function(player: Player, index: () -> number)
		-- Bumped when the player's attributes change, so ownership re-reads.
		const attributesVersion = source(0)
		cleanup(player.AttributeChanged:Connect(function()
			attributesVersion(attributesVersion() + 1)
		end))
		local function isOwner(): boolean
			attributesVersion()
			const pass = MarketplaceConfig.PassGifts[giftProduct()]
			-- Cash and packs can be given again and again.
			if not pass then
				return false
			end
			const attribute = MarketplaceClientService.PASS_ATTRIBUTE_PREFIX .. pass
			return player:GetAttribute(attribute) == true
		end
		return giftRow({
			UserId = player.UserId,
			Name = player.Name,
			DisplayName = player.DisplayName,
			LayoutOrder = index,
			IsOwner = isOwner,
			Activated = function()
				giveTo(player.UserId, player.DisplayName, isOwner)
			end,
		})
	end)

	const foundRows = values(function(): { MarketplaceClientService.GiftReceiver }
		const receiver = currentSearch().Receiver
		return if receiver then { receiver } else {}
	end, function(receiver: MarketplaceClientService.GiftReceiver, index: () -> number)
		local function isOwner(): boolean
			return receiver.IsOwner
		end
		return giftRow({
			UserId = receiver.UserId,
			Name = receiver.Name,
			DisplayName = receiver.DisplayName,
			LayoutOrder = index,
			IsOwner = isOwner,
			Activated = function()
				const outcome = giveTo(receiver.UserId, receiver.DisplayName, isOwner)
				-- They got the pass after the search: show it on the row.
				if outcome == "Owned" and lastSearch().Receiver == receiver then
					const owner = table.clone(receiver)
					owner.IsOwner = true
					lastSearch({ Status = "Found", Gift = giftProduct(), Receiver = owner })
				end
			end,
		})
	end)

	const look = derive(function()
		return giftLook(giftProduct())
	end)
	local function isThisServer(): boolean
		return not isGlobal()
	end

	const searchBox = nodeAt(layout, `{window}/Search/TextBox`).Properties
	const boxSize = searchBox.Size :: UDim2
	const bindings: Bindings = {
		[`{window}/Subtitle`] = {
			Text = function()
				return if isGlobal()
					then "Find anyone on Roblox"
					else "Pick a player in this server"
			end,
		},
		[`{window}/Close/Button`] = {
			Activated = function()
				InterfaceClientService:OpenWindow("Shop")
			end,
		},
		[`{window}/Item/Icon`] = {
			Image = function()
				return look().Icon.Image
			end,
			ImageRectOffset = function()
				return look().Icon.ImageRectOffset
			end,
			ImageRectSize = function()
				return look().Icon.ImageRectSize
			end,
		},
		[`{window}/Item/ItemName`] = {
			Text = function()
				return look().Name
			end,
		},
		[`{window}/Item/Price`] = {
			Text = function()
				return priceText("Product", giftProduct())()
			end,
		},
		[`{window}/Search/TextBox`] = {
			PlaceholderText = function()
				return if isGlobal() then "Type a username..." else searchBox.PlaceholderText
			end,
			-- The Find button covers the box's right end.
			Size = function()
				return if isGlobal()
					then UDim2.fromOffset(GLOBAL_SEARCH_WIDTH, boxSize.Y.Offset)
					else boxSize
			end,
			Text = search,
			FocusLost = function(isEnterPressed: boolean)
				if isEnterPressed and isGlobal() then
					find()
				end
			end,
			changed("Text", function(text: string)
				search(text)
			end),
		},
		[`{window}/Search/Find`] = { Visible = isGlobal },
		[`{window}/Search/Find/Button`] = { Activated = find },
		[`{window}/Players`] = { Visible = isThisServer, playerRows },
		[`{window}/Results`] = { Visible = isGlobal, foundRows },
		[`{window}/Hint`] = {
			Text = function()
				if isGlobal() then
					return FIND_HINTS[currentSearch().Status] or ""
				end
				return if #others() == 0
					then "Nobody else is here yet. Try the Global tab!"
					else "No player by that name"
			end,
			Visible = function()
				return if isGlobal() then currentSearch().Receiver == nil else #shown() == 0
			end,
		},
	}
	-- The design draws This Server selected and Global not.
	const selectedColor =
		nodeAt(layout, `{window}/Tabs/ThisServer/Button/Label`).Properties.TextColor3
	const plainColor = nodeAt(layout, `{window}/Tabs/Global/Button/Label`).Properties.TextColor3
	const tabs: { [string]: () -> boolean } = {
		ThisServer = isThisServer,
		Global = isGlobal :: any,
	}
	for tab, isSelected in tabs do
		const button = `{window}/Tabs/{tab}/Button`
		bindings[button] = {
			Activated = function()
				if not isSelected() then
					isGlobal(tab == "Global")
					search("")
					lastSearch(IDLE)
				end
			end,
		}
		bindings[`{button}/SelectedFace`] = { Visible = isSelected }
		bindings[`{button}/Label`] = {
			TextColor3 = function()
				return if isSelected() then selectedColor else plainColor
			end,
		}
	end
	return bindings
end

-- The managers on the Manager Pack card, each with its real chance. The
-- design has six tiles and a big one for the secret manager; tiles without a
-- manager hide.
local function bindPackManagers(bindings: Bindings, layout: Node)
	const managers = ManagerSharedService:GetPackManagers()
	const tiles: { [string]: ManagerSharedService.Manager } = {}
	local count = 0
	for _, manager in managers do
		if manager.Rarity == "Secret" then
			tiles.Secret = manager
		else
			count += 1
			tiles[`Manager{count}`] = manager
		end
	end
	for _, name in
		{ "Manager1", "Manager2", "Manager3", "Manager4", "Manager5", "Manager6", "Secret" }
	do
		const manager = tiles[name]
		const tile = `{PACK_CARD}/Managers/{name}`
		if not manager then
			bindings[tile] = { Visible = false }
			continue
		end
		const button = `{tile}/Button`
		bindings[`{button}/Picture`] = {
			Image = ManagerSharedService.picture(manager),
			ImageRectOffset = Vector2.zero,
			ImageRectSize = Vector2.zero,
		}
		const label = InterfaceParts.fitName(nodeAt(layout, `{button}/ManagerName`), function()
			return manager.Rarity
		end)
		label.Text = manager.Name
		bindings[`{button}/ManagerName`] = label
		const chance = ManagerSharedService.chance(managers, manager.Key)
		bindings[`{button}/Line`] = { Text = string.format("%.3g%%", chance * 100) }
		-- On the tile, not its Button: the Button's hover events grow it.
		const info: InterfaceClientService.HoverInfo = {
			Name = manager.Name,
			-- formatCash without its "$".
			Chance = `1 in {string.sub(InterfaceFormat.formatCash(math.round(1 / chance)), 2)}`,
			Rarity = manager.Rarity,
			Footer = "Manager",
		}
		bindings[tile] = {
			MouseEnter = function()
				InterfaceClientService:ShowHover(info)
			end,
			MouseLeave = function()
				InterfaceClientService:ShowHover(nil)
			end,
		}
	end
end

-- The properties the Owned design changes on the Starter Pack card, with the
-- value the importer leaves out because it is the engine default. Image and
-- Text have none: a node without them keeps the design's.
const OWNED_LOOK_DEFAULTS: { [string]: any } = {
	ImageRectOffset = Vector2.zero,
	ImageRectSize = Vector2.zero,
	ImageTransparency = 0,
	TextTransparency = 0,
	Transparency = 0,
}
const OWNED_LOOK_PROPERTIES = {
	"Image",
	"ImageRectOffset",
	"ImageRectSize",
	"ImageTransparency",
	"Text",
	"TextTransparency",
	"Transparency",
}

--[[
	Binds every property the owned design draws differently, under the node at
	path, to switch to the owned design while isOwned().
]]
local function bindOwnedLook(
	bindings: Bindings,
	path: string,
	design: Node,
	owned: Node,
	isOwned: () -> boolean
)
	const binding = table.clone(bindings[path] or {})
	for _, property in OWNED_LOOK_PROPERTIES do
		const default = OWNED_LOOK_DEFAULTS[property]
		const designValue = design.Properties[property] or default
		const ownedValue = owned.Properties[property] or default
		if ownedValue ~= nil and ownedValue ~= designValue then
			binding[property] = function()
				return if isOwned() then ownedValue else designValue
			end
		end
	end
	if next(binding) then
		bindings[path] = binding
	end
	for _, child in design.Children do
		for _, ownedChild in owned.Children do
			if ownedChild.Name == child.Name and ownedChild.ClassName == child.ClassName then
				bindOwnedLook(bindings, `{path}/{child.Name}`, child, ownedChild, isOwned)
				break
			end
		end
	end
end

-- The Shop's Starter Pack card, which shows G's Owned design once bought.
local function bindStarterPackCard(bindings: Bindings, layout: Node, list: string)
	const card = `{list}/StarterPack`
	const ownedLayout = ShopStarterPackOwnedLayout :: any
	bindOwnedLook(
		bindings,
		card,
		nodeAt(layout, card),
		nodeAt(ownedLayout, "ShopStarterPackOwned/StarterPack"),
		isStarterPackBought
	)
	const button = `{card}/Background/Background/Buy/Button/Button`
	const buy = table.clone(bindings[button] or {})
	buy.Activated = function()
		if isStarterPackBought() then
			notify("Info", "You already own the Starter Pack")
		else
			promptProduct("StarterPack")
		end
	end
	bindings[button] = buy
	const price = priceText("Product", "StarterPack")
	const label = table.clone(bindings[`{button}/Label`] or {})
	label.Text = function()
		return if isStarterPackBought() then "Owned" else price()
	end
	bindings[`{button}/Label`] = label
end

local function shop(layout: Node): Bindings
	const bindings: Bindings = {}
	const list = "Shop/Window/List"
	bindStarterPackCard(bindings, layout, list)
	-- The design draws the Cash card's Use button ready and the Luck card's
	-- empty.
	const useReadyRect = rectOf(layout, `{list}/PotionRow/CashPotion/Background/Use/Button`)
	const useEmptyRect = rectOf(layout, `{list}/PotionRow/LuckPotion/Background/Use/Button`)
	for _, potion in { "Cash", "Luck" } do
		const card = `{list}/PotionRow/{potion}Potion/Background`
		for _, minutes in { 15, 30 } do
			const key = `{potion}Potion{minutes}`
			const button = `{card}/Buy{minutes}/Button`
			bindings[button] = {
				Activated = function()
					promptProduct(key)
				end,
			}
			bindRobuxButton(bindings, layout, button, function()
				return `{minutes}m  {priceText("Product", key)()}`
			end)
		end

		local function doses(): number
			const potions = field("Potions")
			return if potions then potions[potion] or 0 else 0
		end
		bindings[`{card}/Use/Button`] = {
			Activated = function()
				if doses() < 1 then
					notify("Info", "Buy a potion first, then use it here")
				elseif BoostClientService:UsePotionAsync(potion) then
					notify("Success", `2x {potion} for {POTION_DOSE_MINUTES} more minutes!`)
				else
					notify("Error", "Couldn't use the potion, try again")
				end
			end,
			ImageRectOffset = function()
				return if doses() > 0 then useReadyRect else useEmptyRect
			end,
		}
		const useBox = faceBox(layout, `{card}/Use`)
		bindings[`{card}/Use/Button/Label`] = {
			Position = useBox.Position,
			Size = useBox.Size,
			Text = function()
				return `Use ({doses()})`
			end,
		}
	end
	for pass, card in PASS_CARDS do
		local function isOwned(): boolean
			return ownedPasses()[pass] == true
		end
		const button = `{card}/Buy/Button`
		const buy = grayWhen(nodeAt(layout, button).Properties, isOwned)
		buy.Activated = function()
			if isOwned() then
				notify("Info", "You already own this. Use the gift button to give it!")
			else
				promptPass(pass)
			end
		end
		bindings[button] = buy
		const price = priceText("Pass", pass)
		bindRobuxButton(bindings, layout, button, function()
			return if isOwned() then "Owned" else price()
		end)
		bindings[`{card}/Gift/Button`] = {
			Activated = function()
				openGiftPicker(`Gift{pass}`)
			end,
		}
	end
	for _, pass in { "VIP", "Masters" } do
		const benefits = `{PASS_CARDS[pass]}/Benefits`
		bindings[`{benefits}/Cash/Background/Text`] = {
			Text = `{MarketplaceConfig.VipCashMultiplier}x cash`,
		}
		bindings[`{benefits}/DailyRewards/Background/Text`] = {
			Text = `{MarketplaceConfig.VipDailyRewardMultiplier}x daily rewards`,
		}
	end
	for _, bundle in { "Cash5", "Cash30", "Cash120" } do
		bindings[`{list}/CashRow/{bundle}/Background/Buy/Button`] = {
			Activated = function()
				promptProduct(bundle)
			end,
		}
		bindRobuxButton(
			bindings,
			layout,
			`{list}/CashRow/{bundle}/Background/Buy/Button`,
			priceText("Product", bundle)
		)
		bindings[`{list}/CashRow/{bundle}/Background/Amount`] = {
			Text = function()
				return InterfaceFormat.formatCash(
					cashBundleAmount(
						MarketplaceConfig.CashBundles[bundle],
						field("BestIncome") or 0,
						field("Rebirths") or 0,
						MarketplaceConfig.CashMinimumGrowth
					)
				)
			end,
		}
		bindings[`{list}/CashRow/{bundle}/Background/Gift/Button`] = {
			Activated = function()
				openGiftPicker(`Gift{bundle}`)
			end,
		}
	end
	for _, packs in PACK_BUNDLES do
		const key = `ManagerPack{packs}`
		local function bindPackButton(button: string, sell: () -> ())
			const properties = grayWhen(nodeAt(layout, button).Properties, arePacksBlocked)
			properties.Activated = function()
				if arePacksBlocked() then
					notify("Info", "Manager Packs can't be bought in your region")
				else
					sell()
				end
			end
			bindings[button] = properties
		end
		const buyButton = `{PACK_CARD}/Bundle{packs}/Buy/Button`
		bindPackButton(buyButton, function()
			promptProduct(key)
		end)
		bindRobuxButton(bindings, layout, buyButton, priceText("Product", key))
		bindPackButton(`{PACK_CARD}/Bundle{packs}/Gift/Button`, function()
			openGiftPicker(`Gift{key}`)
		end)
	end
	bindPackManagers(bindings, layout)
	const mastersCash = MarketplaceConfig.PassRewards.Masters[1]
	if mastersCash then
		bindings[`{PASS_CARDS.Masters}/Benefits/Bonus/Background/Text`] = {
			Text = function()
				const amount = if mastersCash.Kind == "IncomeCash"
					then math.max(
						RewardTypes.IncomeCashMinimum,
						math.floor((field("BestIncome") or 0) * mastersCash.Amount)
					)
					else mastersCash.Amount
				return `+{InterfaceFormat.formatCash(amount)} cash now`
			end,
		}
	end

	bindings[list] = { scrollsToSections("Shop") }

	const codes = `{list}/CodesRow/Codes/Background`
	-- The design centers these beside the icon; they center on the card.
	for _, name in { "Title", "Desc" } do
		const design = nodeAt(layout, `{codes}/{name}`).Properties
		bindings[`{codes}/{name}`] = {
			Position = UDim2.fromOffset(0, (design.Position :: UDim2).Y.Offset),
			Size = UDim2.fromOffset(CODES_CARD_WIDTH, (design.Size :: UDim2).Y.Offset),
		}
	end
	local typedCode = ""
	const codeResult = source("")
	bindings[`{codes}/Input/TextBox`] = {
		changed("Text", function(text: string)
			typedCode = text
		end),
	}
	bindings[`{codes}/Redeem/Button`] = {
		Activated = function()
			const outcome = CodesClientService:RedeemAsync(typedCode)
			codeResult(CODE_MESSAGES[outcome] or "")
			notify(if outcome == "Redeemed" then "Success" else "Error", codeResult())
		end,
	}
	const redeemedColor = nodeAt(layout, `{codes}/Result`).Properties.TextColor3
	bindings[`{codes}/Result`] = {
		Text = codeResult,
		TextColor3 = function()
			return if codeResult() == CODE_MESSAGES.Redeemed then redeemedColor else ERROR_COLOR
		end,
	}
	return bindings
end

type Mutation = BrainrotCatalog.Mutation

local function isDiscovered(mutation: Mutation, name: string): boolean
	const data = field("Index")
	return data ~= nil and data.Discovered[BrainrotCatalog.entryKey(mutation, name)] == true
end

local function isClaimed(mutation: Mutation, name: string): boolean
	const data = field("Index")
	return data ~= nil and data.Claimed[BrainrotCatalog.entryKey(mutation, name)] == true
end

-- How many brainrots of a mutation are discovered, and discovered but not
-- claimed.
local function countIndex(mutation: Mutation): (number, number)
	local discovered, unclaimed = 0, 0
	for _, brainrot in BrainrotCatalog.Brainrots do
		if isDiscovered(mutation, brainrot.Name) then
			discovered += 1
			if not isClaimed(mutation, brainrot.Name) then
				unclaimed += 1
			end
		end
	end
	return discovered, unclaimed
end

local function countUnclaimed(): number
	local total = 0
	for _, mutation in BrainrotCatalog.Mutations do
		const _, unclaimed = countIndex(mutation :: Mutation)
		total += unclaimed
	end
	return total
end

--[[
	Whether the Index has a reward to claim.
]]
function Module.hasIndexReward(): boolean
	return countUnclaimed() > 0
end

--[[
	One Index card. It stays a black "???" silhouette until its reward is
	claimed, with a "!" once the brainrot is discovered.
]]
local function indexCard(
	brainrot: BrainrotCatalog.Brainrot,
	order: number,
	mutation: () -> Mutation
): Instance
	const list = "Index/Window/List"
	const card = nodeAt(IndexLayout :: any, `{list}/Tung Sahur`)
	const unknownName = `{list}/Lirili Larila/Background/Name`
	const known = nodeAt(
		IndexLayout :: any,
		if #brainrot.Name > LONG_NAME_LENGTH
			then `{list}/Brr Brr Patapim/Background/Name`
			else `{list}/Tung Sahur/Background/Name`
	).Properties
	const unknown = nodeAt(IndexLayout :: any, unknownName).Properties
	const unknownStroke = nodeAt(IndexLayout :: any, `{unknownName}/UIStroke`).Properties

	const _, pictureOffset, pictureSize = BrainrotCatalog.smallPicture("Normal", brainrot.Name)

	local function isRevealed(): boolean
		return isClaimed(mutation(), brainrot.Name)
	end
	local function pick(whenRevealed: any, otherwise: any): () -> any
		return function()
			return if isRevealed() then whenRevealed else otherwise
		end
	end

	return InterfaceLayout.render(card, {
		[""] = { Name = brainrot.Name, LayoutOrder = order },
		Background = {
			create("Frame")({
				Name = "Plate",
				BackgroundColor3 = INDEX_PLATE_COLOR,
				Position = INDEX_PLATE_POSITION,
				Size = INDEX_PLATE_SIZE,
				-- Below the picture, which comes first in the design.
				ZIndex = 0,
			}),
		},
		["Background/Image"] = {
			Image = function()
				return (BrainrotCatalog.smallPicture(mutation(), brainrot.Name))
			end,
			ImageColor3 = pick(Color3.new(1, 1, 1), Color3.new(0, 0, 0)),
			-- Every mutation's sheets use the same cells.
			ImageRectOffset = pictureOffset,
			ImageRectSize = pictureSize,
		},
		["Background/Name"] = {
			FontFace = pick(known.FontFace, unknown.FontFace),
			Position = known.Position + UDim2.fromOffset(INDEX_NAME_INSET, 0),
			Size = known.Size - UDim2.fromOffset(2 * INDEX_NAME_INSET, 0),
			Text = pick(brainrot.Name, unknown.Text),
			TextColor3 = pick(RARITY_COLORS[brainrot.Rarity], unknown.TextColor3),
			TextSize = pick(known.TextSize, unknown.TextSize),
			create("UIGradient")({
				Color = MYTHIC_GRADIENT,
				Enabled = function()
					return brainrot.Rarity == "Mythic" and isRevealed()
				end,
			}),
		},
		["Background/Name/UIStroke"] = {
			Color = pick(Color3.new(0, 0, 0), unknownStroke.Color),
		},
		["Background/Badge"] = {
			Visible = function()
				return isDiscovered(mutation(), brainrot.Name) and not isRevealed()
			end,
		},
	})
end

local function index(layout: Node): Bindings
	const selected = source("Normal" :: Mutation)
	const unclaimedCount = derive(countUnclaimed)
	const total = #BrainrotCatalog.Brainrots

	const cards = {}
	for order, brainrot in BrainrotCatalog.Brainrots do
		cards[order] = indexCard(brainrot, order, selected)
	end

	const claimAll = grayWhen(nodeAt(layout, "Index/ClaimAll/Button").Properties, function()
		return unclaimedCount() == 0
	end)
	claimAll.Activated = function()
		if unclaimedCount() == 0 then
			notify("Info", "Discover new brainrots to earn cash")
			return
		end
		const claimed = IndexClientService:ClaimAllAsync()
		if claimed > 0 then
			const cash = InterfaceFormat.formatCash(claimed * IndexConfig.DiscoveryCash)
			notify("Success", `+{cash} from the Index!`)
		end
	end

	-- The design centers the title beside the icon; it centers on the window.
	const window = nodeAt(layout, "Index/Window").Properties
	local function centered(name: string): { [any]: any }
		const design = nodeAt(layout, `Index/Window/{name}`).Properties
		return {
			Position = UDim2.fromOffset(0, (design.Position :: UDim2).Y.Offset),
			Size = UDim2.fromOffset(
				(window.Size :: UDim2).X.Offset,
				(design.Size :: UDim2).Y.Offset
			),
		}
	end

	const discoveredLabel = centered("Discovered")
	discoveredLabel.Text = function()
		const discovered = countIndex(selected())
		return `{discovered}/{total} Discovered`
	end

	const bindings: Bindings = {
		["Index/Window/List"] = cards,
		["Index/Window/Title"] = centered("Title"),
		["Index/Window/Discovered"] = discoveredLabel,
		["Index/ClaimAll/Button"] = claimAll,
		["Index/ClaimAll/Button/Label"] = {
			Text = function()
				const cash = unclaimedCount() * IndexConfig.DiscoveryCash
				return if cash > 0
					then `Claim All ({InterfaceFormat.formatCash(cash)})`
					else "Claim All"
			end,
		},
	}
	-- The design draws Normal selected: its tab reaches closer to the window.
	const selectedSize = nodeAt(layout, "Index/Mutations/Normal").Properties.Size
	const plainSize = nodeAt(layout, "Index/Mutations/Gold").Properties.Size
	for _, name in BrainrotCatalog.Mutations do
		const mutation: Mutation = name :: Mutation
		const path = `Index/Mutations/{mutation}`
		bindings[path] = {
			Size = function()
				return if selected() == mutation then selectedSize else plainSize
			end,
		}
		bindings[`{path}/Button`] = {
			Activated = function()
				selected(mutation)
			end,
		}
		for _, label in { "Label", "Progress" } do
			const design = nodeAt(layout, `{path}/Button/{label}`).Properties
			bindings[`{path}/Button/{label}`] = {
				Size = UDim2.new(1, 0, 0, (design.Size :: UDim2).Y.Offset),
			}
		end
		bindings[`{path}/Button/Progress`].Text = function()
			const discovered = countIndex(mutation)
			return `{discovered}/{total}`
		end
		bindings[`{path}/Button/Badge`] = {
			Visible = function()
				const _, unclaimed = countIndex(mutation)
				return unclaimed > 0
			end,
		}
	end
	return bindings
end

--[[
	Whether the one-time Starter Pack can still be bought. False until the
	data loads.
]]
function Module.canBuyStarterPack(): boolean
	return field("StarterPackBought") == false
end

-- The reward cards keep the design's text, which matches MarketplaceConfig.
local function starterPack(layout: Node): Bindings
	const buyPath = "StarterPackPopup/Window/Buy/Button"
	const isBought = isStarterPackBought
	const buy = grayWhen(nodeAt(layout, buyPath).Properties, isBought)
	buy.Activated = function()
		if not isBought() then
			promptProduct("StarterPack")
		end
	end
	const bindings: Bindings = {
		[buyPath] = buy,
		["StarterPackPopup/Window/MaybeLater/Button"] = {
			Activated = function()
				InterfaceClientService:CloseWindow()
			end,
		},
	}
	const price = priceText("Product", "StarterPack")
	bindRobuxButton(bindings, layout, buyPath, function()
		return if isBought() then "Owned" else price()
	end)
	return bindings
end

--[[
	The bindings for a window, or nil when it has none yet. Call it inside a
	vide scope.
]]
function Module.forWindow(name: string, layout: Node): Bindings?
	if name == "DailyRewards" then
		return dailyRewards(layout)
	elseif name == "GroupReward" then
		return groupReward(layout)
	elseif name == "Favorite" then
		return favorite()
	elseif name == "Index" then
		return index(layout)
	elseif name == "OfflineEarnings" then
		return offlineEarnings(layout)
	elseif name == "Rebirth" then
		return rebirth(layout)
	elseif name == "Settings" then
		return settings(layout)
	elseif name == "Titles" then
		return titles(layout)
	elseif name == "GiftPicker" then
		return giftPicker(layout)
	elseif name == "Profile" then
		return ProfileWindow.bindings(layout)
	elseif name == "EditProfile" then
		return EditProfileWindow.bindings(layout)
	elseif name == "FloorManager" then
		return FloorManagerWindow.bindings(layout, fields.Managers)
	elseif name == "Floors" then
		return FloorsWindow.bindings(function()
			return field("Factory")
		end, function()
			return field("Coins") or 0
		end, function()
			return field("Level") or 1
		end)
	elseif name == "Shop" then
		return shop(layout)
	elseif name == "StarterPack" then
		return starterPack(layout)
	end
	return MachineWindows.bindings(name, layout)
end

--[[
	Mirrors the player's data into the windows and opens Offline Earnings
	when the player earned while away. Call once, after the data loads.
]]
function Module.connect(data: any)
	for name, value in fields do
		value(data[name]())
		data[name].Changed(function()
			value(data[name]())
		end)
	end
	const player = Players.LocalPlayer
	for _, key in PRICED_PASSES do
		local function refreshOwned()
			const owned = table.clone(ownedPasses())
			owned[key] = MarketplaceClientService:OwnsPass(key)
			ownedPasses(owned)
		end
		player
			:GetAttributeChangedSignal(MarketplaceClientService.PASS_ATTRIBUTE_PREFIX .. key)
			:Connect(refreshOwned)
		refreshOwned()
	end
	local function loadPrice(kind: "Pass" | "Product", key: string)
		task.spawn(function()
			const price = MarketplaceClientService:GetPriceAsync(kind, key)
			const loaded = table.clone(prices())
			loaded[`{kind}:{key}`] = price :: any
			prices(loaded)
		end)
	end
	for _, key in PRICED_PASSES do
		loadPrice("Pass", key)
	end
	for _, key in PRICED_PRODUCTS do
		loadPrice("Product", key)
	end
	task.spawn(function()
		-- Errors when Roblox's web API is down; packs then stay blocked.
		const isKnown, policy = pcall(function(): any
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		if isKnown then
			arePacksBlocked(policy.ArePaidRandomItemsRestricted == true)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			now(os.time())
		end
	end)
	if data.OfflineEarnings.Pending() > 0 then
		InterfaceClientService:OpenWindow("OfflineEarnings")
	end
end

return Module
