--!strict

local function loadCardPart(moduleName: string, moduleScript: Instance?): {any}
	if not moduleScript then
		warn(string.format("Cards: %s missing", moduleName))
		return {}
	end
	if not moduleScript:IsA("ModuleScript") then
		warn(string.format("Cards: %s must be a ModuleScript", moduleName))
		return {}
	end

	local ok, result = pcall(require, moduleScript)
	if not ok then
		warn(string.format("Cards: %s failed to load: %s", moduleName, tostring(result)))
		return {}
	end
	if type(result) ~= "table" then
		warn(string.format("Cards: %s must return a table", moduleName))
		return {}
	end
	return result
end

local cardsPart1 = loadCardPart("CardsPart1", script.Parent:WaitForChild("CardsPart1", 5))
local cardsPart2 = loadCardPart("CardsPart2", script.Parent:WaitForChild("CardsPart2", 5))
local cardsPart3 = loadCardPart("CardsPart3", script.Parent:WaitForChild("CardsPart3", 5))
local cardParts = { cardsPart1, cardsPart2, cardsPart3 }

local Cards: { List: {any}, ById: {[string]: any} } = {
	List = {},
	ById = {},
}

for _, part in ipairs(cardParts) do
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

if #Cards.List < 150 then
	warn(string.format("Cards: only %d cards loaded; at least 150 are expected", #Cards.List))
end

return Cards
