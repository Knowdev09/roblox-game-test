--!strict

--[[
	Draws one plot's factory on the client: the brainrots on its belts and
	display, its customers, and everyone working on the floor being looked at.
	Everything follows the times in the plot's state folder, so every client
	sees the same without the server moving a single part.
]]

const Players = game:GetService("Players")
const ReplicatedStorage = game:GetService("ReplicatedStorage")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const BrainrotLabel = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/BrainrotLabel"
)
const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const BrainrotModels = require("@game/ServerScriptService/Modules/Utilities/BrainrotModels")

const FactoryClientService = require("../SystemPackage/FactoryClientService")
const FactoryLayout = require("../SystemPackage/FactoryLayout")
const FactorySharedService = require("../SystemPackage/FactorySharedService")
const FactoryCharacters = require("./FactoryCharacters")
const FactoryEffects = require("./FactoryEffects")

const ITEM_SIZE = 3.5
const MANAGER_SIZE = 5
const PART_HEIGHT = 2
const GLOW_COLOR = Color3.fromRGB(255, 210, 78)
const GLOW_WAITING_TRANSPARENCY = 0.6
const GLOW_FILL_DONE = 0.35
const PART_COLOR = Color3.fromRGB(255, 176, 46)
const PODIUM_WIDTH = 4.5
const PODIUM_COLOR = Color3.fromRGB(255, 210, 78)
const PODIUM_LOCKED_COLOR = Color3.fromRGB(150, 150, 160)
const PODIUM_LOCKED_TRANSPARENCY = 0.5
-- A customer walks in for this long before taking a brainrot.
const APPROACH_SECONDS = 4.5
const MIN_APPROACH_SECONDS = 0.5
-- Customers stand this far in front of what they look at.
const CUSTOMER_GAP = 3
-- More customers than this on a plot only cost frames.
const MAX_CUSTOMERS = 16
-- Above a character's head, for what they carry.
const CARRY_HEIGHT = 5.4
-- Parts of a worker's time: to the toolbox, back, then crafting.
const TO_TOOLBOX_SHARE = 0.3
const WALK_SHARE = 0.6
const FINISHED_GAP = 3.2
const DESK_COUNT = FactorySharedService.DeskCount
-- The display faces the shop's entrance.
const DISPLAY_TURN = CFrame.identity
-- A moment older than this when first seen happened before the plot came into
-- view, so it plays no effect.
const CUE_SECONDS = 1

type ItemState = {
	Key: string,
	Floor: number?,
	Speed: number,
	StartedAt: number,
	MainAt: number,
	Slot: number?,
	Shelf: number?,
	ShownAt: number?,
	TakenAt: number?,
	PaidAt: number?,
	-- The slot it was shown in, after a customer took it.
	LastSlot: number?,
}
type ItemView = {
	State: ItemState,
	Built: BrainrotModels.Built?,
	Customer: FactoryCharacters.Character?,
	Connection: RBXScriptConnection,
	LastPoint: Vector3?,
	IsIdling: boolean,
	-- Takes down the label shown while it is on display.
	DestroyLabel: (() -> ())?,
	HasLanded: boolean,
	HasPaid: boolean,
}
type PodiumView = {
	Base: BasePart,
	IsOpen: boolean?,
	Key: string?,
	Built: BrainrotModels.Built?,
	DestroyLabel: (() -> ())?,
}
type DeskPart = {
	Model: Instance,
	-- At the part's feet; moving it moves the whole part.
	Root: BasePart,
	Dust: ParticleEmitter,
	Glow: Highlight?,
	-- From the root up to the part's feet.
	Lift: number,
}
type FloorView = {
	Config: Instance,
	Number: number,
	Folder: Folder,
	Workers: { [string]: FactoryCharacters.Character },
	Parts: { [number]: DeskPart },
	DeskStates: { [number]: string? },
	Carried: BrainrotModels.Built?,
	CarriedKey: string?,
	Finished: { BrainrotModels.Built },
	FinishedKeys: string,
	Manager: BrainrotModels.Built?,
	ManagerKey: string?,
	-- Until its finished brainrots are first read, a change is not a new one.
	IsFresh: boolean,
}

