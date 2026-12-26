local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local NOOP_ANIMATION: (...any) -> any = function(...: any): any
	return nil
end
local UIAnimator: any = setmetatable({}, {
	__index = function(_self: any, _key: string): (...any) -> any
		return NOOP_ANIMATION
	end,
})
local RoundUI = {}

local gui: ScreenGui? = nil
local player = Players.LocalPlayer
local cardView: any = nil
local uiController: any = nil
local soundController: any = nil
local connections: {RBXScriptConnection} = {}
local cardConnections: {RBXScriptConnection} = {}
local optionConnections: {RBXScriptConnection} = {}
local cardViews: {any} = {}
local gridViews: {any} = {}
local optionClones: {GuiObject} = {}
local lockedCardView: any = nil
local animatedTargets: {Instance} = {}
local animatedTargetSet: {[Instance]: boolean} = {}
local roundToken = 0
local matchParticipantCount = 0
local warnedRoundLabels: {[string]: boolean} = {}
local selectedCardId: string? = nil
local selectedOptionId: string? = nil
local lockPending = false
local locked = false
local rulePending = false
local ruleSubmitted = false
local gridActive = false
local introFinished = false
local autoLockHandled = false
local currentPickEndsAt: number? = nil
local lockButtonOriginalText: string? = nil
local focusHintOriginalText: string? = nil
local focusHintTextObject: Instance? = nil
local selectedCardNameOriginalText: string? = nil
local selectedCardNameObject: Instance? = nil
local roundScreen: GuiObject? = nil
local gridPanel: GuiObject? = nil
local gridContainer: GuiObject? = nil
local lockInButton: GuiButton? = nil
local lockButtonLabel: Instance? = nil
local focusLayer: GuiObject? = nil
local returnButton: GuiButton? = nil
local focusHint: GuiObject? = nil
local examplesPanel: GuiObject? = nil
local greenPanel: GuiObject? = nil
local redPanel: GuiObject? = nil
local greenContainer: GuiObject? = nil
local redContainer: GuiObject? = nil
local focusModeAvailable = false
local focusFallbackForRound = false
local focusState = "Browsing"
local focusBusy = false
local focusArrivalComplete = false
local pendingAutoLock = false
local focusToken = 0
local focusedView: any = nil
local focusedCardId: string? = nil
local cachedGridPayload: {any} = {}
local gridViewById: {[string]: any} = {}
local tutorialCardFilter: ((string) -> boolean)? = nil
local tutorialOptionFilter: ((string) -> boolean)? = nil
local warnedOptionVisuals: {[string]: boolean} = {}
local warnedFocusRecoveries: {[string]: boolean} = {}
local tutorialGuideCardId = "t_truck"
local tutorialGuideOptionId = "t_opt1"
local focusStage: GuiObject? = nil
local focusSlot: GuiObject? = nil
local gridDtoById: {[string]: {[string]: any}} = {}
local focusClone: any = nil
local focusDim: Frame? = nil
local focusTweens: {Tween} = {}
local focusThreads: {thread} = {}
local focusControlDesign: {[GuiObject]: any} = {}
local focusHintTargetPosition: UDim2? = nil
local layoutFocusStack: ((GuiObject) -> any)? = nil
local verifyFocusControlsAfterAnimation: (() -> ())? = nil
local focusCloneDestroyConnection: RBXScriptConnection? = nil
local focusHintFitVisible = true
local returnButtonTargetPosition: UDim2? = nil
local focusScrollSnapshot: any = nil
local warnedGuiObjects: {[string]: boolean} = {}
local warnedFocusAncestors: {[string]: boolean} = {}
local namedGuiCache: {[Instance]: {[string]: Instance}} = {}
local focusCard: ((any, {[string]: any}) -> ())? = nil
local returnFocusedCard: (() -> ())? = nil
local clearFocus: (() -> ())? = nil
local failFocusToSelection: (() -> ())? = nil
local sendLockCard: ((boolean) -> boolean)? = nil
local cardGui: (any) -> GuiObject?
local debugCardFocus: (string) -> ()
local setInteractable: (GuiObject, boolean) -> ()
local focusChangedListeners: {any} = {}
local gridScrollTween: Tween? = nil
local tutorialStatusVisibility: {[GuiObject]: {Visible: boolean, Text: string?}} = {}

local function liveInstance(inst: any): Instance?
	if typeof(inst) ~= "Instance" then return nil end
	local ok, parent = pcall(function() return inst.Parent end)
	return if ok and parent ~= nil then inst else nil
end

local function findNamed(root: Instance?, names: {string}): Instance?
	if not root then return nil end
	local paths: {[string]: {string}} = {
		RoundScreen = {"MatchHUD", "RoundScreen"}, MatchTitle = {"MatchHUD", "MatchTitle"}, TotalScoreLabel = {"MatchHUD", "TotalScoreLabel"},
		RoundLabel = {"MatchHUD", "RoundScreen", "RoundLabel"}, PhaseLabel = {"MatchHUD", "RoundScreen", "PhaseLabel"}, TimerLabel = {"MatchHUD", "RoundScreen", "TimerLabel"},
		MatchTimer = {"MatchHUD", "RoundScreen", "MatchTimer"}, CountdownLabel = {"MatchHUD", "RoundScreen", "CountdownLabel"}, PickStatusLabel = {"MatchHUD", "RoundScreen", "PickStatusLabel"},
		PickProgressLabel = {"MatchHUD", "RoundScreen", "PickProgressLabel"}, LockedCountLabel = {"MatchHUD", "RoundScreen", "LockedCountLabel"}, WaitingForOthersLabel = {"MatchHUD", "RoundScreen", "WaitingForOthersLabel"},
		GreenPanel = {"MatchHUD", "RoundScreen", "GreenPanel"}, RedPanel = {"MatchHUD", "RoundScreen", "RedPanel"},
		ExamplesPanel = {"MatchHUD", "RoundScreen", "ExamplesPanel"}, GridPanel = {"MatchHUD", "RoundScreen", "GridPanel"}, LockInButton = {"MatchHUD", "RoundScreen", "LockInButton"},
		FocusLayer = {"MatchHUD", "RoundScreen", "FocusLayer"}, RulePanel = {"MatchHUD", "RulePanel"}, YourCardSlot = {"MatchHUD", "RulePanel", "YourCardSlot"},
		NoCardPointsNote = {"MatchHUD", "RulePanel", "NoCardPointsNote"}, NoCardNote = {"MatchHUD", "RulePanel", "NoCardNote"},
		RuleOptionsContainer = {"MatchHUD", "RulePanel", "RuleOptionsContainer"}, RuleOptions = {"MatchHUD", "RulePanel", "RuleOptions"},
	}
	local generic = { Container = true, Panel = true, Title = true, Label = true, Button = true }
	local cache = namedGuiCache[root]
	if not cache then cache = {}; namedGuiCache[root] = cache end
	for _, name in ipairs(names) do
		local cached = cache[name]
		if cached and cached.Parent then return cached end
		local path = paths[name]
		if path and root == gui then
			local object: Instance? = root
			for _, part in ipairs(path) do object = object and object:FindFirstChild(part) end
			if object then cache[name] = object; return object end
			if generic[name] then continue end
			local fallback = root:FindFirstChild(name, true)
			if fallback then cache[name] = fallback; return fallback end
		elseif generic[name] then
			local object = root:FindFirstChild(name)
			if object then cache[name] = object; return object end
		else
			local object = root:FindFirstChild(name, true)
			if object then cache[name] = object; return object end
		end
	end
	return nil
end

local function setTutorialStatusHidden(hidden: boolean)
	local names = { "TimerLabel", "MatchTimer", "CountdownLabel", "PickStatusLabel", "PickProgressLabel", "LockedCountLabel", "WaitingForOthersLabel", "WaitingForOthers" }
	if hidden then
		for _, name in ipairs(names) do
			local status = findNamed(gui, { name })
			if status and status:IsA("GuiObject") then
				if tutorialStatusVisibility[status] == nil then
					local text = if status:IsA("TextLabel") or status:IsA("TextButton") or status:IsA("TextBox") then status.Text else nil
					tutorialStatusVisibility[status] = { Visible = status.Visible, Text = text }
				end
				status.Visible = false
			end
		end
	else
		for status, snapshot in pairs(tutorialStatusVisibility) do
			if status.Parent then
				status.Visible = snapshot.Visible
				if snapshot.Text ~= nil and (status:IsA("TextLabel") or status:IsA("TextButton") or status:IsA("TextBox")) then status.Text = snapshot.Text end
			end
		end
		table.clear(tutorialStatusVisibility)
	end
end

local function findTextTarget(root: Instance): Instance?
	if root:IsA("TextLabel") or root:IsA("TextButton") or root:IsA("TextBox") then return root end
	for _, descendant in ipairs(root:GetDescendants()) do
		if descendant:IsA("TextLabel") or descendant:IsA("TextButton") or descendant:IsA("TextBox") then return descendant end
	end
	return nil
end

local function trackAnimation(object: Instance?)
	if object and not animatedTargetSet[object] then
		animatedTargetSet[object] = true
		table.insert(animatedTargets, object)
	end
end

local function clearAnimationTargets()
	for _, object in ipairs(animatedTargets) do
		if object.Parent then UIAnimator.Clear(object) end
	end
	table.clear(animatedTargets)
	table.clear(animatedTargetSet)
end

