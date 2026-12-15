--!strict

--[[
	The Floor Manager window: who works on the floor being looked at, what
	that changes, and the player's managers to pick from. Picking one shows
	what it would change; Assign or Replace puts it to work.
]]

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const ManagerClientService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ManagerSystem/SystemPackage/ManagerClientService"
)
const ManagerSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ManagerSystem/SystemPackage/ManagerSharedService"
)

const InterfaceClientService = require("../SystemPackage/InterfaceClientService")
const InterfaceLayout = require("../SystemPackage/InterfaceLayout")
const InterfaceParts = require("./InterfaceParts")

const FloorManagerLayout =
	require("@game/ServerScriptService/Modules/InterfaceLayouts/FloorManager")

const derive = Vide.derive
const effect = Vide.effect
const source = Vide.source
const values = Vide.values

const WINDOW = "FloorManager/Window"
const KINDS = { "Speed", "Luck", "Value" }
-- The floor arrows and their "1/3", in the header left of the X. The design
-- has no part for them.
const ARROW_SIZE = UDim2.fromOffset(44, 46)
const ARROW_SLICE_INSET = 16
const PREVIOUS_POSITION = UDim2.fromOffset(418, 11)
const COUNT_POSITION = UDim2.fromOffset(464, 11)
const COUNT_SIZE = UDim2.fromOffset(60, 46)
const NEXT_POSITION = UDim2.fromOffset(526, 11)

type Bindings = InterfaceLayout.Bindings
type BoostKind = ManagerSharedService.BoostKind
type Node = InterfaceLayout.Node
type Saved = ManagerSharedService.Saved

local Module = {}

const FIRST_FLOOR = ManagerSharedService.FirstFloor

const floor = source(FIRST_FLOOR)
-- The highest floor open.
const openFloors = source(0)
const selected = source(nil :: string?)

--[[
	Opens the window with a manager picked, on the first floor without one.
]]
function Module.openFor(key: string)
	selected(key)
	InterfaceClientService:OpenWindow("FloorManager")
end

--[[
	Opens the window on one floor.
]]
function Module.openOn(number: number)
	selected(nil)
	floor(number)
	InterfaceClientService:OpenWindow("FloorManager")
end

local function nameOf(key: string): string
	const manager = ManagerSharedService:GetManager(key)
	return if manager then manager.Name else key
end

local function boostOf(key: string?, kind: BoostKind): number
	const manager = if key then ManagerSharedService:GetManager(key) else nil
	return if manager then manager.Boosts[kind] or 0 else 0
end

--[[
	A boost as players read it: 0.25 is "+25%".
]]
function Module.boostText(key: string?, kind: BoostKind): string
	return string.format("+%g%%", math.round(boostOf(key, kind) * 100))
end

--[[
	Image properties that show the manager key() names.
]]
function Module.picture(key: () -> string?): { [any]: any }
	const look = derive(function(): { Image: string, Offset: Vector2, Size: Vector2 }
		const current = key()
		const manager = if current then ManagerSharedService:GetManager(current) else nil
		if manager then
			return {
				Image = ManagerSharedService.picture(manager),
				Offset = Vector2.zero,
				Size = Vector2.zero,
			}
		end
		const entry = if current then BrainrotCatalog.getEntry(current) else nil
		if not entry then
			return { Image = "", Offset = Vector2.zero, Size = Vector2.zero }
		end
		const image, offset, size = BrainrotCatalog.smallPicture(entry.Mutation, entry.Name)
		return { Image = image, Offset = offset, Size = size }
	end)
	return {
		Image = function()
			return look().Image
		end,
		ImageRectOffset = function()
			return look().Offset
		end,
		ImageRectSize = function()
			return look().Size
		end,
	}
end