local Scene = {}
Scene.__index = Scene

export type Scene = typeof(setmetatable(
	{} :: {
		_State: Instance,
		_Plot: Model,
		_Pivot: CFrame,
		_Folder: Folder,
		_Items: { [Instance]: ItemView },
		_Connections: { RBXScriptConnection },
		_Floor: FloorView?,
		_Podiums: { PodiumView },
		_IsOwn: boolean,
	},
	Scene
))

local Module = {}

local function cue(name: string, position: Vector3, isHeard: boolean)
	FactoryClientService.Cued:Fire(name, position, isHeard)
end

-- Rarities that come out of their parts with a colored burst.
const REVEALED_RARITIES: { [string]: true? } = {
	Rare = true,
	Epic = true,
	Legendary = true,
	Mythic = true,
}

-- The parts combining into a brainrot, with a reveal for a rare one. The
-- owner always hears the reveal, even where the combine itself is quiet.
local function combine(key: string, position: Vector3, isHeard: boolean, isOwn: boolean)
	cue("Combine", position, isHeard)
	const entry = BrainrotCatalog.getEntry(key)
	if entry and REVEALED_RARITIES[entry.Rarity] then
		cue(`Reveal/{entry.Rarity}`, position, isOwn)
	end
end

local function readItem(config: Instance, last: ItemState?): ItemState
	const slot = config:GetAttribute("Slot") :: number?
	return {
		Key = config:GetAttribute("Key") :: string,
		Floor = config:GetAttribute("Floor") :: number?,
		Speed = config:GetAttribute("Speed") :: number,
		StartedAt = config:GetAttribute("StartedAt") :: number,
		MainAt = config:GetAttribute("MainAt") :: number,
		Slot = slot,
		Shelf = config:GetAttribute("Shelf") :: number?,
		ShownAt = config:GetAttribute("ShownAt") :: number?,
		TakenAt = config:GetAttribute("TakenAt") :: number?,
		PaidAt = config:GetAttribute("PaidAt") :: number?,
		LastSlot = slot or (if last then last.LastSlot else nil),
	}
end

local function showLabel(view: ItemView, isShown: boolean)
	const built = view.Built
	if isShown and built and not view.DestroyLabel then
		view.DestroyLabel = Vide.root(function(destroy)
			const label = BrainrotLabel.build(built.Base, view.State.Key, built.Height)
			if label then
				label.Parent = built.Model
			end
			return destroy
		end)
	elseif not isShown and view.DestroyLabel then
		view.DestroyLabel()
		view.DestroyLabel = nil
	end
end

local function destroyBuilt(built: BrainrotModels.Built?)
	if built then
		built.Model:Destroy()
		built.Base:Destroy()
	end
end

local function spawnBrainrot(key: string, size: number, parent: Instance): BrainrotModels.Built?
	const built = BrainrotModels.build(key, size)
	if built then
		built.Base.Anchored = true
		built.Base.Parent = built.Model
		built.Model.Parent = parent
	end
	return built
end

-- Managers have models of their own, in ReplicatedStorage.Managers by key.
local function spawnManager(key: string, parent: Instance): BrainrotModels.Built?
	const managers = ReplicatedStorage:FindFirstChild("Managers")
	const template = if managers then managers:FindFirstChild(key) else nil
	if not template then
		return nil
	end
	const built = BrainrotModels.fromTemplate(template, MANAGER_SIZE)
	built.Base.Anchored = true
	built.Base.Parent = built.Model
	built.Model.Parent = parent
	return built
end

