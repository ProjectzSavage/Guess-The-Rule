--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local NOOP_ANIMATION: (...any) -> any = function(...: any): any
	return nil
end
local UIAnimator: any = setmetatable({}, {
	__index = function(_self: any, _key: string): (...any) -> any
		return NOOP_ANIMATION
	end,
})

local PadUI = {}

local gui: ScreenGui? = nil
local uiController: any = nil
local remotes: {[string]: RemoteEvent} = {}
local connections: {RBXScriptConnection} = {}
local botCount = Config.Bots.DefaultBots
local minBots = Config.Bots.MinBots
local maxBots = Config.Bots.MaxBots
local startPending = false
local matchActive = false
local countdownToken = 0
local startPulseToken = 0
local countdownLabelBaseColor: Color3? = nil
local countdownNumberBaseColor: Color3? = nil

local function findNamed(names: {string}): Instance?
	if not gui then return nil end
	for _, name in ipairs(names) do
		local object = gui:FindFirstChild(name, true)
		if object then return object end
	end
	return nil
end

local function setText(names: {string}, text: string, animate: boolean?)
	local object = findNamed(names)
	if not object or not (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then return end
	if animate and object.Text ~= text then
		UIAnimator.FadeText(object, text)
	else
		object.Text = text
	end
end

local function setVisible(names: {string}, visible: boolean)
	local object = findNamed(names)
	if object and object:IsA("GuiObject") then object.Visible = visible end
end

local function getButton(names: {string}): GuiButton?
	local object = findNamed(names)
	return if object and object:IsA("GuiButton") then object else nil
end

local function setButtonEnabled(button: GuiButton?, enabled: boolean)
	if not button then return end
	button.Active = enabled
	button.AutoButtonColor = enabled
end

local function showScreen(name: string)
	if uiController and type(uiController.Show) == "function" then
		uiController.Show(name)
	end
end

local function hideScreen(name: string)
	if uiController and type(uiController.Hide) == "function" then
		uiController.Hide(name)
	else
		local object = findNamed({ name })
		if object and object:IsA("GuiObject") then object.Visible = false end
	end
end

local function sendLeavePad()
	local remote = remotes.LeavePad
	if not remote then
		warn(string.format("%s: LeavePad remote is unavailable", Config.Game.DisplayName))
		return
	end
	remote:FireServer()
end

local function updateBotLabels(animate: boolean?)
	setText({ "BotCountLabel", "BotsCount", "SelectedBotCount" }, string.format("Bots: %d", botCount), animate)
	setText({ "BotSummaryLabel", "BotSummary" }, string.format("YOU + %d BOTS = %d PLAYERS", botCount, botCount + 1), animate)
end

local function updateBotButtons()
	local minusButton = getButton({ "BotCountMinus", "BotsMinus", "DecreaseBotsButton" })
	local plusButton = getButton({ "BotCountPlus", "BotsPlus", "IncreaseBotsButton" })
	setButtonEnabled(minusButton, true)
	setButtonEnabled(plusButton, true)
end

local function setBotCount(value: number, hitButton: GuiButton?)
	local nextCount = math.clamp(math.floor(value), minBots, maxBots)
	if nextCount == botCount then
		if hitButton then UIAnimator.Shake(hitButton) end
		return
	end
	botCount = nextCount
	updateBotLabels(false)
	updateBotButtons()
	local countLabel = findNamed({ "BotCountLabel", "BotsCount", "SelectedBotCount" })
	local summaryLabel = findNamed({ "BotSummaryLabel", "BotSummary" })
	if countLabel then UIAnimator.Pulse(countLabel) end
	if summaryLabel then UIAnimator.Pulse(summaryLabel) end
end

local function cancelStartPulse()
	startPulseToken += 1
	local button = getButton({ "StartButton", "StartBotMatchButton", "StartBotsButton", "BotStartButton" })
	if button then UIAnimator.Clear(button) end
end

local function clearBotSetupAnimations()
	cancelStartPulse()
	for _, names in ipairs({
		{ "BotCountLabel", "BotsCount", "SelectedBotCount" },
		{ "BotSummaryLabel", "BotSummary" },
		{ "BotCountMinus", "BotsMinus", "DecreaseBotsButton" },
		{ "BotCountPlus", "BotsPlus", "IncreaseBotsButton" },
	}) do
		local object = findNamed(names)
		if object and object.Parent then UIAnimator.Clear(object) end
	end
end

local function effectivelyVisible(object: Instance): boolean
	local current: Instance? = object
	while current and current ~= gui do
		if current:IsA("GuiObject") and not current.Visible then return false end
		current = current.Parent
	end
	return true
end

local function startIdlePulse(button: GuiButton)
	startPulseToken += 1
	local token = startPulseToken
	if Config.UI.ReducedMotion or Config.UI.Enabled ~= true then return end
	local interval = Config.UI.PopIn.Time + Config.UI.Stagger.Max
	local function schedulePulse()
		task.delay(interval, function()
			if token ~= startPulseToken or not button.Parent or not effectivelyVisible(button) or not button.Active or startPending or matchActive then
				return
			end
			UIAnimator.Pulse(button)
			schedulePulse()
		end)
	end
	UIAnimator.Pulse(button)
	schedulePulse()
end

local function clearCountdownUrgency()
	local label = findNamed({ "PadStatusLabel", "PadStatusText", "StatusLabel" })
	if label and (label:IsA("TextLabel") or label:IsA("TextButton") or label:IsA("TextBox")) then
		if countdownLabelBaseColor then label.TextColor3 = countdownLabelBaseColor end
		countdownLabelBaseColor = nil
	end
	local numberLabel = findNamed({ "CountdownLabel", "PadCountdownLabel" })
	if numberLabel and (numberLabel:IsA("TextLabel") or numberLabel:IsA("TextButton")) then
		if countdownNumberBaseColor then numberLabel.TextColor3 = countdownNumberBaseColor end
		countdownNumberBaseColor = nil
	end
end

local function stopCountdown()
	countdownToken += 1
	local statusLabel = findNamed({ "PadStatusLabel", "PadStatusText", "StatusLabel" })
	local numberLabel = findNamed({ "CountdownLabel", "PadCountdownLabel" })
	if statusLabel and statusLabel.Parent then UIAnimator.Clear(statusLabel) end
	if numberLabel and numberLabel.Parent then UIAnimator.Clear(numberLabel) end
	clearCountdownUrgency()
end

local function startCountdown(endsAt: number)
	stopCountdown()
	local token = countdownToken
	local label = findNamed({ "PadStatusLabel", "PadStatusText", "StatusLabel" })
	if label and (label:IsA("TextLabel") or label:IsA("TextButton") or label:IsA("TextBox")) then
		countdownLabelBaseColor = label.TextColor3
	end
	local numberLabel = findNamed({ "CountdownLabel", "PadCountdownLabel" })
	if numberLabel and (numberLabel:IsA("TextLabel") or numberLabel:IsA("TextButton")) then
		countdownNumberBaseColor = numberLabel.TextColor3
	end
	task.spawn(function()
		local lastSecond: number? = nil
		while token == countdownToken and not matchActive do
			local remaining = math.max(0, endsAt - workspace:GetServerTimeNow())
			local second = math.ceil(remaining)
			if second ~= lastSecond then
				lastSecond = second
				setText({ "PadStatusLabel", "PadStatusText", "StatusLabel" }, string.format("Starting in %ds", second), true)
				local numberLabel = findNamed({ "CountdownLabel", "PadCountdownLabel" })
				if numberLabel and (numberLabel:IsA("TextLabel") or numberLabel:IsA("TextButton")) then
					numberLabel.Text = tostring(second)
					UIAnimator.Pulse(numberLabel)
				elseif label then
					task.delay(Config.UI.FadeText.Time + Config.UI.Stagger.Step, function()
						if token == countdownToken and label.Parent then UIAnimator.Pulse(label) end
					end)
				end
				local urgent = remaining < Config.UI.Countdown.UrgentUnder
				if label and (label:IsA("TextLabel") or label:IsA("TextButton") or label:IsA("TextBox")) then
					label.TextColor3 = if urgent then Config.UI.Card.InvalidColor else (countdownLabelBaseColor or label.TextColor3)
				end
				if numberLabel and (numberLabel:IsA("TextLabel") or numberLabel:IsA("TextButton")) then
					numberLabel.TextColor3 = if urgent then Config.UI.Card.InvalidColor else (countdownNumberBaseColor or numberLabel.TextColor3)
				end
			end
			if remaining <= 0 then break end
			task.wait(math.min(Config.UI.Stagger.MobileStep, remaining))
		end
		if token == countdownToken then clearCountdownUrgency() end
	end)
end

local function hidePadViews()
	stopCountdown()
	clearBotSetupAnimations()
	hideScreen("Pad")
	hideScreen("BotSetup")
	if not uiController then
		setVisible({ "PadHUD", "PadHud", "PadScreen", "BotSetup", "BotSetupScreen" }, false)
	end
end

local function bindButton(names: {string}, callback: (GuiButton) -> ())
	local button = getButton(names)
	if not button then return end
	table.insert(connections, button.Activated:Connect(function()
		callback(button)
	end))
end

local function bindControls()
	bindButton({ "LeavePadButton", "LeaveButton", "LeavePad" }, function()
		sendLeavePad()
	end)
	bindButton({ "CancelButton", "BotSetupCancelButton" }, function()
		sendLeavePad()
	end)
	bindButton({ "BotCountMinus", "BotsMinus", "DecreaseBotsButton" }, function(button)
		setBotCount(botCount - 1, button)
	end)
	bindButton({ "BotCountPlus", "BotsPlus", "IncreaseBotsButton" }, function(button)
		setBotCount(botCount + 1, button)
	end)

	local startButton = getButton({ "StartButton", "StartBotMatchButton", "StartBotsButton", "BotStartButton" })
	if startButton then
		table.insert(connections, startButton.Activated:Connect(function()
			if startPending or matchActive then return end
			local remote = remotes.StartBotMatch
			if not remote then
				warn(string.format("%s: StartBotMatch remote is unavailable", Config.Game.DisplayName))
				return
			end
			startPending = true
			cancelStartPulse()
			UIAnimator.Pulse(startButton)
			startButton:SetAttribute("RequestPending", true)
			setButtonEnabled(startButton, false)
			remote:FireServer({ botCount = botCount })
		end))
		startButton:SetAttribute("RequestPending", false)
	end
end

function PadUI.SetUIAnimator(animator: any)
	if type(animator) == "table" then UIAnimator = animator end
end

function PadUI.SetUIController(controller: any)
	uiController = controller
end

function PadUI.SetRemotes(remoteMap: {[string]: RemoteEvent})
	remotes = remoteMap
end

function PadUI.Init(screenGui: ScreenGui)
	for _, connection in ipairs(connections) do connection:Disconnect() end
	table.clear(connections)
	gui = screenGui
	bindControls()
	hidePadViews()
end

function PadUI.OnPadStatus(payload: {[string]: any})
	if type(payload) ~= "table" then return end
	stopCountdown()
	if matchActive then
		hidePadViews()
		return
	end
	if payload.state == "Hidden" then
		hidePadViews()
		showScreen("Lobby")
		return
	end

	local botSetupView = findNamed({ "BotSetup", "BotSetupScreen" })
	local botSetupVisible = botSetupView ~= nil and botSetupView:IsA("GuiObject") and botSetupView.Visible
	if payload.state == "Waiting" and tonumber(payload.count) == 1 and tonumber(payload.max) == 1 and botSetupVisible then
		return
	end

	showScreen("Pad")
	if not uiController then
		setVisible({ "PadHUD", "PadHud", "PadScreen" }, true)
		setVisible({ "BotSetup", "BotSetupScreen" }, false)
	end
	setVisible({ "LeavePadButton", "LeaveButton", "LeavePad" }, true)
	setVisible({ "CancelButton", "BotSetupCancelButton" }, true)
	setText({ "PadCountLabel", "PadCount", "CountLabel" }, string.format("%d/%d players", tonumber(payload.count) or 0, tonumber(payload.max) or 0))
	if payload.state == "Countdown" and type(payload.endsAt) == "number" then
		startCountdown(payload.endsAt)
	else
		setText({ "PadStatusLabel", "PadStatusText", "StatusLabel" }, "Waiting", true)
	end
end

function PadUI.OnBotSetup(payload: {[string]: any})
	if type(payload) ~= "table" then return end
	if payload.show ~= true then
		startPending = false
		cancelStartPulse()
		hideScreen("BotSetup")
		return
	end
	startPending = false
	if matchActive then return end

	minBots = math.max(1, math.floor(tonumber(payload.minBots) or Config.Bots.MinBots))
	maxBots = math.max(minBots, math.floor(tonumber(payload.maxBots) or Config.Bots.MaxBots))
	local serverDefault = tonumber(payload.defaultBots)
	if not serverDefault then
		warn(string.format("%s: BotSetup was missing server-provided defaultBots", Config.Game.DisplayName))
		serverDefault = minBots
	end
	botCount = math.clamp(math.floor(serverDefault), minBots, maxBots)

	local startButton = getButton({ "StartButton", "StartBotMatchButton", "StartBotsButton", "BotStartButton" })
	if startButton then
		startButton:SetAttribute("RequestPending", false)
		setButtonEnabled(startButton, true)
	end
	updateBotLabels(false)
	updateBotButtons()
	showScreen("BotSetup")
	if not uiController then
		setVisible({ "PadHUD", "PadHud", "PadScreen" }, false)
		setVisible({ "BotSetup", "BotSetupScreen" }, true)
	end
	if startButton then startIdlePulse(startButton) end
end

function PadUI.OnMatchStarted(_payload: any?)
	matchActive = true
	startPending = false
	hidePadViews()
end

function PadUI.OnMatchEnded(_payload: any?)
	matchActive = false
	startPending = false
	hidePadViews()
	local startButton = getButton({ "StartButton", "StartBotMatchButton", "StartBotsButton", "BotStartButton" })
	if startButton then
		startButton:SetAttribute("RequestPending", false)
		setButtonEnabled(startButton, true)
	end
end

return PadUI
