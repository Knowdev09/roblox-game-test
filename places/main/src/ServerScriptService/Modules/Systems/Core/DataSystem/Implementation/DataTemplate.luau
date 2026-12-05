--!strict

-- DataSystem's services require this module at this path. Values must be
-- JSON-safe: no Instances, Vector3s, or CFrames.
local Module = {
	Coins = 0,
}

export type Data = typeof(Module)

return Module
