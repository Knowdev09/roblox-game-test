--!strict

--[[
	The roll: the HUD around the Roll button, and the reels that play each roll
	the server sends. A reel spins down and stops on what the server picked; a
	tile it lands on stays to the left while the next reel spins beside it.
	Four Bonuses in a row play the ultra intro, then a gold reel. Hide moves
	the reels to a small strip at the top.
]]

const RunService = game:GetService("RunService")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const FactorySharedService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FactorySystem/SystemPackage/FactorySharedService"
)
const PlotClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/PlotSystem/SystemPackage/PlotClientService"
)
const SoundClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/SoundSystem/SystemPackage/SoundClientService"
)

const HudExtras = require("./HudExtras")
const InterfaceClientService = require("../SystemPackage/InterfaceClientService")
const InterfaceFormat = require("../SystemPackage/InterfaceFormat")
const InterfaceLayout = require("../SystemPackage/InterfaceLayout")
const InterfaceScreen = require("../SystemPackage/InterfaceScreen")

const Hud3Layout = require("@game/ServerScriptService/Modules/InterfaceLayouts/HUD3")
const MiniReelLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/MiniReel")
const ReelItemsLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/ReelItems")
const RollOverlayLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/RollOverlay")
const UltraReelLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/UltraReel")
const UltraRollLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/UltraRoll")

const cleanup = Vide.cleanup
const create = Vide.create
const source = Vide.source
const spring = Vide.spring
const values = Vide.values

type Node = InterfaceLayout.Node
type RollTile = FactorySharedService.RollTile

-- Design pixels between two entries of a reel, and between two reels.
const ENTRY_GAP = 216
const COLUMN_GAP = 260
-- The reel templates are drawn larger than the reels show them.
const BIG_SCALE = 0.85
const MINI_SCALE = 0.4
-- Entries a reel passes before it lands, and those drawn above the landing.
const RUN_LENGTH = 26
const PAST_LANDING = 3
-- Entries this many gaps from the middle are drawn.
const BIG_REACH = 2.6
const MINI_REACH = 1.3
const LAND_POP = 1.3
const POP_PERIOD = 0.3
const POP_DAMPING = 0.5
-- Seconds between a landed tile and the next reel, a landed brainrot shown,
-- and the ultra intro.
const TILE_PAUSE = 0.35
const HOLD_SECONDS = 1.4
const ULTRA_INTRO_SECONDS = 2.2
-- Each Bonus of the intro pops in this long after the one before.
const BONUS_STAGGER = 0.2
const RAYS_SPEED = 40
-- Tiles on the way to the landing, so they turn up between rolls too.
const FILLER_LUCK_CHANCE = 0.08
const FILLER_BONUS_CHANCE = 0.06
const DISPLAY_ORDER = 21
const HOME_GAP = 8

-- One place on a reel: a brainrot, or a tile with the luck it shows.
type Entry = {
	Kind: RollTile,
	Key: string?,
	Luck: number,
}
type Column = {
	Entries: { Entry },
	-- The place of the entry it stops on.
	Landing: number,
	Floor: number,
	-- Design pixels it has turned so far.
	Shift: Vide.Source<number>,
	HasLanded: Vide.Source<boolean>,
}
type Phase = "Idle" | "Spinning" | "Intro" | "Done"

local Module = {}

const columns = source({} :: { Column })
const phase = source("Idle" :: Phase)
const isUltra = source(false)
const isHidden = source(false)
const isAuto = source(false)
const introAge = source(0)
const rayAngle = source(0)
const random = Random.new()

--[[
	Whether a roll is playing.
]]
function Module.isRolling(): boolean
	return phase() ~= "Idle"
end

function Module.isAuto(): boolean
	return isAuto()
end

-- Whether the full-screen reel covers the HUD.
local function isOverlayShown(): boolean
	return phase() ~= "Idle" and not isHidden()
end

-- "1.7", "10", "2.5K": how many rolls one of these takes.
local function shortCount(count: number): string
	if count < 10 then
		return string.format("%.1f", count)
	elseif count < 1000 then
		return tostring(math.floor(count))
	end
	return string.sub(InterfaceFormat.formatCash(count), 2)
end

local function oddsText(entry: Entry, floor: number): string
	const brainrot = if entry.Key then BrainrotCatalog.getEntry(entry.Key) else nil
	const place = if brainrot
		then table.find(FactorySharedService.getPool(floor) or {}, brainrot.Name)
		else nil
	const chance = if place then FactorySharedService.getPoolChances(entry.Luck)[place] else nil
	return if chance and chance > 0 then `1 / {shortCount(1 / chance)}` else ""
end

