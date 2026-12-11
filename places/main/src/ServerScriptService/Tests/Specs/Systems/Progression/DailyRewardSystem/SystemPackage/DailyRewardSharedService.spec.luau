--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const DailyRewardSharedService = require(
	"@game/ServerScriptService/Modules/Systems/Progression/DailyRewardSystem/SystemPackage/DailyRewardSharedService"
)

-- A fixture: three rewards, a 100 second cooldown, and a reset after 1000.
const RULES: DailyRewardSharedService.Settings = {
	Rewards = {
		{ Kind = "Cash", Amount = 1 },
		{ Kind = "Cash", Amount = 2 },
		{ Kind = "Cash", Amount = 3 },
	},
	CooldownSeconds = 100,
	ResetAfterSeconds = 1000,
}

type Row = {
	Case: string,
	Claimed: number,
	LastClaim: number,
	Now: number,
	CanClaim: boolean,
	NextDay: number,
	SecondsLeft: number,
}

describe("DailyRewardSharedService", function()
	it.each({
		{
			Case = "first ever claim",
			Claimed = 0,
			LastClaim = 0,
			Now = 5000,
			CanClaim = true,
			NextDay = 1,
			SecondsLeft = 0,
		},
		{
			Case = "inside the cooldown",
			Claimed = 1,
			LastClaim = 4950,
			Now = 5000,
			CanClaim = false,
			NextDay = 2,
			SecondsLeft = 50,
		},
		{
			Case = "cooldown just over",
			Claimed = 1,
			LastClaim = 4900,
			Now = 5000,
			CanClaim = true,
			NextDay = 2,
			SecondsLeft = 0,
		},
		{
			Case = "after the last day",
			Claimed = 3,
			LastClaim = 4800,
			Now = 5000,
			CanClaim = true,
			NextDay = 1,
			SecondsLeft = 0,
		},
		{
			Case = "missed too long",
			Claimed = 2,
			LastClaim = 4000,
			Now = 5000,
			CanClaim = true,
			NextDay = 1,
			SecondsLeft = 0,
		},
	} :: { Row })("$Case: day $NextDay", function(row: Row)
		local state =
			DailyRewardSharedService.getClaimState(row.Claimed, row.LastClaim, row.Now, RULES)

		expect(state.CanClaim).toBe(row.CanClaim)
		expect(state.NextDay).toBe(row.NextDay)
		expect(state.SecondsLeft).toBe(row.SecondsLeft)
	end)
end)
