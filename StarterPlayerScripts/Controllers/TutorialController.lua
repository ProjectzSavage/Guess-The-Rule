local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local TutorialController = {}
local player = Players.LocalPlayer
local controllerFolder = script.Parent
local TutorialSpotlight = require(controllerFolder:WaitForChild("TutorialSpotlight"))
local RoundUI = require(controllerFolder:WaitForChild("RoundUI"))

local uiController: any = nil
local uiAnimator: any = nil
local soundController: any = nil
local tutorialData: {[string]: any}? = nil
local gui: ScreenGui? = nil
local promptFrame: GuiObject? = nil
local confirmFrame: GuiObject? = nil
local confirmPanel: GuiObject? = nil
local coachFrame: GuiObject? = nil
local fadeFrame: GuiObject? = nil
local titleLabel: TextLabel? = nil
local subLabel: TextLabel? = nil
local cancelButton: GuiButton? = nil
local questionLabel: TextLabel? = nil
local confirmBodyLabel: TextLabel? = nil
local yesButton: GuiButton? = nil
local noButton: GuiButton? = nil
local progressFill: GuiObject? = nil
local progressBaseSize: UDim2? = nil
local progressTween: Tween? = nil
local stepLabel: TextLabel? = nil
local coachBodyLabel: TextLabel? = nil
local nextButton: GuiButton? = nil
local skipButton: GuiButton? = nil
local connections: {RBXScriptConnection} = {}
local subscriptions: {any} = {}
local scheduledThreads: {thread} = {}
local activeTweens: {Tween} = {}
local warned: {[string]: boolean} = {}
local started = false
local initialized = false
local enabledByGui = true
local active = false
local promptActive = false
local exiting = false
local tutorialModeSet = false
local matchEmitted = false
local currentState = "Idle"
local confirmContext: string? = nil
local confirmStepToken: number? = nil
local flowToken = 0
local stepToken = 0
local preparationToken = 0
local promptEndsAt: number? = nil
local coachIndex = 0
local currentStep: {[string]: any}? = nil
local currentStepId: string? = nil
local selectedCardId: string? = nil
local selectedOptionId: string? = nil
local tutorialResult: {[string]: any}? = nil
local localParticipants: {{[string]: any}} = {}
local cardsById: {[string]: {[string]: any}} = {}
local prepared: {[string]: any}? = nil
local activeArena: Model? = nil
local activeAvatar: Model? = nil
local prepareCharacterConnection: RBXScriptConnection? = nil
local focusSubscription: any = nil
local bindStepEventListener: ((number?) -> ())? = nil
local coachMoveTween: Tween? = nil
local coachViewportConnection: RBXScriptConnection? = nil
local savedCoachSize: UDim2? = nil
local savedCoachPosition: UDim2? = nil
local savedCoachAnchor: Vector2? = nil
local fadeBaseTransparency = 1
local promptBaseSize: UDim2? = nil
local tutorialZeroClock: number? = nil
local exitGeneration = 0
local roundOptionsReady = false
local transitionRunning = false
local roundStartEmitted = false
local activeOptionOrder: {{[string]: any}} = {}
local promptTick: (number, number) -> ()
local PrepareTutorial: (number) -> ()
local beginTutorialAtZero: (number) -> ()
local runPreparedTutorial: (number) -> ()
local goToStep: (number, number?, string?) -> ()
local advanceToEvent: (string) -> ()
local onTutorialSend: (string, any) -> ()
local exitTutorial: (string, boolean, boolean) -> ()
local abortSilently: () -> ()
local beginGrow: (number) -> ()
local onNextActivated: (number?) -> ()
local updateCoachPlacement: () -> ()

local function warnOnce(key: string, message: string)
	if warned[key] then return end
	warned[key] = true
	warn(string.format("%s: %s", Config.Game.DisplayName, message))
end

local function debugTutorial(label: string)
	if Config.Debug.Tutorial ~= true then return end
	local elapsed = if tutorialZeroClock then os.clock() - tutorialZeroClock
		elseif promptEndsAt then Workspace:GetServerTimeNow() - promptEndsAt
		else 0
	print(string.format("%s: [Tutorial +%.3fs] %s", Config.Game.DisplayName, elapsed, label))
end

local function tutorialTimeline(label: string)
	if Config.Debug.Tutorial ~= true then return end
	print(string.format("%s: [Tutorial os.clock=%.6f] %s", Config.Game.DisplayName, os.clock(), label))
end

local function warnStepFailure(stepId: string, phase: string, failure: any)
	warnOnce("step:" .. stepId .. ":" .. phase, string.format("%s failed for step %s:\n%s", phase, stepId, tostring(failure)))
end

local function childNames(parent: Instance?): string
	if not parent then return "<parent missing>" end
	local names = {}
	for _, child in ipairs(parent:GetChildren()) do table.insert(names, child.Name) end
	table.sort(names)
	return if #names == 0 then "<none>" else table.concat(names, ", ")
end

local function findChild(parent: Instance?, name: string): Instance?
	if not parent then return nil end
	return parent:FindFirstChild(name)
end

local function requireGui(parent: Instance?, name: string, path: string, className: string): Instance?
	local object = findChild(parent, name)
	if not object or not object:IsA(className) then
		warnOnce("gui:" .. path, string.format("TutorialController requires %s; parent children: %s", path, childNames(parent)))
		return nil
	end
	return object
end

local function findText(parent: Instance?, name: string): TextLabel?
	local object = findChild(parent, name)
	if object and object:IsA("TextLabel") then return object end
	return nil
end

local function setInteractable(object: GuiObject?, value: boolean)
	if not object then return end
	pcall(function() object.Interactable = value end)
end

local function setButtonEnabled(button: GuiButton?, enabled: boolean)
	if not button then return end
	button.Active = enabled
	button.AutoButtonColor = enabled
	setInteractable(button, enabled)
end

local function setVisible(frame: GuiObject?, visible: boolean)
	if frame and frame.Parent then frame.Visible = visible end
end

local function setRootZ(frame: GuiObject?, value: number)
	if not frame then return end
	frame.ZIndex = value
	for _, descendant in ipairs(frame:GetDescendants()) do
		if descendant:IsA("GuiObject") then descendant.ZIndex = value + 1 end
	end
end

local function enforceCoachLayer()
	if not coachFrame then return end
	if gui and coachFrame.Parent ~= gui then coachFrame.Parent = gui end
	coachFrame.ZIndex = Config.Tutorial.ZIndex.Coach
	for _, descendant in ipairs(coachFrame:GetDescendants()) do
		if descendant:IsA("GuiObject") and descendant.ZIndex < Config.Tutorial.ZIndex.Coach + 1 then
			descendant.ZIndex = Config.Tutorial.ZIndex.Coach + 1
		end
	end
	coachFrame.Active = true
	setInteractable(coachFrame, true)
end

local function addTween(tween: Tween): Tween
	table.insert(activeTweens, tween)
	tween.Completed:Once(function()
		local index = table.find(activeTweens, tween)
		if index then table.remove(activeTweens, index) end
	end)
	return tween
end

local function cancelTweenList()
	local pending = table.clone(activeTweens)
	table.clear(activeTweens)
	for _, tween in ipairs(pending) do pcall(function() tween:Cancel() end) end
	if progressTween then pcall(function() progressTween:Cancel() end); progressTween = nil end
	if coachMoveTween then
		pcall(function() coachMoveTween:Cancel() end)
		coachMoveTween = nil
	end
end

local function cancelScheduled()
	local pending = table.clone(scheduledThreads)
	table.clear(scheduledThreads)
	for _, thread in ipairs(pending) do pcall(task.cancel, thread) end
end

local function schedule(delaySeconds: number, token: number, callback: () -> ())
	local scheduled: thread
	scheduled = task.delay(math.max(0, delaySeconds), function()
		local index = table.find(scheduledThreads, scheduled)
		if index then table.remove(scheduledThreads, index) end
		if token ~= flowToken or not active or exiting then return end
		local ok, failure = pcall(callback)
		if not ok then
			warnOnce("scheduled:error", "tutorial step callback failed: " .. tostring(failure))
			exitTutorial("error", true, true)
		end
	end)
	table.insert(scheduledThreads, scheduled)
	return scheduled
end

local function playSound(name: string)
	if soundController and type(soundController.Play) == "function" then soundController.Play(name) end
end

local function targetChildNames(parent: Instance?): string
	if not parent then return "<no ancestor>" end
	local ok, children = pcall(function()
		local names = {}
		for _, child in ipairs(parent:GetChildren()) do table.insert(names, child.Name) end
		table.sort(names)
		return if #names > 0 then table.concat(names, ", ") else "<none>"
	end)
	return if ok then children else "<ancestor unavailable>"
end

local targetPaths: {[string]: {Screen: string, Path: {string}}} = {
	GreenPanel = { Screen = "RoundScreen", Path = { "ExamplesPanel", "GreenPanel" } },
	RedPanel = { Screen = "RoundScreen", Path = { "ExamplesPanel", "RedPanel" } },
	ExamplesPanel = { Screen = "RoundScreen", Path = { "ExamplesPanel" } },
	LockInButton = { Screen = "RoundScreen", Path = { "LockInButton" } },
	ReturnButton = { Screen = "RoundScreen", Path = { "FocusLayer", "ReturnButton" } },
	FocusHint = { Screen = "RoundScreen", Path = { "FocusLayer", "FocusHint" } },
	RuleOptionsContainer = { Screen = "RulePanel", Path = { "RuleOptionsContainer" } },
	BadgeRow = { Screen = "RevealScreen", Path = { "BadgeRow" } },
	PointsLabel = { Screen = "RevealScreen", Path = { "PointsLabel" } },
	ResultsList = { Screen = "RevealScreen", Path = { "ResultsList" } },
	GridPanel = { Screen = "RoundScreen", Path = { "GridPanel" } },
	GridContainer = { Screen = "RoundScreen", Path = { "GridPanel", "Container" } },
	RulePanel = { Screen = "RulePanel", Path = {} },
}

local uniqueTargetNames = {
	GreenPanel = true,
	RedPanel = true,
	ExamplesPanel = true,
	LockInButton = true,
	ReturnButton = true,
	FocusHint = true,
	BadgeRow = true,
	PointsLabel = true,
	ResultsList = true,
	RuleOptionsContainer = true,
}

local function screenRoot(screenName: string): Instance?
	if not gui then return nil end
	local screen = gui:FindFirstChild(screenName)
	if screen then return screen end
	local hud = gui:FindFirstChild("MatchHUD")
	return hud and hud:FindFirstChild(screenName) or nil
end

local function pathText(screenName: string, parts: {string}): string
	local prefix = "GuessTheRuleGui."
	if gui and not gui:FindFirstChild(screenName) and gui:FindFirstChild("MatchHUD") then prefix ..= "MatchHUD." end
	local suffix = if #parts > 0 then "." .. table.concat(parts, ".") else ""
	return prefix .. screenName .. suffix
end

