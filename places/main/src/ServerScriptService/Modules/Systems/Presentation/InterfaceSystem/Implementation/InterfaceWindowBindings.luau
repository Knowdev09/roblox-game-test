--!strict

--[[
	Fills the windows with the player's data and wires their buttons to the
	game systems. The windows show the design's sample contents until
	connect() hands over the player's data.
]]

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
const RebirthClientService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/RebirthSystem/SystemPackage/RebirthClientService"
)
const SettingsClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/SettingsSystem/SystemPackage/SettingsClientService"
)
const TitleClientService = require(
	"@game/ServerScriptService/Modules/Systems/Social/TitleSystem/SystemPackage/TitleClientService"
)

const TitlesLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Titles")

const MarketplaceConfig = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MarketplaceSystem/Implementation/MarketplaceConfig"
)

const InterfaceClientService = require("../SystemPackage/InterfaceClientService")
const InterfaceFormat = require("../SystemPackage/InterfaceFormat")
const InterfaceLayout = require("../SystemPackage/InterfaceLayout")

const DailyRewardSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/DailyRewardSystem/SystemPackage/DailyRewardSharedService"
)
const OfflineEarningsSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/OfflineEarningsSystem/SystemPackage/OfflineEarningsSharedService"
)
const RebirthSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/RebirthSystem/SystemPackage/RebirthSharedService"
)
const RewardTypes =
	require("@game/ServerScriptService/Modules/Systems/Core/RewardSystem/SystemPackage/RewardTypes")
const TitleSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Social/TitleSystem/SystemPackage/TitleSharedService"
)

const changed = Vide.changed
const source = Vide.source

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
}
const SETTING_KEYS = { "Music", "SoundEffects", "LowGraphics", "HideOtherPlots", "Notifications" }
-- Roblox fonts draw this private-use character as the Robux symbol.
const ROBUX = utf8.char(0xE002)
const TITLE_ROWS = 5
-- Height of the dark lip at the bottom of the gray button art.
const FLOOR_BUTTON_LIP = 8
const TYCOON_ROW_TINT = Color3.fromRGB(255, 214, 60)
-- The potion cards shrink their icon and text to fit a Use button under
-- each Buy button.
const POTION_CARD_PARTS: { [string]: { Position: UDim2, Size: UDim2 } } = {
	Icon = { Position = UDim2.fromOffset(10, 8), Size = UDim2.fromOffset(60, 60) },
	Title = { Position = UDim2.fromOffset(78, 12), Size = UDim2.fromOffset(206, 26) },
	Desc = { Position = UDim2.fromOffset(78, 40), Size = UDim2.fromOffset(206, 24) },
	Buy15 = { Position = UDim2.fromOffset(10, 72), Size = UDim2.fromOffset(130, 44) },
	Buy30 = { Position = UDim2.fromOffset(150, 72), Size = UDim2.fromOffset(130, 44) },
}
const POTION_USE_TOP = 120
const POTION_USE_SIZE = UDim2.fromOffset(130, 40)
const POTION_USE_TEXT_SIZE = 18
const DAILY_DAYS = 7

const CODE_MESSAGES = {
	Redeemed = "Code redeemed!",
	Invalid = "That code doesn't exist",
	AlreadyRedeemed = "You already used that code",
	Expired = "That code has expired",
	TryAgain = "Slow down, try again",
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

-- The player's data, by field, once loaded. nil until then.
const fields: { [string]: Vide.Source<any> } = {}
for _, field in MIRRORED_FIELDS do
	fields[field] = source(nil :: any)
end
-- os.time, ticking every second, for countdowns.
const now = source(os.time())
-- Robux prices by "Pass:Key" or "Product:Key", filled in by connect().
const prices = source({} :: { [string]: number })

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
}

local function field(name: string): any
	return fields[name]()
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

local function nodeAt(layout: Node, path: string): Node
	const node = InterfaceLayout.find(layout, path)
	if not node then
		error(`Layout {layout.Name} has no part at "{path}"`)
	end
	return node
end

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
	bindings[`{buttonPath}/Icon`] = { Visible = false }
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

