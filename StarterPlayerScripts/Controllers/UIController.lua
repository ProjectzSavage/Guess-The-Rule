-- SCRIPT NAME: UIController
-- SCRIPT TYPE: ModuleScript
-- EXACT LOCATION: StarterPlayer.StarterPlayerScripts.Controllers.UIController

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local UIController = {}

local player = Players.LocalPlayer
local gui: ScreenGui? = nil
local cardView: any = nil
local soundController: any = nil
local remotes: {[string]: RemoteEvent} = {}
local screens: {[string]: GuiObject} = {}
local connections: {RBXScriptConnection} = {}
local cardConnections: {RBXScriptConnection} = {}
local optionConnections: {RBXScriptConnection} = {}
local cards: {any} = {}
local screenState = "Lobby"
local matchData: {[string]: any}? = nil
local currentRound: {[string]: any}? = nil
local selectedCardId: string? = nil
local selectedOptionId: string? = nil
local botCount = Config.Bots.DefaultBots
local botMinimum = Config.Bots.MinBots
local botMaximum = Config.Bots.MaxBots
local hasLockedCard = false
local hasChosenRule = false
local cardLockPending = false
local ruleSubmitPending = false
local practiceSkipSent = false
local timerToken = 0
local toastToken = 0
local toastTween: Tween? = nil
local roundToken = 0
local localParticipantId: string? = nil

local phaseAliases = {
	Lobby = { "LobbyScreen", "Lobby" },
	Pad = { "PadScreen", "Pad" },
	BotSetup = { "BotSetupScreen", "BotSetup" },
	Intro = { "IntroScreen", "Intro" },
	Pick = { "PickScreen", "Pick" },
	Rule = { "RuleScreen", "Rule" },
	Reveal = { "RevealScreen", "Reveal" },
	Podium = { "PodiumScreen", "Podium" },
}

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

local function findTextObject(names: {string}): Instance?
	return findNamed(gui, names)
end

