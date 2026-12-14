--!strict

--[[
	The windows and reveals of the machines in the headquarters: the mutation
	machine, the brainrot capsules and the daily wheel.
]]

const Players = game:GetService("Players")
const RunService = game:GetService("RunService")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const InventorySharedService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/InventorySystem/SystemPackage/InventorySharedService"
)
const MachineClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/MachineSystem/SystemPackage/MachineClientService"
)
const MarketplaceClientService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/MarketplaceSystem/SystemPackage/MarketplaceClientService"
)
const RewardTypes =
	require("@game/ServerScriptService/Modules/Systems/Core/RewardSystem/SystemPackage/RewardTypes")

const CapsuleRevealLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/CapsuleReveal")
const MutationRevealLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/MutationReveal")
const ShopLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Shop")

const InterfaceClientService = require("../SystemPackage/InterfaceClientService")
const InterfaceFormat = require("../SystemPackage/InterfaceFormat")
const InterfaceLayout = require("../SystemPackage/InterfaceLayout")
const InterfaceParts = require("./InterfaceParts")

const cleanup = Vide.cleanup
const create = Vide.create
const source = Vide.source
const spring = Vide.spring

const MUTATE_WINDOW = "MutateConfirm"
const CAPSULE_WINDOW = "CapsuleOpen"
const SPIN_WINDOW = "SpinReward"
const BLOCKED_TEXT = "This isn't available in your region"
-- Degrees a second the rays turn.
const RAYS_SPEED = 30
const POP_SCALE = 0.4
const POP_PERIOD = 0.35
const POP_DAMPING = 0.55
const POP_DELAY = 0.1
const MUTATION_SECONDS = 3.5
-- The wheel steps through the prizes, slower each time, before it stops.
const SPIN_STEPS = 16
const SPIN_FIRST_STEP_SECONDS = 0.05
const SPIN_STEP_GROWTH = 1.17
const MUTATION_COLORS: { [string]: Color3 } = {
	Gold = Color3.fromRGB(255, 200, 40),
	Diamond = Color3.fromRGB(90, 220, 255),
}

type Bindings = InterfaceLayout.Bindings
type Node = InterfaceLayout.Node
export type Context = {
	Coins: () -> number,
	Rebirths: () -> number,
	LastSpin: () -> number,
	-- os.time, ticking.
	Now: () -> number,
	-- Whether Roblox forbids random items bought with Robux to this player.
	-- Cash is sold for Robux, so what costs cash counts too.
	IsBlocked: () -> boolean,
	-- A product's price as text.
	Price: (product: string) -> string,
}

local Module = {}

local context: Context
const mutateKey = source(nil :: string?)
const isBusy = source(false)
const prizeIndex = source(1)
const isSpinning = source(false)
const capsuleKey = source(nil :: string?)
const isCapsuleNew = source(false)
const isCapsuleShown = source(false)
const mutatedKey = source(nil :: string?)
const isMutationShown = source(false)
const hasLanded = source(false)

--[[
	Says what the player has. Call it before anything else here.
]]
function Module.configure(newContext: Context)
	context = newContext
end

local function notify(kind: InterfaceClientService.NotificationKind, text: string)
	InterfaceClientService:Notify(kind, text)
end

--[[
	Whether a reveal is on screen. Read it inside a binding to follow it.
]]
function Module.isRevealShown(): boolean
	return isCapsuleShown() or isMutationShown()
end

--[[
	Clears a reveal still on screen, so it never covers what opens next.
]]
function Module.hideReveals()
	isCapsuleShown(false)
	isMutationShown(false)
end

local function pop()
	hasLanded(false)
	task.delay(POP_DELAY, function()
		hasLanded(true)
	end)
end

local function formatPercent(chance: number): string
	return string.format("%g%%", math.round(chance * 1000) / 10)
end

