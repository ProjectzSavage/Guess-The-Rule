-- SCRIPT NAME: PadUI
-- SCRIPT TYPE: ModuleScript
-- EXACT LOCATION: StarterPlayer.StarterPlayerScripts.Controllers.PadUI

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local PadUI = {}

local gui: ScreenGui? = nil
local uiController: any = nil
local remotes: {[string]: RemoteEvent} = {}
local connections: {RBXScriptConnection} = {}
local animationByButton: {[GuiButton]: Tween} = {}
local botCount = 0
local minBots = Config.Bots.MinBots
local maxBots = Config.Bots.MaxBots
local startPending = false
local matchActive = false
local countdownToken = 0

local function findNamed(names: {string}): Instance?
	if not gui then
		return nil
	end
	for _, name in ipairs(names) do
		local object = gui:FindFirstChild(name, true)
		if object then
			return object
		end
	end
	return nil
end

local function setText(names: {string}, text: string)
	local object = findNamed(names)
	if object and (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then
		object.Text = text
	end
end

local function setVisible(names: {string}, visible: boolean)
	local object = findNamed(names)
	if object and object:IsA("GuiObject") then
		object.Visible = visible
	end
end

local function setButtonEnabled(button: GuiButton?, enabled: boolean)
	if not button then
		return
	end
	button.Active = enabled
	button.AutoButtonColor = enabled
end

local function getButton(names: {string}): GuiButton?
	local object = findNamed(names)
	if object and object:IsA("GuiButton") then
		return object
	end
	return nil
end

local function sendLeavePad()
	local remote = remotes.LeavePad
	if not remote then
		warn(string.format("%s: LeavePad remote is unavailable", Config.Game.DisplayName))
		return
	end
	remote:FireServer()
end

local function updateBotLabels()
	setText({ "BotCountLabel", "BotsCount", "SelectedBotCount" }, string.format("Bots: %d", botCount))
	setText({ "BotSummaryLabel", "BotSummary" }, string.format("YOU + %d BOTS = %d PLAYERS", botCount, botCount + 1))
end

local function updateBotButtons()
	local minusButton = getButton({ "BotCountMinus", "BotsMinus", "DecreaseBotsButton" })
	local plusButton = getButton({ "BotCountPlus", "BotsPlus", "IncreaseBotsButton" })
	if minusButton then
		setButtonEnabled(minusButton, botCount > minBots)
	end
	if plusButton then
		setButtonEnabled(plusButton, botCount < maxBots)
	end
end

local function setBotCount(value: number)
	botCount = math.clamp(math.floor(value), minBots, maxBots)
	updateBotLabels()
	updateBotButtons()
end

local function playButtonTween(button: GuiButton, scale: UIScale?, color: Color3?, duration: number)
	local previous = animationByButton[button]
	if previous then
		previous:Cancel()
		animationByButton[button] = nil
	end

	local info = TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local tween: Tween?
	if scale then
		tween = TweenService:Create(scale, info, { Scale = duration > 0 and 1.04 or 1 })
	elseif color then
		tween = TweenService:Create(button, info, { BackgroundColor3 = color })
	end
	if tween then
		animationByButton[button] = tween
		tween:Play()
		tween.Completed:Once(function()
			if animationByButton[button] == tween then
				animationByButton[button] = nil
			end
		end)
	end
end

local function attachButtonEffects(button: GuiButton)
	local scale = button:FindFirstChildWhichIsA("UIScale")
	local baseColor = button.BackgroundColor3
	local hoverColor = baseColor:Lerp(Color3.new(1, 1, 1), 0.12)
	local pressed = false

	table.insert(connections, button.MouseEnter:Connect(function()
		if not pressed and button.Active then
			playButtonTween(button, scale, hoverColor, 0.12)
		end
	end))
	table.insert(connections, button.MouseLeave:Connect(function()
		pressed = false
		if scale then
			local previous = animationByButton[button]
			if previous then
				previous:Cancel()
			end
			local tween = TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 })
			animationByButton[button] = tween
			tween:Play()
		else
			playButtonTween(button, nil, baseColor, 0.12)
		end
	end))
	table.insert(connections, button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			pressed = true
			if scale then
				local previous = animationByButton[button]
				if previous then
					previous:Cancel()
				end
				local tween = TweenService:Create(scale, TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 0.96 })
				animationByButton[button] = tween
				tween:Play()
			else
				playButtonTween(button, nil, baseColor:Lerp(Color3.new(0, 0, 0), 0.12), 0.08)
			end
		end
	end))
	table.insert(connections, button.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			pressed = false
			if scale then
				local previous = animationByButton[button]
				if previous then
					previous:Cancel()
				end
				local tween = TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 })
				animationByButton[button] = tween
				tween:Play()
			else
				playButtonTween(button, nil, baseColor, 0.12)
			end
		end
	end))
end

local function bindButton(names: {string}, callback: (GuiButton) -> ())
	local button = getButton(names)
	if not button then
		return nil
	end
	attachButtonEffects(button)
	table.insert(connections, button.Activated:Connect(function()
		callback(button)
	end))
	return button
end

local function hidePadViews()
	setVisible({ "PadHUD", "PadHud", "PadScreen" }, false)
	setVisible({ "BotSetup", "BotSetupScreen" }, false)
