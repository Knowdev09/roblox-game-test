--!strict

--[[
	Every player's factory: builds it on their plot, runs its simulation,
	takes their requests, and copies its state to ReplicatedStorage.Factories
	for the clients to draw.
]]

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")
const RunService = game:GetService("RunService")

const Networker = require("@game/ReplicatedStorage/Packages/Networker")
const Signal = require("@game/ReplicatedStorage/Packages/Signal")

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const BrainrotModels = require("@game/ServerScriptService/Modules/Utilities/BrainrotModels")
const CashServerService = require(
	"@game/ServerScriptService/Modules/Systems/Economy/CashSystem/SystemPackage/CashServerService"
)
const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const FloorBonusServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/FloorBonusSystem/SystemPackage/FloorBonusServerService"
)
const InterfaceFormat = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/InterfaceFormat"
)
const InventoryServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/InventorySystem/SystemPackage/InventoryServerService"
)
const OverheadCarry = require("@game/ServerScriptService/Modules/Utilities/OverheadCarry")
const PlotServerService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/PlotSystem/SystemPackage/PlotServerService"
)
const RateLimit = require("@game/ServerScriptService/Modules/Utilities/RateLimit")

const FactoryBuilder = require("./FactoryBuilder")
const FactoryLayout = require("./FactoryLayout")
const FactorySharedService = require("./FactorySharedService")
const FactorySimulation = require("./FactorySimulation")

const REQUEST_COOLDOWN = 0.1
const BUY_FLOOR_COOLDOWN = 0.5
const STEP_SECONDS = 0.1
const SCREEN_SECONDS = 1
-- Studs a player may stand from what they use, with room for a slow
-- connection.
const REACH = 16
const PAD_HALF_SIZE = 3
const START_PAD_HALF_SIZE = 5.5
-- Stand-in for the parts' own art.
const PART_SIZE = Vector3.new(2, 2, 2)
const PART_COLOR = Color3.fromRGB(255, 176, 46)
-- The elevator puts players this far above the floor.
const ARRIVE_HEIGHT = 3
-- Pulls everyone in the server hears about.
const ANNOUNCED_RARITIES: { [string]: true? } = { Legendary = true, Mythic = true }

const TOO_FAR = "Too far away"
const HANDS_FULL = "Your hands are full"

type Factory = {
	Player: Player,
	PlotId: number,
	Pivot: CFrame,
	Container: Model,
	State: Folder,
	Simulation: FactorySimulation.Simulation,
	Headquarters: Model?,
	FloorModels: { [number]: Model },
	Connections: { RBXScriptConnection },
	-- What the player carries between a desk and the belt. No key for a part.
	Carry: { Tool: Tool, Key: string?, Floor: number }?,
	-- The button the player stands on, so it is pressed once.
	Pad: string?,
	-- Podium earnings not paid yet: cash is paid in whole numbers.
	PodiumBank: number,
	-- No new roll starts before this server time.
	RollEndsAt: number,
}

--[[
	Who works on a floor: a manager's entry key, or nil.
]]
export type ManagerProvider = (player: Player, floor: number) -> string?
-- What stops the player buying this floor, as text they can read, or nil.
export type FloorRequirement = (player: Player, floor: number) -> string?

local Module = setmetatable({}, FactorySharedService)

-- Fires with the player and the entry key of each brainrot their factory makes.
Module.Made = Signal.new()
-- Fires with the player and what a customer paid them.
Module.Sold = Signal.new()
-- Fires with the player and what they just did: "Built", "Staff", "Floor", or
-- the name of an action below and what it was used on.
Module.Progressed = Signal.new()

const factories: { [Player]: Factory } = {}
const random = Random.new()
local network: Networker.Server? = nil
local stateRoot: Folder? = nil
local getManager: ManagerProvider = function(_player, _floor)
	return nil
end
local checkFloor: FloorRequirement = function(_player, _floor)
	return nil
end

function Module:SetManagerProvider(provider: ManagerProvider)
	getManager = provider
end

--[[
	Sets what a floor needs before it can be bought, on top of its price.
]]
function Module:SetFloorRequirement(requirement: FloorRequirement)
	checkFloor = requirement
end

-- any: in this module the analyzer reads the fields' setters as taking nothing.
local function getSaved(player: Player): any
	const data = DataServerService:GetData(player)
	return if data then data.Factory else nil
end

local function notify(player: Player, kind: string, text: string)
	if network then
		network:fire(player, "ReceiveNotice", kind, text)
	end
end

local function upgradeMultiplier(player: Player, kind: FactorySharedService.UpgradeKind): number
	const saved = getSaved(player)
	return Module.getUpgradeMultiplier(kind, if saved then (saved.Upgrades() :: any)[kind] else 0)
end

local function workerSeconds(player: Player, floor: number): number
	return Module.getWorkerSeconds(
		upgradeMultiplier(player, "WalkSpeed"),
		upgradeMultiplier(player, "WorkerSpeed"),
		FloorBonusServerService:GetMultiplier(player, floor, "Speed")
	)
end

local function hasDiamond(player: Player): boolean
	const data = DataServerService:GetData(player)
	return data ~= nil and data.Rebirths() >= 1
end

--[[
	What a customer pays for a brainrot before the player's own multipliers.
	The floor that made it adds its bonuses; one placed by hand has none.
]]
local function salePrice(player: Player, key: string, floor: number?): number
	const bonus = if floor then FloorBonusServerService:GetMultiplier(player, floor, "Value") else 1
	return (BrainrotCatalog.worth(key) or 0) * upgradeMultiplier(player, "Price") * bonus
