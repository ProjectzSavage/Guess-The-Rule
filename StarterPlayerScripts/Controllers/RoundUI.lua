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
local roundScreen: GuiObject? = nil
local gridPanel: GuiObject? = nil
local gridContainer: GuiObject? = nil
local lockInButton: GuiButton? = nil
local lockButtonLabel: Instance? = nil
local focusLayer: GuiObject? = nil
local focusSlot: GuiObject? = nil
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
local focusClone: any = nil
local focusOriginalScale: UIScale? = nil
local focusOriginalScaleValue = 1
local focusConnections: {RBXScriptConnection} = {}
local warnedGuiObjects: {[string]: boolean} = {}
local focusCard: ((any, {[string]: any}) -> ())? = nil
local returnFocusedCard: (() -> ())? = nil
local clearFocus: (() -> ())? = nil
local failFocusToSelection: (() -> ())? = nil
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
	local direct = parent:FindFirstChild(name)
	if direct then return direct end
	return parent:FindFirstChild(name, true)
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

local function resolveGuiObject(parent: Instance?, name: string, path: string): GuiObject?
	local object = resolveChild(parent, name)
	if object and object:IsA("GuiObject") then return object end
	warnMissingGui(path, parent or roundScreen)
	return nil
end

local function resolveFocusReferences(root: ScreenGui)
	local roundScreenObject = resolveGuiObject(root, "RoundScreen", "RoundScreen")
	roundScreen = roundScreenObject
	gridPanel = resolveGuiObject(roundScreen, "GridPanel", "RoundScreen.GridPanel")
	gridContainer = resolveGuiObject(gridPanel, "Container", "RoundScreen.GridPanel.Container")
	local lockCandidate = resolveChild(roundScreen, "LockInButton")
	lockInButton = if lockCandidate and lockCandidate:IsA("GuiButton") then lockCandidate else nil
	if not lockInButton then warnMissingGui("RoundScreen.LockInButton", roundScreen) end
	lockButtonLabel = if lockInButton then findTextTarget(lockInButton) else nil
	focusLayer = resolveGuiObject(roundScreen, "FocusLayer", "RoundScreen.FocusLayer")
	if focusLayer and (focusLayer:FindFirstChildWhichIsA("UIListLayout") or focusLayer:FindFirstChildWhichIsA("UIGridLayout") or focusLayer:FindFirstChildWhichIsA("UIPageLayout")) then
		warnMissingGui("RoundScreen.FocusLayer (must not contain a UI layout)", roundScreen)
		focusLayer = nil
	end
	focusSlot = resolveGuiObject(focusLayer, "FocusSlot", "RoundScreen.FocusLayer.FocusSlot")
	local returnCandidate = resolveChild(focusLayer, "ReturnButton")
	returnButton = if returnCandidate and returnCandidate:IsA("GuiButton") then returnCandidate else nil
	if not returnButton then warnMissingGui("RoundScreen.FocusLayer.ReturnButton", focusLayer) end
	focusHint = resolveGuiObject(focusLayer, "FocusHint", "RoundScreen.FocusLayer.FocusHint")
	focusHintTextObject = if focusHint then findTextTarget(focusHint) else nil
	if focusHint and not focusHintTextObject then
		warnMissingGui("RoundScreen.FocusLayer.FocusHint text", focusHint)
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
			warn(string.format("%s: ExamplesPanel not found; examples will not be shown/dimmed", Config.Game.DisplayName))
		end
		greenPanel = nil
		redPanel = nil
		greenContainer = nil
		redContainer = nil
	else
		greenPanel = resolveGuiObject(examplesPanel, "GreenPanel", "RoundScreen.ExamplesPanel.GreenPanel")
		redPanel = resolveGuiObject(examplesPanel, "RedPanel", "RoundScreen.ExamplesPanel.RedPanel")
		greenContainer = resolveGuiObject(greenPanel, "Container", "RoundScreen.ExamplesPanel.GreenPanel.Container")
		redContainer = resolveGuiObject(redPanel, "Container", "RoundScreen.ExamplesPanel.RedPanel.Container")
	end

	focusModeAvailable = roundScreen ~= nil
		and gridPanel ~= nil
		and gridContainer ~= nil
		and lockInButton ~= nil
		and focusLayer ~= nil
		and focusSlot ~= nil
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
		and focusLayer ~= nil and focusLayer.Parent ~= nil
		and focusSlot ~= nil and focusSlot.Parent ~= nil
			and returnButton ~= nil and returnButton.Parent ~= nil
			and focusHint ~= nil and focusHint.Parent ~= nil
			and focusHintTextObject ~= nil and focusHintTextObject.Parent ~= nil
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
	if returnButton and returnButton.Parent then table.insert(objects, returnButton) end
	if focusHint and focusHint.Parent then table.insert(objects, focusHint) end
	if visible then
		for _, object in ipairs(objects) do
			if object.Parent then UIAnimator.Clear(object) end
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
			if object.Parent then UIAnimator.Clear(object) end
			if object:IsA("GuiObject") then object.Visible = false end
		end
	end
	if returnButton and returnButton.Parent and not visible then returnButton.Active = false end
