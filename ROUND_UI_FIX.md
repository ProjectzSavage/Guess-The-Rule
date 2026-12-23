# RoundUI grid lookup fix

Replace the existing `RoundUI` ModuleScript at `StarterPlayer.StarterPlayerScripts.Controllers.RoundUI` with the complete source below. The grid lookup accepts common container names and can also discover a renamed container by its `UIGridLayout` under `RoundScreen`, excluding layouts inside the green/red example panels. See `GUI_HIERARCHY.md` for the full canonical Studio tree.

```luau
-- SCRIPT NAME: RoundUI
-- SCRIPT TYPE: ModuleScript
-- EXACT LOCATION: StarterPlayer.StarterPlayerScripts.Controllers.RoundUI

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local RoundUI = {}

local gui: ScreenGui? = nil
local cardView: any = nil
local uiController: any = nil
local remotes: {[string]: RemoteEvent} = {}
local connections: {RBXScriptConnection} = {}
local cardConnections: {RBXScriptConnection} = {}
local optionConnections: {RBXScriptConnection} = {}
local cardViews: {any} = {}
local gridViews: {any} = {}
local optionClones: {GuiObject} = {}
local lockedCardView: any = nil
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

local function setText(names: {string}, text: string)
	local object = findNamed(gui, names)
	if object and (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then
		object.Text = text
	end
end

local function setVisible(names: {string}, visible: boolean)
	local object = findNamed(gui, names)
	if object and object:IsA("GuiObject") then
		object.Visible = visible
	end
end

local function setButtonEnabled(button: GuiButton?, enabled: boolean)
	if button then
		button.Active = enabled
		button.AutoButtonColor = enabled
	end
end

local function clearConnections(list: {RBXScriptConnection})
	for _, connection in ipairs(list) do
		connection:Disconnect()
	end
	table.clear(list)
end

local function cancelTimer()
	timerToken += 1
end

local function cancelRoundTasks()
	roundToken += 1
	cancelTimer()
end

local function clearCards()
	clearConnections(cardConnections)
	for _, view in ipairs(cardViews) do
		if view and type(view.Destroy) == "function" then
			view:Destroy()
		end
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
			object:Destroy()
		end
	end
	table.clear(optionClones)
end

local function hideSkipPractice()
	setVisible({ "RevealScreen.SkipPracticeButton", "SkipPracticeButton" }, false)
	local button = findNamed(gui, { "SkipPracticeButton" })
	if button and button:IsA("GuiButton") then
		button.Active = false
	end
end

local function showRoundScreen(phase: string)
	if uiController and type(uiController.Show) == "function" then
		uiController.Show(phase)
	end
	setVisible({ "RoundScreen" }, true)
end

local function tweenCardIn(view: any, index: number, token: number)
	local instance = view.Instance
	if not instance or not instance.Parent then
		return
	end
	local scale = instance:FindFirstChildWhichIsA("UIScale") :: UIScale?
	if not scale then
		return
	end
	scale.Scale = 0.65
	task.delay((index - 1) * 0.018, function()
		if token ~= roundToken or not instance.Parent then
			return
		end
		local tween = TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		tween:Play()
	end)
end

local function setGridEnabled(enabled: boolean)
	gridActive = enabled
	for _, view in ipairs(gridViews) do
		if view.CardId then
			if enabled then
				view:SetState("Normal")
			else
				view:SetState("Dim")
			end
		end
	end
	local button = findNamed(gui, { "LockInButton", "LockCardButton" })
	if button and button:IsA("GuiButton") then
		setButtonEnabled(button, enabled and selectedCardId ~= nil and not locked and not lockPending)
	end
end

local function populateSampleCards(cardDtos: any, containerNames: {string}, state: string)
	if not cardView or type(cardView.Create) ~= "function" or type(cardDtos) ~= "table" then
		return
	end
	local container = findNamed(gui, containerNames)
	if not container then
		return
	end
	for index, dto in ipairs(cardDtos) do
		local view = cardView.Create(dto, container, { clickable = false })
		if view then
			view:SetState(state)
			table.insert(cardViews, view)
			tweenCardIn(view, index, roundToken)
		end
	end
end

local function populateGrid(cardDtos: any, token: number)
	if not cardView or type(cardView.Create) ~= "function" or type(cardDtos) ~= "table" then
		return
	end
	local gridCandidate = findNamed(gui, {
		"CardGrid",
		"CardGridFrame",
		"CardsGrid",
		"GridContainer",
		"GridFrame",
		"CardContainer",
		"CardsContainer",
		"Grid",
	})
	local grid: GuiObject? = if gridCandidate and gridCandidate:IsA("GuiObject") then gridCandidate else nil
	if not grid then
		local roundScreen = findNamed(gui, { "RoundScreen" })
		if roundScreen then
			for _, descendant in ipairs(roundScreen:GetDescendants()) do
				if descendant:IsA("UIGridLayout") then
					local candidateParent = descendant.Parent
					local insideSamplePanel = false
					local ancestor = candidateParent
					while ancestor and ancestor ~= roundScreen do
						if ancestor.Name == "GreenPanel" or ancestor.Name == "RedPanel" then
							insideSamplePanel = true
							break
						end
						ancestor = ancestor.Parent
					end
					if candidateParent and candidateParent:IsA("GuiObject") and not insideSamplePanel then
					grid = candidateParent
					break
					end
				end
			end
		end
	end
	if not grid then
		warn(string.format(
			"%s: RoundUI could not find a card grid; add a GuiObject named CardGrid under RoundScreen (or a UIGridLayout under RoundScreen)",
			Config.Game.DisplayName
		))
		return
	end
	local layout = grid:FindFirstChildWhichIsA("UIGridLayout")
	if not layout then
		warn(string.format("%s: CardGrid needs a UIGridLayout", Config.Game.DisplayName))
	else
		layout.FillDirectionMaxCells = math.ceil(math.sqrt(Config.Game.GridSize))
	end

	for index, dto in ipairs(cardDtos) do
		local view = cardView.Create(dto, grid, { clickable = true })
		if view then
			view.Instance.LayoutOrder = index
			view:SetState("Dim")
			table.insert(cardViews, view)
			table.insert(gridViews, view)
			tweenCardIn(view, index, token)
			if view.Clicked then
				table.insert(cardConnections, view.Clicked:Connect(function(cardId: string)
					if not gridActive or locked or lockPending or type(cardId) ~= "string" then
					return
				end
				selectedCardId = cardId
				for _, item in ipairs(gridViews) do
					if item.CardId == cardId then
						item:SetSelected(true)
				else
					item:SetSelected(false)
				end
				end
				local cardDto = dto
				setText({ "SelectedCardName", "SelectedCardLabel" }, tostring(cardDto.name or ""))
				local lockButton = findNamed(gui, { "LockInButton", "LockCardButton" })
				if lockButton and lockButton:IsA("GuiButton") then
					setButtonEnabled(lockButton, true)
				end
			end))
			end
		end
	end
end

local function sendLockCard(isAutomatic: boolean)
	if not selectedCardId or locked or lockPending then
		return false
	end
	local remote = remotes.LockCard
	if not remote then
		warn(string.format("%s: LockCard remote is unavailable", Config.Game.DisplayName))
		return false
	end
	lockPending = true
	setButtonEnabled(findNamed(gui, { "LockInButton", "LockCardButton" }) :: GuiButton?, false)
	if isAutomatic then
		setText({ "PickStatusLabel" }, "Locking your selected card…")
	end
	remote:FireServer({ cardId = selectedCardId })
	return true
end

local function runIntroAndPick(introEndsAt: number, pickEndsAt: number, token: number)
	setText({ "PhaseLabel" }, "GET READY")
	local timerLabel = findNamed(gui, { "TimerLabel", "MatchTimer", "CountdownLabel" })
	task.spawn(function()
		while token == roundToken do
			local remaining = math.max(0, introEndsAt - workspace:GetServerTimeNow())
			if timerLabel and (timerLabel:IsA("TextLabel") or timerLabel:IsA("TextButton")) then
				timerLabel.Text = tostring(math.ceil(remaining))
			end
			if remaining <= 0 then
				break
			end
			task.wait(math.min(0.1, remaining))
		end
		if token ~= roundToken then
			return
		end

		setText({ "PhaseLabel" }, "PICK A CARD")
		showRoundScreen("Pick")
		setGridEnabled(true)
		if uiController and type(uiController.StartTimer) == "function" then
			uiController.StartTimer(pickEndsAt)
		end
		currentPickEndsAt = pickEndsAt

		while token == roundToken do
			local remaining = pickEndsAt - workspace:GetServerTimeNow()
			if remaining <= Config.Network.RemoteRateLimit then
				break
			end
			task.wait(math.min(0.05, remaining))
		end
		if token ~= roundToken then
			return
		end
		if selectedCardId and not locked and not lockPending and not autoLockHandled then
			autoLockHandled = true
			sendLockCard(true)
		end
	end)
end

local function onLockButtonActivated()
	if not gridActive or locked or lockPending or not selectedCardId then
		return
	end
	sendLockCard(false)
end

local function optionButtonFor(template: GuiObject): GuiButton?
	if template:IsA("GuiButton") then
		return template
	end
	local candidate = template:FindFirstChildWhichIsA("GuiButton", true)
	if candidate and candidate:IsA("GuiButton") then
		return candidate
	end
	return nil
end

local function optionButtons(): {GuiButton}
	local result = {}
	for _, clone in ipairs(optionClones) do
		local button = optionButtonFor(clone)
		if button then
			table.insert(result, button)
		end
	end
	return result
end

local function updateOptionSelection()
	for _, button in ipairs(optionButtons()) do
		local stroke = button:FindFirstChildWhichIsA("UIStroke", true)
		local optionId = button:GetAttribute("OptionId")
		local selected = optionId == selectedOptionId
		if stroke then
			stroke.Thickness = if selected then 3 else 1
		end
		local baseColor = button:GetAttribute("BaseOptionColor")
		if typeof(baseColor) == "Color3" then
			button.BackgroundColor3 = if selected then Color3.fromRGB(72, 115, 190) else baseColor
		end
	end
end

local function submitRule(optionId: string)
	if ruleSubmitted or rulePending or type(optionId) ~= "string" then
		return
	end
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
	if type(options) ~= "table" then
		return
	end
	for index, option in ipairs(options) do
		if index > Config.Game.RuleOptionCount then
			break
		end
		local clone = template:Clone()
		clone.Name = "RuleOption_" .. tostring(index)
		clone.Visible = true
		clone.LayoutOrder = index
		clone.Parent = container
		clone:SetAttribute("OptionId", option.id)
		table.insert(optionClones, clone)
		local button = optionButtonFor(clone)
		if button then
			button:SetAttribute("OptionId", option.id)
			button:SetAttribute("BaseOptionColor", button.BackgroundColor3)
			if button:IsA("TextButton") then
				button.Text = tostring(option.text)
			else
				local textLabel = button:FindFirstChildWhichIsA("TextLabel", true)
				if textLabel then
					textLabel.Text = tostring(option.text)
				end
			end
			table.insert(optionConnections, button.Activated:Connect(function()
				if not ruleSubmitted and not rulePending then
					submitRule(option.id)
				end
			end))
		end
	end
end

local function populateLockedCard(cardDto: any)
	if lockedCardView then
		lockedCardView:Destroy()
		lockedCardView = nil
	end
	if not cardDto then
		setText({ "NoCardPointsNote", "NoCardNote" }, "No card was locked; no card points are possible.")
		setVisible({ "NoCardPointsNote", "NoCardNote" }, true)
		return
	end
	setVisible({ "NoCardPointsNote", "NoCardNote" }, false)
	local slot = findNamed(gui, { "YourCardSlot" })
	if not slot then
		return
	end
	if cardView and type(cardView.Create) == "function" then
		lockedCardView = cardView.Create(cardDto, slot, { clickable = false })
		if lockedCardView then
			lockedCardView.Instance.Name = "LockedCardView"
			lockedCardView:SetState("Locked")
		end
	end
end

local function bindLockButton()
	local button = findNamed(gui, { "LockInButton", "LockCardButton" })
	if not button or not button:IsA("GuiButton") then
		warn(string.format("%s: LockInButton is missing", Config.Game.DisplayName))
		return
	end
	setButtonEnabled(button, false)
	table.insert(connections, button.Activated:Connect(onLockButtonActivated))
end

function RoundUI.SetDependencies(cardViewModule: any, uiControllerModule: any)
	cardView = cardViewModule
	uiController = uiControllerModule
end

function RoundUI.SetRemotes(remoteMap: {[string]: RemoteEvent})
	remotes = remoteMap
end

function RoundUI.Init(screenGui: ScreenGui)
	clearConnections(connections)
	clearCards()
	clearOptions()
	gui = screenGui
	bindLockButton()
	hideSkipPractice()
	setVisible({ "PracticeBanner" }, false)
end

function RoundUI.OnMatchStarted(_payload: any?)
	currentPickEndsAt = nil
	clearCards()
	clearOptions()
	cancelRoundTasks()
	selectedCardId = nil
	selectedOptionId = nil
	locked = false
	lockPending = false
	ruleSubmitted = false
	rulePending = false
	setVisible({ "RoundScreen" }, false)
	hideSkipPractice()
	setVisible({ "PracticeBanner" }, false)
end

function RoundUI.OnRoundStart(payload: {[string]: any})
	if type(payload) ~= "table" or type(payload.introEndsAt) ~= "number" or type(payload.pickEndsAt) ~= "number" then
		return
	end
	cancelRoundTasks()
	roundToken += 1
	local token = roundToken
	currentPickEndsAt = payload.pickEndsAt
	selectedCardId = nil
	selectedOptionId = nil
	locked = false
	lockPending = false
	ruleSubmitted = false
	rulePending = false
	autoLockHandled = false
	gridActive = false
	clearCards()
	clearOptions()
	hideSkipPractice()

	local roundLabel = if payload.isPractice == true then "PRACTICE" else string.format("Round %d/%d", tonumber(payload.round) or 0, tonumber(payload.totalRounds) or Config.Game.TotalRounds)
	setText({ "RoundLabel" }, roundLabel)
	local practiceBanner = findNamed(gui, { "PracticeBanner" })
	if practiceBanner and practiceBanner:IsA("GuiObject") then
		practiceBanner.Visible = payload.isPractice == true
	end
	if payload.isPractice == true then
		setText({ "PracticeBanner" }, "PRACTICE - no points")
	end
	setText({ "PhaseLabel" }, "GET READY")
	setVisible({ "NoCardPointsNote", "NoCardNote" }, false)
	populateSampleCards(payload.green, { "GreenPanel" }, "Valid")
	populateSampleCards(payload.red, { "RedPanel" }, "Invalid")
	populateGrid(payload.grid, token)
	showRoundScreen("Intro")
	setGridEnabled(false)
	setButtonEnabled(findNamed(gui, { "LockInButton", "LockCardButton" }) :: GuiButton?, false)
	runIntroAndPick(payload.introEndsAt, payload.pickEndsAt, token)
end

function RoundUI.OnCardLockAck(payload: {[string]: any})
	if type(payload) ~= "table" then
		return
	end
	lockPending = false
	if payload.ok == true then
		locked = true
		if type(payload.cardId) == "string" then
			selectedCardId = payload.cardId
		end
		gridActive = false
		for _, view in ipairs(gridViews) do
			view:SetState(if view.CardId == selectedCardId then "Locked" else "Dim")
		end
		setButtonEnabled(findNamed(gui, { "LockInButton", "LockCardButton" }) :: GuiButton?, false)
		setText({ "PickStatusLabel" }, "Card locked")
	elseif currentPickEndsAt and workspace:GetServerTimeNow() < currentPickEndsAt then
		setText({ "PickStatusLabel" }, string.format("%s: card could not be locked; choose again", Config.Game.DisplayName))
		setGridEnabled(true)
	end
end

function RoundUI.OnPickProgress(payload: {[string]: any})
	if type(payload) == "table" then
		setText({ "PickProgressLabel", "LockedCountLabel" }, string.format("%d/%d locked", tonumber(payload.locked) or 0, tonumber(payload.total) or 0))
	end
end

function RoundUI.OnRuleOptions(payload: {[string]: any})
	if type(payload) ~= "table" then
		return
	end
	roundToken += 1
	cancelTimer()
	selectedOptionId = nil
	rulePending = false
	ruleSubmitted = false
	clearOptions()
	showRoundScreen("Rule")
	setVisible({ "RoundScreen" }, true)
	local panel = findNamed(gui, { "RulePanel" })
	if panel and panel:IsA("GuiObject") then
		panel.Visible = true
	end
	populateLockedCard(payload.lockedCard)
	populateOptions(payload.options)
	if type(payload.endsAt) == "number" and uiController and type(uiController.StartTimer) == "function" then
		uiController.StartTimer(payload.endsAt)
	end
end

function RoundUI.OnRuleLockAck(payload: {[string]: any})
	if type(payload) ~= "table" then
		return
	end
	rulePending = false
	if payload.ok == true then
		ruleSubmitted = true
		for _, button in ipairs(optionButtons()) do
			setButtonEnabled(button, false)
		end
	elseif selectedOptionId then
		selectedOptionId = nil
		updateOptionSelection()
	end
end

function RoundUI.OnRoundReveal(_payload: any?)
	roundToken += 1
	cancelTimer()
	clearOptions()
	setGridEnabled(false)
end

function RoundUI.OnMatchEnded(_payload: any?)
	cancelRoundTasks()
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
	setVisible({ "RoundScreen", "PracticeBanner", "RevealScreen.SkipPracticeButton", "SkipPracticeButton", "RulePanel" }, false)
	setButtonEnabled(findNamed(gui, { "LockInButton", "LockCardButton" }) :: GuiButton?, false)
	setText({ "RoundLabel", "PhaseLabel", "PickStatusLabel", "PickProgressLabel" }, "")
end

return RoundUI

```
