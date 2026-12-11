--!strict

export type RedeemResult = "Redeemed" | "Invalid" | "AlreadyRedeemed" | "Expired" | "TryAgain"

-- Longer input is never a real code.
const MAX_CODE_LENGTH = 32

local Module = {}
Module.__index = Module

--[[
	The code as stored: trimmed and upper case, so "release " matches "RELEASE".
	Returns nil for input that can't be a code.
]]
function Module.normalize(input: string): string?
	const code = string.upper((string.gsub(input, "^%s*(.-)%s*$", "%1")))
	if code == "" or #code > MAX_CODE_LENGTH then
		return nil
	end
	return code
end

return Module