local function dailyRewards(layout: Node): Bindings
	local function claimState()
		const daily = field("DailyReward")
		return DailyRewardSharedService.getClaimState(
			if daily then daily.Claimed else 0,
			if daily then daily.LastClaim else 0,
			now(),
			DailyRewardSharedService:GetSettings()
		)
	end

	-- The Daily Rewards design has no waiting look for Claim, so it borrows
	-- the gray button of the Titles design, stretched by its middle.
	const claimNode = nodeAt(layout, "DailyRewards/Window/Claim/Button").Properties
	const grayNode =
		nodeAt(TitlesLayout, "Titles/Window/List/Title1/Background/Equip/Button").Properties
	const graySize = grayNode.ImageRectSize :: Vector2
	local function isWaiting(): boolean
		return field("DailyReward") ~= nil and not claimState().CanClaim
	end

	const bindings: Bindings = {
		["DailyRewards/Window/Claim/Button"] = {
			Image = function()
				return if isWaiting() then grayNode.Image else claimNode.Image
			end,
			ImageRectOffset = function()
				return if isWaiting() then grayNode.ImageRectOffset else claimNode.ImageRectOffset
			end,
			ImageRectSize = function()
				return if isWaiting() then graySize else claimNode.ImageRectSize
			end,
			ScaleType = function()
				return if isWaiting() then Enum.ScaleType.Slice else Enum.ScaleType.Stretch
			end,
			SliceCenter = Rect.new(16, 16, graySize.X - 16, graySize.Y - 16),
			Activated = function()
				const day = DailyRewardClientService:ClaimAsync()
				if day then
					notify("Success", `Day {day} reward claimed!`)
				else
					notify("Error", "Come back later for your next reward")
				end
			end,
		},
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
			bindings[`{path}/Reward`] = { Text = formatReward(rewards[day]) }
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

local function codes(): Bindings
	local typed = ""
	const result = source("")
	return {
		["Codes/Window/Input/TextBox"] = {
			changed("Text", function(text: string)
				typed = text
			end),
		},
		["Codes/Window/Redeem/Button"] = {
			Activated = function()
				const outcome = CodesClientService:RedeemAsync(typed)
				result(CODE_MESSAGES[outcome] or "")
				notify(if outcome == "Redeemed" then "Success" else "Error", result())
			end,
		},
		["Codes/Window/Result"] = { Text = result },
	}
end

local function groupReward(): Bindings
	return {
		["GroupReward/Window/Claim/Button"] = {
			Activated = function()
				const outcome = GroupRewardClientService:ClaimAsync()
				notify(if outcome == "Claimed" then "Success" else "Error", GROUP_MESSAGES[outcome])
			end,
		},
		["GroupReward/Window/Status"] = {
			Text = function()
				return if field("GroupRewardClaimed")
					then "Reward claimed, thanks for joining!"
					else "Join the group, then claim your reward"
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

local function rebirth(): Bindings
	local function rebirths(): number
		return field("Rebirths") or 0
	end
	local function cost(): number
		return RebirthSharedService.getCost(rebirths(), RebirthSharedService:GetSettings())
	end
	const path = "Rebirth/Window/Requirements/List/Cash/Background"
	return {
		["Rebirth/Window/Subtitle"] = {
			Text = function()
				return `Rebirth {rebirths()}  >  {rebirths() + 1}`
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
		},
		["Rebirth/Window/Rewards/List/StarterCash/Background/Text"] = {
			Text = `{InterfaceFormat.formatCash(RebirthSharedService:GetSettings().StarterCash)} cash`,
		},
		["Rebirth/Window/Rebirth/Button"] = {
			Activated = function()
				InterfaceClientService:Confirm(
					"Rebirth? Your cash goes back to the start.",
					function()
						if RebirthClientService:RebirthAsync() then
							notify("Success", `Rebirth {rebirths()} reached!`)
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
			const values = field("Settings")
			return values ~= nil and values[key] == true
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

local function titles(layout: Node): Bindings
	const bindings: Bindings = {}
	-- The design draws title 1 equipped, title 2 ready to equip and title 4
	-- locked (with a lock icon beside a narrower label).
	const list = "Titles/Window/List"
	const plainRect = rectOf(layout, `{list}/Title1/Background/Equip/Button`)
	const equipRect = rectOf(layout, `{list}/Title2/Background/Equip/Button`)
	const lockNode = nodeAt(layout, `{list}/Title4/Background/Equip/Button/Icon`)
	-- The export cut Title5's row art short (no bottom border, Bugs #11), so
	-- it borrows Title1's gray row, tinted yellow.
	const fullRow = nodeAt(layout, `{list}/Title1/Background`).Properties
	bindings[`{list}/Title5/Background`] = {
		ImageColor3 = TYCOON_ROW_TINT,
		ImageRectOffset = fullRow.ImageRectOffset,
		ImageRectSize = fullRow.ImageRectSize,
	}
	const plainLabel = nodeAt(layout, `{list}/Title1/Background/Equip/Button/Label`).Properties
	const lockedLabel = nodeAt(layout, `{list}/Title4/Background/Equip/Button/Label`).Properties
	for row, title in TitleSharedService:GetTitles() do
		if row > TITLE_ROWS then
			break
		end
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

--[[
	A Use button for a stored potion, under its Buy button. It borrows the
	Titles design's Equip button: colored while the player has one, gray
	when none are left.
]]
local function potionUseButton(key: string, potion: string, minutes: number, x: number): Instance
	const equipPath = "Titles/Window/List/Title2/Background/Equip"
	const holder = table.clone(nodeAt(TitlesLayout, equipPath))
	holder.Name = `Use{minutes}`
	holder.Properties = table.clone(holder.Properties)
	holder.Properties.Position = UDim2.fromOffset(x, POTION_USE_TOP)
	holder.Properties.Size = POTION_USE_SIZE
	const readyRect = rectOf(TitlesLayout, `{equipPath}/Button`)
	const emptyRect = rectOf(TitlesLayout, "Titles/Window/List/Title1/Background/Equip/Button")
	const artSize = nodeAt(TitlesLayout, `{equipPath}/Button`).Properties.ImageRectSize :: Vector2
	const useBox = faceBox(TitlesLayout, equipPath)

	local function count(): number
		const potions = field("Potions")
		return if potions then potions[key] or 0 else 0
	end

	return InterfaceLayout.render(holder, {
		Button = {
			Activated = function()
				if count() < 1 then
					notify("Info", "Buy a potion first, then use it here")
				elseif BoostClientService:UsePotionAsync(key) then
					notify("Success", `2x {potion} for {minutes} more minutes!`)
				else
					notify("Error", "Couldn't use the potion, try again")
				end
			end,
			ImageRectOffset = function()
				return if count() > 0 then readyRect else emptyRect
			end,
			ScaleType = Enum.ScaleType.Slice,
			SliceCenter = Rect.new(16, 16, artSize.X - 16, artSize.Y - 16),
		},
		["Button/Label"] = {
			Position = useBox.Position,
			Size = useBox.Size,
			Text = function()
				return `Use ({count()})`
			end,
			TextSize = POTION_USE_TEXT_SIZE,
		},
	})
end

--[[
	The export cut Floor4 short (50 of 76 px), with half its locked button.
	It takes Floor3's row size and art, and the Titles design's gray button,
	stretched by its middle, with the lock icon centered on it.
]]
local function floors(layout: Node): Bindings
	const list = "Floors/Window/List"
	const row = nodeAt(layout, `{list}/Floor3`).Properties
	const background = nodeAt(layout, `{list}/Floor3/Background`).Properties
	const go = nodeAt(layout, `{list}/Floor3/Background/Go`).Properties
	const gray =
		nodeAt(TitlesLayout, "Titles/Window/List/Title1/Background/Equip/Button").Properties
	const graySize = gray.ImageRectSize :: Vector2
	const goSize = go.Size :: UDim2
	const icon = nodeAt(layout, `{list}/Floor4/Background/Go/Button/Icon`).Properties
	const iconSize = (icon.Size :: UDim2).X.Offset
	return {
		[`{list}/Floor4`] = { Size = row.Size },
		[`{list}/Floor4/Background`] = {
			ImageRectOffset = background.ImageRectOffset,
			ImageRectSize = background.ImageRectSize,
		},
		[`{list}/Floor4/Background/Go`] = { Position = go.Position, Size = go.Size },
		[`{list}/Floor4/Background/Go/Button`] = {
			Image = gray.Image,
			ImageRectOffset = gray.ImageRectOffset,
			ImageRectSize = graySize,
			ScaleType = Enum.ScaleType.Slice,
			SliceCenter = Rect.new(16, 16, graySize.X - 16, graySize.Y - 16),
		},
		-- Centered over the button's face, above its bottom lip.
		[`{list}/Floor4/Background/Go/Button/Icon`] = {
			Position = UDim2.fromOffset(
				(goSize.X.Offset - iconSize) / 2,
				(goSize.Y.Offset - FLOOR_BUTTON_LIP - iconSize) / 2
			),
		},
	}
end

local function shop(layout: Node): Bindings
	const bindings: Bindings = {}
	const list = "Shop/Window/List"
	for _, potion in { "Cash", "Luck" } do
		const card = `{list}/PotionRow/{potion}Potion/Background`
		for part, placement in POTION_CARD_PARTS do
			bindings[`{card}/{part}`] = table.clone(placement)
		end
		const useButtons = {}
		for column, minutes in { 15, 30 } do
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
			const x = (POTION_CARD_PARTS[`Buy{minutes}`].Position :: UDim2).X.Offset
			useButtons[column] = potionUseButton(key, potion, minutes, x)
		end
		-- Number keys add children.
		bindings[card] = useButtons
	end
	const passRows: { [string]: string } = {
		VIP = "PassRow1",
		DoubleCash = "PassRow1",
		DoubleLuck = "PassRow2",
		Steal = "PassRow2",
		Masters = "MastersRow",
	}
	for pass, row in passRows do
		bindings[`{list}/{row}/{pass}/Background/Buy/Button`] = {
			Activated = function()
				promptPass(pass)
			end,
		}
		bindRobuxButton(
			bindings,
			layout,
			`{list}/{row}/{pass}/Background/Buy/Button`,
			priceText("Pass", pass)
		)
		-- Gifting needs a player picker the design doesn't have yet.
		bindings[`{list}/{row}/{pass}/Background/Gift/Button`] = {
			Activated = function()
				notify("Info", "Gifting is coming soon")
			end,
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
		-- shortcut: shows the minimum payout; show minutes of the player's
		-- income once the factory replicates its income to the client.
		bindings[`{list}/CashRow/{bundle}/Background/Amount`] = {
			Text = InterfaceFormat.formatCash(MarketplaceConfig.CashBundles[bundle].MinimumCash),
		}
	end
	const mastersCash = MarketplaceConfig.PassRewards.Masters[1]
	if mastersCash then
		bindings[`{list}/MastersRow/Masters/Background/Perk3`] = {
			Text = `+{formatReward(mastersCash)} cash instantly`,
		}
	end
	return bindings
end

local function starterPack(layout: Node): Bindings
	const bindings: Bindings = {
		["StarterPack/Window/Buy/Button"] = {
			Activated = function()
				promptProduct("StarterPack")
			end,
		},
	}
	bindRobuxButton(
		bindings,
		layout,
		"StarterPack/Window/Buy/Button",
		priceText("Product", "StarterPack")
	)
	-- The design has one label per reward kind.
	for _, reward in MarketplaceConfig.StarterPack do
		if reward.Kind == "Cash" then
			bindings["StarterPack/Window/Cash/Label"] = { Text = `{formatReward(reward)} Cash` }
		elseif reward.Kind == "Boost" then
			bindings["StarterPack/Window/Potion/Label"] = { Text = formatReward(reward) }
		end
	end
	return bindings
end

--[[
	The bindings for a window, or nil when it has none yet. Call it inside a
	vide scope.
]]
function Module.forWindow(name: string, layout: Node): Bindings?
	if name == "DailyRewards" then
		return dailyRewards(layout)
	elseif name == "Codes" then
		return codes()
	elseif name == "GroupReward" then
		return groupReward()
	elseif name == "OfflineEarnings" then
		return offlineEarnings(layout)
	elseif name == "Rebirth" then
		return rebirth()
	elseif name == "Settings" then
		return settings(layout)
	elseif name == "Titles" then
		return titles(layout)
	elseif name == "Floors" then
		return floors(layout)
	elseif name == "Shop" then
		return shop(layout)
	elseif name == "StarterPack" then
		return starterPack(layout)
	end
	return nil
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
	task.spawn(function()
		const loaded: { [string]: number } = {}
		for _, key in PRICED_PASSES do
			loaded[`Pass:{key}`] = MarketplaceClientService:GetPriceAsync("Pass", key) :: any
		end
		for _, key in PRICED_PRODUCTS do
			loaded[`Product:{key}`] = MarketplaceClientService:GetPriceAsync("Product", key) :: any
		end
		prices(loaded)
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
