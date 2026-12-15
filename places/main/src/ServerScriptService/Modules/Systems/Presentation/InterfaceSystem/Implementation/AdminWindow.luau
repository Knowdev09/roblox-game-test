--!strict

--[[
	The admin panel: announcements, boosts for everyone, giving managers,
	changing a player's data, and bans. It only asks: the server checks who is
	asking and what for, and answers a dangerous request with a question that
	the panel's "Are you sure?" card shows.
]]

const Players = game:GetService("Players")

const Vide = require("@game/ReplicatedStorage/Packages/vide")

const AdminClientService = require(
	"@game/ServerScriptService/Modules/Systems/Tooling/AdminSystem/SystemPackage/AdminClientService"
)
const BrainrotCatalog = require("@game/ServerScriptService/Modules/DataCatalogs/BrainrotCatalog")
const ManagerSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Gameplay/ManagerSystem/SystemPackage/ManagerSharedService"
)

const InterfaceClientService = require("../SystemPackage/InterfaceClientService")
const InterfaceFormat = require("../SystemPackage/InterfaceFormat")
const InterfaceLayout = require("../SystemPackage/InterfaceLayout")
const FloorManagerWindow = require("./FloorManagerWindow")
const InterfaceParts = require("./InterfaceParts")

const AdminLayout = require("@game/ServerScriptService/Modules/InterfaceLayouts/Admin")

const changed = Vide.changed
const cleanup = Vide.cleanup
const derive = Vide.derive
const effect = Vide.effect
const source = Vide.source
const values = Vide.values

const fitText = InterfaceParts.fitText
const nodeAt = InterfaceParts.nodeAt

const WINDOW = "Admin/Window"
const TABS = { "Announce", "Boosts", "Managers", "Events", "Data", "Bans" }
const START_SECONDS = 5
const ERROR_COLOR = Color3.fromRGB(255, 95, 95)
-- The server refuses views that come faster than one per 0.25 s.
const VIEW_GAP_SECONDS = 0.4
-- How long typing must pause before a search is sent.
const SEARCH_DELAY_SECONDS = 0.4
const BOOSTS_REFRESH_SECONDS = 10
const PERMANENT = -1
const ALL = "All"
const DAY = 24 * 60 * 60
-- Boost key on the server to its tile in the design.
const BOOST_TILES: { [string]: string } = {
	Cash = "Cash",
	Luck = "Luck",
	MutationLuck = "Mutation",
}
-- Tab and boost tile icons drawn for this game, in place of borrowed atlas art.
const TAB_ART: { [string]: string } = {
	Events = InterfaceParts.Art.PartyPopper,
	Data = InterfaceParts.Art.DataFolder,
	Bans = InterfaceParts.Art.BanGavel,
}
const TILE_ART: { [string]: string } = { Mutation = InterfaceParts.Art.LuckCharm }
-- Ban length button to its days. Permanent has none.
const BAN_DAYS: { [string]: number } = { Day1 = 1, Day7 = 7, Day30 = 30 }

type Bindings = InterfaceLayout.Bindings
type Node = InterfaceLayout.Node
type Result = AdminClientService.Result
type Scope = "Server" | "Global"
-- What the server says an admin may do. Only admins get it.
export type Limits = { MaxAnnouncementLength: number, MaxAnnouncementSeconds: number }
type Target = { UserId: number, Name: string, DisplayName: string }
-- Values is nil when the player never joined the game.
type PlayerData = { Status: "Loading" | "Loaded", Values: { [string]: number }? }
type Question = { Message: string, Token: string, Phrase: string?, OnDone: () -> () }
type Boost = { Key: string, Scope: Scope, EndsAt: number }
type Ban = { UserId: number, Name: string, Reason: string, EndsAt: number }
type Field = {
	-- The field's name on the server.
	Key: string,
	Label: string,
	-- How much of the saved value one typed unit is.
	Unit: number,
	Placeholder: string,
	Show: (value: number) -> string,
	-- Boost tile whose icon it borrows.
	IconTile: string?,
}

local function formatCount(value: number): string
	return tostring(value)
end

-- Rows of the Player data page. The design has one row for both potions.
const FIELDS: { [string]: Field } = {
	Cash = {
		Key = "Cash",
		Label = "Cash",
		Unit = 1,
		Placeholder = "New",
		Show = InterfaceFormat.formatCash,
	},
	Rebirths = {
		Key = "Rebirths",
		Label = "Rebirths",
		Unit = 1,
		Placeholder = "New",
		Show = formatCount,
	},
	PlayTime = {
		Key = "PlayTime",
		Label = "Play time",
		Unit = 60 * 60,
		Placeholder = "Hours",
		Show = function(value: number): string
			return string.format("%.1f h", value / 3600)
		end,
	},
	Potions = {
		Key = "CashPotions",
		Label = "Cash potions",
		Unit = 1,
		Placeholder = "New",
		Show = formatCount,
		IconTile = "Cash",
	},
	LuckPotions = {
		Key = "LuckPotions",
		Label = "Luck potions",
		Unit = 1,
		Placeholder = "New",
		Show = formatCount,
		IconTile = "Mutation",
	},
}