function Module.new(state: Instance, plot: Model, parent: Instance): Scene
	const folder = Instance.new("Folder")
	folder.Name = state.Name
	folder.Parent = parent
	const self = setmetatable({
		_State = state,
		_Plot = plot,
		_Pivot = plot:GetPivot(),
		_Folder = folder,
		_Items = {},
		_Connections = {},
		_Floor = nil :: FloorView?,
		_Podiums = {},
		_IsOwn = state:GetAttribute("OwnerId") == Players.LocalPlayer.UserId,
	}, Scene) :: any

	const items = state:WaitForChild("Items")
	local function onItemAdded(config: Instance)
		const key = config:GetAttribute("Key") :: string
		const built = spawnBrainrot(key, ITEM_SIZE, folder)
		const entry = BrainrotCatalog.getEntry(key)
		if built and entry then
			FactoryEffects.attachAura(built.Base, built.Height, entry.Mutation)
		end
		const view: ItemView = {
			State = readItem(config, nil),
			Built = built,
			Customer = nil,
			Connection = nil :: any,
			LastPoint = nil,
			IsIdling = false,
			DestroyLabel = nil,
			HasLanded = false,
			HasPaid = false,
		}
		view.Connection = config.AttributeChanged:Connect(function()
			view.State = readItem(config, view.State)
		end)
		self._Items[config] = view
	end
	local function onItemRemoved(config: Instance)
		const view = self._Items[config]
		if view then
			self._Items[config] = nil
			view.Connection:Disconnect()
			showLabel(view, false)
			destroyBuilt(view.Built)
			if view.Customer then
				view.Customer.Model:Destroy()
			end
		end
	end
	self._Connections = {
		items.ChildAdded:Connect(onItemAdded),
		items.ChildRemoved:Connect(onItemRemoved),
	}
	for _, config in items:GetChildren() do
		onItemAdded(config)
	end
	return self
end

-- Where a customer is: walking in, waiting, carrying to the counter, or
-- leaving. Nil while out of sight.
local function customerAt(
	state: ItemState,
	now: number
): (Vector3?, Vector3, FactoryCharacters.Motion)
	const takenAt = state.TakenAt
	const slot = state.LastSlot
	-- Busy shops browse quickly: the customer walks in faster to keep up.
	local approach = APPROACH_SECONDS
	if takenAt and state.ShownAt then
		approach = math.clamp(takenAt - state.ShownAt, MIN_APPROACH_SECONDS, APPROACH_SECONDS)
	end
	if not takenAt or not slot or now < takenAt - approach then
		return nil, Vector3.zero, "Idle"
	end
	const shelf = FactoryLayout.slot(slot) * Vector3.new(1, 0, 1)
		+ Vector3.new(0, FactoryLayout.Counter.Y, -CUSTOMER_GAP)
	local from, to, alpha
	if now < takenAt then
		from, to = FactoryLayout.StreetSide, shelf
		alpha = 1 - (takenAt - now) / approach
	elseif not state.PaidAt or now < state.PaidAt then
		from, to = shelf, FactoryLayout.Counter
		alpha = (now - takenAt) / FactorySharedService.CheckoutSeconds
	else
		from, to = FactoryLayout.Counter, FactoryLayout.StreetSide
		alpha = (now - state.PaidAt) / FactorySharedService.LeaveSeconds
	end
	const motion: FactoryCharacters.Motion = if alpha < 1 then "Walk" else "Idle"
	return from:Lerp(to, math.clamp(alpha, 0, 1)), to - from, motion
end