local function targetAccessor(name: string): Instance?
	if name == "ReturnButton" then return RoundUI.GetReturnButton() end
	if name == "FocusHint" then return RoundUI.GetFocusHint() end
	if name == "GridPanel" then return RoundUI.GetGridPanel() end
	if name == "GridContainer" then return RoundUI.GetGridContainer() end
	if name == "FocusLayer" then return RoundUI.GetFocusLayer() end
	return nil
end

local function resolveGuiTarget(name: string): (Instance?, string, string)
	local config = targetPaths[name]
	if not config then return nil, "GuessTheRuleGui." .. name, "<no configured screen>" end
	local triedPath = pathText(config.Screen, config.Path)
	local accessorValue = targetAccessor(name)
	if accessorValue and gui and accessorValue:IsDescendantOf(gui) then
		return accessorValue, triedPath, targetChildNames(accessorValue.Parent)
	end

	local screen = screenRoot(config.Screen)
	local lastExisting: Instance? = if screen then screen else gui
	if screen then
		if #config.Path == 0 and screen:IsA("GuiObject") then
			return screen, triedPath, targetChildNames(screen.Parent)
		end
		local object: Instance? = screen
		for _, part in ipairs(config.Path) do
			local child = object and object:FindFirstChild(part)
			if not child then break end
			object = child
			lastExisting = child
		end
		if object and object ~= screen and object:IsA("GuiObject") then
			return object, triedPath, targetChildNames(object.Parent)
		end
		if uniqueTargetNames[name] then
			local matches = {}
			for _, descendant in ipairs(screen:GetDescendants()) do
				if descendant.Name == name then table.insert(matches, descendant) end
			end
			if #matches == 1 and matches[1]:IsA("GuiObject") then
				return matches[1], triedPath, targetChildNames(matches[1].Parent)
			end
		end
	end
	return nil, triedPath, targetChildNames(lastExisting)
end

local function resolveTargetInfo(name: string): (GuiObject?, string, string)
	if name == "@GuideCard" then
		local id = if tutorialData then tutorialData.GuideCardId else "<missing-id>"
		local parent = RoundUI.GetGridContainer()
		local path = (if parent then parent:GetFullName() else "GuessTheRuleGui.RoundScreen.GridPanel.Container") .. ".CardId=" .. tostring(id)
		local value = RoundUI.GetGridCard(id)
		return if value and value:IsA("GuiObject") then value else nil, path, targetChildNames(parent)
	elseif name == "@GuideOption" then
		local id = if tutorialData then tutorialData.GuideOptionId else "<missing-id>"
		local value = RoundUI.GetRuleOption(id)
		local container = resolveGuiTarget("RuleOptionsContainer")
		local basePath = if container then container:GetFullName() else pathText("RulePanel", { "RuleOptionsContainer" })
		local path = basePath .. ".OptionId=" .. tostring(id)
		return if value and value:IsA("GuiObject") then value else nil, path, targetChildNames(container)
	elseif name == "@FocusCard" then
		local value = RoundUI.GetFocusCard()
		local path = if value then value:GetFullName() else "GuessTheRuleGui.RoundScreen.FocusLayer.FocusedCardClone"
		return if value and value:IsA("GuiObject") then value else nil, path, targetChildNames(RoundUI.GetFocusLayer())
	end
	local value, path, children = resolveGuiTarget(name)
	return if value and value:IsA("GuiObject") then value else nil, path, children
end

local function auditTutorialTargets()
	if Config.Debug.Tutorial ~= true then return end
	for name in pairs(targetPaths) do
		local target, path = resolveGuiTarget(name)
		local found = target ~= nil and target:IsA("GuiObject")
		local fullName = if found then target:GetFullName() else "<none>"
		local visible = if found then tostring((target :: GuiObject).Visible) else "<none>"
		local position = if found then tostring((target :: GuiObject).AbsolutePosition) else "<none>"
		local size = if found then tostring((target :: GuiObject).AbsoluteSize) else "<none>"
		print(string.format("%s: [Tutorial] audit target=%s found=%s path=%s fullName=%s Visible=%s AbsolutePosition=%s AbsoluteSize=%s", Config.Game.DisplayName, name, if found then "yes" else "no", path, fullName, visible, position, size))
	end
end

local function scrollIntoView(guiObject: GuiObject)
	local scroller: ScrollingFrame? = nil
	local ancestor = guiObject.Parent
	while ancestor do
		if ancestor:IsA("ScrollingFrame") then scroller = ancestor; break end
		ancestor = ancestor.Parent
	end
	if not scroller or not guiObject.Parent then return end
	local margin = 8
	local viewportLeft = scroller.AbsolutePosition.X + margin
	local viewportTop = scroller.AbsolutePosition.Y + margin
	local viewportRight = scroller.AbsolutePosition.X + scroller.AbsoluteSize.X - margin
	local viewportBottom = scroller.AbsolutePosition.Y + scroller.AbsoluteSize.Y - margin
	local objectLeft = guiObject.AbsolutePosition.X
	local objectTop = guiObject.AbsolutePosition.Y
	local objectRight = objectLeft + guiObject.AbsoluteSize.X
	local objectBottom = objectTop + guiObject.AbsoluteSize.Y
	local dx = if objectLeft < viewportLeft then objectLeft - viewportLeft elseif objectRight > viewportRight then objectRight - viewportRight else 0
	local dy = if objectTop < viewportTop then objectTop - viewportTop elseif objectBottom > viewportBottom then objectBottom - viewportBottom else 0
	if dx == 0 and dy == 0 then return end
	local maximum = scroller.AbsoluteCanvasSize - scroller.AbsoluteWindowSize
	local desired = scroller.CanvasPosition + Vector2.new(dx, dy)
	scroller.CanvasPosition = Vector2.new(math.clamp(desired.X, 0, math.max(0, maximum.X)), math.clamp(desired.Y, 0, math.max(0, maximum.Y)))
end

local function getStepIndex(stepId: string): number?
	if not tutorialData then return nil end
	for index, step in ipairs(tutorialData.Coach.Steps) do
		if step.id == stepId then return index end
	end
	return nil
end

local function resolvedSpotlightTargets(step: {[string]: any}, activeStepToken: number): {any}
	local result: {any} = {}
	local spot = step.spot
	if not spot or type(spot.targets) ~= "table" then return result end
	local targetNames = spot.targets
	if step.id == "Points" then
		local pointsLabel = resolveGuiTarget("PointsLabel")
		local visible = pointsLabel ~= nil and pointsLabel:IsA("GuiObject")
		local ancestor: Instance? = pointsLabel
		while visible and ancestor do
			if ancestor:IsA("GuiObject") and not ancestor.Visible then visible = false; break end
			if ancestor == gui then break end
			ancestor = ancestor.Parent
		end
		local targetName = if visible then "PointsLabel" else "ResultsList"
		targetNames = { targetName }
		print(string.format("%s: [Tutorial] Points highlight target=%s reason=%s", Config.Game.DisplayName, targetName, if visible then "PointsLabel visible" else "PointsLabel not visible; ResultsList fallback"))
	end
	for _, targetName in ipairs(targetNames) do
		if type(targetName) == "string" then
			local stableName = targetName
			table.insert(result, {
				token = stableName,
				resolve = function() return resolveTargetInfo(stableName) end,
				path = function() local _, path = resolveTargetInfo(stableName); return path end,
				children = function() local _, _, names = resolveTargetInfo(stableName); return names end,
				stepToken = activeStepToken,
			})
		end
	end
	return result
end

local function substituteText(text: string): string
	local scoring = Config.Scoring
	local rarityName = "no rarity bonus"
	local validResult = "not valid"
	local ruleResult = "wrong"
	if tutorialResult then
		validResult = if tutorialResult.valid then "valid" else "not valid"
		if tutorialResult.valid then
			rarityName = string.lower(tostring(tutorialResult.rarity))
		end
		ruleResult = if tutorialResult.ruleCorrect then "right" else "wrong"
	end
	local values: {[string]: any} = {
		game = Config.Game.DisplayName,
		valid = scoring.Valid,
		uncommon = scoring.Uncommon,
		rare = scoring.Rare,
		legendary = scoring.Legendary,
		rule = scoring.Rule,
		rarity = rarityName,
		validResult = validResult,
		ruleResult = ruleResult,
	}
	return string.gsub(text, "{([%w_]+)}", function(key: string)
		local value = values[key]
		return if value == nil then "{" .. key .. "}" else tostring(value)
	end)
end

local function animateProgressCountdown(duration: number)
	if not progressFill or not progressBaseSize then return end
	if progressTween then progressTween:Cancel(); progressTween = nil end
	local base = progressBaseSize
	local emptySize = UDim2.new(0, 0, base.Y.Scale, base.Y.Offset)
	progressFill.Size = base
	if duration <= 0 then
		progressFill.Size = emptySize
		return
	end
	local tween = TweenService:Create(progressFill, TweenInfo.new(duration, Enum.EasingStyle.Linear, Enum.EasingDirection.Out), { Size = emptySize })
	progressTween = addTween(tween)
	tween.Completed:Once(function()
		if progressTween == tween then progressTween = nil end
	end)
	tween:Play()
end

local function updatePromptSeconds(seconds: number)
	if titleLabel then
		titleLabel.Text = string.gsub(Config.Tutorial.Text.JoinTitle, "{s}", tostring(math.max(0, seconds)))
	end
end

local function animateFade(value: number, token: number, callback: (() -> ())?)
	local frame = fadeFrame
	if not frame or not frame.Parent or token ~= flowToken then return end
	frame.Visible = true
	frame.Active = value < fadeBaseTransparency
	setInteractable(frame, value < fadeBaseTransparency)
	if Config.UI.Enabled ~= true or Config.UI.ReducedMotion == true or Config.Tutorial.FadeTime <= 0 then
		frame.BackgroundTransparency = value
		if callback and token == flowToken then callback() end
		return
	end
	local tween = addTween(TweenService:Create(frame, TweenInfo.new(Config.Tutorial.FadeTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = value }))
	tween.Completed:Once(function(playbackState)
		if token ~= flowToken then return end
		if playbackState == Enum.PlaybackState.Completed then
			if callback then callback() end
		end
	end)
	tween:Play()
end

local function setFrameClosed(frame: GuiObject?)
	if not frame then return end
	frame.Active = false
	setInteractable(frame, false)
	if uiAnimator and type(uiAnimator.Close) == "function" then
		uiAnimator.Close(frame, true)
	else
		frame.Visible = false
	end
end

local function openPrompt()
	if not promptFrame then return end
	promptFrame.Visible = true
	promptFrame.Active = true
	setInteractable(promptFrame, true)
	if uiAnimator and type(uiAnimator.Open) == "function" then uiAnimator.Open(promptFrame) end
end

local function setCountdownButtonText(button: GuiButton?, text: string)
	if button and button:IsA("TextButton") then button.Text = text end
end

local function cancelPreparedCharacterConnection()
	if prepareCharacterConnection then
		prepareCharacterConnection:Disconnect()
		prepareCharacterConnection = nil
	end
end

