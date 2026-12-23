-- SCRIPT NAME: Rules
-- SCRIPT TYPE: ModuleScript
-- EXACT LOCATION: ServerStorage.Content.Rules

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Cards = require(script.Parent:WaitForChild("Cards"))
local displayName = Config.Game.DisplayName

local function makeRule(
	id: string,
	text: string,
	difficulty: number,
	decoys: {string}?,
	excludeCards: {string}?,
	tag: string?,
	test: ((any) -> boolean)?
)
	return {
		id = id,
		text = text,
		tag = tag,
		test = test,
		difficulty = difficulty,
		decoys = decoys or {},
		excludeCards = excludeCards or {},
	}
end

local function startsWithS(card: any): boolean
	return string.sub(string.lower(card.name), 1, 1) == "s"
end

local function hasTwoWords(card: any): boolean
	local wordCount = 0
	for _ in string.gmatch(card.name, "%S+") do
		wordCount += 1
	end
	return wordCount == 2
end

local function hasExactlyFiveLetters(card: any): boolean
	local lettersOnly = string.gsub(card.name, "[^%a]", "")
	return #lettersOnly == 5
end

local function containsZOrDoubleLetters(card: any): boolean
	local name = string.lower(card.name)
	return string.find(name, "z", 1, true) ~= nil or string.find(name, "([a-z])%1") ~= nil
end

local ruleList: {any} = {
	makeRule("rule_fruit", "Is a fruit", 1, { "rule_sweet", "rule_edible", "rule_tree_fruit" }, {}, "fruit"),
	makeRule("rule_can_fly", "Can fly under its own power", 2, { "rule_wings", "rule_vehicle", "rule_lives_in_water" }, {}, "can_fly"),
	makeRule("rule_lives_in_water", "Lives in water", 2, { "rule_can_swim", "rule_shell", "rule_tail" }, { "frog", "platypus" }, "water"),
	makeRule("rule_wheels", "Has wheels", 1, { "rule_vehicle", "rule_metal", "rule_round" }, {}, "wheels"),
	makeRule("rule_yellow", "Is usually yellow", 1, { "rule_fruit", "rule_sweet", "rule_round" }, {}, "yellow"),
	makeRule("rule_legs", "Has legs", 1, { "rule_tail", "rule_mammal", "rule_wings" }, {}, "legs"),
	makeRule("rule_metal", "Is made mostly of metal", 2, { "rule_wheels", "rule_wood", "rule_keys" }, { "ladder" }, "metal"),
	makeRule("rule_noise", "Usually makes noise during normal use", 2, { "rule_vehicle", "rule_metal", "rule_screen" }, {}, "noise"),
	makeRule("rule_cold", "Is normally found or served cold", 1, { "rule_drink", "rule_round", "rule_sweet" }, {}, "cold"),
	makeRule("rule_round", "Is round in its usual form", 1, { "rule_fruit", "rule_yellow", "rule_shell" }, { "star" }, "round"),
	makeRule("rule_edible", "Can be eaten or drunk", 1, { "rule_fruit", "rule_sweet", "rule_kitchen" }, {}, "edible"),
	makeRule("rule_kitchen", "Is commonly found in a kitchen", 1, { "rule_edible", "rule_bathroom", "rule_metal" }, {}, "kitchen"),
	makeRule("rule_bathroom", "Is commonly found in a bathroom", 1, { "rule_wearable", "rule_kitchen", "rule_metal" }, {}, "bathroom"),
	makeRule("rule_starts_s", "Its name starts with the letter S", 1, { "rule_two_words", "rule_five_letters", "rule_double_letters" }, {}, nil, startsWithS),
	makeRule("rule_two_words", "Its name has exactly two words", 2, { "rule_starts_s", "rule_five_letters", "rule_double_letters" }, {}, nil, hasTwoWords),
	makeRule("rule_five_letters", "Its name has exactly five letters", 2, { "rule_starts_s", "rule_two_words", "rule_double_letters" }, {}, nil, hasExactlyFiveLetters),
	makeRule("rule_double_letters", "Its name contains Z or a doubled letter", 3, { "rule_starts_s", "rule_two_words", "rule_five_letters" }, {}, nil, containsZOrDoubleLetters),
	makeRule("rule_keys", "Has keys or is opened with a key", 2, { "rule_metal", "rule_screen", "rule_vehicle" }, {}, "keys"),
	makeRule("rule_tail", "Has a tail", 1, { "rule_mammal", "rule_legs", "rule_can_swim" }, { "crab" }, "tail"),
	makeRule("rule_wearable", "Can be worn on the body", 1, { "rule_shell", "rule_metal", "rule_bathroom" }, {}, "wearable"),
	makeRule("rule_shell", "Has a hard outer shell or protective casing", 2, { "rule_lives_in_water", "rule_wearable", "rule_round" }, {}, "shell"),
	makeRule("rule_can_swim", "Can swim", 2, { "rule_lives_in_water", "rule_tail", "rule_legs" }, {}, "swim"),
	makeRule("rule_wood", "Is made mostly of wood", 2, { "rule_metal", "rule_kitchen", "rule_vehicle" }, { "boat", "sailboat", "wagon" }, "wood"),
	makeRule("rule_screen", "Has an electronic display screen", 2, { "rule_keys", "rule_noise", "rule_metal" }, { "telephone", "synthesizer" }, "screen"),
	makeRule("rule_tree_fruit", "Grows on a tree", 2, { "rule_fruit", "rule_sweet", "rule_yellow" }, {}, "tree_fruit"),
	makeRule("rule_sweet", "Usually tastes sweet", 1, { "rule_fruit", "rule_edible", "rule_cold" }, { "lemon", "lime", "grapefruit", "olive" }, "sweet"),
	makeRule("rule_mammal", "Is a mammal", 2, { "rule_legs", "rule_tail", "rule_lives_in_water" }, {}, "mammal"),
	makeRule("rule_wings", "Has wings", 2, { "rule_can_fly", "rule_legs", "rule_tail" }, {}, "wings"),
	makeRule("rule_vehicle", "Is a vehicle or personal conveyance", 1, { "rule_wheels", "rule_metal", "rule_noise" }, { "stroller" }, "vehicle"),
	makeRule("rule_drink", "Is a drink", 1, { "rule_cold", "rule_kitchen", "rule_sweet" }, {}, "drink"),
	makeRule("rule_double_meaning", "Has a name with another common meaning", 3, { "rule_keys", "rule_tail", "rule_fruit" }, {}, "double_meaning"),
	makeRule("practice_wheels", "Has wheels", 1, { "rule_vehicle", "rule_metal", "rule_round" }, {}, "wheels"),
}

