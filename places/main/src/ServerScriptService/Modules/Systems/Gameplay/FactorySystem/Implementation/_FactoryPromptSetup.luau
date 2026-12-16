--!strict

--[[
	What the player can use with E in their own factory, and on any brainrot
	nearby. The prompts only exist on this client, and only where they would do
	something; the server checks every use.
]]

const Players = game:GetService("Players")
const RunService = game:GetService("RunService")

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const BrainrotModels = require("@game/ServerScriptService/Modules/Utilities/BrainrotModels")
const InterfaceFormat = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/InterfaceFormat"
)
const InventorySharedService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/InventorySystem/SystemPackage/InventorySharedService"
)
const PlotSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/PlotSystem/SystemPackage/PlotSharedService"
)

const FactoryClientService = require("../SystemPackage/FactoryClientService")
const FactoryLayout = require("../SystemPackage/FactoryLayout")
const FactorySharedService = require("../SystemPackage/FactorySharedService")

const CHECK_SECONDS = 0.1
const ACTIVATION_DISTANCE = 11
-- From the ground to the middle of a prompt.
const PROMPT_HEIGHT = 3.5
const ITEM_PROMPT_HEIGHT = 2

type Spot = {
	Prompt: ProximityPrompt,
	Part: BasePart,
	Press: () -> (),
}

local Module = {}

const spots: { [string]: Spot } = {}
local folder: Folder

--[[
	Shows a prompt, making it the first time. One without text hides.
]]
local function setPrompt(
	name: string,
	place: Vector3?,
	action: string?,
	object: string,
	press: (() -> ())?
)
	local spot = spots[name]
	if not place or not action then
		if spot then
			spot.Prompt.Enabled = false
		end
		return
	end
	if not spot then
		const part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Size = Vector3.one
		part.Transparency = 1
		const prompt = Instance.new("ProximityPrompt")
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.MaxActivationDistance = ACTIVATION_DISTANCE
		prompt.RequiresLineOfSight = false
		prompt.Style = Enum.ProximityPromptStyle.Custom
		prompt.Parent = part
		part.Parent = folder
		const created: Spot = { Prompt = prompt, Part = part, Press = function() end }
		prompt.Triggered:Connect(function()
			created.Press()
		end)
		spots[name] = created
		spot = created
	end
	if press then
		spot.Press = press
	end
	spot.Part.Position = place
	spot.Prompt.ActionText = action
	spot.Prompt.ObjectText = object
	spot.Prompt.Enabled = true
end

local function act(action: string, argument: (number | string)?): () -> ()
	return function()
		FactoryClientService:ActAsync(action, argument)
	end
end

local function nameOf(key: string): string
	const entry = BrainrotCatalog.getEntry(key)
	if not entry then
		return key
	end
	return if entry.Mutation == "Normal" then entry.Name else `{entry.Mutation} {entry.Name}`
end