local function destroyPreparedRecord(record: {[string]: any}?)
	if not record then return end
	record.Cancelled = true
	cancelPreparedCharacterConnection()
	if record.Arena and record.Arena.Parent then record.Arena:Destroy()
	elseif record.Arena then record.Arena:Destroy() end
	if record.ReadySignal then
		pcall(function() record.ReadySignal:Destroy() end)
		record.ReadySignal = nil
	end
end

local function clearPrepared()
	preparationToken += 1
	local record = prepared
	prepared = nil
	if record and not record.Used then destroyPreparedRecord(record) end
	cancelPreparedCharacterConnection()
end

local function makeAvatarClone(character: Model, arena: Model): Model?
	local oldArchivable = character.Archivable
	local clone: Model? = nil
	local ok, failure = pcall(function()
		character.Archivable = true
		clone = character:Clone()
	end)
	pcall(function() character.Archivable = oldArchivable end)
	if not ok or not clone then
		warnOnce("avatar:clone", "could not clone the tutorial avatar: " .. tostring(failure))
		return nil
	end
	clone.Name = "TutorialAvatar_Client"
	for _, descendant in ipairs(clone:GetDescendants()) do
		if descendant:IsA("Script") or descendant:IsA("LocalScript") or descendant:IsA("ModuleScript") then
			descendant:Destroy()
		elseif descendant:IsA("BasePart") then
			descendant.Anchored = true
			pcall(function() descendant.CanCollide = false end)
			pcall(function() descendant.CanTouch = false end)
			pcall(function() descendant.CanQuery = false end)
		end
	end
	local humanoid = clone:FindFirstChildWhichIsA("Humanoid", true)
	if humanoid then humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end
	clone.Parent = arena
	return clone
end

local function placeAvatar(arena: Model, avatar: Model?)
	if not avatar or not avatar.Parent then return end
	local pillars = arena:FindFirstChild("Pillars")
	local pillar = pillars and pillars:FindFirstChild("Pillar_1")
	local rootPart = avatar:FindFirstChild("HumanoidRootPart")
	local humanoid = avatar:FindFirstChildWhichIsA("Humanoid", true)
	if not pillar or not pillar:IsA("BasePart") or not rootPart or not rootPart:IsA("BasePart") or not humanoid then return end
	local position = pillar.Position + Vector3.new(0, pillar.Size.Y * 0.5 + humanoid.HipHeight + rootPart.Size.Y * 0.5, 0)
	avatar:PivotTo(CFrame.new(position) * avatar:GetPivot().Rotation)
end

local function replacePreparedAvatar(record: {[string]: any}, character: Model)
	if prepared ~= record or record.Cancelled or record.Used or not record.Arena then return end
	if record.Avatar then record.Avatar:Destroy(); record.Avatar = nil end
	if Config.Tutorial.ShowAvatar == true then
		record.Avatar = makeAvatarClone(character, record.Arena)
		placeAvatar(record.Arena, record.Avatar)
	end
end

local function buildParticipants(record: {[string]: any}, pillars: Folder)
	local botCount = math.max(0, math.floor(Config.Tutorial.BotCount))
	local maxCount = botCount + 1
	local participants = {
		{ Id = "T_YOU", Name = player.DisplayName, IsBot = false, Score = 0, PillarIndex = 1 },
	}
	local botNames = table.clone(Config.Bots.Names)
	local rng = Random.new()
	for index = #botNames, 2, -1 do
		local other = rng:NextInteger(1, index)
		botNames[index], botNames[other] = botNames[other], botNames[index]
	end
	for index = 1, botCount do
		table.insert(participants, {
			Id = "T_B" .. tostring(index),
			Name = botNames[index] or string.format("Bot %d", index),
			IsBot = true,
			Score = 0,
			PillarIndex = index + 1,
		})
	end
	for _, child in ipairs(pillars:GetChildren()) do
		local index = tonumber(string.match(child.Name, "^Pillar_(%d+)$"))
		if index and index > maxCount then child:Destroy() end
	end
	for index = 1, maxCount do
		local part = pillars:FindFirstChild("Pillar_" .. tostring(index))
		if not part or not part:IsA("BasePart") then
			error(string.format("%s.Pillars.Pillar_%d is missing or not a BasePart", Config.Tutorial.ArenaName, index))
		end
		part.Anchored = true
		local bottom = part.Position.Y - part.Size.Y * 0.5
		part.Size = Vector3.new(part.Size.X, Config.Pillars.BaseHeight, part.Size.Z)
		part.Position = Vector3.new(part.Position.X, bottom + Config.Pillars.BaseHeight * 0.5, part.Position.Z)
		local tag = findChild(part, "NameTag")
		local nameLabel = findText(tag, "NameLabel")
		local scoreLabel = findText(tag, "ScoreLabel")
		if nameLabel then nameLabel.Text = participants[index].Name end
		if scoreLabel then scoreLabel.Text = "0" end
	end
	record.Participants = participants
	record.Pillars = pillars
end

PrepareTutorial = function(token: number)
	local record = prepared
	if not record or record.Token ~= token or record.Cancelled then return end
	local localArena: Model? = nil
	local ok, failure = pcall(function()
		local tutorialFolder = ReplicatedStorage:WaitForChild("Tutorial", Config.Tutorial.PrepareTimeout)
		if not tutorialFolder then error("ReplicatedStorage.Tutorial did not arrive before timeout") end
		local template = tutorialFolder:WaitForChild(Config.Tutorial.ArenaName, Config.Tutorial.PrepareTimeout)
		if not template or not template:IsA("Model") then error("ReplicatedStorage.Tutorial." .. Config.Tutorial.ArenaName .. " is missing or not a Model") end
		local cloneOk, cloneResult = pcall(function() return template:Clone() end)
		if not cloneOk or not cloneResult or not cloneResult:IsA("Model") then error("could not clone " .. Config.Tutorial.ArenaName .. ": " .. tostring(cloneResult)) end
		localArena = cloneResult
		localArena.Name = "TutorialArena_Client_" .. tostring(player.UserId)
		localArena.Parent = nil
		record.Arena = localArena
		local cameraPoint = localArena:FindFirstChild("CameraPoint", true)
		if not cameraPoint or not cameraPoint:IsA("BasePart") then error(Config.Tutorial.ArenaName .. ".CameraPoint is missing or not a BasePart") end
		local pillars = localArena:FindFirstChild("Pillars")
		if not pillars or not pillars:IsA("Folder") then error(Config.Tutorial.ArenaName .. ".Pillars folder is missing") end
		buildParticipants(record, pillars)
		record.CameraCFrame = cameraPoint.CFrame
		record.CardsById = {}
		for _, card in ipairs(tutorialData.Grid) do record.CardsById[card.id] = card end
		if Config.Tutorial.ShowAvatar == true and player.Character then
			record.Avatar = makeAvatarClone(player.Character, localArena)
			placeAvatar(localArena, record.Avatar)
		end
		record.Payloads = {
			Green = table.clone(tutorialData.Green),
			Red = table.clone(tutorialData.Red),
			Grid = table.clone(tutorialData.Grid),
			Options = table.clone(tutorialData.Options),
		}
	end)
	if prepared ~= record or record.Cancelled or token ~= preparationToken then
		if localArena then localArena:Destroy() end
		return
	end
	if not ok then
		record.Failure = tostring(failure)
		warnOnce("prepare:failed", "tutorial prebuild failed: " .. tostring(failure))
	end
	record.Ready = true
	debugTutorial(if record.Failure then "preparation failed" else "preparation ready")
	if localArena then
		local preloadJob = task.spawn(function()
			local preloadOk, preloadFailure = pcall(function() ContentProvider:PreloadAsync({ localArena :: Model }) end)
			record.Preloaded = preloadOk
			record.PreloadFailure = if preloadOk then nil else tostring(preloadFailure)
		end)
		record.PreloadJob = preloadJob
	end
	if record.ReadySignal then record.ReadySignal:Fire() end
end

local function beginPreparation()
	debugTutorial("preparation started")
	preparationToken += 1
	local token = preparationToken
	local record = {
		Token = token,
		Ready = false,
		Cancelled = false,
		Used = false,
		ReadySignal = Instance.new("BindableEvent"),
	}
	prepared = record
	cancelPreparedCharacterConnection()
	prepareCharacterConnection = player.CharacterAdded:Connect(function(character)
		if prepared == record and not record.Used and not record.Cancelled then
			task.spawn(replacePreparedAvatar, record, character)
		end
	end)
	task.spawn(PrepareTutorial, token)
end

local function waitForPrepared(token: number): (boolean, string?)
	local deadline = os.clock() + math.max(0, Config.Tutorial.PrepareTimeout)
	while active and not exiting and token == flowToken do
		local record = prepared
		if record and record.Ready then
			if record.Failure then return false, record.Failure end
			return true, nil
		end
		if os.clock() >= deadline then return false, "tutorial preparation exceeded its ready timeout" end
		task.wait(0.025)
	end
	return false, "tutorial start was cancelled"
end

local function sortedParticipants(): {{[string]: any}}
	local values = table.clone(localParticipants)
	table.sort(values, function(left, right)
		if left.Score == right.Score then return left.Id < right.Id end
		return left.Score > right.Score
	end)
	for rank, participant in ipairs(values) do participant.Rank = rank end
	return values
end

local function emitScoreUpdate()
	if not uiController or type(uiController.Emit) ~= "function" then return end
	local standings = {}
	for rank, participant in ipairs(sortedParticipants()) do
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
	local points = 0
	if valid then
		points += Config.Scoring.Valid
		if rarity == Config.Rarity.Uncommon then points += Config.Scoring.Uncommon
		elseif rarity == Config.Rarity.Rare then points += Config.Scoring.Rare
		elseif rarity == Config.Rarity.Legendary then points += Config.Scoring.Legendary end
	end
	if ruleCorrect then points += Config.Scoring.Rule end
	return points
end

local function buildResult(id: string, name: string, isBot: boolean, card: {[string]: any}, valid: boolean, rarity: string, ruleCorrect: boolean): {[string]: any}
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
		total = points,
	}
end

local function resolveResults(): {{[string]: any}}
	if not tutorialData or not prepared and not activeArena or not selectedCardId or not selectedOptionId then return {} end
	local cards = if activeArena then cardsById else if prepared then prepared.CardsById else {}
	local selected = cards[selectedCardId]
	if not selected then return {} end
	local data = tutorialData
	local results = {}
	local rarity = data.RarityByCardId[selectedCardId] or Config.Rarity.None
	local valid = rarity ~= Config.Rarity.None
	table.insert(results, buildResult("T_YOU", player.DisplayName, false, selected, valid, rarity, selectedOptionId == data.CorrectOptionId))
	for index, bot in ipairs(data.BotResults) do
		local card = cards[bot.gridCardId]
		if card then
			local participant = localParticipants[index + 1]
			table.insert(results, buildResult(bot.id, participant and participant.Name or (Config.Bots.Names[index] or "Bot"), true, card, bot.valid, bot.rarity, bot.ruleCorrect))
		end
	end
	return results