end

local function openPodiums(saved: any): number
	return math.min(Module.StartPodiums + saved.PodiumLevel(), Module.MaxPodiums)
end

-- What the player's podium brainrots earn a second, before their own
-- multipliers.
local function podiumIncome(player: Player): number
	const saved = getSaved(player)
	if not saved then
		return 0
	end
	local income = 0
	for index, key in saved.Podiums() :: { [string]: string } do
		if (tonumber(index) or math.huge) <= openPodiums(saved) then
			income += salePrice(player, key, nil) * Module.PodiumIncomeShare
		end
	end
	return income
end

local function addTokens(player: Player, count: number)
	const saved = getSaved(player)
	if saved then
		saved.RollTokens(saved.RollTokens() + count)
	end
end

-- Tokens a second the fully staffed floors make, and the cash the podiums
-- bring before the player's own multipliers.
local function production(player: Player): (number, number)
	const saved = getSaved(player)
	if not saved or not saved.Built() then
		return 0, 0
	end
	const hired = saved.Hired()
	local rate = 0
	for floor = Module.FirstFloor, saved.Floors() do
		local isStaffed = hired[`{floor}/Carrier`] == true
		for index = 1, Module.DeskCount do
			isStaffed = isStaffed and hired[`{floor}/Worker{index}`] == true
		end
		if not isStaffed then
			continue
		end
		const carrySeconds = Module.getCarrySeconds(upgradeMultiplier(player, "WalkSpeed"))
		rate += 1 / math.max(workerSeconds(player, floor), carrySeconds)
	end
	return rate, podiumIncome(player)
end

--[[
	What the player's podiums earn per second, before their own multipliers.
]]
function Module:GetIncome(player: Player): number
	const _, income = production(player)
	return income
end

--[[
	How many floors the player has open, the headquarters included. 0 before
	the factory is built.
]]
function Module:GetOpenFloors(player: Player): number
	const saved = getSaved(player)
	return if saved and saved.Built() then saved.Floors() else 0
end

local function copyFloor(state: Folder, floor: FactorySimulation.Floor)
	const name = `Floor{floor.Number}`
	const config: Instance = state:FindFirstChild(name) or Instance.new("Configuration")
	config.Name = name
	config:SetAttribute("Floor", floor.Number)
	for index, desk in floor.Desks do
		config:SetAttribute(`Desk{index}`, desk.State)
		config:SetAttribute(`Desk{index}Start`, desk.StartedAt)
		config:SetAttribute(`Desk{index}End`, desk.EndsAt)
		config:SetAttribute(`Desk{index}ByWorker`, desk.ByWorker)
		config:SetAttribute(`Worker{index}`, floor.Hired[`Worker{index}`] == true)
	end
	config:SetAttribute("Carrier", floor.Hired.Carrier == true)
	config:SetAttribute("Finished", table.concat(floor.Finished, ","))
	config:SetAttribute("CarryStart", floor.CarryStart)
	config:SetAttribute("CarryEnd", floor.CarryEnd)
	config:SetAttribute("Carried", floor.Carried)
	config.Parent = state
end

local function copyItem(items: Instance, item: FactorySimulation.Item)
	const name = tostring(item.Id)
	const config: Instance = items:FindFirstChild(name) or Instance.new("Configuration")
	config.Name = name
	config:SetAttribute("Key", item.Key)
	config:SetAttribute("Floor", item.Floor)
	config:SetAttribute("Speed", item.Speed)
	config:SetAttribute("StartedAt", item.StartedAt)
	config:SetAttribute("MainAt", item.MainAt)
	config:SetAttribute("Slot", item.Slot)
	config:SetAttribute("ShownAt", item.ShownAt)
	config:SetAttribute("TakenAt", item.TakenAt)
	config:SetAttribute("PaidAt", item.PaidAt)
	config.Parent = items
end

local function progress(factory: Factory, action: string, argument: unknown)
	Module.Progressed:Fire(factory.Player, action, argument)
	if network then
		network:fire(factory.Player, "ReceiveProgress", action)
	end
end

local function refreshState(factory: Factory)
	const saved = getSaved(factory.Player)
	if not saved then
		return
	end
	const rate, baseIncome = production(factory.Player)
	const income = baseIncome * CashServerService:GetMultiplier(factory.Player)
	factory.State:SetAttribute("Built", saved.Built())
	factory.State:SetAttribute("Floors", saved.Floors())
	factory.State:SetAttribute("Slots", Module.getSlots(saved.SlotLevel()))
	factory.State:SetAttribute("Podiums", openPodiums(saved))
	const podiums = saved.Podiums() :: { [string]: string }
	for index = 1, Module.MaxPodiums do
		factory.State:SetAttribute(`Podium{index}`, podiums[tostring(index)])
	end
	factory.State:SetAttribute("Income", income)
	const data = DataServerService:GetData(factory.Player)
	factory.State:SetAttribute("Rebirths", if data then data.Rebirths() else 0)
	for floor in factory.Simulation.Floors do
		const config = factory.State:FindFirstChild(`Floor{floor}`)
		if config then
			config:SetAttribute("Manager", getManager(factory.Player, floor))
		end
	end
	if factory.Headquarters then
		FactoryBuilder.showStats(factory.Headquarters, {
			Income = InterfaceFormat.formatIncome(income),
			Made = tostring(saved.Made()),
			Floors = tostring(saved.Floors() - Module.FirstFloor + 1),
			Best = Module.getBrainrot(saved.Floors()) or "-",
			Rate = `{math.round(rate * 60)} tokens / min`,
		})
	end