end

failFocusToSelection = function()
	focusFallbackForRound = true
	focusModeAvailable = false
	focusToken += 1
	focusBusy = false
	focusArrivalComplete = false
	pendingAutoLock = false
	clearConnections(focusConnections)
	if focusOriginalScale and focusOriginalScale.Parent then
		focusOriginalScale.Scale = focusOriginalScaleValue
	end
	focusOriginalScale = nil
	if focusClone then
		local cloneGui = cardGui(focusClone)
		if cloneGui and cloneGui.Parent then UIAnimator.Clear(cloneGui) end
		if type(focusClone.Destroy) == "function" then focusClone:Destroy() end
		focusClone = nil
	end
	UIAnimator.ScaleIn(gridInstances(nil), {
		Step = Config.UI.Focus.GridStep,
		Time = Config.UI.Focus.ReturnTime,
	})
	if examplesPanel and examplesPanel.Parent then
		UIAnimator.ScaleIn({ examplesPanel }, {
			Step = 0,
			Time = Config.UI.Focus.ReturnTime,
			Scale = false,
		})
	end
	if focusLayer and focusLayer.Parent then focusLayer.Visible = false end
	setFocusControlsVisible(false, false)
	local selectedView = focusedView
	for _, view in ipairs(gridViews) do
		local object = cardGui(view)
		if object and object.Parent then
			view:SetState("Normal")
			view:SetSelected(view == selectedView)
		end
	end
	focusedView = nil
	if focusHintTextObject and focusHintTextObject.Parent and focusHintOriginalText ~= nil then
		(focusHintTextObject :: any).Text = focusHintOriginalText
	end
	focusState = if locked then "Locked" elseif lockPending then "Locking" else "Browsing"
	setButtonEnabled(lockInButton, gridActive and selectedCardId ~= nil and not locked and not lockPending)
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
	if focusLayer and focusLayer.Parent then focusLayer.Visible = false end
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
	local layout = grid:FindFirstChildWhichIsA("UIGridLayout")
	if not layout then
		warnMissingGui("RoundScreen.GridPanel.Container.UIGridLayout", grid)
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
	if focusReferencesAvailable() and focusState ~= "Focused" then return false end
	local remote = remotes.LockCard
	if not remote then
		warn(string.format("%s: LockCard remote is unavailable", Config.Game.DisplayName))
		return false
	end
	lockPending = true
	focusState = "Locking"
	pendingAutoLock = false
	setButtonEnabled(lockInButton, false)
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
	if not gridActive or locked or lockPending or focusBusy or focusState ~= "Browsing" then return end
	if not focusReferencesAvailable() then
		focusFallbackForRound = true
		focusModeAvailable = false
		legacySelectCard(view, dto)
		return
	end
	local original = cardGui(view)
	local layer = focusLayer
	local slot = focusSlot
	if not original or not original.Parent or not layer or not slot or not cardView then
		focusFallbackForRound = true
		focusModeAvailable = false
		legacySelectCard(view, dto)
		return
	end
	local targetAnchor = slot.AnchorPoint
	local startRect = focusRect(original, targetAnchor)
	local destination = focusRect(slot, targetAnchor)
	layer.Visible = true
	local clone = cardView.Create(dto, layer, { clickable = false, Large = true })
	if not clone then
		if layer.Parent then layer.Visible = false end
		focusModeAvailable = false
		focusFallbackForRound = true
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
		focusFallbackForRound = true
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
	if examplesPanel and examplesPanel.Parent then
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
	local lockButton = lockInButton
	if lockButton and lockButton:IsA("GuiButton") then
		setButtonEnabled(lockButton, true)
		trackAnimation(lockButton)
		UIAnimator.Pulse(lockButton)
	end
	if soundController and type(soundController.Play) == "function" then soundController.Play("Select") end

	UIAnimator.FlyTo(cloneGui, destination, Config.UI.Focus.Time, function()
		if token ~= focusToken or focusClone ~= clone then return end
		if not focusReferencesAvailable() then
			if failFocusToSelection then failFocusToSelection() end
			return
		end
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
	if not focusReferencesAvailable() then
		if failFocusToSelection then failFocusToSelection() end
		return
	end
	local clone = focusClone
	local view = focusedView
	local cloneGui = cardGui(clone)
	local original = cardGui(view)
	if not cloneGui or not original or not focusSlot then
		if failFocusToSelection then failFocusToSelection() end
		return
	end
	focusBusy = true
	focusToken += 1
	local token = focusToken
	setButtonEnabled(lockInButton, false)
	setFocusControlsVisible(false, true)
	local reduced = Config.UI.Enabled ~= true or Config.UI.ReducedMotion == true
	local function restoreGrid()
		UIAnimator.ScaleIn(gridInstances(view), {
			Step = Config.UI.Focus.GridStep,
			Time = Config.UI.Focus.ReturnTime,
		})
		if examplesPanel and examplesPanel.Parent then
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
		if not focusReferencesAvailable() then
			if failFocusToSelection then failFocusToSelection() end
			return
		end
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
		setButtonEnabled(lockInButton, false)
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
	if focusReferencesAvailable() and focusState ~= "Focused" then return end
	if sendLockCard then sendLockCard(false) end
end

local function bindFocusControls()
	if focusLayer and focusLayer.Parent then focusLayer.Visible = false end
	if returnButton and returnButton.Parent then
		returnButton.Visible = false
		returnButton.Active = false
		table.insert(connections, returnButton.Activated:Connect(function()
			if returnFocusedCard then returnFocusedCard() end
		end))
	end
	if roundScreen and roundScreen.Parent then
		table.insert(connections, roundScreen:GetPropertyChangedSignal("Visible"):Connect(function()
			if not roundScreen.Visible and focusClone and clearFocus then clearFocus() end
		end))
	end
	if gui then
		table.insert(connections, gui:GetPropertyChangedSignal("Enabled"):Connect(function()
			if not gui.Enabled and focusClone and clearFocus then clearFocus() end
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
	monitorReference(focusSlot)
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
	roundScreen = nil
	gridPanel = nil
	gridContainer = nil
	lockInButton = nil
	lockButtonLabel = nil
	focusLayer = nil
	focusSlot = nil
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
	focusFallbackForRound = false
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
	populateSampleCards(payload.green, greenContainer, "Valid", -1)
	populateSampleCards(payload.red, redContainer, "Invalid", 1)
	populateGrid(payload.grid)
	showRoundScreen("Intro")
	setGridEnabled(false)
	setButtonEnabled(lockInButton, false)
	runIntroAndPick(payload.introEndsAt, payload.pickEndsAt, token)
end

function RoundUI.OnCardLockAck(payload: {[string]: any})
	if type(payload) ~= "table" or not lockPending then return end
	if focusClone and not focusReferencesAvailable() and failFocusToSelection then failFocusToSelection() end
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
		setButtonEnabled(lockInButton, false)
		setLockButtonText("LOCKED")
		setText({ "PickStatusLabel" }, "Card locked", true)
		if focusHint then
			focusHint.Visible = true
			setFocusHint("Locked in! Waiting for others…")
			UIAnimator.PopIn(focusHint)
		end
	elseif currentPickEndsAt and workspace:GetServerTimeNow() < currentPickEndsAt then
		focusState = if focusModeAvailable and focusClone then "Focused" else "Browsing"
		focusBusy = if focusModeAvailable and focusClone then not focusArrivalComplete else false
		if lockButtonOriginalText then setLockButtonText(lockButtonOriginalText) end
		setText({ "PickStatusLabel" }, string.format("%s: card could not be locked; choose again", Config.Game.DisplayName), true)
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
	setButtonEnabled(lockInButton, false)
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