-- The prompts of the production floor the player is on.
local function checkFloor(
	config: Instance?,
	floor: number,
	pivot: CFrame,
	carried: string?,
	isHolding: boolean
)
	local function at(spot: Vector3): Vector3
		return pivot * (spot + FactoryLayout.floorOffset(floor) + Vector3.yAxis * PROMPT_HEIGHT)
	end
	const isCarryingPart = carried == FactoryClientService.CarriedPart
	const isCarryingBrainrot = carried ~= nil and not isCarryingPart
	local function setWhen(
		name: string,
		isShown: boolean,
		spot: Vector3,
		action: string,
		object: string,
		press: () -> ()
	)
		setPrompt(name, at(spot), if config and isShown then action else nil, object, press)
	end

	setWhen(
		"Toolbox",
		not isCarryingBrainrot,
		FactoryLayout.Toolbox,
		if isCarryingPart then "Put Part Back" else "Take Part",
		"Toolbox",
		act("TakePart")
	)
	for desk = 1, FactoryClientService.DeskCount do
		const state = if config then config:GetAttribute(`Desk{desk}`) else nil
		const canDrop = isCarryingPart and state == "Empty"
		const canCraft = carried == nil and state == "Material"
		setWhen(
			`Desk{desk}`,
			canDrop or canCraft,
			FactoryLayout.deskSpot(desk),
			if canDrop then "Drop Part" else "Craft",
			`Desk {desk}`,
			act(if canDrop then "DropPart" else "Craft", desk)
		)
	end
	const finished = if config then config:GetAttribute("Finished") :: string? else nil
	setWhen(
		"Assembly",
		carried == nil and finished ~= nil and finished ~= "",
		FactoryLayout.Assembly,
		"Take Brainrot",
		"Assembly Table",
		act("TakeFinished")
	)
	-- A brainrot from the backpack goes back on the belt too.
	setWhen(
		"Belt",
		isCarryingBrainrot or (carried == nil and isHolding),
		FactoryLayout.BeltStart,
		"Put On Conveyor",
		"Conveyor",
		act(if isCarryingBrainrot then "Ship" else "PutOnBelt")
	)
	setWhen("Manager", carried == nil, FactoryLayout.Manager, "Manage", "Floor Manager", function()
		FactoryClientService.ManagerRequested:Fire(floor)
	end)
end

type NearItem = { PlotId: number, Id: number, Key: string, Place: Vector3 }

-- The brainrot nearest to the player on any plot's belts or display, while no
-- customer has it.
local function findItem(root: Folder, position: Vector3, now: number): NearItem?
	local nearest: NearItem? = nil
	local nearestDistance = ACTIVATION_DISTANCE
	const plots = PlotSharedService:GetPlots()
	for _, state in root:GetChildren() do
		const plotId = tonumber(state.Name) or 0
		const plot = plots[plotId]
		const items = state:FindFirstChild("Items")
		-- A plot is 200 studs wide.
		if not plot or not items or (plot:GetPivot().Position - position).Magnitude > 260 then
			continue
		end
		const pivot = plot:GetPivot()
		for _, config in items:GetChildren() do
			const takenAt = config:GetAttribute("TakenAt") :: number?
			const key = config:GetAttribute("Key") :: string?
			if not key or key == BrainrotModels.TokenKey or (takenAt and now >= takenAt) then
				continue
			end
			const place = pivot
				* FactoryLayout.itemPoint({
					Floor = config:GetAttribute("Floor") :: number?,
					Speed = config:GetAttribute("Speed") :: number,
					StartedAt = config:GetAttribute("StartedAt") :: number,
					MainAt = config:GetAttribute("MainAt") :: number,
					Slot = config:GetAttribute("Slot") :: number?,
					ShownAt = config:GetAttribute("ShownAt") :: number?,
				}, now)
			const distance = (place - position).Magnitude
			if distance < nearestDistance then
				nearestDistance = distance
				nearest = {
					PlotId = plotId,
					Id = tonumber(config.Name) or 0,
					Key = key,
					Place = place,
				}
			end
		end
	end
	return nearest
end

local function checkItem(root: Folder, position: Vector3, isCarrying: boolean)
	const now = workspace:GetServerTimeNow()
	const item = if isCarrying then nil else findItem(root, position, now)
	if not item then
		setPrompt("Item", nil, nil, "")
		return
	end
	const place = item.Place + Vector3.yAxis * ITEM_PROMPT_HEIGHT
	if item.PlotId == PlotSharedService:GetPlotId(Players.LocalPlayer) then
		setPrompt("Item", place, "Take", nameOf(item.Key), act("TakeItem", item.Id))
	else
		const price = FactoryClientService:GetStealText(item.PlotId, item.Key)
		setPrompt("Item", place, price, nameOf(item.Key), function()
			FactoryClientService.StealRequested:Fire(item.PlotId, item.Id)
		end)
	end
end

