--!nocheck

--[[
	The whole game UI in one Hoarcekat preview: the HUD with sample cash,
	every window (opened from the HUD buttons), the confirm popup and toasts.
]]

const load = require("./_StoryLoader")

const Vide = load("@game/ReplicatedStorage/Packages/vide")
const InterfaceScreen = load(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/InterfaceScreen"
)
const InterfaceScreens = load(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/Implementation/InterfaceScreens"
)

const cleanup = Vide.cleanup
const root = Vide.root
const source = Vide.source

const SAMPLE_CASH = 15240
-- Seconds left on each running boost.
const SAMPLE_BOOSTS = { Cash = 754, Luck = 4210 }

--[[
	A ScreenGui draws nothing inside Hoarcekat's preview Frame, so its parts
	move into a Frame that shows while the ScreenGui is enabled.
]]
local function asLayer(gui: ScreenGui): Frame
	const layer = Instance.new("Frame")
	layer.Name = gui.Name
	layer.BackgroundTransparency = 1
	layer.Size = UDim2.fromScale(1, 1)
	layer.ZIndex = gui.DisplayOrder + 1
	layer.Visible = gui.Enabled
	for _, child in gui:GetChildren() do
		child.Parent = layer
	end
	cleanup(gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		layer.Visible = gui.Enabled
	end))
	return layer
end

return function(target: Frame)
	const container = Instance.new("Frame")
	container.Name = "Interface"
	container.BackgroundTransparency = 1
	container.Size = UDim2.fromScale(1, 1)
	container.ClipsDescendants = true
	container.Parent = target

	const destroy = root(function()
		const screens = {
			InterfaceScreens.hud(source(SAMPLE_CASH)),
			InterfaceScreens.boosts(source(SAMPLE_BOOSTS)),
		}
		for _, name in InterfaceScreens.WindowNames do
			table.insert(screens, InterfaceScreens.window(name))
		end
		table.insert(screens, InterfaceScreens.confirm())
		table.insert(screens, InterfaceScreens.thanks())
		table.insert(screens, InterfaceScreens.notifications())

		for _, gui in screens do
			asLayer(gui).Parent = container
		end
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
