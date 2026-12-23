-- SCRIPT NAME: RoundBuilder
-- SCRIPT TYPE: ModuleScript
-- EXACT LOCATION: ServerScriptService.Services.RoundBuilder
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Util = require(Shared:WaitForChild("Util"))

local function requireServerContentModule(moduleName: string): any
	local content = ServerStorage:WaitForChild("Content", 5)
	if not content then
		warn(string.format("RoundBuilder: ServerStorage.Content missing while loading %s", moduleName))
		error("ServerStorage.Content did not appear within 5 seconds")
	end

	local moduleScript = content:WaitForChild(moduleName, 5)
	if not moduleScript or not moduleScript:IsA("ModuleScript") then
		warn(string.format("RoundBuilder: ServerStorage.Content.%s missing or not a ModuleScript", moduleName))
		error(string.format("ServerStorage.Content.%s unavailable after 5 seconds", moduleName))
	end
	return require(moduleScript)
end

local Cards = requireServerContentModule("Cards")
local Rules = requireServerContentModule("Rules")

type Card = {
	id: string,
	name: string,
	icon: string,
	tags: {[string]: boolean},
	obscurity: number,
}

type CardDTO = {
	id: string,
	name: string,
	icon: string,
}

type Round = {
	ruleId: string,
	ruleText: string,
	green: {CardDTO},
	red: {CardDTO},
	grid: {CardDTO},
	validSet: {[string]: boolean},
	cardsById: {[string]: Card},
	rarityByCardId: {[string]: string},
	options: {{id: string, text: string}},
	correctOptionId: string,
}

local RoundBuilder = {}
local displayName = Config.Game.DisplayName

local function warnContent(message: string)
	warn(string.format("%s: %s", displayName, message))
end

local function toCardDTO(card: Card): CardDTO
	return {
		id = card.id,
		name = card.name,
		icon = card.icon,
	}
end

local function buildExcludedSet(rule: any): {[string]: boolean}
	local excluded: {[string]: boolean} = {}
	if type(rule.excludeCards) == "table" then
		for _, cardId in ipairs(rule.excludeCards) do
			if type(cardId) == "string" then
				excluded[cardId] = true
			end
		end
	end
	return excluded
end

local function cardMatchesRule(rule: any, card: Card, excluded: {[string]: boolean}): boolean
	if excluded[card.id] then
		return false
	end

	if type(rule.test) == "function" then
		local ok, result = pcall(rule.test, card)
		return ok and result == true
	end

	if type(rule.tag) == "string" and type(card.tags) == "table" then
		return card.tags[rule.tag] == true
	end

	return false
end

