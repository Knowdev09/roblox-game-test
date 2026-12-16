--!strict

--[[
	Edits the local player's profile: the three brainrots shown first on it,
	the title, the bio and the banner color.
]]

const Players = game:GetService("Players")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const DataClientService = require(
	"@game/ServerScriptService/Modules/Systems/Core/DataSystem/SystemPackage/DataClientService"
)
const ProfileClientService = require(
	"@game/ServerScriptService/Modules/Systems/Social/ProfileSystem/SystemPackage/ProfileClientService"
)
const ProfileSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Social/ProfileSystem/SystemPackage/ProfileSharedService"
)
const TitleSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Social/TitleSystem/SystemPackage/TitleSharedService"
)

const InterfaceClientService = require("../SystemPackage/InterfaceClientService")
const InterfaceLayout = require("../SystemPackage/InterfaceLayout")
const InterfaceParts = require("./InterfaceParts")
const Motion = require("../SystemPackage/Motion")
const ProfileWindow = require("./ProfileWindow")

type Bindings = InterfaceLayout.Bindings
type Node = InterfaceLayout.Node
type Status = "Idle" | "Saving" | "Saved" | "Failed"

const changed = Vide.changed
const cleanup = Vide.cleanup
const create = Vide.create
const source = Vide.source

const WINDOW_NAME = "EditProfile"
const WINDOW = "EditProfile/Window"
-- The design's motion: the color ring pulses at 0.6 s, then every 1.4 s;
-- Save pulses at 1 s, then every 2 s.
const RING_PULSE_SIZE = 1.12
const RING_PULSE_START = 0.6
const RING_PULSE_EVERY = 1.4
const SAVE_PULSE_SIZE = 1.06
const SAVE_PULSE_START = 1
const SAVE_PULSE_EVERY = 2
const STATUS_TEXT: { [Status]: string } = {
	Idle = "Save",
	Saving = "Saving...",
	Saved = "Saved!",
	Failed = "Try again",
}

const bio = source("")
const banner = source(1)
const showcase = source({ "", "", "" } :: { string })
const owned = source({} :: { string })
const status = source("Idle" :: Status)

local Module = {}

-- Cuts text to the bio length, counting characters rather than bytes.
local function trimBio(text: string): string
	const length = utf8.len(text)
	if not length or length <= ProfileSharedService.BIO_LENGTH then
		return if length then text else ""
	end
	return string.sub(text, 1, (utf8.offset(text, ProfileSharedService.BIO_LENGTH + 1) or 1) - 1)
end

--[[
	Opens the editor on what the player saved, with their brainrots to pick
	from, most valuable first.
]]
function Module.open()
	task.spawn(function()
		const data = DataClientService:WaitForDataAsync()
		const saved = data.Profile()
		bio(saved.Bio)
		banner(saved.BannerColor)
		showcase(table.clone(saved.Showcase))
		const keys = {}
		for key in data.Inventory().Stacks do
			if BrainrotCatalog.getEntry(key) then
				table.insert(keys, key)
			end
		end
		table.sort(keys, function(a: string, b: string)
			return (BrainrotCatalog.worth(a) or 0) > (BrainrotCatalog.worth(b) or 0)
		end)
		owned(keys)
		status("Idle")
		InterfaceClientService:OpenWindow(WINDOW_NAME)
	end)
end

-- shortcut: with no picker design yet, tapping a slot steps it to the next
-- most valuable brainrot not in another slot, then back to empty. Replace
-- with the picker once its design exists.
local function stepSlot(index: number)
	const slots = table.clone(showcase())
	const list = owned()
	local start = (table.find(list, slots[index]) or 0) + 1
	slots[index] = ""
	for position = start, #list do
		if not table.find(slots, list[position]) then
			slots[index] = list[position]
			break
		end
	end
	showcase(slots)
	status("Idle")
end

local function saveAsync()
	if status() == "Saving" then
		return
	end
	status("Saving")
	const ok = ProfileClientService:SaveAsync(bio(), banner(), showcase())
	status(if ok then "Saved" else "Failed")
	if ok then
		ProfileWindow.open(Players.LocalPlayer)
	end
end

