# FIX 1 and FIX 2 — corrected scripts and wiring

## Wiring notes

- `ServerScriptService.Main` waits only for `ReplicatedStorage.Shared.Remotes`, requires that shared module, calls `Remotes.Init()` before any Services or ServerStorage.Content requires, and immediately prints `Remotes ready (19)`. No remote names, payloads, or APIs changed.
- Main performs every service/content module require through an individual protected `safeRequire` call. A missing service/content folder or failed require is warned and skipped; service initializers also retain their protected calls.
- `ServerStorage.Content.CardsPart1`, `CardsPart2`, and `CardsPart3` remain siblings of `Cards`. `Cards` explicitly waits five seconds for each sibling, logs the requested `Cards: CardsPartN missing` warning for an absent part, substitutes `{}`, and returns the cards that did load. Low total supply warns instead of preventing the module from returning.
- `ContentValidator` and `RoundBuilder` now bound `ServerStorage.Content` and its module waits to five seconds, with readable warnings. `PillarService` already bounded the character-root wait; it now also warns when that timeout expires. No unbounded ServerStorage/Workspace WaitForChild remains in Services.
- UI state names are mapped to the requested frame lists. Existing controllers still call `Show("Lobby")`, `Show("Pad")`, and phase names; `Show` routes those logical state names to `SetState` for compatibility. `Lobby` maps to an empty list and never generates a missing-screen warning.

Static checks passed for bootstrap order, card-part timeout/fallback, service timeout guards, requested UI-state mapping, and whitespace. No Roblox Studio runtime or Luau analyzer was available.

## Complete corrected scripts


### Main
Type: Script
Exact location: `ServerScriptService.Main`

