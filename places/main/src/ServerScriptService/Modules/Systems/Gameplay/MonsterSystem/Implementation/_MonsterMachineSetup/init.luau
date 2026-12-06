--!strict

const Players = game:GetService("Players")
const TweenService = game:GetService("TweenService")

const DataServerService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataServerService"
)
const MonsterCatalog = require("./MonsterCatalog")
const MonsterRoll = require("../SystemPackage/MonsterRoll")

const PLOT_TEMPLATE = script.PlotTemplate :: Model
const PLOT_ORIGIN = CFrame.new(0, 0, 60)
const PLOT_SPACING = 60
const CONVEYOR_SECONDS = 6
const INCOME_INTERVAL = 1

type Monster = MonsterCatalog.Monster
type DataValue = DataServerService.DataValue

type Plot = {
	Model: Model,
	IsRolling: boolean,
	CageBodies: { BasePart },
}

local Module = {}

const plots: { [Player]: Plot? } = {}
const slotOwners: { [number]: Player? } = {}
const random = Random.new()

const rarityEntries: { MonsterRoll.Entry<string> } = {}
for _, rarity in MonsterCatalog.RarityOrder do
	table.insert(rarityEntries, { Key = rarity, Weight = MonsterCatalog.Rarities[rarity].Weight })
end

-- luau-lsp can't see the call signature DataServiceTyped gives array values.
local function updateCages(data: DataValue, update: ({ string }) -> { string })
	(data.Cages :: any)(update)
end

local function getSellValue(monster: Monster): number
	return monster.Income * MonsterCatalog.SELL_SECONDS
end