local function sampleGreens(validCards: {Card}, count: number): {Card}
	local nonLegendaryCandidates: {Card} = {}
	for _, card in ipairs(validCards) do
		if card.obscurity ~= 3 then
			table.insert(nonLegendaryCandidates, card)
		end
	end

	local selected = Util.sample(nonLegendaryCandidates, math.min(count, #nonLegendaryCandidates))
	local selectedIds: {[string]: boolean} = {}
	for _, card in ipairs(selected) do
		selectedIds[card.id] = true
	end

	if #selected < count then
		local remaining: {Card} = {}
		for _, card in ipairs(validCards) do
			if not selectedIds[card.id] then
				table.insert(remaining, card)
			end
		end
		for _, card in ipairs(Util.sample(remaining, count - #selected)) do
			table.insert(selected, card)
		end
	end

	return selected
end

local function buildRuleOptions(rule: any, isPractice: boolean): {{id: string, text: string}}
	local optionCount = Config.Game.RuleOptionCount
	local decoyCount = math.max(0, optionCount - 1)
	local selected: {{id: string, text: string}} = {}
	local selectedIds: {[string]: boolean} = { [rule.id] = true }
	local decoyCandidates: {any} = {}

	if type(rule.decoys) == "table" then
		for _, rawDecoyId in ipairs(rule.decoys) do
			if type(rawDecoyId) == "string" then
				local decoy = Rules.ById[rawDecoyId]
				if decoy
					and decoy.id ~= rule.id
					and not selectedIds[decoy.id]
					and (isPractice or decoy.practiceOnly ~= true)
				then
					selectedIds[decoy.id] = true
					table.insert(decoyCandidates, decoy)
				end
			end
		end
	end

	Util.shuffle(decoyCandidates)
	for _, decoy in ipairs(decoyCandidates) do
		if #selected >= decoyCount then
			break
		end
		table.insert(selected, { id = decoy.id, text = decoy.text })
	end

	local fallbackCandidates: {any} = {}
	for _, candidate in ipairs(Rules.List) do
		if candidate.id ~= rule.id
			and not selectedIds[candidate.id]
			and (isPractice or candidate.practiceOnly ~= true)
		then
			table.insert(fallbackCandidates, candidate)
		end
	end
	Util.shuffle(fallbackCandidates)

	for _, candidate in ipairs(fallbackCandidates) do
		if #selected >= decoyCount then
			break
		end
		selectedIds[candidate.id] = true
		table.insert(selected, { id = candidate.id, text = candidate.text })
	end

	local suffix = 1
	while #selected < decoyCount do
		local fallbackId = string.format("__%s_fallback_%d", tostring(rule.id), suffix)
		table.insert(selected, {
			id = fallbackId,
			text = string.format("%s alternative rule %d", displayName, suffix),
		})
		suffix += 1
	end

	table.insert(selected, { id = rule.id, text = rule.text })
	Util.shuffle(selected)
	return selected
end

local function assembleRound(
	rule: any,
	greenCards: {Card},
	redCards: {Card},
	gridValidCards: {Card},
	gridInvalidCards: {Card},
	isPractice: boolean
): Round
	local validSet: {[string]: boolean} = {}
	local cardsById: {[string]: Card} = {}
	local rarityByCardId: {[string]: string} = {}
	local green: {CardDTO} = {}
	local red: {CardDTO} = {}
	local grid: {CardDTO} = {}

	for _, card in ipairs(greenCards) do
		validSet[card.id] = true
		cardsById[card.id] = card
		table.insert(green, toCardDTO(card))
	end

	for _, card in ipairs(redCards) do
		cardsById[card.id] = card
		table.insert(red, toCardDTO(card))
	end

	for _, card in ipairs(gridValidCards) do
		validSet[card.id] = true
		cardsById[card.id] = card
		table.insert(grid, toCardDTO(card))
		local rarity = Config.Rarity.ByObscurity[card.obscurity]
		if type(rarity) ~= "string" then
			warnContent(string.format("Card %s has invalid obscurity; assigning COMMON rarity", card.id))
			rarity = Config.Rarity.Common
		end
		rarityByCardId[card.id] = rarity
	end

	for _, card in ipairs(gridInvalidCards) do
		cardsById[card.id] = card
		table.insert(grid, toCardDTO(card))
	end

	Util.shuffle(grid)

	local obscurityThreeCards: {Card} = {}
	for _, card in ipairs(gridValidCards) do
		if card.obscurity == 3 then
			table.insert(obscurityThreeCards, card)
		end
	end

	local minLegendary = math.max(1, Config.Rarity.MinLegendaryPerRound)
	local maxLegendary = math.max(minLegendary, Config.Rarity.MaxLegendaryPerRound)
	if #obscurityThreeCards > 0 then
		local minimumDraw = math.min(minLegendary, #obscurityThreeCards)
		local maximumDraw = math.min(maxLegendary, #obscurityThreeCards)
		local legendaryCount = math.random(minimumDraw, maximumDraw)
		local legendaryCards = Util.sample(obscurityThreeCards, legendaryCount)
		for _, card in ipairs(legendaryCards) do
			rarityByCardId[card.id] = Config.Rarity.Legendary
		end
	else
		local highestObscurityCard: Card? = nil
		for _, card in ipairs(gridValidCards) do
			if not highestObscurityCard or card.obscurity > highestObscurityCard.obscurity then
				highestObscurityCard = card
			end
		end

		if highestObscurityCard then
			warnContent(string.format(
				"Rule %s has no obscurity-3 valid grid card; promoting %s to LEGENDARY",
				tostring(rule.id),
				highestObscurityCard.id
			))
			rarityByCardId[highestObscurityCard.id] = Config.Rarity.Legendary
		end
	end

	return {
		ruleId = rule.id,
		ruleText = rule.text,
		green = green,
		red = red,
		grid = grid,
		validSet = validSet,
		cardsById = cardsById,
		rarityByCardId = rarityByCardId,
		options = buildRuleOptions(rule, isPractice),
		correctOptionId = rule.id,
	}
end

local function tryBuildRule(rule: any, isPractice: boolean): (Round?, string?)
	if type(rule) ~= "table" or type(rule.id) ~= "string" or type(rule.text) ~= "string" then
		return nil, "rule is missing a usable id or text"
	end

	local gameConfig = Config.Game
	local gridSize = gameConfig.GridSize
	local greenCount = gameConfig.GreenCount
	local redCount = gameConfig.RedCount
	local minValid = math.max(0, gameConfig.MinValidGridCount)
	local maxValid = math.min(gridSize, gameConfig.MaxValidGridCount)
	local minRareValid = math.max(0, gameConfig.MinObscurity3GridCount)

	if gridSize <= 0 or greenCount < 0 or redCount < 0 or minValid > maxValid then
		return nil, "invalid round-size configuration"
	end

	local excluded = buildExcludedSet(rule)
	local validCards: {Card} = {}
	local invalidCards: {Card} = {}
	for _, card in ipairs(Cards.List) do
		if cardMatchesRule(rule, card, excluded) then
			table.insert(validCards, card)
		else
			table.insert(invalidCards, card)
		end
	end

	if #validCards < greenCount + minValid then
		return nil, string.format("only %d valid cards are available", #validCards)
	end
	if #invalidCards < redCount then
		return nil, string.format("only %d invalid cards are available", #invalidCards)
	end

	local greenCards = sampleGreens(validCards, greenCount)
	local greenIds: {[string]: boolean} = {}
	for _, card in ipairs(greenCards) do
		greenIds[card.id] = true
	end

	local validForGrid: {Card} = {}
	local obscurityThreeForGrid: {Card} = {}
	for _, card in ipairs(validCards) do
		if not greenIds[card.id] then
			table.insert(validForGrid, card)
			if card.obscurity == 3 then
				table.insert(obscurityThreeForGrid, card)
			end
		end
	end

	local invalidGridCapacity = #invalidCards - redCount
	local minFeasibleValid = math.max(minValid, gridSize - invalidGridCapacity)
	local maxFeasibleValid = math.min(maxValid, #validForGrid)
	if minFeasibleValid > maxFeasibleValid then
		return nil, "not enough distinct valid and invalid cards for the grid"
	end

	local validGridCount = math.random(minFeasibleValid, maxFeasibleValid)
	local targetRareCount = math.min(minRareValid, validGridCount, #obscurityThreeForGrid)
	local gridValidCards = Util.sample(obscurityThreeForGrid, targetRareCount)
	local selectedValidIds: {[string]: boolean} = {}
	for _, card in ipairs(gridValidCards) do
		selectedValidIds[card.id] = true
	end

	local remainingValid: {Card} = {}
	for _, card in ipairs(validForGrid) do
		if not selectedValidIds[card.id] then
			table.insert(remainingValid, card)
		end
	end

	local moreValidCards = Util.sample(remainingValid, validGridCount - #gridValidCards)
	for _, card in ipairs(moreValidCards) do
		table.insert(gridValidCards, card)
	end

	local redCards = Util.sample(invalidCards, redCount)
	local redIds: {[string]: boolean} = {}
	for _, card in ipairs(redCards) do
		redIds[card.id] = true
	end

	local invalidForGrid: {Card} = {}
	for _, card in ipairs(invalidCards) do
		if not redIds[card.id] then
			table.insert(invalidForGrid, card)
		end
	end

	local invalidGridCount = gridSize - validGridCount
	if #invalidForGrid < invalidGridCount then
		return nil, "not enough distinct invalid cards remain for the grid"
	end

	local gridInvalidCards = Util.sample(invalidForGrid, invalidGridCount)
	return assembleRound(rule, greenCards, redCards, gridValidCards, gridInvalidCards, isPractice), nil
end

local function buildEmergencyRound(isPractice: boolean): Round
	warnContent("all content rules failed validation; using a last-resort round to keep the match running")

	local cards = Util.shuffle(table.clone(Cards.List))
	local needed = Config.Game.GreenCount + Config.Game.RedCount + Config.Game.GridSize
	if #cards < needed and #Cards.List > 0 then
		local initialCount = #cards
		for offset = 1, needed - initialCount do
			local sourceIndex = ((offset - 1) % #Cards.List) + 1
			table.insert(cards, Cards.List[sourceIndex])
		end
	end

	local greenCards: {Card} = {}
	local redCards: {Card} = {}
	local gridCards: {Card} = {}
	local cursor = 1
	for _ = 1, Config.Game.GreenCount do
		table.insert(greenCards, cards[cursor])
		cursor += 1
	end
	for _ = 1, Config.Game.RedCount do
		table.insert(redCards, cards[cursor])
		cursor += 1
	end
	for _ = 1, Config.Game.GridSize do
		table.insert(gridCards, cards[cursor])
		cursor += 1
	end

	local syntheticRule: any
	if isPractice then
		syntheticRule = Rules.ById["practice_wheels"] or {
			id = "practice_wheels",
			text = "Has wheels",
			decoys = {},
		}
	else
		syntheticRule = {
			id = "emergency_content_fallback",
			text = string.format("%s fallback rule", displayName),
			decoys = {},
		}
	end

	local validCount = Util.clamp(
		math.random(Config.Game.MinValidGridCount, Config.Game.MaxValidGridCount),
		0,
		#gridCards
	)
	local validGridCards: {Card} = {}
	local invalidGridCards: {Card} = {}
	for index, card in ipairs(gridCards) do
		if index <= validCount then
			table.insert(validGridCards, card)
		else
			table.insert(invalidGridCards, card)
		end
	end

	return assembleRound(syntheticRule, greenCards, redCards, validGridCards, invalidGridCards, isPractice)
end

function RoundBuilder.Build(usedRuleIds: {[string]: boolean}, isPractice: boolean): Round
	local usedIds = if type(usedRuleIds) == "table" then usedRuleIds else {}
	if isPractice then
		local practiceRule = Rules.ById["practice_wheels"]
		if not practiceRule then
			warnContent("required practice_wheels rule is missing; using the fixed emergency practice rule")
			return buildEmergencyRound(true)
		end
		local round, reason = tryBuildRule(practiceRule, true)
		if round then
			return round
		end
		warnContent(string.format("practice rule could not be built (%s)", tostring(reason)))
		return buildEmergencyRound(true)
	end

	local candidates: {any} = {}
	for _, rule in ipairs(Rules.List) do
		if type(rule) == "table"
			and type(rule.id) == "string"
			and type(rule.text) == "string"
			and rule.practiceOnly ~= true
			and not usedIds[rule.id]
		then
			table.insert(candidates, rule)
		end
	end
	Util.shuffle(candidates)

	for _, rule in ipairs(candidates) do
		local round, reason = tryBuildRule(rule, false)
		if round then
			return round
		end
		warnContent(string.format("skipping rule %s: %s", tostring(rule.id), tostring(reason)))
	end

	local unusedRules: {any} = {}
	for _, rule in ipairs(Rules.List) do
		if type(rule) == "table"
			and type(rule.id) == "string"
			and type(rule.text) == "string"
			and rule.practiceOnly ~= true
			and not usedIds[rule.id]
		then
			table.insert(unusedRules, rule)
		end
	end

	if #unusedRules == 0 then
		warnContent("no unused normal rules remain; trying an existing rule as a recovery fallback")
		for _, rule in ipairs(Rules.List) do
			if type(rule) == "table"
				and type(rule.id) == "string"
				and type(rule.text) == "string"
				and rule.practiceOnly ~= true
			then
				table.insert(unusedRules, rule)
			end
		end
	end
	Util.shuffle(unusedRules)

	for _, rule in ipairs(unusedRules) do
		local round, reason = tryBuildRule(rule, false)
		if round then
			return round
		end
		warnContent(string.format("recovery rule %s failed: %s", tostring(rule.id), tostring(reason)))
	end

	return buildEmergencyRound(false)
end

return RoundBuilder