local function fillerEntry(floor: number, luck: number, isUltraReel: boolean): Entry
	if not isUltraReel then
		const roll = random:NextNumber()
		if roll < FILLER_LUCK_CHANCE then
			return { Kind = "Luck", Luck = 2 ^ random:NextInteger(1, 7) }
		elseif roll < FILLER_LUCK_CHANCE + FILLER_BONUS_CHANCE then
			return { Kind = "Bonus", Luck = luck }
		end
	end
	const name = if isUltraReel
		then FactorySharedService.rollUltra(floor, random:NextNumber(), 1)
		else FactorySharedService.rollBrainrot(floor, random:NextNumber(), 1)
	return { Kind = "Brainrot", Key = BrainrotCatalog.entryKey("Normal", name or ""), Luck = luck }
end

-- Spins a new reel beside the ones that landed, and waits until it stops.
local function spinAsync(landing: Entry, floor: number, isUltraReel: boolean)
	const entries = {}
	for index = 1, RUN_LENGTH + PAST_LANDING do
		entries[index] = if index == RUN_LENGTH
			then landing
			else fillerEntry(floor, landing.Luck, isUltraReel)
	end
	const column: Column = {
		Entries = entries,
		Landing = RUN_LENGTH,
		Floor = floor,
		Shift = source(0),
		HasLanded = source(false),
	}
	const all = table.clone(columns())
	table.insert(all, column)
	columns(all)

	const distance = (RUN_LENGTH - 1) * ENTRY_GAP
	const started = os.clock()
	local passed = 0
	while true do
		const progress = math.min((os.clock() - started) / FactorySharedService.RollSeconds, 1)
		-- Fast at first, then slowing into the landing.
		const shift = distance * (1 - (1 - progress) ^ 4)
		column.Shift(shift)
		const nowPassed = math.floor(shift / ENTRY_GAP + 0.5)
		if nowPassed > passed then
			passed = nowPassed
			SoundClientService:Play("Hover")
		end
		if progress >= 1 then
			break
		end
		RunService.RenderStepped:Wait()
	end
	column.HasLanded(true)
end

--[[
	Plays a roll the server made, then calls finished.
]]
function Module.play(result: FactorySharedService.RollResult, finished: () -> ())
	task.spawn(function()
		columns({})
		isUltra(false)
		phase("Spinning")
		local chain: FactorySharedService.RollChain = { Luck = 1, Bonuses = 0 }
		for _, tile in result.Tiles do
			chain = FactorySharedService.addRollTile(chain, tile :: RollTile)
			spinAsync({ Kind = tile :: RollTile, Luck = chain.Luck }, result.Floor, false)
			SoundClientService:Play("Unlock")
			task.wait(TILE_PAUSE)
		end
		if result.IsUltra then
			phase("Intro")
			isUltra(true)
			introAge(0)
			SoundClientService:Play("Rebirth")
			const started = os.clock()
			while os.clock() - started < ULTRA_INTRO_SECONDS do
				introAge(os.clock() - started)
				RunService.RenderStepped:Wait()
			end
			columns({})
			phase("Spinning")
		end
		spinAsync(
			{ Kind = "Brainrot", Key = result.Key, Luck = chain.Luck },
			result.Floor,
			result.IsUltra
		)
		SoundClientService:Play("Success")
		phase("Done")
		task.wait(HOLD_SECONDS)
		phase("Idle")
		isUltra(false)
		columns({})
		finished()
	end)
end

-- The template a reel entry is drawn from.
local function templateOf(entry: Entry): Node
	local name = "Bonus"
	if entry.Kind == "Luck" then
		name = if entry.Luck >= 128 then "Luck128" elseif entry.Luck >= 16 then "Luck16" else "Luck2"
	elseif entry.Kind == "Brainrot" then
		const brainrot = if entry.Key then BrainrotCatalog.getEntry(entry.Key) else nil
		name = if brainrot then brainrot.Rarity else "Common"
	end
	return InterfaceLayout.find(ReelItemsLayout :: any, name)
		or InterfaceLayout.find(ReelItemsLayout :: any, "Common") :: Node
end

