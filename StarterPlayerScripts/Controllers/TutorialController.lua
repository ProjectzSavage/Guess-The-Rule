local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local TutorialController = {}
local player = Players.LocalPlayer

local uiController: any = nil
local uiAnimator: any = nil
local soundController: any = nil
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
local bodyLabel: TextLabel? = nil
local progressFill: GuiObject? = nil
local fadeFrame: GuiObject? = nil
local progressBaseSize: UDim2? = nil
local connections: {RBXScriptConnection} = {}
local eventSubscriptions: {any} = {}
local warnedMissing: {[string]: boolean} = {}
local enabledByGui = true
local initialized = false
local started = false
local handled = false
local active = false
local promptActive = false
local state = "Idle"
local flowToken = 0
local progressToken = 0
local fallbackTimerToken = 0
local countdownEndsAt: number? = nil
local pausedRemaining: number? = nil
local controls: any = nil
local controlsDisabled = false
local characterConnection: RBXScriptConnection? = nil
local activeFadeTween: Tween? = nil
local suppressSounds = false
local fadeBaseTransparency = 1
local cancelVisuals: {{Object: Instance, Property: string, Value: number}} = {}
local startTutorial: (number) -> ()

local function isTextObject(object: Instance?): boolean
	return object ~= nil and (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox"))
end

local function findChild(root: Instance?, name: string): Instance?
	if not root then return nil end
	local direct = root:FindFirstChild(name)
	if direct then return direct end
	return root:FindFirstChild(name, true)
end

local function childNames(root: Instance?): string
	if not root then return "<no parent>" end
	local names = {}
	for _, child in ipairs(root:GetChildren()) do table.insert(names, child.Name) end
	table.sort(names)
	return table.concat(names, ", ")
end

local function warnMissing(name: string, parent: Instance?)
	if warnedMissing[name] then return end
	warnedMissing[name] = true
	warn(string.format("%s: TutorialController requires %s; available children: %s", Config.Game.DisplayName, name, childNames(parent)))
end

local function required(root: Instance?, name: string, fullName: string, className: string): Instance?
	local object = findChild(root, name)
	if not object or not object:IsA(className) then
		warnMissing(fullName, root)
		return nil
	end
	return object
end

local function optionalText(root: Instance?, name: string): TextLabel?
	local object = findChild(root, name)
	return if object and object:IsA("TextLabel") then object else nil
end

local function setTutorialText()
	local text = Config.Tutorial.Text
	if titleLabel then titleLabel.Text = text.JoinTitle:gsub("{s}", tostring(Config.Tutorial.JoinCountdown)) end
	if subLabel then subLabel.Text = text.JoinSub end
	if cancelButton and cancelButton:IsA("TextButton") then cancelButton.Text = text.Cancel end
	if questionLabel then questionLabel.Text = text.ConfirmQuestion end
	if bodyLabel then bodyLabel.Text = text.ConfirmBody end
	if yesButton and yesButton:IsA("TextButton") then yesButton.Text = text.Yes end
	if noButton and noButton:IsA("TextButton") then noButton.Text = text.No end
end

local function sound(name: string)
	if suppressSounds then return end
	if soundController and type(soundController.Play) == "function" then soundController.Play(name) end
end

local function openFrame(frame: GuiObject?)
	if not frame or not frame.Parent then return end
	local wasVisible = frame.Visible
	if uiAnimator and type(uiAnimator.Open) == "function" then
		uiAnimator.Open(frame)
	else
		frame.Visible = true
	end
	if not wasVisible then sound("Open") end
end

local function closeFrame(frame: GuiObject?)
	if not frame or not frame.Parent then return end
	local wasVisible = frame.Visible
	if uiAnimator and type(uiAnimator.Close) == "function" then
		uiAnimator.Close(frame)
	else
		frame.Visible = false
	end
	if wasVisible then sound("Close") end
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
		warn(string.format("%s: could not disable player controls for the tutorial prompt", Config.Game.DisplayName))
		return
	end
	local ok, failure = pcall(currentControls.Disable, currentControls)
	if ok then
		controlsDisabled = true
	else
		warn(string.format("%s: disabling player controls failed: %s", Config.Game.DisplayName, tostring(failure)))
	end
end

local function restoreControls()
	if not controlsDisabled then return end
	controlsDisabled = false
	if controls and type(controls.Enable) == "function" then
		local ok, failure = pcall(controls.Enable, controls)
		if not ok then warn(string.format("%s: restoring player controls failed: %s", Config.Game.DisplayName, tostring(failure))) end
	end
end

local function stopProgress()
	progressToken += 1
end

local function updateProgress(endsAt: number)
	if not progressFill or not progressBaseSize then return end
	local remaining = math.max(0, endsAt - workspace:GetServerTimeNow())
	local duration = math.max(Config.Tutorial.JoinCountdown, Config.UI.Stagger.MobileStep)
	local fraction = math.clamp(remaining / duration, 0, 1)
	local base = progressBaseSize
	progressFill.Size = UDim2.new(base.X.Scale * fraction, base.X.Offset * fraction, base.Y.Scale, base.Y.Offset)
end

local function startProgress(endsAt: number, token: number)
	stopProgress()
	local thisProgressToken = progressToken
	task.spawn(function()
		while thisProgressToken == progressToken and token == flowToken and active and countdownEndsAt == endsAt do
			updateProgress(endsAt)
			local remaining = endsAt - workspace:GetServerTimeNow()
			if remaining <= 0 then break end
			task.wait(math.min(Config.UI.Stagger.MobileStep, remaining))
		end
		if thisProgressToken == progressToken then updateProgress(endsAt) end
	end)
end

local function stopCountdown()
	if uiController and titleLabel and type(uiController.StopTimer) == "function" then
		uiController.StopTimer(titleLabel)
	end
	fallbackTimerToken += 1
	stopProgress()
	countdownEndsAt = nil
end

local function formatJoinTitle(seconds: number): string
	return Config.Tutorial.Text.JoinTitle:gsub("{s}", tostring(math.max(0, seconds)))
end

local function runFallbackTimer(endsAt: number, token: number)
	fallbackTimerToken += 1
	local thisTimer = fallbackTimerToken
	task.spawn(function()
		local lastSecond: number? = nil
		while thisTimer == fallbackTimerToken and token == flowToken and active and countdownEndsAt == endsAt do
			local remaining = math.max(0, endsAt - workspace:GetServerTimeNow())
			local seconds = math.ceil(remaining)
			if lastSecond == nil or seconds < lastSecond then
				lastSecond = seconds
				if titleLabel and titleLabel.Parent then titleLabel.Text = formatJoinTitle(seconds) end
				sound("Tick")
			end
			if remaining <= 0 then
				startTutorial(token)
				return
			end
			local nextBoundary = remaining - math.max(0, seconds - 1)
			task.wait(math.min(Config.UI.Stagger.MobileStep, math.min(nextBoundary, remaining)))
		end
	end)
end

local function startCountdown(endsAt: number, token: number)
	countdownEndsAt = endsAt
	startProgress(endsAt, token)
	if uiController and titleLabel and type(uiController.StartTimer) == "function" then
		uiController.StartTimer(titleLabel, endsAt, {
			Pulse = false,
			Format = formatJoinTitle,
			OnTick = function(_seconds: number) sound("Tick") end,
			OnDone = function()
				if token == flowToken and active and countdownEndsAt == endsAt then startTutorial(token) end
			end,
		})
	else
		runFallbackTimer(endsAt, token)
	end
end

local function snapshotCancelVisuals()
	table.clear(cancelVisuals)
	if not cancelButton then return end
	local objects: {Instance} = { cancelButton }
	for _, descendant in ipairs(cancelButton:GetDescendants()) do table.insert(objects, descendant) end
	for _, object in ipairs(objects) do
		if object:IsA("GuiObject") then
			table.insert(cancelVisuals, { Object = object, Property = "BackgroundTransparency", Value = object.BackgroundTransparency })
		end
		if object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
			table.insert(cancelVisuals, { Object = object, Property = "TextTransparency", Value = object.TextTransparency })
		elseif object:IsA("ImageLabel") or object:IsA("ImageButton") then
			table.insert(cancelVisuals, { Object = object, Property = "ImageTransparency", Value = object.ImageTransparency })
		elseif object:IsA("UIStroke") then
			table.insert(cancelVisuals, { Object = object, Property = "Transparency", Value = object.Transparency })
		end
	end
end

local function setCancelEnabled(enabled: boolean)
	if not cancelButton then return end
	cancelButton.Active = enabled
	cancelButton.AutoButtonColor = enabled
	cancelButton:SetAttribute("Disabled", not enabled)
	local amount = math.clamp(Config.UI.Disabled.Transparency, 0, 1)
	for _, saved in ipairs(cancelVisuals) do
		if saved.Object.Parent then
			local ok, current = pcall(function() return (saved.Object :: any)[saved.Property] end)
			if ok then
				pcall(function()
					(saved.Object :: any)[saved.Property] = if enabled then saved.Value else math.clamp(saved.Value + amount, 0, 1)
				end)
			end
		end
	end
end

local function hidePromptViews()
	closeFrame(confirmFrame)
	closeFrame(promptFrame)
	if fadeFrame and fadeFrame.Parent then
		fadeFrame.BackgroundTransparency = fadeBaseTransparency
		fadeFrame.Visible = false
	end
end

local function disconnectPromptCharacterListener()
	if characterConnection then
		characterConnection:Disconnect()
		characterConnection = nil
	end
end

local function stopFade()
	local tween = activeFadeTween
	activeFadeTween = nil
	if tween then pcall(function() tween:Cancel() end) end
end

local function finishFlow(token: number, finalState: string, showSkippedToast: boolean, emitEnded: boolean)
	if token ~= flowToken or not active then return false end
	active = false
	promptActive = false
	state = finalState
	handled = true
	stopCountdown()
	stopFade()
	disconnectPromptCharacterListener()
	setCancelEnabled(true)
	hidePromptViews()
	restoreControls()
	if emitEnded and uiController and type(uiController.Emit) == "function" then
		uiController.Emit("MatchEnded", {})
	end
	if uiController and type(uiController.SetTutorialMode) == "function" then uiController.SetTutorialMode(false) end
	if uiController and type(uiController.SetState) == "function" then uiController.SetState("Lobby", true) end
	if showSkippedToast and uiController and type(uiController.Toast) == "function" then
		uiController.Toast(Config.Tutorial.Text.Skipped)
	end
	return true
end

startTutorial = function(token: number)
	if token ~= flowToken or not active or state == "Running" then return end
	state = "Running"
	promptActive = false
	stopCountdown()
	setCancelEnabled(true)
	closeFrame(confirmFrame)
	closeFrame(promptFrame)
	disconnectPromptCharacterListener()
	restoreControls()
	TutorialController.StartTutorial()
end

local function resumeCountdown(token: number)
	local remaining = pausedRemaining
	pausedRemaining = nil
	if remaining == nil or remaining <= 0 then
		startTutorial(token)
		return
	end
	local newEndsAt = workspace:GetServerTimeNow() + remaining
	startCountdown(newEndsAt, token)
end

local function onNo()
	if not active or state ~= "Confirm" then return end
	sound("Click")
	local token = flowToken
	state = "Prompt"
	closeFrame(confirmFrame)
	setCancelEnabled(true)
	if Config.Tutorial.PauseCountdownOnConfirm == true and pausedRemaining ~= nil then
		resumeCountdown(token)
	end
end

local function onYes()
	if not active or state ~= "Confirm" then return end
	sound("Click")
	flowToken += 1
	finishFlow(flowToken, "Skipped", true, false)
end

local function onCancel()
	if not active or state ~= "Prompt" then return end
	sound("Click")
	state = "Confirm"
	setCancelEnabled(false)
	if Config.Tutorial.PauseCountdownOnConfirm == true and countdownEndsAt then
		pausedRemaining = math.max(0, countdownEndsAt - workspace:GetServerTimeNow())
		stopCountdown()
	end
	openFrame(confirmFrame)
end

local function abortSilently()
	if not active then return end
	flowToken += 1
	suppressSounds = true
	finishFlow(flowToken, "Idle", false, true)
	suppressSounds = false
end

local function beginJoinPrompt()
	if not initialized or not enabledByGui or handled or active then return end
	if player:GetAttribute("InMatch") == true then
		handled = true
		return
	end
	if not uiController or type(uiController.GetState) ~= "function" or uiController.GetState() ~= "Lobby" then
		handled = true
		return
	end
	flowToken += 1
	local token = flowToken
	active = true
	promptActive = true
	state = "Prompt"
	pausedRemaining = nil
	setTutorialText()
	if progressFill and progressBaseSize then
		progressFill.Size = UDim2.new(0, 0, progressBaseSize.Y.Scale, progressBaseSize.Y.Offset)
	end
	if uiController and type(uiController.SetTutorialMode) == "function" then
		uiController.SetTutorialMode(true, function(_name: string, _payload: any)
			-- The join prompt has no simulated match actions; all sends stay local until the tutorial flow is implemented.
		end, abortSilently)
	end
	disableControls()
	if player.CharacterAdded then
		characterConnection = player.CharacterAdded:Connect(function()
			task.defer(function()
				if token == flowToken and active and promptActive then disableControls() end
			end)
		end)
	end
	openFrame(promptFrame)
	local endsAt = workspace:GetServerTimeNow() + math.max(0, Config.Tutorial.JoinCountdown)
	startCountdown(endsAt, token)
end

function TutorialController.SetDependencies(controller: any, animator: any, sounds: any)
	uiController = controller
	uiAnimator = animator
	soundController = sounds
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
	local promptCandidate = findChild(gui, "TutorialPrompt")
	promptFrame = if promptCandidate and promptCandidate:IsA("GuiObject") then promptCandidate else nil
	local confirmCandidate = findChild(gui, "TutorialConfirm")
	confirmFrame = if confirmCandidate and confirmCandidate:IsA("GuiObject") then confirmCandidate else nil

	local requiredOk = true
	local title = required(promptFrame, "TitleLabel", "TutorialPrompt.TitleLabel", "TextLabel")
	local cancel = required(promptFrame, "CancelButton", "TutorialPrompt.CancelButton", "GuiButton")
	local panel = required(confirmFrame, "Panel", "TutorialConfirm.Panel", "GuiObject")
	local yes = required(panel, "YesButton", "TutorialConfirm.Panel.YesButton", "GuiButton")
	local no = required(panel, "NoButton", "TutorialConfirm.Panel.NoButton", "GuiButton")
	if not promptFrame then warnMissing("TutorialPrompt", gui) end
	if not confirmFrame then warnMissing("TutorialConfirm", gui) end
	if not title or not cancel or not panel or not yes or not no then requiredOk = false end
	if not requiredOk then
		enabledByGui = false
		return
	end

	titleLabel = title :: TextLabel
	cancelButton = cancel :: GuiButton
	confirmPanel = panel :: GuiObject
	yesButton = yes :: GuiButton
	noButton = no :: GuiButton
	subLabel = optionalText(promptFrame, "SubLabel")
	questionLabel = optionalText(confirmPanel, "QuestionLabel")
	bodyLabel = optionalText(confirmPanel, "BodyLabel")
	local progressCandidate = findChild(promptFrame, "ProgressFill")
	progressFill = if progressCandidate and progressCandidate:IsA("GuiObject") then progressCandidate else nil
	if progressFill then
		progressBaseSize = progressFill.Size
		if uiAnimator and type(uiAnimator.SnapshotDesign) == "function" then uiAnimator.SnapshotDesign(progressFill) end
	end
	local fadeCandidate = findChild(gui, "TutorialFade")
	fadeFrame = if fadeCandidate and fadeCandidate:IsA("GuiObject") then fadeCandidate else nil
	if fadeFrame then
		fadeBaseTransparency = fadeFrame.BackgroundTransparency
		if uiAnimator and type(uiAnimator.SnapshotDesign) == "function" then uiAnimator.SnapshotDesign(fadeFrame) end
		fadeFrame.Visible = false
	end
	if uiAnimator and type(uiAnimator.BindButton) == "function" then
		uiAnimator.BindButton(cancelButton)
		uiAnimator.BindButton(yesButton)
		uiAnimator.BindButton(noButton)
	end
	setTutorialText()
	snapshotCancelVisuals()
	setCancelEnabled(true)
	promptFrame.Visible = false
	confirmFrame.Visible = false
	table.insert(connections, cancelButton.Activated:Connect(onCancel))
	table.insert(connections, yesButton.Activated:Connect(onYes))
	table.insert(connections, noButton.Activated:Connect(onNo))
	table.insert(connections, script.Destroying:Connect(function() TutorialController.Destroy() end))

	if uiController and type(uiController.Listen) == "function" then
		local function addSafetyListener(remoteName: string, handler: (any, boolean) -> ())
			local subscription = uiController.Listen(remoteName, handler, { TutorialSafety = true })
			if subscription then table.insert(eventSubscriptions, subscription) end
		end
		addSafetyListener("PadStatus", function(payload: any, isReal: boolean)
			if isReal and promptActive and type(payload) == "table" and payload.state ~= "Hidden" then abortSilently() end
		end)
		addSafetyListener("BotSetup", function(payload: any, isReal: boolean)
			if isReal and promptActive and type(payload) == "table" and payload.show == true then abortSilently() end
		end)
		addSafetyListener("MatchStarted", function(_payload: any, isReal: boolean)
			if isReal and promptActive then abortSilently() end
		end)
	end
end

function TutorialController.Start()
	if started then return end
	started = true
	if not initialized or not enabledByGui or Config.Tutorial.Enabled ~= true then
		handled = true
		return
	end
	task.spawn(function()
		if not game:IsLoaded() then game.Loaded:Wait() end
		if not player.Character then player.CharacterAdded:Wait() end
		task.wait(math.max(0, Config.Tutorial.StartDelay))
		beginJoinPrompt()
	end)
end

function TutorialController.StartTutorial()
	if not active or state ~= "Running" then return end
	local token = flowToken
	if fadeFrame and fadeFrame.Parent then
		fadeFrame.Visible = true
		fadeFrame.BackgroundTransparency = 1
	end
	if not fadeFrame then
		finishFlow(token, "Idle", false, false)
		if uiController and type(uiController.Toast) == "function" then uiController.Toast("Tutorial coming soon") end
		return
	end
	local fadeTime = math.max(0, Config.Tutorial.FadeTime)
	task.spawn(function()
		if token ~= flowToken or not active or not fadeFrame or not fadeFrame.Parent then return end
		local fadeOut = TweenService:Create(fadeFrame, TweenInfo.new(fadeTime), { BackgroundTransparency = 0 })
		activeFadeTween = fadeOut
		fadeOut:Play()
		fadeOut.Completed:Wait()
		if token ~= flowToken or not active or not fadeFrame or not fadeFrame.Parent then return end
		local fadeIn = TweenService:Create(fadeFrame, TweenInfo.new(fadeTime), { BackgroundTransparency = fadeBaseTransparency })
		activeFadeTween = fadeIn
		fadeIn:Play()
		fadeIn.Completed:Wait()
		if token ~= flowToken or not active then return end
		activeFadeTween = nil
		fadeFrame.Visible = false
		finishFlow(token, "Idle", false, false)
		if uiController and type(uiController.Toast) == "function" then
			uiController.Toast("Tutorial coming soon")
		end
	end)
end

function TutorialController.IsRunning(): boolean
	return active
end

function TutorialController.Destroy()
	if active then
		flowToken += 1
		finishFlow(flowToken, "Idle", false, true)
	end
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