local function rollMonster(): Monster
	const rarity = MonsterRoll.pick(rarityEntries, random:NextNumber())
	const group = MonsterCatalog.ByRarity[rarity]
	return group[random:NextInteger(1, #group)]
end

-- Placeholder look until real models exist: a ball sized and colored by rarity.
local function buildMonsterBody(monster: Monster): BasePart
	const tier = table.find(MonsterCatalog.RarityOrder, monster.Rarity) or 1
	const color = MonsterCatalog.Rarities[monster.Rarity].Color

	const body = Instance.new("Part")
	body.Name = monster.Id
	body.Shape = Enum.PartType.Ball
	body.Size = Vector3.one * (2 + tier * 0.5)
	body.Color = color
	body.Material = if tier >= 5 then Enum.Material.Neon else Enum.Material.SmoothPlastic
	body.Anchored = true
	body.CanCollide = false

	const billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(180, 50)
	billboard.StudsOffset = Vector3.new(0, body.Size.Y / 2 + 1.5, 0)
	billboard.MaxDistance = 80

	const label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.Text = `{monster.Name}\n{monster.Rarity} | +{monster.Income}/s`
	label.Parent = billboard

	billboard.Parent = body
	return body
end

local function getCagePads(model: Model): { BasePart }
	const folder = model:FindFirstChild("Cages") :: Folder
	const pads = {}
	for index = 1, #folder:GetChildren() do
		pads[index] = folder:FindFirstChild(`Cage{index}`) :: BasePart
	end
	return pads
end

local function getPrompt(part: BasePart): ProximityPrompt
	return part:FindFirstChildOfClass("ProximityPrompt") :: ProximityPrompt
end

local function renderCages(plot: Plot, data: DataValue)
	for _, body in plot.CageBodies do
		body:Destroy()
	end
	table.clear(plot.CageBodies)

	const cages = data.Cages()
	for index, pad in getCagePads(plot.Model) do
		const prompt = getPrompt(pad)
		const monsterId = cages[index]
		const monster = if monsterId then MonsterCatalog.Monsters[monsterId] else nil
		prompt.Enabled = monster ~= nil
		if not monster then
			continue
		end

		const body = buildMonsterBody(monster)
		body.CFrame = pad.CFrame + Vector3.new(0, (pad.Size.Y + body.Size.Y) / 2, 0)
		body.Parent = plot.Model
		table.insert(plot.CageBodies, body)
		prompt.ObjectText = monster.Name
		prompt.ActionText = `Sell for {getSellValue(monster)}`
	end
end

local function sellCage(plot: Plot, data: DataValue, index: number)
	const monsterId = data.Cages()[index]
	if not monsterId then
		return
	end
	updateCages(data, function(cages)
		const remaining = table.clone(cages)
		table.remove(remaining, index)
		return remaining
	end)
	const monster = MonsterCatalog.Monsters[monsterId]
	if monster then
		data.Coins(function(coins: number)
			return coins + getSellValue(monster)
		end)
	end
	renderCages(plot, data)
end

local function pullLever(player: Player, plot: Plot, data: DataValue)
	if plot.IsRolling then
		return
	end
	plot.IsRolling = true

	const monster = rollMonster()
	data.Discovered[monster.Id](true)

	const conveyor = plot.Model:FindFirstChild("Conveyor") :: BasePart
	const body = buildMonsterBody(monster)
	const travel = (conveyor.Size.X - body.Size.X) / 2
	const lift = Vector3.new(0, (conveyor.Size.Y + body.Size.Y) / 2, 0)
	body.CFrame = conveyor.CFrame * CFrame.new(-travel, 0, 0) + lift
	body.Parent = plot.Model

	const prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Keep"
	prompt.ObjectText = monster.Name
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = 15
	prompt.Parent = body

	const tween = TweenService:Create(
		body,
		TweenInfo.new(CONVEYOR_SECONDS, Enum.EasingStyle.Linear),
		{ CFrame = conveyor.CFrame * CFrame.new(travel, 0, 0) + lift }
	)

	local isResolved = false
	local function resolve()
		isResolved = true
		plot.IsRolling = false
		body:Destroy()
	end

	prompt.Triggered:Connect(function(triggeredBy)
		if triggeredBy ~= player or isResolved then
			return
		end
		if #data.Cages() >= #getCagePads(plot.Model) then
			prompt.ActionText = "Cages full"
			return
		end
		tween:Cancel()
		resolve()
		updateCages(data, function(cages)
			const filled = table.clone(cages)
			table.insert(filled, monster.Id)
			return filled
		end)
		renderCages(plot, data)
	end)

	tween.Completed:Connect(function(state)
		-- The plot is gone once its owner leaves, so nothing is sold.
		if state ~= Enum.PlaybackState.Completed or isResolved or plots[player] ~= plot then
			return
		end
		resolve()
		data.Coins(function(coins: number)
			return coins + getSellValue(monster)
		end)
	end)

	tween:Play()
end

local function takeFreeSlot(player: Player): number
	local slot = 1
	while slotOwners[slot] do
		slot += 1
	end
	slotOwners[slot] = player
	return slot
end

local function onPlayerAdded(player: Player)
	const data = DataServerService:WaitForDataAsync(player)
	if not data or not player.Parent then
		return
	end

	const slot = takeFreeSlot(player)
	const model = PLOT_TEMPLATE:Clone()
	model.Name = `{player.Name}Plot`
	const floor = model:FindFirstChild("Floor") :: BasePart
	model.PrimaryPart = floor
	model:PivotTo(PLOT_ORIGIN * CFrame.new((slot - 1) * PLOT_SPACING, 0, 0))
	model.Parent = workspace

	const plot: Plot = {
		Model = model,
		IsRolling = false,
		CageBodies = {},
	}
	plots[player] = plot

	const lever = model:FindFirstChild("Lever") :: BasePart
	getPrompt(lever).Triggered:Connect(function(triggeredBy)
		if triggeredBy == player then
			pullLever(player, plot, data)
		end
	end)
	for index, pad in getCagePads(model) do
		getPrompt(pad).Triggered:Connect(function(triggeredBy)
			if triggeredBy == player then
				sellCage(plot, data, index)
			end
		end)
	end
	renderCages(plot, data)

	local function moveToPlot(character: Model)
		-- Deferred so the spawn location's placement doesn't override it.
		task.defer(function()
			character:PivotTo(floor.CFrame + Vector3.new(0, 5, 0))
		end)
	end
	if player.Character then
		moveToPlot(player.Character)
	end
	player.CharacterAdded:Connect(moveToPlot)
end

local function onPlayerRemoving(player: Player)
	const plot = plots[player]
	if plot then
		plot.Model:Destroy()
		plots[player] = nil
	end
	for slot, owner in slotOwners do
		if owner == player then
			slotOwners[slot] = nil
		end
	end
end

local function payIncome()
	for player in plots do
		const data = DataServerService:GetData(player)
		if not data then
			continue
		end
		local income = 0
		for _, monsterId in data.Cages() do
			const monster = MonsterCatalog.Monsters[monsterId]
			income += if monster then monster.Income else 0
		end
		if income > 0 then
			data.Coins(function(coins: number)
				return coins + income
			end)
		end
	end
end

function Module:Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	task.spawn(function()
		while true do
			task.wait(INCOME_INTERVAL)
			payIncome()
		end
	end)
end

return Module
