--!strict

--[[
	Shows managers the player just got, one at a time. Keep goes to the next
	one; Assign also opens the Floor Manager with it picked at the end.
]]

const RunService = game:GetService("RunService")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const ManagerSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ManagerSystem/SystemPackage/ManagerSharedService"
)

const InterfaceLayout = require("../SystemPackage/InterfaceLayout")
const FloorManagerWindow = require("./FloorManagerWindow")
const InterfaceParts = require("./InterfaceParts")

const ManagerRevealLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/ManagerReveal")

const cleanup = Vide.cleanup
const create = Vide.create
const source = Vide.source
const spring = Vide.spring

const MAIN = "ManagerReveal"
const KINDS = { "Speed", "Luck", "Value" }
-- Degrees a second the rays turn.
const RAYS_SPEED = 30
-- Each new picture starts this small and springs to its size.
const POP_SCALE = 0.4
const POP_PERIOD = 0.35
const POP_DAMPING = 0.55
const POP_DELAY = 0.1

local Module = {}

-- Keys to show, the place of the one on show, and whether the screen is up.
-- What it shows stays while it closes.
const keys = source({} :: { string })
const index = source(1)
const isShown = source(false)
const hasLanded = source(false)
local keyToAssign: string? = nil

local function pop()
	hasLanded(false)
	task.delay(POP_DELAY, function()
		hasLanded(true)
	end)
end

--[[
	Shows these managers, after any still waiting to be shown.
]]
function Module.show(newKeys: { string })
	if isShown() then
		const all = table.clone(keys())
		table.move(newKeys, 1, #newKeys, #all + 1, all)
		keys(all)
		return
	end
	keyToAssign = nil
	keys(newKeys)
	index(1)
	isShown(true)
	pop()
end

function Module.isShown(): boolean
	return isShown()
end

local function goOn()
	if not isShown() then
		return
	end
	if index() < #keys() then
		index(index() + 1)
		pop()
		return
	end
	isShown(false)
	if keyToAssign then
		FloorManagerWindow.openFor(keyToAssign)
	end
end

--[[
	The screen, hidden until show().
]]
function Module.screen(displayOrder: number): Instance
	const layout = ManagerRevealLayout :: any
	local function key(): string?
		return keys()[index()]
	end
	local function entry(): BrainrotCatalog.Entry?
		const current = key()
		return if current then BrainrotCatalog.getEntry(current) else nil
	end
	local function rarity(): string
		const current = key()
		const manager = if current then ManagerSharedService:GetManager(current) else nil
		return if manager then manager.Rarity else "Common"
	end

	const rayAngle = source(0)
	cleanup(RunService.Heartbeat:Connect(function(deltaTime: number)
		if isShown() then
			rayAngle((rayAngle() + RAYS_SPEED * deltaTime) % 360)
		end
	end))

	const picture = FloorManagerWindow.picture(key)
	-- Grows around its middle.
	const design = InterfaceParts.nodeAt(layout, `{MAIN}/Picture`).Properties
	const size = design.Size :: UDim2
	picture.AnchorPoint = Vector2.new(0.5, 0.5)
	picture.Position = (design.Position :: UDim2)
		+ UDim2.fromOffset(size.X.Offset / 2, size.Y.Offset / 2)
	const popped = spring(function()
		return if hasLanded() then 1 else POP_SCALE
	end, POP_PERIOD, POP_DAMPING)
	table.insert(picture, create("UIScale")({ Scale = popped }))

	const name = InterfaceParts.fitText(InterfaceParts.nodeAt(layout, `{MAIN}/ManagerName`))
	name.Text = function()
		const current = entry()
		return if current then current.Name else ""
	end

	const bindings: InterfaceLayout.Bindings = {
		[`{MAIN}/Rays`] = { Rotation = rayAngle },
		[`{MAIN}/Count/Label`] = {
			Text = function()
				return `{index()} / {#keys()}`
			end,
		},
		[`{MAIN}/Picture`] = picture,
		[`{MAIN}/Rarity`] = {
			Text = function()
				return `{string.upper(rarity())}!`
			end,
		},
		[`{MAIN}/Rarity/UIGradient`] = {
			Color = function()
				const current = rarity()
				return if current == "Mythic"
					then InterfaceParts.MythicGradient
					else ColorSequence.new(
						Color3.new(1, 1, 1),
						InterfaceParts.RarityColors[current]
					)
			end,
		},
		[`{MAIN}/ManagerName`] = name,
		[`{MAIN}/Mutation`] = {
			Text = function()
				const current = entry()
				return if current then current.Mutation else ""
			end,
		},
		[`{MAIN}/Assign/Button`] = {
			Activated = function()
				keyToAssign = key()
				goOn()
			end,
		},
		[`{MAIN}/Keep/Button`] = { Activated = goOn },
	}
	for _, kind in KINDS do
		bindings[`{MAIN}/Boosts/{kind}/Amount`] = {
			Text = function()
				return FloorManagerWindow.boostText(key(), kind :: ManagerSharedService.BoostKind)
			end,
		}
	end
	return InterfaceLayout.window({
		Layout = layout,
		IsOpen = isShown,
		Close = goOn,
		DisplayOrder = displayOrder,
		Bindings = bindings,
	})
end

return Module