local function stepItem(
	self: Scene,
	view: ItemView,
	now: number,
	deltaTime: number,
	canAddCustomer: boolean
): boolean
	const state = view.State
	const place, direction, motion: FactoryCharacters.Motion = customerAt(state, now)
	local customer = view.Customer
	if place and not customer and canAddCustomer and FactoryCharacters.isReady() then
		customer = FactoryCharacters.create("Customer", state.StartedAt, self._Folder)
		view.Customer = customer
	end
	if place and customer then
		FactoryCharacters.move(
			customer,
			self._Pivot * place,
			self._Pivot:VectorToWorldSpace(direction),
			motion,
			deltaTime
		)
	end

	if state.PaidAt and not view.HasPaid and now >= state.PaidAt then
		view.HasPaid = true
		if now - state.PaidAt < CUE_SECONDS then
			cue("Sale", self._Pivot * FactoryLayout.Counter, false)
		end
	end
	const shownAt = state.ShownAt
	const isShown = state.Slot ~= nil or state.Shelf ~= nil
	if isShown and state.Floor and shownAt and not view.HasLanded then
		const landedAt = shownAt + FactoryLayout.JumpSeconds
		if now >= landedAt then
			view.HasLanded = true
			if now - landedAt < CUE_SECONDS then
				cue("Land", self._Pivot * FactoryLayout.itemPoint(state, now), self._IsOwn)
			end
		end
	end

	const built = view.Built
	if not built then
		return customer ~= nil
	end
	if state.PaidAt then
		showLabel(view, false)
		-- A customer has it. Without room for another customer, it just goes.
		if customer then
			const root = customer.Root.CFrame
			built.Base.CFrame = root.Rotation
				+ root.Position
				+ Vector3.yAxis * (CARRY_HEIGHT - customer.Height)
		else
			destroyBuilt(built)
			view.Built = nil
		end
		return customer ~= nil
	end

	const point = FactoryLayout.itemPoint(state, now)
	if view.LastPoint ~= point then
		const last = view.LastPoint
		view.LastPoint = point
		const heading = if last then (point - last) * Vector3.new(1, 0, 1) else Vector3.zero
		const turn = if isShown
			then DISPLAY_TURN
			elseif heading.Magnitude > 0.001 then CFrame.lookAlong(Vector3.zero, heading)
			else (self._Pivot:Inverse() * built.Base.CFrame).Rotation
		built.Base.CFrame = self._Pivot * (turn + point)
	end
	if isShown and not view.IsIdling then
		view.IsIdling = true
		BrainrotModels.playIdle(built.Model, state.Key)
	end
	showLabel(view, isShown)
	return customer ~= nil
end

local function destroyFloor(view: FloorView)
	view.Folder:Destroy()
end

local function floorPoint(self: Scene, floor: number, spot: Vector3): Vector3
	return self._Pivot * (spot + FactoryLayout.floorOffset(floor))
end

local function attribute(config: Instance, name: string): any
	return config:GetAttribute(name)
end

-- What the label above a desk says about its part.
local function deskText(state: string?, share: number): string
	if state == "Working" then
		return `{math.floor(math.clamp(share, 0, 1) * 100)}%`
	end
	return if state == "Done" then "Done" elseif state == "Material" then "Craft it" else "Ready"
end

local function showDeskText(self: Scene, floor: number, desk: number, text: string)
	const factory = self._Plot:FindFirstChild("Factory")
	const model = if factory then factory:FindFirstChild(`Floor{floor}`) else nil
	const desks = if model then model:FindFirstChild("Desks") else nil
	const deskModel = if desks then desks:FindFirstChild(`Desk{desk}`) else nil
	const label = if deskModel then deskModel:FindFirstChild("Progress", true) else nil
	if label and label:IsA("TextLabel") and label.Text ~= text then
		label.Text = text
	end
end

-- A part being made: a black silhouette of the floor's brainrot, with an
-- outline on the player's own plot (there are few outlines to go round).
local function createPart(view: FloorView, isOwn: boolean): DeskPart
	const name = FactorySharedService.getBrainrot(view.Number)
	const silhouette = if name then BrainrotModels.silhouette(name, PART_HEIGHT) else nil
	local model: Instance, root: BasePart
	if silhouette then
		model, root = silhouette.Model, silhouette.Base
		root.Anchored = true
		root.Parent = model
	else
		const block = Instance.new("Part")
		block.Anchored = true
		block.CanCollide = false
		block.CanQuery = false
		block.CanTouch = false
		block.Color = PART_COLOR
		block.Material = Enum.Material.SmoothPlastic
		block.Size = Vector3.one * PART_HEIGHT
		model, root = block, block
	end
	model.Parent = view.Folder
	local glow: Highlight? = nil
	if isOwn then
		const created = Instance.new("Highlight")
		created.FillColor = GLOW_COLOR
		created.FillTransparency = 1
		created.OutlineColor = GLOW_COLOR
		created.DepthMode = Enum.HighlightDepthMode.Occluded
		created.Adornee = model
		created.Parent = model
		glow = created
	end
	return {
		Model = model,
		Root = root,
		Dust = FactoryEffects.attachDust(root),
		Glow = glow,
		Lift = if silhouette then 0 else PART_HEIGHT / 2,
	}
end