```luau
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local function warnBoot(message: string)
	warn(string.format("Guess The Rule: %s", message))
end

-- Bootstrap remotes before loading any service or server-only content module.
local shared = ReplicatedStorage:WaitForChild("Shared", 10)
if not shared then
	warnBoot("ReplicatedStorage.Shared did not appear within 10 seconds; server startup stopped")
	return
end

local remotesScript = shared:WaitForChild("Remotes", 10)
if not remotesScript or not remotesScript:IsA("ModuleScript") then
	warnBoot("ReplicatedStorage.Shared.Remotes is missing or is not a ModuleScript; server startup stopped")
	return
end

local remotesOk, Remotes = pcall(require, remotesScript)
if not remotesOk or type(Remotes) ~= "table" or type(Remotes.Init) ~= "function" then
	warnBoot(string.format("could not load Remotes: %s", tostring(Remotes)))
	return
end

local remotesInitOk, remotesInitFailure = pcall(Remotes.Init)
if not remotesInitOk then
	warnBoot(string.format("Remotes.Init failed: %s", tostring(remotesInitFailure)))
	return
end
print("Remotes ready (19)")

local configScript = shared:WaitForChild("Config", 10)
if not configScript or not configScript:IsA("ModuleScript") then
	warnBoot("ReplicatedStorage.Shared.Config is missing or is not a ModuleScript; server startup stopped")
	return
end

local configOk, Config = pcall(require, configScript)
if not configOk or type(Config) ~= "table" then
	warnBoot(string.format("could not load Config: %s", tostring(Config)))
	return
end
local displayName = Config.Game.DisplayName

local function warnFailure(label: string, failure: any)
	warn(string.format("%s: %s failed: %s", displayName, label, tostring(failure)))
end

local function safeRequire(parent: Instance?, moduleName: string): any?
	if not parent then
		warnFailure(string.format("loading %s", moduleName), "parent folder is missing")
		return nil
	end

	local moduleScript = parent:FindFirstChild(moduleName)
	if not moduleScript or not moduleScript:IsA("ModuleScript") then
		warnFailure(string.format("loading %s", moduleName), "ModuleScript not found")
		return nil
	end

	local ok, result = pcall(require, moduleScript)
	if not ok then
		warnFailure(string.format("loading %s", moduleName), result)
		return nil
	end
	return result
end

local function safeInit(label: string, callback: any): boolean
	if type(callback) ~= "function" then
		warnFailure(label, "initializer is unavailable")
		return false
	end
	local ok, failure = pcall(callback)
	if not ok then
		warnFailure(label, failure)
		return false
	end
	return true
end

local function isBasePart(instance: Instance): boolean
	return instance:IsA("BasePart")
end

local function getExitCFrame(): CFrame?
	local intermission = Workspace:FindFirstChild("Intermission")
	local exitPoint = if intermission then intermission:FindFirstChild("ExitPoint") else nil
	if exitPoint and isBasePart(exitPoint) then
		return exitPoint.CFrame
	end
	return nil
end

local warnedMissingExit = false
local function placeAtLobby(player: Player, character: Model)
	if player:GetAttribute("InMatch") == true then
		return
	end
	local target = getExitCFrame()
	if target then
		character:PivotTo(target)
	elseif not warnedMissingExit then
		warnedMissingExit = true
		warn(string.format("%s: Workspace.Intermission.ExitPoint is missing; players will use the default spawn", displayName))
	end
end

Players.CharacterAutoLoads = true
local handledPlayers: {[Player]: boolean} = {}
local characterConnections: {[Player]: RBXScriptConnection} = {}
local function handlePlayerAdded(player: Player)
	if handledPlayers[player] then
		return
	end
	handledPlayers[player] = true
	player:SetAttribute("InMatch", false)
	characterConnections[player] = player.CharacterAdded:Connect(function(character)
		placeAtLobby(player, character)
	end)
	if player.Character then
		placeAtLobby(player, player.Character)
	end
end

Players.PlayerAdded:Connect(handlePlayerAdded)
Players.PlayerRemoving:Connect(function(player)
	local connection = characterConnections[player]
	if connection then
		connection:Disconnect()
	end
	characterConnections[player] = nil
	handledPlayers[player] = nil
end)
for _, player in ipairs(Players:GetPlayers()) do
	handlePlayerAdded(player)
end

-- Each require has its own protected boundary. Missing modules are reported without
-- undoing the already-created RemoteFolder or preventing other services from loading.
local servicesFolder = ServerScriptService:FindFirstChild("Services")
local contentFolder = ServerStorage:FindFirstChild("Content")
local ContentValidator = safeRequire(servicesFolder, "ContentValidator")
local ArenaService = safeRequire(servicesFolder, "ArenaService")
local PillarService = safeRequire(servicesFolder, "PillarService")
local MatchService = safeRequire(servicesFolder, "MatchService")
local PadService = safeRequire(servicesFolder, "PadService")
local Cards = safeRequire(contentFolder, "Cards")
local Rules = safeRequire(contentFolder, "Rules")

if ContentValidator and type(ContentValidator.Run) == "function" then
	local ok, failure = pcall(ContentValidator.Run)
	if not ok then
		warn(string.format(
			"!!!!!!!! %s CONTENT VALIDATION ASSERT FAILED; SERVER WILL CONTINUE: %s !!!!!!!!",
			displayName,
			tostring(failure)
		))
	end
else
	warn(string.format("!!!!!!!! %s CONTENT VALIDATOR COULD NOT BE LOADED; SERVER WILL CONTINUE !!!!!!!!", displayName))
end

if ArenaService then
	safeInit("ArenaService.Init", ArenaService.Init)
end

if MatchService then
	safeInit("MatchService.Init", MatchService.Init)
end

if PadService then
	safeInit("PadService.Init", PadService.Init)
end

local function getArenaCounts(): (number, number)
	local arenasFolder = Workspace:FindFirstChild("Arenas")
	if not arenasFolder then
		return 0, 0
	end
	local total = 0
	local valid = 0
	for _, arena in ipairs(arenasFolder:GetChildren()) do
		if arena:IsA("Model") then
			total += 1
			local pillarsFolder = arena:FindFirstChild("Pillars")
			local hasPillars = pillarsFolder ~= nil and pillarsFolder:IsA("Folder")
			if hasPillars then
				for index = 1, 8 do
					local pillar = pillarsFolder:FindFirstChild(string.format("Pillar_%d", index))
					if not pillar or not isBasePart(pillar) then
						hasPillars = false
						break
					end
				end
			end
			local cameraPoint = arena:FindFirstChild("CameraPoint")
			if hasPillars and cameraPoint and isBasePart(cameraPoint) then
				valid += 1
			end
		end
	end
	return total, valid
end

local function getPadCounts(): (number, number)
	local intermission = Workspace:FindFirstChild("Intermission")
	local padsFolder = if intermission then intermission:FindFirstChild("Pads") else nil
	local pvpCount = 0
	local botsCount = 0
	if not padsFolder then
		return pvpCount, botsCount
	end
	for _, pad in ipairs(padsFolder:GetChildren()) do
		if pad:IsA("BasePart") then
			local mode = pad:GetAttribute("Mode")
			if mode == "PvP" then
				pvpCount += 1
			elseif mode == "Bots" then
				botsCount += 1
			end
		end
	end
	return pvpCount, botsCount
end

local function getRemoteCount(): number
	local remoteFolder = ReplicatedStorage:FindFirstChild(Config.RemoteFolderName)
	if not remoteFolder then
		return 0
	end
	local count = 0
	for _, child in ipairs(remoteFolder:GetChildren()) do
		if child:IsA("RemoteEvent") then
			count += 1
		end
	end
	return count
end

local arenaCount, validArenaCount = getArenaCounts()
local pvpPadCount, botPadCount = getPadCounts()
local ruleCount = if Rules and type(Rules.List) == "table" then #Rules.List else 0
local cardCount = if Cards and type(Cards.List) == "table" then #Cards.List else 0
local remoteCount = getRemoteCount()
local pillarConfig = Config.Pillars
local computedMaxHeight = pillarConfig.BaseHeight + pillarConfig.MaxScore * pillarConfig.StudsPerPoint

print(string.format("%s server ready", displayName))
print(string.format(
	"%s startup summary: arenas %d found (%d valid), pads PvP %d / Bots %d, rules %d, cards %d, remotes %d (required 19)",
	displayName,
	arenaCount,
	validArenaCount,
	pvpPadCount,
	botPadCount,
	ruleCount,
	cardCount,
	remoteCount
))
print(string.format(
	"%s pillar scale: BaseHeight=%g, MaxHeight=%g, MaxScore=%g, StudsPerPoint=%.9f, computed max height=%.3f",
	displayName,
	pillarConfig.BaseHeight,
	pillarConfig.MaxHeight,
	pillarConfig.MaxScore,
	pillarConfig.StudsPerPoint,
	computedMaxHeight
))
if remoteCount ~= 19 then
	warn(string.format("%s: startup found %d RemoteEvents; exactly 19 are required", displayName, remoteCount))
end
```


