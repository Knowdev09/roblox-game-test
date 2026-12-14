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
const LONGEST_MOVE = 18

describe("LoadingAnimation", function()
	-- Ready at once, during the first crossing, and after it on the way back
	-- to the left floe and from it.
	it.each({ 0, 1, 2.2, 3.1 } :: { number })(
		"crosses to the right floe, then dabs in the middle, when ready at %s",
		function(readyAt: number)
			local last = LoadingAnimation.pose(0, readyAt)
			local longest = 0
			local furthest = last.X
			for step = 1, math.ceil(LoadingAnimation.dabAt(readyAt) / STEP) + 1 do
				const pose = LoadingAnimation.pose(step * STEP, readyAt)
				longest = math.max(longest, math.abs(pose.X - last.X), math.abs(pose.Y - last.Y))
				furthest = math.max(furthest, pose.X)
				last = pose
			end

			expect(longest).toBeLessThan(LONGEST_MOVE)
			expect(furthest).toBe(940)
			expect(last.Look).toBe("Dab")
			expect(last.X).toBe(560)
		end
	)
end)