local function stepDesk(self: Scene, view: FloorView, index: number, now: number, deltaTime: number)
	const config = view.Config
	const state = attribute(config, `Desk{index}`)
	const startedAt, endsAt =
		attribute(config, `Desk{index}Start`), attribute(config, `Desk{index}End`)
	const share = if endsAt > startedAt then (now - startedAt) / (endsAt - startedAt) else 1
	const isByWorker = attribute(config, `Desk{index}ByWorker`)
	const isWorking = state == "Working"
	-- A worker fetches the part first, so it isn't on the desk yet.
	const isFetching = isWorking and isByWorker and share < WALK_SHARE
	const isCarrying = isFetching and share > TO_TOOLBOX_SHARE
	showDeskText(self, view.Number, index, deskText(state, share))
	const lastState = view.DeskStates[index]
	view.DeskStates[index] = state
	-- A worker's part goes straight on to the assembly, so it skips "Done".
	if lastState == "Working" and state ~= "Working" then
		const top = floorPoint(self, view.Number, FactoryLayout.deskTop(index))
		cue("PartDone", top + Vector3.yAxis * PART_HEIGHT, self._IsOwn and not isByWorker)
	end

	const desk = floorPoint(self, view.Number, FactoryLayout.deskSpot(index))
	const name = `Worker{index}`
	local worker = view.Workers[name]
	if attribute(config, name) and not worker and FactoryCharacters.isReady() then
		worker = FactoryCharacters.create("Worker", view.Number * 10 + index, view.Folder)
		view.Workers[name] = worker
	end
	if worker then
		const toolbox = floorPoint(self, view.Number, FactoryLayout.Toolbox)
		const faceDesk = self._Pivot:VectorToWorldSpace(Vector3.zAxis)
		if isFetching and not isCarrying then
			const alpha = share / TO_TOOLBOX_SHARE
			FactoryCharacters.move(
				worker,
				desk:Lerp(toolbox, alpha),
				toolbox - desk,
				"Walk",
				deltaTime
			)
		elseif isCarrying then
			const alpha = (share - TO_TOOLBOX_SHARE) / (WALK_SHARE - TO_TOOLBOX_SHARE)
			FactoryCharacters.move(
				worker,
				toolbox:Lerp(desk, alpha),
				desk - toolbox,
				"Walk",
				deltaTime
			)
		else
			const motion: FactoryCharacters.Motion = if isWorking and isByWorker
				then "Work"
				else "Idle"
			FactoryCharacters.move(worker, desk, faceDesk, motion, deltaTime)
		end
	end

	local part = view.Parts[index]
	const hasPart = isCarrying or (state ~= "Empty" and not isFetching)
	if hasPart and not part then
		part = createPart(view, self._IsOwn)
		view.Parts[index] = part
	elseif not hasPart and part then
		part.Model:Destroy()
		view.Parts[index] = nil :: any
		return
	end
	if not part then
		return
	end
	const isCrafting = isWorking and not isFetching
	part.Dust.Enabled = isCrafting
	const glow = part.Glow
	if glow then
		-- Plain while it waits, glowing gold in pulses while crafted, gold
		-- once done.
		if isCrafting then
			const pulse = (math.sin(now * 8) + 1) / 2
			glow.FillTransparency = GLOW_FILL_DONE + (1 - GLOW_FILL_DONE) * pulse
			glow.OutlineTransparency = 0
		elseif state == "Done" then
			glow.FillTransparency = GLOW_FILL_DONE
			glow.OutlineTransparency = 0
		else
			glow.FillTransparency = 1
			glow.OutlineTransparency = GLOW_WAITING_TRANSPARENCY
		end
	end
	-- Crafting shakes it a little.
	const shake = if isCrafting then math.sin(now * 30) * 0.06 else 0
	const facing = self._Pivot.Rotation
	const lift = part.Lift + shake
	part.Root.CFrame = if isCarrying and worker
		then worker.Root.CFrame * CFrame.new(0, CARRY_HEIGHT - worker.Height + lift, 0)
		else facing
			+ floorPoint(self, view.Number, FactoryLayout.deskTop(index))
			+ Vector3.yAxis * lift
end

