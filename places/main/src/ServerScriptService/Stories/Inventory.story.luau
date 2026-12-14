--!nocheck

--[[
	The hotbar and the open backpack in one Hoarcekat preview, with one stack
	of every third brainrot. Holding, moving and favoriting change this
	story's own state; there is no server.
]]

const load = require("./_StoryLoader")

const Vide = load("@game/ReplicatedStorage/Packages/vide")
const BrainrotCatalog = load("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const InterfaceScreen = load(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/InterfaceScreen"
)
const InventoryScreen = load(
	"@game/ServerScriptService/Modules/Systems/Gameplay/InventorySystem/Implementation/InventoryScreen"
)
const InventorySharedService = load(
	"@game/ServerScriptService/Modules/Systems/Gameplay/InventorySystem/SystemPackage/InventorySharedService"
)

const root = Vide.root
const source = Vide.source

local function sampleStacks()
	const stacks = {}
	for index, brainrot in BrainrotCatalog.Brainrots do
		if index % 3 == 1 then
			const mutation = BrainrotCatalog.Mutations[index // 3 % #BrainrotCatalog.Mutations + 1]
			stacks[`{mutation}/{brainrot.Name}`] = { Count = index, ObtainedAt = index }
		end
	end
	return stacks
end

return function(target: Frame)
	const container = Instance.new("Frame")
	container.Name = "Inventory"
	container.BackgroundTransparency = 1
	container.Size = UDim2.fromScale(1, 1)
	container.ClipsDescendants = true
	container.Parent = target

	const destroy = root(function()
		const stacks = sampleStacks()
		const hotbar = source({ next(stacks) or "", "", "", "", "", "" })
		const favorites = source({})
		const held = source("")
		const isOpen = source(true)

		InventoryScreen.build({
			Stacks = source(stacks),
			Hotbar = hotbar,
			Favorites = favorites,
			Held = held,
			IsOpen = isOpen,
			IsHotbarHidden = source(false),
			IsAlive = source(true),
			Toggle = function()
				isOpen(not isOpen())
			end,
			Close = function()
				isOpen(false)
			end,
			Hold = held,
			PutAway = function()
				held("")
			end,
			SetSlot = function(slot, key)
				hotbar(InventorySharedService.withSlot(hotbar(), slot, key))
			end,
			SwapSlots = function(first, second)
				hotbar(InventorySharedService.withSwap(hotbar(), first, second))
			end,
			ClearSlot = function(slot)
				const changed = table.clone(hotbar())
				changed[slot] = InventorySharedService.EmptySlot
				hotbar(changed)
			end,
			SetFavorite = function(key, isFavorite)
				const changed = table.clone(favorites())
				changed[key] = isFavorite or nil
				favorites(changed)
			end,
			PlaySound = function() end,
			OnAdded = function()
				return function() end
			end,
		}).Parent =
			container
	end)

	-- The preview, not the Studio window, is the screen the UI scales to.
	local function fitToPreview()
		const size = container.AbsoluteSize
		if size.X > 0 and size.Y > 0 then
			InterfaceScreen.setViewport(size)
		end
	end
	const sizeConnection = container:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitToPreview)
	fitToPreview()

	return function()
		sizeConnection:Disconnect()
		destroy()
		container:Destroy()
	end
end
