--!strict

--[[
	The parts of the player's own factory that depend on them: buttons are gray
	while they cost too much, the upgrade board shows and sells the next
	levels, and the elevator opens the Floors window.
]]

const Players = game:GetService("Players")
const RunService = game:GetService("RunService")

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const DataClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataClientService"
)
const InterfaceClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/InterfaceClientService"
)
const InterfaceFormat = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/InterfaceFormat"
)
const PlotSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/PlotSystem/SystemPackage/PlotSharedService"
)

const FactoryClientService = require("../SystemPackage/FactoryClientService")

const FLOORS_WINDOW = "Floors"
const CHECK_SECONDS = 0.2
const GRAY = Color3.fromRGB(130, 134, 142)
const GRAY_IMAGE = Color3.fromRGB(150, 150, 150)
const KINDS = { "WorkerSpeed", "WalkSpeed", "Price", "ConveyorSpeed" }

type Data = any

local Module = {}

-- The design's own color of each pad.
const padColors: { [BasePart]: Color3 } = {}
local board: SurfaceGui? = nil
local wasInElevator = false

local function formatMultiplier(multiplier: number): string
	return string.format("%gx", math.round(multiplier * 100) / 100)
end

-- What the board says a level does: "1.1x > 1.2x", or the price itself.
local function levelText(kind: any, level: number, floors: number): string
	const upgrade = FactoryClientService.Upgrades[kind]
	const name = FactoryClientService.getBrainrot(floors) or ""
	const worth = BrainrotCatalog.worth(BrainrotCatalog.entryKey("Normal", name)) or 0
	local function at(shownLevel: number): string
		const multiplier = FactoryClientService.getUpgradeMultiplier(kind, shownLevel)
		return if kind == "Price"
			then InterfaceFormat.formatCash(worth * multiplier)
			else formatMultiplier(multiplier)
	end
	return if level >= upgrade.MaxLevel then at(level) else `{at(level)} > {at(level + 1)}`
end

local function refreshBoard(data: Data)
	if not board then
		return
	end
	const levels = data.Factory.Upgrades()
	for _, kind in KINDS do
		const row = board:FindFirstChild(kind, true) :: any
		const price = FactoryClientService.getUpgradePrice(kind :: any, levels[kind])
		const canBuy = price ~= nil and data.Coins() >= price
		row.Value.Text = levelText(kind, levels[kind], data.Factory.Floors())
		row.Buy.Button.Label.Text = if price then InterfaceFormat.formatCash(price) else "MAX"
		row.Buy.Button.ImageColor3 = if canBuy then Color3.new(1, 1, 1) else GRAY_IMAGE
	end
end

-- Buttons on a board in the world only take clicks from a gui in PlayerGui.
local function takeBoard(headquarters: Instance, data: Data)
	const gui = headquarters:FindFirstChild("FloorUpgradeBoard", true)
	if not gui or not gui:IsA("SurfaceGui") then
		return
	end
	if board then
		board:Destroy()
	end
	const copy = gui:Clone()
	copy.Adornee = gui.Parent :: BasePart
	copy.ResetOnSpawn = false
	gui.Enabled = false
	for _, kind in KINDS do
		const row = copy:FindFirstChild(kind, true) :: any
		-- No product sells upgrades yet, so the cash button takes the whole row.
		row.BuyRobux.Visible = false
		row.Buy.Size = UDim2.new(1, -2 * row.Buy.Position.X.Offset, 0, row.Buy.Size.Y.Offset)
		row.Buy.Button.Label.AutomaticSize = Enum.AutomaticSize.X
		row.Buy.Button.Label.Size = UDim2.fromOffset(0, row.Buy.Button.Label.Size.Y.Offset)
		row.Buy.Button.Icon.LayoutOrder = -1
		const line = Instance.new("UIListLayout")
		line.FillDirection = Enum.FillDirection.Horizontal
		line.HorizontalAlignment = Enum.HorizontalAlignment.Center
		line.Padding = UDim.new(0, 8)
		line.SortOrder = Enum.SortOrder.LayoutOrder
		line.Parent = row.Buy.Button
		row.Buy.Button.Activated:Connect(function()
			FactoryClientService:ActAsync("Upgrade", kind)
		end)
	end
	copy.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	board = copy
	refreshBoard(data)
end

local function priceOf(button: Instance, floor: number, slotLevel: number): number?
	if button.Name == "DisplaySlots" then
		return FactoryClientService.getSlotPrice(slotLevel)
	elseif button.Name == "StartButton" then
		return 0
	end
	return FactoryClientService.getStaffPrice(floor, button.Name)
end

local function refreshPads(factory: Instance, data: Data)
	for _, model in factory:GetChildren() do
		const buttons = model:FindFirstChild("Buttons")
		for _, button in (if buttons then buttons:GetChildren() else {}) :: { Instance } do
			const pad = button:FindFirstChild("Pad")
			if not pad or not pad:IsA("BasePart") then
				continue
			end
			const color = padColors[pad] or pad.Color
			padColors[pad] = color
			const price = priceOf(
				button,
				(model:GetAttribute("Floor") or 1) :: number,
				data.Factory.SlotLevel()
			)
			const canBuy = price ~= nil and data.Coins() >= price
			pad.Color = if canBuy then color else GRAY
		end
	end
end

local function isInside(position: Vector3, part: BasePart): boolean
	const offset = part.CFrame:PointToObjectSpace(position):Abs()
	const half = part.Size / 2
	return offset.X <= half.X and offset.Y <= half.Y and offset.Z <= half.Z
end

-- Standing in an elevator opens the Floors window, and leaving it closes it.
local function checkElevator(factory: Instance)
	const character = Players.LocalPlayer.Character
	const root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local isInElevator = false
	if root and root:IsA("BasePart") then
		for _, model in factory:GetChildren() do
			const elevator = model:FindFirstChild("Elevator", true)
			const trigger = if elevator then elevator:FindFirstChild("Trigger") else nil
			if trigger and trigger:IsA("BasePart") and isInside(root.Position, trigger) then
				isInElevator = true
				break
			end
		end
	end
	if isInElevator ~= wasInElevator then
		wasInElevator = isInElevator
		if isInElevator then
			InterfaceClientService:OpenWindow(FLOORS_WINDOW)
		elseif InterfaceClientService:GetOpenWindow() == FLOORS_WINDOW then
			InterfaceClientService:CloseWindow()
		end
	end
end

function Module:Start()
	FactoryClientService.Noticed:Connect(function(kind: any, text: string)
		InterfaceClientService:Notify(kind, text)
	end)
	task.spawn(function()
		const data = DataClientService:WaitForDataAsync() :: Data
		local boardSource: Instance? = nil
		local sinceCheck = 0
		RunService.Heartbeat:Connect(function(deltaTime: number)
			sinceCheck += deltaTime
			if sinceCheck < CHECK_SECONDS then
				return
			end
			sinceCheck = 0
			const plot = PlotSharedService:GetPlot(Players.LocalPlayer)
			const factory = if plot then plot:FindFirstChild("Factory") else nil
			if not factory then
				return
			end
			refreshPads(factory, data)
			checkElevator(factory)
			const headquarters = factory:FindFirstChild("Headquarters")
			if headquarters ~= boardSource then
				boardSource = headquarters
				table.clear(padColors)
				if headquarters then
					takeBoard(headquarters, data)
				elseif board then
					board:Destroy()
					board = nil
				end
			end
			refreshBoard(data)
		end)
	end)
end

return Module
