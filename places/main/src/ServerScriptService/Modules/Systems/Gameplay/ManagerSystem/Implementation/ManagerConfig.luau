--!strict

const ManagerSharedService = require("../SystemPackage/ManagerSharedService")

-- PLACEHOLDERS: boosts and weights wait on the vault's Config To Ask note.
-- The Shop shows players the chances these weights give.
const MANAGERS: { ManagerSharedService.Manager } = {
	-- Given by the tutorial's last step, never by packs.
	{
		Key = "TungTung",
		Name = "Tung Tung",
		ModelId = 93093756346450,
		Rarity = "Common",
		Boosts = { Speed = 0.1 },
		Weight = 0,
	},
	{
		Key = "PinguinoGraffettino",
		Name = "Pinguino Graffettino",
		ModelId = 95053520785448,
		Rarity = "Common",
		Boosts = { Value = 0.1 },
		Weight = 1,
	},
}

return MANAGERS
