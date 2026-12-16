--!strict

--[[
	Shows the inventory, in place of Roblox's own backpack, and connects it to
	the player's items.
]]

const Players = game:GetService("Players")
const StarterGui = game:GetService("StarterGui")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const DataClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataClientService"
)
const InterfaceClientService = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/SystemPackage/InterfaceClientService"
)
const LevelBar = require(
	"@game/ServerScriptService/Modules/Systems/Progression/LevelSystem/SystemPackage/LevelBar"
)
const LevelSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/LevelSystem/SystemPackage/LevelSharedService"
)
const SoundClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/SoundSystem/SystemPackage/SoundClientService"
)

const InventoryClientService = require("../SystemPackage/InventoryClientService")
const InventoryScreen = require("./InventoryScreen")

const source = Vide.source

const WINDOW_NAME = "Backpack"

local Module = {}

const isAlive = source(false)
const level = source(1)
const experience = source(0)

local function followLevelAsync()
	const data = DataClientService:WaitForDataAsync()
	local function refresh()
		level(data.Level())
		experience(data.Experience())
	end
	data.Level.Changed(refresh)
	data.Experience.Changed(refresh)
	refresh()
end

local function watchCharacter(character: Model)
	const humanoid = character:WaitForChild("Humanoid") :: Humanoid
	isAlive(humanoid.Health > 0)
	humanoid.Died:Connect(function()
		isAlive(false)
	end)
end

function Module:Init()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
end

function Module:Start()
	const player = Players.LocalPlayer
	task.spawn(followLevelAsync)
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end

	InterfaceClientService:MountScreen(function()
		return InventoryScreen.build({
			Stacks = function()
				return InventoryClientService:GetStacks()
			end,
			Hotbar = function()
				return InventoryClientService:GetHotbar()
			end,
			Favorites = function()
				return InventoryClientService:GetFavorites()
			end,
			Held = function()
				return InventoryClientService:GetHeld()
			end,
			IsOpen = InterfaceClientService:IsWindowOpen(WINDOW_NAME),
			IsHotbarHidden = function()
				return not InterfaceClientService:IsHudPartShown("Hotbar")
					or InterfaceClientService:IsHudCovered()
						and InterfaceClientService:GetOpenWindow() ~= WINDOW_NAME
			end,
			IsAlive = isAlive,
			Toggle = function()
				InterfaceClientService:ToggleWindow(WINDOW_NAME)
			end,
			Close = function()
				InterfaceClientService:CloseWindow()
			end,
			Hold = function(key)
				InventoryClientService:Hold(key)
			end,
			PutAway = function()
				InventoryClientService:PutAway()
			end,
			SetSlot = function(slot, key)
				InventoryClientService:SetSlot(slot, key)
			end,
			SwapSlots = function(first, second)
				InventoryClientService:SwapSlots(first, second)
			end,
			ClearSlot = function(slot)
				InventoryClientService:ClearSlot(slot)
			end,
			SetFavorite = function(key, isFavorite)
				InventoryClientService:SetFavorite(key, isFavorite)
			end,
			PlaySound = function(sound)
				SoundClientService:Play(sound)
			end,
			OnAdded = function(callback)
				const connection = InventoryClientService.Added:Connect(callback)
				return function()
					connection:Disconnect()
				end
			end,
			Footer = function(position, anchorPoint)
				return LevelBar.build({
					Level = level,
					Experience = experience,
					Required = function()
						return LevelSharedService.getRequired(
							level(),
							LevelSharedService:GetSettings()
						)
					end,
					Position = position,
					AnchorPoint = anchorPoint,
				})
			end,
			FooterHeight = LevelBar.Height,
		})
	end)
end

return Module