end

local function refreshNextFloor(factory: Factory)
	const saved = getSaved(factory.Player)
	if saved and factory.Headquarters then
		const nextFloor = saved.Floors() + 1
		const price = Module.getFloorPrice(nextFloor)
		FactoryBuilder.showNextFloor(
			factory.Headquarters,
			nextFloor,
			if price then InterfaceFormat.formatCash(price) else nil
		)
	end
end

local function refreshSlotButton(factory: Factory)
	const saved = getSaved(factory.Player)
	const button = if factory.Headquarters
		then (factory.Headquarters :: any).Buttons:FindFirstChild("DisplaySlots")
		else nil
	if not saved or not button then
		return
	end
	const price = Module.getSlotPrice(saved.SlotLevel())
	if price then
		FactoryBuilder.setPrice(button, InterfaceFormat.formatCash(price))
	else
		button:Destroy()
	end
end

-- Takes the price, or tells the player what is missing.
local function pay(player: Player, price: number): boolean
	if CashServerService:SpendCash(player, price) then
		return true
	end
	const missing = math.ceil(price - CashServerService:GetCash(player))
	notify(player, "Error", `You need {InterfaceFormat.formatCash(missing)} more`)
	return false
end

local function addFloor(factory: Factory, floor: number)
	const saved = getSaved(factory.Player)
	if not saved then
		return
	end
	const hired: { [string]: boolean } = {}
	for key, isHired in saved.Hired() do
		const number, button = string.match(key, "^(%d+)/(.+)$")
		if isHired and tonumber(number) == floor and button then
			hired[button] = true
		end
	end
	factory.FloorModels[floor] = FactoryBuilder.placeFloor(
		factory.Container,
		factory.Pivot,
		floor,
		hired,
		InterfaceFormat.formatCash
	)
	factory.Simulation:AddFloor(floor)
	for button in hired do
		factory.Simulation:Hire(floor, button)
	end
end

local function buyFloor(factory: Factory)
	const player = factory.Player
	const saved = getSaved(player)
	if not saved or not saved.Built() then
		return
	end
	const floor = saved.Floors() + 1
	const price = Module.getFloorPrice(floor)
	const problem = if price then checkFloor(player, floor) else nil
	if not price then
		notify(player, "Info", "Every floor is open")
	elseif problem then
		notify(player, "Error", problem)
	elseif pay(player, price) then
		saved.Floors(floor)
		addFloor(factory, floor)
		refreshNextFloor(factory)
		refreshState(factory)
		notify(player, "Success", `Floor {floor} is open!`)
		progress(factory, "Floor", nil)
	end
end

local function placeBuildings(factory: Factory)
	const saved = getSaved(factory.Player)
	if not saved then
		return
	end
	if not saved.Built() then
		FactoryBuilder.placeStartButton(factory.Container, factory.Pivot)
		refreshState(factory)
		return
	end
	const headquarters = FactoryBuilder.placeHeadquarters(factory.Container, factory.Pivot)
	factory.Headquarters = headquarters
	const detector = headquarters:FindFirstChildWhichIsA("ClickDetector", true)
	if detector then
		table.insert(
			factory.Connections,
			detector.MouseClick:Connect(function(player: Player)
				if
					player == factory.Player
					and RateLimit.allow(player, "BuyFloor", BUY_FLOOR_COOLDOWN)
				then
					buyFloor(factory)
				end
			end)
		)
	end
	for floor = Module.FirstFloor, math.min(saved.Floors(), Module.MaxFloor) do
		addFloor(factory, floor)
	end
	refreshNextFloor(factory)
	refreshSlotButton(factory)
	refreshState(factory)
end

-- A brainrot from the floor's pool. The roll's own luck raises the rarity
-- odds only; the mutation odds take the player's luck alone. The news goes
-- out once the reels stop, after delay seconds.
-- shortcut: an ultra roll's Rift-touched pick is a Diamond (x3 worth) until
-- a Rift mutation has its own models and pictures.
local function rollBrainrot(
	player: Player,
	floor: number,
	chain: FactorySharedService.RollChain,
	isUltra: boolean,
	delay: number
): string
	const luck = FloorBonusServerService:GetMultiplier(player, floor, "Luck")
	const mutation: BrainrotCatalog.Mutation = if isUltra
		then "Diamond"
		else Module.getMutation(random:NextNumber(), luck, hasDiamond(player))
	const name = if isUltra
		then Module.rollUltra(floor, random:NextNumber(), luck * chain.Luck) or ""
		else Module.rollBrainrot(floor, random:NextNumber(), luck * chain.Luck) or ""
	const key = BrainrotCatalog.entryKey(mutation, name)
	const saved = getSaved(player)
	if saved then
		saved.Made(function(made: number)
			return made + 1
		end)
	end
	const entry = BrainrotCatalog.getEntry(key)
	const rarity = if entry then entry.Rarity else "Common"
	const label = if mutation == "Normal" then name else `{mutation} {name}`
	if ANNOUNCED_RARITIES[rarity] then
		task.delay(delay, function()
			for _, other in Players:GetPlayers() do
				notify(other, "Announcement", `{player.DisplayName} pulled a {rarity} {label}!`)
			end
		end)
	end
	Module.Made:Fire(player, key)
	return key