end

local function updateScores(results: {{[string]: any}})
	local points: {[string]: number} = {}
	for _, result in ipairs(results) do points[result.id] = result.points end
	for _, participant in ipairs(localParticipants) do
		participant.Score = points[participant.Id] or participant.Score
	end
end

local function currentStepTargets(step: {[string]: any}, activeStepToken: number): {any}
	return resolvedSpotlightTargets(step, activeStepToken)
end

local function rectOverlaps(a: {X: number, Y: number, W: number, H: number}, b: {X: number, Y: number, W: number, H: number}): boolean
	return a.X < b.X + b.W and a.X + a.W > b.X and a.Y < b.Y + b.H and a.Y + a.H > b.Y
end

local function targetContainsName(step: {[string]: any}, name: string): boolean
	local spot = step.spot
	if not spot or type(spot.targets) ~= "table" then return false end
	return table.find(spot.targets, name) ~= nil
end

local function overlapArea(a: {X: number, Y: number, W: number, H: number}, b: {X: number, Y: number, W: number, H: number}): number
	local width = math.max(0, math.min(a.X + a.W, b.X + b.W) - math.max(a.X, b.X))
	local height = math.max(0, math.min(a.Y + a.H, b.Y + b.H) - math.max(a.Y, b.Y))
	return width * height
end

updateCoachPlacement = function()
	if not coachFrame or not coachFrame.Parent or not gui then return end
	if Config.Tutorial.Coach.Movable ~= true then
		if coachMoveTween then coachMoveTween:Cancel(); coachMoveTween = nil end
		return
	end
	local spotlightRoot = gui:FindFirstChild("TutorialSpotlight")
	if not spotlightRoot or not spotlightRoot:IsA("GuiObject") then return end
	local viewport = spotlightRoot.AbsoluteSize
	if viewport.X <= 0 or viewport.Y <= 0 then return end
	local margin = math.max(0, Config.Tutorial.Coach.Margin)
	local maxWidth = math.max(1, Config.Tutorial.Coach.MaxWidth)
	local baseSize = savedCoachSize or coachFrame.Size
	local wantedWidth = baseSize.X.Scale * viewport.X + baseSize.X.Offset
	local wantedHeight = baseSize.Y.Scale * viewport.Y + baseSize.Y.Offset
	local width = math.max(1, math.min(wantedWidth, maxWidth, viewport.X - margin * 2))
	local height = math.max(1, math.min(wantedHeight, viewport.Y - margin * 2))
	coachFrame.Size = UDim2.fromOffset(width, height)
	coachFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	local hole = TutorialSpotlight.GetHoleRect()
	local holeExpanded = if hole then {
		X = hole.X - margin,
		Y = hole.Y - margin,
		W = hole.W + margin * 2,
		H = hole.H + margin * 2,
	} else nil
	local candidates = {
		{ X = (viewport.X - width) * 0.5, Y = viewport.Y - height - margin },
		{ X = (viewport.X - width) * 0.5, Y = margin },
		{ X = margin, Y = viewport.Y - height - margin },
		{ X = viewport.X - width - margin, Y = viewport.Y - height - margin },
	}
	local lockTarget = resolveTargetInfo("LockInButton")
	local lockRect: {X: number, Y: number, W: number, H: number}? = nil
	if lockTarget and not targetContainsName(currentStep or {}, "LockInButton") then
		local origin = spotlightRoot.AbsolutePosition
		lockRect = {
			X = lockTarget.AbsolutePosition.X - origin.X - margin,
			Y = lockTarget.AbsolutePosition.Y - origin.Y - margin,
			W = lockTarget.AbsoluteSize.X + margin * 2,
			H = lockTarget.AbsoluteSize.Y + margin * 2,
		}
	end
	local chosen: {X: number, Y: number}? = nil
	local leastConflict: {X: number, Y: number}? = nil
	local leastConflictScore = math.huge
	for _, candidate in ipairs(candidates) do
		local clamped = {
			X = math.clamp(candidate.X, margin, math.max(margin, viewport.X - margin - width)),
			Y = math.clamp(candidate.Y, margin, math.max(margin, viewport.Y - margin - height)),
		}
		local fits = candidate.X >= margin and candidate.Y >= margin
			and candidate.X + width <= viewport.X - margin
			and candidate.Y + height <= viewport.Y - margin
		local rect = { X = clamped.X, Y = clamped.Y, W = width, H = height }
		local clearHole = not holeExpanded or not rectOverlaps(rect, holeExpanded)
		local clearLock = not lockRect or not rectOverlaps(rect, lockRect)
		local conflictScore = (if holeExpanded then overlapArea(rect, holeExpanded) else 0)
			+ (if lockRect then overlapArea(rect, lockRect) else 0)
		if not fits then conflictScore += viewport.X * viewport.Y end
		if conflictScore < leastConflictScore then
			leastConflictScore = conflictScore
			leastConflict = clamped
		end
		if fits and clearHole and clearLock then chosen = candidate; break end
	end
	if not chosen then chosen = leastConflict or candidates[1] end
	local x = math.clamp(chosen.X + width * 0.5, margin + width * 0.5, math.max(margin + width * 0.5, viewport.X - margin - width * 0.5))
	local y = math.clamp(chosen.Y + height * 0.5, margin + height * 0.5, math.max(margin + height * 0.5, viewport.Y - margin - height * 0.5))
	local position = UDim2.fromOffset(x, y)
	if coachMoveTween then coachMoveTween:Cancel(); coachMoveTween = nil end
	if Config.UI.Enabled == true and Config.UI.ReducedMotion ~= true and Config.Tutorial.Coach.MoveTime > 0 then
		coachMoveTween = addTween(TweenService:Create(coachFrame, TweenInfo.new(Config.Tutorial.Coach.MoveTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = position }))
		coachMoveTween:Play()
	else
		coachFrame.Position = position
	end
end

local function setNextButton(step: {[string]: any})
	if not nextButton or not tutorialData then return end
	local canAdvance = step.advance == "next"
	nextButton.Visible = canAdvance
	setButtonEnabled(nextButton, canAdvance)
	if nextButton:IsA("TextButton") then
		nextButton.Text = tostring(step.buttonText or (step.id == "Finish" and tutorialData.Coach.Finish or tutorialData.Coach.Next))
	end
end

local function showCoachStep(step: {[string]: any}, index: number, stepCount: number)
	if coachFrame then
		coachFrame.Visible = true
		coachFrame.Active = true
		setInteractable(coachFrame, true)
	end
	if stepLabel then
		local ok, failure = pcall(function() stepLabel.Text = string.format("STEP %d/%d", index, stepCount) end)
		if not ok then warnStepFailure(step.id, "coach step label", debug.traceback(tostring(failure), 2)) end
	end
	if coachBodyLabel then
		local ok, failure = xpcall(function()
			local body = substituteText(tostring(step.text or ""))
			coachBodyLabel.RichText = true
			coachBodyLabel.TextWrapped = true
			local shown = false
			if uiAnimator and type(uiAnimator.FadeText) == "function" then
				shown = pcall(uiAnimator.FadeText, coachBodyLabel, body)
			end
			if not shown then coachBodyLabel.Text = body end
		end, debug.traceback)
		if not ok then warnStepFailure(step.id, "coach body", failure) end
	end
	local nextOk, nextFailure = pcall(setNextButton, step)
	if not nextOk then
		warnStepFailure(step.id, "coach NextButton", debug.traceback(tostring(nextFailure), 2))
		if step.advance == "next" and nextButton then nextButton.Visible = true; setButtonEnabled(nextButton, true) end
	end
	if skipButton then
		pcall(function()
			skipButton.Visible = true
			setButtonEnabled(skipButton, true)
		end)
	end
	if coachFrame then
		coachFrame.Visible = true
		coachFrame.Active = true
		setInteractable(coachFrame, true)
	end
	enforceCoachLayer()
	if Config.Tutorial.Coach.Movable ~= true and coachFrame and uiAnimator and type(uiAnimator.Open) == "function" then
		pcall(uiAnimator.Open, coachFrame)
		coachFrame.Visible = true
	end
	playSound("TutorialStep")
	updateCoachPlacement()
	local camera = Workspace.CurrentCamera
	if camera and not coachViewportConnection then
		coachViewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			task.defer(updateCoachPlacement)
		end)
	end
end

local function emitTutorialRoundStartOnce()
	if roundStartEmitted then return end
	roundStartEmitted = true
	if not uiController or type(uiController.Emit) ~= "function" then error("UIController.Emit is unavailable for tutorial RoundStart") end
	local introEndsAt = Workspace:GetServerTimeNow() + Config.Tutorial.IntroSeconds
	local pickEndsAt = introEndsAt + Config.Tutorial.NoTimeout
	local payload = {
		round = 1,
		totalRounds = 1,
		isPractice = false,
		green = table.clone(tutorialData.Green),
		red = table.clone(tutorialData.Red),
		grid = table.clone(tutorialData.Grid),
		introEndsAt = introEndsAt,
		pickEndsAt = pickEndsAt,
	}
	uiController.Emit("RoundStart", payload)
end

local function debugRuleOptions()
	if Config.Debug.Tutorial ~= true or not tutorialData then return end
	local guideId = tutorialData.GuideOptionId
	local guideText = "<missing>"
	local expectedMatches = false
	for _, option in ipairs(activeOptionOrder) do
		if option.id == guideId then guideText = tostring(option.text); expectedMatches = option.text == tutorialData.RuleText end
	end
	print(string.format("%s: [Tutorial] Rule guide id=%s text=%s RuleText=%s matches=%s", Config.Game.DisplayName, tostring(guideId), guideText, tostring(tutorialData.RuleText), tostring(expectedMatches)))
	for _, option in ipairs(activeOptionOrder) do
		local object = RoundUI.GetRuleOption(option.id)
		local visible = "no-instance"
		local position = "none"
		local size = "none"
		local shownText = tostring(option.text)
		if object then
			visible = tostring(object.Visible)
			position = tostring(object.AbsolutePosition)
			size = tostring(object.AbsoluteSize)
			if object:IsA("TextButton") then shownText = object.Text
			else
				local label = object:FindFirstChildWhichIsA("TextLabel", true)
				if label then shownText = label.Text end
			end
		end
		print(string.format("%s: [Tutorial] Rule option id=%s text=%s Visible=%s AbsolutePosition=%s AbsoluteSize=%s", Config.Game.DisplayName, tostring(option.id), shownText, visible, position, size))
	end
end


