-- SCRIPT NAME: BotService
-- SCRIPT TYPE: ModuleScript
-- EXACT LOCATION: ServerScriptService.Services.BotService
--!strict

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))

export type BotProfile = {
	validAccuracy: number,
	ruleAccuracy: number,
	obscurityLove: number,
}

export type BotParticipant = {
	Id: string,
	Name: string,
	IsBot: boolean,
	Model: Model,
	Score: number,
	PillarIndex: number?,
	Profile: BotProfile,
}

local BotService = {}
local displayName = Config.Game.DisplayName

local function getConfiguredRange(range: any, key: string): (number, number)
	if type(range) ~= "table"
		or type(range[1]) ~= "number"
		or type(range[2]) ~= "number"
		or range[1] ~= range[1]
		or range[2] ~= range[2]
		or math.abs(range[1]) == math.huge
		or math.abs(range[2]) == math.huge
		or range[1] > range[2]
	then
		error(string.format("%s has an invalid Config.Bots.%s range", displayName, key))
	end
	return range[1], range[2]
end

local function randomInRange(range: any, key: string): number
	local minimum, maximum = getConfiguredRange(range, key)
	return minimum + math.random() * (maximum - minimum)
end

local function getUniqueNames(count: number): {string}
	local uniqueNames: {string} = {}
	local seen: {[string]: boolean} = {}
	for _, rawName in ipairs(Config.Bots.Names) do
		if type(rawName) == "string" then
			local name = string.gsub(rawName, "^%s*(.-)%s*$", "%1")
			if name ~= "" and not seen[name] then
				seen[name] = true
				table.insert(uniqueNames, name)
			end
		end
	end

	if #uniqueNames < count then
		error(string.format(
			"%s requires at least %d unique non-empty names in Config.Bots.Names; found %d",
			displayName,
			count,
			#uniqueNames
		))
	end

	for index = #uniqueNames, 2, -1 do
		local swapIndex = math.random(1, index)
		uniqueNames[index], uniqueNames[swapIndex] = uniqueNames[swapIndex], uniqueNames[index]
	end

	local chosen: {string} = {}
	for index = 1, count do
		chosen[index] = uniqueNames[index]
	end
	return chosen
end

local function getBotRig(): Model
	local assets = ServerStorage:FindFirstChild("Assets")
	local rig = if assets then assets:FindFirstChild("BotRig") else nil
	if not rig or rig.ClassName ~= "Model" then
		error(string.format("%s requires ServerStorage.Assets.BotRig to be a Model", displayName))
	end

	local model = rig :: Model
	local root = model:FindFirstChild("HumanoidRootPart")
	if not model:FindFirstChildOfClass("Humanoid") or not root or root.ClassName ~= "Part" and root.ClassName ~= "MeshPart" then
		error(string.format("%s requires BotRig to contain a Humanoid and HumanoidRootPart", displayName))
	end
	return model
end