--[[
	What the window's parts show and do.
]]
function Module.bindings(layout: Node): Bindings
	const isOpen = InterfaceClientService:IsWindowOpen(WINDOW_NAME)
	local function readTitle(): string
		const value = Players.LocalPlayer:GetAttribute(TitleSharedService.EQUIPPED_ATTRIBUTE)
		return if typeof(value) == "string" then value else ""
	end
	const title = source(readTitle())
	cleanup(
		Players.LocalPlayer
			:GetAttributeChangedSignal(TitleSharedService.EQUIPPED_ATTRIBUTE)
			:Connect(function()
				title(readTitle())
			end)
	)

	const bindings: Bindings = {
		[`{WINDOW}/TitlePicker/Button`] = {
			Activated = function()
				InterfaceClientService:OpenWindow("Titles")
			end,
		},
		[`{WINDOW}/TitlePicker/Button/Label`] = {
			Text = function()
				return `{if title() ~= "" then title() else "No title"}  \u{25BC}`
			end,
		},
		[`{WINDOW}/Bio/TextBox`] = {
			Text = bio,
			changed("Text", function(value: string)
				const trimmed = trimBio(value)
				if trimmed ~= bio() then
					bio(trimmed)
					status("Idle")
				end
			end),
		},
		[`{WINDOW}/BioCount`] = {
			Text = function()
				return `{utf8.len(bio()) or 0} / {ProfileSharedService.BIO_LENGTH}`
			end,
		},
		[`{WINDOW}/Save/Button`] = {
			Activated = function()
				task.spawn(saveAsync)
			end,
		},
		[`{WINDOW}/Save/Button/Label`] = {
			Text = function()
				return STATUS_TEXT[status()]
			end,
		},
	}

	for index = 1, ProfileSharedService.SHOWCASE_SLOTS do
		const path = `{WINDOW}/Slot{index}/Button`
		local function key(): string
			return showcase()[index] or ""
		end
		local function art(): (string, Vector2, Vector2)
			const entry = BrainrotCatalog.getEntry(key())
			if not entry then
				return "", Vector2.zero, Vector2.zero
			end
			return BrainrotCatalog.smallPicture(entry.Mutation, entry.Name)
		end
		bindings[path] = {
			Activated = function()
				stepSlot(index)
			end,
			-- The picked brainrot, where the design draws its plus.
			create("ImageLabel")({
				Name = "Picture",
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Image = function()
					return (art())
				end,
				ImageRectOffset = function()
					return (select(2, art()))
				end,
				ImageRectSize = function()
					return (select(3, art()))
				end,
				Position = UDim2.fromScale(0.5, 0.5),
				ScaleType = Enum.ScaleType.Fit,
				Size = UDim2.fromScale(0.8, 0.8),
			}),
		}
		bindings[`{path}/Plus`] = {
			Visible = function()
				return key() == ""
			end,
		}
		bindings[`{path}/Label`] = {
			Visible = function()
				return key() == ""
			end,
		}
	end

	const selectedNode = InterfaceParts.nodeAt(layout, `{WINDOW}/Selected`)
	const firstColor = InterfaceParts.nodeAt(layout, `{WINDOW}/Color1`)
	const ringOffset = (selectedNode.Properties.Position :: UDim2)
		- firstColor.Properties.Position :: UDim2
	for index = 1, #ProfileSharedService.BannerColors do
		bindings[`{WINDOW}/Color{index}/Button`] = {
			Activated = function()
				banner(index)
				status("Idle")
			end,
		}
	end
	-- Centered, so the design's pulses grow the ring and Save in place.
	const ringCenter = Motion.centeredPosition(selectedNode)
		- selectedNode.Properties.Position :: UDim2
	bindings[`{WINDOW}/Selected`] = {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			const color = InterfaceParts.nodeAt(layout, `{WINDOW}/Color{banner()}`)
			return (color.Properties.Position :: UDim2) + ringOffset + ringCenter
		end,
		create("UIScale")({
			Scale = Motion.pulse(isOpen, RING_PULSE_SIZE, RING_PULSE_START, RING_PULSE_EVERY),
		}),
	}
	Motion.scaleAt(
		bindings,
		layout,
		`{WINDOW}/Save`,
		Motion.pulse(isOpen, SAVE_PULSE_SIZE, SAVE_PULSE_START, SAVE_PULSE_EVERY)
	)
	return bindings
end

return Module
