--!strict

const SoundClientService = require("../SystemPackage/SoundClientService")

-- PLACEHOLDER sounds until G picks them: see the vault's Config To Ask note.
-- Roblox's UI pack, Pro Sound Effects and APM tracks, all free to use.
const CUES: { [string]: SoundClientService.Cue } = {
	-- Every animated button.
	Hover = { SoundId = "rbxassetid://15675032796", Volume = 0.15, PlaybackSpeed = 1.2 },
	Press = { SoundId = "rbxassetid://15675059323", Volume = 0.4 },
	WindowOpen = { SoundId = "rbxassetid://15675028888", Volume = 0.35 },
	WindowClose = { SoundId = "rbxassetid://15675012262", Volume = 0.3 },
	Confirm = { SoundId = "rbxassetid://15675055424", Volume = 0.4 },
	-- Toasts, by kind.
	Success = { SoundId = "rbxassetid://15675043410", Volume = 0.45 },
	Error = { SoundId = "rbxassetid://15675075163", Volume = 0.4 },
	Info = { SoundId = "rbxassetid://15675085146", Volume = 0.3 },
	Announcement = { SoundId = "rbxassetid://15675085146", Volume = 0.3 },
	Mutation = { SoundId = "rbxassetid://15675043410", Volume = 0.5, PlaybackSpeed = 1.15 },
	-- Inventory.
	PickUp = { SoundId = "rbxassetid://15675059323", Volume = 0.4, PlaybackSpeed = 1.35 },
	Drop = { SoundId = "rbxassetid://15675055424", Volume = 0.4, PlaybackSpeed = 1.2 },
	Hold = { SoundId = "rbxassetid://15675028888", Volume = 0.35, PlaybackSpeed = 1.3 },
	PutAway = { SoundId = "rbxassetid://15675012262", Volume = 0.3, PlaybackSpeed = 1.2 },
	-- Game events.
	Cash = { SoundId = "rbxassetid://127645268874265", Volume = 0.35 },
	-- A customer paying, once the factory runs by itself.
	Sale = { SoundId = "rbxassetid://127645268874265", Volume = 0.1 },
	Purchase = { SoundId = "rbxassetid://9113728049", Volume = 0.5 },
	Rebirth = { SoundId = "rbxassetid://1836473422", Volume = 0.5 },
	-- The factory, for the player's own doing (workers stay quiet).
	Craft = { SoundId = "rbxassetid://9114753510", Volume = 0.35 },
	PartDone = { SoundId = "rbxassetid://15675055424", Volume = 0.35, PlaybackSpeed = 1.1 },
	Combine = { SoundId = "rbxassetid://80756835831375", Volume = 0.45 },
	Ship = { SoundId = "rbxassetid://15675024286", Volume = 0.35 },
	Land = { SoundId = "rbxassetid://12222124", Volume = 0.25 },
	Buy = { SoundId = "rbxassetid://9113728625", Volume = 0.45 },
	Unlock = { SoundId = "rbxassetid://9067086084", Volume = 0.45 },
	Steal = { SoundId = "rbxassetid://121256879248242", Volume = 0.4 },
}

return {
	Cues = CUES,
	-- Played in order, then from the top again.
	Music = {
		SoundIds = {
			"rbxassetid://17422163655", -- Generic - Cloud Blitz (Roblox)
			"rbxassetid://104670917670609", -- Lobby Shop Theme (AlexZedTech)
			"rbxassetid://15689444712", -- Generic - Lobby Theme (Roblox)
		},
		Volume = 0.25,
	},
}
