-- SCRIPT NAME: RevealUI
-- SCRIPT TYPE: ModuleScript
-- EXACT LOCATION: StarterPlayer.StarterPlayerScripts.Controllers.RevealUI

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local RevealUI = {}

local gui: ScreenGui? = nil
local uiController: any = nil
local soundController: any = nil
local remotes: {[string]: RemoteEvent} = {}
local connections: {RBXScriptConnection} = {}
local resultRows: {GuiObject} = {}
local animationToken = 0
local revealToken = 0
local skipSent = false
local localParticipantId: string? = nil
local currentIsPractice = false

local STAGE_DELAY = 0.8

local function findNamed(root: Instance?, names: {string}): Instance?
	if not root then
		return nil
	end
	for _, name in ipairs(names) do
		local object = root:FindFirstChild(name, true)
		if object then
			return object
		end
	end
	return nil
end

local function findRevealElement(names: {string}): Instance?
	local revealScreen = findNamed(gui, { "RevealScreen" })
	if revealScreen then
		local element = findNamed(revealScreen, names)
		if element then
			return element
		end
	end
	return findNamed(gui, names)
end

local function setText(names: {string}, text: string)
	local object = findRevealElement(names)
	if object and (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then
		object.Text = text
	end
end

local function setVisible(names: {string}, visible: boolean)
	local object = if table.find(names, "RevealScreen") then findNamed(gui, names) else findRevealElement(names)
	if object and object:IsA("GuiObject") then
		object.Visible = visible
	end
end

local function playSound(name: string)
	if soundController and type(soundController.Play) == "function" then
		soundController.Play(name)
	end
end

local function setBadge(names: {string}, text: string, visible: boolean, color: Color3?)
	local badge = findRevealElement(names)
	if not badge or not badge:IsA("GuiObject") then
		return
	end
	badge.Visible = visible
	if badge:IsA("TextLabel") or badge:IsA("TextButton") then
		badge.Text = text
		if color then
			badge.TextColor3 = color
		end
		return
	end
	local label = badge:FindFirstChildWhichIsA("TextLabel", true)
	if label then
		label.Text = text
		if color then
			label.TextColor3 = color
		end
	end
end

local function rarityBonus(rarity: string): number
	if rarity == Config.Rarity.Uncommon then
		return Config.Scoring.Uncommon
	elseif rarity == Config.Rarity.Rare then
		return Config.Scoring.Rare
	elseif rarity == Config.Rarity.Legendary then
		return Config.Scoring.Legendary
	end
	return 0
end

local function resultBreakdown(result: {[string]: any})
	local valid = result.valid == true
	local rarity = if type(result.rarity) == "string" then result.rarity else Config.Rarity.None
	local validPoints = if valid then Config.Scoring.Valid else 0
	local rarityPoints = if valid then rarityBonus(rarity) else 0
	local rulePoints = if result.ruleCorrect == true then Config.Scoring.Rule else 0
	return valid, rarity, validPoints, rarityPoints, rulePoints, validPoints + rarityPoints + rulePoints
end

local function setRarityBadge(badge: Instance?, rarity: string, valid: boolean)
	if not badge or not badge:IsA("GuiObject") then
		return
	end
	if not valid or rarity == Config.Rarity.None then
		badge.Visible = false
		if badge:IsA("TextLabel") or badge:IsA("TextButton") then
			badge.TextTransparency = 0.5
		end
		return
	end
	if badge:IsA("TextLabel") or badge:IsA("TextButton") then
		badge.TextTransparency = 0
	end
	local rarityText = rarity
	if rarity == Config.Rarity.Uncommon then
		rarityText = string.format("UNCOMMON +%d", Config.Scoring.Uncommon)
	elseif rarity == Config.Rarity.Rare then
		rarityText = string.format("RARE +%d", Config.Scoring.Rare)
	elseif rarity == Config.Rarity.Legendary then
		rarityText = string.format("✨ LEGENDARY +%d ✨", Config.Scoring.Legendary)
	end
	badge.Visible = true
	if badge:IsA("TextLabel") or badge:IsA("TextButton") then
		badge.Text = rarityText
		if rarity == Config.Rarity.Legendary then
			badge.TextColor3 = Color3.fromRGB(255, 215, 0)
		end
	else
		local label = badge:FindFirstChildWhichIsA("TextLabel", true)
		if label then
			label.Text = rarityText
			if rarity == Config.Rarity.Legendary then
				label.TextColor3 = Color3.fromRGB(255, 215, 0)
			end
		end
	end
end

local function clearResultRows()
	for _, row in ipairs(resultRows) do
		if row.Parent then
			row:Destroy()
		end
	end
	table.clear(resultRows)
end

local function getRowTemplate(): (GuiObject?, Instance?)
	local template = findNamed(gui, { "ResultRowTemplate" })
	local container = findNamed(gui, { "ResultsList" })
	if template and template:IsA("GuiObject") then
		return template, container
	end
	return nil, container
end

local function makeResultRow(result: {[string]: any}, index: number, practice: boolean)
	local template, container = getRowTemplate()
	if not template or not container then
		return
	end
	local row = template:Clone()
	row.Name = "ResultRow_" .. tostring(result.id or index)
	row.Visible = true
	row.LayoutOrder = index
	row.Parent = container
	table.insert(resultRows, row)

	local valid, rarity, validPoints, _, rulePoints = resultBreakdown(result)
	local cardText = if result.cardName then tostring(result.cardName) else "No card locked"
	local icon = if type(result.cardIcon) == "string" then result.cardIcon .. " " else ""
	local nameText = tostring(result.name or "")
	local rowName = findNamed(row, { "NameLabel", "PlayerNameLabel" })
	if rowName and (rowName:IsA("TextLabel") or rowName:IsA("TextButton")) then
		rowName.Text = nameText
	end
	local cardLabel = findNamed(row, { "CardLabel", "CardNameLabel" })
	if cardLabel and (cardLabel:IsA("TextLabel") or cardLabel:IsA("TextButton")) then
		cardLabel.Text = icon .. cardText
	end
	local validBadge = findNamed(row, { "ValidBadge", "ValidityLabel" })
	if validBadge and validBadge:IsA("GuiObject") then
		validBadge.Visible = true
		local label = if validBadge:IsA("TextLabel") or validBadge:IsA("TextButton") then validBadge else validBadge:FindFirstChildWhichIsA("TextLabel", true)
		if label and (label:IsA("TextLabel") or label:IsA("TextButton")) then
			label.Text = if valid then string.format("VALID +%d", validPoints) else "INVALID"
		end
	end
	setRarityBadge(findNamed(row, { "RarityBadge", "RarityLabel" }), rarity, valid)
	local ruleBadge = findNamed(row, { "RuleBadge", "RuleResultLabel" })
	if ruleBadge and ruleBadge:IsA("GuiObject") then
		local label = if ruleBadge:IsA("TextLabel") or ruleBadge:IsA("TextButton") then ruleBadge else ruleBadge:FindFirstChildWhichIsA("TextLabel", true)
		if label and (label:IsA("TextLabel") or label:IsA("TextButton")) then
			label.Text = if result.ruleCorrect == true then string.format("RULE +%d", Config.Scoring.Rule) else "WRONG RULE"
		end
	end
	local pointsLabel = findNamed(row, { "PointsLabel", "ResultPointsLabel" })
	if pointsLabel and (pointsLabel:IsA("TextLabel") or pointsLabel:IsA("TextButton")) then
		pointsLabel.Text = if practice then "0 POINTS" else string.format("+%d", tonumber(result.points) or 0)
	end
end

local function populateResults(results: any, practice: boolean)
	clearResultRows()
	if type(results) ~= "table" then
		return
	end
	local sorted = table.clone(results)
	table.sort(sorted, function(left, right)
		local leftPoints = tonumber(left.points) or 0
		local rightPoints = tonumber(right.points) or 0
		if leftPoints ~= rightPoints then
			return leftPoints > rightPoints
		end
		return tostring(left.name or "") < tostring(right.name or "")
	end)
	for index, result in ipairs(sorted) do
		if type(result) == "table" then
			makeResultRow(result, index, practice)
		end
	end
end

local function localResult(results: any): {[string]: any}?
	if type(results) ~= "table" or not localParticipantId then
		return nil
	end
	for _, result in ipairs(results) do
		if type(result) == "table" and result.id == localParticipantId then
			return result
		end
	end
	return nil
end

local function showLegendarySparkle(token: number)
	local badge = findRevealElement({ "RarityBadge", "RarityLabel", "ResultRarity" })
	if not badge or not badge:IsA("GuiObject") then
		return
	end
	local scale = badge:FindFirstChildWhichIsA("UIScale")
	if not scale then
		return
	end
	local grow = TweenService:Create(scale, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.15 })
	grow:Play()
	grow.Completed:Once(function()
		if token ~= animationToken or not scale.Parent then
			return
		end
		local settle = TweenService:Create(scale, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 })
		settle:Play()
	end)