end

-- The floor whose pool the player rolls: the one they picked, or their
-- highest.
local function rollFloor(saved: any): number
	const highest = math.min(saved.Floors(), Module.MaxFloor)
	const picked = saved.RollFloor()
	return if picked >= Module.FirstFloor and picked <= highest then picked else highest
end

local function createFactory(player: Player, plotId: number, plot: Model): Factory
	const state = Instance.new("Folder")
	state.Name = tostring(plotId)
	state:SetAttribute("OwnerId", player.UserId)
	const items = Instance.new("Folder")
	items.Name = "Items"
	items.Parent = state
	state.Parent = stateRoot

	const simulation = FactorySimulation.new({
		GetWorkerSeconds = function(floor)
			return workerSeconds(player, floor)
		end,
		GetCarrySeconds = function()
			return Module.getCarrySeconds(upgradeMultiplier(player, "WalkSpeed"))
		end,
		GetBeltSpeed = function()
			return Module.getBeltSpeed(upgradeMultiplier(player, "ConveyorSpeed"))
		end,
		GetSlots = function()
			const saved = getSaved(player)
			return Module.getSlots(if saved then saved.SlotLevel() else 0)
		end,
		Make = function(_floor)
			return BrainrotModels.TokenKey
		end,
		Delivered = function(_item)
			addTokens(player, 1)
		end,
		FloorChanged = function(floor)
			copyFloor(state, floor)
		end,
		ItemChanged = function(item)
			copyItem(items, item)
		end,
		ItemRemoved = function(item)
			const config = items:FindFirstChild(tostring(item.Id))
			if config then
				config:Destroy()
			end
		end,
		Sold = function(item)
			const price = salePrice(player, item.Key, if item.IsPlaced then nil else item.Floor)
			Module.Sold:Fire(player, CashServerService:AddEarnings(player, price))
		end,
	})
	return {
		Player = player,
		PlotId = plotId,
		Pivot = plot:GetPivot(),
		Container = FactoryBuilder.createContainer(plot, player),
		State = state,
		Simulation = simulation,
		FloorModels = {},
		Connections = {},
		PodiumBank = 0,
		RollEndsAt = 0,
	}
end

local function putDown(factory: Factory)
	const carried = factory.Carry
	if carried then
		factory.Carry = nil
		carried.Tool:Destroy()
		factory.Player:SetAttribute(Module.CarryAttribute, nil)
	end
end

local function destroyFactory(factory: Factory)
	factories[factory.Player] = nil
	putDown(factory)
	for _, connection in factory.Connections do
		connection:Disconnect()
	end
	factory.Container:Destroy()
	factory.State:Destroy()
end

local function startFactory(player: Player)
	const plotId = PlotServerService:GetPlotId(player)
	const plot = PlotServerService:GetPlot(player)
	if plotId and plot and player.Parent and not factories[player] then
		const factory = createFactory(player, plotId, plot)
		factories[player] = factory
		placeBuildings(factory)
	end
end

--[[
	Builds the player's factory again from their saved data, after something
	changed all of it. What was on the belts is gone.
]]
function Module:Rebuild(player: Player)
	const factory = factories[player]
	if factory then
		destroyFactory(factory)
		startFactory(player)
	end
end

--[[
	Starts the factory over, as a rebirth does: no buildings, workers, floors
	or upgrades. The count of brainrots made stays.
]]
function Module:Reset(player: Player)
	const saved = getSaved(player)
	if saved then
		saved.Built(false)
		saved.Floors(Module.FirstFloor)
		saved.Hired({})
		saved.Upgrades({ WorkerSpeed = 0, WalkSpeed = 0, Price = 0, ConveyorSpeed = 0 })
		saved.SlotLevel(0)
		Module:Rebuild(player)
	end
end

-- The player's root part while they are alive.
local function getRoot(player: Player): BasePart?
	const character = player.Character
	const humanoid = character and character:FindFirstChildOfClass("Humanoid")
	const root = character and character:FindFirstChild("HumanoidRootPart")
	return if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then root else nil
end

-- Where the player stands, in studs from their plot's pivot, and on which
-- floor.
local function getPlace(factory: Factory): (Vector3?, number)
	const root = getRoot(factory.Player)
	if not root then
		return nil, 0
	end
	const place = factory.Pivot:PointToObjectSpace(root.Position)
	return place, FactoryLayout.floorAt(place.Y)
end

local function isNear(place: Vector3, spot: Vector3): boolean
	const offset = (place - spot) * Vector3.new(1, 0, 1)
	return offset.Magnitude <= REACH
end

--[[
	Whether the player stands near a spot in their own headquarters. Other
	systems use it for what stands there.
]]
function Module:IsNearSpot(player: Player, spot: Vector3): boolean
	const factory = factories[player]
	if not factory or not factory.Headquarters then
		return false
	end
	const place, floor = getPlace(factory)
	return place ~= nil and floor == 1 and isNear(place, spot)
end

