--!strict

const CodesServerService = require("../SystemPackage/CodesServerService")

-- PLACEHOLDER codes until G picks real ones: see the vault's Config To Ask
-- note. Keys are upper case. Server only, so players can't read the list.
const codes: { [string]: CodesServerService.Code } = {
	RELEASE = {
		Rewards = { { Kind = "Cash", Amount = 1000 } },
	},
}

return codes