end

local function showScreen(name: string)
	if uiController and type(uiController.Show) == "function" then
		uiController.Show(name)
	end
end

local function hideScreen(name: string)
	if uiController and type(uiController.Hide) == "function" then
		uiController.Hide(name)
	end
end

local function startCountdown(endsAt: number)
	countdownToken += 1
	local thisToken = countdownToken
	task.spawn(function()
		while thisToken == countdownToken and not matchActive do
			local remaining = math.max(0, endsAt - workspace:GetServerTimeNow())
			setText({ "PadStatusLabel", "PadStatusText", "StatusLabel" }, string.format("Starting in %ds", math.ceil(remaining)))
			if remaining <= 0 then
				break
			end
			task.wait(math.min(0.1, remaining))
		end
	end)
end

local function bindControls()
	bindButton({ "LeavePadButton", "LeaveButton", "LeavePad" }, function()
		sendLeavePad()
	end)
	bindButton({ "CancelButton", "BotSetupCancelButton" }, function()
		sendLeavePad()
	end)
	bindButton({ "BotCountMinus", "BotsMinus", "DecreaseBotsButton" }, function()
		setBotCount(botCount - 1)
	end)
	bindButton({ "BotCountPlus", "BotsPlus", "IncreaseBotsButton" }, function()
		setBotCount(botCount + 1)
	end)

	local startButton = bindButton({ "StartButton", "StartBotMatchButton", "StartBotsButton", "BotStartButton" }, function(button)
		if startPending or matchActive then
			return
		end
		local remote = remotes.StartBotMatch
		if not remote then
			warn(string.format("%s: StartBotMatch remote is unavailable", Config.Game.DisplayName))
			return
		end
		startPending = true
		button:SetAttribute("RequestPending", true)
		setButtonEnabled(button, false)
		remote:FireServer({ botCount = botCount })
	end)
	if startButton then
		startButton:SetAttribute("RequestPending", false)
	end
end

function PadUI.SetUIController(controller: any)
	uiController = controller
end

function PadUI.SetRemotes(remoteMap: {[string]: RemoteEvent})
	remotes = remoteMap
end

function PadUI.Init(screenGui: ScreenGui)
	for _, connection in ipairs(connections) do
		connection:Disconnect()
	end
	table.clear(connections)
	for button, tween in pairs(animationByButton) do
		tween:Cancel()
		animationByButton[button] = nil
	end
	gui = screenGui
	bindControls()
	hidePadViews()
end

function PadUI.OnPadStatus(payload: {[string]: any})
	if type(payload) ~= "table" then
		return
	end
	countdownToken += 1
	if matchActive then
		hidePadViews()
		return
	end

	if payload.state == "Hidden" then
		hidePadViews()
		hideScreen("Pad")
		showScreen("Lobby")
		return
	end

	local botSetupView = findNamed({ "BotSetup", "BotSetupScreen" })
	local isBotSetupVisible = botSetupView ~= nil and botSetupView:IsA("GuiObject") and botSetupView.Visible
	if payload.state == "Waiting"
		and tonumber(payload.count) == 1
		and tonumber(payload.max) == 1
		and isBotSetupVisible
	then
		return
	end

	showScreen("Pad")
	setVisible({ "PadHUD", "PadHud", "PadScreen" }, true)
	setVisible({ "BotSetup", "BotSetupScreen" }, false)
	setVisible({ "LeavePadButton", "LeaveButton", "LeavePad" }, true)
	setVisible({ "CancelButton", "BotSetupCancelButton" }, true)
	setText({ "PadCountLabel", "PadCount", "CountLabel" }, string.format("%d/%d players", tonumber(payload.count) or 0, tonumber(payload.max) or 0))
	if payload.state == "Countdown" and type(payload.endsAt) == "number" then
		startCountdown(payload.endsAt)
	else
		setText({ "PadStatusLabel", "PadStatusText", "StatusLabel" }, "Waiting")
	end
end

function PadUI.OnBotSetup(payload: {[string]: any})
	if type(payload) ~= "table" then
		return
	end
	if payload.show ~= true then
		setVisible({ "BotSetup", "BotSetupScreen" }, false)
		return
	end
	startPending = false
	if matchActive then
		return
	end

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
	end
	setButtonEnabled(startButton, true)
	setVisible({ "PadHUD", "PadHud", "PadScreen" }, false)
	setVisible({ "BotSetup", "BotSetupScreen" }, true)
	updateBotLabels()
	updateBotButtons()
	showScreen("BotSetup")
end

function PadUI.OnMatchStarted(_payload: any?)
	matchActive = true
	countdownToken += 1
	startPending = false
	hidePadViews()
	hideScreen("Pad")
	hideScreen("BotSetup")
end

function PadUI.OnMatchEnded(_payload: any?)
	matchActive = false
	countdownToken += 1
	startPending = false
	hidePadViews()
	local startButton = getButton({ "StartButton", "StartBotMatchButton", "StartBotsButton", "BotStartButton" })
	if startButton then
		startButton:SetAttribute("RequestPending", false)
	end
	setButtonEnabled(startButton, true)
end

return PadUI
