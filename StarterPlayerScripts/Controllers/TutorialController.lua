local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local TutorialController = {}
local player = Players.LocalPlayer

local uiController: any = nil
local uiAnimator: any = nil
local soundController: any = nil
local tutorialData: {[string]: any}? = nil
local gui: ScreenGui? = nil
local promptFrame: GuiObject? = nil
local titleLabel: TextLabel? = nil
local subLabel: TextLabel? = nil
local cancelButton: GuiButton? = nil
local confirmFrame: GuiObject? = nil
local confirmPanel: GuiObject? = nil
local yesButton: GuiButton? = nil
local noButton: GuiButton? = nil
local questionLabel: TextLabel? = nil
local confirmBodyLabel: TextLabel? = nil
local progressFill: GuiObject? = nil
local progressBaseSize: UDim2? = nil
local coachFrame: GuiObject? = nil
local stepLabel: TextLabel? = nil
local coachBodyLabel: TextLabel? = nil
local nextButton: GuiButton? = nil
local skipButton: GuiButton? = nil
local fadeFrame: GuiObject? = nil
local focusLayer: GuiObject? = nil
local lockInButton: GuiObject? = nil
local connections: {RBXScriptConnection} = {}
local eventSubscriptions: {any} = {}
local delayedThreads: {thread} = {}
local activeTweens: {Tween} = {}
local warned: {[string]: boolean} = {}
local initialized = false
local enabledByGui = true
local started = false
local handled = false
local active = false
local promptActive = false
local exiting = false
local matchEmitted = false
local tutorialModeSet = false
local controlsDisabled = false
local currentState = "Idle"
local confirmContext: string? = nil
local flowToken = 0
local promptEndsAt: number? = nil
local pausedRemaining: number? = nil
local progressDuration = 0
local controls: any = nil
local characterConnection: RBXScriptConnection? = nil
local focusLayerConnection: RBXScriptConnection? = nil
local highlightFrame: Frame? = nil
local highlightStroke: UIStroke? = nil
local highlightTween: Tween? = nil
local highlightConnection: RBXScriptConnection? = nil
local growConnection: RBXScriptConnection? = nil
local arenaClone: Model? = nil
local avatarClone: Model? = nil
local localParticipants: {{[string]: any}} = {}
local localCardsById: {[string]: {[string]: any}} = {}
local pickedCardId: string? = nil
local chosenOptionId: string? = nil
local currentCoachStep: string? = nil
local currentCoachIndex = 0
local revealResult: {[string]: any}? = nil
local startGeneration = 0
local fadeBaseTransparency = 1
local currentIntroEndsAt: number? = nil
local exitTutorial: (string, boolean, boolean) -> ()
local runTutorial: (number) -> ()
local beginGrow: (number) -> ()
local startPromptCountdown: (number, number) -> ()

local function childNames(root: Instance?): string
	if not root then return "<no parent>" end
	local names = {}
	for _, child in ipairs(root:GetChildren()) do table.insert(names, child.Name) end
	table.sort(names)
	return if #names > 0 then table.concat(names, ", ") else "<none>"
end

local function warnOnce(key: string, message: string)
	if warned[key] then return end
	warned[key] = true
	warn(string.format("%s: %s", Config.Game.DisplayName, message))
end

local function findChild(root: Instance?, name: string): Instance?
	if not root then return nil end
	local direct = root:FindFirstChild(name)
	if direct then return direct end
	return root:FindFirstChild(name, true)
end

local function requireObject(root: Instance?, name: string, path: string, className: string): Instance?
	local object = findChild(root, name)
	if not object or not object:IsA(className) then
		warnOnce("gui:" .. path, string.format("TutorialController requires %s; parent children: %s", path, childNames(root)))
		return nil
	end
	return object
end

local function textObject(root: Instance?, name: string): TextLabel?
	local object = findChild(root, name)
	if object and object:IsA("TextLabel") then return object end
	return nil
end

local function replaceGameName(text: string): string
	return string.gsub(text, "{game}", Config.Game.DisplayName)
end

local function setFrameVisible(frame: GuiObject?, visible: boolean)
	if frame and frame.Parent then frame.Visible = visible end
end

local function openFrame(frame: GuiObject?)
	if not frame or not frame.Parent then return end
	if uiAnimator and type(uiAnimator.Open) == "function" then
		uiAnimator.Open(frame)
	else
		frame.Visible = true
	end
end

local function closeFrame(frame: GuiObject?, immediate: boolean?)
	if not frame or not frame.Parent then return end
	if uiAnimator and type(uiAnimator.Close) == "function" then
		uiAnimator.Close(frame, immediate == true)
	else
		frame.Visible = false
	end
end

local function playSound(name: string)
	if soundController and type(soundController.Play) == "function" then soundController.Play(name) end
end

local function removeThread(threadToRemove: thread)
	local index = table.find(delayedThreads, threadToRemove)
	if index then table.remove(delayedThreads, index) end
end

local function schedule(delaySeconds: number, token: number, callback: () -> ())
	local thread: thread
	thread = task.delay(math.max(0, delaySeconds), function()
		removeThread(thread)
		if token ~= flowToken or not active or exiting then return end
		local ok, failure = pcall(callback)
		if not ok then
			warnOnce("callback:error", "tutorial callback failed: " .. tostring(failure))
			exitTutorial("error", true, true)
		end
	end)
	table.insert(delayedThreads, thread)
	return thread
end

local function cancelScheduled()
	local pending = table.clone(delayedThreads)
	table.clear(delayedThreads)
	for _, thread in ipairs(pending) do pcall(task.cancel, thread) end
end

local function removeTween(tween: Tween)
	local index = table.find(activeTweens, tween)
	if index then table.remove(activeTweens, index) end
end

local function cancelTweens()
	local pending = table.clone(activeTweens)
	table.clear(activeTweens)
	for _, tween in ipairs(pending) do pcall(function() tween:Cancel() end) end
	if highlightTween then
		pcall(function() highlightTween:Cancel() end)
		highlightTween = nil
	end
end

local function addTween(tween: Tween)
	table.insert(activeTweens, tween)
	tween.Completed:Once(function()
		removeTween(tween)
	end)
	return tween
end

local function getControls(): any
	if controls then return controls end
	local playerScripts = player:FindFirstChildOfClass("PlayerScripts") or player:WaitForChild("PlayerScripts", 10)
	if not playerScripts then return nil end
	local playerModule = playerScripts:FindFirstChild("PlayerModule") or playerScripts:WaitForChild("PlayerModule", 10)
	if not playerModule or not playerModule:IsA("ModuleScript") then return nil end
	local ok, module = pcall(require, playerModule)
	if not ok or type(module) ~= "table" or type(module.GetControls) ~= "function" then return nil end
	local controlsOk, result = pcall(module.GetControls, module)
	if controlsOk then controls = result end
	return controls
