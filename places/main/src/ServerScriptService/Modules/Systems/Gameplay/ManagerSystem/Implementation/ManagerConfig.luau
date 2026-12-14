--!strict

const ManagerSharedService = require("../SystemPackage/ManagerSharedService")

-- PLACEHOLDERS, every one: which brainrots are managers, their rarities,
-- boosts and weights wait on the vault's Config To Ask note. Packs have no
-- product yet, so no player can pay for these odds.
const MANAGERS: { ManagerSharedService.Manager } = {
	{ Key = "Normal/Madudung", Rarity = "Common", Boosts = { Speed = 0.1 }, Weight = 40 },
	{ Key = "Normal/Brr Brr Patapim", Rarity = "Uncommon", Boosts = { Value = 0.1 }, Weight = 25 },
	{ Key = "Normal/Frigo Camelo", Rarity = "Rare", Boosts = { Luck = 0.25 }, Weight = 16 },
	{
		Key = "Normal/Bombardiro Crocodilo",
		Rarity = "Epic",
		Boosts = { Speed = 0.25 },
		Weight = 10,
	},
	{
		Key = "Normal/Los Tralaleritos",
		Rarity = "Legendary",
		Boosts = { Value = 0.35 },
		Weight = 6,
	},
	{
		Key = "Normal/Meowl",
		Rarity = "Mythic",
		Boosts = { Speed = 0.25, Luck = 0.5 },
		Weight = 2.5,
	},
	{
		Key = "Diamond/Dragon Cannelloni",
		Rarity = "Secret",
		Boosts = { Speed = 0.5, Luck = 1, Value = 0.5 },
		Weight = 0.5,
	},
}

return MANAGERS