-- An arrow button in the art of the Replace button.
local function arrow(
	name: string,
	text: string,
	position: UDim2,
	canPress: () -> boolean,
	press: () -> ()
): Instance
	const replace =
		InterfaceParts.nodeAt(FloorManagerLayout :: any, `{WINDOW}/Current/Assigned/Replace/Button`)
	const art = table.clone(replace.Properties)
	const artSize = art.ImageRectSize :: Vector2
	art.ScaleType = Enum.ScaleType.Slice
	art.SliceCenter = Rect.new(
		ARROW_SLICE_INSET,
		ARROW_SLICE_INSET,
		artSize.X - ARROW_SLICE_INSET,
		artSize.Y - ARROW_SLICE_INSET
	)
	const button = InterfaceParts.grayWhen(art, function()
		return not canPress()
	end)
	button.Activated = function()
		if canPress() then
			press()
		end
	end
	const node: Node = {
		ClassName = "Frame",
		Name = name,
		Properties = { BackgroundTransparency = 1, Position = position, Size = ARROW_SIZE },
		Children = { replace },
	}
	return InterfaceLayout.render(node, {
		Button = button,
		["Button/Label"] = {
			Position = UDim2.new(),
			Size = UDim2.new(1, 0, 1, -8),
			Text = text,
		},
	})
end