### Cards
Type: ModuleScript
Exact location: `ServerStorage.Content.Cards`

```luau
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
```


### ContentValidator
Type: ModuleScript
Exact location: `ServerScriptService.Services.ContentValidator`

```luau
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local function requireServerContentModule(moduleName: string): any
	local content = ServerStorage:WaitForChild("Content", 5)
	if not content then
		warn(string.format("ContentValidator: ServerStorage.Content missing while loading %s", moduleName))
		error("ServerStorage.Content did not appear within 5 seconds")
	end

	local moduleScript = content:WaitForChild(moduleName, 5)
	if not moduleScript or not moduleScript:IsA("ModuleScript") then
		warn(string.format("ContentValidator: ServerStorage.Content.%s missing or not a ModuleScript", moduleName))
		error(string.format("ServerStorage.Content.%s unavailable after 5 seconds", moduleName))
	end
	return require(moduleScript)
end

local Cards = requireServerContentModule("Cards")
local Rules = requireServerContentModule("Rules")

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
	local supply = Config.Game.RuleSupply
	assert(type(supply) == "table", "Config.Game.RuleSupply must be configured")
	local rulesWithSupply = 0
	local hardMinimumFailures: {string} = {}

	for _, rule in ipairs(Rules.List) do
		if type(rule) ~= "table" or type(rule.id) ~= "string" or type(rule.text) ~= "string" then
			warnContent("found a rule without a usable id or text")
		else
			local excluded = getExcluded(rule)
			local validCount = 0
			local invalidCount = 0
			local validByObscurity = { [1] = 0, [2] = 0, [3] = 0 }
			local knownTag = type(rule.tag) == "string" and rule.tag ~= ""

			if not knownTag and type(rule.test) ~= "function" then
				warnContent(string.format("rule %s needs either a tag or a test function", rule.id))
			end

			for _, card in ipairs(Cards.List) do
				if not excluded[card.id] then
					if matchesRule(rule, card, excluded) then
						validCount += 1
						if validByObscurity[card.obscurity] ~= nil then
							validByObscurity[card.obscurity] += 1
						end
					else
						invalidCount += 1
					end
				end
			end

			local hasSupply = validCount >= supply.MinValidCards
				and invalidCount >= supply.MinInvalidCards
				and validByObscurity[1] >= supply.MinObscurity1ValidCards
				and validByObscurity[2] >= supply.MinObscurity2ValidCards
				and validByObscurity[3] >= supply.MinObscurity3ValidCards
			local hasHardMinimum = validByObscurity[3] >= supply.HardMinObscurity3ValidCards
			local message = string.format(
				"rule %s supply (valid %d/%d, invalid %d/%d, valid obscurity 1/2/3: %d/%d/%d; hard obscurity-3 minimum %d)",
				rule.id,
				validCount,
				supply.MinValidCards,
				invalidCount,
				supply.MinInvalidCards,
				validByObscurity[1],
				validByObscurity[2],
				validByObscurity[3],
				supply.HardMinObscurity3ValidCards
			)
			if not hasSupply then
				warnContent(message)
			else
				rulesWithSupply += 1
			end
			if not hasHardMinimum then
				table.insert(hardMinimumFailures, rule.id)
			end

			if type(rule.decoys) ~= "table" or #rule.decoys ~= Config.Game.RuleOptionCount - 1 then
				warnContent(string.format("rule %s should define exactly %d decoys", rule.id, Config.Game.RuleOptionCount - 1))
			end
			if type(rule.difficulty) ~= "number" or rule.difficulty < 1 or rule.difficulty > 3 then
				warnContent(string.format("rule %s has an invalid difficulty", rule.id))
			end
		end
	end

	assert(#hardMinimumFailures == 0, string.format(
		"rules are below the hard obscurity-3 supply minimum: %s",
		table.concat(hardMinimumFailures, ", ")
	))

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
```


### RoundBuilder
Type: ModuleScript
Exact location: `ServerScriptService.Services.RoundBuilder`

```luau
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
```


### PillarService
Type: ModuleScript
Exact location: `ServerScriptService.Services.PillarService`