local function getRandomUserId(): number?
	local configuredIds = Config.Bots.UserIds
	if type(configuredIds) ~= "table" then
		return nil
	end

	local validIds: {number} = {}
	for _, userId in ipairs(configuredIds) do
		if type(userId) == "number" and userId > 0 and userId % 1 == 0 then
			table.insert(validIds, userId)
		end
	end
	if #validIds == 0 then
		return nil
	end
	return validIds[math.random(1, #validIds)]
end

local function applyOptionalAppearance(model: Model)
	local userId = getRandomUserId()
	if not userId then
		return
	end

	local ok, description = pcall(function()
		return Players:GetHumanoidDescriptionFromUserId(userId :: number)
	end)
	if not ok or not description then
		return
	end

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		(description :: HumanoidDescription):Destroy()
		return
	end

	pcall(function()
		humanoid:ApplyDescriptionAsync(description :: HumanoidDescription)
	end);
	(description :: HumanoidDescription):Destroy()
end

local function makeProfile(): BotProfile
	return {
		validAccuracy = randomInRange(Config.Bots.ValidAccuracy, "ValidAccuracy"),
		ruleAccuracy = randomInRange(Config.Bots.RuleAccuracy, "RuleAccuracy"),
		obscurityLove = randomInRange(Config.Bots.ObscurityLove, "ObscurityLove"),
	}
end

local function randomDelay(range: any, key: string): number
	return randomInRange(range, key)
end

local function chooseRandom<T>(items: {T}): T
	if #items == 0 then
		error(string.format("%s cannot choose from an empty bot decision set", displayName))
	end
	return items[math.random(1, #items)]
end

local function chooseWeightedCard(cards: {any}, bot: BotParticipant): any
	local totalWeight = 0
	local weights: {number} = {}
	for index, card in ipairs(cards) do
		local cardData = card.data
		local obscurity = if type(cardData) == "table" and type(cardData.obscurity) == "number"
			then cardData.obscurity
			else 1
		local weight = if obscurity == 1 then 1 else if obscurity == 2 then 0.5 else if obscurity == 3 then bot.Profile.obscurityLove else 1
			weights[index] = weight
			totalWeight += weight
	end

	if totalWeight <= 0 then
		return chooseRandom(cards)
	end

	local threshold = math.random() * totalWeight
	local cumulativeWeight = 0
	for index, candidate in ipairs(cards) do
		cumulativeWeight += weights[index]
		if threshold <= cumulativeWeight then
			return candidate
		end
	end
	return cards[#cards]
end

function BotService.CreateBots(count: number, arena: any): {BotParticipant}
	if count < Config.Bots.MinBots or count > Config.Bots.MaxBots or count % 1 ~= 0 then
		error(string.format("%s received an out-of-range bot count", displayName))
	end
	if type(arena) ~= "table"
		or typeof(arena.Model) ~= "Instance"
		or arena.Model.ClassName ~= "Model"
	then
		error(string.format("%s received invalid arena data for bot creation", displayName))
	end
	local arenaModel = arena.Model :: Model

	local rig = getBotRig()
	local names = getUniqueNames(count)
	local bots: {BotParticipant} = {}
	local createdModels: {Model} = {}

	local ok, failure = pcall(function()
		for index = 1, count do
			local model = rig:Clone()
			if not model then
				error("BotRig could not be cloned")
			end
			table.insert(createdModels, model)
			model.Name = names[index]
			local humanoid = model:FindFirstChildOfClass("Humanoid")
			if humanoid then
				humanoid.DisplayName = names[index]
			end
			applyOptionalAppearance(model)
			model.Parent = arenaModel

			local participant: BotParticipant = {
				Id = string.format("B%d", index),
				Name = names[index],
				IsBot = true,
				Model = model,
				Score = 0,
				PillarIndex = nil,
				Profile = makeProfile(),
			}
			table.insert(bots, participant)
		end
	end)

	if not ok then
		for _, model in ipairs(createdModels) do
			model:Destroy()
		end
		error(string.format("%s could not create bots: %s", displayName, tostring(failure)), 2)
	end

	return bots
end

function BotService.PlanPick(bot: BotParticipant, round: any): (string, number)
	local gridCards: {any} = {}
	local validCards: {any} = {}
	local invalidCards: {any} = {}

	for _, cardDTO in ipairs(round.grid) do
		if type(cardDTO) == "table" and type(cardDTO.id) == "string" then
			local card = {
				id = cardDTO.id,
				data = round.cardsById[cardDTO.id],
			}
			table.insert(gridCards, card)
			if round.validSet[cardDTO.id] == true then
				table.insert(validCards, card)
			else
				table.insert(invalidCards, card)
			end
		end
	end

	local shouldPickValid = math.random() < math.clamp(bot.Profile.validAccuracy, 0, 1)
	local candidates = if shouldPickValid then validCards else invalidCards
	if #candidates == 0 then
		candidates = if shouldPickValid then invalidCards else validCards
	end
	if #candidates == 0 then
		candidates = gridCards
	end

	local selected = if shouldPickValid and #validCards > 0
		then chooseWeightedCard(validCards, bot)
		else chooseRandom(candidates)
	return selected.id, randomDelay(Config.Bots.PickDelay, "PickDelay")
end

function BotService.PlanRule(bot: BotParticipant, round: any, pickWasValid: boolean): (string, number)
	local options = round.options
	local correctId = round.correctOptionId
	local correctPresent = false
	local wrongOptions: {any} = {}
	for _, option in ipairs(options) do
		if type(option) == "table" and type(option.id) == "string" then
			if option.id == correctId then
				correctPresent = true
			else
				table.insert(wrongOptions, option)
			end
		end
	end
	if not correctPresent or type(correctId) ~= "string" then
		error(string.format("%s received a round without its correct rule option", displayName))
	end

	local accuracy = math.clamp(bot.Profile.ruleAccuracy + (if pickWasValid then 0.15 else 0), 0, 1)
	local optionId = if #wrongOptions > 0 and math.random() >= accuracy
		then chooseRandom(wrongOptions).id
		else correctId
	return optionId, randomDelay(Config.Bots.RuleDelay, "RuleDelay")
end

function BotService.Destroy(bots: {BotParticipant})
	for _, bot in ipairs(bots) do
		if bot.Model then
			bot.Model:Destroy()
		end
	end
end

return BotService