local function debugRuleLayout()
	if Config.Debug.Tutorial ~= true then return end
	local container = resolveGuiTarget("RuleOptionsContainer")
	if not container or not container:IsA("GuiObject") then
		print(string.format("%s: [Tutorial] RuleOptionsContainer AbsoluteSize=missing", Config.Game.DisplayName))
		return
	end
	print(string.format("%s: [Tutorial] RuleOptionsContainer AbsoluteSize=%s", Config.Game.DisplayName, tostring(container.AbsoluteSize)))
	for _, option in ipairs(activeOptionOrder) do
		local object = RoundUI.GetRuleOption(option.id)
		print(string.format("%s: [Tutorial] RuleOption id=%s AbsoluteSize=%s", Config.Game.DisplayName, tostring(option.id), if object then tostring(object.AbsoluteSize) else "missing"))
	end
	local foundLayout = false
	for _, descendant in ipairs(container:GetDescendants()) do
		if descendant:IsA("UIListLayout") then
			foundLayout = true
			local layout = descendant :: UIListLayout
			print(string.format("%s: [Tutorial] Rule layout name=%s ClassName=UIListLayout FillDirection=%s HorizontalAlignment=%s VerticalAlignment=%s SortOrder=%s Padding=%s AbsoluteContentSize=%s Wraps=%s", Config.Game.DisplayName, layout.Name, tostring(layout.FillDirection), tostring(layout.HorizontalAlignment), tostring(layout.VerticalAlignment), tostring(layout.SortOrder), tostring(layout.Padding), tostring(layout.AbsoluteContentSize), tostring(layout.Wraps)))
		elseif descendant:IsA("UIGridLayout") then
			foundLayout = true
			local layout = descendant :: UIGridLayout
			print(string.format("%s: [Tutorial] Rule layout name=%s ClassName=UIGridLayout FillDirection=%s FillDirectionMaxCells=%d HorizontalAlignment=%s VerticalAlignment=%s SortOrder=%s CellSize=%s CellPadding=%s AbsoluteContentSize=%s StartCorner=%s", Config.Game.DisplayName, layout.Name, tostring(layout.FillDirection), layout.FillDirectionMaxCells, tostring(layout.HorizontalAlignment), tostring(layout.VerticalAlignment), tostring(layout.SortOrder), tostring(layout.CellSize), tostring(layout.CellPadding), tostring(layout.AbsoluteContentSize), tostring(layout.StartCorner)))
		end
	end
	if not foundLayout then print(string.format("%s: [Tutorial] Rule layout none under RuleOptionsContainer", Config.Game.DisplayName)) end
end
local function runStepSideEffects(step: {[string]: any}, previousStep: {[string]: any}?)
	if previousStep and previousStep.id == "Welcome" and step.id == "Green" then
		emitTutorialRoundStartOnce()
		auditTutorialTargets()
	end
	local isPickStep = step.id == "Pick" or step.id == "Review"
	if tutorialData and type(RoundUI.SetTutorialTargetIds) == "function" then RoundUI.SetTutorialTargetIds(tutorialData.GuideCardId, tutorialData.GuideOptionId) end
	if isPickStep and Config.Tutorial.LockPickToGuide == true and tutorialData then
		RoundUI.SetTutorialCardFilter(function(cardId: string): boolean return cardId == tutorialData.GuideCardId end)
	else
		RoundUI.SetTutorialCardFilter(nil)
	end
	if step.id == "Rule" and tutorialData and Config.Tutorial.LockRuleToGuide == true then
		RoundUI.SetTutorialOptionFilter(function(optionId: string): boolean return optionId == tutorialData.GuideOptionId end)
	else
		RoundUI.SetTutorialOptionFilter(nil)
	end
	if step.id == "Pick" and tutorialData then RoundUI.ScrollToCard(tutorialData.GuideCardId, false) end
	if step.id == "Rule" and tutorialData then
		debugRuleOptions()
		local expectedToken = stepToken
		local deadline = os.clock() + math.max(0, tonumber(Config.Tutorial.Spotlight.WaitTarget) or 0)
		task.spawn(function()
			while active and not exiting and stepToken == expectedToken and currentStep == step and os.clock() <= deadline do
				local option = RoundUI.GetRuleOption(tutorialData.GuideOptionId)
				if option and option:IsA("GuiObject") and option.Parent then
					scrollIntoView(option)
					return
				end
				RunService.Heartbeat:Wait()
				end
			end)
			task.delay(1, function()
				if active and not exiting and stepToken == expectedToken and currentStep == step then debugRuleLayout() end
			end)
		end
		if step.id == "Grow" and previousStep and previousStep.id == "Points" then beginGrow(flowToken) end
	if bindStepEventListener then bindStepEventListener(stepToken) end
end

local function forceStepUsable(step: {[string]: any}, token: number)
	if token ~= stepToken or not active or exiting then return end
	pcall(function()
		enforceCoachLayer()
		if coachFrame then
			if not coachFrame.Visible then coachFrame.Visible = true end
			if not coachFrame.Active then coachFrame.Active = true end
			setInteractable(coachFrame, true)
		end
		if skipButton and (not skipButton.Visible or not skipButton.Active) then
			skipButton.Visible = true
			setButtonEnabled(skipButton, true)
		end
		if step.advance == "next" and nextButton then
			nextButton.Visible = true
			setButtonEnabled(nextButton, true)
		end
	end)
end

