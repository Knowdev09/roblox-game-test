--!strict

--[[
	Puts copies of the factory models in ReplicatedStorage.PlotModels on a
	plot and fills in their signs. The models hold no scripts: everything in
	them is run by FactoryServerService and the client setups.
]]

const ReplicatedStorage = game:GetService("ReplicatedStorage")

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")

const FactoryLayout = require("./FactoryLayout")
const FactorySharedService = require("./FactorySharedService")

-- The label above each desk. The design's own name parts of one brainrot.
const DESK_STEPS = { "MAKE LEGS", "MAKE BODY", "MAKE ARMS", "MAKE HEAD" }

local Module = {}

local function setText(root: Instance, name: string, text: string)
	const label = root:FindFirstChild(name, true)
	if label and label:IsA("TextLabel") then
		label.Text = text
	end
end

local function template(name: string): Model
	return (ReplicatedStorage:WaitForChild("PlotModels") :: any)[name]
end

--[[
	The empty model everything on a plot goes in. It never streams out for its
	owner, who can be at the far end of the street.
]]
function Module.createContainer(plot: Model, owner: Player): Model
	const container = Instance.new("Model")
	container.Name = "Factory"
	container.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
	container:AddPersistentPlayer(owner)
	container.Parent = plot
	return container
end

--[[
	Writes what a button costs on its label.
]]
function Module.setPrice(button: Instance, price: string)
	setText(button, "Price", price)
end

--[[
	The button that starts the factory, alone on the plot.
]]
function Module.placeStartButton(container: Model, pivot: CFrame)
	const source = template("PlotTemplate")
	const button = (source :: any).Buttons.StartButton:Clone() :: Model
	button:PivotTo(pivot * source:GetPivot():ToObjectSpace(button:GetPivot()))
	button.Parent = container
end

--[[
	Everything on the ground floor: the headquarters, the display room and the
	main belt.
]]
function Module.placeHeadquarters(container: Model, pivot: CFrame): Model
	const headquarters = template("PlotTemplate"):Clone()
	const parts = headquarters :: any
	parts.Buttons.StartButton:Destroy()
	-- Only the layout reads these.
	parts.CustomerPath:Destroy()
	parts.DisplayRoom.Display.Slots:Destroy()
	headquarters.Name = "Headquarters"
	headquarters:PivotTo(pivot)
	headquarters.Parent = container
	return headquarters
end

--[[
	One production floor, with a button for everyone not hired yet.
]]
function Module.placeFloor(
	container: Model,
	pivot: CFrame,
	floor: number,
	hired: { [string]: boolean },
	formatPrice: (price: number) -> string
): Model
	const model = template("FloorModule"):Clone()
	model.Name = `Floor{floor}`
	model:SetAttribute("Floor", floor)
	for _, button in (model :: any).Buttons:GetChildren() do
		const price = FactorySharedService.getStaffPrice(floor, button.Name)
		if hired[button.Name] or not price then
			button:Destroy()
		else
			Module.setPrice(button, formatPrice(price))
		end
	end
	for index, step in DESK_STEPS do
		setText((model :: any).Desks[`Desk{index}`], "Step", step)
	end
	model:PivotTo(pivot + FactoryLayout.floorOffset(floor))
	model.Parent = container
	return model
end

--[[
	The screen over the expand button: the next floor's brainrot and price, or
	that every floor is open.
]]
function Module.showNextFloor(headquarters: Model, nextFloor: number, price: string?)
	const screen = headquarters:FindFirstChild("NextFloorScreen", true) :: Instance
	const name = FactorySharedService.getBrainrot(nextFloor)
	const icon = screen:FindFirstChild("Icon", true)
	if icon and icon:IsA("ImageLabel") and name then
		icon.Image = BrainrotCatalog.picture("Normal", name)
		icon.ImageRectOffset = Vector2.zero
		icon.ImageRectSize = Vector2.zero
	end
	setText(screen, "Header", if price then `FLOOR {nextFloor}` else "ALL FLOORS OPEN")
	setText(screen, "Brainrot", if price and name then name else "")
	setText(screen, "Floor", price or "MAX")
end

export type Stats = {
	Income: string,
	Made: string,
	Floors: string,
	Best: string,
	-- Brainrots per minute, for the production hub.
	Rate: string,
}

function Module.showStats(headquarters: Model, stats: Stats)
	const body = headquarters:FindFirstChild("StatsScreen", true) :: Instance
	for _, row in { "Income", "Made", "Floors", "Best" } do
		const frame = body:FindFirstChild(row, true)
		if frame then
			setText(frame, "Value", (stats :: any)[row])
		end
	end
	-- A brainrot's name needs the room the design's "Best Brainrot" takes.
	const best = body:FindFirstChild("Best", true)
	if best then
		setText(best, "Label", "Best")
	end
	setText(headquarters, "Rate", stats.Rate)
end

return Module