local function stepCarrier(self: Scene, view: FloorView, now: number, deltaTime: number)
	const config = view.Config
	if not attribute(config, "Carrier") or not FactoryCharacters.isReady() then
		return
	end
	const carrier = view.Workers.Carrier
		or FactoryCharacters.create("Carrier", view.Number * 10, view.Folder)
	view.Workers.Carrier = carrier
	const startedAt, endsAt = attribute(config, "CarryStart"), attribute(config, "CarryEnd")
	const share = if endsAt > startedAt then (now - startedAt) / (endsAt - startedAt) else 1
	const press = floorPoint(self, view.Number, FactoryLayout.Assembly)
	const belt = floorPoint(self, view.Number, FactoryLayout.BeltStart)
	if share < 0.5 then
		const place = press:Lerp(belt, share * 2)
		FactoryCharacters.move(carrier, place, belt - press, "Walk", deltaTime)
	elseif share < 1 then
		const place = belt:Lerp(press, share * 2 - 1)
		FactoryCharacters.move(carrier, place, press - belt, "Walk", deltaTime)
	else
		const facePress = self._Pivot:VectorToWorldSpace(Vector3.zAxis)
		FactoryCharacters.move(carrier, press, facePress, "Idle", deltaTime)
	end

	const key = attribute(config, "Carried")
	if key ~= view.CarriedKey then
		-- The carrier takes each brainrot the moment its parts combine.
		if key and not view.IsFresh then
			const top = FactoryLayout.AssemblyTop + FactoryLayout.floorOffset(view.Number)
			combine(key, self._Pivot * (top + Vector3.yAxis * 1.5), false, self._IsOwn)
		end
		destroyBuilt(view.Carried)
		view.CarriedKey = key
		view.Carried = if key then spawnBrainrot(key, ITEM_SIZE, view.Folder) else nil
	end
	if view.Carried then
		const root = carrier.Root.CFrame
		view.Carried.Base.CFrame = root.Rotation
			+ root.Position
			+ Vector3.yAxis * (CARRY_HEIGHT - carrier.Height)
	end
end

