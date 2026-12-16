--!strict

const Players = game:GetService("Players")
const RunService = game:GetService("RunService")

const Signal = require("@game/ReplicatedStorage/Packages/Signal")
const Vide = require("@game/ReplicatedStorage/Packages/vide")

const InterfaceScreen = require("./InterfaceScreen")

const mount = Vide.mount
const source = Vide.source

-- Long enough to read a short message, short enough not to pile up.
const NOTIFICATION_SECONDS = 3
const MAX_NOTIFICATIONS = 4
const GAME_UI_NAME = "GameUI"
-- How long a toast plays its exit animation before it goes.
const NOTIFICATION_EXIT_SECONDS = 0.25

export type NotificationKind = "Success" | "Error" | "Mutation" | "Info" | "Announcement"

-- Who wrote an announcement.
export type Sender = { Name: string, UserId: number }

export type Notification = {
	Id: number,
	Kind: NotificationKind,
	Text: string,
	Sender: Sender?,
}

export type Thanks = {
	ItemName: string,
	-- What the purchase gave, in a few words.
	Gave: string,
	-- An image id, or nil to keep the design's icon.
	Icon: string?,
	-- Who gave it, when it is a gift from another player.
	From: string?,
}

export type ConfirmRequest = {
	Message: string,
	OnConfirm: () -> (),
}

Vide.strict = RunService:IsStudio()

local Module = {}

-- Fires with the window that opened, or nil when the last one closed.
Module.WindowChanged = Signal.new()
-- Fires with the window's name and a section to scroll to.
Module.SectionRequested = Signal.new()
-- Fires with the kind of each toast as it shows.
Module.Notified = Signal.new()
-- Fires when the "Are you sure?" popup shows.
Module.ConfirmShown = Signal.new()
-- Fires once, when the loading screen starts to go away.
Module.LoadingFinished = Signal.new()

const openWindow = source(nil :: string?)
const notifications = source({} :: { Notification })
const leavingNotifications = source({} :: { [number]: true })
-- How many times each showing toast was sent, by id. Missing means once.
const notificationCounts = source({} :: { [number]: number })
-- When (os.clock) each showing toast starts to leave, by id.
const notificationExpiries: { [number]: number } = {}
const confirmRequest = source(nil :: ConfirmRequest?)
const thanks = source(nil :: Thanks?)
const covers = source({} :: { () -> boolean })
-- What the hover card shows, while the mouse is over something with one.
export type HoverInfo = {
	Name: string,
	Chance: string,
	Rarity: string,
	Footer: string,
}
const hover = source(nil :: HoverInfo?)
-- The HUD parts allowed on screen, or nil for every part.
const hudFocus = source(nil :: { string }?)
-- The window the thank-you popup closed, opened again when it goes.
local windowBeforeThanks: string? = nil
const pendingScreens: { () -> Instance } = {}
local playerGui: Instance? = nil
-- The game's one ScreenGui. Every screen is a layer in it.
local gameUi: ScreenGui? = nil
local nextNotificationId = 0
local areNotificationsEnabled = true
-- Shown even with notifications turned off in Settings.
const ALWAYS_SHOWN: { [NotificationKind]: true } = { Error = true, Announcement = true }

local function setOpenWindow(name: string?)
	if openWindow() ~= name then
		-- The leave event doesn't come when the hovered window goes away.
		hover(nil)
		openWindow(name)
		Module.WindowChanged:Fire(name)
	end
end

local function mountScreen(build: () -> Instance)
	-- Each screen lasts the whole session, so its destroy function is not kept.
	mount(function()
		const screen = build()
		-- Studio test tools bring their own ScreenGui and stay out of GameUI.
		screen.Parent = if screen:IsA("ScreenGui") then playerGui else gameUi
		return nil
	end)
end

local function createGameUi(): ScreenGui
	const gui = Instance.new("ScreenGui")
	gui.Name = GAME_UI_NAME
	gui.ResetOnSpawn = false
	-- The designs' own inset setting.
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	-- Lets full-screen covers (loading, rebirth) reach behind a phone's notch.
	gui.ClipToDeviceSafeArea = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	return gui