-- A part being made: a black silhouette of the floor's brainrot, or a plain
-- block for a floor without a model.
local function buildPartTool(character: Model, floor: number): Tool?
	const name = Module.getBrainrot(floor)
	const silhouette = if name then BrainrotModels.silhouette(name, PART_SIZE.Y) else nil
	if silhouette then
		return (OverheadCarry.build(character, "Part", silhouette.Model, silhouette.Base))
	end
	const base = Instance.new("Part")
	base.CanCollide = false
	base.CanQuery = false
	base.CanTouch = false
	base.Color = PART_COLOR
	base.Massless = true
	base.Material = Enum.Material.SmoothPlastic
	base.Size = PART_SIZE
	const tool = OverheadCarry.build(character, "Part", Instance.new("Model"), base)
	const weld = base:FindFirstChild("Carry")
	if weld and weld:IsA("Weld") then
		-- The carry point is at the feet of what is carried.
		weld.C0 *= CFrame.new(0, PART_SIZE.Y / 2, 0)
	end
	return tool
end

local function carry(factory: Factory, floor: number, key: string?): boolean
	const character = factory.Player.Character
	if not character then
		return false
	end
	InventoryServerService:PutAway(factory.Player)
	const tool = if key
		then (OverheadCarry.buildBrainrot(character, key))
		else buildPartTool(character, floor)
	if not tool then
		return false
	end
	tool.Parent = character
	factory.Carry = { Tool = tool, Key = key, Floor = floor }
	factory.Player:SetAttribute(Module.CarryAttribute, key or Module.CarriedPart)
	return true
end

local function returnToTable(factory: Factory, floor: number, key: string)
	const target = factory.Simulation.Floors[floor]
	if target then
		table.insert(target.Finished, 1, key)
		copyFloor(factory.State, target)
	end
end

-- Puts a carried brainrot back when the player died, or took something else
-- in their hands.
local function checkCarry(factory: Factory)
	const carried = factory.Carry
	if
		not carried
		or (
			carried.Tool.Parent == factory.Player.Character
			and getRoot(factory.Player)
			and not InventoryServerService:GetHeld(factory.Player)
		)
	then
		return
	end
	putDown(factory)
	if carried.Key then
		returnToTable(factory, carried.Floor, carried.Key)
	end
end

local function build(factory: Factory)
	const saved = getSaved(factory.Player)
	if saved and not saved.Built() then
		saved.Built(true)
		const button = factory.Container:FindFirstChild("StartButton")
		if button then
			button:Destroy()
		end
		placeBuildings(factory)
		notify(factory.Player, "Success", "Your factory is built!")
		progress(factory, "Built", nil)
	end
end

local function buySlots(factory: Factory)
	const saved = getSaved(factory.Player)
	const price = if saved then Module.getSlotPrice(saved.SlotLevel()) else nil
	if saved and price and pay(factory.Player, price) then
		saved.SlotLevel(saved.SlotLevel() + 1)
		refreshSlotButton(factory)
		refreshState(factory)
		notify(factory.Player, "Success", `+{Module.SlotsPerUpgrade} display slots!`)
		progress(factory, "Slots", nil)
	end
end

local function hire(factory: Factory, floor: number, button: string)
	const saved = getSaved(factory.Player)
	const price = Module.getStaffPrice(floor, button)
	if saved and price and pay(factory.Player, price) then
		const hired = table.clone(saved.Hired())
		hired[`{floor}/{button}`] = true
		saved.Hired(hired)
		const model = factory.FloorModels[floor]
		const pad = if model then (model :: any).Buttons:FindFirstChild(button) else nil
		if pad then
			pad:Destroy()
		end
		factory.Simulation:Hire(floor, button)
		refreshState(factory)
		progress(factory, "Staff", nil)
	end
end

-- The button the player stands on, and what pressing it does.
local function findPad(factory: Factory): (string?, (() -> ())?)
	const place, floor = getPlace(factory)
	if not place then
		return nil, nil
	end
	local function isOn(button: Instance?, halfSize: number): boolean
		const pad = if button then button:FindFirstChild("Pad") else nil
		if not pad or not pad:IsA("BasePart") then
			return false
		end
		const offset = factory.Pivot:PointToObjectSpace(pad.Position) - place
		return math.abs(offset.X) <= halfSize and math.abs(offset.Z) <= halfSize
	end

	if isOn(factory.Container:FindFirstChild("StartButton"), START_PAD_HALF_SIZE) then
		return "StartButton", function()
			build(factory)
		end
	end
	const model = if floor == 1 then factory.Headquarters else factory.FloorModels[floor]
	const buttons = if model then model:FindFirstChild("Buttons") else nil
	const list: { Instance } = if buttons then buttons:GetChildren() else {}
	for _, button in list do
		if isOn(button, PAD_HALF_SIZE) then
			const name = button.Name
			return `{floor}/{name}`,
				function()
					if name == "DisplaySlots" then
						buySlots(factory)
					else
						hire(factory, floor, name)
					end
				end
		end
	end
	return nil, nil
end

-- A button buys once when the player steps on it, so standing still never
-- spends twice.
local function checkPad(factory: Factory)
	const pad, press = findPad(factory)
	if pad ~= factory.Pad then
		factory.Pad = pad
		if press then
			press()
		end
	end
end

type Action = (factory: Factory, place: Vector3, floor: number, argument: unknown) -> string?

-- Each returns what stopped it, or nil when it worked.
const actions: { [string]: Action? } = {}

