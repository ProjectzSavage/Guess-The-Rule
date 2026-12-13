-- SCRIPT NAME: ContentValidator
-- SCRIPT TYPE: ModuleScript
-- EXACT LOCATION: ServerScriptService.Services.ContentValidator
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Cards = require(ServerStorage:WaitForChild("Content"):WaitForChild("Cards"))
local Rules = require(ServerStorage:WaitForChild("Content"):WaitForChild("Rules"))

local ContentValidator = {}
local displayName = Config.Game.DisplayName
local tolerance = 1e-6

local function warnContent(message: string)
	warn(string.format("%s: %s", displayName, message))
end

local function isBasePart(instance: Instance): boolean
	return instance.ClassName == "Part"
		or instance.ClassName == "MeshPart"
		or instance.ClassName == "WedgePart"
		or instance.ClassName == "CornerWedgePart"
		or instance.ClassName == "TrussPart"
		or instance.ClassName == "UnionOperation"
		or instance.ClassName == "Seat"
		or instance.ClassName == "VehicleSeat"
		or instance.ClassName == "SpawnLocation"
		or instance.ClassName == "SkateboardPlatform"
end

local function getExcluded(rule: any): {[string]: boolean}
	local excluded: {[string]: boolean} = {}
	if type(rule.excludeCards) == "table" then
		for _, cardId in ipairs(rule.excludeCards) do
			if type(cardId) == "string" then
				excluded[cardId] = true
			else
				warnContent(string.format("rule %s contains a non-string excluded card id", tostring(rule.id)))
			end
		end
	elseif rule.excludeCards ~= nil then
		warnContent(string.format("rule %s excludeCards must be an array", tostring(rule.id)))
	end
	return excluded
end

local function matchesRule(rule: any, card: any, excluded: {[string]: boolean}): boolean
	if excluded[card.id] then
		return false
	end
	if type(rule.test) == "function" then
		local ok, result = pcall(rule.test, card)
		if not ok then
			warnContent(string.format("rule %s test failed for card %s: %s", tostring(rule.id), card.id, tostring(result)))
			return false
		end
		return result == true
	end
	if type(rule.tag) ~= "string" or rule.tag == "" then
		return false
	end
	return type(card.tags) == "table" and card.tags[rule.tag] == true
end

local function validateCardTags()
	for _, card in ipairs(Cards.List) do
		if type(card.tags) ~= "table" then
			warnContent(string.format("card %s has no tags table", tostring(card.id)))
		else
			for tag, value in pairs(card.tags) do
				if type(tag) ~= "string" or type(value) ~= "boolean" then
					warnContent(string.format("card %s has a malformed tag entry", tostring(card.id)))
				end
			end
		end
	end
end