local function setText(names: {string}, text: string)
	local object = findTextObject(names)
	if object and (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then
		object.Text = text
	end
end

local function setVisible(names: {string}, visible: boolean)
	local object = findTextObject(names)
	if object and object:IsA("GuiObject") then
		object.Visible = visible
	end
end

local function clearConnections(list: {RBXScriptConnection})
	for _, connection in ipairs(list) do
		connection:Disconnect()
	end
	table.clear(list)
end

local function playSound(name: string)
	if soundController and type(soundController.Play) == "function" then
		soundController.Play(name)
	end
end

local function sendServer(remoteName: string, ...): boolean
	local remote = remotes[remoteName]
	if not remote then
		return false
	end
	remote:FireServer(...)
	return true
end

local function cancelCards()
	clearConnections(cardConnections)
	for _, card in ipairs(cards) do
		if card and type(card.Destroy) == "function" then
			card:Destroy()
		end
	end
	table.clear(cards)
end

local function findScreen(name: string): GuiObject?
	local aliases = phaseAliases[name] or { name .. "Screen", name }
	for _, alias in ipairs(aliases) do
		local object = gui and gui:FindFirstChild(alias, true)
		if object and object:IsA("GuiObject") then
			return object
		end
	end
	if name == "Intro" or name == "Pick" or name == "Rule" or name == "Reveal" then
		local fallback = gui and gui:FindFirstChild("MatchHUD", true)
		if fallback and fallback:IsA("GuiObject") then
			return fallback
		end
	end
	return nil
end

local function setPhasePanels(activeName: string)
	local names = { "Intro", "Pick", "Rule", "Reveal" }
	for _, name in ipairs(names) do
		local panel = gui and gui:FindFirstChild(name .. "Panel", true)
		if panel and panel:IsA("GuiObject") then
			panel.Visible = name == activeName
		end
	end
end

function UIController.HideAll()
	if gui then
		for _, screen in pairs(screens) do
			screen.Visible = false
		end
		gui.Enabled = true
	end
	screenState = "Hidden"
end

function UIController.Hide(name: string)
	local screen = screens[name]
	if screen then
		screen.Visible = false
	end
	if screenState == name then
		screenState = "Hidden"
	end
end

function UIController.Show(name: string)
	if not gui then
		return
	end
	local target = screens[name] or findScreen(name)
	if not target then
		warn(string.format("%s: no ScreenGui object found for screen %s", Config.Game.DisplayName, name))
		return
	end
	for _, screen in pairs(screens) do
		screen.Visible = false
	end
	target.Visible = true
	gui.Enabled = true
	screenState = name
	if name == "Intro" or name == "Pick" or name == "Rule" or name == "Reveal" then
		setPhasePanels(name)
	end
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

local function bindButton(names: {string}, callback: (GuiButton) -> ())
	local object = findNamed(gui, names)
	if object and object:IsA("GuiButton") then
		table.insert(connections, object.Activated:Connect(function()
			callback(object)
		end))
	end
end

local function bindActionButtons()
	bindButton({ "StartBotMatchButton", "StartBotsButton", "BotStartButton" }, function()
		if screenState ~= "BotSetup" then
			return
		end
		playSound("Click")
		UIController.PadUI.StartBotMatch(botCount)
	end)
	bindButton({ "LeavePadButton", "LeavePad" }, function()
		playSound("Click")
		UIController.PadUI.LeavePad()
	end)
	bindButton({ "LockCardButton", "ConfirmCardButton" }, function()
		if screenState == "Pick" and not hasLockedCard and selectedCardId then
			UIController.RoundUI.LockCard(selectedCardId)
			playSound("Lock")
		end
	end)
	bindButton({ "BotCountMinus", "BotsMinus", "DecreaseBotsButton" }, function()
		botCount = math.max(botMinimum, botCount - 1)
		UIController.UpdateBotCount()
		playSound("Click")
	end)
	bindButton({ "BotCountPlus", "BotsPlus", "IncreaseBotsButton" }, function()
		botCount = math.min(botMaximum, botCount + 1)
		UIController.UpdateBotCount()
		playSound("Click")
	end)
	bindButton({ "SkipPracticeButton", "SkipPractice" }, function(button)
		if screenState ~= "Reveal" or not currentRound or currentRound.isPractice ~= true or practiceSkipSent then
			return
		end
		button.Active = false
		playSound("Click")
		UIController.RevealUI.SkipPractice()
	end)
	bindButton({ "PlayAgainButton", "AgainButton" }, function()
		if screenState ~= "Podium" then
			return
		end
		playSound("Click")
		UIController.PodiumUI.PlayAgain("Again")
	end)
	bindButton({ "PlayAgainLeaveButton", "PodiumLeaveButton", "LeaveMatchButton" }, function()
		if screenState ~= "Podium" then
			return
		end
		playSound("Click")
		UIController.PodiumUI.PlayAgain("Leave")
	end)
end

local function renderCards(cardDtos: any, containerNames: {string}, interactive: boolean)
	if not cardView or type(cardView.Create) ~= "function" or type(cardDtos) ~= "table" then
		return
	end
	local container = findNamed(gui, containerNames)
	if not container or not container:IsA("GuiObject") then
		return
	end
	for _, dto in ipairs(cardDtos) do
		local card = cardView.Create(dto, container, { clickable = interactive })
		if card then
			table.insert(cards, card)
			if interactive and card.Clicked then
				table.insert(cardConnections, card.Clicked:Connect(function(cardId: string)
					if screenState ~= "Pick" or hasLockedCard or type(cardId) ~= "string" then
					return
					end
				selectedCardId = cardId
				for _, item in ipairs(cards) do
					if item.CardId == cardId then
						item:SetSelected(true)
				else
						item:SetSelected(false)
				end
				end
				playSound("Click")
				setText({ "SelectedCardName", "SelectedCardLabel" }, tostring(dto.name or ""))
			end))
			end
		end
	end
end

local function clearOptionConnections()
	clearConnections(optionConnections)
end

local function optionButtons(): {GuiButton}
	local result = {}
	if not gui then
		return result
	end
	for index = 1, Config.Game.RuleOptionCount do
		local candidates = {
			"RuleOption" .. index,
			"Option" .. index,
			"RuleButton" .. index,
		}
		local object = findNamed(gui, candidates)
		if object and object:IsA("GuiButton") then
			table.insert(result, object)
		end
	end
	return result
end

function UIController.UpdateBotCount()
	botCount = math.clamp(botCount, botMinimum, botMaximum)
	setText({ "BotCountLabel", "BotsCount", "SelectedBotCount" }, tostring(botCount))
	setText({ "BotSummaryLabel", "BotSummary" }, string.format("YOU + %d BOTS = %d PLAYERS", botCount, botCount + 1))
end

function UIController.SetDependencies(cardViewModule: any, soundControllerModule: any)
	cardView = cardViewModule
	soundController = soundControllerModule
end

function UIController.SetRemotes(remoteMap: {[string]: RemoteEvent})
	remotes = remoteMap
	UIController.PadUI.Remotes = remoteMap
	UIController.RoundUI.Remotes = remoteMap
	UIController.RevealUI.Remotes = remoteMap
	UIController.PodiumUI.Remotes = remoteMap
end

UIController.PadUI = {}
function UIController.PadUI.StartBotMatch(count: number)
	botCount = math.clamp(count, botMinimum, botMaximum)
	sendServer("StartBotMatch", { botCount = botCount })
end
function UIController.PadUI.LeavePad()
	sendServer("LeavePad")
end

UIController.RoundUI = {}
function UIController.RoundUI.LockCard(cardId: string)
	if not hasLockedCard and not cardLockPending and type(cardId) == "string" then
		cardLockPending = sendServer("LockCard", { cardId = cardId })
	end
end
function UIController.RoundUI.SubmitRule(optionId: string)
	if not hasChosenRule and not ruleSubmitPending and type(optionId) == "string" then
		ruleSubmitPending = sendServer("SubmitRule", { optionId = optionId })
	end
end

UIController.RevealUI = {}
function UIController.RevealUI.SkipPractice()
	if screenState == "Reveal" and currentRound and currentRound.isPractice == true and not practiceSkipSent then
		practiceSkipSent = true
		sendServer("SkipPractice")
	end
end

UIController.PodiumUI = {}
function UIController.PodiumUI.PlayAgain(choice: string)
	if choice == "Again" or choice == "Leave" then
		sendServer("PlayAgainChoice", { choice = choice })
	end
end

function UIController.Init(screenGui: ScreenGui)
	clearConnections(connections)
	clearOptionConnections()
	cancelCards()
	table.clear(screens)
	gui = screenGui
	gui.Enabled = true
	for name in pairs(phaseAliases) do
		local screen = findScreen(name)
		if screen then
			screens[name] = screen
		end
	end
	bindActionButtons()
	UIController.HideAll()
	UIController.Show("Lobby")
	setText({ "BrandLabel" }, Config.Game.DisplayName)
	for _, object in ipairs(allDescendants(gui)) do
		if object:IsA("TextLabel") and object.Name == "BrandLabel" then
			object.Text = Config.Game.DisplayName
		end
	end
	UIController.UpdateBotCount()
end

function UIController.OnPadStatus(payload: {[string]: any})
	if type(payload) ~= "table" then
		return
	end
	if payload.state == "Hidden" then
		if not matchData then
			UIController.Show("Lobby")
		end
		setVisible({ "PadStatusPanel", "PadBillboardPanel" }, false)
		return
	end
	UIController.Show("Pad")
	setVisible({ "PadStatusPanel", "PadBillboardPanel" }, true)
	setText({ "PadCountLabel", "PadCount", "CountLabel" }, string.format("%d/%d players", tonumber(payload.count) or 0, tonumber(payload.max) or 0))
	if payload.state == "Countdown" and type(payload.endsAt) == "number" then
		setText({ "PadStatusLabel", "PadStatusText", "StatusLabel" }, "Starting")
		UIController.StartTimer(payload.endsAt)
	else
		setText({ "PadStatusLabel", "PadStatusText", "StatusLabel" }, "Waiting")
	end
end

function UIController.OnBotSetup(payload: {[string]: any})
	if type(payload) ~= "table" then
		return
	end
	if payload.show ~= true then
		if screenState == "BotSetup" and not matchData then
			UIController.Show("Lobby")
		end
		return
	end
	botMinimum = math.max(1, math.floor(tonumber(payload.minBots) or Config.Bots.MinBots))
	botMaximum = math.max(botMinimum, math.floor(tonumber(payload.maxBots) or Config.Bots.MaxBots))
	botCount = math.clamp(math.floor(tonumber(payload.defaultBots) or Config.Bots.DefaultBots), botMinimum, botMaximum)
	UIController.UpdateBotCount()
	UIController.Show("BotSetup")
end

function UIController.OnMatchStarted(payload: {[string]: any})
	if type(payload) ~= "table" then
		return
	end
	matchData = payload
	localParticipantId = if type(payload.you) == "string" then payload.you else nil
	hasLockedCard = false
	hasChosenRule = false
	cardLockPending = false
	ruleSubmitPending = false
	UIController.Show("Intro")
	setText({ "MatchTitle", "ArenaLabel" }, string.format("%s — %s", Config.Game.DisplayName, tostring(payload.arenaName or "")))
	playSound("Click")
end

function UIController.OnRoundStart(payload: {[string]: any})
	if type(payload) ~= "table" then
		return
	end
	roundToken += 1
	local thisRoundToken = roundToken
	currentRound = payload
	selectedCardId = nil
	selectedOptionId = nil
	hasLockedCard = false
	hasChosenRule = false
	cardLockPending = false
	ruleSubmitPending = false
	practiceSkipSent = false
	cancelCards()
	clearOptionConnections()

	local roundLabel = if payload.isPractice == true then "PRACTICE" else string.format("Round %d/%d", tonumber(payload.round) or 0, tonumber(payload.totalRounds) or Config.Game.TotalRounds)
	setText({ "RoundLabel", "RoundTitle" }, roundLabel)
	setText({ "PhaseLabel", "PracticeLabel" }, if payload.isPractice == true then "PRACTICE" else "GET READY")
	renderCards(payload.green, { "GreenCards", "GreenCardContainer" }, false)
	renderCards(payload.red, { "RedCards", "RedCardContainer" }, false)
	renderCards(payload.grid, { "CardGrid", "GridContainer", "Grid" }, true)
	UIController.Show("Intro")
	if type(payload.introEndsAt) == "number" then
		UIController.StartTimer(payload.introEndsAt)
	end
	if type(payload.introEndsAt) == "number" and type(payload.pickEndsAt) == "number" then
		task.spawn(function()
			while thisRoundToken == roundToken and workspace:GetServerTimeNow() < payload.introEndsAt do
				task.wait(math.min(0.1, payload.introEndsAt - workspace:GetServerTimeNow()))
			end
			if thisRoundToken ~= roundToken or screenState ~= "Intro" then
				return
			end
			UIController.Show("Pick")
			setText({ "PhaseLabel", "PracticeLabel" }, "PICK A CARD")
			UIController.StartTimer(payload.pickEndsAt)
		end)
	end
end

function UIController.OnCardLockAck(payload: {[string]: any})
	if type(payload) ~= "table" then
		return
	end
	cardLockPending = false
	if payload.ok == true then
		hasLockedCard = true
		if type(payload.cardId) == "string" then
			selectedCardId = payload.cardId
		end
		playSound("Lock")
		for _, card in ipairs(cards) do
			card:SetState(if card.CardId == selectedCardId then "Locked" else "Dim")
		end
		setText({ "PickStatusLabel", "PhaseLabel" }, "CARD LOCKED")
	else
		hasLockedCard = false
		UIController.Toast(string.format("%s: card could not be locked", Config.Game.DisplayName))
	end
end

function UIController.OnRuleOptions(payload: {[string]: any})
	if type(payload) ~= "table" then
		return
	end
	UIController.Show("Rule")
	setText({ "PhaseLabel", "RulePromptLabel" }, "WHICH RULE FITS?")
	selectedOptionId = nil
	hasChosenRule = false
	if type(payload.endsAt) == "number" then
		UIController.StartTimer(payload.endsAt)
	end
	if payload.lockedCard then
		setText({ "LockedCardName", "SelectedCardName" }, tostring(payload.lockedCard.name or ""))
		setText({ "LockedCardIcon", "SelectedCardIcon" }, tostring(payload.lockedCard.icon or ""))
	end
	clearOptionConnections()
	local options = payload.options
	if type(options) ~= "table" then
		return
	end
	local buttons = optionButtons()
	for index, button in ipairs(buttons) do
		local option = options[index]
		if option then
			button.Visible = true
			button.Active = true
			button.AutoButtonColor = true
			button:SetAttribute("OptionId", option.id)
			button:SetAttribute("OptionText", option.text)
			if button:IsA("TextButton") then
				button.Text = tostring(option.text)
			else
				local textLabel = button:FindFirstChildWhichIsA("TextLabel", true)
				if textLabel then
					textLabel.Text = tostring(option.text)
				end
			end
			table.insert(optionConnections, button.Activated:Connect(function()
				if screenState ~= "Rule" or hasChosenRule then
					return
				end
				selectedOptionId = option.id
				UIController.RoundUI.SubmitRule(option.id)
				playSound("Click")
			end))
		else
			button.Visible = false
		end
	end
end

function UIController.OnRuleLockAck(payload: {[string]: any})
	if type(payload) ~= "table" then
		return
	end
	ruleSubmitPending = false
	if payload.ok == true then
		hasChosenRule = true
		playSound("Lock")
		for _, button in ipairs(optionButtons()) do
			button.Active = false
			button.AutoButtonColor = false
		end
	else
		selectedOptionId = nil
		UIController.Toast(string.format("%s: rule choice could not be submitted", Config.Game.DisplayName))
	end
end

function UIController.OnPickProgress(payload: {[string]: any})
	if type(payload) == "table" then
		setText({ "PickProgressLabel", "LockedCountLabel" }, string.format("%d/%d locked", tonumber(payload.locked) or 0, tonumber(payload.total) or 0))
	end
end

function UIController.OnRoundReveal(payload: {[string]: any})
	if type(payload) ~= "table" then
		return
	end
	currentRound = payload
	UIController.Show("Reveal")
	setText({ "PhaseLabel", "RevealTitle" }, if payload.isPractice == true then "PRACTICE - no points" else "ROUND REVEAL")
	setText({ "CorrectRuleLabel", "RuleTextLabel" }, tostring(payload.ruleText or ""))
	local ownResult = nil
	if type(payload.results) == "table" then
		for _, result in ipairs(payload.results) do
			if result.id == localParticipantId then
				ownResult = result
				break
			end
		end
	end
	if ownResult then
		setText({ "RevealCardName", "ResultCardName" }, tostring(ownResult.cardName or "No card locked"))
		setText({ "RevealCardIcon", "ResultCardIcon" }, tostring(ownResult.cardIcon or ""))
		setText({ "RarityLabel", "ResultRarity" }, tostring(ownResult.rarity or Config.Rarity.None))
		setText({ "PointsLabel", "RoundPoints" }, if payload.isPractice == true then "PRACTICE - no points" else string.format("+%d points", tonumber(ownResult.points) or 0))
		setText({ "TotalScoreLabel", "PlayerTotalScore" }, string.format("Total: %d", tonumber(ownResult.total) or 0))
		setText({ "ValidityLabel", "CardValidity" }, if ownResult.valid then "VALID CARD" else "NOT A VALID CARD")
		setText({ "RuleResultLabel", "RuleCorrectness" }, if ownResult.ruleCorrect then "RULE CORRECT" else "RULE INCORRECT")
	end
	setVisible({ "SkipPracticeButton", "SkipPractice" }, payload.isPractice == true)
	local skipButton = findTextObject({ "SkipPracticeButton", "SkipPractice" })
	if skipButton and skipButton:IsA("GuiButton") then
		skipButton.Active = payload.isPractice == true
	end
	if ownResult and ownResult.rarity == Config.Rarity.Legendary then
		playSound("Legendary")
	elseif ownResult and ownResult.ruleCorrect then
		playSound("Correct")
	elseif ownResult and not ownResult.ruleCorrect then
		playSound("Wrong")
	else
		playSound("Reveal")
	end
	if type(payload.endsAt) == "number" then
		UIController.StartTimer(payload.endsAt)
	end
end

function UIController.OnScoreUpdate(payload: {[string]: any})
	if type(payload) ~= "table" or type(payload.standings) ~= "table" then
		return
	end
	local lines = {}
	for rank, entry in ipairs(payload.standings) do
		if rank > 8 then
			break
		end
		table.insert(lines, string.format("%d. %s — %d", rank, tostring(entry.name or ""), tonumber(entry.score) or 0))
		if entry.id == localParticipantId then
			setText({ "TotalScoreLabel", "PlayerTotalScore" }, string.format("Total: %d", tonumber(entry.score) or 0))
		end
	end
	setText({ "StandingsLabel", "ScoreboardLabel" }, table.concat(lines, "\n"))
end

function UIController.OnPodiumShow(payload: {[string]: any})
	if type(payload) ~= "table" then
		return
	end
	UIController.Show("Podium")
	setText({ "PodiumTitle", "PhaseLabel" }, string.format("%s — FINAL STANDINGS", Config.Game.DisplayName))
	UIController.OnScoreUpdate({ standings = payload.standings or {} })
	if type(payload.endsAt) == "number" then
		UIController.StartTimer(payload.endsAt)
	end
	setVisible({ "PlayAgainButton", "AgainButton" }, payload.canPlayAgain == true)
	playSound("Win")
end

function UIController.OnMatchEnded(_payload: any?)
	roundToken += 1
	timerToken += 1
	matchData = nil
	currentRound = nil
	localParticipantId = nil
	hasLockedCard = false
	hasChosenRule = false
	cancelCards()
	clearOptionConnections()
	UIController.Show("Lobby")
end

function UIController.OnNotify(payload: {[string]: any})
	if type(payload) == "table" and type(payload.text) == "string" then
		UIController.Toast(payload.text)
	end
end

return UIController