-- The desk a request names, when the player stands at it.
local function deskAt(place: Vector3, argument: unknown): number?
	const isDesk = typeof(argument) == "number"
		and argument % 1 == 0
		and argument >= 1
		and argument <= Module.DeskCount
	return if isDesk and isNear(place, FactoryLayout.deskSpot(argument :: number))
		then argument :: number
		else nil
end

-- Takes a part, or puts the one in hand back: with a part on every desk there
-- would be no way to get rid of it, and no free hands to craft.
actions.TakePart = function(factory, place, floor)
	const carried = factory.Carry
	if not factory.FloorModels[floor] or not isNear(place, FactoryLayout.Toolbox) then
		return TOO_FAR
	elseif carried and carried.Key then
		return HANDS_FULL
	elseif carried then
		putDown(factory)
		return nil
	end
	carry(factory, floor, nil)
	return nil
end

actions.DropPart = function(factory, place, floor, argument)
	const desk = deskAt(place, argument)
	const carried = factory.Carry
	if not desk then
		return TOO_FAR
	elseif not carried or carried.Key then
		return "Take a part first"
	elseif not factory.Simulation:DropPart(floor, desk) then
		return "This desk is busy"
	end
	putDown(factory)
	return nil
end

actions.Craft = function(factory, place, floor, argument)
	const desk = deskAt(place, argument)
	if not desk then
		return TOO_FAR
	elseif not factory.Simulation:Craft(floor, desk, workspace:GetServerTimeNow()) then
		return "Nothing to craft here"
	end
	return nil
end

actions.TakeFinished = function(factory, place, floor)
	if not isNear(place, FactoryLayout.Assembly) then
		return TOO_FAR
	elseif factory.Carry then
		return HANDS_FULL
	end
	const key = factory.Simulation:TakeFinished(floor)
	if not key then
		return "Nothing is finished yet"
	elseif not carry(factory, floor, key) then
		returnToTable(factory, floor, key)
		return HANDS_FULL
	end
	return nil
end

actions.Ship = function(factory, place, floor)
	const carried = factory.Carry
	const now = workspace:GetServerTimeNow()
	if not factory.FloorModels[floor] or not isNear(place, FactoryLayout.BeltStart) then
		return TOO_FAR
	elseif not carried or not carried.Key then
		return "Take a finished brainrot first"
	elseif not factory.Simulation:CanShip(floor, now) then
		return "The conveyor is full"
	end
	putDown(factory)
	factory.Simulation:Ship(floor, carried.Key, now)
	return nil
end

-- Puts the brainrot from the player's backpack in their hand back on the
-- floor's belt. It sells for its own worth, without the floor's bonus.
actions.PutOnBelt = function(factory, place, floor)
	const key = InventoryServerService:GetHeld(factory.Player)
	const now = workspace:GetServerTimeNow()
	if not factory.FloorModels[floor] or not isNear(place, FactoryLayout.BeltStart) then
		return TOO_FAR
	elseif factory.Carry then
		return HANDS_FULL
	elseif not key then
		return "Hold a brainrot first"
	elseif not factory.Simulation:CanShip(floor, now) then
		return "The conveyor is full"
	elseif not InventoryServerService:Remove(factory.Player, key) then
		return "Hold a brainrot first"
	end
	factory.Simulation:Ship(floor, key, now).IsPlaced = true
	return nil
end

-- Puts the brainrot in the player's hand on display, to sell it.
actions.Place = function(factory, place, floor)
	const key = InventoryServerService:GetHeld(factory.Player)
	if floor ~= 1 or not factory.Headquarters or not isNear(place, FactoryLayout.Landing) then
		return TOO_FAR
	elseif not key or InventoryServerService:GetCount(factory.Player, key) == 0 then
		return "Hold a brainrot first"
	elseif not factory.Simulation:Place(key, workspace:GetServerTimeNow()) then
		return "The display is full"
	end
	InventoryServerService:Remove(factory.Player, key)
	return nil
end

-- Takes one of the player's own brainrots off a belt or the display.
actions.TakeItem = function(factory, place, _floor, argument)
	const now = workspace:GetServerTimeNow()
	const item = if typeof(argument) == "number" then factory.Simulation.Items[argument] else nil
	if not item or item.Key == BrainrotModels.TokenKey then
		return "Tokens go to you at the end of the belt"
	elseif not factory.Simulation:IsAvailable(item, now) then
		return "A customer already took it"
	elseif not isNear(place, FactoryLayout.itemPoint(item, now)) then
		return TOO_FAR
	elseif not InventoryServerService:Add(factory.Player, item.Key) then
		return "Your inventory is still loading"
	end
	factory.Simulation:Take(item.Id, now)
	notify(factory.Player, "Success", "It's in your backpack")
	return nil
end

-- The podium a request names, when the player stands at it in their display
-- room.
local function podiumAt(factory: Factory, place: Vector3, argument: unknown): number?
	if
		typeof(argument) ~= "number"
		or argument ~= math.floor(argument)
		or argument < 1
		or argument > Module.MaxPodiums
		or not factory.Headquarters
	then
		return nil
	end
	return if isNear(place, FactoryLayout.podium(argument)) then argument else nil
end

local function setPodium(factory: Factory, index: number, key: string?)
	const saved = getSaved(factory.Player)
	const podiums = table.clone(saved.Podiums())
	podiums[tostring(index)] = key
	saved.Podiums(podiums)
	refreshState(factory)
end