end

local function showValidBadge(result: {[string]: any})
	local valid, _, validPoints = resultBreakdown(result)
	setBadge({ "ValidBadge", "ValidityLabel", "CardValidity" }, if valid then string.format("VALID +%d", validPoints) else "INVALID", true)
end

local function showRuleBadge(result: {[string]: any})
	local _, _, _, _, rulePoints = resultBreakdown(result)
	if result.ruleCorrect == true then
		setBadge({ "RuleBadge", "RuleResultLabel", "RuleCorrectness" }, string.format("RULE +%d", rulePoints), true)
		playSound("Correct")
	else
		setBadge({ "RuleBadge", "RuleResultLabel", "RuleCorrectness" }, "WRONG RULE", true)
		playSound("Wrong")
	end
end

local function runRevealSteps(payload: {[string]: any}, token: number)
	local result = localResult(payload.results)
	if not result then
		setText({ "RuleReveal" }, string.format("THE RULE: %s", tostring(payload.ruleText or "")))
		return
	end

	local valid, rarity, validPoints, rarityPoints, _, hypotheticalTotal = resultBreakdown(result)
	setText({ "RuleReveal" }, string.format("THE RULE: %s", tostring(payload.ruleText or "")))
	setVisible({ "RuleReveal" }, true)
	setVisible({ "ValidBadge", "ValidityLabel", "CardValidity" }, false)
	setVisible({ "RarityBadge", "RarityLabel", "ResultRarity" }, false)
	setVisible({ "RuleBadge", "RuleResultLabel", "RuleCorrectness" }, false)
	setVisible({ "PointsLabel", "RoundPoints" }, false)
	task.wait(STAGE_DELAY)
	if token ~= animationToken then
		return
	end

	showValidBadge(result)
	task.wait(STAGE_DELAY)
	if token ~= animationToken then
		return
	end

	local rarityBadge = findRevealElement({ "RarityBadge", "RarityLabel", "ResultRarity" })
	setRarityBadge(rarityBadge, rarity, valid)
	if valid and rarity == Config.Rarity.Legendary then
		playSound("Legendary")
		showLegendarySparkle(token)
	else
		playSound("Reveal")
	end
	task.wait(STAGE_DELAY)
	if token ~= animationToken then
		return
	end

	showRuleBadge(result)
	task.wait(STAGE_DELAY)
	if token ~= animationToken then
		return
	end

	local pointsLabel = findRevealElement({ "PointsLabel", "RoundPoints" })
	if pointsLabel and (pointsLabel:IsA("TextLabel") or pointsLabel:IsA("TextButton")) then
		pointsLabel.Visible = true
		if payload.isPractice == true then
			pointsLabel.Text = "PRACTICE - no points"
			return
		end
		local points = tonumber(result.points) or hypotheticalTotal
		for step = 1, 10 do
			if token ~= animationToken then
				return
			end
			local current = math.floor(points * step / 10)
			pointsLabel.Text = string.format("+%d POINTS", current)
			task.wait(0.05)
		end
		if points == Config.Scoring.MaxRound then
			pointsLabel.Text = string.format("%d POINTS!", Config.Scoring.MaxRound)
		else
			pointsLabel.Text = string.format("+%d POINTS", points)
		end
	end