local function validateRuleSupply()
	local minimumValidGrid = Config.Game.MinValidGridCount
	local requiredValid = Config.Game.GreenCount + minimumValidGrid
	local requiredInvalid = Config.Game.RedCount + Config.Game.GridSize - minimumValidGrid
	local rulesWithSupply = 0

	for _, rule in ipairs(Rules.List) do
		if type(rule) ~= "table" or type(rule.id) ~= "string" or type(rule.text) ~= "string" then
			warnContent("found a rule without a usable id or text")
		else
			local excluded = getExcluded(rule)
			local validCount = 0
			local invalidCount = 0
			local obscurityThreeCount = 0
			local nonThreeCount = 0
			local knownTag = type(rule.tag) == "string" and rule.tag ~= ""

			if not knownTag and type(rule.test) ~= "function" then
				warnContent(string.format("rule %s needs either a tag or a test function", rule.id))
			end

			for _, card in ipairs(Cards.List) do
				if matchesRule(rule, card, excluded) then
					validCount += 1
					if card.obscurity == 3 then
						obscurityThreeCount += 1
					else
						nonThreeCount += 1
					end
				else
					invalidCount += 1
				end
			end

			local obscurityNeededAfterGreens = math.max(
				2,
				Config.Game.GreenCount - nonThreeCount + 2
			)
			local hasSupply = validCount >= requiredValid and invalidCount >= requiredInvalid
			local hasLegendarySupply = obscurityThreeCount >= obscurityNeededAfterGreens
			if hasSupply and hasLegendarySupply then
				rulesWithSupply += 1
			else
				warnContent(string.format(
					"rule %s supply is short (valid %d/%d, invalid %d/%d, obscurity-3 valid %d/%d)",
					rule.id,
					validCount,
					requiredValid,
					invalidCount,
					requiredInvalid,
					obscurityThreeCount,
					obscurityNeededAfterGreens
				))
			end

			if type(rule.decoys) ~= "table" or #rule.decoys ~= Config.Game.RuleOptionCount - 1 then
				warnContent(string.format("rule %s should define exactly %d decoys", rule.id, Config.Game.RuleOptionCount - 1))
			end
			if type(rule.difficulty) ~= "number" or rule.difficulty < 1 or rule.difficulty > 3 then
				warnContent(string.format("rule %s has an invalid difficulty", rule.id))
			end
		end
	end

	if #Rules.List < 30 then
		warnContent(string.format("only %d rules are loaded; the content target is at least 30", #Rules.List))
	end
	if #Cards.List < 150 then
		warnContent(string.format("only %d cards are loaded; the content target is at least 150", #Cards.List))
	end
	if rulesWithSupply < Config.Game.TotalRounds then
		warnContent(string.format("only %d rules meet round-supply requirements for %d scored rounds", rulesWithSupply, Config.Game.TotalRounds))
	end

	local practiceRule = Rules.ById.practice_wheels
	if not practiceRule then
		warnContent("required practice rule practice_wheels is missing")
	elseif practiceRule.practiceOnly ~= true or practiceRule.text ~= "Has wheels" then
		warnContent("practice_wheels must be practiceOnly and use the fixed text Has wheels")
	end
end

local function validateArenas(): number
	local arenas = Workspace:FindFirstChild("Arenas")
	if not arenas or arenas.ClassName ~= "Folder" then
		warnContent("Workspace.Arenas is missing or is not a Folder")
		return 0
	end

	local checked = 0
	for _, child in ipairs(arenas:GetChildren()) do
		if child.ClassName == "Model" then
			checked += 1
			local pillarsFolder = child:FindFirstChild("Pillars")
			local count = 0
			if pillarsFolder and pillarsFolder.ClassName == "Folder" then
				for index = 1, 8 do
					local pillar = pillarsFolder:FindFirstChild(string.format("Pillar_%d", index))
					if pillar and isBasePart(pillar) then
						count += 1
					end
				end
			end
			if count < 8 then
				warnContent(string.format("arena %s has only %d valid Pillar_1..Pillar_8 parts", child.Name, count))
			end
			local cameraPoint = child:FindFirstChild("CameraPoint")
			if not cameraPoint or not isBasePart(cameraPoint) then
				warnContent(string.format("arena %s is missing a CameraPoint BasePart", child.Name))
			end
		end
	end
	if checked == 0 then
		warnContent("Workspace.Arenas contains no Model arenas")
	end
	return checked
end

function ContentValidator.Run(): any
	assert(Config.Scoring.LegendaryMaxShare == nil, "Config.Scoring.LegendaryMaxShare must be removed")
	local maximumRoundScore = Config.Scoring.Valid + Config.Scoring.Legendary + Config.Scoring.Rule
	assert(Config.Scoring.MaxRound == maximumRoundScore, "Config.Scoring.MaxRound does not match the maximum scoring breakdown")

	local expectedMaxScore = Config.Game.TotalRounds * maximumRoundScore
	assert(Config.Game.MaxScore == expectedMaxScore, "Config.Game.MaxScore does not match the configured match score")
	assert(Config.Game.MaxScore == 700, "Config.Game.MaxScore must equal 700")
	assert(Config.Pillars.MaxScore == Config.Game.MaxScore, "Config.Pillars.MaxScore must equal Config.Game.MaxScore")
	assert(Config.Pillars.MaxScore == 700, "Config.Pillars.MaxScore must equal 700")

	local availableHeight = Config.Pillars.MaxHeight - Config.Pillars.BaseHeight
	assert(
		Config.Pillars.StudsPerPoint * Config.Pillars.MaxScore <= availableHeight + tolerance,
		"pillar height scale exceeds the configured maximum height"
	)
	local computedMaxHeight = Config.Pillars.BaseHeight + Config.Pillars.MaxScore * Config.Pillars.StudsPerPoint
	assert(math.abs(computedMaxHeight - 30) <= tolerance, "computed max pillar height must equal 30 studs")
	assert(type(Config.RemoteList) == "table" and #Config.RemoteList == 19, "Config.RemoteList must contain exactly 19 remotes")

	validateCardTags()
	validateRuleSupply()
	local arenaCount = validateArenas()
	print(string.format(
		"%s content validation: %d cards, %d rules, %d arenas; max pillar height %.3f studs",
		displayName,
		#Cards.List,
		#Rules.List,
		arenaCount,
		computedMaxHeight
	))

	return {
		CardCount = #Cards.List,
		RuleCount = #Rules.List,
		ArenaCount = arenaCount,
		ComputedMaxPillarHeight = computedMaxHeight,
	}
end

return ContentValidator