```luau
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Util = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Util"))

local PillarService = {}
local displayName = Config.Game.DisplayName
local rootWaitTimeout = 5

type ArenaData = {
	Model: Model,
	Name: string,
	Pillars: {BasePart},
	CameraPoint: BasePart,
	InUse: boolean,
}

type PillarRecord = {
	Part: BasePart,
	BottomY: number,
	X: number,
	Z: number,
	Rotation: CFrame,
	BaseSize: Vector3,
	OriginalColor: Color3,
	OriginalMaterial: Enum.Material,
	NameLabel: TextLabel?,
	ScoreLabel: TextLabel?,
	OriginalNameTextColor: Color3?,
	OriginalScoreTextColor: Color3?,
}

type ParticipantState = {
	State: any,
	Participant: any,
	Pillar: PillarRecord,
	Left: boolean,
	CharacterAddedConnection: RBXScriptConnection?,
	AnimationConnection: RBXScriptConnection?,
	WaitThread: thread?,
}

type ArenaState = {
	Arena: ArenaData,
	Pillars: {PillarRecord},
	Entries: {ParticipantState},
	ByParticipant: {[any]: ParticipantState},
	Connections: {RBXScriptConnection},
	AnchoredRoots: {[BasePart]: boolean},
	HighlightEmitters: {[ParticleEmitter]: boolean},
	HighlightTask: thread?,
	HighlightToken: number,
	Cleaned: boolean,
}

local stateByModel: {[Model]: ArenaState} = {}
local stateByParticipant: {[any]: ParticipantState} = {}

local function warnPillar(message: string)
	warn(string.format("%s: %s", displayName, message))
end

local function getLabels(pillar: BasePart): (TextLabel?, TextLabel?)
	local nameTag = pillar:FindFirstChild("NameTag")
	if not nameTag or not nameTag:IsA("BillboardGui") then
		return nil, nil
	end

	local nameLabel = nameTag:FindFirstChild("NameLabel", true)
	local scoreLabel = nameTag:FindFirstChild("ScoreLabel", true)
	local nameTextLabel: TextLabel? = nil
	local scoreTextLabel: TextLabel? = nil
	if nameLabel and nameLabel:IsA("TextLabel") then
		nameTextLabel = nameLabel
	end
	if scoreLabel and scoreLabel:IsA("TextLabel") then
		scoreTextLabel = scoreLabel
	end
	return nameTextLabel, scoreTextLabel
end

local function makePillarRecord(pillar: BasePart): PillarRecord
	local nameLabel, scoreLabel = getLabels(pillar)
	if not nameLabel or not scoreLabel then
		warnPillar(string.format("pillar %s is missing NameTag.NameLabel or NameTag.ScoreLabel", pillar:GetFullName()))
	end
	return {
		Part = pillar,
		BottomY = pillar.Position.Y - pillar.Size.Y / 2,
		X = pillar.Position.X,
		Z = pillar.Position.Z,
		Rotation = pillar.CFrame.Rotation,
		BaseSize = pillar.Size,
		OriginalColor = pillar.Color,
		OriginalMaterial = pillar.Material,
		NameLabel = nameLabel,
		ScoreLabel = scoreLabel,
		OriginalNameTextColor = if nameLabel then nameLabel.TextColor3 else nil,
		OriginalScoreTextColor = if scoreLabel then scoreLabel.TextColor3 else nil,
	}
end

local function setPillarHeight(record: PillarRecord, height: number)
	local pillar = record.Part
	if not pillar.Parent then
		return
	end

	pillar.Size = Vector3.new(record.BaseSize.X, height, record.BaseSize.Z)
	pillar.CFrame = CFrame.new(record.X, record.BottomY + height / 2, record.Z) * record.Rotation
end

local function setLabels(record: PillarRecord, name: string, score: string)
	if record.NameLabel and record.NameLabel.Parent then
		record.NameLabel.Text = name
	end
	if record.ScoreLabel and record.ScoreLabel.Parent then
		record.ScoreLabel.Text = score
	end
end

local function cancelThread(threadToCancel: thread?)
	if threadToCancel then
		pcall(task.cancel, threadToCancel)
	end
end

local function disconnectAnimation(entry: ParticipantState)
	if entry.AnimationConnection then
		entry.AnimationConnection:Disconnect()
		entry.AnimationConnection = nil
	end
end

local function getParticipantModel(participant: any): Model?
	local player = participant.Player
	if typeof(player) == "Instance" and player.ClassName == "Player" then
		return (player :: Player).Character
	end

	local model = participant.Model
	if typeof(model) == "Instance" and model.ClassName == "Model" then
		return model :: Model
	end
	return nil
end

local function placeCharacter(entry: ParticipantState, suppliedModel: Model?)
	local state = entry.State :: ArenaState
	if state.Cleaned or entry.Left or not entry.Pillar.Part.Parent then
		return
	end

	local model = suppliedModel or getParticipantModel(entry.Participant)
	if not model or not model.Parent then
		return
	end

	local root = model:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		if entry.WaitThread then
			return
		end

		entry.WaitThread = task.spawn(function()
			local waitedRoot = model:WaitForChild("HumanoidRootPart", rootWaitTimeout)
			entry.WaitThread = nil
			if state.Cleaned or entry.Left or not model.Parent then
				return
			end
			if waitedRoot and waitedRoot:IsA("BasePart") then
				placeCharacter(entry, model)
			else
				warnPillar(string.format(
					"participant %s character did not receive HumanoidRootPart within %d seconds",
					tostring(entry.Participant.Name or "unknown"),
					rootWaitTimeout
				))
			end
		end)
		return
	end

	local rootPart = root :: BasePart
	if state.AnchoredRoots[rootPart] == nil then
		state.AnchoredRoots[rootPart] = rootPart.Anchored
	end
	rootPart.Anchored = true

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local hipHeight = if humanoid then humanoid.HipHeight else 0
	local heightOffset = hipHeight + rootPart.Size.Y / 2
	local pillarTop = entry.Pillar.BottomY + entry.Pillar.Part.Size.Y
	local position = Vector3.new(entry.Pillar.X, pillarTop + heightOffset, entry.Pillar.Z)
	local cameraPosition = state.Arena.CameraPoint.Position
	local lookAt = Vector3.new(cameraPosition.X, position.Y, cameraPosition.Z)
	if (lookAt - position).Magnitude < 0.001 then
		lookAt = position + Vector3.new(0, 0, -1)
	end

	local targetRootCFrame = CFrame.lookAt(position, lookAt)
	local pivotToRoot = model:GetPivot():ToObjectSpace(rootPart.CFrame)
	model:PivotTo(targetRootCFrame * pivotToRoot:Inverse())
	entry.Participant.Model = model
end

local function addParticipantEntry(state: ArenaState, participant: any, record: PillarRecord)
	local entry: ParticipantState = {
		State = state,
		Participant = participant,
		Pillar = record,
		Left = false,
		CharacterAddedConnection = nil,
		AnimationConnection = nil,
		WaitThread = nil,
	}

	table.insert(state.Entries, entry)
	state.ByParticipant[participant] = entry
	stateByParticipant[participant] = entry
	participant.PillarIndex = table.find(state.Pillars, record)
	setLabels(record, tostring(participant.Name or ""), "0")

	local player = participant.Player
	if typeof(player) == "Instance" and player.ClassName == "Player" then
		local typedPlayer = player :: Player
		entry.CharacterAddedConnection = typedPlayer.CharacterAdded:Connect(function(character)
			if state.Cleaned or entry.Left then
				return
			end
			cancelThread(entry.WaitThread)
			entry.WaitThread = nil
			placeCharacter(entry, character)
		end)
	end

	placeCharacter(entry, getParticipantModel(participant))
end

local function restoreHighlight(state: ArenaState)
	for _, record in ipairs(state.Pillars) do
		if record.Part.Parent then
			record.Part.Color = record.OriginalColor
			record.Part.Material = record.OriginalMaterial
		end
	end
	for emitter, wasEnabled in pairs(state.HighlightEmitters) do
		if emitter.Parent then
			emitter.Enabled = wasEnabled
		end
	end
	table.clear(state.HighlightEmitters)
end

local function cancelHighlightTask(state: ArenaState)
	cancelThread(state.HighlightTask)
	state.HighlightTask = nil
	state.HighlightToken += 1
end

local function cleanupArenaState(state: ArenaState)
	if state.Cleaned then
		return
	end
	state.Cleaned = true
	cancelHighlightTask(state)
	restoreHighlight(state)

	for _, connection in ipairs(state.Connections) do
		connection:Disconnect()
	end
	table.clear(state.Connections)

	for _, entry in ipairs(state.Entries) do
		disconnectAnimation(entry)
		if entry.CharacterAddedConnection then
			entry.CharacterAddedConnection:Disconnect()
			entry.CharacterAddedConnection = nil
		end
		cancelThread(entry.WaitThread)
		entry.WaitThread = nil
		if stateByParticipant[entry.Participant] == entry then
			stateByParticipant[entry.Participant] = nil
		end
		entry.Participant.PillarIndex = nil
	end

	for root, wasAnchored in pairs(state.AnchoredRoots) do
		if root.Parent then
			root.Anchored = wasAnchored
		end
	end
	table.clear(state.AnchoredRoots)

	for _, record in ipairs(state.Pillars) do
		if record.Part.Parent then
			setPillarHeight(record, Config.Pillars.BaseHeight)
			setLabels(record, "", "0")
		end
		if record.NameLabel and record.NameLabel.Parent and record.OriginalNameTextColor then
			record.NameLabel.TextColor3 = record.OriginalNameTextColor
		end
		if record.ScoreLabel and record.ScoreLabel.Parent and record.OriginalScoreTextColor then
			record.ScoreLabel.TextColor3 = record.OriginalScoreTextColor
		end
	end

	stateByModel[state.Arena.Model] = nil
end

function PillarService.Setup(arena: ArenaData, participants: {any})
	local existingState = stateByModel[arena.Model]
	if existingState then
		cleanupArenaState(existingState)
	end

	local state: ArenaState = {
		Arena = arena,
		Pillars = {},
		Entries = {},
		ByParticipant = {},
		Connections = {},
		AnchoredRoots = {},
		HighlightEmitters = {},
		HighlightTask = nil,
		HighlightToken = 0,
		Cleaned = false,
	}

	for _, pillar in ipairs(arena.Pillars) do
		if pillar and pillar:IsA("BasePart") then
			pillar.Anchored = true
			local record = makePillarRecord(pillar)
			table.insert(state.Pillars, record)
			setPillarHeight(record, Config.Pillars.BaseHeight)
			setLabels(record, "", "0")
		end
	end

	stateByModel[arena.Model] = state
	if #participants > #state.Pillars then
		warnPillar(string.format(
			"arena %s has %d pillars but received %d participants; extra participants will not be assigned",
			tostring(arena.Name),
			#state.Pillars,
			#participants
		))
	end

	for index, participant in ipairs(participants) do
		local record = state.Pillars[index]
		if not record then
			break
		end
		addParticipantEntry(state, participant, record)
	end
end

function PillarService.PlaceCharacter(participant: any)
	local entry = stateByParticipant[participant]
	if entry then
		placeCharacter(entry, nil)
	end
end

--[[
Absolute height examples using the configured scale:
0 points = 4 studs, 100 points ≈ 7.714 studs, and 700 points = 30 studs.
]]
function PillarService.SetScore(participant: any, score: number, animate: boolean)
	local entry = stateByParticipant[participant]
	if not entry or entry.Left or entry.Pillar.Part.Parent == nil then
		return
	end

	local safeScore = Util.clamp(score, 0, Config.Pillars.MaxScore)
	local targetHeight = Util.clamp(
		Config.Pillars.BaseHeight + safeScore * Config.Pillars.StudsPerPoint,
		Config.Pillars.BaseHeight,
		Config.Pillars.MaxHeight
	)
	setLabels(entry.Pillar, tostring(participant.Name or ""), tostring(math.floor(safeScore)))
	disconnectAnimation(entry)

	local startHeight = entry.Pillar.Part.Size.Y
	local duration = math.max(0, Config.Pillars.GrowTime)
	if not animate or duration == 0 or math.abs(targetHeight - startHeight) < 0.001 then
		setPillarHeight(entry.Pillar, targetHeight)
		PillarService.PlaceCharacter(participant)
		return
	end

	local elapsed = 0
	entry.AnimationConnection = RunService.Heartbeat:Connect(function(deltaTime)
		local state = entry.State :: ArenaState
		if state.Cleaned or entry.Left or not entry.Pillar.Part.Parent then
			disconnectAnimation(entry)
			return
		end

		elapsed += deltaTime
		local rawAlpha = math.clamp(elapsed / duration, 0, 1)
		local easedAlpha = TweenService:GetValue(rawAlpha, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local currentHeight = startHeight + (targetHeight - startHeight) * easedAlpha
		setPillarHeight(entry.Pillar, currentHeight)
		PillarService.PlaceCharacter(participant)

		if rawAlpha >= 1 then
			setPillarHeight(entry.Pillar, targetHeight)
			disconnectAnimation(entry)
			PillarService.PlaceCharacter(participant)
		end
	end)
end

function PillarService.MarkLeft(participant: any)
	local entry = stateByParticipant[participant]
	if not entry then
		return
	end

	entry.Left = true
	disconnectAnimation(entry)
	cancelThread(entry.WaitThread)
	entry.WaitThread = nil
	if entry.CharacterAddedConnection then
		entry.CharacterAddedConnection:Disconnect()
		entry.CharacterAddedConnection = nil
	end

	local grey = Config.Pillars.LeftNameTagColor
	if entry.Pillar.NameLabel and entry.Pillar.NameLabel.Parent then
		entry.Pillar.NameLabel.TextColor3 = grey
	end
	if entry.Pillar.ScoreLabel and entry.Pillar.ScoreLabel.Parent then
		entry.Pillar.ScoreLabel.TextColor3 = grey
	end
	local model = getParticipantModel(participant)
	local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		root.Anchored = false
	end
end

function PillarService.HighlightWinners(participants: {any})
	local highestScore: number? = nil
	for _, participant in ipairs(participants) do
		local entry = stateByParticipant[participant]
		local score = if type(participant.Score) == "number" then participant.Score else 0
		if entry and not entry.Left and (highestScore == nil or score > highestScore) then
			highestScore = score
		end
	end
	if highestScore == nil then
		return
	end

	local states: {[Model]: ArenaState} = {}
	for _, participant in ipairs(participants) do
		local score = if type(participant.Score) == "number" then participant.Score else 0
		local entry = stateByParticipant[participant]
		if score == highestScore and entry and not entry.Left then
			local state = entry.State :: ArenaState
			if not state.Cleaned then
				states[state.Arena.Model] = state
			end
		end
	end

	for _, state in pairs(states) do
		cancelHighlightTask(state)
		restoreHighlight(state)
		for _, participant in ipairs(participants) do
			local score = if type(participant.Score) == "number" then participant.Score else 0
			local entry = stateByParticipant[participant]
			if score == highestScore and entry and not entry.Left and entry.State == state and entry.Pillar.Part.Parent then
				entry.Pillar.Part.Material = Enum.Material.Neon
				entry.Pillar.Part.Color = Config.Pillars.WinnerColor
				for _, descendant in ipairs(entry.Pillar.Part:GetDescendants()) do
					if descendant:IsA("ParticleEmitter") then
						state.HighlightEmitters[descendant] = descendant.Enabled
						descendant.Enabled = true
					end
				end
			end
		end

		local token = state.HighlightToken
		state.HighlightTask = task.delay(Config.Pillars.HighlightDuration, function()
			if state.Cleaned or state.HighlightToken ~= token then
				return
			end
			state.HighlightTask = nil
			restoreHighlight(state)
		end)
	end
end

function PillarService.Cleanup(arena: ArenaData, _participants: {any})
	local state = stateByModel[arena.Model]
	if state then
		cleanupArenaState(state)
		return
	end

	for _, pillar in ipairs(arena.Pillars or {}) do
		if pillar and pillar:IsA("BasePart") then
			local bottomY = pillar.Position.Y - pillar.Size.Y / 2
			local rotation = pillar.CFrame.Rotation
			pillar.Anchored = true
			pillar.Size = Vector3.new(pillar.Size.X, Config.Pillars.BaseHeight, pillar.Size.Z)
			pillar.CFrame = CFrame.new(pillar.Position.X, bottomY + Config.Pillars.BaseHeight / 2, pillar.Position.Z) * rotation
			local nameLabel, scoreLabel = getLabels(pillar)
			if nameLabel then
				nameLabel.Text = ""
			end
			if scoreLabel then
				scoreLabel.Text = "0"
			end
		end
	end

	for _, participant in ipairs(_participants) do
		local model = getParticipantModel(participant)
		local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then
			root.Anchored = false
		end
		participant.PillarIndex = nil
		stateByParticipant[participant] = nil
	end
end

return PillarService
```