end

local function disableControls()
	local currentControls = getControls()
	if not currentControls or type(currentControls.Disable) ~= "function" then
		warnOnce("controls:disable", "PlayerModule controls could not be disabled for the tutorial")
		return
	end
	local ok, failure = pcall(currentControls.Disable, currentControls)
	if ok then
		controlsDisabled = true
	else
		warnOnce("controls:disable", "disabling PlayerModule controls failed: " .. tostring(failure))
	end
end

local function restoreControls()
	if not controlsDisabled then return end
	controlsDisabled = false
	if controls and type(controls.Enable) == "function" then
		local ok, failure = pcall(controls.Enable, controls)
		if not ok then warnOnce("controls:enable", "restoring PlayerModule controls failed: " .. tostring(failure)) end
	end
end

local function setCancelEnabled(enabled: boolean)
	if not cancelButton then return end
	cancelButton.Active = enabled
	cancelButton.AutoButtonColor = enabled
	pcall(function() cancelButton.Interactable = enabled end)
	cancelButton:SetAttribute("Disabled", not enabled)
end

local function setPromptText(seconds: number)
	if titleLabel and titleLabel.Parent then
		titleLabel.Text = string.gsub(Config.Tutorial.Text.JoinTitle, "{s}", tostring(math.max(0, seconds)))
	end
end

local function updateProgress(remaining: number)
	if not progressFill or not progressBaseSize then return end
	local fraction = if progressDuration > 0 then math.clamp(remaining / progressDuration, 0, 1) else 0
	local base = progressBaseSize
	progressFill.Size = UDim2.new(base.X.Scale * fraction, base.X.Offset * fraction, base.Y.Scale, base.Y.Offset)
end

local function stopPromptTimer()
	if uiController and titleLabel and type(uiController.StopTimer) == "function" then uiController.StopTimer(titleLabel) end
	promptEndsAt = nil
end

local function connectCharacterListener()
	if characterConnection then characterConnection:Disconnect(); characterConnection = nil end
	characterConnection = player.CharacterAdded:Connect(function()
		local token = flowToken
		task.defer(function()
			if token == flowToken and active and not exiting then disableControls() end
		end)
	end)
end

local function disconnectCharacterListener()
	if characterConnection then characterConnection:Disconnect(); characterConnection = nil end
end

local function clearHighlight()
	if highlightConnection then highlightConnection:Disconnect(); highlightConnection = nil end
	if highlightTween then pcall(function() highlightTween:Cancel() end); highlightTween = nil end
	if highlightFrame then highlightFrame:Destroy(); highlightFrame = nil end
	highlightStroke = nil
end

local function targetRect(target: GuiObject): UDim2
	local inset = Vector2.zero
	if gui and not gui.IgnoreGuiInset then
		local topLeft = GuiService:GetGuiInset()
		inset = topLeft
	end
	local relative = target.AbsolutePosition - inset
	return UDim2.fromOffset(relative.X, relative.Y)
end

local function updateHighlight(target: GuiObject)
	if not highlightFrame or not highlightFrame.Parent then return end
	highlightFrame.Position = targetRect(target)
	highlightFrame.Size = UDim2.fromOffset(target.AbsoluteSize.X, target.AbsoluteSize.Y)
	highlightFrame.ZIndex = math.clamp(target.ZIndex + 2, 1, 10000)
end

local function highlightTarget(name: string?)
	clearHighlight()
	if not name or not gui or not gui.Parent then return end
	local target = findChild(gui, name)
	if not target or not target:IsA("GuiObject") or not target.Visible then return end
	local frame = Instance.new("Frame")
	frame.Name = "TutorialCoachHighlight"
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Active = false
	pcall(function() frame.Interactable = false end)
	frame.ZIndex = 10000
	frame.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Name = "TutorialCoachOutline"
	stroke.Color = Config.UI.Colors.Urgent
	stroke.Thickness = math.max(1, Config.UI.Hover.StrokeBoost)
	stroke.Transparency = 0.05
	stroke.Parent = frame
	highlightFrame = frame
	highlightStroke = stroke
	updateHighlight(target)
	highlightConnection = RunService.RenderStepped:Connect(function()
		if not target.Parent or not target.Visible or not frame.Parent then
			clearHighlight()
			return
		end
		updateHighlight(target)
	end)
	local pulseInfo = TweenInfo.new(Config.UI.Hover.Time, Config.UI.Hover.Style, Config.UI.Hover.Direction, -1, true)
	highlightTween = TweenService:Create(stroke, pulseInfo, { Transparency = 0.75 })
	highlightTween:Play()
end

local function warnCoachOverlap()
	if not coachFrame or not lockInButton or not coachFrame.Visible or not lockInButton.Visible then return end
	local aMin = coachFrame.AbsolutePosition
	local aMax = aMin + coachFrame.AbsoluteSize
	local bMin = lockInButton.AbsolutePosition
	local bMax = bMin + lockInButton.AbsoluteSize
	local overlap = aMin.X < bMax.X and aMax.X > bMin.X and aMin.Y < bMax.Y and aMax.Y > bMin.Y
	if overlap then
		warnOnce("coach-overlap", "TutorialCoach overlaps LockInButton; adjust the coach's bottom-center Studio position")
	end
end

local function getStepIndex(stepId: string): number?
	if not tutorialData then return nil end
	for index, step in ipairs(tutorialData.Coach.Steps) do
		if step.id == stepId then return index end
	end
	return nil
end