end

function Module:Init()
	task.spawn(function()
		const gui = createGameUi()
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		gameUi = gui
		playerGui = gui.Parent
		for _, build in pendingScreens do
			mountScreen(build)
		end
		table.clear(pendingScreens)
	end)
end

--[[
	Builds a screen with vide and adds it to the GameUI ScreenGui, once that
	exists. The builder runs inside a vide scope and returns the screen's layer
	(see InterfaceLayout).
]]
function Module:MountScreen(build: () -> Instance)
	if playerGui then
		mountScreen(build)
	else
		table.insert(pendingScreens, build)
	end
end

--[[
	Opens a window by name, closing whichever window was open: only one
	shows at a time. A section scrolls the window's list to that header.
]]
function Module:OpenWindow(name: string, section: string?)
	setOpenWindow(name)
	if section then
		Module.SectionRequested:Fire(name, section)
	end
end

function Module:CloseWindow()
	setOpenWindow(nil)
end

function Module:ToggleWindow(name: string)
	setOpenWindow(if openWindow() == name then nil else name)
end

--[[
	The open window's name, or nil. Read inside a binding to follow it.
]]
function Module:GetOpenWindow(): string?
	return openWindow()
end

--[[
	A binding that is true while the named window is open.
]]
function Module:IsWindowOpen(name: string): () -> boolean
	return function()
		return openWindow() == name
	end
end

-- Plays the toast's exit, then removes it. A repeat of the same text moves
-- its expiry later while this waits.
local function leaveWhenExpired(notification: Notification)
	task.delay(notificationExpiries[notification.Id] - os.clock(), function()
		if os.clock() < notificationExpiries[notification.Id] then
			leaveWhenExpired(notification)
			return
		end
		const leaving = table.clone(leavingNotifications())
		leaving[notification.Id] = true
		leavingNotifications(leaving)
		task.wait(NOTIFICATION_EXIT_SECONDS)

		const remaining = table.clone(notifications())
		const index = table.find(remaining, notification)
		if index then
			table.remove(remaining, index)
			notifications(remaining)
		end
		const stillLeaving = table.clone(leavingNotifications())
		stillLeaving[notification.Id] = nil
		leavingNotifications(stillLeaving)
		const counts = table.clone(notificationCounts())
		counts[notification.Id] = nil
		notificationCounts(counts)
		notificationExpiries[notification.Id] = nil
	end)
end

--[[
	Shows a toast for a few seconds, or for the seconds given. The oldest goes
	when too many show. The same kind, text and sender while it still shows
	counts up on that toast instead, and keeps it longer.
]]
function Module:Notify(kind: NotificationKind, text: string, seconds: number?, sender: Sender?)
	if not areNotificationsEnabled and not ALWAYS_SHOWN[kind] then
		return
	end
	const expiry = os.clock() + (seconds or NOTIFICATION_SECONDS)
	for _, shown in notifications() do
		const isSameSender = (shown.Sender and shown.Sender.UserId) == (sender and sender.UserId)
		if
			shown.Kind == kind
			and shown.Text == text
			and isSameSender
			and not leavingNotifications()[shown.Id]
		then
			const counts = table.clone(notificationCounts())
			counts[shown.Id] = (counts[shown.Id] or 1) + 1
			notificationCounts(counts)
			notificationExpiries[shown.Id] = math.max(notificationExpiries[shown.Id], expiry)
			Module.Notified:Fire(kind)
			return
		end
	end

	nextNotificationId += 1
	const notification: Notification = table.freeze({
		Id = nextNotificationId,
		Kind = kind,
		Text = text,
		Sender = sender,
	})

	const shown = table.clone(notifications())
	table.insert(shown, notification)
	if #shown > MAX_NOTIFICATIONS then
		table.remove(shown, 1)
	end
	notifications(shown)
	notificationExpiries[notification.Id] = expiry
	Module.Notified:Fire(kind)
	leaveWhenExpired(notification)