local function formatTime(seconds: number): string
	return string.format("%02d:%02d:%02d", seconds // 3600, seconds % 3600 // 60, seconds % 60)
end

-- "$5K", or "15m 2x Cash".
local function formatPrize(reward: RewardTypes.Reward): string
	return if reward.Kind == "Cash"
		then InterfaceFormat.formatCash(reward.Amount)
		else `{reward.Amount // 60}m 2x {reward.Key}`
end

local function secondsToSpin(): number
	return MachineClientService.getSpinSecondsLeft(context.LastSpin(), context.Now())
end

-- Runs one request at a time, so a double press never pays twice.
local function run(request: () -> ())
	if isBusy() then
		return
	end
	isBusy(true)
	task.spawn(function()
		const ok, problem = (pcall :: any)(request)
		isBusy(false)
		if not ok then
			warn(problem)
		end
	end)
end

local function mutate()
	const key = mutateKey()
	if not key then
		return
	elseif context.Coins() < MachineClientService.getMutatePrice(key) then
		notify("Error", "You don't have enough cash")
		return
	end
	run(function()
		const problem, result = MachineClientService:MutateAsync(key)
		if problem then
			notify("Error", problem)
		elseif result == key then
			notify("Info", "Nothing happened. Try again!")
		else
			InterfaceClientService:CloseWindow()
			mutatedKey(result)
			isMutationShown(true)
			pop()
			task.delay(MUTATION_SECONDS, function()
				if mutatedKey() == result then
					isMutationShown(false)
				end
			end)
		end
	end)
end

local function openCapsule()
	if context.Coins() < MachineClientService.CapsulePrice then
		notify("Error", "You don't have enough cash")
		return
	end
	run(function()
		const problem = MachineClientService:OpenCapsuleAsync()
		if problem then
			notify("Error", problem)
		end
	end)
end

-- Asks before selling a spin, with the chances: Roblox wants them shown
-- before a random item is bought.
local function offerSpin()
	const secondsLeft = secondsToSpin()
	if context.IsBlocked() then
		notify("Info", `Next free spin in {formatTime(secondsLeft)}`)
		return
	end
	const chances = {}
	for _, prize in MachineClientService.Prizes do
		table.insert(chances, `{formatPrize(prize.Reward)} {formatPercent(prize.Chance)}`)
	end
	InterfaceClientService:Confirm(
		`Spin for {context.Price(MachineClientService.SpinProduct)}?\n{table.concat(chances, ", ")}`,
		function()
			MarketplaceClientService:PromptProduct(MachineClientService.SpinProduct)
		end
	)
end

--[[
	The player uses a machine: "Mutate", "Spin" or "Capsule".
]]
function Module.use(machine: string)
	if machine == "Spin" then
		if secondsToSpin() > 0 then
			offerSpin()
			return
		end
		run(function()
			const problem = MachineClientService:SpinAsync()
			if problem then
				notify("Error", problem)
			end
		end)
	elseif context.IsBlocked() then
		notify("Info", BLOCKED_TEXT)
	elseif machine == "Capsule" then
		InterfaceClientService:OpenWindow(CAPSULE_WINDOW)
	else
		mutateKey(Players.LocalPlayer:GetAttribute(InventorySharedService.HeldAttribute) :: string?)
		InterfaceClientService:OpenWindow(MUTATE_WINDOW)
	end
end

--[[
	Spins to a prize the player won.
]]
function Module.showPrize(index: number)
	InterfaceClientService:OpenWindow(SPIN_WINDOW)
	isSpinning(true)
	task.spawn(function()
		local stepSeconds = SPIN_FIRST_STEP_SECONDS
		for step = SPIN_STEPS, 0, -1 do
			prizeIndex((index - 1 - step) % #MachineClientService.Prizes + 1)
			task.wait(stepSeconds)
			stepSeconds *= SPIN_STEP_GROWTH
		end
		isSpinning(false)
	end)
end

--[[
	Shows the brainrot a capsule held.
]]
function Module.showCapsule(key: string, isNew: boolean)
	InterfaceClientService:CloseWindow()
	capsuleKey(key)
	isCapsuleNew(isNew)
	isCapsuleShown(true)
	pop()
end

-- A large picture of the brainrot key() names.
local function picture(key: () -> string?): { [any]: any }
	return {
		Image = function()
			const current = key()
			const entry = if current then BrainrotCatalog.getEntry(current) else nil
			return if entry then BrainrotCatalog.picture(entry.Mutation, entry.Name) else ""
		end,
		ImageRectOffset = Vector2.zero,
		ImageRectSize = Vector2.zero,
	}
end

local function entryField(key: () -> string?, field: string): () -> string
	return function()
		const current = key()
		const entry: any = if current then BrainrotCatalog.getEntry(current) else nil
		return if entry then entry[field] else ""
	end
end

-- A cash button's label and gray look, while the player has less than price().
local function bindCashButton(
	bindings: Bindings,
	layout: Node,
	path: string,
	text: () -> string,
	isGray: () -> boolean,
	press: () -> ()
)
	const button = InterfaceParts.grayWhen(InterfaceParts.nodeAt(layout, path).Properties, isGray)
	button.Activated = press
	bindings[path] = button
	const label = InterfaceParts.fitText(InterfaceParts.nodeAt(layout, `{path}/Label`))
	label.Text = text
	bindings[`{path}/Label`] = label
end

local function mutateBindings(layout: Node): Bindings
	const window = "MutateConfirm/Window"
	local function chances(): (number, number)
		return MachineClientService.getMutateChances(mutateKey() or "", context.Rebirths())
	end
	local function price(): number
		return MachineClientService.getMutatePrice(mutateKey() or "")
	end
	const name = InterfaceParts.fitName(
		InterfaceParts.nodeAt(layout, `{window}/Brainrot/Name`),
		function()
			const entry = BrainrotCatalog.getEntry(mutateKey() or "")
			return if entry then entry.Rarity else nil
		end
	)
	name.Text = entryField(mutateKey, "Name")
	local function chanceLabel(mutation: string, text: () -> string): { [any]: any }
		const label = InterfaceParts.fitText(
			InterfaceParts.nodeAt(layout, `{window}/Chances/{mutation}/Background/Chance`)
		)
		label.Text = text
		return label
	end
	const mutationOf = entryField(mutateKey, "Mutation")
	const bindings: Bindings = {
		[`{window}/Brainrot/Icon`] = picture(mutateKey),
		[`{window}/Brainrot/Name`] = name,
		[`{window}/Brainrot/Current`] = {
			Text = function()
				return `Now: {mutationOf()}`
			end,
		},
		[`{window}/Chances/Gold/Background/Chance`] = chanceLabel("Gold", function()
			const gold = chances()
			return if gold > 0 then formatPercent(gold) else "Has it"
		end),
		[`{window}/Chances/Diamond/Background/Chance`] = chanceLabel("Diamond", function()
			const _, diamond = chances()
			if diamond > 0 then
				return formatPercent(diamond)
			end
			return if mutationOf() == "Diamond"
				then "Has it"
				else `Rebirth {MachineClientService.DiamondRebirths}`
		end),
		-- No brainrot comes in Rainbow yet.
		[`{window}/Chances/Rainbow`] = { Visible = false },
		[`{window}/Cancel/Button`] = {
			Activated = function()
				InterfaceClientService:CloseWindow()
			end,
		},
	}
	bindCashButton(bindings, layout, `{window}/Mutate/Button`, function()
		return InterfaceFormat.formatCash(price())
	end, function()
		const gold, diamond = chances()
		return gold + diamond == 0 or context.Coins() < price() or isBusy()
	end, mutate)
	return bindings
end

local function capsuleBindings(layout: Node): Bindings
	const window = "CapsuleOpen/Window"
	const bindings: Bindings = {
		[`{window}/OpenRobux/Button`] = {
			Activated = function()
				MarketplaceClientService:PromptProduct(MachineClientService.CapsuleProduct)
			end,
		},
		[`{window}/OpenRobux/Button/Label`] = {
			Text = function()
				return `Open {context.Price(MachineClientService.CapsuleProduct)}`
			end,
		},
	}
	for _, row in MachineClientService.CapsuleChances do
		bindings[`{window}/Chances/{row.Rarity}/Background/Chance`] = {
			Text = formatPercent(row.Chance),
		}
	end
	bindCashButton(bindings, layout, `{window}/OpenCash/Button`, function()
		return InterfaceFormat.formatCash(MachineClientService.CapsulePrice)
	end, function()
		return context.Coins() < MachineClientService.CapsulePrice or isBusy()
	end, openCapsule)
	return bindings
end

local function spinBindings(layout: Node): Bindings
	const window = "SpinReward/Window"
	const cash = InterfaceParts.nodeAt(layout, `{window}/Prize`).Properties
	local function potion(card: string): { [string]: any }
		return InterfaceParts.nodeAt(
			ShopLayout :: any,
			`Shop/Window/List/PotionRow/{card}/Background/Icon`
		).Properties
	end
	const boostIcons = { Cash = potion("CashPotion"), Luck = potion("LuckPotion") }
	local function reward(): RewardTypes.Reward
		return MachineClientService.Prizes[prizeIndex()].Reward
	end
	local function icon(property: string, default: any): () -> any
		return function()
			const current = reward()
			const design = if current.Kind == "Boost"
				then (boostIcons :: any)[current.Key or ""]
				else cash
			return design[property] or default
		end
	end
	const gray = InterfaceParts.grayWhen(
		InterfaceParts.nodeAt(layout, `{window}/SpinAgain/Button`).Properties,
		function()
			return context.IsBlocked() or isSpinning()
		end
	)
	gray.Activated = function()
		if not isSpinning() then
			offerSpin()
		end
	end
	const rayAngle = source(0)
	const isOpen = InterfaceClientService:IsWindowOpen(SPIN_WINDOW)
	cleanup(RunService.Heartbeat:Connect(function(deltaTime: number)
		if isOpen() then
			rayAngle((rayAngle() + RAYS_SPEED * deltaTime) % 360)
		end
	end))
	return {
		[`{window}/Subtitle`] = {
			Text = function()
				return if isSpinning() then "Spinning..." else "You won!"
			end,
		},
		[`{window}/Rays`] = {
			Rotation = rayAngle,
			Visible = function()
				return not isSpinning()
			end,
		},
		[`{window}/Prize`] = {
			Image = icon("Image", ""),
			ImageRectOffset = icon("ImageRectOffset", Vector2.zero),
			ImageRectSize = icon("ImageRectSize", Vector2.zero),
		},
		[`{window}/Amount`] = {
			Text = function()
				return formatPrize(reward())
			end,
		},
		[`{window}/PrizeName`] = {
			Text = function()
				return if reward().Kind == "Cash" then "Cash" else "Boost"
			end,
		},
		[`{window}/Collect/Button`] = {
			Activated = function()
				InterfaceClientService:CloseWindow()
			end,
		},
		[`{window}/SpinAgain/Button`] = gray,
		[`{window}/SpinAgain/Button/Label`] = {
			Text = function()
				return `Spin {context.Price(MachineClientService.SpinProduct)}`
			end,
		},
		[`{window}/Cooldown`] = {
			Text = function()
				return `Next free spin in {formatTime(secondsToSpin())}`
			end,
		},
	}
end

--[[
	The bindings of one of the machines' windows, or nil for any other.
]]
function Module.bindings(name: string, layout: Node): Bindings?
	if name == MUTATE_WINDOW then
		return mutateBindings(layout)
	elseif name == CAPSULE_WINDOW then
		return capsuleBindings(layout)
	elseif name == SPIN_WINDOW then
		return spinBindings(layout)
	end
	return nil
end

-- What both reveals share: turning rays and a picture that pops in.
local function revealBindings(
	layout: Node,
	main: string,
	isShown: () -> boolean,
	key: () -> string?
): Bindings
	const rayAngle = source(0)
	cleanup(RunService.Heartbeat:Connect(function(deltaTime: number)
		if isShown() then
			rayAngle((rayAngle() + RAYS_SPEED * deltaTime) % 360)
		end
	end))
	const popped = spring(function()
		return if hasLanded() then 1 else POP_SCALE
	end, POP_PERIOD, POP_DAMPING)
	const design = InterfaceParts.nodeAt(layout, `{main}/Brainrot`).Properties
	const size = design.Size :: UDim2
	const brainrot = picture(key)
	brainrot.AnchorPoint = Vector2.new(0.5, 0.5)
	brainrot.Position = (design.Position :: UDim2)
		+ UDim2.fromOffset(size.X.Offset / 2, size.Y.Offset / 2)
	table.insert(brainrot, create("UIScale")({ Scale = popped }))
	const name = InterfaceParts.fitText(InterfaceParts.nodeAt(layout, `{main}/Name`))
	name.Text = entryField(key, "Name")
	return {
		[`{main}/Rays`] = { Rotation = rayAngle },
		[`{main}/Brainrot`] = brainrot,
		[`{main}/Name`] = name,
	}
end

local function fade(color: Color3): ColorSequence
	return ColorSequence.new(Color3.new(1, 1, 1), color)
end

--[[
	The screen that shows what a capsule held, hidden until showCapsule().
]]
function Module.capsuleReveal(displayOrder: number): Instance
	const main = "CapsuleReveal"
	const layout = CapsuleRevealLayout :: any
	const rarity = entryField(capsuleKey, "Rarity")
	local function close()
		isCapsuleShown(false)
	end
	const bindings = revealBindings(layout, main, isCapsuleShown, capsuleKey)
	bindings[`{main}/New`] = { Visible = isCapsuleNew }
	bindings[`{main}/Rarity`] = {
		Text = function()
			return `{string.upper(rarity())}!`
		end,
	}
	bindings[`{main}/Rarity/UIGradient`] = {
		Color = function()
			return fade(InterfaceParts.RarityColors[rarity()] or Color3.new(1, 1, 1))
		end,
	}
	bindings[`{main}/Close/Button`] = { Activated = close }
	bindCashButton(bindings, layout, `{main}/OpenAgain/Button`, function()
		return `Again {InterfaceFormat.formatCash(MachineClientService.CapsulePrice)}`
	end, function()
		return context.Coins() < MachineClientService.CapsulePrice or isBusy()
	end, openCapsule)
	return InterfaceLayout.window({
		Layout = layout,
		IsOpen = isCapsuleShown,
		Close = close,
		DisplayOrder = displayOrder,
		Bindings = bindings,
	})
end

--[[
	The screen that shows a brainrot that mutated. It leaves by itself.
]]
function Module.mutationReveal(displayOrder: number): Instance
	const main = "MutationReveal"
	const layout = MutationRevealLayout :: any
	const mutation = entryField(mutatedKey, "Mutation")
	const bindings = revealBindings(layout, main, isMutationShown, mutatedKey)
	const title = InterfaceParts.fitText(InterfaceParts.nodeAt(layout, `{main}/Mutation`))
	title.Text = function()
		return `{string.upper(mutation())}!`
	end
	bindings[`{main}/Mutation`] = title
	bindings[`{main}/Mutation/UIGradient`] = {
		Color = function()
			return fade(MUTATION_COLORS[mutation()] or Color3.new(1, 1, 1))
		end,
	}
	bindings[`{main}/Value`] = {
		Text = function()
			const worth = BrainrotCatalog.worth(mutatedKey() or "")
			return `Sells for {InterfaceFormat.formatWorth(worth)}`
		end,
	}
	return InterfaceLayout.window({
		Layout = layout,
		IsOpen = isMutationShown,
		Close = function()
			isMutationShown(false)
		end,
		DisplayOrder = displayOrder,
		Bindings = bindings,
	})
end

return Module