local function setText(names: {string}, text: string, animate: boolean?)
	local object = findNamed(gui, names)
	if not object or not (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then return end
	if table.find(names, "SelectedCardName") or table.find(names, "SelectedCardLabel") then
		if selectedCardNameObject ~= object then
			selectedCardNameObject = object
			selectedCardNameOriginalText = object.Text
		end
	end
	if animate and object.Text ~= text then
		trackAnimation(object)
		UIAnimator.FadeText(object, text)
	else
		object.Text = text
	end
end

local function restoreSelectedCardName()
	if selectedCardNameObject and selectedCardNameObject.Parent and selectedCardNameOriginalText ~= nil
		and (selectedCardNameObject:IsA("TextLabel") or selectedCardNameObject:IsA("TextButton") or selectedCardNameObject:IsA("TextBox")) then
		selectedCardNameObject.Text = selectedCardNameOriginalText
	end
end

local function lockButtonTextTarget(): Instance?
	return lockButtonLabel
end

local function setLockButtonText(text: string)
	local target = lockButtonTextTarget()
	if target and target.Parent and (target:IsA("TextButton") or target:IsA("TextLabel") or target:IsA("TextBox")) then
		target.Text = text
	end
end

local function setVisible(names: {string}, visible: boolean)
	local object = findNamed(gui, names)
	if object and object:IsA("GuiObject") then object.Visible = visible end
end

local function setButtonEnabled(button: GuiButton?, enabled: boolean)
	if button then
		button.Active = enabled
		button.AutoButtonColor = enabled
	end
end

local function clearConnections(list: {RBXScriptConnection})
	for _, connection in ipairs(list) do connection:Disconnect() end
	table.clear(list)
end

local function resolveChild(parent: Instance?, name: string): Instance?
	if not parent then return nil end
	return parent:FindFirstChild(name)
end

local function childNames(parent: Instance?): string
	if not parent then return "<parent missing>" end
	local names = {}
	for _, child in ipairs(parent:GetChildren()) do table.insert(names, child.Name) end
	return if #names > 0 then table.concat(names, ", ") else "<none>"
end

local function warnMissingGui(path: string, parent: Instance?)
	if warnedGuiObjects[path] then return end
	warnedGuiObjects[path] = true
	local parentName = if parent then parent.Name else "parent"
	warn(string.format("%s: %s not found. %s children: %s", Config.Game.DisplayName, path, parentName, childNames(parent)))
end

local roundLabelPaths: {[string]: string} = {
	RoundLabel = "MatchHUD.RoundScreen.RoundLabel",
	PickStatusLabel = "MatchHUD.RoundScreen.PickStatusLabel",
	PickProgressLabel = "MatchHUD.RoundScreen.PickProgressLabel",
}

local function findRoundPhaseLabel(name: string): Instance?
	local path = roundLabelPaths[name] or name
	local object = findNamed(gui, { name })
	local validTextObject = object
		and object:IsA("GuiObject")
		and (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox"))
	if not validTextObject then
		if not warnedRoundLabels[path] then
			warnedRoundLabels[path] = true
			local reason = if object then "is not a text GuiObject" else "was not found"
			warn(string.format("%s: required label %s %s", Config.Game.DisplayName, path, reason))
		end
		return nil
	end
	return object
end

local function setRoundPhaseLabel(name: string, text: string)
	local object = findRoundPhaseLabel(name)
	if object then
		local textObject = object :: TextLabel
		textObject.Text = text
	end
end

local function resetRoundPhaseLabel(name: string)
	local object = findRoundPhaseLabel(name)
	if object then
		local textObject = object :: TextLabel
		textObject.Visible = true
		textObject.TextTransparency = 0
	end
end

local function roundLabelDebugValue(name: string): (string, boolean)
	local object = findNamed(gui, { name })
	if object and object:IsA("GuiObject")
		and (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then
		return object.Text, object.Visible
	end
	return "<missing>", false
end

local function resolveGuiObject(parent: Instance?, name: string, path: string): GuiObject?
	local object = resolveChild(parent, name)
	if object and object:IsA("GuiObject") then return object end
	warnMissingGui(path, parent or roundScreen)
	return nil
end


local function ensureReturnButtonClass(candidate: Instance?, parent: Instance?): GuiButton?
	if not candidate or not candidate:IsA("GuiObject") or not parent then return nil end
	if candidate:IsA("TextButton") or candidate:IsA("ImageButton") then return candidate end
	local button: GuiButton = if candidate:IsA("ImageLabel") then Instance.new("ImageButton") else Instance.new("TextButton")
	button.Name = candidate.Name
	for _, property in ipairs({ "AnchorPoint", "Position", "Size", "Rotation", "Visible", "ZIndex", "LayoutOrder", "BackgroundColor3", "BackgroundTransparency", "BorderColor3", "BorderMode", "BorderSizePixel", "ClipsDescendants", "AutomaticSize", "SizeConstraint" }) do
		pcall(function() (button :: any)[property] = (candidate :: any)[property] end)
	end
	if candidate:IsA("ImageLabel") and button:IsA("ImageButton") then
		for _, property in ipairs({ "Image", "ImageColor3", "ImageTransparency", "ImageRectOffset", "ImageRectSize", "ResampleMode", "ScaleType", "SliceCenter", "SliceScale", "TileSize" }) do
			pcall(function() (button :: any)[property] = (candidate :: any)[property] end)
		end
	elseif candidate:IsA("TextLabel") and button:IsA("TextButton") then
		for _, property in ipairs({ "Text", "Font", "FontFace", "TextSize", "TextColor3", "TextTransparency", "TextScaled", "TextWrapped", "RichText", "TextStrokeColor3", "TextStrokeTransparency", "TextXAlignment", "TextYAlignment" }) do
			pcall(function() (button :: any)[property] = (candidate :: any)[property] end)
		end
	end
	for name, value in pairs(candidate:GetAttributes()) do pcall(function() button:SetAttribute(name, value) end) end
	for _, child in ipairs(candidate:GetChildren()) do child.Parent = button end
	button.Parent = parent
	button.Active = true
	button.Interactable = true
	button.AutoButtonColor = false
	button:SetAttribute("UIAnimatorSkipBind", true)
	candidate:Destroy()
	return button
end
local function resolveFocusReferences(root: ScreenGui)
	local matchHud = root:FindFirstChild("MatchHUD")
	local roundScreenCandidate = matchHud and matchHud:FindFirstChild("RoundScreen")
	roundScreen = if roundScreenCandidate and roundScreenCandidate:IsA("GuiObject") then roundScreenCandidate else nil
	if not roundScreen then warnMissingGui("GuessTheRuleGui.MatchHUD.RoundScreen", matchHud) end
	gridPanel = resolveGuiObject(roundScreen, "GridPanel", "GuessTheRuleGui.MatchHUD.RoundScreen.GridPanel")
	gridContainer = resolveGuiObject(gridPanel, "Container", "GuessTheRuleGui.MatchHUD.RoundScreen.GridPanel.Container")
	local lockCandidate = resolveChild(roundScreen, "LockInButton")
	lockInButton = if lockCandidate and lockCandidate:IsA("GuiButton") then lockCandidate else nil
	if not lockInButton then warnMissingGui("GuessTheRuleGui.MatchHUD.RoundScreen.LockInButton", roundScreen) end
	lockButtonLabel = if lockInButton then findTextTarget(lockInButton) else nil
	local focusCandidate = roundScreen and roundScreen:FindFirstChild("FocusLayer")
	local focusSlotCandidate = roundScreen and roundScreen:FindFirstChild("FocusSlot")
	focusSlot = if focusSlotCandidate and focusSlotCandidate:IsA("Frame") then focusSlotCandidate else nil
	focusLayer = if focusCandidate and focusCandidate:IsA("GuiObject") then focusCandidate else nil
	if not focusLayer then
		warnMissingGui("GuessTheRuleGui.MatchHUD.RoundScreen.FocusLayer (direct child)", roundScreen)
	else
		local unsupported = false
		for _, child in ipairs(focusLayer:GetChildren()) do
			if child:IsA("UIListLayout") or child:IsA("UIGridLayout") or child:IsA("UIPageLayout") or child:IsA("UIPadding") or child:IsA("UIScale") then
				unsupported = true
				break
			end
		end
		local ancestor: Instance? = focusLayer
		while ancestor and ancestor ~= roundScreen.Parent do
			if ancestor:IsA("GuiObject") then
				local scale = ancestor:FindFirstChildWhichIsA("UIScale")
				if scale and math.abs(scale.Scale - 1) > 0.001 then unsupported = true; break end
				if ancestor ~= roundScreen and ancestor:FindFirstChildWhichIsA("UIPadding") then unsupported = true; break end
			end
			ancestor = ancestor.Parent
		end
		if unsupported then
			warnMissingGui("GuessTheRuleGui.MatchHUD.RoundScreen.FocusLayer (must be direct with no affecting layout/padding/UIScale)", roundScreen)
			focusLayer = nil
		end
	end
	local returnCandidate = focusLayer and (focusLayer:FindFirstChild("ReturnButton") or (roundScreen and roundScreen:FindFirstChild("ReturnButton")))
	returnButton = ensureReturnButtonClass(returnCandidate, focusLayer or (returnCandidate and returnCandidate.Parent))
	if not returnButton then warnMissingGui("GuessTheRuleGui.MatchHUD.RoundScreen.FocusLayer.ReturnButton (TextButton/ImageButton)", focusLayer) end
	if returnButton and returnButton.Parent ~= focusLayer and focusLayer then returnButton.Parent = focusLayer end
	local hintCandidate = focusLayer and (focusLayer:FindFirstChild("FocusHint") or (roundScreen and roundScreen:FindFirstChild("FocusHint")))
	focusHint = if hintCandidate and hintCandidate:IsA("GuiObject") then hintCandidate else nil
	if focusHint and focusHint.Parent ~= focusLayer and focusLayer then focusHint.Parent = focusLayer end
	if not focusHint then warnMissingGui("GuessTheRuleGui.MatchHUD.RoundScreen.FocusLayer.FocusHint (direct child)", focusLayer) end
	focusHintTextObject = if focusHint then findTextTarget(focusHint) else nil
	if focusHint and not focusHintTextObject then
		warnMissingGui("GuessTheRuleGui.MatchHUD.RoundScreen.FocusLayer.FocusHint text", focusHint)
		focusHint = nil
	end
	if focusHintTextObject and (focusHintTextObject:IsA("TextLabel") or focusHintTextObject:IsA("TextButton") or focusHintTextObject:IsA("TextBox")) then
		focusHintOriginalText = focusHintTextObject.Text
	end

	local examplesCandidate = resolveChild(roundScreen, "ExamplesPanel")
	examplesPanel = if examplesCandidate and examplesCandidate:IsA("GuiObject") then examplesCandidate else nil
	if not examplesPanel then
		if not warnedGuiObjects.ExamplesPanel then
			warnedGuiObjects.ExamplesPanel = true
			warn(string.format("%s: GuessTheRuleGui.MatchHUD.RoundScreen.ExamplesPanel not found; examples will not be shown/dimmed", Config.Game.DisplayName))
		end
		greenPanel = nil
		redPanel = nil
		greenContainer = nil
		redContainer = nil
	else
		greenPanel = resolveGuiObject(examplesPanel, "GreenPanel", "GuessTheRuleGui.MatchHUD.RoundScreen.ExamplesPanel.GreenPanel")
		redPanel = resolveGuiObject(examplesPanel, "RedPanel", "GuessTheRuleGui.MatchHUD.RoundScreen.ExamplesPanel.RedPanel")
		greenContainer = resolveGuiObject(greenPanel, "Container", "GuessTheRuleGui.MatchHUD.RoundScreen.ExamplesPanel.GreenPanel.Container")
		redContainer = resolveGuiObject(redPanel, "Container", "GuessTheRuleGui.MatchHUD.RoundScreen.ExamplesPanel.RedPanel.Container")
	end

	focusModeAvailable = roundScreen ~= nil
		and gridPanel ~= nil
		and gridContainer ~= nil
		and lockInButton ~= nil
		and focusLayer ~= nil
		and returnButton ~= nil
		and focusHint ~= nil
end

local function focusReferencesAvailable(): boolean
	return focusModeAvailable
		and not focusFallbackForRound
		and roundScreen ~= nil and roundScreen.Parent ~= nil
		and gridPanel ~= nil and gridPanel.Parent ~= nil
		and gridContainer ~= nil and gridContainer.Parent ~= nil
		and lockInButton ~= nil and lockInButton.Parent ~= nil
		and focusLayer ~= nil and focusLayer.Parent == roundScreen
		and returnButton ~= nil and returnButton.Parent == focusLayer
		and focusHint ~= nil and focusHint.Parent == focusLayer
			and focusHintTextObject ~= nil and focusHintTextObject.Parent ~= nil
end

local function setFocusHint(text: string)
	if not focusHint then return end
	local object = focusHintTextObject
	if object and (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then
		object.Text = text
	end
end

local function ToLayer(rect: {pos: Vector2, size: Vector2}): {center: Vector2, size: Vector2}
	local layer = focusLayer
	if not layer then return { center = Vector2.zero, size = Vector2.zero } end
	return {
		center = rect.pos + rect.size * 0.5 - layer.AbsolutePosition,
		size = rect.size,
	}
end

local function focusEasingStyle(): Enum.EasingStyle
	local ok, style = pcall(function()
		return Enum.EasingStyle[Config.UI.Focus.Easing]
	end)
	return if ok and typeof(style) == "EnumItem" then style else Enum.EasingStyle.Quint
end

local function removeFocusTween(tween: Tween)
	local index = table.find(focusTweens, tween)
	if index then table.remove(focusTweens, index) end
end

local function removeFocusThread(threadToRemove: thread)
	local index = table.find(focusThreads, threadToRemove)
	if index then table.remove(focusThreads, index) end
end

local function cancelFocusAnimations()
	local tweens = table.clone(focusTweens)
	table.clear(focusTweens)
	for _, tween in ipairs(tweens) do pcall(function() tween:Cancel() end) end
	local threads = table.clone(focusThreads)
	table.clear(focusThreads)
	for _, thread in ipairs(threads) do pcall(task.cancel, thread) end
end

local function scheduleFocus(delaySeconds: number, token: number, callback: () -> ())
	local thread: thread
	thread = task.delay(math.max(0, delaySeconds), function()
		removeFocusThread(thread)
		if token ~= focusToken or not callback then return end
		local ok, failure = pcall(callback)
		if not ok then
			debugCardFocus("scheduled focus callback failed: " .. tostring(failure))
			if failFocusToSelection then failFocusToSelection() end
		end
	end)
	table.insert(focusThreads, thread)
	return thread
end

local function setFocusProperty(object: Instance, property: string, value: any)
	pcall(function() (object :: any)[property] = value end)
end

local function createFocusTween(object: Instance, goals: {[string]: any}, duration: number, direction: Enum.EasingDirection, token: number, onDone: (() -> ())?): Tween?
	if not object.Parent or token ~= focusToken then return nil end
	local animate = Config.UI.Enabled == true and Config.UI.ReducedMotion ~= true and duration > 0
	if not animate then
		for property, value in pairs(goals) do setFocusProperty(object, property, value) end
		if onDone then onDone() end
		return nil
	end
	local ok, tween = pcall(function()
		return TweenService:Create(object, TweenInfo.new(duration, focusEasingStyle(), direction), goals)
	end)
	if not ok or not tween then
		for property, value in pairs(goals) do setFocusProperty(object, property, value) end
		if onDone then onDone() end
		return nil
	end
	table.insert(focusTweens, tween)
	tween.Completed:Once(function(playbackState)
		removeFocusTween(tween)
		if token ~= focusToken or playbackState ~= Enum.PlaybackState.Completed then return end
		if onDone then onDone() end
	end)
	tween:Play()
	return tween
end

local function captureFocusControl(root: GuiObject?)
	if not root or not root.Visible then return end
	local snapshot: {[string]: any} = {
		Position = root.Position,
		AnchorPoint = root.AnchorPoint,
		Size = root.Size,
		Visible = root.Visible,
		Active = root.Active,
		ZIndexes = {},
		Transparency = {},
	}
	pcall(function() snapshot.Interactable = root.Interactable end)
	if root:IsA("GuiButton") then snapshot.AutoButtonColor = root.AutoButtonColor end
	local objects: {Instance} = { root }
	for _, descendant in ipairs(root:GetDescendants()) do table.insert(objects, descendant) end
	for _, object in ipairs(objects) do
		if object:IsA("GuiObject") then snapshot.ZIndexes[object] = object.ZIndex end
		local properties: {string} = {}
		if object:IsA("GuiObject") then table.insert(properties, "BackgroundTransparency") end
		if object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
			table.insert(properties, "TextTransparency")
			table.insert(properties, "TextStrokeTransparency")
		end
		if object:IsA("ImageLabel") or object:IsA("ImageButton") then table.insert(properties, "ImageTransparency") end
		if object:IsA("UIStroke") then table.insert(properties, "Transparency") end
		local values: {[string]: number} = {}
		for _, property in ipairs(properties) do
			local ok, value = pcall(function() return (object :: any)[property] end)
			if ok and type(value) == "number" then values[property] = value end
		end
		if next(values) then snapshot.Transparency[object] = values end
	end
	focusControlDesign[root] = snapshot
end

local function animateControl(root: GuiObject?, hidden: boolean, duration: number, token: number, targetPosition: UDim2?, onDone: (() -> ())?)
	if not root or not root.Parent then if onDone then onDone() end; return end
	local goalsByObject: {[Instance]: {[string]: any}} = {}
	local rootGoals: {[string]: any} = {}
	goalsByObject[root] = rootGoals
	if targetPosition then rootGoals.Position = targetPosition end
	if not hidden then root.Visible = true end
	local keys = 0
	local completed = 0
	local function oneDone()
		completed += 1
		if completed >= keys and token == focusToken then
			if hidden and root.Parent then root.Visible = false end
			if onDone then onDone() end
		end
	end
	for object, properties in pairs(goalsByObject) do
		keys += 1
		createFocusTween(object, properties, duration, Enum.EasingDirection.Out, token, oneDone)
	end
	if keys == 0 then
		if hidden and root.Parent then root.Visible = false end
		if onDone then onDone() end
	end
end

local function snapControl(root: GuiObject?, visible: boolean, position: UDim2?)
	if not root or not root.Parent then return end
	if position then root.Position = position end
	root.Visible = visible
	root.Active = false
	setInteractable(root, false)
end

local function controlStartPosition(position: UDim2): UDim2
	return UDim2.fromOffset(position.X.Offset, position.Y.Offset + Config.UI.Focus.Gap)
end

local function setFocusLayerInput(enabled: boolean)
	if not focusLayer then return end
	focusLayer.Active = false
	setInteractable(focusLayer, enabled)
	if returnButton then
		returnButton.Active = enabled and returnButton.Visible
		setInteractable(returnButton, enabled and returnButton.Visible)
	end
	if focusHint then
		focusHint.Active = false
		setInteractable(focusHint, false)
	end
end

local function hideFocusLayer()
	if not focusLayer then return end
	for _, descendant in ipairs(focusLayer:GetDescendants()) do
		if descendant:IsA("GuiObject") then
			descendant.Visible = false
			descendant.Active = false
			setInteractable(descendant, false)
		end
	end
	focusLayer.Active = false
	setInteractable(focusLayer, false)
	focusLayer.Visible = false
end

local function debugFocusControls()
	if Config.Debug.CardFocus ~= true then return end
	for _, control in ipairs({ returnButton, focusHint }) do
		if control then
			local ancestorStates = {}
			local ancestor: Instance? = control
			while ancestor do
				if ancestor:IsA("GuiObject") then
					table.insert(ancestorStates, string.format("%s Visible=%s", ancestor:GetFullName(), tostring(ancestor.Visible)))
				elseif ancestor:IsA("ScreenGui") then
					table.insert(ancestorStates, string.format("%s Enabled=%s", ancestor:GetFullName(), tostring(ancestor.Enabled)))
				else
					table.insert(ancestorStates, ancestor:GetFullName())
				end
				ancestor = ancestor.Parent
			end
			local textObject = if control:IsA("TextLabel") or control:IsA("TextButton") or control:IsA("TextBox") then control else findTextTarget(control)
			local bg = "n/a"
			local text = "n/a"
			local bgOk, bgValue = pcall(function() return control.BackgroundTransparency end)
			if bgOk then bg = tostring(bgValue) end
			if textObject then
				local textOk, textValue = pcall(function() return (textObject :: any).TextTransparency end)
				if textOk then text = tostring(textValue) end
			end
			debugCardFocus(string.format("focus control fullName=%s Visible=%s AbsolutePosition=%s AbsoluteSize=%s ZIndex=%d BackgroundTransparency=%s TextTransparency=%s ancestors={%s}", control:GetFullName(), tostring(control.Visible), tostring(control.AbsolutePosition), tostring(control.AbsoluteSize), control.ZIndex, bg, text, table.concat(ancestorStates, " <- ")))
		end
	end
end

local function ensureFocusAncestorsVisible(control: GuiObject?)
	if not control then return end
	local ancestor: Instance? = control
	while ancestor do
		if ancestor:IsA("GuiObject") and not ancestor.Visible then
			ancestor.Visible = true
			local name = ancestor:GetFullName()
			if not warnedFocusAncestors[name] then
				warnedFocusAncestors[name] = true
				warn(string.format("%s: [CardFocus] restored hidden focus ancestor Visible=true: %s", Config.Game.DisplayName, name))
			end
		end
		if ancestor == gui then break end
		ancestor = ancestor.Parent
	end
end

local function setFocusControlsVisible(visible: boolean, animate: boolean?)
	local token = focusToken
	if visible then
		if focusLayer then focusLayer.Visible = true end
		if not focusHintTargetPosition or not returnButtonTargetPosition then
			snapControl(focusHint, focusHintFitVisible, nil)
			snapControl(returnButton, true, nil)
			setFocusLayerInput(true)
			return
		end
		local hintStart = controlStartPosition(focusHintTargetPosition)
		local buttonStart = controlStartPosition(returnButtonTargetPosition)
		if animate == true then
			snapControl(focusHint, true, hintStart)
			snapControl(returnButton, true, buttonStart)
		else
			snapControl(focusHint, focusHintFitVisible, focusHintTargetPosition)
			snapControl(returnButton, true, returnButtonTargetPosition)
		end
		if returnButton then
			local returnEnabled = focusState == "Focused" and returnButton.Visible
			returnButton.Active = returnEnabled
			setInteractable(returnButton, returnEnabled)
		end
		setFocusLayerInput(focusState == "Focused")
		if animate == true then
			scheduleFocus(Config.UI.Focus.PopDelay, token, function()
			if focusState ~= "Focused" and focusState ~= "Locked" then return end
			if focusHint then focusHint.Visible = true end
			if returnButton then returnButton.Visible = true end
			if focusHintFitVisible then animateControl(focusHint, false, 0.22, token, focusHintTargetPosition, nil) end
			animateControl(returnButton, false, 0.22, token, returnButtonTargetPosition, function()
					if token == focusToken and focusState == "Focused" then
						returnButton.Active = true
						setInteractable(returnButton, true)
						setFocusLayerInput(true)
						if verifyFocusControlsAfterAnimation then verifyFocusControlsAfterAnimation() else debugFocusControls() end
					end
				end)
				if lockInButton then setButtonEnabled(lockInButton, true) end
			end)
		else
			if returnButton then
				returnButton.Active = focusState == "Focused"
				setInteractable(returnButton, focusState == "Focused")
			end
			if focusHint then focusHint.Visible = true end
			setFocusLayerInput(focusState == "Focused")
			if focusState == "Focused" then
				if verifyFocusControlsAfterAnimation then verifyFocusControlsAfterAnimation() else debugFocusControls() end
			end
		end
	else
		if animate == true then
			local hintPosition = focusHintTargetPosition and controlStartPosition(focusHintTargetPosition) or nil
			local buttonPosition = returnButtonTargetPosition and controlStartPosition(returnButtonTargetPosition) or nil
			animateControl(focusHint, true, 0.15, token, hintPosition, nil)
			animateControl(returnButton, true, 0.15, token, buttonPosition, function()
				if returnButton then returnButton.Visible = false end
			end)
		else
			snapControl(focusHint, false, focusHintTargetPosition)
			snapControl(returnButton, false, returnButtonTargetPosition)
		end
		setFocusLayerInput(false)
		if returnButton then
			returnButton.Active = false
			setInteractable(returnButton, false)
		end
	end
end

local function focusScreenRect(object: GuiObject): {pos: Vector2, size: Vector2}
	return { pos = object.AbsolutePosition, size = object.AbsoluteSize }
end

local function saveGridPresentation()
	if not gridContainer then return end
	focusScrollSnapshot = nil
	if gridContainer:IsA("ScrollingFrame") then
		focusScrollSnapshot = {
			ScrollingEnabled = gridContainer.ScrollingEnabled,
			ScrollBarImageTransparency = gridContainer.ScrollBarImageTransparency,
			CanvasPosition = gridContainer.CanvasPosition,
		}
		gridContainer.ScrollingEnabled = false
		gridContainer.ScrollBarImageTransparency = 1
	end
end

local function restoreGridPresentation()
	if gridContainer and gridContainer.Parent then
		gridContainer.Visible = true
		if gridContainer:IsA("ScrollingFrame") and focusScrollSnapshot then
			gridContainer.ScrollingEnabled = focusScrollSnapshot.ScrollingEnabled
			gridContainer.ScrollBarImageTransparency = focusScrollSnapshot.ScrollBarImageTransparency
			gridContainer.CanvasPosition = focusScrollSnapshot.CanvasPosition
		end
	end
	focusScrollSnapshot = nil
end

local function restoreGridCards(animate: boolean, token: number?, excludedView: any?)
	for index, view in ipairs(gridViews) do
		local object = cardGui(view)
		if object and object.Parent then
			if view == excludedView then
				object.Visible = true
				if cardView and type(cardView.SetCardGhostHidden) == "function" then cardView.SetCardGhostHidden(view, true) end
			else
				if cardView and type(cardView.SetCardGhostHidden) == "function" then cardView.SetCardGhostHidden(view, false) end
				if type(view.RestoreGridState) == "function" then
					view:RestoreGridState()
				else
					if UIAnimator.Cancel then UIAnimator.Cancel(object) end
					if UIAnimator.RestoreDesign then UIAnimator.RestoreDesign(object) end
					object.Visible = true
				end
				if animate and type(view.SetScaleFactor) == "function" then
					view:SetScaleFactor("Hide", 0, false)
					local stagger = math.min((index - 1) * Config.UI.Focus.GridStep, Config.UI.Stagger.Max)
					scheduleFocus(stagger, token or focusToken, function()
						if object.Parent then view:SetScaleFactor("Hide", 1, true, math.max(0.01, Config.UI.Focus.ReturnTime - stagger)) end
					end)
				end
			end
		end
	end
	if examplesPanel and examplesPanel.Parent then
		if UIAnimator.RestoreDesign then UIAnimator.RestoreDesign(examplesPanel) end
		examplesPanel.Visible = true
		if animate then
			UIAnimator.ScaleIn({ examplesPanel }, { Step = 0, Time = Config.UI.Focus.ReturnTime, Scale = false, Reset = true })
		end
	end
end

local function restoreFocusGeometry()
	if focusDim then focusDim:Destroy(); focusDim = nil end
	for object, snapshot in pairs(focusControlDesign) do
		if object.Parent then
			if UIAnimator.Cancel then UIAnimator.Cancel(object) end
			if UIAnimator.RestoreDesign then UIAnimator.RestoreDesign(object) end
			object.Position = snapshot.Position
			object.AnchorPoint = snapshot.AnchorPoint
			object.Size = snapshot.Size
			object.Active = snapshot.Active
			if snapshot.Interactable ~= nil then setInteractable(object, snapshot.Interactable) end
			if object:IsA("GuiButton") and snapshot.AutoButtonColor ~= nil then object.AutoButtonColor = snapshot.AutoButtonColor end
			for descendant, zIndex in pairs(snapshot.ZIndexes) do
				if descendant.Parent then descendant.ZIndex = zIndex end
			end
			object.Visible = snapshot.Visible
		end
	end
	if lockInButton and lockInButton.Parent then
		if UIAnimator.Cancel then UIAnimator.Cancel(lockInButton) end
		if UIAnimator.RestoreDesign then UIAnimator.RestoreDesign(lockInButton) end
	end
	focusHintTargetPosition = nil
	returnButtonTargetPosition = nil
end

cardGui = function(view: any): GuiObject?
	if not view then return nil end
	if typeof(view) == "Instance" and view:IsA("GuiObject") then return view end
	if type(view.GetGui) == "function" then
		local result = view:GetGui()
		return if result and result:IsA("GuiObject") then result else nil
	end
	local result = view.Instance
	return if result and result:IsA("GuiObject") then result else nil
end

debugCardFocus = function(message: string)
	if Config.Debug.CardFocus == true then print(string.format("%s: [CardFocus] %s", Config.Game.DisplayName, message)) end
end

local function countFocusClones(): number
	if not roundScreen then return 0 end
	local count = 0
	for _, object in ipairs(roundScreen:GetDescendants()) do
		if object.Name == "FocusedCardClone" then count += 1 end
	end
	return count
end

local function debugFocusGeometry(stage: string, original: GuiObject?, stageRect: {pos: Vector2, size: Vector2}?, target: {center: Vector2, size: Vector2}?, clone: GuiObject?)
	if Config.Debug.CardFocus ~= true then return end
	local originalText = if original then string.format("pos=%s size=%s", tostring(original.AbsolutePosition), tostring(original.AbsoluteSize)) else "missing"
	local layerText = if focusLayer then string.format("pos=%s size=%s", tostring(focusLayer.AbsolutePosition), tostring(focusLayer.AbsoluteSize)) else "missing"
	local stageText = if stageRect then string.format("pos=%s size=%s", tostring(stageRect.pos), tostring(stageRect.size)) else "missing"
	local targetText = if target then string.format("center=%s size=%s", tostring(target.center), tostring(target.size)) else "missing"
	local cloneText = if clone then string.format("parent=%s anchor=%s pos=%s size=%s", clone.Parent and clone.Parent:GetFullName() or "nil", tostring(clone.AnchorPoint), tostring(clone.Position), tostring(clone.Size)) else "missing"
	print(string.format("%s: [CardFocus:%s] original{%s} layer{%s} stage{%s} target{%s} clone{%s} clones=%d", Config.Game.DisplayName, stage, originalText, layerText, stageText, targetText, cloneText, countFocusClones()))
end

setInteractable = function(object: GuiObject, enabled: boolean)
	pcall(function() object.Interactable = enabled end)
end

local function clearGridPointerStates()
	for _, view in ipairs(gridViews) do
		if type(view.ClearHoverPress) == "function" then view:ClearHoverPress() end
	end
end


local function ensureFocusedReturnButton()
	if not returnButton or not returnButton.Parent then return end
	ensureFocusAncestorsVisible(returnButton)
	returnButton.Visible = true
	returnButton.Active = true
	setInteractable(returnButton, true)
	local highestZIndex = 0
	if focusLayer then
		for _, descendant in ipairs(focusLayer:GetDescendants()) do
			if descendant:IsA("GuiObject") and descendant ~= returnButton and not descendant:IsDescendantOf(returnButton) then
				highestZIndex = math.max(highestZIndex, descendant.ZIndex)
			end
		end
		focusLayer.Active = false
		setInteractable(focusLayer, true)
	end
	returnButton.ZIndex = math.clamp(highestZIndex + 1, 1, 10000)
	local ancestor = returnButton.Parent
	while ancestor do
		if ancestor:IsA("GuiObject") then setInteractable(ancestor, true) end
		if ancestor == gui then break end
		ancestor = ancestor.Parent
	end
end

local function debugFocusedReturnButton()
	if Config.Debug.CardFocus ~= true or not returnButton then return end
	local interactable = "<unavailable>"
	pcall(function() interactable = tostring(returnButton.Interactable) end)
	print(string.format("%s: [Return] button ClassName=%s Active=%s Interactable=%s Visible=%s ZIndex=%d AbsPos=%s AbsSize=%s", Config.Game.DisplayName, returnButton.ClassName, tostring(returnButton.Active), interactable, tostring(returnButton.Visible), returnButton.ZIndex, tostring(returnButton.AbsolutePosition), tostring(returnButton.AbsoluteSize)))
	local ancestor = returnButton.Parent
	while ancestor do
		local visible, active, ancestorInteractable, zIndex = "n/a", "n/a", "n/a", "n/a"
		if ancestor:IsA("GuiObject") then
			visible = tostring(ancestor.Visible)
			active = tostring(ancestor.Active)
			zIndex = tostring(ancestor.ZIndex)
			pcall(function() ancestorInteractable = tostring(ancestor.Interactable) end)
		elseif ancestor:IsA("ScreenGui") then
			visible = tostring(ancestor.Enabled)
		end
		print(string.format("%s: [Return] ancestor name=%s ClassName=%s Visible=%s Active=%s Interactable=%s ZIndex=%s", Config.Game.DisplayName, ancestor.Name, ancestor.ClassName, visible, active, ancestorInteractable, zIndex))
		if ancestor == gui then break end
		ancestor = ancestor.Parent
	end
end
local function transitionFocusState(nextState: string, cardId: string?)
	if focusState == nextState and (nextState ~= "Focused" or focusedCardId == cardId) then return end
	local previous = focusState
	focusState = nextState
	focusedCardId = if nextState == "Focused" then cardId else nil
	if nextState == "Focused" then
		ensureFocusedReturnButton()
		debugFocusedReturnButton()
	end
	debugCardFocus(string.format("%s->%s card=%s", previous, nextState, cardId or selectedCardId or "none"))
	if nextState ~= "Browsing" then clearGridPointerStates() end
	if focusClone and focusLayer and (nextState == "Focused" or nextState == "Browsing" or nextState == "Locking" or nextState == "Returning") then
		focusLayer.Visible = true
	end
	if nextState == "Focused" or nextState == "Browsing" or nextState == "Locking" or nextState == "Locked" or nextState == "Returning" then
		for _, listener in ipairs(table.clone(focusChangedListeners)) do
			if listener.Connected then
				local ok, failure = pcall(listener.Callback, nextState, if nextState == "Focused" then cardId else selectedCardId)
				if not ok then warn(string.format("%s: focus listener failed: %s", Config.Game.DisplayName, tostring(failure))) end
			end
		end
	end
	if nextState == "Returning" then
		local stateToken = focusToken
		local timeout = math.max(1, Config.UI.Focus.ReturnTime + 0.5)
		task.delay(timeout, function()
			if focusToken ~= stateToken or focusState ~= nextState then return end
			local warningKey = nextState .. ":" .. tostring(stateToken)
			if not warnedFocusRecoveries[warningKey] then
				warnedFocusRecoveries[warningKey] = true
				warn(string.format("%s: [CardFocus] recovering stuck focus state=%s token=%d", Config.Game.DisplayName, nextState, stateToken))
			end
			focusBusy = false
			pendingAutoLock = false
			lockPending = false
			if clearFocus then clearFocus() elseif failFocusToSelection then failFocusToSelection() end
			if focusState ~= "Browsing" and not locked then transitionFocusState("Browsing") end
		end)
	end
end

local lastGridGateDebug: string? = nil

local function IsGridInteractive(): boolean
	local allowed = true
	local reason = "ready"
	if focusState ~= "Browsing" then
		allowed = false
		reason = "focus state is " .. focusState
	elseif not introFinished then
		allowed = false
		reason = "intro is not finished"
	elseif type(UIAnimator.IsClosing) == "function" and roundScreen and UIAnimator.IsClosing(roundScreen) then
		allowed = false
		reason = "RoundScreen is closing"
	elseif focusLayer and focusLayer.Visible then
		allowed = false
		reason = "FocusLayer is visible"
	end
	local gateDebug = string.format("IsGridInteractive=%s reason=%s", tostring(allowed), reason)
	if gateDebug ~= lastGridGateDebug then
		debugCardFocus(gateDebug)
		lastGridGateDebug = gateDebug
	end
	if not allowed then clearGridPointerStates() end
	return allowed
end

local function attemptFocusCleanup(label: string, callback: () -> ())
	local ok, failure = pcall(callback)
	if not ok then debugCardFocus(label .. " cleanup failed: " .. tostring(failure)) end
	return ok
end

local function deterministicFocusRestore(clearSelection: boolean)
	cancelFocusAnimations()
	if focusCloneDestroyConnection then focusCloneDestroyConnection:Disconnect(); focusCloneDestroyConnection = nil end
	if focusClone then
		local cloneObject = focusClone
		local cloneGui = cardGui(cloneObject)
		if cloneGui and UIAnimator.Clear then attemptFocusCleanup("clone animator", function() UIAnimator.Clear(cloneGui) end) end
		if type(cloneObject.Destroy) == "function" then attemptFocusCleanup("clone destroy", function() cloneObject:Destroy() end)
		elseif cloneGui and cloneGui.Parent then attemptFocusCleanup("clone gui destroy", function() cloneGui:Destroy() end) end
		focusClone = nil
	end
	if focusDim then attemptFocusCleanup("dim destroy", function() focusDim:Destroy() end); focusDim = nil end
	attemptFocusCleanup("grid presentation", restoreGridPresentation)
	attemptFocusCleanup("grid cards", function() restoreGridCards(false) end)
	attemptFocusCleanup("control geometry", restoreFocusGeometry)
	attemptFocusCleanup("control visibility", function() setFocusControlsVisible(false, false) end)
	attemptFocusCleanup("focus layer", hideFocusLayer)
	if clearSelection then
		focusedView = nil
		selectedCardId = nil
		attemptFocusCleanup("selected card label", restoreSelectedCardName)
	end
	focusBusy = false
	focusArrivalComplete = false
	pendingAutoLock = false
end

failFocusToSelection = function()
	local selected = selectedCardId
	focusToken += 1
	focusFallbackForRound = true
	focusModeAvailable = false
	transitionFocusState(if locked then "Locked" else "Browsing", nil)
	deterministicFocusRestore(false)
	focusedView = nil
	selectedCardId = selected
	if selected then
		for _, view in ipairs(gridViews) do view:SetSelected(view.CardId == selected) end
	end
	if lockButtonOriginalText then setLockButtonText(lockButtonOriginalText) end
	setButtonEnabled(lockInButton, gridActive and selectedCardId ~= nil and not locked and not lockPending)
end

clearFocus = function()
	focusToken += 1
	transitionFocusState("Browsing", nil)
	deterministicFocusRestore(true)
	if lockButtonOriginalText then setLockButtonText(lockButtonOriginalText) end
	lockPending = false
	clearGridPointerStates()
end


local function cancelTimer()
	if uiController and type(uiController.StopTimer) == "function" then uiController.StopTimer() end
end

local function cancelRoundTasks()
	roundToken += 1
	cancelTimer()
end

local function clearCards()
	if clearFocus then clearFocus() end
	clearConnections(cardConnections)
	for _, view in ipairs(cardViews) do
		if view and type(view.Destroy) == "function" then view:Destroy() end
	end
	table.clear(cardViews)
	table.clear(gridViews)
	table.clear(gridViewById)
	table.clear(gridDtoById)
	if lockedCardView then
		lockedCardView:Destroy()
		lockedCardView = nil
	end
end

local function clearOptions()
	clearConnections(optionConnections)
	for _, object in ipairs(optionClones) do
		if object.Parent then
			UIAnimator.Clear(object)
			object:Destroy()
		end
	end
	table.clear(optionClones)
end

local function showRoundScreen(phase: string)
	if uiController and type(uiController.Show) == "function" then uiController.Show(phase) end
	if roundScreen and roundScreen.Parent then roundScreen.Visible = true end
end

local function staggerViews(views: {any}, horizontalDirection: number?)
	local objects: {Instance} = {}
	local positionTargets: {[Instance]: {From: UDim2, To: UDim2}} = {}
	for _, view in ipairs(views) do
		local instance = view and view.Instance
		if instance and instance:IsA("GuiObject") and instance.Parent then
			trackAnimation(instance)
			table.insert(objects, instance)
			if horizontalDirection then
				local target = instance.Position
				local from = UDim2.new(
					target.X.Scale + horizontalDirection * Config.UI.Slide.Offset,
					target.X.Offset,
					target.Y.Scale,
					target.Y.Offset
				)
				positionTargets[instance] = { From = from, To = target }
			end
		end
	end
	local opts: {[string]: any} = {}
	if horizontalDirection then opts.PositionTargets = positionTargets end
	UIAnimator.Stagger(objects, opts)
end

local function setGridEnabled(enabled: boolean)
	gridActive = enabled
	introFinished = enabled
	if not enabled then clearGridPointerStates() end
	for _, view in ipairs(gridViews) do
		if view.CardId then view:SetState(if enabled then "Normal" else "Dim") end
	end
	setButtonEnabled(lockInButton, enabled and selectedCardId ~= nil and not locked and not lockPending)
end

local function populateSampleCards(cardDtos: any, container: GuiObject?, state: string, direction: number)
	if not container or not container.Parent or not cardView or type(cardView.Create) ~= "function" or type(cardDtos) ~= "table" then return end
	local views = {}
	for _, dto in ipairs(cardDtos) do
		local view = cardView.Create(dto, container, { clickable = false })
		if view then
			view:SetState(state)
			table.insert(cardViews, view)
			table.insert(views, view)
		end
	end
	staggerViews(views, direction)
end

local function findCardGrid(): GuiObject?
	return if gridContainer and gridContainer.Parent then gridContainer else nil
end

local function populateGrid(cardDtos: any)
	if not cardView or type(cardView.Create) ~= "function" or type(cardDtos) ~= "table" then return end
	local grid = findCardGrid()
	if not grid then return end
	local edgePadding = math.max(0, tonumber(Config.UI.Card.HoverEdgePadding) or 0)
	if edgePadding > 0 and not grid:FindFirstChildWhichIsA("UIPadding") then
		local padding = Instance.new("UIPadding")
		padding.Name = "CardHoverPadding"
		padding.PaddingLeft = UDim.new(0, edgePadding)
		padding.PaddingRight = UDim.new(0, edgePadding)
		padding.PaddingTop = UDim.new(0, edgePadding)
		padding.PaddingBottom = UDim.new(0, edgePadding)
		padding.Parent = grid
	end
	local layout = grid:FindFirstChildWhichIsA("UIGridLayout")
	if not layout then
		warnMissingGui("GuessTheRuleGui.MatchHUD.RoundScreen.GridPanel.Container.UIGridLayout", grid)
	else
		layout.FillDirectionMaxCells = math.ceil(math.sqrt(Config.Game.GridSize))
	end

	local views = {}
	for index, dto in ipairs(cardDtos) do
		local view = cardView.Create(dto, grid, { clickable = true, IsGridInteractive = IsGridInteractive })
		if view then
			view.Instance.LayoutOrder = index
			view:SetState(if introFinished then "Normal" else "Dim", true)
			table.insert(cardViews, view)
			table.insert(gridViews, view)
			gridViewById[dto.id] = view
			gridDtoById[dto.id] = dto
			table.insert(views, view)
			local clicked = view.Clicked
			if clicked then
				table.insert(cardConnections, clicked:Connect(function(cardId: string)
					if type(cardId) ~= "string" or not IsGridInteractive() then return end
					if tutorialCardFilter and not tutorialCardFilter(cardId) then
						if cardView and type(cardView.Shake) == "function" then cardView.Shake(gridViewById[cardId]) end
						return
					end
					local liveView = gridViewById[cardId]
					local liveDto = gridDtoById[cardId]
					if liveView and liveDto and focusCard then focusCard(liveView, liveDto) end
				end))
			end
		end
	end
	staggerViews(views)
end

local function checkGridIntegrity(): (boolean, string)
	if #gridViews ~= #cachedGridPayload then return false, string.format("card count %d expected %d", #gridViews, #cachedGridPayload) end
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	for index, view in ipairs(gridViews) do
		local object = cardGui(view)
		if not object or not object.Parent then return false, string.format("card %d instance missing", index) end
		if not object.Visible then return false, string.format("%s is hidden", object.Name) end
		if type(view.IsHitTargetReady) ~= "function" or not view:IsHitTargetReady() then
			return false, string.format("%s hit target is not active/interactable", object.Name)
		end
		if type(view.IsScaleReset) ~= "function" or not view:IsScaleReset() then
			return false, string.format("%s CardScale is not reset", object.Name)
		end
		if type(view.IsZIndexReset) == "function" and not view:IsZIndexReset() then
			return false, string.format("%s ZIndex values are not at BaseZIndex", object.Name)
		end
		local scaleCount = 0
		for _, descendant in ipairs(object:GetDescendants()) do
			if descendant:IsA("UIScale") then
				scaleCount += 1
				if descendant.Name ~= "CardScale" then return false, string.format("%s has extra UIScale %s", object.Name, descendant.Name) end
			end
		end
		if scaleCount ~= 1 then return false, string.format("%s has %d UIScale instances", object.Name, scaleCount) end
		if playerGui and view.ClickTarget and view.ClickTarget:IsA("GuiObject") then
			local center = object.AbsolutePosition + object.AbsoluteSize * 0.5
			local stack = playerGui:GetGuiObjectsAtPosition(math.floor(center.X), math.floor(center.Y))
			local targetIndex = table.find(stack, view.ClickTarget)
			if not targetIndex then return false, string.format("%s HitArea is not in the card-center hit stack", object.Name) end
			for stackIndex = 1, targetIndex - 1 do
				local overlay = stack[stackIndex]
				if overlay.Active and overlay.Interactable and overlay.Visible and not overlay:IsDescendantOf(object) then
					return false, string.format("%s is blocked at card center by %s", object.Name, overlay:GetFullName())
				end
			end
		end
	end
	return true, "all cards restored"
end

local function destroyGridViewsOnly()
	clearConnections(cardConnections)
	for _, view in ipairs(gridViews) do
		if view and type(view.Destroy) == "function" then view:Destroy() end
		local index = table.find(cardViews, view)
		if index then table.remove(cardViews, index) end
	end
	table.clear(gridViews)
	table.clear(gridViewById)
	table.clear(gridDtoById)
end

local function RebuildGrid()
	debugCardFocus("RebuildGrid invoked from Return integrity failure")
	destroyGridViewsOnly()
	if gridContainer then gridContainer.Visible = true end
	setFocusControlsVisible(false, false)
	transitionFocusState("Browsing")
	hideFocusLayer()
	selectedCardId = nil
	focusedCardId = nil
	focusedView = nil
	populateGrid(cachedGridPayload)
	for _, view in ipairs(gridViews) do view:RestoreGridState() end
	setButtonEnabled(lockInButton, false)
end

sendLockCard = function(isAutomatic: boolean): boolean
	if not selectedCardId or locked or lockPending then return false end
	if focusReferencesAvailable() and focusState ~= "Focused" then return false end
	if not uiController or type(uiController.Send) ~= "function" then
		warn(string.format("%s: UIController.Send is unavailable for LockCard", Config.Game.DisplayName))
		return false
	end
	lockPending = true
	transitionFocusState("Locking", selectedCardId)
	pendingAutoLock = false
	clearGridPointerStates()
	setButtonEnabled(lockInButton, false)
	setLockButtonText("LOCKING…")
	setFocusControlsVisible(false, false)
	if isAutomatic then setText({ "PickStatusLabel" }, "Locking your selected card…", true) end
	uiController.Send("LockCard", { cardId = selectedCardId })
	return true
end

local function legacySelectCard(view: any, dto: {[string]: any})
	if selectedCardId == view.CardId then
		selectedCardId = nil
		for _, item in ipairs(gridViews) do
			item:SetSelected(false)
			item:SetState("Normal")
		end
		restoreSelectedCardName()
		setButtonEnabled(lockInButton, false)
		return
	end
	selectedCardId = view.CardId
	for _, item in ipairs(gridViews) do item:SetSelected(item.CardId == selectedCardId) end
	setText({ "SelectedCardName", "SelectedCardLabel" }, tostring(dto.name or ""), true)
	local lockButton = lockInButton
	if lockButton and lockButton:IsA("GuiButton") then
		setButtonEnabled(lockButton, true)
		trackAnimation(lockButton)
		UIAnimator.Pulse(lockButton)
	end
end

layoutFocusStack = function(original: GuiObject): any
	if not focusLayer or not gridPanel then return nil end
	focusHintFitVisible = true
	focusStage = if Config.UI.Focus.UseFocusSlot == true and focusSlot and focusSlot.Parent then focusSlot else gridContainer or gridPanel
	local stage = focusStage
	local stageTop = stage.AbsolutePosition.Y
	local stageBottom = stageTop + stage.AbsoluteSize.Y
	local title = findNamed(roundScreen, { "MatchTitle", "RoundTitle", "RoundLabel", "PhaseLabel", "Title" })
	if title and title:IsA("GuiObject") and title.Visible then
		local titleBottom = title.AbsolutePosition.Y + title.AbsoluteSize.Y
		if titleBottom > stageTop and title.AbsolutePosition.Y < stageBottom then stageTop = titleBottom + Config.UI.Focus.Gap end
	end
	local stageRect = {
		pos = Vector2.new(stage.AbsolutePosition.X, stageTop),
		size = Vector2.new(stage.AbsoluteSize.X, math.max(0, stageBottom - stageTop)),
	}
	local stagePadding = math.max(0, tonumber(Config.UI.Focus.Padding) or 0) * math.min(stageRect.size.X, stageRect.size.Y)
	stageRect.pos += Vector2.new(stagePadding, stagePadding)
	stageRect.size -= Vector2.new(stagePadding * 2, stagePadding * 2)
	local function dimensionFromDesign(control: GuiObject?, axis: "X" | "Y"): number
		if not control then return 0 end
		local absolute = if axis == "X" then control.AbsoluteSize.X else control.AbsoluteSize.Y
		if absolute > 0 then return absolute end
		local design = if axis == "X" then control.Size.X else control.Size.Y
		return math.max(0, design.Scale * (if axis == "X" then stageRect.size.X else stageRect.size.Y) + design.Offset)
	end
	local hintWidth = math.clamp(math.max(dimensionFromDesign(focusHint, "X"), 160), 1, math.max(1, stageRect.size.X))
	local buttonWidth = math.clamp(math.max(dimensionFromDesign(returnButton, "X"), 120), 1, math.max(1, stageRect.size.X))
	local hintHeight = math.max(dimensionFromDesign(focusHint, "Y"), 28)
	local buttonHeight = math.max(dimensionFromDesign(returnButton, "Y"), 40)
	local gap = math.max(0, tonumber(Config.UI.Focus.Gap) or 12)
	local maxWidth = math.max(1, stageRect.size.X * 0.78)
	local controlsHeight = hintHeight + buttonHeight + gap * 2
	local availableHeight = math.max(1, stageRect.size.Y - controlsHeight - gap)
	local maxFraction = math.clamp(tonumber(Config.UI.Focus.MaxHeightFraction) or 0.62, 0.05, 1)
	local maxHeight = math.max(1, math.min(stageRect.size.Y * maxFraction, availableHeight))
	local source = original.AbsoluteSize
	local aspect = if source.Y > 0 then source.X / source.Y else 0.75
	local cardHeight = math.min(maxHeight, maxWidth / math.max(aspect, 0.2))
	local cardWidth = cardHeight * aspect
	local minSize = math.max(1, tonumber(Config.UI.Focus.MinCardSize) or 80)
	if cardHeight >= minSize and cardWidth >= minSize then
		cardHeight = math.max(cardHeight, minSize)
		cardWidth = math.max(cardWidth, minSize)
	end
	cardWidth = math.min(cardWidth, maxWidth)
	cardHeight = math.min(cardHeight, maxHeight)
	local available = math.max(1, stageRect.size.Y - 2 * gap)
	local function requiredStackHeight(): number
		return cardHeight + hintHeight + buttonHeight + gap * (if hintHeight > 0 then 2 else 1)
	end
	if requiredStackHeight() > available and cardHeight > minSize then
		cardHeight = minSize
		cardWidth = math.min(maxWidth, math.max(minSize, cardHeight * aspect))
	end
	if requiredStackHeight() > available then gap = math.min(gap, 6) end
	if requiredStackHeight() > available then buttonHeight = math.max(1, buttonHeight * 0.8) end
	if requiredStackHeight() > available then
		cardHeight = math.max(1, available - hintHeight - buttonHeight - gap * (if hintHeight > 0 then 2 else 1))
		cardWidth = math.min(cardWidth, cardHeight * aspect)
	end
	local totalHeight = requiredStackHeight()
	local groupTop = math.clamp(stageRect.pos.Y + (stageRect.size.Y - totalHeight) * 0.5, stageRect.pos.Y, math.max(stageRect.pos.Y, stageRect.pos.Y + stageRect.size.Y - totalHeight))
	local centerX = stageRect.pos.X + stageRect.size.X * 0.5
	local cardRect = { pos = Vector2.new(centerX - cardWidth * 0.5, groupTop), size = Vector2.new(cardWidth, cardHeight) }
	local hintRect = { pos = Vector2.new(centerX - hintWidth * 0.5, groupTop + cardHeight + gap), size = Vector2.new(hintWidth, hintHeight) }
	local buttonY = hintRect.pos.Y + hintHeight + gap
	local buttonRect = { pos = Vector2.new(centerX - buttonWidth * 0.5, buttonY), size = Vector2.new(buttonWidth, buttonHeight) }
	local cardTarget = ToLayer(cardRect)
	local hintTarget = ToLayer(hintRect)
	local buttonTarget = ToLayer(buttonRect)
	focusHintTargetPosition = UDim2.fromOffset(hintTarget.center.X, hintTarget.center.Y)
	returnButtonTargetPosition = UDim2.fromOffset(buttonTarget.center.X, buttonTarget.center.Y)
	local controls: {GuiObject} = {}
	if focusHint then table.insert(controls, focusHint) end
	if returnButton then table.insert(controls, returnButton) end
	for _, control in ipairs(controls) do
		control.AnchorPoint = Vector2.new(0.5, 0.5)
		control.ZIndex = 9998
		for _, descendant in ipairs(control:GetDescendants()) do
			if descendant:IsA("GuiObject") then descendant.ZIndex = 9998 end
		end
	end
	if focusHint then focusHintFitVisible = true; focusHint.Size = UDim2.fromOffset(hintRect.size.X, hintRect.size.Y) end
	if returnButton then returnButton.Size = UDim2.fromOffset(buttonRect.size.X, buttonRect.size.Y) end
	local stackBottom = buttonRect.pos.Y + buttonRect.size.Y
	local overflow = math.max(0, stageRect.pos.Y - groupTop) + math.max(0, stackBottom - (stageRect.pos.Y + stageRect.size.Y))
	debugCardFocus(string.format("focus fit stage=%s stackTop=%.1f stackBottom=%.1f overflow=%.1f card=%.1fx%.1f gap=%.1f hint=%.1f return=%.1f", tostring(stage:GetFullName()), groupTop, stackBottom, overflow, cardWidth, cardHeight, gap, hintHeight, buttonHeight))
	return stageRect, cardTarget, hintTarget, buttonTarget
end

verifyFocusControlsAfterAnimation = function()
	if not focusLayer then return end
	focusLayer.Visible = true
	ensureFocusAncestorsVisible(returnButton)
	ensureFocusAncestorsVisible(focusHint)
	if returnButton then returnButton.Visible = true end
	if focusHint then focusHint.Visible = true end
	local needsLayout = false
	for _, control in ipairs({ returnButton, focusHint }) do
		if control and (control.AbsoluteSize.X <= 0 or control.AbsoluteSize.Y <= 0) then needsLayout = true end
	end
	if needsLayout then
		local original = cardGui(focusedView)
		if original and layoutFocusStack then
			local ok, failure = pcall(layoutFocusStack, original)
			if not ok then debugCardFocus("focus control one-time layout recompute failed: " .. tostring(failure)) end
		end
		if returnButton and returnButtonTargetPosition then
			returnButton.Position = returnButtonTargetPosition
			returnButton.Visible = true
		end
		if focusHint and focusHintTargetPosition then
			focusHint.Position = focusHintTargetPosition
			focusHint.Visible = true
		end
	end
	if returnButton then
		returnButton.Active = focusState == "Focused"
		setInteractable(returnButton, focusState == "Focused")
	end
	task.defer(debugFocusControls)
end

local function setCloneTarget(clone: GuiObject, target: {center: Vector2, size: Vector2})
	clone.AnchorPoint = Vector2.new(0.5, 0.5)
	clone.Position = UDim2.fromOffset(target.center.X, target.center.Y)
	clone.Size = UDim2.fromOffset(target.size.X, target.size.Y)
end

local function finishFocusArrival(token: number, clone: GuiObject)
	if token ~= focusToken or focusClone ~= clone or focusState ~= "Focused" or not focusBusy then return end
	if not focusReferencesAvailable() then
		if failFocusToSelection then failFocusToSelection() end
		return
	end
	focusArrivalComplete = true
	focusBusy = false
	setFocusControlsVisible(true, true)
	debugFocusGeometry("arrived", cardGui(focusedView), nil, nil, clone)

	local tutorialMode = uiController and type(uiController.IsTutorial) == "function" and uiController.IsTutorial()
	if not tutorialMode and (pendingAutoLock or (currentPickEndsAt and workspace:GetServerTimeNow() >= currentPickEndsAt)) then
		pendingAutoLock = false
		autoLockHandled = true
		if sendLockCard then sendLockCard(true) end
	end
end

local function raiseFocusClone(cloneGui: GuiObject)
	local z = 9997
	cloneGui.ZIndex = z
	for _, descendant in ipairs(cloneGui:GetDescendants()) do
		if descendant:IsA("GuiObject") then descendant.ZIndex = z end
	end
end

focusCard = function(view: any, dto: {[string]: any})
	if not IsGridInteractive() then return end
	if not focusReferencesAvailable() then
		focusFallbackForRound = true
		focusModeAvailable = false
		legacySelectCard(view, dto)
		return
	end
	local original = cardGui(view)
	local layer = focusLayer
	if not original or not original.Parent or not layer or not cardView then
		focusFallbackForRound = true
		focusModeAvailable = false
		legacySelectCard(view, dto)
		return
	end
	if focusClone and clearFocus then clearFocus() end
	layer.Visible = true
	layer.Active = false
	setFocusLayerInput(false)
	saveGridPresentation()
	focusToken += 1
	local token = focusToken
	focusBusy = true
	focusArrivalComplete = false
	pendingAutoLock = false
	selectedCardId = view.CardId
	focusedView = view
	local ok, stageRect, target, hintTarget, buttonTarget = pcall(function()
		RunService.Heartbeat:Wait()
		if token ~= focusToken or not original.Parent then return nil end
		return layoutFocusStack(original)
	end)
	if not ok or not stageRect or not target or not hintTarget or not buttonTarget or token ~= focusToken then
		if failFocusToSelection then failFocusToSelection() end
		return
	end
	local startTarget = ToLayer(focusScreenRect(original))
	local clone = cardView.Create(dto, layer, { clickable = false, Large = true, FocusClone = true })
	if not clone then
		if failFocusToSelection then failFocusToSelection() end
		return
	end
	focusClone = clone
	local cloneGui = cardGui(clone)
	if not cloneGui or cloneGui.Parent ~= layer then
		if failFocusToSelection then failFocusToSelection() end
		return
	end
	cloneGui.Name = "FocusedCardClone"
	if focusCloneDestroyConnection then focusCloneDestroyConnection:Disconnect() end
	focusCloneDestroyConnection = cloneGui.Destroying:Connect(function()
		if focusClone ~= clone then return end
		task.defer(function()
			if focusClone == clone and failFocusToSelection then failFocusToSelection() end
		end)
	end)
	for _, descendant in ipairs(cloneGui:GetDescendants()) do
		if descendant:IsA("UIScale") or descendant.Name == "HitArea" or descendant:IsA("GuiButton") or descendant:IsA("TextBox") then
			debugCardFocus("invalid focus clone descendant removed: " .. descendant.Name)
			descendant:Destroy()
		elseif descendant:IsA("GuiObject") then
			local interactive = descendant.Active
			pcall(function() interactive = interactive or descendant.Interactable or descendant.Selectable end)
			if interactive then
				debugCardFocus("interactive focus clone descendant disabled: " .. descendant.Name)
				descendant.Active = false
				pcall(function() descendant.Interactable = false; descendant.Selectable = false end)
			end
		end
	end
	cloneGui.AnchorPoint = Vector2.new(0.5, 0.5)
	cloneGui.Position = UDim2.fromOffset(startTarget.center.X, startTarget.center.Y)
	cloneGui.Size = UDim2.fromOffset(startTarget.size.X, startTarget.size.Y)
	cloneGui.Visible = true
	raiseFocusClone(cloneGui)
	if focusLayer then focusLayer.Visible = true end
	if focusHint then snapControl(focusHint, true, focusHintTargetPosition and controlStartPosition(focusHintTargetPosition) or nil) end
	if returnButton then snapControl(returnButton, true, returnButtonTargetPosition and controlStartPosition(returnButtonTargetPosition) or nil) end
	view:SetSelected(true)
	if cardView and type(cardView.SetCardGhostHidden) == "function" then cardView.SetCardGhostHidden(view, true) end
	original.Visible = true
	if focusDim then focusDim:Destroy() end
	focusDim = Instance.new("Frame")
	focusDim.Name = "FocusDim"
	focusDim.BorderSizePixel = 0
	focusDim.BackgroundColor3 = Color3.new(0, 0, 0)
	focusDim.BackgroundTransparency = 1
	focusDim.Active = false
	focusDim.ZIndex = 9000
	local dimTarget = ToLayer(focusScreenRect(gridPanel :: GuiObject))
	focusDim.AnchorPoint = Vector2.new(0.5, 0.5)
	focusDim.Position = UDim2.fromOffset(dimTarget.center.X, dimTarget.center.Y)
	focusDim.Size = UDim2.fromOffset(dimTarget.size.X, dimTarget.size.Y)
	focusDim.Parent = layer
	createFocusTween(focusDim, { BackgroundTransparency = math.clamp(tonumber(Config.UI.Focus.Dim) or 0.35, 0, 1) }, Config.UI.Focus.Time, Enum.EasingDirection.Out, token, nil)
	setText({ "SelectedCardName", "SelectedCardLabel" }, tostring(dto.name or ""), true)
	setFocusHint("Choose another card or lock this one.")
	snapControl(focusHint, true, UDim2.fromOffset(hintTarget.center.X, hintTarget.center.Y))
	snapControl(returnButton, true, UDim2.fromOffset(buttonTarget.center.X, buttonTarget.center.Y))
	transitionFocusState("Focused", view.CardId)
	for index, gridView in ipairs(gridViews) do
		if gridView ~= view and type(gridView.SetScaleFactor) == "function" then
			local stagger = math.min((index - 1) * Config.UI.Focus.GridStep, Config.UI.Stagger.Max)
			scheduleFocus(stagger, token, function()
				if focusState == "Focused" and gridView.SetScaleFactor then gridView:SetScaleFactor("Hide", 0, true, Config.UI.Focus.GridHideTime) end
			end)
		end
	end
	if examplesPanel and examplesPanel.Parent then
		trackAnimation(examplesPanel)
		UIAnimator.ScaleOut({ examplesPanel }, { Step = 0, Time = Config.UI.Focus.GridHideTime, Scale = false, Transparency = Config.UI.Focus.ExamplesDim })
	end
	if lockInButton then
		setButtonEnabled(lockInButton, true)
		trackAnimation(lockInButton)
		UIAnimator.Pulse(lockInButton)
	end
	if soundController and type(soundController.Play) == "function" then soundController.Play("Select") end
	debugFocusGeometry("start", original, stageRect, target, cloneGui)
	local completed = false
	local function arrived()
		if completed then return end
		completed = true
		if token ~= focusToken or focusClone ~= clone then return end
		setCloneTarget(cloneGui, target)
		finishFocusArrival(token, cloneGui)
	end
	local tween = createFocusTween(cloneGui, {
		Position = UDim2.fromOffset(target.center.X, target.center.Y),
		Size = UDim2.fromOffset(target.size.X, target.size.Y),
	}, Config.UI.Focus.Time, Enum.EasingDirection.Out, token, arrived)
	scheduleFocus(Config.UI.Focus.Time + 0.25, token, arrived)
	if not tween then arrived() end
end

returnFocusedCard = function()
	if focusState ~= "Focused" then return end
	transitionFocusState("Returning", focusedCardId)
	local clone = focusClone
	local view = focusedView
	local cloneGui = cardGui(clone)
	local original = cardGui(view)
	if not clone or not view or not cloneGui or not original or not focusLayer then
		focusBusy = false
		if clearFocus then clearFocus() elseif failFocusToSelection then failFocusToSelection() end
		return
	end
	focusBusy = true
	focusToken += 1
	local token = focusToken
	cancelFocusAnimations()
	setButtonEnabled(lockInButton, false)
	if focusDim then createFocusTween(focusDim, { BackgroundTransparency = 1 }, Config.UI.Focus.ReturnTime, Enum.EasingDirection.InOut, token, nil) end
	setFocusControlsVisible(false, true)
	if soundController and type(soundController.Play) == "function" then soundController.Play("Back") end
	local finished = false
	local function finishReturn()
		if finished or token ~= focusToken then return end
		finished = true
		cancelFocusAnimations()
		if focusCloneDestroyConnection then focusCloneDestroyConnection:Disconnect(); focusCloneDestroyConnection = nil end
		if cloneGui.Parent then
			if UIAnimator.Cancel then attemptFocusCleanup("return tween cancel", function() UIAnimator.Cancel(cloneGui) end) end
			if UIAnimator.Clear then attemptFocusCleanup("return clone animator", function() UIAnimator.Clear(cloneGui) end) end
		end
		if clone and type(clone.Destroy) == "function" then attemptFocusCleanup("return clone destroy", function() clone:Destroy() end)
		elseif cloneGui.Parent then attemptFocusCleanup("return clone gui destroy", function() cloneGui:Destroy() end) end
		focusClone = nil
		if focusDim then attemptFocusCleanup("return dim destroy", function() focusDim:Destroy() end); focusDim = nil end
		attemptFocusCleanup("return grid presentation", restoreGridPresentation)
		attemptFocusCleanup("return grid cards", function() restoreGridCards(false) end)
		if original.Parent then
			attemptFocusCleanup("return original visibility", function()
				original.Visible = true
				if cardView and type(cardView.SetCardGhostHidden) == "function" then cardView.SetCardGhostHidden(view, false) end
			end)
		end
		attemptFocusCleanup("return control geometry", restoreFocusGeometry)
		attemptFocusCleanup("return control visibility", function() setFocusControlsVisible(false, false) end)
		transitionFocusState("Browsing")
		attemptFocusCleanup("return focus layer", hideFocusLayer)
		focusedView = nil
		selectedCardId = nil
		attemptFocusCleanup("return selected label", restoreSelectedCardName)
		if focusHintTextObject and focusHintTextObject.Parent and focusHintOriginalText ~= nil then
			attemptFocusCleanup("return hint text", function() (focusHintTextObject :: any).Text = focusHintOriginalText end)
		end
		if lockButtonOriginalText then attemptFocusCleanup("return lock label", function() setLockButtonText(lockButtonOriginalText :: string) end) end
		focusBusy = false
		pendingAutoLock = false
		focusToken += 1
		local integrityOk, reason = false, "integrity check failed"
		local checkOk, checkResult, checkReason = pcall(checkGridIntegrity)
		if checkOk then integrityOk = checkResult; reason = checkReason else reason = tostring(checkResult) end
		debugCardFocus("Return integrity=" .. tostring(integrityOk) .. " reason=" .. tostring(reason))
		if not integrityOk then attemptFocusCleanup("grid rebuild", RebuildGrid) end
		attemptFocusCleanup("lock button state", function() setButtonEnabled(lockInButton, false) end)
	end
	local function beginReturnTween()
		if token ~= focusToken or focusClone ~= clone then return end
		local ok, destination = pcall(function()
			if not original.Parent then error("original card detached") end
			return ToLayer(focusScreenRect(original))
		end)
		if not ok or not destination then finishReturn(); return end
		local done = false
		local function arrived()
			if done or token ~= focusToken then return end
			done = true
			finishReturn()
		end
		local tween = createFocusTween(cloneGui, {
			Position = UDim2.fromOffset(destination.center.X, destination.center.Y),
			Size = UDim2.fromOffset(destination.size.X, destination.size.Y),
		}, Config.UI.Focus.ReturnTime, Enum.EasingDirection.InOut, token, arrived)
		scheduleFocus(Config.UI.Focus.ReturnTime + 0.35, token, arrived)
		if not tween then arrived() end
	end
	local ok = pcall(function()
		restoreGridPresentation()
		if original.Parent then
			original.Visible = true
			if cardView and type(cardView.SetCardGhostHidden) == "function" then cardView.SetCardGhostHidden(view, false) end
		end
		RunService.Heartbeat:Wait()
		if token ~= focusToken then return end
		restoreGridCards(true, token)
		if examplesPanel and examplesPanel.Parent then
			UIAnimator.ScaleIn({ examplesPanel }, { Step = 0, Time = Config.UI.Focus.ReturnTime, Scale = false, Reset = true })
		end
		beginReturnTween()
	end)
	if not ok then finishReturn() end
end

local function finishPickPhase(token: number)
	if token ~= roundToken then return end
	if uiController and type(uiController.IsTutorial) == "function" and uiController.IsTutorial() then return end
	gridActive = false
	introFinished = false
	if focusState == "Browsing" then transitionFocusState("Locked") end
	setButtonEnabled(lockInButton, false)
	if not autoLockHandled then
		autoLockHandled = true
		if focusModeAvailable then
			if focusState == "Focused" then
				if focusBusy then
					pendingAutoLock = true
				elseif sendLockCard then
					sendLockCard(true)
				end
			end
		elseif selectedCardId and not locked and not lockPending and sendLockCard then
			sendLockCard(true)
		end
	end
end

local function runIntroAndPick(introEndsAt: number, pickEndsAt: number, token: number)
	setText({ "PhaseLabel" }, "GET READY", true)
	local timerLabel = findNamed(gui, { "TimerLabel", "MatchTimer", "CountdownLabel" })
	if timerLabel then trackAnimation(timerLabel) end
	if uiController and type(uiController.StartTimer) == "function" then
		uiController.StartTimer(timerLabel, introEndsAt, {
			countdownKey = "Intro",
			Pulse = false,
			OnDone = function()
				if token ~= roundToken then return end
				setText({ "PhaseLabel" }, "PICK A CARD", true)
				showRoundScreen("Pick")
				setGridEnabled(true)
				local grid = findCardGrid()
				if grid then
					trackAnimation(grid)
					UIAnimator.Pulse(grid)
				end
				currentPickEndsAt = pickEndsAt
				if uiController and type(uiController.IsTutorial) == "function" and uiController.IsTutorial() then
					if timerLabel and timerLabel:IsA("GuiObject") then timerLabel.Visible = false end
					return
				end
				uiController.StartTimer(timerLabel, pickEndsAt, {
					countdownKey = "Pick",
					Pulse = true,
					OnDone = function() finishPickPhase(token) end,
				})
			end,
		})
		if uiController and type(uiController.IsTutorial) == "function" and uiController.IsTutorial()
			and timerLabel and timerLabel:IsA("GuiObject") then
			timerLabel.Visible = false
		end
	end
end

local function optionButtonFor(template: GuiObject): GuiButton?
	if template:IsA("GuiButton") then return template end
	local candidate = template:FindFirstChildWhichIsA("GuiButton", true)
	return if candidate and candidate:IsA("GuiButton") then candidate else nil
end

local function optionButtons(): {GuiButton}
	local result: {GuiButton} = {}
	for _, clone in ipairs(optionClones) do
		local candidate: Instance? = if clone:IsA("GuiButton") then clone else clone:FindFirstChildWhichIsA("GuiButton", true)
		if candidate and candidate:IsA("GuiButton") then table.insert(result, candidate) end
	end
	return result
end

local function updateOptionSelection()
	for _, button in ipairs(optionButtons()) do
		local optionId = button:GetAttribute("OptionId")
		local selected = optionId == selectedOptionId
		setButtonEnabled(button, not ruleSubmitted and (not selectedOptionId or selected))
		if selected then
			trackAnimation(button)
			UIAnimator.Pulse(button)
		end
	end
end

local function submitRule(optionId: string)
	if ruleSubmitted or rulePending or type(optionId) ~= "string" then return end
	if not uiController or type(uiController.Send) ~= "function" then
		warn(string.format("%s: UIController.Send is unavailable for SubmitRule", Config.Game.DisplayName))
		return
	end
	selectedOptionId = optionId
	rulePending = true
	updateOptionSelection()
	uiController.Send("SubmitRule", { optionId = optionId })
end

local function populateOptions(options: any)
	clearOptions()
	local template = findNamed(gui, { "RuleOptionTemplate" })
	local container = findNamed(gui, { "RuleOptionsContainer", "RuleOptions" })
	if not template or not template:IsA("GuiObject") or not container then
		warn(string.format("%s: RuleOptionsContainer and RuleOptionTemplate are required", Config.Game.DisplayName))
		return
	end
	template.Visible = false
	if type(options) ~= "table" then return end
	if Config.Debug.Tutorial == true then
		local details = {}
		for _, item in ipairs(options) do table.insert(details, tostring(item.id) .. "=" .. tostring(item.text)) end
		print(string.format("%s: [Tutorial] rule options shuffled=[%s] guide=%s", Config.Game.DisplayName, table.concat(details, ","), tostring(tutorialGuideOptionId)))
	end
	for index, option in ipairs(options) do
		if index > Config.Game.RuleOptionCount then break end
		local clone = template:Clone()
		if UIAnimator.SnapshotDesign then UIAnimator.SnapshotDesign(clone) end
		clone.Name = "RuleOption_" .. tostring(index)
		clone.Visible = true
		clone.LayoutOrder = index
		clone.Parent = container
		local function optionVisualBroken(): boolean
			if clone.AbsoluteSize.X <= 0 or clone.AbsoluteSize.Y <= 0 then return true end
			local hasVisual = false
			local visualObjects: {Instance} = { clone }
			for _, descendant in ipairs(clone:GetDescendants()) do table.insert(visualObjects, descendant) end
			for _, visual in ipairs(visualObjects) do
				if visual:IsA("TextLabel") or visual:IsA("TextButton") then
					if visual.Text ~= "" then
						hasVisual = true
						if visual.TextTransparency < 0.99 then return false end
					end
				elseif visual:IsA("ImageLabel") or visual:IsA("ImageButton") then
					if visual.Image ~= "" then
						hasVisual = true
						if visual.ImageTransparency < 0.99 then return false end
					end
				end
			end
			return clone.BackgroundTransparency >= 0.99 or hasVisual
		end
		if optionVisualBroken() and UIAnimator.RestoreDesign then UIAnimator.RestoreDesign(clone) end
		if Config.Debug.Tutorial == true then print(string.format("%s: [Tutorial] option id=%s text=%s size=(%.1f,%.1f) visible=%s", Config.Game.DisplayName, tostring(option.id), tostring(option.text), clone.AbsoluteSize.X, clone.AbsoluteSize.Y, tostring(clone.Visible))) end
		if optionVisualBroken() and not warnedOptionVisuals[tostring(option.id)] then
			warnedOptionVisuals[tostring(option.id)] = true
			warn(string.format("%s: Rule option %s remains transparent or zero-size after one-time visual restoration", Config.Game.DisplayName, tostring(option.id)))
		end
		clone:SetAttribute("OptionId", option.id)
		table.insert(optionClones, clone)
		trackAnimation(clone)
		local button = optionButtonFor(clone)
		if button then
			button:SetAttribute("OptionId", option.id)
			UIAnimator.BindButton(button)
			if button:IsA("TextButton") then
				button.Text = tostring(option.text)
			else
				local label = button:FindFirstChildWhichIsA("TextLabel", true)
				if label then label.Text = tostring(option.text) end
			end
			table.insert(optionConnections, button.Activated:Connect(function()
				if ruleSubmitted or rulePending then return end
				if tutorialOptionFilter and not tutorialOptionFilter(option.id) then
					if UIAnimator.Shake then UIAnimator.Shake(button) end
					if soundController and type(soundController.Play) == "function" then soundController.Play("Error") end
					if Config.Debug.Tutorial == true then print(string.format("%s: [Tutorial] rule option rejected id=%s text=%s", Config.Game.DisplayName, tostring(option.id), tostring(option.text))) end
					return
				end
				submitRule(option.id)
			end))
		end
	end
	UIAnimator.Stagger(optionClones :: {Instance})
end

local function populateLockedCard(cardDto: any)
	if lockedCardView then
		lockedCardView:Destroy()
		lockedCardView = nil
	end
	if not cardDto then
		local note = findNamed(gui, { "NoCardPointsNote", "NoCardNote" })
		if note and (note:IsA("TextLabel") or note:IsA("TextButton")) then
			trackAnimation(note)
			UIAnimator.FadeText(note, "No card was locked; no card points are possible.")
		end
		setVisible({ "NoCardPointsNote", "NoCardNote" }, true)
		return
	end
	setVisible({ "NoCardPointsNote", "NoCardNote" }, false)
	local slot = findNamed(gui, { "YourCardSlot" })
	if not slot then return end
	if cardView and type(cardView.Create) == "function" then
		lockedCardView = cardView.Create(cardDto, slot, { clickable = false })
		if lockedCardView then
			lockedCardView.Instance.Name = "LockedCardView"
			lockedCardView:SetState("Locked")
			trackAnimation(lockedCardView.Instance)
			UIAnimator.PopIn(lockedCardView.Instance)
		end
	end
end

local function onLockButtonActivated()
	if not gridActive or locked or lockPending or not selectedCardId then return end
	if focusReferencesAvailable() and focusState ~= "Focused" then return end
	if sendLockCard then sendLockCard(false) end
end

local function bindFocusControls()
	table.clear(focusControlDesign)
	captureFocusControl(focusHint)
	captureFocusControl(returnButton)
	if focusLayer and focusLayer.Parent then
		transitionFocusState("Browsing")
		hideFocusLayer()
	end
	if returnButton and returnButton.Parent then
		returnButton.Visible = false
		returnButton.Active = false
		setInteractable(returnButton, false)
		local boundReturn = returnButton
		table.insert(connections, UserInputService.InputBegan:Connect(function(inputObject: InputObject, _processed: boolean)
			if inputObject.UserInputType ~= Enum.UserInputType.MouseButton1 and inputObject.UserInputType ~= Enum.UserInputType.Touch then return end
			local position = inputObject.Position
			local activePlayerGui = player:FindFirstChildOfClass("PlayerGui")
			local ok, stack = pcall(function() return activePlayerGui and activePlayerGui:GetGuiObjectsAtPosition(position.X, position.Y) or {} end)
			if Config.Debug.CardFocus == true then
				if ok and stack then
					for index = 1, math.min(8, #stack) do
						local object = stack[index]
						local interactable = "<unavailable>"
						pcall(function() interactable = tostring(object.Interactable) end)
						print(string.format("%s: [CardFocus] hit-test[%d] name=%s ClassName=%s Active=%s Interactable=%s ZIndex=%d", Config.Game.DisplayName, index, object.Name, object.ClassName, tostring(object.Active), interactable, object.ZIndex))
					end
				else
					print(string.format("%s: [CardFocus] hit-test stack unavailable", Config.Game.DisplayName))
				end
			end
			if focusState ~= "Focused" or not boundReturn.Visible or not boundReturn:IsDescendantOf(gui :: ScreenGui) then return end
			local topLeft = boundReturn.AbsolutePosition
			local size = boundReturn.AbsoluteSize
			if position.X < topLeft.X or position.X > topLeft.X + size.X or position.Y < topLeft.Y or position.Y > topLeft.Y + size.Y then return end
			task.delay(0.05, function()
				if focusState ~= "Focused" or not boundReturn.Visible or not boundReturn:IsDescendantOf(gui :: ScreenGui) then return end
				local latestTopLeft = boundReturn.AbsolutePosition
				local latestSize = boundReturn.AbsoluteSize
				if position.X < latestTopLeft.X or position.X > latestTopLeft.X + latestSize.X or position.Y < latestTopLeft.Y or position.Y > latestTopLeft.Y + latestSize.Y then return end
				print(string.format("%s: [Return] fallback hit-test state=Focused, handled=true", Config.Game.DisplayName))
				returnFocusedCard()
			end)
		end))
		table.insert(connections, boundReturn.Activated:Connect(function(inputObject: InputObject?)
			local state = focusState
			if state ~= "Focused" or not boundReturn.Parent or not boundReturn:IsDescendantOf(gui :: ScreenGui) then return end
			if returnFocusedCard then returnFocusedCard() end
			local handled = focusState == "Returning" or focusState == "Browsing"
			local reason = if handled then "handled" else "return-handler-guard"
			if Config.Debug.CardFocus == true or Config.Debug.Tutorial == true then
				print(string.format("%s: [Return] Activated state=Focused, handled=%s, result=%s", Config.Game.DisplayName, tostring(handled), tostring(focusState)))
				local position = inputObject and inputObject.Position or UserInputService:GetMouseLocation()
				local activePlayerGui = player:FindFirstChildOfClass("PlayerGui")
				local ok, stack = pcall(function() return activePlayerGui and activePlayerGui:GetGuiObjectsAtPosition(position.X, position.Y) or {} end)
				local top = if ok and stack and stack[1] then stack[1]:GetFullName() else "<none>"
				print(string.format("%s: [Return] clicked, state=%s, handled=%s, reason=%s, topmost=%s", Config.Game.DisplayName, tostring(state), tostring(handled), reason, top))
				if handled then print(string.format("%s: [CardFocus] ReturnButton handled state=Focused result=%s", Config.Game.DisplayName, tostring(focusState))) end
			end
		end))
	end
	if roundScreen and roundScreen.Parent then
		table.insert(connections, roundScreen:GetPropertyChangedSignal("Visible"):Connect(function()
			if not roundScreen.Visible then
				introFinished = false
				clearGridPointerStates()
				if focusClone and clearFocus then clearFocus() end
			end
		end))
	end
	if gui then
		table.insert(connections, gui:GetPropertyChangedSignal("Enabled"):Connect(function()
			if not gui.Enabled then
				introFinished = false
				clearGridPointerStates()
				if focusClone and clearFocus then clearFocus() end
			end
		end))
	end
	local function monitorReference(object: Instance?)
		if not object then return end
		table.insert(connections, object.AncestryChanged:Connect(function()
			if focusClone and gui and not object:IsDescendantOf(gui) and failFocusToSelection then
				failFocusToSelection()
			end
		end))
	end
	monitorReference(gridPanel)
	monitorReference(gridContainer)
	monitorReference(lockInButton)
	monitorReference(focusLayer)
	monitorReference(returnButton)
	monitorReference(focusHint)
	monitorReference(focusHintTextObject)
end

local function bindLockButton()
	local button = lockInButton
	if not button then return end
	setButtonEnabled(button, false)
	if lockButtonOriginalText == nil and lockButtonLabel and (lockButtonLabel:IsA("TextButton") or lockButtonLabel:IsA("TextLabel") or lockButtonLabel:IsA("TextBox")) then
		lockButtonOriginalText = lockButtonLabel.Text
	end
	trackAnimation(button)
	table.insert(connections, button.Activated:Connect(onLockButtonActivated))
end

function RoundUI.SetDependencies(cardViewModule: any, uiControllerModule: any, soundControllerModule: any)
	cardView = cardViewModule
	uiController = uiControllerModule
	soundController = soundControllerModule
	if uiController and type(uiController.RegisterPodiumCleanup) == "function" then
		uiController.RegisterPodiumCleanup("RoundUI", function() RoundUI.OnPodiumShow() end)
	end
end

function RoundUI.SetUIAnimator(animator: any)
	if type(animator) == "table" then UIAnimator = animator end
end

function RoundUI.Init(screenGui: ScreenGui)
	setTutorialStatusHidden(false)
	clearConnections(connections)
	clearCards()
	clearOptions()
	clearAnimationTargets()
	gui = screenGui
	table.clear(namedGuiCache)
	for _, name in ipairs({ "RoundScreen", "MatchTitle", "TotalScoreLabel", "RoundLabel", "PhaseLabel", "TimerLabel", "MatchTimer", "CountdownLabel", "PickStatusLabel", "PickProgressLabel", "LockedCountLabel", "WaitingForOthersLabel", "GreenPanel", "RedPanel", "GridPanel", "LockInButton", "FocusLayer", "RulePanel", "YourCardSlot", "NoCardPointsNote", "RuleOptionsContainer" }) do
		findNamed(screenGui, { name })
	end
	lockButtonOriginalText = nil
	focusHintOriginalText = nil
	focusHintTextObject = nil
	selectedCardNameOriginalText = nil
	selectedCardNameObject = nil
	roundScreen = nil
	gridPanel = nil
	gridContainer = nil
	focusSlot = nil
	focusStage = nil
	lockInButton = nil
	lockButtonLabel = nil
	focusLayer = nil
	returnButton = nil
	focusHint = nil
	examplesPanel = nil
	greenPanel = nil
	redPanel = nil
	greenContainer = nil
	redContainer = nil
	focusFallbackForRound = false
	resolveFocusReferences(screenGui)
	bindFocusControls()
	bindLockButton()
	table.insert(connections, script.Destroying:Connect(function()
		RoundUI.Destroy()
	end))
end

function RoundUI.OnMatchStarted(payload: any?)
	matchParticipantCount = if type(payload) == "table" and type(payload.participants) == "table" then #payload.participants else 0
	introFinished = false
	currentPickEndsAt = nil
	if clearFocus then clearFocus() end
	transitionFocusState("Browsing")
	focusBusy = false
	pendingAutoLock = false
	clearAnimationTargets()
	clearCards()
	clearOptions()
	cancelRoundTasks()
	selectedCardId = nil
	selectedOptionId = nil
	locked = false
	lockPending = false
	ruleSubmitted = false
	rulePending = false
	local isTutorial = uiController and type(uiController.IsTutorial) == "function" and uiController.IsTutorial()
	setTutorialStatusHidden(isTutorial == true)
end

function RoundUI.OnRoundStart(payload: {[string]: any})
	if type(payload) ~= "table" or type(payload.introEndsAt) ~= "number" or type(payload.pickEndsAt) ~= "number" then return end
	if uiController and type(uiController.OnRoundStart) == "function" then uiController.OnRoundStart(payload) end
	cancelRoundTasks()
	if clearFocus then clearFocus() end
	clearAnimationTargets()
	roundToken += 1
	local token = roundToken
	currentPickEndsAt = payload.pickEndsAt
	selectedCardId = nil
	selectedOptionId = nil
	transitionFocusState("Browsing")
	focusBusy = false
	focusFallbackForRound = false
	pendingAutoLock = false
	locked = false
	lockPending = false
	ruleSubmitted = false
	rulePending = false
	autoLockHandled = false
	gridActive = false
	introFinished = false
	clearCards()
	clearOptions()
	if lockButtonOriginalText then setLockButtonText(lockButtonOriginalText) end

	local isTutorial = uiController and type(uiController.IsTutorial) == "function" and uiController.IsTutorial()
	setTutorialStatusHidden(isTutorial == true)
	local roundNumber = tonumber(payload.round) or 0
	local totalRounds = tonumber(payload.totalRounds) or Config.Game.TotalRounds
	local roundLabel = if isTutorial then Config.Tutorial.Text.RoundLabel else string.format("Round %d/%d", roundNumber, totalRounds)
	if Config.Debug.Round == true then
		local uiState = "unknown"
		if uiController and type(uiController.GetState) == "function" then
			local ok, state = pcall(uiController.GetState)
			if ok then uiState = tostring(state) end
		end
		print(string.format("[Round] RoundStart round=%d/%d state=%s", roundNumber, totalRounds, uiState))
	end
	setRoundPhaseLabel("RoundLabel", roundLabel)
	setRoundPhaseLabel("PickStatusLabel", "Pick a card!")
	setRoundPhaseLabel("PickProgressLabel", string.format("0/%d locked", matchParticipantCount))
	resetRoundPhaseLabel("RoundLabel")
	resetRoundPhaseLabel("PickStatusLabel")
	resetRoundPhaseLabel("PickProgressLabel")
	if Config.Debug.Round == true then
		local roundText, roundVisible = roundLabelDebugValue("RoundLabel")
		local statusText, statusVisible = roundLabelDebugValue("PickStatusLabel")
		local progressText, progressVisible = roundLabelDebugValue("PickProgressLabel")
		print(string.format(
			"[Round] labels RoundLabel='%s' PickStatusLabel='%s' PickProgressLabel='%s' (visible=%s/%s/%s)",
			roundText,
			statusText,
			progressText,
			tostring(roundVisible),
			tostring(statusVisible),
			tostring(progressVisible)
		))
	end
	setText({ "PhaseLabel" }, "GET READY", true)
	setVisible({ "NoCardPointsNote", "NoCardNote" }, false)
	populateSampleCards(payload.green, greenContainer, "Valid", -1)
	populateSampleCards(payload.red, redContainer, "Invalid", 1)
	table.clear(cachedGridPayload)
	if type(payload.grid) == "table" then
		for _, dto in ipairs(payload.grid) do
			if type(dto) == "table" then table.insert(cachedGridPayload, table.clone(dto)) end
		end
	end
	populateGrid(cachedGridPayload)
	showRoundScreen("Intro")
	setGridEnabled(false)
	setButtonEnabled(lockInButton, false)
	runIntroAndPick(payload.introEndsAt, payload.pickEndsAt, token)
end

function RoundUI.OnCardLockAck(payload: {[string]: any})
	local ackCardId = if type(payload) == "table" and type(payload.cardId) == "string" then payload.cardId else selectedCardId
	local function readAccessor(name: string, accessor: any): any
		if type(accessor) ~= "function" then return nil end
		local ok, value = pcall(accessor)
		return if ok then value else nil
	end
	local cardRaw = if ackCardId then readAccessor("GetGridCard", function() return RoundUI.GetGridCard(ackCardId) end) else nil
	local card = liveInstance(cardRaw)
	local focusLayerRaw = readAccessor("GetFocusLayer", RoundUI.GetFocusLayer)
	local returnRaw = readAccessor("GetReturnButton", RoundUI.GetReturnButton)
	local hintRaw = readAccessor("GetFocusHint", RoundUI.GetFocusHint)
	local stageRaw = readAccessor("GetFocusStage", RoundUI.GetFocusStage)
	local containerRaw = readAccessor("GetGridContainer", RoundUI.GetGridContainer)
	local focusLayerNow = liveInstance(focusLayerRaw)
	local returnNow = liveInstance(returnRaw)
	local hintNow = liveInstance(hintRaw)
	local stageNow = liveInstance(stageRaw)
	local containerNow = liveInstance(containerRaw)
	local attached = false
	if card and gui then
		local ok, result = pcall(function() return card:IsDescendantOf(gui) end)
		attached = ok and result == true
	end
	local guardReason = if type(payload) ~= "table" then "payload is not a table" elseif not ackCardId then "cardId is nil" elseif not card then "grid card is nil or dead" elseif not attached then "grid card is detached" elseif not lockPending then "no lock request is pending" else nil
	if Config.Debug.CardFocus == true then
		local function stateName(value: any): string
			if typeof(value) ~= "Instance" then return "nil" end
			return if liveInstance(value) then "live" else "dead"
		end
		print(string.format("%s: [CardFocus] CardLockAck cardId=%s gridCard=%s focusLayer=%s returnButton=%s focusHint=%s focusStage=%s gridContainer=%s guard=%s", Config.Game.DisplayName, tostring(ackCardId), stateName(cardRaw), stateName(focusLayerRaw), stateName(returnRaw), stateName(hintRaw), stateName(stageRaw), stateName(containerRaw), guardReason or "none"))
		if guardReason then print(string.format("%s: [CardFocus] CardLockAck guard traceback\n%s", Config.Game.DisplayName, debug.traceback())) end
	end
	if guardReason then return end
	local liveAckCard = card :: GuiObject
	if focusClone and not focusReferencesAvailable() and failFocusToSelection then failFocusToSelection() end
	lockPending = false
	if payload.ok == true then
		locked = true
		transitionFocusState("Locked", selectedCardId)
		focusBusy = false
		focusArrivalComplete = true
		pendingAutoLock = false
		if type(payload.cardId) == "string" then selectedCardId = payload.cardId end
		gridActive = false
		for _, view in ipairs(gridViews) do
			local viewObject = cardGui(view)
			if viewObject and gridContainer and viewObject:IsDescendantOf(gridContainer) then
				if view.CardId == selectedCardId then
					view:SetState("Locked")
				else
					view:SetState("Dim")
				end
			end
		end
		if focusClone then focusClone:SetState("Locked") end
		setButtonEnabled(lockInButton, false)
		setLockButtonText("LOCKED")
		if not (uiController and type(uiController.IsTutorial) == "function" and uiController.IsTutorial()) then
			setText({ "PickStatusLabel" }, "Waiting for others...", true)
		end
		if focusHint then
			snapControl(focusHint, true, focusHintTargetPosition)
			setFocusLayerInput(false)
			setFocusHint("Locked in! Waiting for others…")
			UIAnimator.PopIn(focusHint)
		end
	elseif currentPickEndsAt and workspace:GetServerTimeNow() < currentPickEndsAt then
		transitionFocusState(if focusModeAvailable and focusClone then "Focused" else "Browsing", if focusModeAvailable and focusClone then selectedCardId else nil)
		focusBusy = if focusModeAvailable and focusClone then not focusArrivalComplete else false
		if lockButtonOriginalText then setLockButtonText(lockButtonOriginalText) end
		if not (uiController and type(uiController.IsTutorial) == "function" and uiController.IsTutorial()) then
			setText({ "PickStatusLabel" }, string.format("%s: card could not be locked; choose again", Config.Game.DisplayName), true)
		end
		if uiController and type(uiController.Toast) == "function" then
			uiController.Toast(string.format("%s: card could not be locked; choose again", Config.Game.DisplayName))
		end
		setGridEnabled(true)
		if focusModeAvailable and focusClone then
			setFocusHint("Choose another card or lock this one.")
			setFocusControlsVisible(true)
			setButtonEnabled(lockInButton, true)
		end
	end
end

function RoundUI.OnPickProgress(payload: {[string]: any})
	if uiController and type(uiController.IsTutorial) == "function" and uiController.IsTutorial() then return end
	if type(payload) == "table" then
		local lockedCount = tonumber(payload.locked) or 0
		local totalCount = tonumber(payload.total) or 0
		setRoundPhaseLabel("PickProgressLabel", string.format("%d/%d locked", lockedCount, totalCount))
		setRoundPhaseLabel("PickStatusLabel", if locked then "Waiting for others..." else "Pick a card!")
		resetRoundPhaseLabel("PickProgressLabel")
		resetRoundPhaseLabel("PickStatusLabel")
		if Config.Debug.Round == true then
			print(string.format("[Round] PickProgress %d/%d", lockedCount, totalCount))
		end
	end
end

function RoundUI.OnRuleOptions(payload: {[string]: any})
	if type(payload) ~= "table" then return end
	introFinished = false
	if uiController and type(uiController.OnRuleOptions) == "function" then uiController.OnRuleOptions(payload) end
	if clearFocus then clearFocus() end
	roundToken += 1
	cancelTimer()
	selectedOptionId = nil
	rulePending = false
	ruleSubmitted = false
	clearOptions()
	showRoundScreen("Rule")
	local panel = findNamed(gui, { "RulePanel" })
	if panel and panel:IsA("GuiObject") then panel.Visible = true end
	populateLockedCard(payload.lockedCard)
	populateOptions(payload.options)
	if uiController and type(uiController.IsTutorial) == "function" and uiController.IsTutorial() then
		local timerLabel = findNamed(gui, { "TimerLabel", "MatchTimer", "CountdownLabel" })
		if timerLabel and timerLabel:IsA("GuiObject") then timerLabel.Visible = false end
	elseif type(payload.endsAt) == "number" and uiController and type(uiController.StartTimer) == "function" then
		local timerLabel = findNamed(gui, { "TimerLabel", "MatchTimer", "CountdownLabel" })
		if timerLabel then trackAnimation(timerLabel) end
		uiController.StartTimer(timerLabel, payload.endsAt, { Pulse = true, countdownKey = "Rule" })
	end
end

function RoundUI.OnRuleLockAck(payload: {[string]: any})
	if type(payload) ~= "table" then return end
	rulePending = false
	if payload.ok == true then
		ruleSubmitted = true
		for _, button in ipairs(optionButtons()) do setButtonEnabled(button, false) end
	elseif selectedOptionId then
		selectedOptionId = nil
		for _, button in ipairs(optionButtons()) do setButtonEnabled(button, true) end
	end
end

function RoundUI.OnRoundReveal(_payload: any?)
	if clearFocus then clearFocus() end
	roundToken += 1
	cancelTimer()
	clearOptions()
	setGridEnabled(false)
end

function RoundUI.OnPodiumShow(_payload: any?)
	introFinished = false
	cancelRoundTasks()
	if clearFocus then clearFocus() end
	gridActive = false
	clearAnimationTargets()
	clearCards()
	clearOptions()
end

function RoundUI.OnMatchEnded(_payload: any?)
	setTutorialStatusHidden(false)
	introFinished = false
	cancelRoundTasks()
	if clearFocus then clearFocus() end
	clearAnimationTargets()
	clearCards()
	clearOptions()
	selectedCardId = nil
	selectedOptionId = nil
	locked = false
	lockPending = false
	ruleSubmitted = false
	rulePending = false
	gridActive = false
	currentPickEndsAt = nil
	matchParticipantCount = 0
	setVisible({ "RoundScreen", "RulePanel" }, false)
	setButtonEnabled(lockInButton, false)
	if lockButtonOriginalText then setLockButtonText(lockButtonOriginalText) end
	setText({ "RoundLabel", "PhaseLabel", "PickStatusLabel", "PickProgressLabel" }, "")
	transitionFocusState("Browsing")
	focusBusy = false
	pendingAutoLock = false
end

function RoundUI.GetCardTemplate(): GuiObject?
	local activeGui = liveInstance(gui)
	local templates = if activeGui then activeGui:FindFirstChild("Templates") else nil
	local candidate = if templates then templates:FindFirstChild("CardTemplate") else nil
	return if candidate and candidate:IsA("GuiObject") then candidate else nil
end
function RoundUI.GetGridPanel(): GuiObject? return liveInstance(gridPanel) :: GuiObject? end
function RoundUI.GetGridContainer(): GuiObject? return liveInstance(gridContainer) :: GuiObject? end
function RoundUI.GetFocusLayer(): GuiObject? return liveInstance(focusLayer) :: GuiObject? end
function RoundUI.GetReturnButton(): GuiButton? return liveInstance(returnButton) :: GuiButton? end
function RoundUI.GetFocusHint(): GuiObject? return liveInstance(focusHint) :: GuiObject? end
function RoundUI.GetFocusStage(): GuiObject? return liveInstance(focusStage or gridContainer or gridPanel) :: GuiObject? end
function RoundUI.SetTutorialCardFilter(filter: ((string) -> boolean)?) tutorialCardFilter = filter end
function RoundUI.SetTutorialOptionFilter(filter: ((string) -> boolean)?) tutorialOptionFilter = filter end
function RoundUI.SetTutorialTargetIds(cardId: string, optionId: string)
	if type(cardId) == "string" and cardId ~= "" then tutorialGuideCardId = cardId end
	if type(optionId) == "string" and optionId ~= "" then tutorialGuideOptionId = optionId end
end

local tutorialTargetPaths: {[string]: {string}} = {
	GreenPanel = {"MatchHUD", "RoundScreen", "ExamplesPanel", "GreenPanel"},
	RedPanel = {"MatchHUD", "RoundScreen", "ExamplesPanel", "RedPanel"},
	ExamplesPanel = {"MatchHUD", "RoundScreen", "ExamplesPanel"},
	LockInButton = {"MatchHUD", "RoundScreen", "LockInButton"},
	ReturnButton = {"MatchHUD", "RoundScreen", "FocusLayer", "ReturnButton"},
	FocusHint = {"MatchHUD", "RoundScreen", "FocusLayer", "FocusHint"},
	RuleOptionsContainer = {"MatchHUD", "RulePanel", "RuleOptionsContainer"},
	GridPanel = {"MatchHUD", "RoundScreen", "GridPanel"},
	GridContainer = {"MatchHUD", "RoundScreen", "GridPanel", "Container"},
	RulePanel = {"MatchHUD", "RulePanel"},
	BadgeRow = {"MatchHUD", "RevealScreen", "BadgeRow"},
	PointsLabel = {"MatchHUD", "RevealScreen", "PointsLabel"},
	ResultsList = {"MatchHUD", "RevealScreen", "ResultsList"},
}
local genericTargetNames = {Container = true, Panel = true, Title = true, Label = true, Button = true}
function RoundUI.GetTarget(name: string): GuiObject?
	if type(name) ~= "string" or name == "" then return nil end
	local ok, result = pcall(function(): Instance?
		if name == "@GuideCard" then return RoundUI.GetGridCard(tutorialGuideCardId) end
		if name == "@GuideOption" then return RoundUI.GetRuleOption(tutorialGuideOptionId) end
		if name == "@FocusCard" then return RoundUI.GetFocusCard() end
		local activeGui = liveInstance(gui)
		if not activeGui then return nil end
		local parts = tutorialTargetPaths[name]
		if parts then
			local object: Instance? = activeGui
			local scope: Instance = activeGui
			local firstPart = 1
			if parts[1] == "MatchHUD" and parts[2] then
				local hud = activeGui:FindFirstChild("MatchHUD")
				local screen = (hud and hud:FindFirstChild(parts[2])) or activeGui:FindFirstChild(parts[2])
				if screen then
					object = screen
					scope = screen
					firstPart = 3
				elseif hud then
					object = hud
					scope = hud
					firstPart = 2
				end
			end
			for index = firstPart, #parts do object = object and object:FindFirstChild(parts[index]) end
			if object and object:IsA("GuiObject") and object:IsDescendantOf(activeGui) then return object end
			if genericTargetNames[name] or name == "GridContainer" then return nil end
			local found: Instance? = nil
			for _, candidate in ipairs(scope:GetDescendants()) do
				if candidate.Name == name then
					if found then return nil end
					found = candidate
				end
			end
			return if found and found:IsA("GuiObject") then found else nil
		end
		if genericTargetNames[name] then return nil end
		return nil
	end)
	if not ok or not result then return nil end
	local valid, descendant = pcall(function()
		return result:IsA("GuiObject") and gui ~= nil and result:IsDescendantOf(gui)
	end)
	return if valid and descendant then result :: GuiObject else nil
end

function RoundUI.GetGridCard(cardId: string): GuiObject?
	if type(cardId) ~= "string" then return nil end
	return cardGui(gridViewById[cardId])
end

function RoundUI.ScrollToCard(cardId: string, animate: boolean)
	local card = RoundUI.GetGridCard(cardId)
	local container = gridContainer
	if not card or not card.Parent or not container or not container:IsA("ScrollingFrame") then return end
	local viewLeft = container.AbsolutePosition.X
	local viewTop = container.AbsolutePosition.Y
	local viewRight = viewLeft + container.AbsoluteSize.X
	local viewBottom = viewTop + container.AbsoluteSize.Y
	local cardLeft = card.AbsolutePosition.X
	local cardTop = card.AbsolutePosition.Y
	local cardRight = cardLeft + card.AbsoluteSize.X
	local cardBottom = cardTop + card.AbsoluteSize.Y
	local dx = if cardLeft < viewLeft then cardLeft - viewLeft elseif cardRight > viewRight then cardRight - viewRight else 0
	local dy = if cardTop < viewTop then cardTop - viewTop elseif cardBottom > viewBottom then cardBottom - viewBottom else 0
	if dx == 0 and dy == 0 then return end
	local canvas = container.CanvasPosition + Vector2.new(dx, dy)
	local maxCanvas = container.AbsoluteCanvasSize - container.AbsoluteWindowSize
	canvas = Vector2.new(math.clamp(canvas.X, 0, math.max(0, maxCanvas.X)), math.clamp(canvas.Y, 0, math.max(0, maxCanvas.Y)))
	if gridScrollTween then gridScrollTween:Cancel(); gridScrollTween = nil end
	if animate and Config.UI.Enabled == true and Config.UI.ReducedMotion ~= true then
		gridScrollTween = TweenService:Create(container, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CanvasPosition = canvas })
		gridScrollTween.Completed:Once(function() gridScrollTween = nil end)
		gridScrollTween:Play()
	else
		container.CanvasPosition = canvas
	end
end

function RoundUI.GetFocusCard(): GuiObject?
	return cardGui(focusClone)
end

function RoundUI.GetRuleOption(optionId: string): GuiObject?
	if type(optionId) ~= "string" then return nil end
	for _, button in ipairs(optionButtons()) do
		if button:GetAttribute("OptionId") == optionId then return button end
	end
	return nil
end
function RoundUI.ScrollToRuleOption(optionId: string)
	local option = RoundUI.GetRuleOption(optionId)
	local container = findNamed(gui, { "RuleOptionsContainer", "RuleOptions" })
	if not option or not container or not container:IsA("ScrollingFrame") then return end
	local delta = option.AbsolutePosition.Y + option.AbsoluteSize.Y - (container.AbsolutePosition.Y + container.AbsoluteSize.Y)
	if option.AbsolutePosition.Y < container.AbsolutePosition.Y then delta = option.AbsolutePosition.Y - container.AbsolutePosition.Y end
	if math.abs(delta) < 1 then return end
	local maximum = math.max(0, container.AbsoluteCanvasSize.Y - container.AbsoluteWindowSize.Y)
	container.CanvasPosition = Vector2.new(container.CanvasPosition.X, math.clamp(container.CanvasPosition.Y + delta, 0, maximum))
end

function RoundUI.OnFocusChanged(callback: (string, string?) -> ()): any
	if type(callback) ~= "function" then return { Disconnect = function() end } end
	local listener = { Callback = callback, Connected = true }
	table.insert(focusChangedListeners, listener)
	local handle = {}
	function handle:Disconnect()
		if not listener.Connected then return end
		listener.Connected = false
		local index = table.find(focusChangedListeners, listener)
		if index then table.remove(focusChangedListeners, index) end
	end
	return handle
end

function RoundUI.Destroy()
	setTutorialStatusHidden(false)
	tutorialCardFilter = nil
	tutorialOptionFilter = nil
	cancelRoundTasks()
	if gridScrollTween then gridScrollTween:Cancel(); gridScrollTween = nil end
	for _, listener in ipairs(focusChangedListeners) do listener.Connected = false end
	table.clear(focusChangedListeners)
	if clearFocus then clearFocus() end
	clearConnections(connections)
	clearConnections(cardConnections)
	clearConnections(optionConnections)
	clearAnimationTargets()
	clearCards()
	clearOptions()
	gui = nil
	tutorialCardFilter = nil
	focusStage = nil
	focusSlot = nil
end

return RoundUI