-- The podiums in the player's display room: place the held brainrot, take
-- one off, or unlock the next.
local function checkPodiums(state: Instance, pivot: CFrame, isHolding: boolean)
	const isBuilt = state:GetAttribute("Built") == true
	const open = state:GetAttribute("Podiums") :: number? or 0
	for index = 1, FactorySharedService.MaxPodiums do
		const key = state:GetAttribute(`Podium{index}`) :: string?
		local action: string?, request: string = nil, "PlacePodium"
		if index <= open and isHolding then
			action = if key then "Swap" else "Place"
		elseif index <= open and key then
			action, request = "Take", "TakePodium"
		elseif index == open + 1 then
			const price = FactorySharedService.getPodiumPrice(open)
			if price then
				action, request = `Unlock {InterfaceFormat.formatCash(price)}`, "UnlockPodium"
			end
		end
		setPrompt(
			`Podium{index}`,
			pivot * (FactoryLayout.podium(index) + Vector3.yAxis * ITEM_PROMPT_HEIGHT),
			if isBuilt then action else nil,
			if key then nameOf(key) else "Podium",
			act(request, index)
		)
	end
end

-- The prompts of the machines in the headquarters.
local function checkMachines(isBuilt: boolean, pivot: CFrame, isHolding: boolean)
	local function setMachine(
		name: string,
		spot: Vector3,
		action: string?,
		object: string,
		machine: string
	)
		setPrompt(
			name,
			pivot * (spot + Vector3.yAxis * PROMPT_HEIGHT),
			if isBuilt then action else nil,
			object,
			function()
				FactoryClientService.MachineRequested:Fire(machine)
			end
		)
	end
	setMachine(
		"MutationMachine",
		FactoryLayout.MutationMachine,
		if isHolding then "Mutate" else nil,
		"Mutation Machine",
		"Mutate"
	)
	setMachine("PrizeWheel", FactoryLayout.PrizeWheel, "Spin", "Daily Spin", "Spin")
	for index, spot in FactoryLayout.CapsuleMachines do
		setMachine(`CapsuleMachine{index}`, spot, "Open", "Mystery Capsule", "Capsule")
	end
end

local function check(root: Folder)
	const player = Players.LocalPlayer
	const character = player.Character
	const rootPart = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not rootPart or not rootPart:IsA("BasePart") then
		return
	end
	const carried = player:GetAttribute(FactoryClientService.CarryAttribute) :: string?
	checkItem(root, rootPart.Position, carried ~= nil)

	const plot = PlotSharedService:GetPlot(player)
	const state = FactoryClientService:GetOwnState()
	if not plot or not state then
		return
	end
	const pivot = plot:GetPivot()
	const floor = FactoryLayout.floorAt(pivot:PointToObjectSpace(rootPart.Position).Y)
	const isHolding = player:GetAttribute(InventorySharedService.HeldAttribute) ~= nil
	checkFloor(state:FindFirstChild(`Floor{floor}`), floor, pivot, carried, isHolding)
	checkMachines(state:GetAttribute("Built") == true, pivot, isHolding)
	checkPodiums(state, pivot, isHolding)
	setPrompt(
		"Display",
		pivot * (FactoryLayout.Landing + Vector3.yAxis * PROMPT_HEIGHT),
		if isHolding and state:GetAttribute("Built") then "Put On Display" else nil,
		"Sell Brainrot",
		act("Place")
	)
end

function Module:Start()
	task.spawn(function()
		const root = FactoryClientService:WaitForFactoriesAsync()
		folder = Instance.new("Folder")
		folder.Name = "FactoryPrompts"
		folder.Parent = workspace
		local sinceCheck = 0
		RunService.Heartbeat:Connect(function(deltaTime: number)
			sinceCheck += deltaTime
			if sinceCheck >= CHECK_SECONDS then
				sinceCheck = 0
				check(root)
			end
		end)
	end)
end

return Module
