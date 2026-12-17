local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local NOOP_ANIMATION: (...any) -> any = function(...: any): any
	return nil
end
local UIAnimator: any = setmetatable({}, {
	__index = function(_self: any, _key: string): (...any) -> any
		return NOOP_ANIMATION
	end,
})
local RevealUI = {}

local gui: ScreenGui? = nil
local uiController: any = nil
local soundController: any = nil
local remotes: {[string]: RemoteEvent} = {}
local connections: {RBXScriptConnection} = {}
local resultRows: {GuiObject} = {}
local animatedTargets: {Instance} = {}
local animatedTargetSet: {[Instance]: boolean} = {}
local activeLegendarySparkle: GuiObject? = nil
local animationToken = 0
local revealToken = 0
local legendaryLoopToken = 0
local skipSent = false
local localParticipantId: string? = nil
local currentIsPractice = false
local closeSkipButton: (() -> ())? = nil
local growTransitionToken = 0
local growTransitionThread: thread? = nil
local podiumRemoteConnection: RBXScriptConnection? = nil

local function findNamed(root: Instance?, names: {string}): Instance?
	if not root then return nil end
	for _, name in ipairs(names) do
		local object = root:FindFirstChild(name, true)
		if object then return object end
	end
	return nil
end

local function cancelGrowTransition()
	growTransitionToken += 1
	local scheduled = growTransitionThread
	growTransitionThread = nil
	if scheduled then pcall(task.cancel, scheduled) end
end

local function scheduleGrowTransition(endsAt: number)
	cancelGrowTransition()
	local token = growTransitionToken
	local delaySeconds = math.max(0, endsAt - workspace:GetServerTimeNow())
	local scheduled = task.delay(delaySeconds, function()
		if token ~= growTransitionToken then return end
		growTransitionThread = nil
		if closeSkipButton then closeSkipButton() end
		if uiController and type(uiController.SetState) == "function" then
			uiController.SetState("Grow")
		end
	end)
	growTransitionThread = scheduled
end

local function findRevealElement(names: {string}): Instance?
	local revealScreen = findNamed(gui, { "RevealScreen" })
	if revealScreen then
		local element = findNamed(revealScreen, names)
		if element then return element end
	end
	return findNamed(gui, names)
end

local function track(object: Instance?)
	if object and not animatedTargetSet[object] then
		animatedTargetSet[object] = true
		table.insert(animatedTargets, object)
	end
end

local function clearAnimatedTargets()
	for _, object in ipairs(animatedTargets) do
		if object.Parent then UIAnimator.Clear(object) end
	end
	table.clear(animatedTargets)
	table.clear(animatedTargetSet)
end