end

local function sendSkipPractice(button: GuiButton)
	if skipSent or not currentIsPractice then
		return
	end
	local remote = remotes.SkipPractice
	if not remote then
		warn(string.format("%s: SkipPractice remote is unavailable", Config.Game.DisplayName))
		return
	end
	skipSent = true
	button.Text = "Waiting…"
	button.Active = false
	button.AutoButtonColor = false
	remote:FireServer()
end

local function bindSkipButton()
	local button = findRevealElement({ "SkipPracticeButton" })
	if not button or not button:IsA("GuiButton") then
		return
	end
	table.insert(connections, button.Activated:Connect(function()
		sendSkipPractice(button)
	end))
end

local function clearRevealScreen()
	setVisible({ "RevealScreen" }, false)
	setVisible({ "ValidBadge", "ValidityLabel", "CardValidity" }, false)
	setVisible({ "RarityBadge", "RarityLabel", "ResultRarity" }, false)
	setVisible({ "RuleBadge", "RuleResultLabel", "RuleCorrectness" }, false)
	setVisible({ "PointsLabel", "RoundPoints" }, false)
	setVisible({ "SkipPracticeButton" }, false)
	clearResultRows()
end

function RevealUI.SetDependencies(uiControllerModule: any, soundControllerModule: any)
	uiController = uiControllerModule
	soundController = soundControllerModule