local function entryView(
	column: Column,
	index: number,
	isLatest: () -> boolean,
	scale: number,
	reach: number
): Instance
	const entry = column.Entries[index]
	local function offset(): number
		return (column.Landing - index) * ENTRY_GAP
			- (column.Landing - 1) * ENTRY_GAP
			+ column.Shift()
	end
	const isLanding = index == column.Landing
	const pop = spring(function()
		return if isLanding and column.HasLanded() then LAND_POP else 1
	end, POP_PERIOD, POP_DAMPING)

	const bindings: InterfaceLayout.Bindings = {
		[""] = {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.new(0.5, 0, 0.5, offset() * scale)
			end,
			Visible = function()
				if not isLatest() then
					return isLanding
				end
				return math.abs(offset()) < reach * ENTRY_GAP
			end,
			ZIndex = if isLanding then 2 else 1,
		},
		UIScale = {
			Scale = function()
				return scale * pop()
			end,
		},
	}
	if entry.Kind == "Brainrot" then
		const brainrot = if entry.Key then BrainrotCatalog.getEntry(entry.Key) else nil
		bindings.Picture = {
			Image = if brainrot
				then BrainrotCatalog.picture(brainrot.Mutation, brainrot.Name)
				else "",
			ImageRectOffset = Vector2.zero,
			ImageRectSize = Vector2.zero,
		}
		bindings.Name = { Text = if brainrot then brainrot.Name else "" }
		bindings.Odds = { Text = oddsText(entry, column.Floor) }
	elseif entry.Kind == "Luck" then
		bindings.Multiplier = { Text = `x{entry.Luck}` }
	end
	return InterfaceLayout.render(templateOf(entry), bindings)
end