### UIController
Type: ModuleScript
Exact location: `StarterPlayer.StarterPlayerScripts.Controllers.UIController`

```luau
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local UIController = {}

local gui: ScreenGui? = nil
local soundController: any = nil
local screenState = "Lobby"
local timerToken = 0
local toastToken = 0
local toastTween: Tween? = nil
local localParticipantId: string? = nil

local stateFrames: {[string]: {string}} = {
	Lobby = {},
	Pad = { "PadHUD" },
	BotSetup = { "BotSetup" },
	Intro = { "MatchHUD", "RoundScreen" },
	Pick = { "MatchHUD", "RoundScreen" },
	Rule = { "MatchHUD", "RulePanel" },
	Reveal = { "MatchHUD", "RevealScreen" },
	Podium = { "PodiumScreen" },
}

local managedFrameNames: {[string]: boolean} = {}
for _, names in pairs(stateFrames) do
	for _, name in ipairs(names) do
		managedFrameNames[name] = true
	end
end

local function allDescendants(root: Instance): {Instance}
	local result = root:GetDescendants()
	table.insert(result, 1, root)
	return result
end

local function findNamed(root: Instance?, names: {string}): Instance?
	if not root then
		return nil
	end
	for _, name in ipairs(names) do
		local found = root:FindFirstChild(name, true)
		if found then
			return found
		end
	end
	return nil
end

local function findFrame(name: string): GuiObject?
	local object = gui and gui:FindFirstChild(name, true)
	if object and object:IsA("GuiObject") then
		return object
	end
	return nil
end

local function hideEverything()
	if not gui then
		return
	end

	for _, child in ipairs(gui:GetChildren()) do
		if child:IsA("GuiObject") then
			child.Visible = false
		end
	end
	for frameName in pairs(managedFrameNames) do
		local frame = findFrame(frameName)
		if frame then
			frame.Visible = false
		end
	end
end

local function findTextObject(names: {string}): Instance?
	return findNamed(gui, names)
end

local function setText(names: {string}, text: string)
	local object = findTextObject(names)
	if object and (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then
		object.Text = text
	end
end

local function playSound(name: string)
	if soundController and type(soundController.Play) == "function" then
		soundController.Play(name)
	end
end

function UIController.SetState(name: string): boolean
	if not gui then
		return false
	end

	local frames = stateFrames[name]
	if not frames then
		warn(string.format("%s: unknown UI state %s", Config.Game.DisplayName, name))
		return false
	end

	hideEverything()
	gui.Enabled = true
	for _, frameName in ipairs(frames) do
		local frame = findFrame(frameName)
		if frame then
			frame.Visible = true
		else
			warn(string.format("%s: required UI frame %s is missing", Config.Game.DisplayName, frameName))
		end
	end
	screenState = name
	return true
end

function UIController.HideAll()
	UIController.SetState("Lobby")
end

function UIController.Hide(name: string)
	if stateFrames[name] then
		if screenState == name then
			UIController.SetState("Lobby")
		end
		return
	end

	local frame = findFrame(name)
	if frame then
		frame.Visible = false
	end
	if screenState == name then
		screenState = "Lobby"
	end
end

function UIController.Show(name: string)
	if not gui then
		return
	end

	-- Existing controllers pass logical state names. Route those to SetState;
	-- real frame names are handled separately and never turn Lobby into a screen.
	if stateFrames[name] then
		UIController.SetState(name)
		return
	end

	hideEverything()
	local frame = findFrame(name)
	if not frame then
		warn(string.format("%s: required UI frame %s is missing", Config.Game.DisplayName, name))
		return
	end
	frame.Visible = true
	gui.Enabled = true
	screenState = name
end

function UIController.StartTimer(endsAt: number)
	timerToken += 1
	local thisToken = timerToken
	local labelNames = { "MatchTimer", "TimerLabel", "CountdownLabel" }
	local label = findTextObject(labelNames)
	if label and label:IsA("GuiObject") then
		label.Visible = true
	end
	task.spawn(function()
		while thisToken == timerToken do
			local remaining = math.max(0, endsAt - workspace:GetServerTimeNow())
			setText(labelNames, tostring(math.ceil(remaining)))
			if remaining <= 0 then
				break
			end
			task.wait(math.min(0.1, remaining))
		end
	end)
end

function UIController.Toast(text: string)
	if type(text) ~= "string" then
		return
	end
	toastToken += 1
	local thisToken = toastToken
	if toastTween then
		toastTween:Cancel()
		toastTween = nil
	end
	local label = findTextObject({ "ToastLabel", "ToastText", "Toast" })
	if not label or not label:IsA("TextLabel") then
		return
	end
	label.Text = text
	label.Visible = true
	label.TextTransparency = 1
	label.BackgroundTransparency = 1
	toastTween = TweenService:Create(label, TweenInfo.new(0.25), {
		TextTransparency = 0,
		BackgroundTransparency = 0.2,
	})
	toastTween:Play()
	task.delay(3, function()
		if thisToken ~= toastToken or not label.Parent then
			return
		end
		toastTween = TweenService:Create(label, TweenInfo.new(0.35), {
			TextTransparency = 1,
			BackgroundTransparency = 1,
		})
		toastTween:Play()
		toastTween.Completed:Once(function()
			if thisToken == toastToken and label.Parent then
				label.Visible = false
			end
		end)
	end)
end

function UIController.SetDependencies(_cardViewModule: any, soundControllerModule: any)
	soundController = soundControllerModule
end

function UIController.Init(screenGui: ScreenGui)
	gui = screenGui
	gui.Enabled = true
	UIController.SetState("Lobby")
	setText({ "BrandLabel" }, Config.Game.DisplayName)
	for _, object in ipairs(allDescendants(gui)) do
		if object:IsA("TextLabel") and object.Name == "BrandLabel" then
			object.Text = Config.Game.DisplayName
		end
	end
end

function UIController.OnMatchStarted(payload: {[string]: any})
	if type(payload) ~= "table" then
		return
	end
	localParticipantId = if type(payload.you) == "string" then payload.you else nil
	UIController.SetState("Intro")
	setText({ "MatchTitle", "ArenaLabel" }, string.format("%s — %s", Config.Game.DisplayName, tostring(payload.arenaName or "")))
	playSound("Click")
end

function UIController.OnRoundReveal(payload: {[string]: any})
	if type(payload) ~= "table" then
		return
	end
	UIController.SetState("Reveal")
	if type(payload.endsAt) == "number" then
		UIController.StartTimer(payload.endsAt)
	end
end

function UIController.OnScoreUpdate(payload: {[string]: any})
	if type(payload) ~= "table" or type(payload.standings) ~= "table" then
		return
	end
	for _, entry in ipairs(payload.standings) do
		if entry.id == localParticipantId then
			setText({ "TotalScoreLabel", "PlayerTotalScore" }, string.format("Total: %d", tonumber(entry.score) or 0))
			break
		end
	end
end

function UIController.OnPodiumShow(payload: {[string]: any})
	if type(payload) == "table" then
		UIController.SetState("Podium")
	end
end

function UIController.OnMatchEnded(_payload: any?)
	timerToken += 1
	localParticipantId = nil
	UIController.SetState("Lobby")
end

function UIController.OnNotify(payload: {[string]: any})
	if type(payload) == "table" and type(payload.text) == "string" then
		UIController.Toast(payload.text)
	end
end

return UIController
```
