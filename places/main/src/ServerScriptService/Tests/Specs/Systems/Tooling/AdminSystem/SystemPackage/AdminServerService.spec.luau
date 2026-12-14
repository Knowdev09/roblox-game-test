--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const beforeEach = JestGlobals.beforeEach
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it
const jest = JestGlobals.jest

const ADMIN = { UserId = 10, Name = "Admin" } :: any
const OTHER_ADMIN = { UserId = 11, Name = "Other" } :: any
const PLAYER = { UserId = 20, Name = "Player" } :: any

local isLogUp = true
local done: { string } = {}

-- The log is a data store.
jest.mock(
	"@game/ServerScriptService/Modules/Systems/Tooling/AdminSystem/SystemPackage/AdminLog",
	function()
		return {
			writeAsync = function()
				return isLogUp
			end,
		}
	end
)
-- Requests in one test come in the same moment; the cooldown is RateLimit's.
jest.mock("@game/ServerScriptService/Modules/Utilities/RateLimit", function()
	return {
		allow = function()
			return true
		end,
	}
end)

const AdminServerService = require(
	"@game/ServerScriptService/Modules/Systems/Tooling/AdminSystem/SystemPackage/AdminServerService"
) :: any

local function register(name: string, needsConfirm: boolean, phrase: string?)
	AdminServerService:RegisterAction(name, function()
		return {
			Detail = name,
			NeedsConfirm = needsConfirm,
			Phrase = phrase,
			RunAsync = function()
				table.insert(done, name)
				return true, "Done"
			end,
		},
			nil
	end)
end

AdminServerService:AddAdmin(10)
AdminServerService:AddAdmin(11)
register("Safe", false)
register("Risky", true)
register("Reset", true, "RESET")
AdminServerService:RegisterView("Secret", function()
	return "secret"
end)

describe("AdminServerService", function()
	beforeEach(function()
		isLogUp = true
		done = {}
	end)

	it("makes nobody an admin from an id that is not a user's", function()
		const accepted = {}
		for _, id in { "", "10", 0, -5, 1.5, 0 / 0 } :: { any } do
			AdminServerService:AddAdmin(id)
			if id == id and AdminServerService:IsAdmin(id) then
				table.insert(accepted, id)
			end
		end
		AdminServerService:AddAdmin(nil)

		expect(accepted).toEqual({})
	end)

	it("answers nothing to a player who is not an admin", function()
		const waiting = AdminServerService:RequestAction(ADMIN, "Risky", {})

		expect(AdminServerService:RequestAction(PLAYER, "Safe", {})).toBeNil()
		expect(AdminServerService:RequestConfirm(PLAYER, waiting.Token)).toBeNil()
		expect(AdminServerService:RequestView(PLAYER, "Secret", {})).toBeNil()
		expect(done).toEqual({})
	end)

	it("runs a safe action at once", function()
		expect(AdminServerService:RequestAction(ADMIN, "Safe", {}).Status).toBe("Done")
		expect(done).toEqual({ "Safe" })
	end)

	it("runs a risky action once, after its own admin says yes", function()
		const waiting = AdminServerService:RequestAction(ADMIN, "Risky", {})
		expect(waiting.Status).toBe("Confirm")
		expect(done).toEqual({})

		AdminServerService:RequestConfirm(OTHER_ADMIN, waiting.Token)
		expect(done).toEqual({})

		AdminServerService:RequestConfirm(ADMIN, waiting.Token)
		AdminServerService:RequestConfirm(ADMIN, waiting.Token)
		expect(done).toEqual({ "Risky" })
	end)

	it("needs the exact phrase for the most dangerous actions", function()
		const waiting = AdminServerService:RequestAction(ADMIN, "Reset", {})

		AdminServerService:RequestConfirm(ADMIN, waiting.Token, "reset")
		expect(done).toEqual({})

		AdminServerService:RequestConfirm(ADMIN, waiting.Token, "RESET")
		expect(done).toEqual({ "Reset" })
	end)

	it("does nothing that could not be logged", function()
		isLogUp = false

		expect(AdminServerService:RequestAction(ADMIN, "Safe", {}).Status).toBe("Refused")
		expect(done).toEqual({})
	end)
end)
