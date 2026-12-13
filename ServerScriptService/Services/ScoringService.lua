-- SCRIPT NAME: ScoringService
-- SCRIPT TYPE: ModuleScript
-- EXACT LOCATION: ServerScriptService.Services.ScoringService
--!strict

--[=[
Worked scoring examples with the configured values:
1. Valid COMMON + wrong rule: 10 + 0 + 0 = 10 points.
2. Valid LEGENDARY + correct rule: 10 + 50 + 40 = 100 points.
3. Invalid card + correct rule: 0 + 0 + 40 = 40 points.
4. Valid RARE + correct rule: 10 + 30 + 40 = 80 points.
]=]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

type StandingSortItem = {
	id: string,
	name: string,
	isBot: boolean,
	score: number,
}

local ScoringService = {}
local displayName = Config.Game.DisplayName

local function warnScoring(message: string)
	warn(string.format("%s: %s", displayName, message))
end

local function getRarityBonus(rarity: string): number
	if rarity == Config.Rarity.Common then
		return 0
	elseif rarity == Config.Rarity.Uncommon then
		return Config.Scoring.Uncommon
	elseif rarity == Config.Rarity.Rare then
		return Config.Scoring.Rare
	elseif rarity == Config.Rarity.Legendary then
		return Config.Scoring.Legendary
	end
	return 0
end

local function getGridIds(round: any): {[string]: boolean}
	local gridIds: {[string]: boolean} = {}
	if type(round.grid) == "table" then
		for _, cardDTO in ipairs(round.grid) do
			if type(cardDTO) == "table" and type(cardDTO.id) == "string" then
				gridIds[cardDTO.id] = true
			end
		end
	end
	return gridIds
end

local function getCorrectOptionIsPresent(round: any): boolean
	if type(round.correctOptionId) ~= "string" or type(round.options) ~= "table" then
		return false
	end
	for _, option in ipairs(round.options) do
		if type(option) == "table" and option.id == round.correctOptionId then
			return true
		end
	end
	return false
end

function ScoringService.Resolve(round: any, participants: {any}, isPractice: boolean): any
	local results: {any} = {}
	local pickCounts: {[string]: number} = {}
	local gridIds = getGridIds(round)
	local correctOptionIsPresent = getCorrectOptionIsPresent(round)
	local warnedMissingRarity = false

	for _, participant in ipairs(participants) do
		local rawCardId = participant.LockedCardId
		local cardId: string? = nil
		if type(rawCardId) == "string" and gridIds[rawCardId] == true then
			cardId = rawCardId
		end

		local card: any = nil
		if cardId then
			card = round.cardsById[cardId]
		end
		if not card then
			cardId = nil
		end

		local valid = cardId ~= nil and round.validSet[cardId] == true
		local rarity = Config.Rarity.None
		local hypotheticalCardPoints = 0
		if valid then
			local tier = round.rarityByCardId[cardId :: string]
			if type(tier) ~= "string" then
				if not warnedMissingRarity then
					warnScoring("a valid locked card has no rarity tier; using COMMON as a recovery fallback")
					warnedMissingRarity = true
				end
				tier = Config.Rarity.Common
			end

			if tier ~= Config.Rarity.Common
				and tier ~= Config.Rarity.Uncommon
				and tier ~= Config.Rarity.Rare
				and tier ~= Config.Rarity.Legendary
			then
				if not warnedMissingRarity then
					warnScoring("a valid locked card has an unknown rarity tier; using COMMON as a recovery fallback")
					warnedMissingRarity = true
				end
				tier = Config.Rarity.Common
			end

			rarity = tier
			hypotheticalCardPoints = Config.Scoring.Valid + getRarityBonus(tier)
		end

		if cardId then
			pickCounts[cardId] = (pickCounts[cardId] or 0) + 1
		end

		local chosenOptionId = participant.ChosenOptionId
		local ruleCorrect = correctOptionIsPresent
			and type(chosenOptionId) == "string"
			and chosenOptionId == round.correctOptionId
		local hypotheticalPoints = hypotheticalCardPoints
		if ruleCorrect then
			hypotheticalPoints += Config.Scoring.Rule
		end

		local previousTotal = if type(participant.Score) == "number" then participant.Score else 0
		local points = if isPractice then 0 else hypotheticalPoints
		if not isPractice then
			participant.Score = previousTotal + points
		end

		table.insert(results, {
			id = tostring(participant.Id),
			name = tostring(participant.Name),
			isBot = participant.IsBot == true,
			cardId = cardId,
			cardName = if card then card.name else nil,
			cardIcon = if card then card.icon else nil,
			valid = valid,
			rarity = rarity,
			ruleCorrect = ruleCorrect,
			points = points,
			total = if isPractice then previousTotal else participant.Score,
		})
	end

	return {
		results = results,
		pickCounts = pickCounts,
	}
end

function ScoringService.GetStandings(participants: {any}): {{id: string, name: string, isBot: boolean, score: number, rank: number}}
	local sorted: {StandingSortItem} = {}
	for _, participant in ipairs(participants) do
		local score = if type(participant.Score) == "number" then participant.Score else 0
		table.insert(sorted, {
			id = tostring(participant.Id),
			name = tostring(participant.Name),
			isBot = participant.IsBot == true,
			score = score,
		})
	end

	table.sort(sorted, function(left: StandingSortItem, right: StandingSortItem): boolean
		if left.score ~= right.score then
			return left.score > right.score
		end
		if left.name ~= right.name then
			return left.name < right.name
		end
		return left.id < right.id
	end)

	local standings: {{id: string, name: string, isBot: boolean, score: number, rank: number}} = {}
	local previousScore: number? = nil
	local previousRank = 0
	for index, entry in ipairs(sorted) do
		local rank = index
		if previousScore ~= nil and entry.score == previousScore then
			rank = previousRank
		else
			previousScore = entry.score
			previousRank = rank
		end

		standings[index] = {
			id = entry.id,
			name = entry.name,
			isBot = entry.isBot,
			score = entry.score,
			rank = rank,
		}
	end

	return standings
end

return ScoringService