local Module = {}

-- The design without its sample rows, which are built from real ones.
Module.Layout = AdminLayout :: any
for _, path in
	{ "BoostsPage/Active", "PlayerPicker/Players", "ManagersPage/Managers", "BansPage/Banned" }
do
	Module.Layout = InterfaceLayout.withoutItems(Module.Layout, `{WINDOW}/{path}`)
end
Module.Layout = InterfaceLayout.withCopies(
	Module.Layout,
	`{WINDOW}/DataPage/Fields`,
	"Potions",
	{ "LuckPotions" }
)

const isOpen = InterfaceClientService:IsWindowOpen("Admin")
const tab = source("Announce")
const question = source(nil :: Question?)
const typedPhrase = source("")
const selectedPlayer = source(nil :: Target?)

local isBusy = false
local nextViewAt = 0

local function isShown(name: string): () -> boolean
	return function()
		return isOpen() and tab() == name
	end
end

local function notify(kind: "Success" | "Error" | "Info", text: string)
	InterfaceClientService:Notify(kind, text)
end

-- Runs one request at a time, and shows what the server answered. onDone runs
-- once the action is done, which is after the question if there is one.
local function sendAsync(request: () -> Result?, onDone: () -> ())
	if isBusy then
		return
	end
	isBusy = true
	-- Errors when the server's handler does.
	const ok, result = pcall(request)
	isBusy = false
	if not ok or not result then
		question(nil)
		notify("Error", "The server did not answer")
	elseif result.Status == "Confirm" then
		typedPhrase("")
		question({
			Message = result.Message,
			Token = result.Token or "",
			Phrase = result.Phrase,
			OnDone = onDone,
		})
	elseif result.Status == "Done" then
		question(nil)
		notify("Success", result.Message)
		onDone()
	else
		question(nil)
		notify("Error", result.Message)
	end
end

local function requestAsync(name: string, payload: { [string]: any }, onDone: () -> ())
	sendAsync(function()
		return AdminClientService:RequestAsync(name, payload)
	end, onDone)
end

-- Asks for something to show. nil when the server can't answer.
local function viewAsync(name: string, payload: { [string]: any }): any
	const startsAt = math.max(os.clock(), nextViewAt)
	nextViewAt = startsAt + VIEW_GAP_SECONDS
	task.wait(startsAt - os.clock())
	-- Errors when the server's handler does.
	const ok, answer = pcall(function()
		return AdminClientService:ViewAsync(name, payload)
	end)
	return if ok then answer else nil
end

-- Runs load in a new thread, and stops it when the effect reruns or ends.
local function loadInEffect(delaySeconds: number, load: () -> ())
	cleanup(task.delay(delaySeconds, load))
end

local function textBox(text: () -> string): { [any]: any }
	return {
		Text = text,
		changed("Text", function(new: string)
			(text :: any)(new)
		end),
	}
end

-- A button that is gray and does nothing while canPress() is false.
local function button(path: string, canPress: () -> boolean, press: () -> ()): { [any]: any }
	const properties = InterfaceParts.grayWhen(
		nodeAt(Module.Layout, path).Properties,
		function(): boolean
			return not canPress()
		end
	)
	properties.Activated = function()
		if canPress() then
			press()
		end
	end
	return properties
end

-- A boost tile's icon, for the parts that repeat it.
local function tileIcon(tile: string): { [string]: any }
	const art = TILE_ART[tile]
	if art then
		return InterfaceParts.image(art)
	end
	const icon = nodeAt(Module.Layout, `{WINDOW}/BoostsPage/Types/{tile}/Button/Icon`).Properties
	return {
		Image = icon.Image,
		ImageRectOffset = icon.ImageRectOffset,
		ImageRectSize = icon.ImageRectSize,
	}
end

local function toggle(bindings: Bindings, path: string, isSelected: () -> boolean, press: () -> ())
	bindings[`{path}/Button`] = { Activated = press }
	bindings[`{path}/Button/SelectedFace`] = { Visible = isSelected }
end

local function scopeToggles(bindings: Bindings, page: string, scope: () -> Scope)
	for holder, value in { ThisServer = "Server", AllServers = "Global" } do
		toggle(bindings, `{page}/{holder}`, function()
			return scope() == value
		end, function()
			(scope :: any)(value)
		end)
	end
end