end

--[[
	Turns off every toast but errors and announcements, for the Settings
	toggle.
]]
function Module:SetNotificationsEnabled(isEnabled: boolean)
	areNotificationsEnabled = isEnabled
end

--[[
	How many times the toast's text was sent while it showed. Read inside a
	binding to follow it.
]]
function Module:GetNotificationCount(id: number): number
	return notificationCounts()[id] or 1
end

--[[
	Whether the toast is playing its exit animation. Read inside a binding to
	follow it.
]]
function Module:IsNotificationLeaving(id: number): boolean
	return leavingNotifications()[id] == true
end

--[[
	The toasts showing now, oldest first. Read inside a binding to follow it.
]]
function Module:GetNotifications(): { Notification }
	return notifications()
end

--[[
	Asks "Are you sure?" with the message, over any open window. Calls
	onConfirm only if the player presses Yes.
]]
function Module:Confirm(message: string, onConfirm: () -> ())
	confirmRequest(table.freeze({
		Message = message,
		OnConfirm = onConfirm,
	}))
	Module.ConfirmShown:Fire()
end

--[[
	The question waiting for an answer, or nil. Read inside a binding to
	follow it.
]]
function Module:GetConfirmRequest(): ConfirmRequest?
	return confirmRequest()
end

function Module:CloseConfirm()
	confirmRequest(nil)
end

--[[
	Shows the thank-you popup after a purchase, with a line about what the
	player got. The open window closes until the popup does.
]]
function Module:ShowThanks(purchase: Thanks)
	if not thanks() then
		windowBeforeThanks = openWindow()
	end
	setOpenWindow(nil)
	thanks(table.freeze(table.clone(purchase)))
end

--[[
	What the thank-you popup shows, or nil while it is closed. Read inside a
	binding to follow it.
]]
function Module:GetThanks(): Thanks?
	return thanks()
end

local isLoadingDone = false

--[[
	Marks the loading screen as gone. Called once by the screen setup.
]]
function Module:FinishLoading()
	if not isLoadingDone then
		isLoadingDone = true
		Module.LoadingFinished:Fire()
	end
end

--[[
	Waits until the loading screen goes away. Yields.
]]
function Module:WaitForLoadingAsync()
	if not isLoadingDone then
		Module.LoadingFinished:Wait()
	end
end

--[[
	Adds a screen the HUD makes room for on every device while isShown().
]]
function Module:AddCover(isShown: () -> boolean)
	const new = table.clone(covers())
	table.insert(new, isShown)
	covers(new)
end

--[[
	Whether something needs the whole screen: a cover, or on phones and most
	tablets any window or popup. The HUD, top bar icons and hotbar make room.
	Read it inside a binding to follow it.
]]
function Module:IsHudCovered(): boolean
	for _, isShown in covers() do
		if isShown() then
			return true
		end
	end
	return InterfaceScreen.isCramped()
		and (openWindow() ~= nil or confirmRequest() ~= nil or thanks() ~= nil)
end

--[[
	Shows only these HUD parts, or every part with nil: "Home", "Currencies",
	"Status", "Menu", "Floors", "Hotbar", "PlayerList", "Topbar".
]]
function Module:SetHudFocus(parts: { string }?)
	hudFocus(parts)
end

--[[
	Whether a HUD part may show. Read it inside a binding to follow it.
]]
function Module:IsHudPartShown(part: string): boolean
	const parts = hudFocus()
	return parts == nil or table.find(parts, part) ~= nil
end

--[[
	Shows the hover card next to the mouse with this info, or hides it with
	nil.
]]
function Module:ShowHover(info: HoverInfo?)
	hover(info)
end

--[[
	The hover card's info. Read it inside a binding to follow it.
]]
function Module:GetHover(): HoverInfo?
	return hover()
end

function Module:CloseThanks()
	thanks(nil)
	if windowBeforeThanks then
		setOpenWindow(windowBeforeThanks)
		windowBeforeThanks = nil
	end
end

return Module