end

function RevealUI.SetRemotes(remoteMap: {[string]: RemoteEvent})
	remotes = remoteMap
end

function RevealUI.Init(screenGui: ScreenGui)
	for _, connection in ipairs(connections) do
		connection:Disconnect()
	end
	table.clear(connections)
	gui = screenGui
	local template = findNamed(gui, { "ResultRowTemplate" })
	if template and template:IsA("GuiObject") then
		template.Visible = false
	end
	bindSkipButton()
	clearRevealScreen()
end

function RevealUI.OnMatchStarted(payload: {[string]: any})
	localParticipantId = if type(payload.you) == "string" then payload.you else nil
	animationToken += 1
	revealToken += 1
	skipSent = false
	currentIsPractice = false
	clearRevealScreen()
end

function RevealUI.OnRoundStart(_payload: any?)
	animationToken += 1
	revealToken += 1
	skipSent = false
	currentIsPractice = false
	setVisible({ "SkipPracticeButton" }, false)
end

function RevealUI.OnRoundReveal(payload: {[string]: any})
	if type(payload) ~= "table" then
		return
	end
	animationToken += 1
	revealToken += 1
	local token = animationToken
	local thisReveal = revealToken
	currentIsPractice = payload.isPractice == true
	skipSent = false
	if uiController and type(uiController.Show) == "function" then
		uiController.Show("Reveal")
	end
	setVisible({ "RevealScreen" }, true)
	setText({ "RevealTitle" }, string.format("%s — REVEAL", Config.Game.DisplayName))
	setText({ "RevealCardName", "ResultCardName", "CardNameLabel" }, tostring((localResult(payload.results) or {}).cardName or "No card locked"))
	setText({ "RevealCardIcon", "ResultCardIcon", "CardIconLabel" }, tostring((localResult(payload.results) or {}).cardIcon or ""))
	setText({ "RuleReveal", "CorrectRuleLabel", "RuleTextLabel" }, string.format("THE RULE: %s", tostring(payload.ruleText or "")))
	setVisible({ "ValidBadge", "ValidityLabel", "CardValidity" }, false)
	setVisible({ "RarityBadge", "RarityLabel", "ResultRarity" }, false)
	setVisible({ "RuleBadge", "RuleResultLabel", "RuleCorrectness" }, false)
	setVisible({ "PointsLabel", "RoundPoints" }, false)
	setVisible({ "SkipPracticeButton" }, currentIsPractice)
	local skipButton = findRevealElement({ "SkipPracticeButton" })
	if skipButton and skipButton:IsA("GuiButton") then
		skipButton.Text = "SKIP PRACTICE"
		skipButton.Active = currentIsPractice
		skipButton.AutoButtonColor = currentIsPractice
	end
	populateResults(payload.results, currentIsPractice)

	task.spawn(function()
		runRevealSteps(payload, token)
	end)
	task.spawn(function()
		while thisReveal == revealToken and type(payload.endsAt) == "number" do
			local remaining = payload.endsAt - workspace:GetServerTimeNow()
			if remaining <= 0 then
				break
			end
			task.wait(math.min(0.1, remaining))
		end
		if thisReveal == revealToken then
			setVisible({ "SkipPracticeButton" }, false)
		end
	end)
end

function RevealUI.OnMatchEnded(_payload: any?)
	animationToken += 1
	revealToken += 1
	skipSent = false
	currentIsPractice = false
	localParticipantId = nil
	clearRevealScreen()
end

return RevealUI