-- A line for a list with nothing in it, in the look of "No boosts are running".
local function emptyText(
	position: UDim2,
	size: UDim2,
	text: () -> string,
	isVisible: () -> boolean
): Instance
	return InterfaceLayout.render(nodeAt(Module.Layout, `{WINDOW}/BoostsPage/NoneRunning`), {
		[""] = {
			Name = "EmptyText",
			Position = position,
			Size = size,
			Text = text,
			TextWrapped = true,
			Visible = isVisible,
		},
	})
end

-- A typed number, or nil. Takes "1,000" and "$1000" too.
local function parseNumber(text: string): number?
	const cleaned = string.gsub(text, "[,$%s]", "")
	return tonumber(cleaned)
end

local function formatClock(seconds: number): string
	const whole = math.ceil(seconds)
	return string.format("%d:%02d:%02d", whole // 3600, whole % 3600 // 60, whole % 60)
end

local function formatBanLeft(endsAt: number): string
	if endsAt == PERMANENT then
		return "Forever"
	end
	const left = math.max(endsAt - os.time(), 0)
	if left < DAY then
		return `{left // 3600}h {left % 3600 // 60}m left`
	end
	return `{left // DAY}d {left % DAY // 3600}h left`
end

local function avatar(userId: number): { [string]: any }
	return {
		Image = `rbxthumb://type=AvatarHeadShot&id={userId}&w=150&h=150`,
		ImageRectOffset = Vector2.zero,
		ImageRectSize = Vector2.zero,
	}
end

local function bindAnnouncements(bindings: Bindings, limits: Limits)
	const page = `{WINDOW}/AnnouncePage`
	const scope = source("Server" :: Scope)
	const text = source("")
	const seconds = source(START_SECONDS)
	local function length(): number
		-- nil for text that is cut in the middle of a character.
		return utf8.len(text()) or math.huge
	end
	local function canSend(): boolean
		return length() <= limits.MaxAnnouncementLength and not string.match(text(), "^%s*$")
	end

	scopeToggles(bindings, page, scope)
	const box = textBox(text)
	box.TextWrapped = true
	bindings[`{page}/Message/TextBox`] = box
	const countColor = nodeAt(Module.Layout, `{page}/Message/Count`).Properties.TextColor3
	bindings[`{page}/Message/Count`] = {
		Text = function()
			return `{length()} / {limits.MaxAnnouncementLength}`
		end,
		TextColor3 = function()
			return if length() > limits.MaxAnnouncementLength then ERROR_COLOR else countColor
		end,
	}
	bindings[`{page}/Duration/Less/Button`] = button(`{page}/Duration/Less/Button`, function()
		return seconds() > 1
	end, function()
		seconds(seconds() - 1)
	end)
	bindings[`{page}/Duration/More/Button`] = button(`{page}/Duration/More/Button`, function()
		return seconds() < limits.MaxAnnouncementSeconds
	end, function()
		seconds(seconds() + 1)
	end)
	bindings[`{page}/Duration/Value/Label`] = {
		Text = function()
			return `{seconds()} sec`
		end,
	}
	bindings[`{page}/Duration/Max`] = { Text = `Max {limits.MaxAnnouncementSeconds} sec` }
	const previewNode = nodeAt(Module.Layout, `{page}/Preview/Label`)
	const preview = fitText(previewNode)
	preview.Text = function()
		return if string.match(text(), "^%s*$") then previewNode.Properties.Text else text()
	end
	bindings[`{page}/Preview/Label`] = preview
	bindings[`{page}/Send/Button`] = button(`{page}/Send/Button`, canSend, function()
		requestAsync("Announce", { Scope = scope(), Text = text(), Seconds = seconds() }, function()
			text("")
		end)
	end)
end

local function boostRow(props: {
	Boost: Boost,
	TimeLeft: () -> number,
	LayoutOrder: () -> number,
	Extend: () -> (),
	Stop: () -> (),
}): Instance
	const row = nodeAt(AdminLayout :: any, `{WINDOW}/BoostsPage/Active/Boost1`)
	const boost = props.Boost
	const tile = `{WINDOW}/BoostsPage/Types/{BOOST_TILES[boost.Key]}/Button`
	return InterfaceLayout.render(row, {
		[""] = { LayoutOrder = props.LayoutOrder },
		["Background/Icon"] = tileIcon(BOOST_TILES[boost.Key]),
		["Background/BoostName"] = { Text = nodeAt(Module.Layout, `{tile}/Label`).Properties.Text },
		["Background/Where"] = {
			Text = if boost.Scope == "Global" then "All servers" else "This server",
		},
		["Background/TimeLeft"] = {
			Text = function()
				return formatClock(props.TimeLeft())
			end,
		},
		["Background/Extend/Button"] = { Activated = props.Extend },
		["Background/Stop/Button"] = { Activated = props.Stop },
	})
end

local function bindBoosts(bindings: Bindings)
	const page = `{WINDOW}/BoostsPage`
	const scope = source("Server" :: Scope)
	const picked = source("Cash")
	const typed: { [string]: () -> string } =
		{ Hours = source(""), Minutes = source(""), Seconds = source("") }
	local function pickedSeconds(): number
		return (parseNumber(typed.Hours()) or 0) * 3600
			+ (parseNumber(typed.Minutes()) or 0) * 60
			+ (parseNumber(typed.Seconds()) or 0)
	end

	const running = source({} :: { [string]: Boost })
	const now = source(os.clock())
	const version = source(0)
	const isPageShown = derive(isShown("Boosts"))
	effect(function()
		version()
		if not isPageShown() then
			return
		end
		loadInEffect(0, function()
			while true do
				const found: { [string]: { Server: number, Global: number } }? =
					viewAsync("Boosts", {})
				if found then
					const list: { [string]: Boost } = {}
					for key, left in found do
						for _, where in { "Server", "Global" } :: { Scope } do
							const seconds = if where == "Server" then left.Server else left.Global
							if seconds > 0 and BOOST_TILES[key] then
								list[`{key} {where}`] = {
									Key = key,
									Scope = where :: Scope,
									EndsAt = os.clock() + seconds,
								}
							end
						end
					end
					now(os.clock())
					running(list)
				end
				for _ = 1, BOOSTS_REFRESH_SECONDS do
					task.wait(1)
					now(os.clock())
				end
			end
		end)
	end)
	local function refresh()
		version(version() + 1)
	end

	const runningKeys = derive(function(): { string }
		const keys = {}
		for key, boost in running() do
			if boost.EndsAt > now() then
				table.insert(keys, key)
			end
		end
		table.sort(keys)
		return keys
	end)

	local function start(boostKey: string, where: Scope)
		if pickedSeconds() <= 0 then
			notify("Info", "Type how long first")
			return
		end
		requestAsync(
			"StartBoost",
			{ Scope = where, Boost = boostKey, Seconds = pickedSeconds() },
			refresh
		)
	end

	scopeToggles(bindings, page, scope)
	for boostKey, tile in BOOST_TILES do
		toggle(bindings, `{page}/Types/{tile}`, function()
			return picked() == boostKey
		end, function()
			picked(boostKey)
		end)
	end
	for name, text in typed do
		bindings[`{page}/Time/{name}/TextBox`] = textBox(text)
	end
	bindings[`{page}/Time/Start/Button`] = button(`{page}/Time/Start/Button`, function()
		return pickedSeconds() > 0
	end, function()
		start(picked(), scope())
	end)
	bindings[`{page}/Active`] = {
		values(runningKeys, function(key: string, index: () -> number)
			const boost = running()[key]
			return boostRow({
				Boost = boost,
				TimeLeft = function()
					const current = running()[key]
					return if current then math.max(current.EndsAt - now(), 0) else 0
				end,
				LayoutOrder = index,
				Extend = function()
					start(boost.Key, boost.Scope)
				end,
				Stop = function()
					requestAsync("StopBoost", { Scope = boost.Scope, Boost = boost.Key }, refresh)
				end,
			})
		end),
	}
	bindings[`{page}/NoneRunning`] = {
		Visible = function()
			return #runningKeys() == 0
		end,
	}
end

local function bindPlayerPicker(bindings: Bindings)
	const picker = `{WINDOW}/PlayerPicker`
	const search = source("")
	const found = source({} :: { Target })
	-- Bumped when someone joins or leaves.
	const version = source(0)
	local function refresh()
		version(version() + 1)
	end
	cleanup(Players.PlayerAdded:Connect(refresh))
	cleanup(Players.PlayerRemoving:Connect(refresh))

	const isPickerShown = derive(function(): boolean
		return isOpen() and (tab() == "Managers" or tab() == "Data")
	end)
	effect(function()
		const query = search()
		version()
		if isPickerShown() then
			loadInEffect(SEARCH_DELAY_SECONDS, function()
				const list: { Target }? = viewAsync("Players", { Query = query })
				if list then
					found(list)
				end
			end)
		end
	end)

	const sample = nodeAt(AdminLayout :: any, `{picker}/Players/Player1`)
	const rows = values(found, function(target: Target, index: () -> number)
		const displayName = fitText(nodeAt(sample, "Button/DisplayName"))
		displayName.Text = target.DisplayName
		const username = fitText(nodeAt(sample, "Button/Username"))
		username.Text = `@{target.Name}`
		return InterfaceLayout.render(sample, {
			[""] = { LayoutOrder = index },
			Button = {
				Activated = function()
					selectedPlayer(target)
				end,
			},
			["Button/SelectedFace"] = {
				Visible = function()
					const selected = selectedPlayer()
					return selected ~= nil and selected.UserId == target.UserId
				end,
			},
			["Button/Avatar"] = avatar(target.UserId),
			["Button/DisplayName"] = displayName,
			["Button/Username"] = username,
		})
	end)

	bindings[`{picker}/Search/TextBox`] = textBox(search)
	bindings[picker] = {
		Visible = function()
			return tab() == "Managers" or tab() == "Data"
		end,
		emptyText(UDim2.fromOffset(0, 70), UDim2.fromOffset(196, 60), function()
			return "Nobody by that name"
		end, function()
			return #found() == 0 and search() ~= ""
		end),
	}
	bindings[`{picker}/Players`] = { rows }
end

-- The Managers page gives managers or brainrots; this switches between them.
type GiveKind = "Managers" | "Brainrots"
type Filter = { Title: string, Options: () -> { string }, Index: Vide.Source<number> }

local function bindManagers(bindings: Bindings)
	const page = `{WINDOW}/ManagersPage`
	const search = source("")
	const selected = source(nil :: string?)
	const kind = source("Managers" :: GiveKind)

	local function nameOf(key: string): string
		const manager = ManagerSharedService:GetManager(key)
		const entry = BrainrotCatalog.getEntry(key)
		return if manager
			then manager.Name
			elseif entry then `{entry.Mutation} {entry.Name}`
			else key
	end

	-- Only what some manager has, so no option finds nothing by itself.
	const managerRarities, managerTypes = { ALL }, { ALL }
	for _, manager in ManagerSharedService:GetManagers() do
		if not table.find(managerRarities, manager.Rarity) then
			table.insert(managerRarities, manager.Rarity)
		end
		const entry = BrainrotCatalog.getEntry(manager.Key)
		if entry and not table.find(managerTypes, entry.Mutation) then
			table.insert(managerTypes, entry.Mutation)
		end
	end
	const brainrotRarities, brainrotTypes = { ALL }, { ALL }
	for _, brainrot in BrainrotCatalog.Brainrots do
		if not table.find(brainrotRarities, brainrot.Rarity) then
			table.insert(brainrotRarities, brainrot.Rarity)
		end
	end
	for _, mutation in BrainrotCatalog.Mutations do
		table.insert(brainrotTypes, mutation)
	end

	local function byKind(managers: { string }, brainrots: { string }): () -> { string }
		return function()
			return if kind() == "Brainrots" then brainrots else managers
		end
	end
	const filters: { [string]: Filter } = {
		Rarity = {
			Title = "Rarity",
			Options = byKind(managerRarities, brainrotRarities),
			Index = source(1),
		},
		Mutation = {
			Title = "Type",
			Options = byKind(managerTypes, brainrotTypes),
			Index = source(1),
		},
		Boost = {
			Title = "Boost",
			Options = function()
				return { ALL, "Speed", "Luck", "Value" }
			end,
			Index = source(1),
		},
	}
	local function choice(name: string): string
		const filter = filters[name]
		return filter.Options()[filter.Index()] or ALL
	end
	for name, filter in filters do
		toggle(bindings, `{page}/Filters/{name}`, function()
			return filter.Index() > 1
		end, function()
			-- Each press goes to the next option.
			filter.Index(filter.Index() % #filter.Options() + 1)
		end)
		const label = fitText(nodeAt(Module.Layout, `{page}/Filters/{name}/Button/Label`))
		label.Text = function()
			return `{filter.Title}: {choice(name)}`
		end
		bindings[`{page}/Filters/{name}/Button/Label`] = label
	end
	-- Brainrots have no boosts.
	bindings[`{page}/Filters/Boost`] = {
		Visible = function()
			return kind() == "Managers"
		end,
	}

	const keys = derive(function(): { string }
		const query = string.lower(search())
		const rarity, mutation, boost = choice("Rarity"), choice("Mutation"), choice("Boost")
		const list = {}
		local function matches(key: string, keyRarity: string): boolean
			const entry = BrainrotCatalog.getEntry(key)
			return string.find(string.lower(nameOf(key)), query, 1, true) ~= nil
				and (rarity == ALL or keyRarity == rarity)
				and (mutation == ALL or (entry ~= nil and entry.Mutation == mutation))
		end
		if kind() == "Brainrots" then
			for _, each in BrainrotCatalog.Mutations do
				for _, brainrot in BrainrotCatalog.Brainrots do
					const key =
						BrainrotCatalog.entryKey(each :: BrainrotCatalog.Mutation, brainrot.Name)
					if matches(key, brainrot.Rarity) then
						table.insert(list, key)
					end
				end
			end
			return list
		end
		for _, manager in ManagerSharedService:GetManagers() do
			const boosts: { [string]: number? } = manager.Boosts :: any
			if
				matches(manager.Key, manager.Rarity)
				and (boost == ALL or (boosts[boost] or 0) > 0)
			then
				table.insert(list, manager.Key)
			end
		end
		return list
	end)

	const tileNode = nodeAt(AdminLayout :: any, `{page}/Managers/Manager1`)
	const tiles = values(keys, function(key: string, index: () -> number)
		const manager = ManagerSharedService:GetManager(key)
		const entry = BrainrotCatalog.getEntry(key)
		local function rarity(): string?
			return if manager then manager.Rarity elseif entry then entry.Rarity else nil
		end
		const name = fitText(nodeAt(tileNode, "Button/ManagerName"))
		name.Text = if manager
			then manager.Name
			elseif entry and entry.Mutation ~= "Normal" then `{entry.Mutation} {entry.Name}`
			elseif entry then entry.Name
			else key
		const line = InterfaceParts.fitName(nodeAt(tileNode, "Button/Line"), rarity)
		line.Text = rarity() or ""
		return InterfaceLayout.render(tileNode, {
			[""] = { Name = key, LayoutOrder = index },
			Button = {
				Activated = function()
					selected(if selected() == key then nil else key)
				end,
			},
			["Button/Picture"] = FloorManagerWindow.picture(function()
				return key
			end),
			["Button/ManagerName"] = name,
			["Button/Line"] = line,
			["Button/Ring"] = {
				Visible = function()
					return selected() == key
				end,
			},
		})
	end)

	-- The switch takes the end of the search row, in the filters' art.
	const searchNode = nodeAt(Module.Layout, `{page}/Search`)
	const searchSize = searchNode.Properties.Size :: UDim2
	const filterNode = nodeAt(Module.Layout, `{page}/Filters/Rarity`)
	const switchWidth = (filterNode.Properties.Size :: UDim2).X.Offset
	const gap = (nodeAt(Module.Layout, `{page}/Filters/Mutation`).Properties.Position :: UDim2).X.Offset
		- switchWidth
	const searchWidth = searchSize.X.Offset - switchWidth - gap
	const switchLabel = fitText(nodeAt(filterNode, "Button/Label"))
	switchLabel.Text = function()
		return `Give: {kind()}`
	end
	const switch = InterfaceLayout.render(filterNode, {
		[""] = {
			Name = "Kind",
			Position = (searchNode.Properties.Position :: UDim2)
				+ UDim2.fromOffset(searchWidth + gap, (searchSize.Y.Offset - 42) / 2),
		},
		Button = {
			Activated = function()
				kind(if kind() == "Managers" then "Brainrots" else "Managers")
				selected(nil)
				for _, filter in filters do
					filter.Index(1)
				end
			end,
		},
		["Button/SelectedFace"] = {
			Visible = function()
				return kind() == "Brainrots"
			end,
		},
		["Button/Label"] = switchLabel,
	})

	bindings[`{page}/Search`] = { Size = UDim2.fromOffset(searchWidth, searchSize.Y.Offset) }
	bindings[`{page}/Search/TextBox`] = textBox(search)
	bindings[`{page}/Managers`] = { tiles }
	bindings[page] = {
		switch,
		emptyText(UDim2.fromOffset(206, 220), UDim2.fromOffset(382, 30), function()
			return if kind() == "Brainrots" then "No brainrots match" else "No managers match"
		end, function()
			return #keys() == 0
		end),
	}
	const summaryNode = nodeAt(Module.Layout, `{page}/Summary`)
	const summary = fitText(summaryNode)
	summary.Text = function()
		const key, target = selected(), selectedPlayer()
		if key and target then
			return `{nameOf(key)} for {target.DisplayName}`
		elseif key then
			return "Pick a player"
		elseif target then
			return if kind() == "Brainrots" then "Pick a brainrot" else "Pick a manager"
		end
		return if kind() == "Brainrots"
			then "Pick a player and a brainrot"
			else summaryNode.Properties.Text
	end
	bindings[`{page}/Summary`] = summary
	bindings[`{page}/Grant/Button`] = button(`{page}/Grant/Button`, function()
		return selected() ~= nil and selectedPlayer() ~= nil
	end, function()
		const target = selectedPlayer() :: Target
		if kind() == "Brainrots" then
			requestAsync(
				"GiveBrainrot",
				{ UserId = target.UserId, Brainrot = selected() },
				function() end
			)
		else
			requestAsync(
				"GiveManager",
				{ UserId = target.UserId, Manager = selected() },
				function() end
			)
		end
	end)
end

local function bindData(bindings: Bindings)
	const page = `{WINDOW}/DataPage`
	const data = source({ Status = "Loading" } :: PlayerData)
	const version = source(0)
	const isPageShown = derive(isShown("Data"))
	effect(function()
		version()
		const target = selectedPlayer()
		if target and isPageShown() then
			loadInEffect(0, function()
				data({ Status = "Loading" })
				const view = viewAsync("PlayerData", { UserId = target.UserId })
				data({ Status = "Loaded", Values = if view then view.Values else nil })
			end)
		end
	end)
	local function refresh()
		version(version() + 1)
	end

	const card = `{page}/Selected`
	const cardAvatar = nodeAt(Module.Layout, `{card}/Avatar`).Properties
	bindings[`{card}/Avatar`] = {
		Image = function()
			const target = selectedPlayer()
			return if target then avatar(target.UserId).Image else cardAvatar.Image or ""
		end,
		ImageRectOffset = function()
			return if selectedPlayer()
				then Vector2.zero
				else cardAvatar.ImageRectOffset or Vector2.zero
		end,
		ImageRectSize = function()
			return if selectedPlayer()
				then Vector2.zero
				else cardAvatar.ImageRectSize or Vector2.zero
		end,
	}
	const displayName = fitText(nodeAt(Module.Layout, `{card}/DisplayName`))
	displayName.Text = function()
		const target = selectedPlayer()
		return if target then target.DisplayName else "Pick a player"
	end
	bindings[`{card}/DisplayName`] = displayName
	const username = fitText(nodeAt(Module.Layout, `{card}/Username`))
	username.Text = function()
		const target = selectedPlayer()
		if not target then
			return "Then change their data below"
		elseif data().Status == "Loading" then
			return "Loading..."
		end
		return if data().Values then `@{target.Name}` else "Never played this game"
	end
	bindings[`{card}/Username`] = username

	for rowName, field in FIELDS do
		const row = `{page}/Fields/{rowName}/Background`
		const typed = source("")
		local function newValue(): number?
			const number = parseNumber(typed())
			return if number then math.round(number * field.Unit) else nil
		end
		const label = fitText(nodeAt(Module.Layout, `{row}/FieldName`))
		label.Text = field.Label
		bindings[`{row}/FieldName`] = label
		if field.IconTile then
			bindings[`{row}/Icon`] = tileIcon(field.IconTile)
		end
		bindings[`{row}/Current`] = {
			Text = function()
				const current = data().Values
				return if current and selectedPlayer()
					then field.Show(current[field.Key] or 0)
					else "--"
			end,
		}
		const box = textBox(typed)
		box.PlaceholderText = field.Placeholder
		bindings[`{row}/NewValue/TextBox`] = box
		bindings[`{row}/Save/Button`] = button(`{row}/Save/Button`, function()
			return selectedPlayer() ~= nil and data().Values ~= nil and newValue() ~= nil
		end, function()
			const target = selectedPlayer() :: Target
			requestAsync(
				"SetData",
				{ UserId = target.UserId, Field = field.Key, Value = newValue() },
				function()
					typed("")
					refresh()
				end
			)
		end)
	end

	bindings[`{page}/Danger/Reset/Button`] = button(`{page}/Danger/Reset/Button`, function()
		return selectedPlayer() ~= nil and data().Values ~= nil
	end, function()
		const target = selectedPlayer() :: Target
		requestAsync("ResetData", { UserId = target.UserId }, refresh)
	end)
end

local function banRow(ban: Ban, index: () -> number, unban: () -> ()): Instance
	const kind = if ban.EndsAt == PERMANENT then "Permanent" else "Temporary"
	const row = nodeAt(AdminLayout :: any, `{WINDOW}/BansPage/Banned/{kind}`)
	const username = fitText(nodeAt(row, "Background/Username"))
	username.Text = `@{ban.Name}`
	const reason = fitText(nodeAt(row, "Background/Reason"))
	reason.Text = ban.Reason
	const state = fitText(nodeAt(row, "Background/State"))
	state.Text = formatBanLeft(ban.EndsAt)
	return InterfaceLayout.render(row, {
		[""] = { LayoutOrder = index },
		["Background/Avatar"] = avatar(ban.UserId),
		["Background/Username"] = username,
		["Background/Reason"] = reason,
		["Background/State"] = state,
		["Background/Unban/Button"] = { Activated = unban },
	})
end

local function bindBans(bindings: Bindings)
	const page = `{WINDOW}/BansPage`
	const username = source("")
	const reason = source("")
	const length = source("Day1")
	const search = source("")
	const show = source(ALL)
	const bans = source({} :: { Ban })
	const status = source("Loading" :: "Loading" | "Loaded" | "Failed")
	const version = source(0)

	const isPageShown = derive(isShown("Bans"))
	effect(function()
		const query = search()
		version()
		if isPageShown() then
			loadInEffect(SEARCH_DELAY_SECONDS, function()
				const list: { Ban }? = viewAsync("Bans", { Query = query })
				if list then
					bans(list)
				end
				status(if list then "Loaded" else "Failed")
			end)
		end
	end)
	local function refresh()
		version(version() + 1)
	end

	const shown = derive(function(): { Ban }
		const list = {}
		for _, ban in bans() do
			const kind = if ban.EndsAt == PERMANENT then "Permanent" else "Temporary"
			if show() == ALL or show() == kind then
				table.insert(list, ban)
			end
		end
		return list
	end)

	const ban = `{page}/NewBan`
	bindings[`{ban}/Username/TextBox`] = textBox(username)
	bindings[`{ban}/Reason/TextBox`] = textBox(reason)
	for _, name in { "Day1", "Day7", "Day30", "Permanent" } do
		toggle(bindings, `{ban}/Length/{name}`, function()
			return length() == name
		end, function()
			length(name)
		end)
	end
	local function isFilled(text: string): boolean
		return string.match(text, "%S") ~= nil
	end
	bindings[`{ban}/Ban/Button`] = button(`{ban}/Ban/Button`, function()
		return isFilled(username()) and isFilled(reason())
	end, function()
		requestAsync(
			"Ban",
			{ Username = username(), Reason = reason(), Days = BAN_DAYS[length()] },
			function()
				username("")
				reason("")
				refresh()
			end
		)
	end)

	bindings[`{page}/Search/TextBox`] = textBox(search)
	for _, name in { ALL, "Temporary", "Permanent" } do
		toggle(bindings, `{page}/Show/{name}`, function()
			return show() == name
		end, function()
			show(name)
		end)
	end
	bindings[`{page}/Banned`] = {
		values(shown, function(entry: Ban, index: () -> number)
			return banRow(entry, index, function()
				requestAsync("Unban", { UserId = entry.UserId }, refresh)
			end)
		end),
	}
	bindings[page] = {
		emptyText(UDim2.fromOffset(0, 370), UDim2.fromOffset(588, 30), function()
			if status() == "Loading" then
				return "Loading..."
			elseif status() == "Failed" then
				return "The ban list can't be loaded right now"
			end
			return if #bans() == 0 and search() == "" then "Nobody is banned" else "No bans match"
		end, function()
			return #shown() == 0
		end),
	}
end

local function bindQuestion(bindings: Bindings)
	const overlay = `{WINDOW}/Confirm`
	effect(function()
		if not isOpen() then
			question(nil)
		end
	end)
	local function phrase(): string?
		const current = question()
		return if current then current.Phrase else nil
	end

	bindings[overlay] = {
		Visible = function()
			return question() ~= nil
		end,
		-- Above the pages, whose buttons it must cover.
		ZIndex = 10,
	}
	bindings[`{overlay}/Dim`] = { Active = true }
	const message = fitText(nodeAt(Module.Layout, `{overlay}/Card/Message`))
	message.Text = function()
		const current = question()
		return if current then current.Message else ""
	end
	bindings[`{overlay}/Card/Message`] = message
	bindings[`{overlay}/Card/Strong`] = {
		Visible = function()
			return phrase() ~= nil
		end,
	}
	bindings[`{overlay}/Card/Strong/Label`] = {
		Text = function()
			return `Type {phrase() or ""} to go on`
		end,
	}
	bindings[`{overlay}/Card/Strong/Input/TextBox`] = textBox(typedPhrase)
	bindings[`{overlay}/Card/Cancel/Button`] = {
		Activated = function()
			question(nil)
		end,
	}
	bindings[`{overlay}/Card/Yes/Button`] = button(`{overlay}/Card/Yes/Button`, function()
		return phrase() == nil or phrase() == typedPhrase()
	end, function()
		const current = question()
		if current then
			sendAsync(function()
				return AdminClientService:ConfirmAsync(current.Token, typedPhrase())
			end, current.OnDone)
		end
	end)
end

--[[
	What the panel's parts show and do. Call it inside a vide scope, and only
	for an admin: anyone else's requests get no answer.
]]
function Module.bindings(limits: Limits): Bindings
	const bindings: Bindings = {}
	bindAnnouncements(bindings, limits)
	bindBoosts(bindings)
	bindPlayerPicker(bindings)
	bindManagers(bindings)
	bindData(bindings)
	bindBans(bindings)
	bindQuestion(bindings)
	for name, image in TAB_ART do
		bindings[`{WINDOW}/Tabs/{name}/Button/Icon`] = InterfaceParts.image(image)
	end
	for tile, image in TILE_ART do
		bindings[`{WINDOW}/BoostsPage/Types/{tile}/Button/Icon`] = InterfaceParts.image(image)
	end
	for _, name in TABS do
		local function isSelected(): boolean
			return tab() == name
		end
		toggle(bindings, `{WINDOW}/Tabs/{name}`, isSelected, function()
			tab(name)
		end)
		const page = `{WINDOW}/{name}Page`
		bindings[page] = bindings[page] or {}
		bindings[page].Visible = isSelected
	end
	return bindings
end

return Module
