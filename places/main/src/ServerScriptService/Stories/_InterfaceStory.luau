--!strict

--[[
	Turns an InterfaceSystem screen into a Hoarcekat story. Hoarcekat renders
	into a Frame, where a ScreenGui draws nothing, so the screen's parts are
	moved into a Frame that fills the preview.
]]

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const InterfaceLayout = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/InterfaceLayout"
)
const InterfaceScreen = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/InterfaceScreen"
)

const create = Vide.create
const root = Vide.root

type Story = (target: Instance) -> () -> ()

local Module = {}

local function story(build: () -> Instance): Story
	return function(target: Instance)
		local container: Frame? = nil
		const destroy = root(function()
			const gui = build()
			const frame = create("Frame")({
				Name = gui.Name,
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ClipsDescendants = true,
			})
			for _, child in gui:GetChildren() do
				child.Parent = frame
			end
			container = frame
		end)
		const frame = container
		assert(frame, "The story built no screen")
		frame.Parent = target

		local function fitToPreview()
			if frame.AbsoluteSize.X > 0 and frame.AbsoluteSize.Y > 0 then
				InterfaceScreen.setViewport(frame.AbsoluteSize)
			end
		end
		const sizeConnection = frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitToPreview)
		fitToPreview()

		return function()
			sizeConnection:Disconnect()
			destroy()
			frame:Destroy()
		end
	end
end

function Module.window(layout: any): Story
	return story(function()
		return InterfaceLayout.window({
			Layout = layout,
			IsOpen = function()
				return true
			end,
			Close = function()
				print("Close pressed")
			end,
		})
	end)
end

function Module.screen(layout: any): Story
	return story(function()
		return InterfaceLayout.screen({
			Layout = layout,
		})
	end)
end

return Module
