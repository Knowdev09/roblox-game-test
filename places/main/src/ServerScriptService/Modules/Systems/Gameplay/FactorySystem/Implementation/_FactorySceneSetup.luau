--!strict

--[[
	Draws the factories near the camera.
]]

const RunService = game:GetService("RunService")

const DataClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataClientService"
)
const PlotSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/PlotSystem/SystemPackage/PlotSharedService"
)

const FactoryClientService = require("../SystemPackage/FactoryClientService")
const FactoryLayout = require("../SystemPackage/FactoryLayout")
const FactoryCharacters = require("./FactoryCharacters")
const FactoryScene = require("./FactoryScene")

-- Studs from the camera to a plot's middle. A plot is 200 studs wide.
const SHOW_DISTANCE = 260
-- Further than that before it goes, so it doesn't flicker at the edge.
const HIDE_DISTANCE = 300
const CHECK_SECONDS = 0.5

local Module = {}

const scenes: { [Instance]: FactoryScene.Scene } = {}

local function checkScenes(root: Folder, parent: Instance, areOthersHidden: boolean)
	const camera = workspace.CurrentCamera
	if not camera then
		return
	end
	const plots = PlotSharedService:GetPlots()
	const ownState = FactoryClientService:GetOwnState()
	const eye = camera.CFrame.Position
	for state, scene in scenes do
		const plot = plots[tonumber(state.Name) or 0]
		if
			state.Parent ~= root
			or not plot
			or (areOthersHidden and state ~= ownState)
			or (plot:GetPivot().Position - eye).Magnitude > HIDE_DISTANCE
		then
			scene:Destroy()
			scenes[state] = nil
		end
	end
	for _, state in root:GetChildren() do
		const plot = plots[tonumber(state.Name) or 0]
		if
			plot
			and not scenes[state]
			and not (areOthersHidden and state ~= ownState)
			and (plot:GetPivot().Position - eye).Magnitude < SHOW_DISTANCE
		then
			scenes[state] = FactoryScene.new(state, plot, parent)
		end
	end
end

function Module:Start()
	task.spawn(FactoryCharacters.prepareAsync)
	task.spawn(function()
		const root = FactoryClientService:WaitForFactoriesAsync()
		const data = DataClientService:WaitForDataAsync()
		const parent = Instance.new("Folder")
		parent.Name = "FactoryScenes"
		parent.Parent = workspace

		local sinceCheck = CHECK_SECONDS
		RunService.PreRender:Connect(function(deltaTime: number)
			sinceCheck += deltaTime
			if sinceCheck >= CHECK_SECONDS then
				sinceCheck = 0
				checkScenes(root, parent, data.Settings.HideOtherPlots())
			end
			const now = workspace:GetServerTimeNow()
			-- The focus stays on the player's floor however far they zoom out.
			const height = workspace.CurrentCamera.Focus.Position.Y
			for _, scene in scenes do
				-- shortcut: every plot's ground is at the same height, so one
				-- floor number fits all; use each plot's pivot if that changes.
				scene:Step(FactoryLayout.floorAt(height), now, deltaTime)
			end
		end)
	end)
end

return Module