-- Puts the brainrot in the player's hand on a podium. One already there goes
-- to the backpack.
actions.PlacePodium = function(factory, place, _floor, argument)
	const saved = getSaved(factory.Player)
	const index = podiumAt(factory, place, argument)
	const key = InventoryServerService:GetHeld(factory.Player)
	if not saved or not index then
		return TOO_FAR
	elseif index > openPodiums(saved) then
		return "Unlock this podium first"
	elseif not key or InventoryServerService:GetCount(factory.Player, key) == 0 then
		return "Hold a brainrot first"
	end
	const previous = saved.Podiums()[tostring(index)]
	if previous and not InventoryServerService:Add(factory.Player, previous) then
		return "Your inventory is still loading"
	elseif not InventoryServerService:Remove(factory.Player, key) then
		if previous then
			InventoryServerService:Remove(factory.Player, previous)
		end
		return "Hold a brainrot first"
	end
	setPodium(factory, index, key)
	return nil
end

-- Takes a brainrot off a podium into the backpack.
actions.TakePodium = function(factory, place, _floor, argument)
	const saved = getSaved(factory.Player)
	const index = podiumAt(factory, place, argument)
	const key = if saved and index then saved.Podiums()[tostring(index)] else nil
	if not index then
		return TOO_FAR
	elseif not key then
		return "This podium is empty"
	elseif not InventoryServerService:Add(factory.Player, key) then
		return "Your inventory is still loading"
	end
	setPodium(factory, index, nil)
	notify(factory.Player, "Success", "It's in your backpack")
	return nil
end