local function updateStepText(step: {[string]: any}, bodyOverride: string?)
	if not stepLabel or not coachBodyLabel or not tutorialData then return end
	stepLabel.Text = string.format("STEP %d/%d", currentCoachIndex, #tutorialData.Coach.Steps)
	local body = bodyOverride or step.text
	coachBodyLabel.Text = replaceGameName(tostring(body or ""))
	if uiAnimator and type(uiAnimator.FadeText) == "function" then
		uiAnimator.FadeText(coachBodyLabel, coachBodyLabel.Text)
	end
end

local function setNextButton(step: {[string]: any})
	if not nextButton or not tutorialData then return end
	local canAdvance = step.advance == "next"
	nextButton.Visible = canAdvance
	nextButton.Active = canAdvance
	nextButton.AutoButtonColor = canAdvance
	pcall(function() nextButton.Interactable = canAdvance end)
	if nextButton:IsA("TextButton") then
		nextButton.Text = if step.id == "Finish" then tutorialData.Coach.Finish else tutorialData.Coach.Next
	end
end

local function setCurrentCoachStep(stepId: string, bodyOverride: string?, targetOverride: string?)
	if not tutorialData or not active or exiting then return end
	local nextIndex = getStepIndex(stepId)
	if not nextIndex or nextIndex < currentCoachIndex then return end
	local step = tutorialData.Coach.Steps[nextIndex]
	currentCoachIndex = nextIndex
	currentCoachStep = stepId
	updateStepText(step, bodyOverride)
	setNextButton(step)
	highlightTarget(if targetOverride ~= nil then targetOverride else step.target)
	playSound("TutorialStep")
	if coachFrame and not coachFrame.Visible then openFrame(coachFrame) end
	local token = flowToken
	if stepId == "Examples" then
		local introEndsAt = currentIntroEndsAt or Workspace:GetServerTimeNow()
		schedule(introEndsAt - Workspace:GetServerTimeNow(), token, function()
			setCurrentCoachStep("Pick", nil, nil)
		end)
	elseif stepId == "Focus" then
		schedule(Config.UI.Focus.Time, token, function()
			if currentCoachStep ~= "Focus" then return end
			warnCoachOverlap()
			highlightTarget("ReturnButton")
			schedule(Config.UI.Stagger.Max, token, function()
				if currentCoachStep == "Focus" then highlightTarget("LockInButton") end
			end)
		end)
	elseif stepId == "Reveal" then
		schedule(Config.UI.Reveal.StageDelay * 2, token, function()
			if currentCoachStep == "Reveal" then highlightTarget("PointsLabel") end
		end)
	end
	if stepId == "Welcome" then
		schedule(Config.UI.Stagger.MobileStep, token, warnCoachOverlap)
	end
end

local function advanceTo(stepId: string, bodyOverride: string?, targetOverride: string?)
	local index = getStepIndex(stepId)
	if index and index > currentCoachIndex then setCurrentCoachStep(stepId, bodyOverride, targetOverride) end
end

local function shuffleCopy(source: {{[string]: any}}): {{[string]: any}}
	local result = table.clone(source)
	local random = Random.new()
	for index = #result, 2, -1 do
		local other = random:NextInteger(1, index)
		result[index], result[other] = result[other], result[index]
	end
	return result
end

local function sortedStandings(): {{[string]: any}}
	local result = table.clone(localParticipants)
	table.sort(result, function(a, b)
		if a.Score == b.Score then return a.Id < b.Id end
		return a.Score > b.Score
	end)
	for rank, participant in ipairs(result) do participant.Rank = rank end
	return result
end

local function emitScoreUpdate()
	if not uiController or type(uiController.Emit) ~= "function" then return end
	local standings = {}
	for rank, participant in ipairs(sortedStandings()) do
		table.insert(standings, {
			id = participant.Id,
			name = participant.Name,
			isBot = participant.IsBot,
			score = participant.Score,
			rank = rank,
		})
	end
	uiController.Emit("ScoreUpdate", { standings = standings })
end

local function scoreFor(valid: boolean, rarity: string, ruleCorrect: boolean): number
	local score = 0
	if valid then
		score += Config.Scoring.Valid
		if rarity == Config.Rarity.Uncommon then score += Config.Scoring.Uncommon
		elseif rarity == Config.Rarity.Rare then score += Config.Scoring.Rare
		elseif rarity == Config.Rarity.Legendary then score += Config.Scoring.Legendary end
	end
	if ruleCorrect then score += Config.Scoring.Rule end
	return score
end

local function buildResult(id: string, name: string, isBot: boolean, card: {[string]: any}, valid: boolean, rarity: string, ruleCorrect: boolean, oldTotal: number): {[string]: any}
	local points = scoreFor(valid, rarity, ruleCorrect)
	return {
		id = id,
		name = name,
		isBot = isBot,
		cardId = card.id,
		cardName = card.name,
		cardIcon = card.icon,
		valid = valid,
		rarity = if valid then rarity else Config.Rarity.None,
		ruleCorrect = ruleCorrect,
		points = points,
		total = oldTotal + points,
	}
end

local function resolveResults(): {{[string]: any}}
	if not tutorialData or not pickedCardId or not chosenOptionId then return {} end
	local chosenCard = localCardsById[pickedCardId]
	if not chosenCard then return {} end
	local rarity = tutorialData.RarityByCardId[pickedCardId] or Config.Rarity.None
	local valid = rarity ~= Config.Rarity.None
	local ruleCorrect = chosenOptionId == tutorialData.CorrectOptionId
	local userResult = buildResult("T_YOU", player.DisplayName, false, chosenCard, valid, rarity, ruleCorrect, 0)
	local results = { userResult }
	for index, bot in ipairs(tutorialData.BotResults) do
		local botCard = localCardsById[bot.gridCardId]
		local botName = tostring(localParticipants[index + 1] and localParticipants[index + 1].Name or (Config.Bots.Names[index] or "Bot"))
		if botCard then
			table.insert(results, buildResult(bot.id, botName, true, botCard, bot.valid, bot.rarity, bot.ruleCorrect, 0))
		end
	end
	return results
end

local function updateParticipantScores(results: {{[string]: any}})
	local pointsById: {[string]: number} = {}
	for _, result in ipairs(results) do pointsById[result.id] = result.points end
	for _, participant in ipairs(localParticipants) do
		participant.Score = pointsById[participant.Id] or participant.Score
	end
end

local function fillNameTags()
	if not arenaClone or not tutorialData then return false end
	local pillars = arenaClone:FindFirstChild("Pillars")
	if not pillars then
		warnOnce("arena:pillars", string.format("%s is missing its Pillars folder; tutorial aborted", Config.Tutorial.ArenaName))
		return false
	end
	local botCount = math.max(0, math.floor(Config.Tutorial.BotCount))
	local maxParticipants = botCount + 1
	local botNames = table.clone(Config.Bots.Names)
	local random = Random.new()
	for index = #botNames, 2, -1 do
		local other = random:NextInteger(1, index)
		botNames[index], botNames[other] = botNames[other], botNames[index]
	end
	local foundPillars: {[number]: BasePart} = {}
	for index = 1, maxParticipants do
		local candidate = pillars:FindFirstChild("Pillar_" .. tostring(index))
		if not candidate or not candidate:IsA("BasePart") then
			warnOnce("arena:pillar:" .. tostring(index), string.format("%s.Pillars.Pillar_%d is missing or not a BasePart; tutorial aborted. Pillars children: %s", Config.Tutorial.ArenaName, index, childNames(pillars)))
			return false
		end
		foundPillars[index] = candidate
	end
	for _, child in ipairs(pillars:GetChildren()) do
		local index = tonumber(string.match(child.Name, "^Pillar_(%d+)$"))
		if index and index > maxParticipants then child:Destroy() end
	end

	local participantNames = { player.DisplayName }
	for index = 1, botCount do
		table.insert(participantNames, botNames[index] or string.format("Bot %d", index))
	end
	local baseHeight = Config.Pillars.BaseHeight
	local participantList = {
		{ Id = "T_YOU", Name = player.DisplayName, IsBot = false, Score = 0, PillarIndex = 1 },
	}
	for index = 1, botCount do
		table.insert(participantList, {
			Id = "T_B" .. tostring(index),
			Name = participantNames[index + 1],
			IsBot = true,
			Score = 0,
			PillarIndex = index + 1,
		})
	end
	localCardsById = {}
	for _, card in ipairs(tutorialData.Grid) do localCardsById[card.id] = card end
	for index, part in pairs(foundPillars) do
		part.Anchored = true
		local bottom = part.Position.Y - part.Size.Y * 0.5
		part.Size = Vector3.new(part.Size.X, baseHeight, part.Size.Z)
		part.Position = Vector3.new(part.Position.X, bottom + baseHeight * 0.5, part.Position.Z)
		local tag = findChild(part, "NameTag")
		local nameLabel = textObject(tag, "NameLabel")
		local scoreLabel = textObject(tag, "ScoreLabel")
		local participant = participantList[index]
		if nameLabel then nameLabel.Text = participant.Name end
		if scoreLabel then scoreLabel.Text = "0" end
	end
	localParticipants = participantList
	return true
end

local function updateAvatarPosition()
	if not avatarClone or not avatarClone.Parent or not arenaClone then return end
	local pillars = arenaClone:FindFirstChild("Pillars")
	local pillar = pillars and pillars:FindFirstChild("Pillar_1")
	local root = avatarClone:FindFirstChild("HumanoidRootPart")
	local humanoid = avatarClone:FindFirstChildWhichIsA("Humanoid", true)
	if not pillar or not pillar:IsA("BasePart") or not root or not root:IsA("BasePart") or not humanoid then return end
	local position = pillar.Position + Vector3.new(0, pillar.Size.Y * 0.5 + humanoid.HipHeight + root.Size.Y * 0.5, 0)
	local currentPivot = avatarClone:GetPivot()
	avatarClone:PivotTo(CFrame.new(position) * currentPivot.Rotation)
end

local function makeAvatarClone()
	if Config.Tutorial.ShowAvatar ~= true or not arenaClone then return end
	local character = player.Character
	if not character then return end
	local previousArchivable = character.Archivable
	local clone: Model? = nil
	local ok, failure = pcall(function()
		character.Archivable = true
		clone = character:Clone()
	end)
	pcall(function() character.Archivable = previousArchivable end)
	if not ok or not clone then
		warnOnce("avatar:clone", "could not clone the tutorial avatar: " .. tostring(failure))
		return
	end
	avatarClone = clone
	for _, descendant in ipairs(clone:GetDescendants()) do
		if descendant:IsA("Script") or descendant:IsA("LocalScript") or descendant:IsA("ModuleScript") then
			descendant:Destroy()
		elseif descendant:IsA("BasePart") then
			descendant.Anchored = true
			pcall(function() descendant.CanCollide = false end)
		end
	end
	local humanoid = clone:FindFirstChildWhichIsA("Humanoid", true)
	if humanoid then humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end
	clone.Name = "TutorialAvatar_Client"
	clone.Parent = arenaClone
	updateAvatarPosition()
end

local function cloneLocalArena(): (boolean, CFrame?)
	local tutorialFolder = ReplicatedStorage:WaitForChild("Tutorial", 5)
	if not tutorialFolder then
		warnOnce("arena:folder", string.format("ReplicatedStorage.Tutorial is missing; available ReplicatedStorage children: %s", childNames(ReplicatedStorage)))
		return false, nil
	end
	local template = tutorialFolder:WaitForChild(Config.Tutorial.ArenaName, 5)
	if not template or not template:IsA("Model") then
		warnOnce("arena:template", string.format("ReplicatedStorage.Tutorial.%s is missing or not a Model; Tutorial children: %s", Config.Tutorial.ArenaName, childNames(tutorialFolder)))
		return false, nil
	end
	local ok, cloneOrFailure = pcall(function() return template:Clone() end)
	if not ok or not cloneOrFailure or not cloneOrFailure:IsA("Model") then
		warnOnce("arena:clone", "could not clone " .. Config.Tutorial.ArenaName .. ": " .. tostring(cloneOrFailure))
		return false, nil
	end
	arenaClone = cloneOrFailure
	arenaClone.Name = "TutorialArena_Client_" .. tostring(player.UserId)
	arenaClone.Parent = Workspace
	local cameraPoint = arenaClone:FindFirstChild("CameraPoint", true)
	if not cameraPoint or not cameraPoint:IsA("BasePart") then
		warnOnce("arena:camera", string.format("%s.CameraPoint is missing or not a BasePart; arena children: %s", Config.Tutorial.ArenaName, childNames(arenaClone)))
		return false, nil
	end
	if not fillNameTags() then return false, nil end
	makeAvatarClone()
	return true, cameraPoint.CFrame
end

local function buildParticipantsPayload(): {{[string]: any}}
	local payload = {}
	for _, participant in ipairs(localParticipants) do
		table.insert(payload, {
			id = participant.Id,
			name = participant.Name,
			userId = if participant.Id == "T_YOU" then player.UserId else nil,
			isBot = participant.IsBot,
			score = participant.Score,
		})
	end
	return payload
end

local function validGridCard(cardId: any): boolean
	return type(cardId) == "string" and localCardsById[cardId] ~= nil
end

local function emitRuleOptions(cardId: string, token: number)
	if not active or exiting or token ~= flowToken or not tutorialData or not uiController then return end
	local card = localCardsById[cardId]
	if not card then return end
	pickedCardId = cardId
	local options = shuffleCopy(tutorialData.Options)
	uiController.Emit("RuleOptions", {
		options = options,
		endsAt = Workspace:GetServerTimeNow() + Config.Tutorial.NoTimeout,
		lockedCard = table.clone(card),
	})
	advanceTo("Rule")
end

local function onTutorialSend(name: string, payload: any)
	if not active or exiting or not tutorialData then return end
	local token = flowToken
	if name == "LockCard" then
		local cardId = if type(payload) == "table" then payload.cardId else nil
		if not validGridCard(cardId) then
			uiController.Emit("CardLockAck", { ok = false })
			return
		end
		pickedCardId = cardId
		uiController.Emit("CardLockAck", { ok = true, cardId = cardId })
		emitRuleOptions(cardId, token)
	elseif name == "SubmitRule" then
		local optionId = if type(payload) == "table" then payload.optionId else nil
		local optionIsValid = false
		for _, option in ipairs(tutorialData.Options) do
			if option.id == optionId then optionIsValid = true; break end
		end
		if not optionIsValid then
			uiController.Emit("RuleLockAck", { ok = false })
			return
		end
		chosenOptionId = optionId
		uiController.Emit("RuleLockAck", { ok = true, optionId = optionId })
		schedule(Config.UI.Stagger.Step, token, function()
			local results = resolveResults()
			if #results == 0 then
				exitTutorial("error", true, false)
				return
			end
			updateParticipantScores(results)
			revealResult = results[1]
			uiController.Emit("RoundReveal", {
				round = 1,
				isPractice = false,
				ruleText = tutorialData.RuleText,
				correctOptionId = tutorialData.CorrectOptionId,
				results = results,
				endsAt = Workspace:GetServerTimeNow() + Config.Tutorial.NoTimeout,
			})
			local body = string.format("Your card was %s (%s); your rule was %s. You earned %d points.",
				if revealResult.valid then "valid" else "not valid",
				tostring(revealResult.rarity),
				if revealResult.ruleCorrect then "correct" else "incorrect",
				revealResult.points)
			advanceTo("Reveal", body, "BadgeRow")
		end)
	end
end

local function onNextActivated()
	if not active or exiting or not currentCoachStep or not tutorialData then return end
	local stepIndex = getStepIndex(currentCoachStep)
	local step = if stepIndex then tutorialData.Coach.Steps[stepIndex] else nil
	if not step or step.advance ~= "next" then return end
	if currentCoachStep == "Welcome" then
		local token = flowToken
		local now = Workspace:GetServerTimeNow()
		local introEndsAt = now + Config.Tutorial.IntroSeconds
		local pickEndsAt = introEndsAt + Config.Tutorial.NoTimeout
		currentIntroEndsAt = introEndsAt
		uiController.Emit("RoundStart", {
			round = 1,
			totalRounds = 1,
			isPractice = false,
			green = table.clone(tutorialData.Green),
			red = table.clone(tutorialData.Red),
			grid = table.clone(tutorialData.Grid),
			introEndsAt = introEndsAt,
			pickEndsAt = pickEndsAt,
		})
		advanceTo("Examples")
	elseif currentCoachStep == "Reveal" then
		beginGrow(flowToken)
	elseif currentCoachStep == "Grow" then
		advanceTo("Finish")
	elseif currentCoachStep == "Finish" then
		exitTutorial("finished", true, true)
	end
end

local function showConfirm(context: string)
	if not active or not confirmFrame then return end
	confirmContext = context
	if confirmFrame:IsA("GuiObject") then confirmFrame.Visible = true end
	openFrame(confirmFrame)
end

local function onCancelPrompt()
	if not active or currentState ~= "Prompt" then return end
	currentState = "PromptConfirm"
	setCancelEnabled(false)
	if Config.Tutorial.PauseCountdownOnConfirm == true and promptEndsAt then
		pausedRemaining = math.max(0, promptEndsAt - Workspace:GetServerTimeNow())
		stopPromptTimer()
	end
	showConfirm("Prompt")
end

local function onConfirmNo()
	if not active or not confirmContext then return end
	local context = confirmContext
	confirmContext = nil
	closeFrame(confirmFrame)
	if context == "Prompt" and currentState == "PromptConfirm" then
		currentState = "Prompt"
		setCancelEnabled(true)
		if Config.Tutorial.PauseCountdownOnConfirm == true and pausedRemaining then
			local remaining = pausedRemaining
			pausedRemaining = nil
			startPromptCountdown(Workspace:GetServerTimeNow() + remaining, flowToken)
		end
	elseif context == "Tutorial" and currentState == "Running" then
		openFrame(coachFrame)
	end
end

local function onConfirmYes()
	if not active or not confirmContext then return end
	local context = confirmContext
	confirmContext = nil
	if context == "Prompt" then
		exitTutorial("skipped", false, true)
	else
		exitTutorial("skipped", true, true)
	end
end

local function refreshProgress(seconds: number)
	if not promptEndsAt then return end
	local remaining = math.max(0, promptEndsAt - Workspace:GetServerTimeNow())
	setPromptText(seconds)
	updateProgress(remaining)
	playSound("Tick")
end

local function runFallbackPromptTimer(endsAt: number, token: number)
	local function tick()
		if token ~= flowToken or not active or exiting or promptEndsAt ~= endsAt then return end
		local remaining = math.max(0, endsAt - Workspace:GetServerTimeNow())
		local seconds = math.ceil(remaining)
		refreshProgress(seconds)
		if remaining <= 0 then beginTutorial(token); return end
		local waitTime = math.min(Config.UI.Stagger.MobileStep, remaining)
		schedule(waitTime, token, tick)
	end
	tick()
end

startPromptCountdown = function(endsAt: number, token: number)
	promptEndsAt = endsAt
	progressDuration = math.max(0, endsAt - Workspace:GetServerTimeNow())
	if progressFill and progressBaseSize then
		progressFill.Size = UDim2.new(0, 0, progressBaseSize.Y.Scale, progressBaseSize.Y.Offset)
	end
	if uiController and titleLabel and type(uiController.StartTimer) == "function" then
		uiController.StartTimer(titleLabel, endsAt, {
			Pulse = false,
			Format = function(seconds: number) return string.gsub(Config.Tutorial.Text.JoinTitle, "{s}", tostring(math.max(0, seconds))) end,
			OnTick = refreshProgress,
			OnDone = function()
				if token == flowToken and active and promptEndsAt == endsAt then beginTutorial(token) end
			end,
		})
	else
		runFallbackPromptTimer(endsAt, token)
	end
end

function TutorialController.SetDependencies(controller: any, animator: any, sounds: any)
	uiController = controller
	uiAnimator = animator
	soundController = sounds
end

local function closePromptAndConfirm()
	stopPromptTimer()
	closeFrame(promptFrame, true)
	closeFrame(confirmFrame, true)
	closeFrame(coachFrame, true)
	if fadeFrame then
		fadeFrame.Active = false
		pcall(function() fadeFrame.Interactable = false end)
		fadeFrame.Visible = false
		fadeFrame.BackgroundTransparency = fadeBaseTransparency
	end
end

local function finishExit(token: number, toastText: string?, emitEnded: boolean)
	if token ~= flowToken then return end
	if emitEnded and matchEmitted and uiController and type(uiController.Emit) == "function" then
		uiController.Emit("MatchEnded", {})
	end
	matchEmitted = false
	if tutorialModeSet and uiController and type(uiController.SetTutorialMode) == "function" then
		uiController.SetTutorialMode(false)
	end
	tutorialModeSet = false
	clearHighlight()
	cancelTweens()
	if growConnection then growConnection:Disconnect(); growConnection = nil end
	if arenaClone then arenaClone:Destroy(); arenaClone = nil end
	avatarClone = nil
	disconnectCharacterListener()
	restoreControls()
	setFrameVisible(promptFrame, false)
	setFrameVisible(confirmFrame, false)
	setFrameVisible(coachFrame, false)
	if uiController and type(uiController.SetState) == "function" then uiController.SetState("Lobby", true) end
	if toastText and uiController and type(uiController.Toast) == "function" then uiController.Toast(toastText) end
	active = false
	promptActive = false
	exiting = false
	currentState = "Idle"
	confirmContext = nil
	currentCoachStep = nil
	currentCoachIndex = 0
	pickedCardId = nil
	chosenOptionId = nil
	revealResult = nil
	localParticipants = {}
	localCardsById = {}
	if fadeFrame and fadeFrame.Parent then
		if toastText then
			fadeFrame.Visible = true
			fadeFrame.BackgroundTransparency = 0
			fadeFrame.Active = true
			local fadeIn = addTween(TweenService:Create(fadeFrame, TweenInfo.new(math.max(0, Config.Tutorial.FadeTime)), { BackgroundTransparency = fadeBaseTransparency }))
			fadeIn:Play()
			fadeIn.Completed:Once(function()
				removeTween(fadeIn)
				if token == flowToken and fadeFrame and fadeFrame.Parent then
					fadeFrame.Visible = false
					fadeFrame.Active = false
					pcall(function() fadeFrame.Interactable = false end)
				end
			end)
		else
			fadeFrame.Visible = false
			fadeFrame.BackgroundTransparency = fadeBaseTransparency
		end
	end
end

exitTutorial = function(reason: string, withFade: boolean, showToast: boolean)
	if exiting then return end
	if not active and currentState == "Idle" then return end
	exiting = true
	active = false
	promptActive = false
	currentState = "Exiting"
	flowToken += 1
	local token = flowToken
	cancelScheduled()
	stopPromptTimer()
	closePromptAndConfirm()
	clearHighlight()
	cancelTweens()
	if growConnection then growConnection:Disconnect(); growConnection = nil end
	if uiController and type(uiController.SetState) == "function" then uiController.SetState("Lobby", true) end
	local toastText: string? = nil
	if showToast then
		if reason == "skipped" then toastText = Config.Tutorial.Text.Skipped
		elseif reason == "finished" then toastText = "Step on a pad to play"
		else toastText = string.format("%s tutorial ended. Step on a pad to play", Config.Game.DisplayName) end
	end
	if withFade and fadeFrame and fadeFrame.Parent then
		fadeFrame.Visible = true
		fadeFrame.Active = true
		pcall(function() fadeFrame.Interactable = true end)
		fadeFrame.BackgroundTransparency = fadeBaseTransparency
		local fadeOut = addTween(TweenService:Create(fadeFrame, TweenInfo.new(math.max(0, Config.Tutorial.FadeTime)), { BackgroundTransparency = 0 }))
		fadeOut:Play()
		fadeOut.Completed:Once(function(playbackState)
			removeTween(fadeOut)
			if token ~= flowToken then return end
			if playbackState == Enum.PlaybackState.Completed then finishExit(token, toastText, true)
			else finishExit(token, toastText, true) end
		end)
	else
		finishExit(token, toastText, true)
	end
end

local function abortSilently()
	if not active or exiting then return end
	exitTutorial("aborted", false, false)
end

local function beginTutorial(token: number)
	if token ~= flowToken or not active or exiting or currentState == "Running" then return end
	currentState = "Running"
	promptActive = false
	stopPromptTimer()
	setCancelEnabled(true)
	closeFrame(promptFrame)
	closeFrame(confirmFrame)
	connectCharacterListener()
	disableControls()
	if uiController and type(uiController.SetTutorialMode) == "function" then
		uiController.SetTutorialMode(true, onTutorialSend, abortSilently)
		tutorialModeSet = true
	end
	task.spawn(function()
		local ok, failure = pcall(runTutorial, token)
		if not ok and token == flowToken and active then
			warnOnce("run:error", string.format("tutorial flow failed: %s", tostring(failure)))
			exitTutorial("error", true, true)
		end
	end)
end

runTutorial = function(token: number)
	if not active or token ~= flowToken then return end
	if not fadeFrame or not fadeFrame.Parent then error("TutorialFade is missing") end
	fadeFrame.Visible = true
	fadeFrame.Active = true
	pcall(function() fadeFrame.Interactable = true end)
	fadeFrame.BackgroundTransparency = fadeBaseTransparency
	local fadeOut = addTween(TweenService:Create(fadeFrame, TweenInfo.new(math.max(0, Config.Tutorial.FadeTime)), { BackgroundTransparency = 0 }))
	fadeOut:Play()
	fadeOut.Completed:Wait()
	removeTween(fadeOut)
	if token ~= flowToken or not active then return end

	local arenaOk, cameraCFrame = cloneLocalArena()
	if not arenaOk or not cameraCFrame then
		exitTutorial("error", false, true)
		return
	end
	if not uiController or type(uiController.Emit) ~= "function" then error("UIController.Emit is unavailable") end
	matchEmitted = true
	uiController.Emit("MatchStarted", {
		mode = "Bots",
		arenaName = "Tutorial",
		cameraCFrame = cameraCFrame,
		totalRounds = 1,
		you = "T_YOU",
		participants = buildParticipantsPayload(),
	})
	emitScoreUpdate()
	if token ~= flowToken or not active then return end
	local fadeIn = addTween(TweenService:Create(fadeFrame, TweenInfo.new(math.max(0, Config.Tutorial.FadeTime)), { BackgroundTransparency = fadeBaseTransparency }))
	fadeIn:Play()
	fadeIn.Completed:Wait()
	removeTween(fadeIn)
	if token ~= flowToken or not active then return end
	fadeFrame.Visible = false
	fadeFrame.Active = false
	pcall(function() fadeFrame.Interactable = false end)
	currentState = "Running"
	setCurrentCoachStep("Welcome")
end

local function stepSkipTutorial()
	if not active or exiting or currentState ~= "Running" then return end
	if confirmBodyLabel then confirmBodyLabel.Text = Config.Tutorial.Text.ConfirmBody end
	showConfirm("Tutorial")
end

local function onFocusLayerChanged()
	if not active or exiting or not focusLayer or not focusLayer.Visible then return end
	advanceTo("Focus")
end

local function startPrompt()
	if not initialized or not enabledByGui or handled or active or Config.Tutorial.Enabled ~= true then return end
	if player:GetAttribute("InMatch") == true then handled = true; return end
	if not uiController or type(uiController.GetState) ~= "function" or uiController.GetState() ~= "Lobby" then handled = true; return end
	flowToken += 1
	local token = flowToken
	active = true
	promptActive = true
	exiting = false
	currentState = "Prompt"
	handled = true
	pausedRemaining = nil
	confirmContext = nil
	if titleLabel then titleLabel.Text = string.gsub(Config.Tutorial.Text.JoinTitle, "{s}", tostring(Config.Tutorial.JoinCountdown)) end
	if subLabel then subLabel.Text = Config.Tutorial.Text.JoinSub end
	if questionLabel then questionLabel.Text = Config.Tutorial.Text.ConfirmQuestion end
	if confirmBodyLabel then confirmBodyLabel.Text = Config.Tutorial.Text.ConfirmBody end
	if cancelButton and cancelButton:IsA("TextButton") then cancelButton.Text = Config.Tutorial.Text.Cancel end
	if yesButton and yesButton:IsA("TextButton") then yesButton.Text = Config.Tutorial.Text.Yes end
	if noButton and noButton:IsA("TextButton") then noButton.Text = Config.Tutorial.Text.No end
	if progressFill and progressBaseSize then progressFill.Size = UDim2.new(0, 0, progressBaseSize.Y.Scale, progressBaseSize.Y.Offset) end
	connectCharacterListener()
	disableControls()
	if uiController and type(uiController.SetTutorialMode) == "function" then
		uiController.SetTutorialMode(true, nil, abortSilently)
		tutorialModeSet = true
	end
	openFrame(promptFrame)
	startPromptCountdown(Workspace:GetServerTimeNow() + math.max(0, Config.Tutorial.JoinCountdown), token)
end

beginGrow = function(token: number)
	if not active or exiting or token ~= flowToken then return end
	if uiController and type(uiController.SetState) == "function" then uiController.SetState("Grow") end
	emitScoreUpdate()
	local pillarsFolder = arenaClone and arenaClone:FindFirstChild("Pillars")
	if not pillarsFolder then
		exitTutorial("error", true, true)
		return
	end
	local tweenInfo = TweenInfo.new(math.max(0, Config.Pillars.GrowTime), Config.UI.Open.Style, Config.UI.Open.Direction)
	local remaining = #localParticipants
	local growthFinished = false
	local function finishGrowth()
		if growthFinished or token ~= flowToken or not active then return end
		growthFinished = true
		if growConnection then growConnection:Disconnect(); growConnection = nil end
		cancelScheduled()
		for _, participant in ipairs(localParticipants) do
			local part = pillarsFolder:FindFirstChild("Pillar_" .. tostring(participant.PillarIndex))
			local tag = part and findChild(part, "NameTag")
			local scoreLabel = textObject(tag, "ScoreLabel")
			if scoreLabel then scoreLabel.Text = tostring(participant.Score) end
		end
		advanceTo("Grow")
	end
	if avatarClone then growConnection = RunService.Heartbeat:Connect(updateAvatarPosition) end
	if remaining == 0 then finishGrowth(); return end
	for _, participant in ipairs(localParticipants) do
		local pillar = pillarsFolder:FindFirstChild("Pillar_" .. tostring(participant.PillarIndex))
		if not pillar or not pillar:IsA("BasePart") then
			remaining -= 1
			continue
		end
		local bottom = pillar.Position.Y - pillar.Size.Y * 0.5
		local height = math.clamp(Config.Pillars.BaseHeight + participant.Score * Config.Pillars.StudsPerPoint, Config.Pillars.BaseHeight, Config.Pillars.MaxHeight)
		local targetSize = Vector3.new(pillar.Size.X, height, pillar.Size.Z)
		local targetCFrame = CFrame.new(pillar.Position.X, bottom + height * 0.5, pillar.Position.Z) * pillar.CFrame.Rotation
		local tween = addTween(TweenService:Create(pillar, tweenInfo, { Size = targetSize, CFrame = targetCFrame }))
		tween.Completed:Once(function(playbackState)
			removeTween(tween)
			if playbackState ~= Enum.PlaybackState.Completed then return end
			remaining -= 1
			if remaining <= 0 then finishGrowth() end
		end)
		tween:Play()
	end
	schedule(Config.Pillars.GrowTime + Config.UI.Stagger.Max, token, finishGrowth)
end


function TutorialController.Init(screenGui: ScreenGui)
	for _, connection in ipairs(connections) do connection:Disconnect() end
	table.clear(connections)
	for _, subscription in ipairs(eventSubscriptions) do
		if subscription and type(subscription.Disconnect) == "function" then subscription:Disconnect() end
	end
	table.clear(eventSubscriptions)
	gui = screenGui
	initialized = true
	local dataModule = script.Parent:WaitForChild("TutorialData", 5)
	if not dataModule or not dataModule:IsA("ModuleScript") then
		warnOnce("data:missing", string.format("TutorialData ModuleScript is missing; Controllers children: %s", childNames(script.Parent)))
		enabledByGui = false
		return
	end
	local dataOk, dataResult = pcall(require, dataModule)
	if not dataOk or type(dataResult) ~= "table" then
		warnOnce("data:require", "TutorialData could not be loaded: " .. tostring(dataResult))
		enabledByGui = false
		return
	end
	tutorialData = dataResult

	local promptCandidate = findChild(gui, "TutorialPrompt")
	promptFrame = if promptCandidate and promptCandidate:IsA("GuiObject") then promptCandidate else nil
	local confirmCandidate = findChild(gui, "TutorialConfirm")
	confirmFrame = if confirmCandidate and confirmCandidate:IsA("GuiObject") then confirmCandidate else nil
	local coachCandidate = findChild(gui, "TutorialCoach")
	coachFrame = if coachCandidate and coachCandidate:IsA("GuiObject") then coachCandidate else nil

	local title = requireObject(promptFrame, "TitleLabel", "TutorialPrompt.TitleLabel", "TextLabel")
	local cancel = requireObject(promptFrame, "CancelButton", "TutorialPrompt.CancelButton", "GuiButton")
	local panel = requireObject(confirmFrame, "Panel", "TutorialConfirm.Panel", "GuiObject")
	local yes = requireObject(panel, "YesButton", "TutorialConfirm.Panel.YesButton", "GuiButton")
	local no = requireObject(panel, "NoButton", "TutorialConfirm.Panel.NoButton", "GuiButton")
	local coachStep = requireObject(coachFrame, "StepLabel", "TutorialCoach.StepLabel", "TextLabel")
	local coachBody = requireObject(coachFrame, "BodyLabel", "TutorialCoach.BodyLabel", "TextLabel")
	local next = requireObject(coachFrame, "NextButton", "TutorialCoach.NextButton", "GuiButton")
	local skip = requireObject(coachFrame, "SkipButton", "TutorialCoach.SkipButton", "GuiButton")
	if not promptFrame then warnOnce("gui:TutorialPrompt", string.format("TutorialPrompt is missing; ScreenGui children: %s", childNames(gui))) end
	if not confirmFrame then warnOnce("gui:TutorialConfirm", string.format("TutorialConfirm is missing; ScreenGui children: %s", childNames(gui))) end
	if not coachFrame then warnOnce("gui:TutorialCoach", string.format("TutorialCoach is missing; ScreenGui children: %s", childNames(gui))) end
	local fadeCandidate = findChild(gui, "TutorialFade")
	fadeFrame = if fadeCandidate and fadeCandidate:IsA("GuiObject") then fadeCandidate else nil
	if not title or not cancel or not panel or not yes or not no or not coachStep or not coachBody or not next or not skip or not fadeFrame then
		if not fadeFrame then warnOnce("gui:TutorialFade", string.format("TutorialFade is missing; ScreenGui children: %s", childNames(gui))) end
		enabledByGui = false
		return
	end

	titleLabel = title :: TextLabel
	cancelButton = cancel :: GuiButton
	confirmPanel = panel :: GuiObject
	yesButton = yes :: GuiButton
	noButton = no :: GuiButton
	stepLabel = coachStep :: TextLabel
	coachBodyLabel = coachBody :: TextLabel
	nextButton = next :: GuiButton
	skipButton = skip :: GuiButton
	subLabel = textObject(promptFrame, "SubLabel")
	questionLabel = textObject(confirmPanel, "QuestionLabel")
	confirmBodyLabel = textObject(confirmPanel, "BodyLabel")
	local progressCandidate = findChild(promptFrame, "ProgressFill")
	progressFill = if progressCandidate and progressCandidate:IsA("GuiObject") then progressCandidate else nil
	if progressFill then
		progressBaseSize = progressFill.Size
		if uiAnimator and type(uiAnimator.SnapshotDesign) == "function" then uiAnimator.SnapshotDesign(progressFill) end
	end
	fadeBaseTransparency = fadeFrame.BackgroundTransparency
	if uiAnimator and type(uiAnimator.SnapshotDesign) == "function" then uiAnimator.SnapshotDesign(fadeFrame) end
	fadeFrame.Visible = false
	fadeFrame.Active = false
	pcall(function() fadeFrame.Interactable = false end)
	focusLayer = (findChild(gui, "FocusLayer") :: any)
	lockInButton = (findChild(gui, "LockInButton") :: any)
	if focusLayer and focusLayer:IsA("GuiObject") then
		focusLayerConnection = focusLayer:GetPropertyChangedSignal("Visible"):Connect(onFocusLayerChanged)
		table.insert(connections, focusLayerConnection)
	end
	for _, button in ipairs({ cancelButton, yesButton, noButton, nextButton, skipButton }) do
		if uiAnimator and type(uiAnimator.BindButton) == "function" then uiAnimator.BindButton(button) end
	end
	setCancelEnabled(true)
	setFrameVisible(promptFrame, false)
	setFrameVisible(confirmFrame, false)
	setFrameVisible(coachFrame, false)
	setFrameVisible(fadeFrame, false)
	if confirmFrame then confirmFrame.Active = true end
	if yesButton:IsA("TextButton") then yesButton.Text = Config.Tutorial.Text.Yes end
	if noButton:IsA("TextButton") then noButton.Text = Config.Tutorial.Text.No end
	if cancelButton:IsA("TextButton") then cancelButton.Text = Config.Tutorial.Text.Cancel end
	if skipButton:IsA("TextButton") then skipButton.Text = tutorialData.Coach.Skip end
	if nextButton:IsA("TextButton") then nextButton.Text = tutorialData.Coach.Next end
	table.insert(connections, cancelButton.Activated:Connect(onCancelPrompt))
	table.insert(connections, yesButton.Activated:Connect(onConfirmYes))
	table.insert(connections, noButton.Activated:Connect(onConfirmNo))
	table.insert(connections, nextButton.Activated:Connect(onNextActivated))
	table.insert(connections, skipButton.Activated:Connect(stepSkipTutorial))
	table.insert(connections, script.Destroying:Connect(function() TutorialController.Destroy() end))

	if uiController and type(uiController.Listen) == "function" then
		for _, remoteName in ipairs({ "PadStatus", "BotSetup", "MatchStarted" }) do
			local subscription = uiController.Listen(remoteName, function(payload: any, isReal: boolean)
				if not isReal or not promptActive then return end
				if remoteName == "MatchStarted" then
					abortSilently()
				elseif remoteName == "PadStatus" and type(payload) == "table" and payload.state ~= "Hidden" then
					abortSilently()
				elseif remoteName == "BotSetup" and type(payload) == "table" and payload.show == true then
					abortSilently()
				end
			end, { TutorialSafety = true })
			if subscription then table.insert(eventSubscriptions, subscription) end
		end
	end
end

function TutorialController.Start()
	if started then return end
	started = true
	if not initialized or not enabledByGui or Config.Tutorial.Enabled ~= true then handled = true; return end
	startGeneration += 1
	local generation = startGeneration
	task.spawn(function()
		if not game:IsLoaded() then game.Loaded:Wait() end
		if generation ~= startGeneration or not initialized then return end
		while not player.Character do
			player.CharacterAdded:Wait()
			if generation ~= startGeneration or not initialized then return end
		end
		task.wait(math.max(0, Config.Tutorial.StartDelay))
		if generation == startGeneration and initialized then startPrompt() end
	end)
end

function TutorialController.IsRunning(): boolean
	return active and currentState == "Running" and not exiting
end

function TutorialController.Destroy()
	startGeneration += 1
	if active or exiting then exitTutorial("destroyed", false, false) end
	cancelScheduled()
	stopPromptTimer()
	for _, connection in ipairs(connections) do connection:Disconnect() end
	table.clear(connections)
	for _, subscription in ipairs(eventSubscriptions) do
		if subscription and type(subscription.Disconnect) == "function" then subscription:Disconnect() end
	end
	table.clear(eventSubscriptions)
	gui = nil
	initialized = false
end

return TutorialController
