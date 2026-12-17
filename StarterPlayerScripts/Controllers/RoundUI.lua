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
local RoundUI = {}

local gui: ScreenGui? = nil
local cardView: any = nil
local uiController: any = nil
local soundController: any = nil
local remotes: {[string]: RemoteEvent} = {}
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
local timerToken = 0
local selectedCardId: string? = nil
local selectedOptionId: string? = nil
local lockPending = false
local locked = false
local rulePending = false
local ruleSubmitted = false
local gridActive = false
local autoLockHandled = false
local currentPickEndsAt: number? = nil
local lockButtonOriginalText: string? = nil
local focusHintOriginalText: string? = nil
local focusHintTextObject: Instance? = nil
local selectedCardNameOriginalText: string? = nil
local selectedCardNameObject: Instance? = nil
local focusLayer: GuiObject? = nil
local focusSlot: GuiObject? = nil
local returnButton: GuiButton? = nil
local focusHint: GuiObject? = nil
local examplesPanel: GuiObject? = nil
local focusModeAvailable = false
local focusState = "Browsing"
local focusBusy = false
local focusArrivalComplete = false
local pendingAutoLock = false
local focusToken = 0
local focusedView: any = nil
local focusClone: any = nil
local focusOriginalScale: UIScale? = nil
local focusOriginalScaleValue = 1
local focusConnections: {RBXScriptConnection} = {}
local warnedFocusObjects: {[string]: boolean} = {}
local focusCard: ((any, {[string]: any}) -> ())? = nil
local returnFocusedCard: (() -> ())? = nil
local clearFocus: (() -> ())? = nil
local sendLockCard: ((boolean) -> boolean)? = nil

local function findNamed(root: Instance?, names: {string}): Instance?
	if not root then return nil end
	for _, name in ipairs(names) do
		local object = root:FindFirstChild(name, true)
		if object then return object end
	end
	return nil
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
	local button = findNamed(gui, { "LockInButton", "LockCardButton" })
	return if button then findTextTarget(button) else nil
end

local function setLockButtonText(text: string)
	local target = lockButtonTextTarget()
	if target and (target:IsA("TextButton") or target:IsA("TextLabel") or target:IsA("TextBox")) then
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

local function warnFocusObject(name: string)
	if warnedFocusObjects[name] then return end
	warnedFocusObjects[name] = true
	warn(string.format("%s: card focus requires %s; using selection-only behavior", Config.Game.DisplayName, name))
end

local function validateFocusObjects(): boolean
	local roundScreen = findNamed(gui, { "RoundScreen" })
	local layer = roundScreen and roundScreen:FindFirstChild("FocusLayer", true)
	local slot = layer and layer:FindFirstChild("FocusSlot", true)
	local returnCandidate = layer and layer:FindFirstChild("ReturnButton", true)
	local hint = layer and layer:FindFirstChild("FocusHint", true)
	local examples = findNamed(gui, { "ExamplesPanel" })
	focusLayer = if layer and layer:IsA("GuiObject") then layer else nil
	if focusLayer and (focusLayer:FindFirstChildWhichIsA("UIListLayout") or focusLayer:FindFirstChildWhichIsA("UIGridLayout") or focusLayer:FindFirstChildWhichIsA("UIPageLayout")) then
		warnFocusObject("FocusLayer with no UI layout")
		focusLayer = nil
	end
	focusSlot = if slot and slot:IsA("GuiObject") then slot else nil
	returnButton = if returnCandidate and returnCandidate:IsA("GuiButton") then returnCandidate else nil
	focusHint = if hint and hint:IsA("GuiObject") then hint else nil
	if focusHint then
		focusHintTextObject = findTextTarget(focusHint)
		if not focusHintTextObject then
			focusHint = nil
			focusHintTextObject = nil
		elseif focusHintOriginalText == nil then
			focusHintOriginalText = (focusHintTextObject :: any).Text
		end
	end
	examplesPanel = if examples and examples:IsA("GuiObject") then examples else nil
	if not focusLayer then warnFocusObject("RoundScreen.FocusLayer") end
	if not focusSlot then warnFocusObject("FocusLayer.FocusSlot") end
	if not returnButton then warnFocusObject("FocusLayer.ReturnButton") end
	if not focusHint then warnFocusObject("FocusLayer.FocusHint") end
	if not examplesPanel then warnFocusObject("ExamplesPanel") end
	local lockButton = findNamed(gui, { "LockInButton", "LockCardButton" })
	if not lockButton or not lockButton:IsA("GuiButton") then warnFocusObject("LockInButton") end
	focusModeAvailable = focusLayer ~= nil and focusSlot ~= nil and returnButton ~= nil and focusHint ~= nil and examplesPanel ~= nil and lockButton ~= nil and lockButton:IsA("GuiButton")
	return focusModeAvailable
