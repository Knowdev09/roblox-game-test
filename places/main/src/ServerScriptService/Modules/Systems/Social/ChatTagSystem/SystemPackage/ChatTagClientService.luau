--!strict

--[[
	Puts tags such as [VIP] before players' names in the chat.
]]

const Players = game:GetService("Players")
const TextChatService = game:GetService("TextChatService")

export type Tag = {
	Text: string,
	Color: Color3,
	-- The tag shows while this player attribute is true.
	Attribute: string,
}

local Module = {}

const tags: { Tag } = {}

function Module:RegisterTag(tag: Tag)
	table.insert(tags, tag)
end

function Module:Start()
	TextChatService.OnIncomingMessage = function(
		message: TextChatMessage
	): TextChatMessageProperties?
		-- System messages have no source.
		const player = message.TextSource and Players:GetPlayerByUserId(message.TextSource.UserId)
		if not player then
			return nil
		end
		local prefix = ""
		for _, tag in tags do
			if player:GetAttribute(tag.Attribute) == true then
				prefix ..= `<font color="#{tag.Color:ToHex()}">[{tag.Text}]</font> `
			end
		end
		if prefix == "" then
			return nil
		end
		const properties = Instance.new("TextChatMessageProperties")
		properties.PrefixText = prefix .. message.PrefixText
		return properties
	end
end

return Module