--[[
	What the window's parts show and do. managers() is the player's saved
	managers, nil until loaded.
]]
function Module.bindings(layout: Node, managers: () -> Saved?): Bindings
	local function saved(): Saved
		return managers() or { Owned = {}, Assigned = {} }
	end
	local function here(): string?
		return saved().Assigned[tostring(floor())]
	end
	local function canAssign(): boolean
		const key = selected()
		return key ~= nil and key ~= here() and openFloors() >= FIRST_FLOOR
	end

	const isOpen = InterfaceClientService:IsWindowOpen("FloorManager")
	effect(function()
		if not isOpen() then
			return
		end
		task.spawn(function()
			const count = ManagerClientService:GetOpenFloorsAsync()
			openFloors(count)
			local shown = math.clamp(floor(), FIRST_FLOOR, math.max(count, FIRST_FLOOR))
			if selected() and saved().Assigned[tostring(shown)] then
				for free = FIRST_FLOOR, count do
					if not saved().Assigned[tostring(free)] then
						shown = free
						break
					end
				end
			end
			floor(shown)
		end)
	end)

	local function assign()
		const key = selected()
		const target = floor()
		if openFloors() < FIRST_FLOOR then
			InterfaceClientService:Notify("Info", "Open a floor first")
		elseif not key then
			InterfaceClientService:Notify("Info", "Pick a manager below first")
		elseif key == here() then
			InterfaceClientService:Notify("Info", `{nameOf(key)} already works here`)
		elseif ManagerClientService:AssignAsync(target, key) then
			InterfaceClientService:Notify("Success", `{nameOf(key)} works on Floor {target}!`)
			selected(nil)
		else
			InterfaceClientService:Notify("Error", "Couldn't assign, try again")
		end
	end

	-- Rarest first; the config lists them the other way around.
	const ownedKeys = derive(function(): { string }
		const keys = {}
		const all = ManagerSharedService:GetManagers()
		for index = #all, 1, -1 do
			if (saved().Owned[all[index].Key] or 0) > 0 then
				table.insert(keys, all[index].Key)
			end
		end
		return keys
	end)
	local function hasManagers(): boolean
		return #ownedKeys() > 0
	end

	-- The design draws its first tile on this floor, the second free and the
	-- third on another floor.
	local function lineColor(tile: number): Color3
		return InterfaceParts.nodeAt(
			FloorManagerLayout :: any,
			`{WINDOW}/Managers/Manager{tile}/Button/Line`
		).Properties.TextColor3
	end
	const tileNode = InterfaceParts.nodeAt(FloorManagerLayout :: any, `{WINDOW}/Managers/Manager1`)
	const tiles = values(ownedKeys, function(key: string, index: () -> number)
		const manager = ManagerSharedService:GetManager(key)
		const nameNode = InterfaceParts.nodeAt(tileNode, "Button/ManagerName")
		const name = InterfaceParts.fitName(nameNode, function()
			return if manager then manager.Rarity else nil
		end)
		name.Text = nameOf(key)
		local function free(): number
			return ManagerSharedService.countFree(saved(), key)
		end
		local function otherFloor(): string
			local lowest = math.huge
			for number, assigned in saved().Assigned do
				if assigned == key then
					lowest = math.min(lowest, tonumber(number) or math.huge)
				end
			end
			return `Floor {lowest}`
		end
		return InterfaceLayout.render(tileNode, {
			[""] = { Name = key, LayoutOrder = index },
			Button = {
				Activated = function()
					selected(if selected() == key then nil else key)
				end,
			},
			["Button/Picture"] = Module.picture(function()
				return key
			end),
			["Button/ManagerName"] = name,
			["Button/Line"] = {
				Text = function()
					if here() == key then
						return "This floor"
					end
					const count = free()
					if count > 1 then
						return `{count} free`
					end
					return if count == 1 then "Free" else otherFloor()
				end,
				TextColor3 = function()
					return lineColor(if here() == key then 1 elseif free() > 0 then 2 else 3)
				end,
			},
			["Button/Ring"] = {
				Visible = function()
					return selected() == key
				end,
			},
		})
	end)

	const current = `{WINDOW}/Current`
	const assignedName = InterfaceParts.nodeAt(layout, `{current}/Assigned/ManagerName`)
	const managerName = InterfaceParts.fitName(assignedName, function()
		const key = here()
		const manager = if key then ManagerSharedService:GetManager(key) else nil
		return if manager then manager.Rarity else nil
	end)
	managerName.Text = function()
		const key = here()
		return if key then nameOf(key) else ""
	end
	local function assignButton(path: string): { [any]: any }
		const design = InterfaceParts.nodeAt(layout, path).Properties
		const button = InterfaceParts.grayWhen(design, function()
			return not canAssign()
		end)
		button.Activated = assign
		return button
	end

	const bindings: Bindings = {
		[WINDOW] = {
			arrow("Previous", "<", PREVIOUS_POSITION, function()
				return floor() > FIRST_FLOOR
			end, function()
				floor(floor() - 1)
			end),
			arrow("Next", ">", NEXT_POSITION, function()
				return floor() < openFloors()
			end, function()
				floor(floor() + 1)
			end),
			InterfaceLayout.render(InterfaceParts.nodeAt(layout, `{WINDOW}/Title`), {
				[""] = {
					Name = "FloorCount",
					Position = COUNT_POSITION,
					Size = COUNT_SIZE,
					Text = function()
						const first = FIRST_FLOOR - 1
						return `{floor() - first}/{math.max(openFloors() - first, 1)}`
					end,
					TextSize = 24,
					TextXAlignment = Enum.TextXAlignment.Center,
				},
			}),
		},
		[`{WINDOW}/Subtitle`] = {
			Text = function()
				return `Floor {floor()}`
			end,
		},
		[`{current}/Assigned`] = {
			Visible = function()
				return here() ~= nil
			end,
		},
		[`{current}/Empty`] = {
			Visible = function()
				return here() == nil
			end,
		},
		[`{current}/Assigned/Picture`] = Module.picture(here),
		[`{current}/Assigned/ManagerName`] = managerName,
		[`{current}/Assigned/Mutation`] = {
			Text = function()
				return if here() then "Manager" else ""
			end,
		},
		[`{current}/Assigned/Replace/Button`] = assignButton(`{current}/Assigned/Replace/Button`),
		[`{current}/Empty/Assign/Button`] = assignButton(`{current}/Empty/Assign/Button`),
		[`{current}/Assigned/Remove/Button`] = {
			Activated = function()
				const key = here()
				if key and ManagerClientService:ReleaseAsync(floor()) then
					InterfaceClientService:Notify("Info", `{nameOf(key)} is free again`)
				end
			end,
		},
		[`{WINDOW}/Managers`] = { Visible = hasManagers, tiles },
		[`{WINDOW}/NoManagers`] = {
			Visible = function()
				return not hasManagers()
			end,
		},
		[`{WINDOW}/NoManagers/OpenShop/Button`] = {
			Activated = function()
				InterfaceClientService:OpenWindow("Shop", "PackRow")
			end,
		},
	}
	for _, name in KINDS do
		const kind: BoostKind = name :: BoostKind
		bindings[`{current}/Assigned/Boosts/{kind}/Amount`] = {
			Text = function()
				return Module.boostText(here(), kind)
			end,
		}
		const row = `{WINDOW}/Effect/Rows/{kind}/Background`
		bindings[`{row}/Before`] = { Text = "x1" }
		bindings[`{row}/After`] = {
			Text = function()
				return string.format("x%g", 1 + boostOf(selected() or here(), kind))
			end,
		}
	end
	return bindings
end

return Module