type RulesModule = {
	List: {any},
	ById: {[string]: any},
	GetPracticeRule: () -> any?,
}

local Rules: RulesModule
Rules = {
	List = ruleList,
	ById = {},
	GetPracticeRule = function(): any?
		return Rules.ById.practice_wheels
	end,
}

for _, rule in ipairs(Rules.List) do
	assert(Rules.ById[rule.id] == nil, string.format("Duplicate rule id: %s", rule.id))
	assert(type(rule.text) == "string" and rule.text ~= "", string.format("Rule %s needs text", rule.id))
	assert(rule.difficulty >= 1 and rule.difficulty <= 3, string.format("Rule %s difficulty must be 1, 2, or 3", rule.id))
	if #rule.decoys ~= 3 then
		warn(string.format("%s: rule %s should define three decoys", displayName, rule.id))
	end
	assert(type(rule.excludeCards) == "table", string.format("Rule %s needs an excludeCards list", rule.id))
	Rules.ById[rule.id] = rule
end

if #Rules.List < 30 then
	warn(string.format("%s: only %d rules are loaded; the content target is 30", displayName, #Rules.List))
end
if Rules.ById.practice_wheels then
	Rules.ById.practice_wheels.practiceOnly = true
else
	warn(string.format("%s: required practice rule practice_wheels is missing", displayName))
end

for _, rule in ipairs(Rules.List) do
	for _, decoyId in ipairs(rule.decoys) do
		if Rules.ById[decoyId] == nil or decoyId == rule.id then
			warn(string.format("%s: rule %s has unusable decoy %s; the picker will use fallback options", displayName, rule.id, tostring(decoyId)))
		end
	end

	local excluded: {[string]: boolean} = {}
	for _, cardId in ipairs(rule.excludeCards) do
		excluded[cardId] = true
		if Cards.ById[cardId] == nil then
			warn(string.format("%s: rule %s excludes unknown card %s", displayName, rule.id, tostring(cardId)))
		end
	end

	local validCount = 0
	local invalidCount = 0
	local obscurityCounts = { [1] = 0, [2] = 0, [3] = 0 }

	for _, card in ipairs(Cards.List) do
		local valid = false
		if not excluded[card.id] then
			if rule.test then
				local ok, result = pcall(rule.test, card)
				valid = ok and result == true
			elseif rule.tag then
				valid = card.tags[rule.tag] == true
			end
		end

		if valid then
			validCount += 1
			obscurityCounts[card.obscurity] += 1
		elseif not excluded[card.id] then
			invalidCount += 1
		end
	end

	local supply = Config.Game.RuleSupply
	if validCount < supply.MinValidCards or invalidCount < supply.MinInvalidCards
		or obscurityCounts[1] < supply.MinObscurity1ValidCards
		or obscurityCounts[2] < supply.MinObscurity2ValidCards
		or obscurityCounts[3] < supply.MinObscurity3ValidCards
	then
		warn(string.format(
			"%s: rule %s has insufficient supply (valid=%d/%d, invalid=%d/%d, obscurity=%d/%d/%d); RoundBuilder will skip it",
			displayName,
			rule.id,
			validCount,
			supply.MinValidCards,
			invalidCount,
			supply.MinInvalidCards,
			obscurityCounts[1],
			obscurityCounts[2],
			obscurityCounts[3]
		))
	end
	assert(
		obscurityCounts[3] >= supply.HardMinObscurity3ValidCards,
		string.format("%s: rule %s is below the hard obscurity-3 supply minimum", displayName, rule.id)
	)
end

return Rules :: RulesModule