end

local function setFocusHint(text: string)
	if not focusHint then return end
	local object = focusHintTextObject
	if object and (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then
		object.Text = text
	end
end

local function focusRect(target: GuiObject, anchor: Vector2): {[string]: any}
	local layer = focusLayer
	if not layer then return {} end
	local size = target.AbsoluteSize
	local relative = target.AbsolutePosition - layer.AbsolutePosition
	return {
		AnchorPoint = anchor,
		Position = UDim2.fromOffset(relative.X + size.X * anchor.X, relative.Y + size.Y * anchor.Y),
		Size = UDim2.fromOffset(size.X, size.Y),
	}
end

local function cardGui(view: any): GuiObject?
	if not view then return nil end
	if type(view.GetGui) == "function" then
		local result = view:GetGui()
		return if result and result:IsA("GuiObject") then result else nil
	end
	local result = view.Instance
	return if result and result:IsA("GuiObject") then result else nil
end

local function gridInstances(exceptView: any?): {Instance}
	local result: {Instance} = {}
	for _, view in ipairs(gridViews) do
		if view ~= exceptView then
			local object = cardGui(view)
			if object then
				trackAnimation(object)
				table.insert(result, object)
			end
		end
	end
	return result
end

local function setFocusControlsVisible(visible: boolean, animate: boolean?)
	local objects: {Instance} = {}
	if returnButton then table.insert(objects, returnButton) end
	if focusHint then table.insert(objects, focusHint) end
	if visible then
		for _, object in ipairs(objects) do
			UIAnimator.Clear(object)
			if object:IsA("GuiObject") then object.Visible = true end
			trackAnimation(object)
		end
		if returnButton then
			returnButton.Active = true
			returnButton.AutoButtonColor = true
			UIAnimator.PopIn(returnButton)
		end
		if focusHint then UIAnimator.PopIn(focusHint) end
	elseif animate and Config.UI.Enabled == true and #objects > 0 then
		local token = focusToken
		UIAnimator.ScaleOut(objects, { Step = 0, Time = Config.UI.Focus.ReturnTime }, function()
			if token ~= focusToken then return end
			for _, object in ipairs(objects) do
				if object:IsA("GuiObject") then object.Visible = false end
			end
		end)
	else
		for _, object in ipairs(objects) do
			UIAnimator.Clear(object)
			if object:IsA("GuiObject") then object.Visible = false end
		end
	end
	if returnButton and not visible then returnButton.Active = false end
end

clearFocus = function()
	focusToken += 1
	focusBusy = false
	focusArrivalComplete = false
	pendingAutoLock = false
	clearConnections(focusConnections)
	if focusClone then
		local cloneGui = cardGui(focusClone)
		if cloneGui and cloneGui.Parent then UIAnimator.Clear(cloneGui) end
		if type(focusClone.Destroy) == "function" then focusClone:Destroy() end
		focusClone = nil
	end
	if focusOriginalScale and focusOriginalScale.Parent then
		focusOriginalScale.Scale = focusOriginalScaleValue
	end
	focusOriginalScale = nil
	for _, view in ipairs(gridViews) do
		local object = cardGui(view)
		if object and object.Parent then
			UIAnimator.Clear(object)
			view:SetSelected(false)
			view:SetState("Normal")
		end
	end
	if examplesPanel and examplesPanel.Parent then UIAnimator.Clear(examplesPanel) end
	if returnButton and returnButton.Parent then UIAnimator.Clear(returnButton) end
	if focusHint and focusHint.Parent then UIAnimator.Clear(focusHint) end
	setFocusControlsVisible(false, false)
	if focusLayer then focusLayer.Visible = false end
	focusedView = nil
	selectedCardId = nil
	restoreSelectedCardName()
	if focusHintTextObject and focusHintTextObject.Parent and focusHintOriginalText ~= nil then
		(focusHintTextObject :: any).Text = focusHintOriginalText
	end
	if lockButtonOriginalText then setLockButtonText(lockButtonOriginalText) end
	focusState = "Browsing"
	lockPending = false
end

local function cancelTimer()
	timerToken += 1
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

local function hideSkipPractice()
	local button = findNamed(gui, { "SkipPracticeButton" })
	if button and button:IsA("GuiButton") then
		button.Active = false
		UIAnimator.Close(button)
	end
end

local function showRoundScreen(phase: string)
	if uiController and type(uiController.Show) == "function" then uiController.Show(phase) end
	setVisible({ "RoundScreen" }, true)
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
	for _, view in ipairs(gridViews) do
		if view.CardId then view:SetState(if enabled then "Normal" else "Dim") end
	end
	local button = findNamed(gui, { "LockInButton", "LockCardButton" })
	if button and button:IsA("GuiButton") then
		setButtonEnabled(button, enabled and selectedCardId ~= nil and not locked and not lockPending)
	end
end

local function populateSampleCards(cardDtos: any, containerNames: {string}, state: string, direction: number)
	if not cardView or type(cardView.Create) ~= "function" or type(cardDtos) ~= "table" then return end
	local container = findNamed(gui, containerNames)
	if not container then return end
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
	local candidate = findNamed(gui, {
		"CardGrid", "CardGridFrame", "CardsGrid", "GridContainer", "GridFrame",
		"CardContainer", "CardsContainer", "Grid",
	})
	if candidate and candidate:IsA("GuiObject") then return candidate end
	local roundScreen = findNamed(gui, { "RoundScreen" })
	if roundScreen then
		for _, descendant in ipairs(roundScreen:GetDescendants()) do
			if descendant:IsA("UIGridLayout") then
				local parent = descendant.Parent
				local insideSamplePanel = false
				local ancestor = parent
				while ancestor and ancestor ~= roundScreen do
					if ancestor.Name == "GreenPanel" or ancestor.Name == "RedPanel" then
						insideSamplePanel = true
						break
					end
					ancestor = ancestor.Parent
				end
				if parent and parent:IsA("GuiObject") and not insideSamplePanel then return parent end
			end
		end
	end
	return nil
end

local function populateGrid(cardDtos: any)
	if not cardView or type(cardView.Create) ~= "function" or type(cardDtos) ~= "table" then return end
	local grid = findCardGrid()
	if not grid then
		warn(string.format("%s: RoundUI could not find a card grid under RoundScreen", Config.Game.DisplayName))
		return
	end
	local layout = grid:FindFirstChildWhichIsA("UIGridLayout")
	if not layout then
		warn(string.format("%s: CardGrid needs a UIGridLayout", Config.Game.DisplayName))
	else
		layout.FillDirectionMaxCells = math.ceil(math.sqrt(Config.Game.GridSize))
	end

	local views = {}
	for index, dto in ipairs(cardDtos) do
		local view = cardView.Create(dto, grid, { clickable = true })
		if view then
			view.Instance.LayoutOrder = index
			view:SetState("Dim")
			table.insert(cardViews, view)
			table.insert(gridViews, view)
			table.insert(views, view)
			local clicked = view.Clicked
			local clickedDto = dto
			if clicked then
				table.insert(cardConnections, clicked:Connect(function(cardId: string)
					if not gridActive or locked or lockPending or focusBusy or type(cardId) ~= "string" then return end
					if focusCard then focusCard(view, clickedDto) end
				end))
			end
		end
	end
	staggerViews(views)
end

sendLockCard = function(isAutomatic: boolean): boolean
	if not selectedCardId or locked or lockPending then return false end
	if focusModeAvailable and focusState ~= "Focused" then return false end
	local remote = remotes.LockCard
	if not remote then
		warn(string.format("%s: LockCard remote is unavailable", Config.Game.DisplayName))
		return false
	end
	lockPending = true
	focusState = "Locking"
	pendingAutoLock = false
	setButtonEnabled(findNamed(gui, { "LockInButton", "LockCardButton" }) :: GuiButton?, false)
	setLockButtonText("LOCKING…")
	setFocusControlsVisible(false, false)
	if isAutomatic then setText({ "PickStatusLabel" }, "Locking your selected card…", true) end
	remote:FireServer({ cardId = selectedCardId })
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
		setButtonEnabled(findNamed(gui, { "LockInButton", "LockCardButton" }) :: GuiButton?, false)
		return
	end
	selectedCardId = view.CardId
	for _, item in ipairs(gridViews) do item:SetSelected(item.CardId == selectedCardId) end
	setText({ "SelectedCardName", "SelectedCardLabel" }, tostring(dto.name or ""), true)
	local lockButton = findNamed(gui, { "LockInButton", "LockCardButton" })
	if lockButton and lockButton:IsA("GuiButton") then
		setButtonEnabled(lockButton, true)
		trackAnimation(lockButton)
		UIAnimator.Pulse(lockButton)
	end
end

local function snapFocusClone()
	if not focusClone or not focusSlot or not focusLayer then return end
	local object = cardGui(focusClone)
	if not object then return end
	local target = focusRect(focusSlot, focusSlot.AnchorPoint)
	object.AnchorPoint = target.AnchorPoint
	object.Position = target.Position
	object.Size = target.Size
end

focusCard = function(view: any, dto: {[string]: any})
	if not gridActive or locked or lockPending or focusBusy then return end
	if not validateFocusObjects() then
		legacySelectCard(view, dto)
		return
	end
	if focusState ~= "Browsing" then return end
	local original = cardGui(view)
	local layer = focusLayer
	local slot = focusSlot
	if not original or not original.Parent or not layer or not slot or not cardView then
		legacySelectCard(view, dto)
		return
	end
	local targetAnchor = slot.AnchorPoint
	local startRect = focusRect(original, targetAnchor)
	local destination = focusRect(slot, targetAnchor)
	layer.Visible = true
	local clone = cardView.Create(dto, layer, { clickable = false, Large = true })
	if not clone then
		layer.Visible = false
		focusModeAvailable = false
		legacySelectCard(view, dto)
		return
	end
	focusClone = clone
	focusedView = view
	selectedCardId = view.CardId
	focusState = "Focused"
	focusBusy = true
	focusArrivalComplete = false
	pendingAutoLock = false
	focusToken += 1
	local token = focusToken
	local cloneGui = cardGui(clone)
	if not cloneGui then
		clearFocus()
		focusModeAvailable = false
		legacySelectCard(view, dto)
		return
	end
	cloneGui.AnchorPoint = targetAnchor
	cloneGui.Position = startRect.Position
	cloneGui.Size = startRect.Size
	cloneGui.Visible = true
	trackAnimation(cloneGui)
	view:SetSelected(true)
	local scale = original:FindFirstChild("CardHoverScale")
	if not (scale and scale:IsA("UIScale")) then
		scale = Instance.new("UIScale")
		scale.Name = "FocusHideScale"
		scale.Parent = original
	end
	focusOriginalScale = scale :: UIScale
	focusOriginalScaleValue = focusOriginalScale.Scale
	focusOriginalScale.Scale = 0

	UIAnimator.ScaleOut(gridInstances(view), {
		Step = Config.UI.Focus.GridStep,
		Time = Config.UI.Focus.GridHideTime,
	})
	if examplesPanel then
		trackAnimation(examplesPanel)
		UIAnimator.ScaleOut({ examplesPanel }, {
			Step = 0,
			Time = Config.UI.Focus.GridHideTime,
			Scale = false,
			Transparency = Config.UI.Focus.ExamplesDim,
		})
	end
	setText({ "SelectedCardName", "SelectedCardLabel" }, tostring(dto.name or ""), true)
	setFocusHint("Choose another card or lock this one.")
	setFocusControlsVisible(true)
	local lockButton = findNamed(gui, { "LockInButton", "LockCardButton" })
	if lockButton and lockButton:IsA("GuiButton") then
		setButtonEnabled(lockButton, true)
		trackAnimation(lockButton)
		UIAnimator.Pulse(lockButton)
	end
	if soundController and type(soundController.Play) == "function" then soundController.Play("Select") end

	UIAnimator.FlyTo(cloneGui, destination, Config.UI.Focus.Time, function()
		if token ~= focusToken or focusClone ~= clone then return end
		snapFocusClone()
		for _, property in ipairs({ "AbsolutePosition", "AbsoluteSize" }) do
			table.insert(focusConnections, slot:GetPropertyChangedSignal(property):Connect(function()
				if token == focusToken and focusClone == clone then snapFocusClone() end
			end))
		end
		focusArrivalComplete = true
		focusBusy = false
		if pendingAutoLock or (currentPickEndsAt and workspace:GetServerTimeNow() >= currentPickEndsAt) then
			pendingAutoLock = false
			autoLockHandled = true
			if sendLockCard then sendLockCard(true) end
		end
	end)
end

returnFocusedCard = function()
	if focusState ~= "Focused" or focusBusy or not focusClone or not focusedView then return end
	local clone = focusClone
	local view = focusedView
	local cloneGui = cardGui(clone)
	local original = cardGui(view)
	if not cloneGui or not original or not focusSlot then return end
	focusBusy = true
	focusToken += 1
	local token = focusToken
	setButtonEnabled(findNamed(gui, { "LockInButton", "LockCardButton" }) :: GuiButton?, false)
	setFocusControlsVisible(false, true)
	local reduced = Config.UI.Enabled ~= true or Config.UI.ReducedMotion == true
	local function restoreGrid()
		UIAnimator.ScaleIn(gridInstances(view), {
			Step = Config.UI.Focus.GridStep,
			Time = Config.UI.Focus.ReturnTime,
		})
		if examplesPanel then
			UIAnimator.ScaleIn({ examplesPanel }, {
				Step = 0,
				Time = Config.UI.Focus.ReturnTime,
				Scale = false,
			})
		end
	end
	if reduced then restoreGrid() end
	if soundController and type(soundController.Play) == "function" then soundController.Play("Back") end
	local target = focusRect(original, focusSlot.AnchorPoint)
	UIAnimator.FlyTo(cloneGui, target, Config.UI.Focus.ReturnTime, function()
		if token ~= focusToken or focusClone ~= clone then return end
		if focusOriginalScale and focusOriginalScale.Parent then
			focusOriginalScale.Scale = focusOriginalScaleValue
		end
		if not reduced then restoreGrid() end
		clearConnections(focusConnections)
		UIAnimator.Clear(cloneGui)
		clone:Destroy()
		focusClone = nil
		focusOriginalScale = nil
		focusedView = nil
		if focusLayer then focusLayer.Visible = false end
		for _, item in ipairs(gridViews) do
			item:SetSelected(false)
			item:SetState("Normal")
		end
		selectedCardId = nil
		focusState = "Browsing"
		focusBusy = false
		pendingAutoLock = false
		setFocusControlsVisible(false, false)
		restoreSelectedCardName()
		if focusHintTextObject and focusHintTextObject.Parent and focusHintOriginalText ~= nil then
			(focusHintTextObject :: any).Text = focusHintOriginalText
		end
		setButtonEnabled(findNamed(gui, { "LockInButton", "LockCardButton" }) :: GuiButton?, false)
	end)
end

local function runIntroAndPick(introEndsAt: number, pickEndsAt: number, token: number)
	setText({ "PhaseLabel" }, "GET READY", true)
	local timerLabel = findNamed(gui, { "TimerLabel", "MatchTimer", "CountdownLabel" })
	if timerLabel then trackAnimation(timerLabel) end
	task.spawn(function()
		local lastSecond: number? = nil
		while token == roundToken do
			local remaining = math.max(0, introEndsAt - workspace:GetServerTimeNow())
			local second = math.ceil(remaining)
			if timerLabel and (timerLabel:IsA("TextLabel") or timerLabel:IsA("TextButton")) then
				timerLabel.Text = tostring(second)
			end
			if second ~= lastSecond and second <= 5 and timerLabel then
				lastSecond = second
				UIAnimator.Pulse(timerLabel)
			end
			if remaining <= 0 then break end
			task.wait(math.min(Config.Network.RemoteRateLimit, remaining))
		end
		if token ~= roundToken then return end

		setText({ "PhaseLabel" }, "PICK A CARD", true)
		showRoundScreen("Pick")
		setGridEnabled(true)
		local grid = findCardGrid()
		if grid then
			trackAnimation(grid)
			UIAnimator.Pulse(grid)
		end
		if uiController and type(uiController.StartTimer) == "function" then uiController.StartTimer(pickEndsAt) end
		currentPickEndsAt = pickEndsAt

		while token == roundToken do
			local remaining = pickEndsAt - workspace:GetServerTimeNow()
			if remaining <= Config.Network.RemoteRateLimit then break end
			local second = math.ceil(remaining)
			if second <= 5 and second ~= lastSecond and timerLabel then
				lastSecond = second
				UIAnimator.Pulse(timerLabel)
			end
			task.wait(math.min(Config.Network.RemoteRateLimit, remaining))
		end
			if token ~= roundToken then return end
			gridActive = false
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
	end)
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
	local remote = remotes.SubmitRule
	if not remote then
		warn(string.format("%s: SubmitRule remote is unavailable", Config.Game.DisplayName))
		return
	end
	selectedOptionId = optionId
	rulePending = true
	updateOptionSelection()
	remote:FireServer({ optionId = optionId })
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
	for index, option in ipairs(options) do
		if index > Config.Game.RuleOptionCount then break end
		local clone = template:Clone()
		clone.Name = "RuleOption_" .. tostring(index)
		clone.Visible = true
		clone.LayoutOrder = index
		clone.Parent = container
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
				if not ruleSubmitted and not rulePending then submitRule(option.id) end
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
	if focusModeAvailable and focusState ~= "Focused" then return end
	if sendLockCard then sendLockCard(false) end
end

local function bindFocusControls()
	validateFocusObjects()
	if focusLayer then focusLayer.Visible = false end
	if returnButton then
		returnButton.Visible = false
		returnButton.Active = false
		table.insert(connections, returnButton.Activated:Connect(function()
			if returnFocusedCard then returnFocusedCard() end
		end))
	end
	local roundScreen = findNamed(gui, { "RoundScreen" })
	if roundScreen and roundScreen:IsA("GuiObject") then
		table.insert(connections, roundScreen:GetPropertyChangedSignal("Visible"):Connect(function()
			if not roundScreen.Visible and focusClone and clearFocus then clearFocus() end
		end))
	end
	if gui then
		table.insert(connections, gui:GetPropertyChangedSignal("Enabled"):Connect(function()
			if not gui.Enabled and focusClone and clearFocus then clearFocus() end
		end))
	end
end

local function bindLockButton()
	local button = findNamed(gui, { "LockInButton", "LockCardButton" })
	if not button or not button:IsA("GuiButton") then
		warn(string.format("%s: LockInButton is missing", Config.Game.DisplayName))
		return
	end
	setButtonEnabled(button, false)
	local label = lockButtonTextTarget()
	if lockButtonOriginalText == nil and label and (label:IsA("TextButton") or label:IsA("TextLabel") or label:IsA("TextBox")) then
		lockButtonOriginalText = label.Text
	end
	trackAnimation(button)
	table.insert(connections, button.Activated:Connect(onLockButtonActivated))
end

function RoundUI.SetDependencies(cardViewModule: any, uiControllerModule: any, soundControllerModule: any)
	cardView = cardViewModule
	uiController = uiControllerModule
	soundController = soundControllerModule
end

function RoundUI.SetRemotes(remoteMap: {[string]: RemoteEvent})
	remotes = remoteMap
end

function RoundUI.SetUIAnimator(animator: any)
	if type(animator) == "table" then UIAnimator = animator end
end

function RoundUI.Init(screenGui: ScreenGui)
	clearConnections(connections)
	clearCards()
	clearOptions()
	clearAnimationTargets()
	gui = screenGui
	lockButtonOriginalText = nil
	focusHintOriginalText = nil
	focusHintTextObject = nil
	selectedCardNameOriginalText = nil
	selectedCardNameObject = nil
	bindFocusControls()
	bindLockButton()
	table.insert(connections, script.Destroying:Connect(function()
		RoundUI.Destroy()
	end))
	hideSkipPractice()
	setVisible({ "PracticeBanner" }, false)
end

function RoundUI.OnMatchStarted(_payload: any?)
	currentPickEndsAt = nil
	if clearFocus then clearFocus() end
	focusState = "Browsing"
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
	hideSkipPractice()
	setVisible({ "PracticeBanner" }, false)
end

function RoundUI.OnRoundStart(payload: {[string]: any})
	if type(payload) ~= "table" or type(payload.introEndsAt) ~= "number" or type(payload.pickEndsAt) ~= "number" then return end
	cancelRoundTasks()
	if clearFocus then clearFocus() end
	clearAnimationTargets()
	roundToken += 1
	local token = roundToken
	currentPickEndsAt = payload.pickEndsAt
	selectedCardId = nil
	selectedOptionId = nil
	focusState = "Browsing"
	focusBusy = false
	pendingAutoLock = false
	locked = false
	lockPending = false
	ruleSubmitted = false
	rulePending = false
	autoLockHandled = false
	gridActive = false
	clearCards()
	clearOptions()
	if lockButtonOriginalText then setLockButtonText(lockButtonOriginalText) end
	hideSkipPractice()

	local roundLabel = if payload.isPractice == true then "PRACTICE" else string.format("Round %d/%d", tonumber(payload.round) or 0, tonumber(payload.totalRounds) or Config.Game.TotalRounds)
	setText({ "RoundLabel" }, roundLabel, true)
	local practiceBanner = findNamed(gui, { "PracticeBanner" })
	if practiceBanner and practiceBanner:IsA("GuiObject") then
		practiceBanner.Visible = payload.isPractice == true
		if payload.isPractice == true then
			local label = if practiceBanner:IsA("TextLabel") then practiceBanner else practiceBanner:FindFirstChildWhichIsA("TextLabel", true)
			if label then
				trackAnimation(label)
				UIAnimator.FadeText(label, "PRACTICE - no points")
			end
		end
	end
	setText({ "PhaseLabel" }, "GET READY", true)
	setVisible({ "NoCardPointsNote", "NoCardNote" }, false)
	populateSampleCards(payload.green, { "GreenPanel" }, "Valid", -1)
	populateSampleCards(payload.red, { "RedPanel" }, "Invalid", 1)
	populateGrid(payload.grid)
	showRoundScreen("Intro")
	setGridEnabled(false)
	setButtonEnabled(findNamed(gui, { "LockInButton", "LockCardButton" }) :: GuiButton?, false)
	runIntroAndPick(payload.introEndsAt, payload.pickEndsAt, token)
end

function RoundUI.OnCardLockAck(payload: {[string]: any})
	if type(payload) ~= "table" or not lockPending then return end
	lockPending = false
	if payload.ok == true then
		locked = true
		focusState = "Locked"
		focusBusy = false
		focusArrivalComplete = true
		pendingAutoLock = false
		if type(payload.cardId) == "string" then selectedCardId = payload.cardId end
		gridActive = false
		for _, view in ipairs(gridViews) do
			if view.CardId == selectedCardId then
				view:SetState("Locked")
				UIAnimator.Pulse(view.Instance)
			else
				view:SetState("Dim")
			end
		end
		if focusClone then
			focusClone:SetState("Locked")
			local cloneGui = cardGui(focusClone)
			if cloneGui then UIAnimator.Pulse(cloneGui) end
		end
		setButtonEnabled(findNamed(gui, { "LockInButton", "LockCardButton" }) :: GuiButton?, false)
		setLockButtonText("LOCKED")
		setText({ "PickStatusLabel" }, "Card locked", true)
		if focusHint then
			focusHint.Visible = true
			setFocusHint("Locked in! Waiting for others…")
			UIAnimator.PopIn(focusHint)
		end
	elseif currentPickEndsAt and workspace:GetServerTimeNow() < currentPickEndsAt then
		focusState = if focusModeAvailable and focusClone then "Focused" else "Browsing"
		focusBusy = not focusArrivalComplete
		if lockButtonOriginalText then setLockButtonText(lockButtonOriginalText) end
		setText({ "PickStatusLabel" }, string.format("%s: card could not be locked; choose again", Config.Game.DisplayName), true)
		if uiController and type(uiController.Toast) == "function" then
			uiController.Toast(string.format("%s: card could not be locked; choose again", Config.Game.DisplayName))
		end
		setGridEnabled(true)
		if focusModeAvailable and focusClone then
			setFocusHint("Choose another card or lock this one.")
			setFocusControlsVisible(true)
			setButtonEnabled(findNamed(gui, { "LockInButton", "LockCardButton" }) :: GuiButton?, true)
		end
	end
end

function RoundUI.OnPickProgress(payload: {[string]: any})
	if type(payload) == "table" then
		setText({ "PickProgressLabel", "LockedCountLabel" }, string.format("%d/%d locked", tonumber(payload.locked) or 0, tonumber(payload.total) or 0), true)
	end
end

function RoundUI.OnRuleOptions(payload: {[string]: any})
	if type(payload) ~= "table" then return end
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
	if type(payload.endsAt) == "number" and uiController and type(uiController.StartTimer) == "function" then
		uiController.StartTimer(payload.endsAt)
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

function RoundUI.OnMatchEnded(_payload: any?)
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
	setVisible({ "RoundScreen", "PracticeBanner", "RulePanel" }, false)
	setButtonEnabled(findNamed(gui, { "LockInButton", "LockCardButton" }) :: GuiButton?, false)
	if lockButtonOriginalText then setLockButtonText(lockButtonOriginalText) end
	setText({ "RoundLabel", "PhaseLabel", "PickStatusLabel", "PickProgressLabel" }, "")
	focusState = "Browsing"
	focusBusy = false
	pendingAutoLock = false
end

function RoundUI.Destroy()
	cancelRoundTasks()
	if clearFocus then clearFocus() end
	clearConnections(connections)
	clearConnections(cardConnections)
	clearConnections(optionConnections)
	clearAnimationTargets()
	clearCards()
	clearOptions()
	gui = nil
end

return RoundUI
