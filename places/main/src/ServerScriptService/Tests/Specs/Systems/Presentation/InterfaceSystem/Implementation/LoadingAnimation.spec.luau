--!strict

const JestGlobals = require("@game/ServerScriptService/Tests/Packages/JestGlobals")
const describe = JestGlobals.describe
const expect = JestGlobals.expect
const it = JestGlobals.it

const LoadingAnimation = require(
	"@game/ServerScriptService/Modules/Systems/Presentation/InterfaceSystem/Implementation/LoadingAnimation"
)

const STEP = 1 / 120
-- Faster than any jump moves in one step, far less than a jump between floes.
const LONGEST_MOVE = 14

describe("LoadingAnimation", function()
	-- Ready while resting, while jumping, and just before landing.
	it.each({ 0, 0.2, 0.6, 0.88, 2.4, 3.3 } :: { number })(
		"never teleports when the game is ready at %s",
		function(readyAt: number)
			local last = LoadingAnimation.pose(0, readyAt)
			local longest = 0
			for step = 1, math.ceil((readyAt + LoadingAnimation.FinaleSeconds) / STEP) do
				const pose = LoadingAnimation.pose(step * STEP, readyAt)
				longest = math.max(longest, math.abs(pose.X - last.X), math.abs(pose.Y - last.Y))
				last = pose
			end

			expect(longest).toBeLessThan(LONGEST_MOVE)
			expect(last.Look).toBe("Dab")
			expect(last.X).toBe(560)
		end
	)
end)
