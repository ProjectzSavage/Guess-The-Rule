local cardsPart1 = require(script.Parent:WaitForChild("CardsPart1"))
local cardsPart2 = require(script.Parent:WaitForChild("CardsPart2"))
local cardsPart3 = require(script.Parent:WaitForChild("CardsPart3"))

local Cards: { List: {any}, ById: {[string]: any} } = {
	List = {},
	ById = {},
}

for _, part in ipairs({ cardsPart1, cardsPart2, cardsPart3 }) do
	assert(type(part) == "table", "Each card part must return an array")

	for _, card in ipairs(part) do
		assert(type(card) == "table", "Every card must be a table")
		assert(type(card.id) == "string" and card.id ~= "", "Every card must have a non-empty string id")
		assert(type(card.name) == "string" and card.name ~= "", string.format("Card %s needs a name", card.id))
		assert(type(card.icon) == "string" and card.icon ~= "", string.format("Card %s needs an icon", card.id))
		assert(type(card.tags) == "table", string.format("Card %s needs a tags table", card.id))
		assert(
			type(card.obscurity) == "number" and card.obscurity >= 1 and card.obscurity <= 3,
			string.format("Card %s obscurity must be 1, 2, or 3", card.id)
		)
		assert(Cards.ById[card.id] == nil, string.format("Duplicate card id: %s", card.id))

		Cards.ById[card.id] = card
		table.insert(Cards.List, card)
	end
end

assert(#Cards.List >= 150, string.format("Expected at least 150 cards, found %d", #Cards.List))

return Cards