local function setText(names: {string}, text: string, animate: boolean?)
	local object = findRevealElement(names)
	if not object or not (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then return end
	if animate and object.Text ~= text then
		track(object)
		UIAnimator.FadeText(object, text)
	else
		object.Text = text
	end
end

local function setVisible(names: {string}, visible: boolean)
	local object = if table.find(names, "RevealScreen") then findNamed(gui, names) else findRevealElement(names)
	if object and object:IsA("GuiObject") then object.Visible = visible end
end

local function playSound(name: string)
	if soundController and type(soundController.Play) == "function" then soundController.Play(name) end
end

local function pulseWithScale(object: GuiObject, scale: number, badgeSlam: boolean?)
	object:SetAttribute("UIAnimatorPulseScale", scale)
	if badgeSlam then
		local config = Config.UI.BadgeSlam
		object:SetAttribute("UIAnimatorPulseStyle", config.Style)
		object:SetAttribute("UIAnimatorPulseDirection", config.Direction)
		object:SetAttribute("UIAnimatorPulseSettleStyle", config.SettleStyle)
		object:SetAttribute("UIAnimatorPulseSettleDirection", config.SettleDirection)
	end
	UIAnimator.Pulse(object)
	object:SetAttribute("UIAnimatorPulseScale", nil)
	object:SetAttribute("UIAnimatorPulseStyle", nil)
	object:SetAttribute("UIAnimatorPulseDirection", nil)
	object:SetAttribute("UIAnimatorPulseSettleStyle", nil)
	object:SetAttribute("UIAnimatorPulseSettleDirection", nil)
end

local function rarityBonus(rarity: string): number
	if rarity == Config.Rarity.Uncommon then return Config.Scoring.Uncommon end
	if rarity == Config.Rarity.Rare then return Config.Scoring.Rare end
	if rarity == Config.Rarity.Legendary then return Config.Scoring.Legendary end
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

local function setBadge(names: {string}, text: string, visible: boolean): GuiObject?
	local badge = findRevealElement(names)
	if not badge or not badge:IsA("GuiObject") then return nil end
	badge.Visible = visible
	local label: Instance? = if badge:IsA("TextLabel") or badge:IsA("TextButton") then badge else badge:FindFirstChildWhichIsA("TextLabel", true)
	if label and (label:IsA("TextLabel") or label:IsA("TextButton")) then
		label.Text = text
	end
	return badge
end

local function setRarityBadge(badge: GuiObject?, rarity: string, valid: boolean): GuiObject?
	if not badge then return nil end
	if not valid or rarity == Config.Rarity.None then
		badge.Visible = false
		return badge
	end
	local text = rarity
	if rarity == Config.Rarity.Uncommon then
		text = string.format("UNCOMMON +%d", Config.Scoring.Uncommon)
	elseif rarity == Config.Rarity.Rare then
		text = string.format("RARE +%d", Config.Scoring.Rare)
	elseif rarity == Config.Rarity.Legendary then
		text = string.format("✨ LEGENDARY +%d ✨", Config.Scoring.Legendary)
	end
	setBadge({ "RarityBadge", "RarityLabel", "ResultRarity" }, text, true)
	return badge
end

local function stopLegendaryLoop()
	legendaryLoopToken += 1
	if activeLegendarySparkle and activeLegendarySparkle.Parent then
		activeLegendarySparkle.Visible = false
		UIAnimator.Clear(activeLegendarySparkle)
	end
	activeLegendarySparkle = nil
end

local function pulseLegendarySparkle(token: number)
	local sparkle = findRevealElement({ "LegendarySparkle", "Sparkle" })
	if not sparkle or not sparkle:IsA("GuiObject") then return end
	sparkle.Visible = true
	activeLegendarySparkle = sparkle
	track(sparkle)
	UIAnimator.Pulse(sparkle)
	task.delay(Config.UI.PopIn.Time, function()
		if token == legendaryLoopToken and sparkle.Parent then sparkle.Visible = false end
	end)
end

local function startLegendaryLoop(badge: GuiObject)
	stopLegendaryLoop()
	local token = legendaryLoopToken
	if Config.UI.ReducedMotion or Config.UI.Enabled ~= true then return end
	local interval = Config.UI.PopIn.Time + Config.UI.Stagger.Max
	local function repeatPulse()
		task.delay(interval, function()
			if token ~= legendaryLoopToken or not badge.Parent or not badge.Visible then return end
			pulseWithScale(badge, Config.UI.LegendaryPulse.Scale)
			pulseLegendarySparkle(token)
			repeatPulse()
		end)
	end
	track(badge)
	pulseWithScale(badge, Config.UI.LegendaryPulse.Scale)
	pulseLegendarySparkle(token)
	repeatPulse()
end

local function clearResultRows()
	for _, row in ipairs(resultRows) do
		if row.Parent then
			UIAnimator.Clear(row)
			row:Destroy()
		end
	end
	table.clear(resultRows)
end

local function makeResultRow(result: {[string]: any}, index: number, practice: boolean)
	local template = findRevealElement({ "ResultRowTemplate" }) or findNamed(gui, { "ResultRowTemplate" })
	local container = findRevealElement({ "ResultsList" })
	if not template or not template:IsA("GuiObject") or not container then return end
	local row = template:Clone()
	if UIAnimator.SnapshotDesign then UIAnimator.SnapshotDesign(row) end
	row.Name = "ResultRow_" .. tostring(result.id or index)
	row.Visible = true
	row.LayoutOrder = index
	row.Parent = container
	table.insert(resultRows, row)
	track(row)

	local valid, rarity, validPoints, _, rulePoints = resultBreakdown(result)
	local cardText = if result.cardName then tostring(result.cardName) else "No card locked"
	local icon = if type(result.cardIcon) == "string" then result.cardIcon .. " " else ""
	local nameLabel = findNamed(row, { "NameLabel", "PlayerNameLabel" })
	if nameLabel and (nameLabel:IsA("TextLabel") or nameLabel:IsA("TextButton")) then nameLabel.Text = tostring(result.name or "") end
	local cardLabel = findNamed(row, { "CardLabel", "CardNameLabel" })
	if cardLabel and (cardLabel:IsA("TextLabel") or cardLabel:IsA("TextButton")) then cardLabel.Text = icon .. cardText end
	local validBadge = findNamed(row, { "ValidBadge", "ValidityLabel" })
	if validBadge and validBadge:IsA("GuiObject") then
		validBadge.Visible = true
		local label = if validBadge:IsA("TextLabel") or validBadge:IsA("TextButton") then validBadge else validBadge:FindFirstChildWhichIsA("TextLabel", true)
		if label and (label:IsA("TextLabel") or label:IsA("TextButton")) then
			label.Text = if valid then string.format("VALID +%d", validPoints) else "INVALID"
		end
	end
	local rarityBadge = findNamed(row, { "RarityBadge", "RarityLabel" })
	if rarityBadge and rarityBadge:IsA("GuiObject") then
		local rarityText = if valid and rarity ~= Config.Rarity.None then rarity else ""
		if rarity == Config.Rarity.Uncommon then rarityText = string.format("UNCOMMON +%d", Config.Scoring.Uncommon) end
		if rarity == Config.Rarity.Rare then rarityText = string.format("RARE +%d", Config.Scoring.Rare) end
		if rarity == Config.Rarity.Legendary then rarityText = string.format("✨ LEGENDARY +%d ✨", Config.Scoring.Legendary) end
		rarityBadge.Visible = valid and rarity ~= Config.Rarity.None
		local label = if rarityBadge:IsA("TextLabel") or rarityBadge:IsA("TextButton") then rarityBadge else rarityBadge:FindFirstChildWhichIsA("TextLabel", true)
		if label and (label:IsA("TextLabel") or label:IsA("TextButton")) then label.Text = rarityText end
	end
	local ruleBadge = findNamed(row, { "RuleBadge", "RuleResultLabel" })
	if ruleBadge and ruleBadge:IsA("GuiObject") then
		ruleBadge.Visible = true
		local label = if ruleBadge:IsA("TextLabel") or ruleBadge:IsA("TextButton") then ruleBadge else ruleBadge:FindFirstChildWhichIsA("TextLabel", true)
		if label and (label:IsA("TextLabel") or label:IsA("TextButton")) then
			label.Text = if result.ruleCorrect == true then string.format("RULE +%d", rulePoints) else "WRONG RULE"
		end
	end
	local pointsLabel = findNamed(row, { "PointsLabel", "ResultPointsLabel" })
	if pointsLabel and (pointsLabel:IsA("TextLabel") or pointsLabel:IsA("TextButton")) then
		pointsLabel.Text = if practice then "0 POINTS" else string.format("+%d", tonumber(result.points) or 0)
	end
end

local function populateResults(results: any, practice: boolean)
	clearResultRows()
	if type(results) ~= "table" then return end
	local sorted = table.clone(results)
	table.sort(sorted, function(left, right)
		local leftPoints = tonumber(left.points) or 0
		local rightPoints = tonumber(right.points) or 0
		if leftPoints ~= rightPoints then return leftPoints > rightPoints end
		return tostring(left.name or "") < tostring(right.name or "")
	end)
	for index, result in ipairs(sorted) do
		if type(result) == "table" then makeResultRow(result, index, practice) end
	end
	UIAnimator.Stagger(resultRows :: {Instance})
end

local function localResult(results: any): {[string]: any}?
	if type(results) ~= "table" or not localParticipantId then return nil end
	for _, result in ipairs(results) do
		if type(result) == "table" and result.id == localParticipantId then return result end
	end
	return nil
end

local function showValidBadge(result: {[string]: any}, token: number)
	local valid, _, validPoints = resultBreakdown(result)
	local badge = setBadge({ "ValidBadge", "ValidityLabel", "CardValidity" }, if valid then string.format("VALID +%d", validPoints) else "INVALID", true)
	if badge then
		track(badge)
		pulseWithScale(badge, Config.UI.BadgeSlam.Scale, true)
		if not valid then
			task.delay(Config.UI.Pulse.Time + Config.UI.Stagger.Step, function()
				if token == animationToken and badge.Parent then UIAnimator.Shake(badge) end
			end)
		end
	end
end

local function showRuleBadge(result: {[string]: any}, token: number)
	local _, _, _, _, rulePoints = resultBreakdown(result)
	local correct = result.ruleCorrect == true
	local badge = setBadge({ "RuleBadge", "RuleResultLabel", "RuleCorrectness" }, if correct then string.format("RULE +%d", rulePoints) else "WRONG RULE", true)
	if badge then
		track(badge)
		pulseWithScale(badge, Config.UI.BadgeSlam.Scale, true)
		if not correct then
			task.delay(Config.UI.Pulse.Time + Config.UI.Stagger.Step, function()
				if token == animationToken and badge.Parent then UIAnimator.Shake(badge) end
			end)
		end
	end
	playSound(if correct then "Correct" else "Wrong")
end

local function runRevealSteps(payload: {[string]: any}, token: number)
	local result = localResult(payload.results)
	local ruleLabel = findRevealElement({ "RuleReveal", "CorrectRuleLabel", "RuleTextLabel" })
	if ruleLabel and (ruleLabel:IsA("TextLabel") or ruleLabel:IsA("TextButton")) then
		track(ruleLabel)
		ruleLabel.Text = string.format("THE RULE: %s", tostring(payload.ruleText or ""))
		UIAnimator.Open(ruleLabel)
	end
	if not result then return end

	local valid, rarity, _, _, _, hypotheticalTotal = resultBreakdown(result)
	task.wait(Config.UI.Reveal.StageDelay)
	if token ~= animationToken then return end
	showValidBadge(result, token)

	task.wait(Config.UI.Reveal.StageDelay)
	if token ~= animationToken then return end
	local rarityBadge = findRevealElement({ "RarityBadge", "RarityLabel", "ResultRarity" })
	if rarityBadge and rarityBadge:IsA("GuiObject") then
		setRarityBadge(rarityBadge, rarity, valid)
		if rarityBadge.Visible then
			track(rarityBadge)
			pulseWithScale(rarityBadge, Config.UI.BadgeSlam.Scale, true)
			if valid and rarity == Config.Rarity.Legendary then
				playSound("Legendary")
				task.delay(Config.UI.Pulse.Time + Config.UI.Stagger.Step, function()
					if token == animationToken and rarityBadge.Parent then startLegendaryLoop(rarityBadge) end
				end)
			else
				playSound("Reveal")
			end
		end
	end

	task.wait(Config.UI.Reveal.StageDelay)
	if token ~= animationToken then return end
	showRuleBadge(result, token)

	task.wait(Config.UI.Reveal.StageDelay)
	if token ~= animationToken then return end
	local pointsLabel = findRevealElement({ "PointsLabel", "RoundPoints" })
	if pointsLabel and (pointsLabel:IsA("TextLabel") or pointsLabel:IsA("TextButton")) then
		pointsLabel.Visible = true
		track(pointsLabel)
		if payload.isPractice == true then
			UIAnimator.FadeText(pointsLabel, "PRACTICE - no points")
			return
		end
		local points = tonumber(result.points) or hypotheticalTotal
		UIAnimator.CountUp(pointsLabel, 0, points, function(value: number): string
			local count = math.floor(value)
			if count == Config.Scoring.MaxRound then return string.format("%d POINTS!", count) end
			return string.format("+%d POINTS", count)
		end)
		if points >= Config.Scoring.MaxRound then
			task.delay(Config.UI.CountUp.Time + Config.UI.Stagger.Step, function()
				if token == animationToken and pointsLabel.Parent then pulseWithScale(pointsLabel, Config.UI.BigPointsPulse.Scale) end
			end)
		end
	end
end

closeSkipButton = function()
	local button = findRevealElement({ "SkipPracticeButton" })
	if button and button:IsA("GuiButton") then
		button.Active = false
		UIAnimator.Close(button)
	end
end

local function sendSkipPractice(button: GuiButton)
	if skipSent or not currentIsPractice then return end
	local remote = remotes.SkipPractice
	if not remote then
		warn(string.format("%s: SkipPractice remote is unavailable", Config.Game.DisplayName))
		return
	end
	skipSent = true
	if button:IsA("TextButton") then button.Text = "Waiting…" end
	button.Active = false
	button.AutoButtonColor = false
	remote:FireServer()
	UIAnimator.Close(button)
end

local function bindSkipButton()
	local button = findRevealElement({ "SkipPracticeButton" })
	if not button or not button:IsA("GuiButton") then return end
	UIAnimator.BindButton(button)
	table.insert(connections, button.Activated:Connect(function() sendSkipPractice(button) end))
end

local function clearRevealScreen()
	stopLegendaryLoop()
	setVisible({ "RevealScreen" }, false)
	setVisible({ "ValidBadge", "ValidityLabel", "CardValidity" }, false)
	setVisible({ "RarityBadge", "RarityLabel", "ResultRarity" }, false)
	setVisible({ "RuleBadge", "RuleResultLabel", "RuleCorrectness" }, false)
	setVisible({ "PointsLabel", "RoundPoints" }, false)
	closeSkipButton()
	local skipButton = findRevealElement({ "SkipPracticeButton" })
	if skipButton then UIAnimator.Clear(skipButton) end
	clearResultRows()
	clearAnimatedTargets()
end

function RevealUI.SetDependencies(uiControllerModule: any, soundControllerModule: any)
	uiController = uiControllerModule
	soundController = soundControllerModule
	if uiController and type(uiController.RegisterPodiumCleanup) == "function" then
		uiController.RegisterPodiumCleanup("RevealUI", function() RevealUI.OnPodiumShow() end)
	end
end

function RevealUI.SetRemotes(remoteMap: {[string]: RemoteEvent})
	if podiumRemoteConnection then
		podiumRemoteConnection:Disconnect()
		podiumRemoteConnection = nil
	end
	remotes = remoteMap
	local podiumRemote = remotes.PodiumShow
	if podiumRemote and podiumRemote:IsA("RemoteEvent") then
		podiumRemoteConnection = podiumRemote.OnClientEvent:Connect(function()
			cancelGrowTransition()
		end)
	end
end

function RevealUI.SetUIAnimator(animator: any)
	if type(animator) == "table" then UIAnimator = animator end
end

function RevealUI.Init(screenGui: ScreenGui)
	cancelGrowTransition()
	for _, connection in ipairs(connections) do connection:Disconnect() end
	table.clear(connections)
	gui = screenGui
	local template = findNamed(gui, { "ResultRowTemplate" })
	if template and template:IsA("GuiObject") then template.Visible = false end
	bindSkipButton()
	clearRevealScreen()
	table.insert(connections, script.Destroying:Connect(function()
		RevealUI.Destroy()
	end))
end

function RevealUI.OnMatchStarted(payload: {[string]: any})
	cancelGrowTransition()
	localParticipantId = if type(payload.you) == "string" then payload.you else nil
	animationToken += 1
	revealToken += 1
	legendaryLoopToken += 1
	skipSent = false
	currentIsPractice = false
	clearRevealScreen()
end

function RevealUI.OnPodiumShow(_payload: any?)
	cancelGrowTransition()
	animationToken += 1
	revealToken += 1
	legendaryLoopToken += 1
	stopLegendaryLoop()
	skipSent = false
	currentIsPractice = false
	closeSkipButton()
end

function RevealUI.OnRoundStart(_payload: any?)
	cancelGrowTransition()
	animationToken += 1
	revealToken += 1
	stopLegendaryLoop()
	skipSent = false
	currentIsPractice = false
	closeSkipButton()
	clearAnimatedTargets()
end

function RevealUI.OnRoundReveal(payload: {[string]: any})
	if type(payload) ~= "table" then return end
	if payload.isPractice == true then
		cancelGrowTransition()
	elseif type(payload.endsAt) == "number" then
		scheduleGrowTransition(payload.endsAt)
	else
		cancelGrowTransition()
	end
	animationToken += 1
	revealToken += 1
	local token = animationToken
	local thisReveal = revealToken
	currentIsPractice = payload.isPractice == true
	skipSent = false
	stopLegendaryLoop()
	if uiController and type(uiController.Show) == "function" then uiController.Show("Reveal") end
	setVisible({ "RevealScreen" }, true)
	setText({ "RevealTitle" }, string.format("%s — REVEAL", Config.Game.DisplayName), true)
	local result = localResult(payload.results)
	setText({ "RevealCardName", "ResultCardName", "CardNameLabel" }, tostring((result or {}).cardName or "No card locked"), true)
	setText({ "RevealCardIcon", "ResultCardIcon", "CardIconLabel" }, tostring((result or {}).cardIcon or ""), true)
	setText({ "RuleReveal", "CorrectRuleLabel", "RuleTextLabel" }, string.format("THE RULE: %s", tostring(payload.ruleText or "")), false)
	setVisible({ "ValidBadge", "ValidityLabel", "CardValidity" }, false)
	setVisible({ "RarityBadge", "RarityLabel", "ResultRarity" }, false)
	setVisible({ "RuleBadge", "RuleResultLabel", "RuleCorrectness" }, false)
	setVisible({ "PointsLabel", "RoundPoints" }, false)
	populateResults(payload.results, currentIsPractice)

	local skipButton = findRevealElement({ "SkipPracticeButton" })
	if skipButton and skipButton:IsA("GuiButton") then
		if skipButton:IsA("TextButton") then skipButton.Text = "SKIP PRACTICE" end
		skipButton.Active = currentIsPractice
		skipButton.AutoButtonColor = currentIsPractice
		if currentIsPractice then
			skipButton.Visible = true
			UIAnimator.Open(skipButton)
		else
			closeSkipButton()
		end
	end

	task.spawn(function() runRevealSteps(payload, token) end)
	task.spawn(function()
		while thisReveal == revealToken and type(payload.endsAt) == "number" do
			local remaining = payload.endsAt - workspace:GetServerTimeNow()
			if remaining <= 0 then break end
			task.wait(math.min(Config.Network.RemoteRateLimit, remaining))
		end
		if thisReveal == revealToken then
			stopLegendaryLoop()
			closeSkipButton()
		end
	end)
end

function RevealUI.OnMatchEnded(_payload: any?)
	cancelGrowTransition()
	animationToken += 1
	revealToken += 1
	legendaryLoopToken += 1
	skipSent = false
	currentIsPractice = false
	localParticipantId = nil
	clearRevealScreen()
end

function RevealUI.Destroy()
	cancelGrowTransition()
	animationToken += 1
	revealToken += 1
	legendaryLoopToken += 1
	for _, connection in ipairs(connections) do connection:Disconnect() end
	table.clear(connections)
	if podiumRemoteConnection then
		podiumRemoteConnection:Disconnect()
		podiumRemoteConnection = nil
	end
	clearRevealScreen()
	gui = nil
end

return RevealUI