-- Spends a token on a roll of the picked floor's pool. Reels land on tiles
-- until one lands on a brainrot, or four Bonuses in a row make an ultra roll;
-- the client plays the reels from what it is sent.
actions.Roll = function(factory, _place, _floor, _argument)
	const saved = getSaved(factory.Player)
	const now = workspace:GetServerTimeNow()
	if not saved or not saved.Built() then
		return "Build your factory first"
	elseif saved.RollTokens() < 1 then
		return "No roll tokens yet: your factory makes them"
	elseif now < factory.RollEndsAt then
		return "Still rolling"
	end
	local chain: FactorySharedService.RollChain = { Luck = 1, Bonuses = 0 }
	const tiles: { FactorySharedService.RollTile } = {}
	while chain.Bonuses < Module.UltraBonuses do
		const tile = Module.getRollTile(chain, random:NextNumber())
		if tile == "Brainrot" then
			break
		end
		table.insert(tiles, tile)
		chain = Module.addRollTile(chain, tile :: FactorySharedService.RollTile)
	end
	const isUltra = chain.Bonuses >= Module.UltraBonuses
	const seconds = (#tiles + 1) * Module.RollSeconds
	const floor = rollFloor(saved)
	const key = rollBrainrot(factory.Player, floor, chain, isUltra, seconds)
	if not InventoryServerService:Add(factory.Player, key) then
		return "Your inventory is still loading"
	end
	saved.RollTokens(saved.RollTokens() - 1)
	-- The cards are sealed, so whichever one the player taps holds the brainrot
	-- already given; these two show on the others.
	const missed = {}
	if isUltra then
		for _ = 1, 2 do
			const name = Module.rollUltra(floor, random:NextNumber(), chain.Luck) or ""
			table.insert(missed, BrainrotCatalog.entryKey("Diamond", name))
		end
	end
	-- The client may finish its reels a little early.
	factory.RollEndsAt = now + seconds * 0.8
	if network then
		network:fire(factory.Player, "ReceiveRoll", {
			Floor = floor,
			Tiles = tiles,
			Key = key,
			Luck = chain.Luck,
			IsUltra = isUltra,
			Missed = if isUltra then missed else nil,
		})
	end
	return nil
end

-- Picks the floor whose pool the player rolls: one they have open.
actions.SetRollFloor = function(factory, _place, _floor, argument)
	const saved = getSaved(factory.Player)
	if
		not saved
		or typeof(argument) ~= "number"
		or argument ~= math.floor(argument)
		or argument < Module.FirstFloor
		or argument > math.min(saved.Floors(), Module.MaxFloor)
	then
		return "Buy that floor first"
	end
	saved.RollFloor(argument)
	return nil
end

-- Unlocks the next podium.
actions.UnlockPodium = function(factory, place, _floor, argument)
	const saved = getSaved(factory.Player)
	const index = podiumAt(factory, place, argument)
	if not saved or not index then
		return TOO_FAR
	end
	const open = openPodiums(saved)
	const price = Module.getPodiumPrice(open)
	if index ~= open + 1 or not price then
		return "Unlock the podiums in order"
	elseif pay(factory.Player, price) then
		saved.PodiumLevel(saved.PodiumLevel() + 1)
		refreshState(factory)
		notify(factory.Player, "Success", "Podium unlocked!")
	end
	return nil
end

actions.Upgrade = function(factory, _place, floor, argument)
	const saved = getSaved(factory.Player)
	if floor ~= 1 or not factory.Headquarters then
		return TOO_FAR
	elseif not saved or typeof(argument) ~= "string" or not (Module.Upgrades :: any)[argument] then
		return "Unknown upgrade"
	end
	const kind = argument :: any
	const level = (saved.Upgrades() :: any)[kind]
	const price = Module.getUpgradePrice(kind, level)
	if not price then
		return "This upgrade is at its highest level"
	elseif pay(factory.Player, price) then
		(saved.Upgrades :: any)[kind](level + 1)
		refreshState(factory)
	end
	return nil
end

actions.BuyFloor = function(factory)
	buyFloor(factory)
	return nil
end

-- Rides the elevator. Floor 0 is the display room.
actions.GoToFloor = function(factory, _place, _floor, argument)
	const character = factory.Player.Character
	if
		typeof(argument) ~= "number"
		or not character
		or not factory.Headquarters
		or not (argument == 0 or argument == 1 or factory.FloorModels[argument])
	then
		return "This floor is locked"
	end
	-- Facing into the room, with the elevator behind.
	local spot, facing = FactoryLayout.DisplayEntrance, Vector3.zAxis
	if argument == 1 then
		spot, facing = FactoryLayout.Elevator, -Vector3.zAxis
	elseif argument > 1 then
		spot = FactoryLayout.FloorElevator + FactoryLayout.floorOffset(argument)
		facing = -Vector3.xAxis
	end
	character:PivotTo(
		factory.Pivot * CFrame.lookAlong(spot + Vector3.yAxis * ARRIVE_HEIGHT, facing)
	)
	return nil
end

--[[
	Client request: use something in the player's own factory. Returns what
	stopped it, or nil when it worked.
]]
function Module:RequestAction(player: Player, name: unknown, argument: unknown): string?
	const factory = factories[player]
	const action = if typeof(name) == "string" then actions[name] else nil
	if not factory or not action or not RateLimit.allow(player, "Factory", REQUEST_COOLDOWN) then
		return "Try again"
	end
	const place, floor = getPlace(factory)
	if not place then
		return "Try again"
	end
	const problem = action(factory, place, floor, argument)
	if not problem then
		progress(factory, name :: string, argument)
	end
	return problem
end

local function factoryOn(plotId: number): Factory?
	const owner = PlotServerService:GetOwner(plotId)
	return if owner then factories[owner] else nil
end

--[[
	A brainrot on the belts or display of a plot, or nil once a customer has it.
	Tokens are not found: only their owner gets them.
]]
function Module:FindItem(plotId: number, itemId: number): FactorySimulation.Item?
	const factory = factoryOn(plotId)
	const item = if factory then factory.Simulation.Items[itemId] else nil
	if
		factory
		and item
		and item.Key ~= BrainrotModels.TokenKey
		and factory.Simulation:IsAvailable(item, workspace:GetServerTimeNow())
	then
		return item
	end
	return nil
end

--[[
	Takes a brainrot out of a plot's factory. Returns false when it is gone.
]]
function Module:RemoveItem(plotId: number, itemId: number): boolean
	const factory = factoryOn(plotId)
	return factory ~= nil and factory.Simulation:Take(itemId, workspace:GetServerTimeNow()) ~= nil
end

--[[
	Whether the player stands near a brainrot of a plot.
]]
function Module:IsNearItem(player: Player, plotId: number, item: FactorySimulation.Item): boolean
	const factory = factoryOn(plotId)
	const root = getRoot(player)
	if not factory or not root then
		return false
	end
	const point = FactoryLayout.itemPoint(item, workspace:GetServerTimeNow())
	return (root.Position - factory.Pivot * point).Magnitude <= REACH
end

local function payPodiums(factory: Factory)
	factory.PodiumBank += podiumIncome(factory.Player) * SCREEN_SECONDS
	if factory.PodiumBank * CashServerService:GetMultiplier(factory.Player) >= 1 then
		CashServerService:AddEarnings(factory.Player, factory.PodiumBank)
		factory.PodiumBank = 0
	end
end

-- Tokens on the belts are delivered, brainrots a customer is paying for are
-- sold, and the other brainrots the player put out go back to them.
local function settle(factory: Factory)
	for _, item in factory.Simulation.Items do
		if item.Key == BrainrotModels.TokenKey then
			addTokens(factory.Player, 1)
		elseif not item.PaidAt then
			InventoryServerService:Add(factory.Player, item.Key)
		elseif not item.IsPaid then
			CashServerService:AddEarnings(factory.Player, salePrice(factory.Player, item.Key, nil))
		end
	end
end

function Module:Init()
	const root = Instance.new("Folder")
	root.Name = Module.StateFolderName
	root.Parent = ReplicatedStorage
	stateRoot = root
	network = Networker.server.new("Factory", Module :: any, { Module.RequestAction } :: any)
	CashServerService:SetIncomeProvider(function(player: Player): number
		return Module:GetIncome(player)
	end)
end

function Module:Start()
	local function onPlayerAdded(player: Player)
		if DataServerService:WaitForDataAsync(player) then
			startFactory(player)
		end
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		const factory = factories[player]
		if factory then
			settle(factory)
			destroyFactory(factory)
		end
	end)

	local sinceStep, sinceScreens = 0, 0
	RunService.Heartbeat:Connect(function(deltaTime: number)
		sinceStep += deltaTime
		sinceScreens += deltaTime
		if sinceStep < STEP_SECONDS then
			return
		end
		sinceStep = 0
		const isScreenTime = sinceScreens >= SCREEN_SECONDS
		if isScreenTime then
			sinceScreens = 0
		end
		const now = workspace:GetServerTimeNow()
		for _, factory in factories do
			checkCarry(factory)
			checkPad(factory)
			factory.Simulation:Step(now)
			if isScreenTime then
				payPodiums(factory)
				refreshState(factory)
			end
		end
	end)
end

return Module