-- Every reel of the roll, side by side, the newest in the middle.
local function reels(scale: number, reach: number): () -> { Instance }
	return values(columns, function(column: Column, place: () -> number)
		local function isLatest(): boolean
			return place() == #columns()
		end
		const views = {}
		for index in column.Entries do
			table.insert(views, entryView(column, index, isLatest, scale, reach))
		end
		return create("Frame")({
			Name = "Column",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Position = function()
				return UDim2.new(0.5, (place() - #columns()) * COLUMN_GAP * scale, 0.5, 0)
			end,
			Size = UDim2.fromScale(1, 1),

			views,
		})
	end)
end

-- Turns the rays while something shows them.
local function turnRays()
	cleanup(RunService.Heartbeat:Connect(function(deltaTime: number)
		if isUltra() then
			rayAngle((rayAngle() + RAYS_SPEED * deltaTime) % 360)
		end
	end))
end

--[[
	The full-screen reel, with Auto and Hide.
]]
function Module.overlay(): Instance
	const layout = InterfaceLayout.withoutItems(RollOverlayLayout :: any, "Reel")
	return InterfaceLayout.screen({
		Layout = layout,
		Visible = function()
			return isOverlayShown() and not isUltra()
		end,
		DisplayOrder = DISPLAY_ORDER,
		Bindings = {
			Reel = { reels(BIG_SCALE, BIG_REACH) },
			["Auto/On"] = { Visible = isAuto },
			["Auto/Off"] = {
				Visible = function()
					return not isAuto()
				end,
			},
			["Auto/On/Button"] = {
				Activated = function()
					isAuto(false)
				end,
			},
			["Auto/Off/Button"] = {
				Activated = function()
					isAuto(true)
				end,
			},
			["Hide/Button/Button"] = {
				Activated = function()
					isHidden(true)
				end,
			},
		},
	})
end

--[[
	The ultra intro, then the gold reel.
]]
function Module.ultra(): Instance
	turnRays()
	local function badgeScale(place: number): () -> number
		return function()
			const age = introAge() - (place - 1) * BONUS_STAGGER
			return math.clamp(age / BONUS_STAGGER, 0, 1)
		end
	end
	const titleScale = spring(function()
		return if phase() == "Intro" and introAge() > 4 * BONUS_STAGGER then 1 else 0.2
	end, POP_PERIOD, POP_DAMPING)
	const introBindings: InterfaceLayout.Bindings = {
		Rays = { Rotation = rayAngle },
		["Title/UIScale"] = { Scale = titleScale },
		["Subtitle/UIScale"] = { Scale = titleScale },
	}
	for place = 1, FactorySharedService.UltraBonuses do
		introBindings[`Bonus{place}/UIScale`] = { Scale = badgeScale(place) }
	end
	return create("Frame")({
		Name = "Ultra",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = DISPLAY_ORDER,

		InterfaceLayout.screen({
			Layout = UltraRollLayout :: any,
			Visible = function()
				return phase() == "Intro" and not isHidden()
			end,
			Bindings = introBindings,
		}),
		InterfaceLayout.screen({
			Layout = InterfaceLayout.withoutItems(UltraReelLayout :: any, "Reel"),
			Visible = function()
				return isUltra() and phase() ~= "Intro" and isOverlayShown()
			end,
			Bindings = {
				Rays = { Rotation = rayAngle },
				Reel = { reels(BIG_SCALE, BIG_REACH) },
			},
		}),
	})
end

--[[
	The small reel at the top while the full one is hidden. Tapping it brings
	the full one back.
]]
function Module.mini(): Instance
	return InterfaceLayout.screen({
		Layout = InterfaceLayout.withoutItems(MiniReelLayout :: any, "MiniReel/Reel"),
		Visible = function()
			return phase() ~= "Idle" and isHidden()
		end,
		DisplayOrder = DISPLAY_ORDER,
		Bindings = {
			["MiniReel/Reel"] = { reels(MINI_SCALE, MINI_REACH) },
			MiniReel = {
				create("TextButton")({
					Name = "Show",
					BackgroundTransparency = 1,
					Size = UDim2.fromScale(1, 1),
					Text = "",
					ZIndex = 5,
					Activated = function()
						isHidden(false)
					end,
				}),
			},
		},
	})
end

export type HudProps = {
	Cash: () -> number,
	Tokens: () -> number,
	-- The luck multiplier of every source together.
	Luck: () -> number,
	-- The floor whose pool the player rolls, as the Floors window numbers it.
	PoolNumber: () -> number,
	UpgradeCount: () -> number,
	Roll: () -> (),
	OpenPool: () -> (),
	OpenUpgrades: () -> (),
}

-- Menu buttons that open a window of the same name.
const MENU_WINDOWS = { "Shop", "Rebirth", "Index", "Floors" }

--[[
	The HUD: cash and tokens on the left, windows on the right, the Roll
	button between Backpack and Upgrade at the bottom, and luck and roll speed
	in the bottom left. It makes way for the full-screen reel.
]]
function Module.hud(props: HudProps): Instance
	local function isPartShown(part: string): () -> boolean
		return function()
			return InterfaceClientService:IsHudPartShown(part) and not isOverlayShown()
		end
	end
	local function rollState(state: string): () -> boolean
		return function()
			if Module.isRolling() then
				return state == "RollPressed"
			end
			return state == (if props.Tokens() > 0 then "Roll" else "RollEmpty")
		end
	end

	const bindings: InterfaceLayout.Bindings = {
		[""] = {
			Visible = function()
				return not InterfaceClientService:IsHudCovered()
			end,
			-- The mini reel takes Home's spot at the top while it runs.
			create("Frame")({
				Name = "HomeHolder",
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				Visible = function()
					return phase() == "Idle"
				end,

				HudExtras.home({
					Activated = function()
						PlotClientService:GoHome()
					end,
					Position = function()
						return UDim2.new(0.5, 0, 0, InterfaceScreen.topbarHeight() + HOME_GAP)
					end,
				}),
			}),
		},
		Currency = { Visible = isPartShown("Currencies") },
		["Currency/Cash/Amount"] = {
			Text = function()
				return InterfaceFormat.formatCash(props.Cash())
			end,
		},
		["Currency/Tokens/Amount"] = {
			Text = function()
				return string.sub(InterfaceFormat.formatCash(props.Tokens()), 2)
			end,
		},
		Menu = { Visible = isPartShown("Menu") },
		["Menu/Floors"] = { Visible = isPartShown("Floors") },
		Bottom = { Visible = isPartShown("Roll") },
		["Bottom/Pool/Button/Label"] = {
			Text = function()
				return `Floor {props.PoolNumber()}`
			end,
		},
		["Bottom/Pool/Button"] = { Activated = props.OpenPool },
		["Bottom/Backpack/Button"] = {
			Activated = function()
				InterfaceClientService:ToggleWindow("Backpack")
			end,
		},
		["Bottom/Upgrade/Button"] = { Activated = props.OpenUpgrades },
		["Bottom/Upgrade/Button/Badge"] = {
			Visible = function()
				return props.UpgradeCount() > 0
			end,
		},
		["Bottom/Upgrade/Button/Badge/Count"] = {
			Text = function()
				return tostring(props.UpgradeCount())
			end,
		},
		Stats = { Visible = isPartShown("Status") },
		["Stats/Luck/Value"] = {
			Text = function()
				return `x{math.floor(props.Luck() * 10 + 0.5) / 10}`
			end,
		},
		["Stats/RollSpeed/Value"] = { Text = `{FactorySharedService.RollSeconds}s` },
	}
	for _, state in { "Roll", "RollEmpty", "RollPressed" } do
		bindings[`Bottom/RollStates/{state}`] = { Visible = rollState(state) }
	end
	bindings["Bottom/RollStates/Roll/Button"] = { Activated = props.Roll }
	bindings["Bottom/RollStates/RollEmpty/Button"] = { Activated = props.Roll }
	for _, name in MENU_WINDOWS do
		bindings[`Menu/{name}/Button`] = {
			Activated = function()
				InterfaceClientService:ToggleWindow(name)
			end,
		}
	end
	return InterfaceLayout.screen({
		Layout = Hud3Layout :: any,
		Bindings = bindings,
		DisplayOrder = 0,
	})
end

return Module
