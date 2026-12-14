--!strict

--[[
	Draws every proximity prompt whose Style is Custom with the game's own
	Prompt design. It can be tapped or clicked, for players without a keyboard.
]]

const Players = game:GetService("Players")
const ProximityPromptService = game:GetService("ProximityPromptService")
const UserInputService = game:GetService("UserInputService")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const PromptLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/World/Prompt")

const InterfaceLayout = require("../SystemPackage/InterfaceLayout")
const InterfaceScreen = require("../SystemPackage/InterfaceScreen")
const InterfaceParts = require("./InterfaceParts")

const cleanup = Vide.cleanup
const create = Vide.create
const mount = Vide.mount
const source = Vide.source

const GAMEPAD_KEY = "X"
const TOUCH_KEY = "TAP"

local Module = {}

-- A source that follows one property of an instance.
local function follow(instance: Instance, property: string): () -> any
	const value = source((instance :: any)[property])
	cleanup(instance:GetPropertyChangedSignal(property):Connect(function()
		value((instance :: any)[property])
	end))
	return value
end

local function keyText(prompt: ProximityPrompt, input: Enum.ProximityPromptInputType): string
	if input == Enum.ProximityPromptInputType.Touch then
		return TOUCH_KEY
	elseif input == Enum.ProximityPromptInputType.Gamepad then
		return GAMEPAD_KEY
	end
	return UserInputService:GetStringForKeyCode(prompt.KeyboardKeyCode)
end

local function promptGui(prompt: ProximityPrompt, input: Enum.ProximityPromptInputType): Instance
	const layout = PromptLayout :: any
	const size = layout.Properties.Size :: UDim2
	const action = InterfaceParts.fitText(InterfaceParts.nodeAt(layout, "Background/Action"))
	const object = InterfaceParts.fitText(InterfaceParts.nodeAt(layout, "Background/Object"))
	const key = InterfaceParts.fitText(InterfaceParts.nodeAt(layout, "Key/KeyLabel"))
	action.Text = follow(prompt, "ActionText")
	object.Text = follow(prompt, "ObjectText")
	key.Text = keyText(prompt, input)
	const bindings: { [string]: InterfaceLayout.Bindings } = {
		["Key"] = { KeyLabel = key },
		["Background"] = { Action = action, Object = object },
	}

	const parts = {}
	for _, node in layout.Children do
		-- No prompt is held, so the hold bar stays away.
		if node.Name ~= "Hold" then
			table.insert(parts, InterfaceLayout.render(node, bindings[node.Name]))
		end
	end
	return create("BillboardGui")({
		Name = "Prompt",
		Active = true,
		Adornee = prompt.Parent :: any,
		AlwaysOnTop = true,
		Size = function()
			const scale = InterfaceScreen.partScale()
			return UDim2.fromOffset(size.X.Offset * scale, size.Y.Offset * scale)
		end,

		create("TextButton")({
			Name = "Press",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Position = UDim2.fromScale(0.5, 0.5),
			Size = size,
			Text = "",
			MouseButton1Down = function()
				prompt:InputHoldBegin()
			end,
			MouseButton1Up = function()
				prompt:InputHoldEnd()
			end,

			create("UIScale")({ Scale = InterfaceScreen.partScale }),
			parts,
		}),
	})
end

function Module:Start()
	ProximityPromptService.PromptShown:Connect(
		function(prompt: ProximityPrompt, input: Enum.ProximityPromptInputType)
			if prompt.Style ~= Enum.ProximityPromptStyle.Custom then
				return
			end
			local gui: Instance
			const destroy = mount(function()
				gui = promptGui(prompt, input)
				return gui
			end, Players.LocalPlayer:WaitForChild("PlayerGui"))
			prompt.PromptHidden:Once(function()
				destroy()
				gui:Destroy()
			end)
		end
	)
end

return Module
