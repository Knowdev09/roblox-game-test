--!strict

-- "Confirm" means nothing happened yet: show Message, and send Token back with
-- AdminClientService:ConfirmAsync. Phrase, if any, is what the admin must type.
export type Result = {
	Status: "Done" | "Confirm" | "Refused",
	Message: string,
	Token: string?,
	Phrase: string?,
}

return {}