local function stepFinished(self: Scene, view: FloorView)
	const keys = attribute(view.Config, "Finished") or ""
	if keys ~= view.FinishedKeys then
		const lastCount = if view.FinishedKeys == ""
			then 0
			else #string.split(view.FinishedKeys, ",")
		view.FinishedKeys = keys
		for _, built in view.Finished do
			destroyBuilt(built)
		end
		view.Finished = {}
		const list: { string } = if keys == "" then {} else string.split(keys, ",")
		for index, key in list do
			const built = spawnBrainrot(key, ITEM_SIZE, view.Folder)
			if built then
				const top = FactoryLayout.AssemblyTop + Vector3.xAxis * ((index - 2) * FINISHED_GAP)
				built.Base.CFrame = self._Pivot
					* CFrame.new(top + FactoryLayout.floorOffset(view.Number))
				table.insert(view.Finished, built)
			end
		end
		if #list > lastCount and not view.IsFresh then
			const top = FactoryLayout.AssemblyTop + Vector3.xAxis * ((#list - 2) * FINISHED_GAP)
			combine(
				list[#list],
				self._Pivot * (top + FactoryLayout.floorOffset(view.Number) + Vector3.yAxis * 1.5),
				self._IsOwn,
				self._IsOwn
			)
		end
	end
	view.IsFresh = false

	const managerKey = attribute(view.Config, "Manager")
	if managerKey ~= view.ManagerKey then
		view.ManagerKey = managerKey
		destroyBuilt(view.Manager)
		const manager = if managerKey then spawnManager(managerKey, view.Folder) else nil
		view.Manager = manager
		if manager then
			manager.Base.CFrame = self._Pivot
				* CFrame.new(FactoryLayout.Manager + FactoryLayout.floorOffset(view.Number))
				* CFrame.Angles(0, math.pi, 0)
		end
	end
end

local function stepFloor(self: Scene, floor: number, now: number, deltaTime: number)
	local view = self._Floor
	const config = self._State:FindFirstChild(`Floor{floor}`)
	if view and view.Config ~= config then
		destroyFloor(view)
		view = nil
		self._Floor = nil
	end
	if not view and config then
		const folder = Instance.new("Folder")
		folder.Name = config.Name
		folder.Parent = self._Folder
		view = {
			Config = config,
			Number = floor,
			Folder = folder,
			Workers = {},
			Parts = {},
			DeskStates = {},
			Finished = {},
			FinishedKeys = "",
			IsFresh = true,
		} :: FloorView
		self._Floor = view
	end
	if view then
		for index = 1, DESK_COUNT do
			stepDesk(self, view, index, now, deltaTime)
		end
		stepCarrier(self, view, now, deltaTime)
		stepFinished(self, view)
	end
end

local function createPodiumBase(self: Scene, index: number): BasePart
	const base = Instance.new("Part")
	base.Name = `Podium{index}`
	base.Anchored = true
	base.CanQuery = false
	base.CanTouch = false
	base.Material = Enum.Material.SmoothPlastic
	base.Shape = Enum.PartType.Cylinder
	base.Size = Vector3.new(FactoryLayout.PodiumHeight, PODIUM_WIDTH, PODIUM_WIDTH)
	-- A cylinder lies along X, so it is turned to stand up.
	base.CFrame = self._Pivot
		* CFrame.new(FactoryLayout.podium(index) - Vector3.yAxis * FactoryLayout.PodiumHeight / 2)
		* CFrame.Angles(0, 0, math.pi / 2)
	base.Parent = self._Folder
	return base
end

-- Draws each podium: open ones bright, locked ones faded, with their brainrot
-- on top.
local function stepPodiums(self: Scene)
	for index = 1, FactorySharedService.MaxPodiums do
		local view = self._Podiums[index]
		if not view then
			view = { Base = createPodiumBase(self, index) }
			self._Podiums[index] = view
		end
		const isBuilt = self._State:GetAttribute("Built") == true
		const isOpen = index <= (self._State:GetAttribute("Podiums") :: number? or 0)
		if view.IsOpen ~= isOpen then
			view.IsOpen = isOpen
			view.Base.Color = if isOpen then PODIUM_COLOR else PODIUM_LOCKED_COLOR
			view.Base.Transparency = if isOpen then 0 else PODIUM_LOCKED_TRANSPARENCY
		end
		view.Base.Parent = if isBuilt then self._Folder else nil
		const key = self._State:GetAttribute(`Podium{index}`) :: string?
		if key ~= view.Key then
			view.Key = key
			if view.DestroyLabel then
				view.DestroyLabel()
				view.DestroyLabel = nil
			end
			destroyBuilt(view.Built)
			view.Built = if key then spawnBrainrot(key, ITEM_SIZE, self._Folder) else nil
			const built = view.Built
			if built and key then
				built.Base.CFrame = self._Pivot * (DISPLAY_TURN + FactoryLayout.podium(index))
				BrainrotModels.playIdle(built.Model, key)
				const entry = BrainrotCatalog.getEntry(key)
				if entry then
					FactoryEffects.attachAura(built.Base, built.Height, entry.Mutation)
				end
				view.DestroyLabel = Vide.root(function(destroy)
					const label = BrainrotLabel.build(built.Base, key, built.Height)
					if label then
						label.Parent = built.Model
					end
					return destroy
				end)
			end
		end
	end
end

--[[
	Moves everything to where it is now. floor is the floor the player is on:
	only its workers are drawn.
]]
function Scene.Step(self: Scene, floor: number, now: number, deltaTime: number)
	local customers = 0
	for _, view in self._Items do
		if stepItem(self, view, now, deltaTime, customers < MAX_CUSTOMERS) then
			customers += 1
		end
	end
	stepFloor(self, floor, now, deltaTime)
	stepPodiums(self)
end

function Scene.Destroy(self: Scene)
	for _, connection in self._Connections do
		connection:Disconnect()
	end
	for _, view in self._Items do
		view.Connection:Disconnect()
		showLabel(view, false)
	end
	for _, view in self._Podiums do
		if view.DestroyLabel then
			view.DestroyLabel()
		end
	end
	self._Folder:Destroy()
end

return Module
