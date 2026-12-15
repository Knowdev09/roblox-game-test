--!strict

--[[
	The label above every held brainrot (see BrainrotLabel).
]]

const CollectionService = game:GetService("CollectionService")
const Players = game:GetService("Players")
const TweenService = game:GetService("TweenService")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const BrainrotLabel = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/BrainrotLabel"
)

const InventorySharedService = require("../SystemPackage/InventorySharedService")
const HeldBrainrot = require("@game/ServerScriptService/Modules/Utilities/HeldBrainrot")

const create = Vide.create
const source = Vide.source

-- The camera looks this much higher, in studs, while the player holds
-- something. Without it their own label is behind the cash plate.
const CAMERA_LIFT = 1.75
const CAMERA_TWEEN = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local Module = {}

local function label(base: BasePart): Instance?
	const key = base:GetAttribute(HeldBrainrot.KeyAttribute) :: string?
	const height = (base:GetAttribute(HeldBrainrot.HeightAttribute) or 0) :: number
	return if key then BrainrotLabel.build(base, key, height) else nil
end

local function liftCamera()
	const player = Players.LocalPlayer
	const character = player.Character
	const humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		const isHolding = player:GetAttribute(InventorySharedService.HeldAttribute) ~= nil
		TweenService:Create(humanoid, CAMERA_TWEEN, {
			CameraOffset = Vector3.new(0, if isHolding then CAMERA_LIFT else 0, 0),
		}):Play()
	end
end

function Module:Start()
	Players.LocalPlayer
		:GetAttributeChangedSignal(InventorySharedService.HeldAttribute)
		:Connect(liftCamera)

	const held = source({} :: { BasePart })
	CollectionService:GetInstanceAddedSignal(HeldBrainrot.Tag):Connect(function(base: Instance)
		const bases = table.clone(held())
		table.insert(bases, base :: BasePart)
		held(bases)
	end)
	CollectionService:GetInstanceRemovedSignal(HeldBrainrot.Tag):Connect(function(base: Instance)
		const bases = table.clone(held())
		const index = table.find(bases, base :: BasePart)
		if index then
			table.remove(bases, index)
			held(bases)
		end
	end)
	held(CollectionService:GetTagged(HeldBrainrot.Tag) :: any)

	task.spawn(function()
		const playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
		Vide.mount(function()
			return create("Folder")({
				Name = "HeldLabels",

				Vide.values(held, function(base: BasePart)
					return label(base) or create("Folder")({})
				end),
			})
		end, playerGui)
	end)
end

return Module