goToStep = function(index: number, expectedToken: number?, requestedExitReason: string?)
	if transitionRunning or not active or exiting or not tutorialData then return end
	if expectedToken ~= nil and expectedToken ~= stepToken then return end
	if index < 1 then return end
	if index > #tutorialData.Coach.Steps then
		exitTutorial(requestedExitReason or (if currentStep and currentStep.id == "Finish" then "finished" else "skipped"), true, true)
		return
	end
	transitionRunning = true
	local previousStep = currentStep
	local step = tutorialData.Coach.Steps[index]
	stepToken += 1
	local currentStepToken = stepToken
	coachIndex = index
	currentStep = step
	currentStepId = step.id
	tutorialTimeline(string.format("goToStep begin step=%s index=%d token=%d", step.id, index, currentStepToken))
	local success, failure = xpcall(function()
		local hideOk, hideFailure = xpcall(function() TutorialSpotlight.Hide(true) end, debug.traceback)
		if not hideOk then warnStepFailure(step.id, "previous spotlight hide", hideFailure) end
		if currentStepToken ~= stepToken or not active or exiting then return end

		local coachOk, coachFailure = xpcall(function()
			showCoachStep(step, index, #tutorialData.Coach.Steps)
		end, debug.traceback)
		tutorialTimeline(string.format("coach text set step=%s token=%d", step.id, currentStepToken))
		if not coachOk then
			warnStepFailure(step.id, "coach update", coachFailure)
			forceStepUsable(step, currentStepToken)
		end
		if currentStepToken ~= stepToken or not active or exiting then return end

		local sideEffectsOk, sideEffectsFailure = xpcall(function()
			runStepSideEffects(step, previousStep)
		end, debug.traceback)
		if sideEffectsOk then
			tutorialTimeline(string.format("side effects success step=%s token=%d", step.id, currentStepToken))
		else
			tutorialTimeline(string.format("side effects failed step=%s token=%d", step.id, currentStepToken))
			warnStepFailure(step.id, "step side effects", sideEffectsFailure)
			forceStepUsable(step, currentStepToken)
		end
		if currentStepToken ~= stepToken or not active or exiting then return end

		tutorialTimeline(string.format("Spotlight.Show begin step=%s token=%d", step.id, currentStepToken))
		local showOk, showFailure = xpcall(function()
			local targetsForStep = currentStepTargets(step, currentStepToken)
			if Config.Debug.Tutorial == true and step.spot and type(step.spot.targets) == "table" then
				for _, tokenName in ipairs(step.spot.targets) do
					local resolved, targetPath, children = resolveTargetInfo(tokenName)
					print(string.format("%s: [Tutorial] audit step=%d target=%s path=%s resolved=%s", Config.Game.DisplayName, index, tokenName, targetPath, if resolved then "yes" else "no"))
					print(string.format("%s: [Tutorial] audit detail step=%d target=%s children=%s", Config.Game.DisplayName, index, tokenName, children))
				end
			end
			local spotOptions = if step.spot then table.clone(step.spot) else {
				Dim = 1,
				Block = false,
				Interactive = true,
				Ring = false,
				Pointer = false,
				Instant = true,
			}
			spotOptions.stepId = step.id
			spotOptions.stepToken = currentStepToken
			spotOptions.advance = step.advance
			spotOptions.onClipped = function(target: GuiObject) scrollIntoView(target) end
			spotOptions.targetPath = if step.id == "Pick" then "GuessTheRuleGui.MatchHUD.RoundScreen.GridPanel.Container" else table.concat((function()
				local paths = {}
				for _, targetName in ipairs(if step.spot then step.spot.targets else {}) do
					if type(targetName) == "string" then local _, path = resolveTargetInfo(targetName); table.insert(paths, path) end
				end
				return paths
			end)(), ", ")
			if step.id == "Pick" then
				spotOptions.marker = function() return RoundUI.GetGridCard(tutorialData.GuideCardId) end
			end
			spotOptions.coachRect = function()
				if not coachFrame or not coachFrame.Visible then return nil end
				return { X = coachFrame.AbsolutePosition.X, Y = coachFrame.AbsolutePosition.Y, W = coachFrame.AbsoluteSize.X, H = coachFrame.AbsoluteSize.Y }
			end

			TutorialSpotlight.Show(targetsForStep, spotOptions)
		end, debug.traceback)
		tutorialTimeline(string.format("Spotlight.Show end step=%s token=%d", step.id, currentStepToken))
		if not showOk then
			warnStepFailure(step.id, "Spotlight.Show", showFailure)
			forceStepUsable(step, currentStepToken)
		end

		if Config.Debug.Tutorial == true and step.id == "Welcome" then debugTutorial("Welcome visible") end
		task.delay(2, function()
			if currentStepToken ~= stepToken or not active or exiting then return end
			local current = currentStep
			if not current then return end
			local function snapshot(): {[string]: {[string]: string}}
				local function objectValues(object: GuiObject?): {[string]: string}
					if not object then return { Visible = "n/a", Active = "n/a", GroupTransparency = "n/a", ZIndex = "n/a", Position = "n/a" } end
					local groupTransparency = "n/a"
					if object:IsA("CanvasGroup") then groupTransparency = tostring((object :: CanvasGroup).GroupTransparency) end
					return { Visible = tostring(object.Visible), Active = tostring(object.Active), GroupTransparency = groupTransparency, ZIndex = tostring(object.ZIndex), Position = tostring(object.Position) }
				end
				return { Coach = objectValues(coachFrame), Next = objectValues(nextButton), Skip = objectValues(skipButton) }
			end
			local before = snapshot()
			local repaired = {}
			if coachFrame and not coachFrame.Visible then
				coachFrame.Visible = true
				table.insert(repaired, "coach")
			end
			if skipButton and not skipButton.Visible then
				skipButton.Visible = true
				table.insert(repaired, "skip")
			end
			if current.advance == "next" and nextButton then
				if not nextButton.Visible then nextButton.Visible = true; table.insert(repaired, "next-visible") end
				if not nextButton.Active then nextButton.Active = true; table.insert(repaired, "next-active") end
				local interactable = true
				pcall(function() interactable = nextButton.Interactable end)
				if not interactable then setInteractable(nextButton, true); table.insert(repaired, "next-interactable") end
			end
			if #repaired > 0 then
				local after = snapshot()
				local repairs = table.concat(repaired, ",")
				local function pair(group: string, property: string): string
					return string.format("%s=%s->%s", property, before[group][property], after[group][property])
				end
				print(string.format("%s: [Tutorial] watchdog step=%s changed=%s coach{%s %s %s %s %s} NextButton{%s %s} SkipButton{%s %s}", Config.Game.DisplayName, current.id, repairs, pair("Coach", "Visible"), pair("Coach", "Active"), pair("Coach", "GroupTransparency"), pair("Coach", "ZIndex"), pair("Coach", "Position"), pair("Next", "Visible"), pair("Next", "Active"), pair("Skip", "Visible"), pair("Skip", "Active")))
			end
		end)
	end, debug.traceback)
	transitionRunning = false
	if not success then
		warnStepFailure(step.id, "goToStep", failure)
		forceStepUsable(step, currentStepToken)
	end
end

advanceToEvent = function(eventName: string)
	if not active or exiting or not tutorialData then return end
	local eventStepIndex: number? = nil
	for index, step in ipairs(tutorialData.Coach.Steps) do
		if step.advance == "event" and step.event == eventName then eventStepIndex = index; break end
	end
	if not eventStepIndex then return end
	if coachIndex == eventStepIndex then goToStep(eventStepIndex + 1, stepToken) end
end

local function resolveStepIndexAfterNext(step: {[string]: any}): number?
	local index = getStepIndex(step.id)
	if not index then return nil end
	return index + 1
end

local function showConfirm(context: string)
	if not confirmFrame then return end
	confirmContext = context
	confirmStepToken = stepToken
	confirmFrame.Visible = true
	confirmFrame.Active = true
	setInteractable(confirmFrame, true)
	if uiAnimator and type(uiAnimator.Open) == "function" then uiAnimator.Open(confirmFrame) end
end

local function closePromptAtZero()
	if promptFrame then
		promptFrame.Active = false
		setInteractable(promptFrame, false)
		if uiAnimator and type(uiAnimator.Close) == "function" then uiAnimator.Close(promptFrame, false) else promptFrame.Visible = false end
	end
	if confirmFrame then
		confirmFrame.Active = false
		setInteractable(confirmFrame, false)
		if uiAnimator and type(uiAnimator.Close) == "function" then uiAnimator.Close(confirmFrame, false) else confirmFrame.Visible = false end
	end
	if coachFrame then coachFrame.Visible = false end
end

local function finishPromptCountdown(token: number)
	if token ~= flowToken or not active or exiting or not promptActive then return end
	promptActive = false
	promptEndsAt = nil
	if progressTween then progressTween:Cancel(); progressTween = nil end
	if progressFill and progressBaseSize then progressFill.Size = UDim2.new(0, 0, progressBaseSize.Y.Scale, progressBaseSize.Y.Offset) end
	currentState = "Starting"
	cancelScheduled()
	tutorialZeroClock = os.clock()
	debugTutorial("countdown zero")
	beginTutorialAtZero(token)
end

local function restoreFadeFrame()
	if not fadeFrame then return end
	fadeFrame.BackgroundTransparency = fadeBaseTransparency
	fadeFrame.Visible = false
	fadeFrame.Active = false
	setInteractable(fadeFrame, false)
end

local function destroyActiveArena()
	if activeArena then
		activeArena:Destroy()
		activeArena = nil
	end
	activeAvatar = nil
end

local function finishExit(token: number, toastText: string?, wasRealAbort: boolean)
	if token ~= flowToken then return end
	if matchEmitted and uiController and type(uiController.Emit) == "function" then
		uiController.Emit("MatchEnded", {})
	end
	matchEmitted = false
	if tutorialModeSet and uiController and type(uiController.SetTutorialMode) == "function" then uiController.SetTutorialMode(false) end
	tutorialModeSet = false
	if activeArena then destroyActiveArena() end
	clearPrepared()
	cancelPreparedCharacterConnection()
	if uiController and type(uiController.SetState) == "function" then uiController.SetState("Lobby", true) end
	if toastText and uiController and type(uiController.Toast) == "function" then uiController.Toast(toastText) end
	active = false
	promptActive = false
	exiting = false
	transitionRunning = false
	currentState = "Idle"
	confirmContext = nil
	confirmStepToken = nil
	currentStep = nil
	currentStepId = nil
	coachIndex = 0
	selectedCardId = nil
	selectedOptionId = nil
	tutorialResult = nil
	localParticipants = {}
	cardsById = {}
	activeOptionOrder = {}
	roundOptionsReady = false
	TutorialSpotlight.Hide(true)
	if coachFrame then
		coachFrame.Active = false
		setInteractable(coachFrame, false)
		coachFrame.Visible = false
		if Config.Tutorial.Coach.Movable == true then
			if savedCoachSize then coachFrame.Size = savedCoachSize end
			if savedCoachPosition then coachFrame.Position = savedCoachPosition end
			if savedCoachAnchor then coachFrame.AnchorPoint = savedCoachAnchor end
		end
	end
	if coachViewportConnection then coachViewportConnection:Disconnect(); coachViewportConnection = nil end
	restoreFadeFrame()
	cancelTweenList()
	if wasRealAbort then debugTutorial("real MatchStarted aborted tutorial") end
end

exitTutorial = function(reason: string, withFade: boolean, showToast: boolean)
	transitionRunning = false
	RoundUI.SetTutorialCardFilter(nil)
	RoundUI.SetTutorialOptionFilter(nil)
	roundStartEmitted = false
	if exiting then
		if reason == "destroyed" then
			flowToken += 1
			stepToken += 1
			preparationToken += 1
			cancelScheduled()
			cancelTweenList()
			TutorialSpotlight.Hide(true)
			finishExit(flowToken, nil, false)
		else
			TutorialSpotlight.Hide(true)
		end
		return
	end
	if not active and not prepared and not activeArena then
		TutorialSpotlight.Hide(true)
		return
	end
	exiting = true
	active = false
	promptActive = false
	currentState = "Exiting"
	flowToken += 1
	stepToken += 1
	preparationToken += 1
	local token = flowToken
	cancelScheduled()
	cancelTweenList()
	TutorialSpotlight.Hide(true)
	if focusSubscription and type(focusSubscription.Disconnect) == "function" then focusSubscription:Disconnect(); focusSubscription = nil end
	if promptFrame then promptFrame.Active = false; setInteractable(promptFrame, false) end
	if confirmFrame then confirmFrame.Active = false; setInteractable(confirmFrame, false) end
	if coachFrame then coachFrame.Active = false; setInteractable(coachFrame, false) end
	if skipButton then setButtonEnabled(skipButton, false) end
	if nextButton then setButtonEnabled(nextButton, false) end
	if uiController and type(uiController.SetTutorialMode) == "function" and tutorialModeSet then uiController.SetTutorialMode(false) end
	tutorialModeSet = false
	for _, frame in ipairs({ promptFrame, confirmFrame, coachFrame }) do
		if frame then
			if frame == coachFrame and Config.Tutorial.Coach.Movable ~= true then
				if uiAnimator and type(uiAnimator.Close) == "function" then uiAnimator.Close(frame, false) else frame.Visible = false end
			elseif uiAnimator and type(uiAnimator.Close) == "function" then uiAnimator.Close(frame, true)
			else frame.Visible = false end
		end
	end
	local toast: string? = nil
	if showToast then
		if reason == "skipped" then toast = Config.Tutorial.Text.Skipped
		elseif reason == "finished" then toast = "Step on a pad to play"
		elseif reason == "prepareFailed" then toast = "Tutorial could not start. Please try again."
		else toast = string.format("%s tutorial ended. Step on a pad to play", Config.Game.DisplayName) end
	end
	if withFade and fadeFrame and fadeFrame.Parent then
		fadeFrame.BackgroundTransparency = fadeBaseTransparency
		fadeFrame.Visible = true
		fadeFrame.Active = true
		setInteractable(fadeFrame, true)
		animateFade(0, token, function() finishExit(token, toast, reason == "realAbort") end)
	else
		finishExit(token, toast, reason == "realAbort")
	end
end

abortSilently = function()
	if active or prepared then exitTutorial("realAbort", false, false) end
end

local function onCancelPrompt()
	if not active or not promptActive or currentState ~= "Prompt" then return end
	if uiController and type(uiController.StopTimer) == "function" and titleLabel then uiController.StopTimer(titleLabel) end
	currentState = "PromptConfirm"
	setButtonEnabled(cancelButton, false)
	if questionLabel then questionLabel.Text = Config.Tutorial.Text.ConfirmQuestion end
	if confirmBodyLabel then confirmBodyLabel.Text = Config.Tutorial.Text.ConfirmBody end
	showConfirm("Prompt")
end

local function onConfirmNo()
	if not active or not confirmContext then return end
	local context = confirmContext
	confirmContext = nil
	confirmStepToken = nil
	setFrameClosed(confirmFrame)
	if context == "Prompt" and currentState == "PromptConfirm" then
		currentState = "Prompt"
		setButtonEnabled(cancelButton, true)
		if promptEndsAt then
			local remaining = math.max(0, promptEndsAt - Workspace:GetServerTimeNow())
			if remaining <= 0 then
				finishPromptCountdown(flowToken)
			elseif uiController and type(uiController.StartTimer) == "function" and titleLabel then
				uiController.StartTimer(titleLabel, promptEndsAt, {
					countdownKey = "TutorialJoin",
					SkipInitialCountdown = true,
					Format = function(seconds: number): string return string.gsub(Config.Tutorial.Text.JoinTitle, "{s}", tostring(math.max(0, seconds))) end,
					OnDone = function() finishPromptCountdown(flowToken) end,
				})
			end
		end
	elseif context == "Tutorial" and currentState == "Running" and coachFrame then
		coachFrame.Visible = true
	end
end

local function onConfirmYes()
	if not active or not confirmContext then return end
	local context = confirmContext
	confirmContext = nil
	local tokenAtConfirm = confirmStepToken
	confirmStepToken = nil
	if context == "Prompt" and currentState ~= "PromptConfirm" then return end
	if context == "Prompt" and uiController and type(uiController.StopTimer) == "function" and titleLabel then uiController.StopTimer(titleLabel) end
	if context == "Tutorial" and (currentState ~= "Running" or tokenAtConfirm ~= stepToken) then return end
	if context == "Tutorial" then
		goToStep(if tutorialData then #tutorialData.Coach.Steps + 1 else coachIndex + 1, tokenAtConfirm, "skipped")
	else
		exitTutorial("skipped", false, true)
	end
end

local function onSkipTutorial(expectedToken: number?)
	tutorialTimeline(string.format("SKIP clicked step=%s token=%d", tostring(currentStepId), stepToken))
	if expectedToken ~= nil and expectedToken ~= stepToken then return end
	if transitionRunning or not active or exiting or currentState ~= "Running" then return end
	if confirmBodyLabel then confirmBodyLabel.Text = Config.Tutorial.Text.ConfirmBody end
	showConfirm("Tutorial")
end

local function prepareHighlightTargetEvent(state: string, cardId: string?)
	if not active or exiting then return end
	if currentStep and currentStep.id == "Review" and state == "Browsing" then
		print(string.format("%s: [Tutorial] Return detected, back to Pick.", Config.Game.DisplayName))
		local pickIndex = getStepIndex("Pick")
		if pickIndex then goToStep(pickIndex, stepToken) end
		return
	end
	if state == "Focused" then
		local currentFocus = RoundUI.GetFocusCard()
		if not currentFocus then return end
		if cardId and currentFocus:GetAttribute("CardId") ~= cardId then return end
		if cardId then selectedCardId = cardId end
		advanceToEvent("CardFocused")
	elseif state == "Locking" then
		advanceToEvent("LockSent")
	end
end

local function payloadParticipants(): {{[string]: any}}
	local result = {}
	for _, participant in ipairs(localParticipants) do
		table.insert(result, {
			id = participant.Id,
			name = participant.Name,
			userId = if participant.Id == "T_YOU" then player.UserId else nil,
			isBot = participant.IsBot,
			score = participant.Score,
		})
	end
	return result
end

local function finishReadyStart(token: number)
	if token ~= flowToken or not active or exiting then return end
	local ready, failure = waitForPrepared(token)
	if not ready then
		warnOnce("prepare:late", tostring(failure))
		exitTutorial("prepareFailed", false, true)
		return
	end
	local record = prepared
	if not record or not record.Arena or not record.CameraCFrame then
		exitTutorial("prepareFailed", false, true)
		return
	end
	local arena = record.Arena :: Model
	arena.Parent = Workspace
	record.Used = true
	activeArena = arena
	activeAvatar = record.Avatar
	localParticipants = record.Participants
	cardsById = record.CardsById
	activeOptionOrder = record.Payloads.Options
	cancelPreparedCharacterConnection()
	prepared = nil
	if record.ReadySignal then record.ReadySignal:Destroy(); record.ReadySignal = nil end
	debugTutorial("arena parented")
	closePromptAtZero()
	if uiController and type(uiController.SetTutorialMode) == "function" then
		uiController.SetTutorialMode(true, onTutorialSend, abortSilently)
		tutorialModeSet = true
	end
	if not uiController or type(uiController.Emit) ~= "function" then error("UIController.Emit is unavailable") end
	matchEmitted = true
	uiController.Emit("MatchStarted", {
		mode = "Bots",
		arenaName = "Tutorial",
		cameraCFrame = record.CameraCFrame,
		tutorialMode = true,
		totalRounds = 1,
		you = "T_YOU",
		participants = payloadParticipants(),
	})
	emitScoreUpdate()
	debugTutorial("MatchStarted emitted")
	local function welcome()
		if token ~= flowToken or not active or exiting then return end
		currentState = "Running"
		goToStep(1, stepToken)
	end
	animateFade(fadeBaseTransparency, token, function()
		if fadeFrame then
			fadeFrame.Visible = false
			fadeFrame.Active = false
			setInteractable(fadeFrame, false)
		end
		welcome()
	end)
end

runPreparedTutorial = function(token: number)
	if token ~= flowToken or not active or exiting then return end
	if not fadeFrame or not fadeFrame.Parent then
		exitTutorial("prepareFailed", false, true)
		return
	end
	debugTutorial("fade started")
	fadeFrame.Visible = true
	fadeFrame.BackgroundTransparency = fadeBaseTransparency
	fadeFrame.Active = true
	setInteractable(fadeFrame, true)
	animateFade(0, token, function()
		if token == flowToken and active and not exiting then finishReadyStart(token) end
	end)
end

beginTutorialAtZero = function(token: number)
	if token ~= flowToken or not active or exiting then return end
	task.spawn(runPreparedTutorial, token)
end

bindStepEventListener = function(activeStepToken: number?)
	if focusSubscription and type(focusSubscription.Disconnect) == "function" then focusSubscription:Disconnect() end
	focusSubscription = nil
	local subscribedToken = activeStepToken or stepToken
	if type(RoundUI.OnFocusChanged) == "function" then
		focusSubscription = RoundUI.OnFocusChanged(function(state: string, cardId: string?)
			if subscribedToken ~= stepToken or not active or exiting then return end
			prepareHighlightTargetEvent(state, cardId)
		end)
	end
end

local function renderPromptTickLater(endsAt: number, token: number)
	if token ~= flowToken or not active or not promptActive or promptEndsAt ~= endsAt then return end
	local remaining = math.max(0, endsAt - Workspace:GetServerTimeNow())
	if remaining <= 0 then return end
	local now = Workspace:GetServerTimeNow()
	local delaySeconds = math.max(0.025, math.min(remaining, math.floor(now) + 1 - now))
	schedule(delaySeconds, token, function()
		promptTick(endsAt, token)
	end)
end

promptTick = function(endsAt: number, token: number)
	if token ~= flowToken or not active or not promptActive or promptEndsAt ~= endsAt then return end
	local remaining = math.max(0, endsAt - Workspace:GetServerTimeNow())
	updatePromptSeconds(math.ceil(remaining))
	renderPromptTickLater(endsAt, token)
end

local function startPrompt()
	if not initialized or not enabledByGui or active or Config.Tutorial.Enabled ~= true then return end
	if player:GetAttribute("InMatch") == true then return end
	if uiController and type(uiController.GetState) == "function" and uiController.GetState() ~= "Lobby" then return end
	flowToken += 1
	local token = flowToken
	active = true
	promptActive = true
	exiting = false
	tutorialZeroClock = nil
	currentState = "Prompt"
	confirmContext = nil
	coachIndex = 0
	currentStep = nil
	currentStepId = nil
	selectedCardId = nil
	selectedOptionId = nil
	tutorialResult = nil
	setCountdownButtonText(cancelButton, Config.Tutorial.Text.Cancel)
	setCountdownButtonText(yesButton, Config.Tutorial.Text.Yes)
	setCountdownButtonText(noButton, Config.Tutorial.Text.No)
	if titleLabel then titleLabel.Text = string.gsub(Config.Tutorial.Text.JoinTitle, "{s}", tostring(Config.Tutorial.JoinCountdown)) end
	if subLabel then subLabel.Text = Config.Tutorial.Text.JoinSub end
	if questionLabel then questionLabel.Text = Config.Tutorial.Text.ConfirmQuestion end
	if confirmBodyLabel then confirmBodyLabel.Text = Config.Tutorial.Text.ConfirmBody end
	if progressTween then progressTween:Cancel(); progressTween = nil end
	if progressFill and progressBaseSize then progressFill.Size = progressBaseSize end
	setButtonEnabled(cancelButton, true)
	if skipButton and tutorialData then setCountdownButtonText(skipButton, tutorialData.Coach.Skip) end
	TutorialSpotlight.Hide(true)
	if uiController and type(uiController.SetTutorialMode) == "function" then
		uiController.SetTutorialMode(true, nil, abortSilently)
		tutorialModeSet = true
	end
	openPrompt()
	if bindStepEventListener then bindStepEventListener(stepToken) end
	local duration = math.max(0, Config.Tutorial.JoinCountdown)
	local endsAt = Workspace:GetServerTimeNow() + duration
	promptEndsAt = endsAt
	animateProgressCountdown(duration)
	beginPreparation()
	if uiController and type(uiController.StartTimer) == "function" and titleLabel then
		uiController.StartTimer(titleLabel, endsAt, {
			countdownKey = "TutorialJoin",
			Format = function(seconds: number): string
				return string.gsub(Config.Tutorial.Text.JoinTitle, "{s}", tostring(math.max(0, seconds)))
			end,
			OnDone = function() finishPromptCountdown(token) end,
		})
	else
		promptTick(endsAt, token)
		schedule(duration, token, function() finishPromptCountdown(token) end)
	end
end

beginGrow = function(token: number)
	if token ~= flowToken or not active or exiting then return end
	TutorialSpotlight.Hide(true)
	if uiController and type(uiController.SetState) == "function" then uiController.SetState("Grow") end
	emitScoreUpdate()
	local arena = activeArena
	local pillars = arena and arena:FindFirstChild("Pillars")
	if not pillars or not pillars:IsA("Folder") then
		exitTutorial("error", true, true)
		return
	end
	local remaining = 0
	local completed = false
	local function finishGrowth()
		if completed or token ~= flowToken or not active or exiting then return end
		completed = true
	end
	for _, participant in ipairs(localParticipants) do
		local pillar = pillars:FindFirstChild("Pillar_" .. tostring(participant.PillarIndex))
		if pillar and pillar:IsA("BasePart") then
			local bottom = pillar.Position.Y - pillar.Size.Y * 0.5
			local height = math.clamp(Config.Pillars.BaseHeight + participant.Score * Config.Pillars.StudsPerPoint, Config.Pillars.BaseHeight, Config.Pillars.MaxHeight)
			local targetSize = Vector3.new(pillar.Size.X, height, pillar.Size.Z)
			local targetCFrame = CFrame.new(pillar.Position.X, bottom + height * 0.5, pillar.Position.Z) * pillar.CFrame.Rotation
			remaining += 1
			local tween = addTween(TweenService:Create(pillar, TweenInfo.new(Config.Pillars.GrowTime, Config.UI.Open.Style, Config.UI.Open.Direction), { Size = targetSize, CFrame = targetCFrame }))
			tween.Completed:Once(function(playbackState)
				if playbackState ~= Enum.PlaybackState.Completed then return end
				remaining -= 1
				if remaining <= 0 then finishGrowth() end
			end)
			tween:Play()
		end
	end
	if remaining == 0 then finishGrowth()
	else schedule(Config.Pillars.GrowTime + 0.15, token, finishGrowth) end
end

onNextActivated = function(expectedToken: number?)
	tutorialTimeline(string.format("NEXT clicked step=%s token=%d", tostring(currentStepId), stepToken))
	if transitionRunning or not active or exiting or not currentStep then return end
	local clickToken = expectedToken or stepToken
	if clickToken ~= stepToken then return end
	local step = currentStep
	if step.advance ~= "next" then return end
	local nextIndex = resolveStepIndexAfterNext(step)
	if nextIndex then goToStep(nextIndex, clickToken) end
end

onTutorialSend = function(name: string, payload: any)
	if not active or exiting or not tutorialData or not uiController then return end
	if name == "LockCard" then
		local cardId = if type(payload) == "table" then payload.cardId else nil
		if type(cardId) ~= "string" or not cardsById[cardId] then
			uiController.Emit("CardLockAck", { ok = false })
			return
		end
		selectedCardId = cardId
		uiController.Emit("CardLockAck", { ok = true, cardId = cardId })
		local card = cardsById[cardId]
		uiController.Emit("RuleOptions", {
			options = table.clone(activeOptionOrder),
			endsAt = Workspace:GetServerTimeNow() + Config.Tutorial.NoTimeout,
			lockedCard = table.clone(card),
		})
		advanceToEvent("LockSent")
	elseif name == "SubmitRule" then
		local optionId = if type(payload) == "table" then payload.optionId else nil
		local validOption = false
		for _, option in ipairs(tutorialData.Options) do
			if option.id == optionId then validOption = true; break end
		end
		if not validOption then
			uiController.Emit("RuleLockAck", { ok = false })
			return
		end
		selectedOptionId = optionId
		uiController.Emit("RuleLockAck", { ok = true, optionId = optionId })
		local results = resolveResults()
		if #results == 0 then
			exitTutorial("error", true, true)
			return
		end
		updateScores(results)
		tutorialResult = results[1]
		uiController.Emit("RoundReveal", {
			round = 1,
			isPractice = false,
			ruleText = tutorialData.RuleText,
			correctOptionId = tutorialData.CorrectOptionId,
			results = results,
			endsAt = Workspace:GetServerTimeNow() + Config.Tutorial.NoTimeout,
		})
		advanceToEvent("RuleSent")
	end
end

local function initializeReferences(screenGui: ScreenGui): boolean
	gui = screenGui
	promptFrame = if findChild(gui, "TutorialPrompt") and findChild(gui, "TutorialPrompt"):IsA("GuiObject") then findChild(gui, "TutorialPrompt") :: GuiObject else nil
	confirmFrame = if findChild(gui, "TutorialConfirm") and findChild(gui, "TutorialConfirm"):IsA("GuiObject") then findChild(gui, "TutorialConfirm") :: GuiObject else nil
	coachFrame = if findChild(gui, "TutorialCoach") and findChild(gui, "TutorialCoach"):IsA("GuiObject") then findChild(gui, "TutorialCoach") :: GuiObject else nil
	fadeFrame = if findChild(gui, "TutorialFade") and findChild(gui, "TutorialFade"):IsA("GuiObject") then findChild(gui, "TutorialFade") :: GuiObject else nil
	if not promptFrame then warnOnce("gui:TutorialPrompt", "GuessTheRuleGui.TutorialPrompt is missing; ScreenGui children: " .. childNames(gui)) end
	if not confirmFrame then warnOnce("gui:TutorialConfirm", "GuessTheRuleGui.TutorialConfirm is missing; ScreenGui children: " .. childNames(gui)) end
	if not coachFrame then warnOnce("gui:TutorialCoach", "GuessTheRuleGui.TutorialCoach is missing; ScreenGui children: " .. childNames(gui)) end
	if not fadeFrame then warnOnce("gui:TutorialFade", "GuessTheRuleGui.TutorialFade is missing; ScreenGui children: " .. childNames(gui)) end
	if not promptFrame or not confirmFrame or not coachFrame or not fadeFrame then return false end

	titleLabel = requireGui(promptFrame, "TitleLabel", "GuessTheRuleGui.TutorialPrompt.TitleLabel", "TextLabel") :: TextLabel?
	cancelButton = requireGui(promptFrame, "CancelButton", "GuessTheRuleGui.TutorialPrompt.CancelButton", "GuiButton") :: GuiButton?
	confirmPanel = requireGui(confirmFrame, "Panel", "GuessTheRuleGui.TutorialConfirm.Panel", "GuiObject") :: GuiObject?
	questionLabel = findText(confirmPanel, "QuestionLabel")
	confirmBodyLabel = findText(confirmPanel, "BodyLabel")
	yesButton = requireGui(confirmPanel, "YesButton", "GuessTheRuleGui.TutorialConfirm.Panel.YesButton", "GuiButton") :: GuiButton?
	noButton = requireGui(confirmPanel, "NoButton", "GuessTheRuleGui.TutorialConfirm.Panel.NoButton", "GuiButton") :: GuiButton?
	stepLabel = requireGui(coachFrame, "StepLabel", "GuessTheRuleGui.TutorialCoach.StepLabel", "TextLabel") :: TextLabel?
	coachBodyLabel = requireGui(coachFrame, "BodyLabel", "GuessTheRuleGui.TutorialCoach.BodyLabel", "TextLabel") :: TextLabel?
	nextButton = requireGui(coachFrame, "NextButton", "GuessTheRuleGui.TutorialCoach.NextButton", "GuiButton") :: GuiButton?
	skipButton = requireGui(coachFrame, "SkipButton", "GuessTheRuleGui.TutorialCoach.SkipButton", "GuiButton") :: GuiButton?
	if not titleLabel or not cancelButton or not yesButton or not noButton or not stepLabel or not coachBodyLabel or not nextButton or not skipButton then return false end

	subLabel = findText(promptFrame, "SubLabel")
	local progress = if promptFrame then promptFrame:FindFirstChild("ProgressFill", true) else nil
	progressFill = if progress and progress:IsA("GuiObject") then progress else nil
	if progressFill then progressBaseSize = progressFill.Size end
	fadeBaseTransparency = fadeFrame.BackgroundTransparency
	savedCoachSize = coachFrame.Size
	savedCoachPosition = coachFrame.Position
	savedCoachAnchor = coachFrame.AnchorPoint
	if coachFrame.Parent ~= gui then coachFrame.Parent = gui end
	if gui.ZIndexBehavior ~= Enum.ZIndexBehavior.Sibling then
		warnOnce("gui:zindex", "GuessTheRuleGui.ZIndexBehavior should be Sibling for tutorial overlay ordering")
	end
	setRootZ(promptFrame, Config.Tutorial.ZIndex.Prompt)
	enforceCoachLayer()
	setRootZ(confirmFrame, Config.Tutorial.ZIndex.Confirm)
	setRootZ(fadeFrame, Config.Tutorial.ZIndex.Fade)
	TutorialSpotlight.Init(gui)
	for _, button in ipairs({ cancelButton, yesButton, noButton, nextButton, skipButton }) do
		if button and uiAnimator and type(uiAnimator.BindButton) == "function" then uiAnimator.BindButton(button) end
	end
	setFrameClosed(promptFrame)
	setFrameClosed(confirmFrame)
	if Config.Tutorial.Coach.Movable == true then setFrameClosed(coachFrame) else coachFrame.Visible = false end
	setVisible(fadeFrame, false)
	fadeFrame.Active = false
	setInteractable(fadeFrame, false)
	if confirmFrame then confirmFrame.Active = true end
	setCountdownButtonText(cancelButton, Config.Tutorial.Text.Cancel)
	setCountdownButtonText(yesButton, Config.Tutorial.Text.Yes)
	setCountdownButtonText(noButton, Config.Tutorial.Text.No)
	if skipButton and tutorialData then setCountdownButtonText(skipButton, tutorialData.Coach.Skip) end
	table.insert(connections, cancelButton.Activated:Connect(onCancelPrompt))
	table.insert(connections, yesButton.Activated:Connect(onConfirmYes))
	table.insert(connections, noButton.Activated:Connect(onConfirmNo))
	table.insert(connections, nextButton.Activated:Connect(function()
		local clickedToken = stepToken
		onNextActivated(clickedToken)
	end))
	table.insert(connections, skipButton.Activated:Connect(function()
		local clickedToken = stepToken
		onSkipTutorial(clickedToken)
	end))
	if coachFrame then
		coachViewportConnection = nil
	end
	return true
end

local function loadTutorialData(): boolean
	local module = controllerFolder:FindFirstChild("TutorialData")
	if not module or not module:IsA("ModuleScript") then
		warnOnce("data:missing", "TutorialData ModuleScript is missing; Controllers children: " .. childNames(controllerFolder))
		return false
	end
	local ok, result = pcall(require, module)
	if not ok or type(result) ~= "table" or type(result.Coach) ~= "table" or type(result.Coach.Steps) ~= "table" then
		warnOnce("data:load", "TutorialData could not be loaded: " .. tostring(result))
		return false
	end
	tutorialData = result
	activeOptionOrder = result.Options
	if type(RoundUI.SetTutorialTargetIds) == "function" then RoundUI.SetTutorialTargetIds(result.GuideCardId, result.GuideOptionId) end
	return true
end

function TutorialController.SetDependencies(controller: any, animator: any, sounds: any)
	uiController = controller
	uiAnimator = animator
	soundController = sounds
end

function TutorialController.Init(screenGui: ScreenGui)
	TutorialController.Destroy()
	gui = screenGui
	initialized = true
	started = false
	enabledByGui = loadTutorialData()
	if not enabledByGui then return end
	if not initializeReferences(screenGui) then enabledByGui = false; return end
	if bindStepEventListener then bindStepEventListener(stepToken) end
	local currentUi = uiController
	if currentUi and type(currentUi.SetTutorialMode) == "function" then currentUi.SetTutorialMode(false) end
	for _, remoteName in ipairs({ "MatchStarted", "PadStatus", "BotSetup" }) do
		if currentUi and type(currentUi.Listen) == "function" then
			local subscription = currentUi.Listen(remoteName, function(payload: any, isReal: boolean)
				if not isReal or not active then return end
				if remoteName == "MatchStarted" then abortSilently()
				elseif remoteName == "PadStatus" and type(payload) == "table" and payload.state ~= "Hidden" then abortSilently()
				elseif remoteName == "BotSetup" and type(payload) == "table" and payload.show == true then abortSilently() end
			end, { TutorialSafety = true })
			if subscription then table.insert(subscriptions, subscription) end
		end
	end
	table.insert(connections, screenGui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if not screenGui.Enabled and (active or prepared) then exitTutorial("disabled", false, false) end
	end))
	table.insert(connections, script.Destroying:Connect(function() TutorialController.Destroy() end))
end

function TutorialController.Start()
	if started then return end
	debugTutorial("coach placement mode: " .. (if Config.Tutorial.Coach.Movable == true then "movable" else "studio-position"))
	started = true
	if not initialized or not enabledByGui or Config.Tutorial.Enabled ~= true then return end
	local generation = flowToken
	task.spawn(function()
		if not game:IsLoaded() then game.Loaded:Wait() end
		if generation ~= flowToken or not initialized then return end
		task.delay(math.max(0, Config.Tutorial.StartDelay), function()
			if generation == flowToken and initialized and not active then startPrompt() end
		end)
	end)
end

function TutorialController.IsRunning(): boolean
	return active and currentState == "Running" and not exiting
end

function TutorialController.Destroy()
	if active or prepared or exiting then
		exitTutorial("destroyed", false, false)
	else
		TutorialSpotlight.Hide(true)
		clearPrepared()
	end
	started = false
	initialized = false
	for _, connection in ipairs(connections) do connection:Disconnect() end
	table.clear(connections)
	for _, subscription in ipairs(subscriptions) do
		if subscription and type(subscription.Disconnect) == "function" then subscription:Disconnect() end
	end
	table.clear(subscriptions)
	if focusSubscription and type(focusSubscription.Disconnect) == "function" then focusSubscription:Disconnect(); focusSubscription = nil end
	if coachViewportConnection then coachViewportConnection:Disconnect(); coachViewportConnection = nil end
	cancelScheduled()
	cancelTweenList()
	TutorialSpotlight.Destroy()
	gui = nil
end

return TutorialController
