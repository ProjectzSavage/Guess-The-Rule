local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local UIController = {}

local gui: ScreenGui? = nil
local soundController: any = nil
local uiAnimator: any = nil
local screenState = "Lobby"
local timerToken = 0
local activeTimers: {[Instance]: any} = setmetatable({}, { __mode = "k" })
local podiumCleanupHandlers: {[string]: () -> ()} = {}
local toastToken = 0
local localParticipantId: string? = nil
local currentTutorialMode = false
local tutorialSink: ((string, any) -> ())? = nil
local tutorialAbort: (() -> ())? = nil
local listenersByRemote: {[string]: {any}} = {}
local remoteConnections: {[string]: RBXScriptConnection} = {}
local remoteCache: {[string]: RemoteEvent} = {}
local remoteLookupAttempted: {[string]: boolean} = {}
local remoteNames: {[string]: boolean} = {}
for _, name in ipairs(Config.RemoteList) do remoteNames[name] = true end

local tutorialOwnedScreens: {[string]: boolean} = {
	TutorialCoach = true,
	TutorialPrompt = true,
	TutorialConfirm = true,
	TutorialFade = true,
	TutorialSpotlight = true,
}

local stateFrames: {[string]: {string}} = {
	Lobby = {},
	Pad = { "PadHUD" },
	BotSetup = { "BotSetup" },
	Intro = { "MatchHUD", "RoundScreen" },
	Pick = { "MatchHUD", "RoundScreen" },
	Rule = { "MatchHUD", "RulePanel" },
	Reveal = { "MatchHUD", "RevealScreen" },
	Grow = {},
	Podium = { "PodiumScreen" },
}

local function findNamed(root: Instance?, names: {string}): Instance?
	if not root then return nil end
	for _, name in ipairs(names) do
		local found = root:FindFirstChild(name, true)
		if found then return found end
	end
	return nil
end

local function findFrame(name: string): GuiObject?
	local object = gui and gui:FindFirstChild(name, true)
	if object and object:IsA("GuiObject") then return object end
	return nil
end

local function getRemote(remoteName: string): RemoteEvent?
	if remoteCache[remoteName] then return remoteCache[remoteName] end
	if remoteLookupAttempted[remoteName] then return nil end
	remoteLookupAttempted[remoteName] = true
	local ok, result = pcall(Remotes.Get, remoteName)
	if ok and result and result:IsA("RemoteEvent") then
		remoteCache[remoteName] = result
		return result
	end
	warn(string.format("%s: remote %s is unavailable: %s", Config.Game.DisplayName, remoteName, tostring(result)))
	return nil
end

local function dispatch(remoteName: string, payload: any, isReal: boolean, tutorialSafetyOnly: boolean?)
	local listeners = listenersByRemote[remoteName]
	if not listeners then return end
	local snapshot = table.clone(listeners)
	local attempted = 0
	for _, listener in ipairs(snapshot) do
		if listener.Connected and (not tutorialSafetyOnly or listener.TutorialSafety == true) then
			attempted += 1
			local ok, failure = pcall(listener.Handler, payload, isReal)
			if not ok then
				warn(string.format("%s: handling %s listener failed: %s", Config.Game.DisplayName, remoteName, tostring(failure)))
			end
		end
	end
	if remoteName == "CardLockAck" and Config.Debug.CardFocus == true then
		print(string.format("%s: [CardFocus] CardLockAck dispatch isReal=%s listeners=%d attempted=%d", Config.Game.DisplayName, tostring(isReal), #snapshot, attempted))
	end
end

local function handleRealEvent(remoteName: string, payload: any)
	if currentTutorialMode then
		if remoteName == "Notify" then
			dispatch(remoteName, payload, true)
			return
		elseif remoteName == "MatchStarted" then
			local abort = tutorialAbort
			if abort then
				local ok, failure = pcall(abort)
				if not ok then warn(string.format("%s: tutorial abort failed: %s", Config.Game.DisplayName, tostring(failure))) end
			end
			if currentTutorialMode then UIController.SetTutorialMode(false) end
			dispatch(remoteName, payload, true)
			return
		else
			return
		end
	end
	dispatch(remoteName, payload, true)
end

function UIController.Listen(remoteName: string, handler: (any, boolean) -> (), options: {[string]: any}?)
	if type(remoteName) ~= "string" or not remoteNames[remoteName] or type(handler) ~= "function" then
		warn(string.format("%s: invalid UIController.Listen request for %s", Config.Game.DisplayName, tostring(remoteName)))
		return { Disconnect = function() end }
	end
	local listener = {
		Handler = handler,
		TutorialSafety = options ~= nil and options.TutorialSafety == true,
		Connected = true,
	}
	local listeners = listenersByRemote[remoteName]
	if not listeners then
		listeners = {}
		listenersByRemote[remoteName] = listeners
	end
	table.insert(listeners, listener)
	if remoteName == "CardLockAck" and Config.Debug.CardFocus == true then
		print(string.format("%s: [CardFocus] CardLockAck listener registered count=%d", Config.Game.DisplayName, #listeners))
	end
	if not remoteConnections[remoteName] then
		local remote = getRemote(remoteName)
		if remote then
			remoteConnections[remoteName] = remote.OnClientEvent:Connect(function(payload)
				handleRealEvent(remoteName, payload)
			end)
		end
	end
	local handle = {}
	function handle:Disconnect()
		if not listener.Connected then return end
		listener.Connected = false
		local current = listenersByRemote[remoteName]
		if current then
			local index = table.find(current, listener)
			if index then table.remove(current, index) end
			if #current == 0 then
				listenersByRemote[remoteName] = nil
				local connection = remoteConnections[remoteName]
				if connection then connection:Disconnect() end
				remoteConnections[remoteName] = nil
			end
		end
	end
	return handle
end

function UIController.Emit(remoteName: string, payload: any)
	if type(remoteName) ~= "string" or not remoteNames[remoteName] then return end
	dispatch(remoteName, payload, false)
end

function UIController.Send(remoteName: string, payload: any)
	if type(remoteName) ~= "string" or not remoteNames[remoteName] then
		warn(string.format("%s: invalid UIController.Send request for %s", Config.Game.DisplayName, tostring(remoteName)))
		return false
	end
	if currentTutorialMode then
		if tutorialSink then
			local ok, failure = pcall(tutorialSink, remoteName, payload)
			if not ok then warn(string.format("%s: tutorial request %s failed: %s", Config.Game.DisplayName, remoteName, tostring(failure))) end
		end
		return true
	end
	local remote = getRemote(remoteName)
	if not remote then return false end
	local ok, failure = pcall(function()
		if payload == nil then remote:FireServer() else remote:FireServer(payload) end
	end)
	if not ok then warn(string.format("%s: sending %s failed: %s", Config.Game.DisplayName, remoteName, tostring(failure))) end
	return ok
end

function UIController.SetTutorialMode(on: boolean, sink: ((string, any) -> ())?, onAbort: (() -> ())?)
	currentTutorialMode = on == true
	tutorialSink = if currentTutorialMode then sink else nil
	tutorialAbort = if currentTutorialMode then onAbort else nil
end

function UIController.IsTutorial(): boolean
	return currentTutorialMode
end

function UIController.GetState(): string
	return screenState
end

local function setText(names: {string}, text: string)
	local object = findNamed(gui, names)
	if object and (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then
		object.Text = text
	end
end

local function playSound(name: string)
	if soundController and type(soundController.Play) == "function" then
		soundController.Play(name)
	end
end

local function configuredScreenNames(): {string}
	local result: {string} = {}
	for name in pairs(Config.UI.Screens) do
		table.insert(result, name)
	end
	table.sort(result)
	return result
end

local function stateTargetSet(names: {string}): {[string]: boolean}
	local result: {[string]: boolean} = {}
	for _, name in ipairs(names) do result[name] = true end
	return result
end

function UIController.StopTimer(label: Instance?)
	if label then
		local state = activeTimers[label]
		if state then
			state.Token += 1
			activeTimers[label] = nil
			if state.CountdownKey and Config.Debug.Countdown == true then print(string.format("%s countdown key=%s stopped", Config.Game.DisplayName, tostring(state.CountdownKey))) end
		end
		if uiAnimator and type(uiAnimator.PopSettle) == "function" then uiAnimator.PopSettle(label) end
		if uiAnimator and type(uiAnimator.Cancel) == "function" then uiAnimator.Cancel(label) end
		if uiAnimator and type(uiAnimator.RestoreDesign) == "function" then uiAnimator.RestoreDesign(label) end
		return
	end
	for activeLabel, state in pairs(activeTimers) do
		state.Token += 1
		activeTimers[activeLabel] = nil
		if uiAnimator and type(uiAnimator.PopSettle) == "function" then uiAnimator.PopSettle(activeLabel) end
		if uiAnimator and type(uiAnimator.Cancel) == "function" then uiAnimator.Cancel(activeLabel) end
		if uiAnimator and type(uiAnimator.RestoreDesign) == "function" then uiAnimator.RestoreDesign(activeLabel) end
	end
	timerToken += 1
end

function UIController.StartTimer(label: Instance, endsAt: number, opts: {[string]: any}?)
	if not label or not label.Parent or not (label:IsA("TextLabel") or label:IsA("TextButton") or label:IsA("TextBox")) then return end
	if type(endsAt) ~= "number" or endsAt ~= endsAt then return end
	UIController.StopTimer(label)
	timerToken += 1
	local options = opts or {}
	local state = { Token = timerToken, Completed = false, CountdownKey = options.countdownKey }
	activeTimers[label] = state
	local token = state.Token
	local formatter = if type(options.Format) == "function" then options.Format else function(second: number): string return tostring(second) end
	local countdownKey = options.countdownKey
	local countdownEnabled = type(countdownKey) == "string" and countdownKey ~= "" and Config.UI.Enabled == true
	local countdownConfig = Config.Countdown or {}
	local fromSeconds = math.max(1, tonumber(countdownConfig.FromSeconds) or 5)
	local popConfig = Config.UI.CountdownPop or {}
	label.Visible = true
	task.spawn(function()
		local lastSecond: number? = nil
		if options.SkipInitialCountdown == true and countdownEnabled then
			local currentSecond = math.ceil(math.max(0, endsAt - workspace:GetServerTimeNow()))
			lastSecond = currentSecond
			local ok, text = pcall(formatter, currentSecond)
			pcall(function() label.Text = if ok and type(text) == "string" then text else tostring(currentSecond) end)
		end
		local lastPulseSecond: number? = nil
		local playedGo = false
		while activeTimers[label] == state and state.Token == token and label.Parent do
			local remaining = math.max(0, endsAt - workspace:GetServerTimeNow())
			local second = math.ceil(remaining)
			if lastSecond ~= nil then second = math.min(lastSecond, second) end
			if second ~= lastSecond then
				local previous = lastSecond
				lastSecond = second
				if countdownEnabled and previous ~= nil and uiAnimator and type(uiAnimator.PopSettle) == "function" then uiAnimator.PopSettle(label) end
				local formatSuccess, formatted = pcall(formatter, second)
				pcall(function() label.Text = if formatSuccess and type(formatted) == "string" then formatted else tostring(second) end)
				if type(options.OnTick) == "function" then
					local ok, failure = pcall(options.OnTick, second)
					if not ok then warn(string.format("%s: timer tick callback failed: %s", Config.Game.DisplayName, tostring(failure))) end
				end
				if countdownEnabled and second > 0 and second <= fromSeconds then
					if soundController and type(soundController.PlayCountdown) == "function" then soundController.PlayCountdown(second) end
					if uiAnimator and type(uiAnimator.PopNumber) == "function" and popConfig.Enabled == true then uiAnimator.PopNumber(label, second) end
					if Config.Debug.Countdown == true then print(string.format("%s countdown key=%s second=%d endsAt=%.3f", Config.Game.DisplayName, countdownKey, second, endsAt)) end
				elseif countdownEnabled and second == 0 and previous ~= 0 and countdownConfig.GoOnZero == true and not playedGo then
					playedGo = true
					if uiAnimator and type(uiAnimator.PopSettle) == "function" then uiAnimator.PopSettle(label) end
					if soundController and type(soundController.PlayCountdown) == "function" then soundController.PlayCountdown("GO") end
					if Config.Debug.Countdown == true then print(string.format("%s countdown key=%s GO endsAt=%.3f", Config.Game.DisplayName, countdownKey, endsAt)) end
				elseif countdownEnabled and previous ~= nil and uiAnimator and type(uiAnimator.PopSettle) == "function" then
					uiAnimator.PopSettle(label)
				end
				local pulseConfig = Config.UI.TimerPulse
				if not countdownEnabled and options.Pulse == true and pulseConfig and pulseConfig.Enabled == true
					and second > 0 and second <= pulseConfig.LastSeconds and second ~= lastPulseSecond then
					lastPulseSecond = second
					if uiAnimator and type(uiAnimator.Pulse) == "function" then uiAnimator.Pulse(label) end
				end
			end
			if remaining <= 0 then break end
			if countdownEnabled and second > 0 and second <= fromSeconds then
				RunService.Heartbeat:Wait()
			else
				local untilNextSecond = remaining - math.max(0, second - 1)
				task.wait(math.max(0.025, math.min(remaining, untilNextSecond)))
			end
		end
		if activeTimers[label] ~= state or state.Token ~= token or not label.Parent or state.Completed then return end
		state.Completed = true
		if uiAnimator and type(uiAnimator.PopSettle) == "function" then uiAnimator.PopSettle(label) end
		local callback = options.OnDone
		if type(callback) == "function" then callback() end
	end)
end

function UIController.SetState(name: string, immediate: boolean?): boolean
	UIController.StopTimer()
	if not gui then return false end
	local targetNames = stateFrames[name]
	if not targetNames then
		warn(string.format("%s: unknown UI state %s", Config.Game.DisplayName, name))
		return false
	end

	local target = stateTargetSet(targetNames)
	local hasOpen = false
	local hasClose = false
	gui.Enabled = true
	for _, screenName in ipairs(configuredScreenNames()) do
		if tutorialOwnedScreens[screenName] then continue end
		if (screenName == "Toast" or screenName == "SkipPracticeButton") and name ~= "Grow" then
			continue
		end
		local frame = findFrame(screenName)
		if not frame then continue end
		if target[screenName] then
			if not frame.Visible then hasOpen = true end
			if uiAnimator and type(uiAnimator.Open) == "function" then
				uiAnimator.Open(frame)
			else
				frame.Visible = true
			end
		else
			if frame.Visible then hasClose = true end
			if uiAnimator and type(uiAnimator.Close) == "function" then
				uiAnimator.Close(frame, immediate == true)
			else
				frame.Visible = false
			end
		end
	end

	local skipButton = findFrame("SkipPracticeButton")
	if skipButton and name ~= "Reveal" then
		if uiAnimator and type(uiAnimator.Close) == "function" then
			uiAnimator.Close(skipButton, immediate == true)
		else
			skipButton.Visible = false
		end
	end
	screenState = name
	if hasOpen then playSound("Open") end
	if hasClose then playSound("Close") end
	return true
end

function UIController.HideAll(immediate: boolean?)
	if uiAnimator and type(uiAnimator.Close) == "function" then
		for _, screenName in ipairs(configuredScreenNames()) do
			if tutorialOwnedScreens[screenName] then continue end
			local frame = findFrame(screenName)
			if frame then uiAnimator.Close(frame, immediate == true) end
		end
	else
		for _, screenName in ipairs(configuredScreenNames()) do
			if tutorialOwnedScreens[screenName] then continue end
			local frame = findFrame(screenName)
			if frame then frame.Visible = false end
		end
	end
	screenState = "Lobby"
end

function UIController.Hide(name: string)
	if tutorialOwnedScreens[name] then return end
	if stateFrames[name] then
		if screenState == name then UIController.SetState("Lobby") end
		return
	end
	local frame = findFrame(name)
	if frame then
		local wasVisible = frame.Visible
		if uiAnimator and type(uiAnimator.Close) == "function" then
			uiAnimator.Close(frame)
		else
			frame.Visible = false
		end
		if wasVisible then playSound("Close") end
	end
	if screenState == name then screenState = "Lobby" end
end

function UIController.Show(name: string)
	if tutorialOwnedScreens[name] then return end
	if not gui then return end
	if stateFrames[name] then
		UIController.SetState(name)
		return
	end
	local frame = findFrame(name)
	if not frame then
		warn(string.format("%s: required UI screen %s was not found", Config.Game.DisplayName, name))
		return
	end
	local wasVisible = frame.Visible
	if name ~= "Toast" and name ~= "SkipPracticeButton" then
		for _, otherName in ipairs(configuredScreenNames()) do
			if tutorialOwnedScreens[otherName] then continue end
			if otherName ~= name and otherName ~= "Toast" and otherName ~= "SkipPracticeButton" then
				local other = findFrame(otherName)
				if other then
					if uiAnimator and type(uiAnimator.Close) == "function" then uiAnimator.Close(other) else other.Visible = false end
				end
			end
		end
		screenState = name
	end
	gui.Enabled = true
	if uiAnimator and type(uiAnimator.Open) == "function" then
		uiAnimator.Open(frame)
	else
		frame.Visible = true
	end
	if not wasVisible then playSound("Open") end
end

function UIController.OnRoundStart(_payload: any?)
	UIController.StopTimer()
	UIController.SetState("Intro")
end

function UIController.OnRuleOptions(_payload: any?)
	UIController.StopTimer()
	UIController.SetState("Rule")
end

function UIController.Toast(text: string)
	if type(text) ~= "string" then return end
	toastToken += 1
	local thisToken = toastToken
	local frame = findFrame("Toast")
	if not frame then
		local fallback = findNamed(gui, { "ToastLabel", "ToastText" })
		if fallback and fallback:IsA("GuiObject") then frame = fallback end
	end
	if not frame then
		warn(string.format("%s: Toast screen was not found", Config.Game.DisplayName))
		return
	end
	local textObject = if frame:IsA("TextLabel") or frame:IsA("TextButton") or frame:IsA("TextBox") then frame else findNamed(frame, { "ToastLabel", "ToastText", "MessageLabel" })
	if textObject and (textObject:IsA("TextLabel") or textObject:IsA("TextButton") or textObject:IsA("TextBox")) then
		textObject.Text = text
	end
	if uiAnimator and type(uiAnimator.Open) == "function" then
		uiAnimator.Open(frame)
	else
		frame.Visible = true
	end
	playSound("Notify")
	task.delay(Config.UI.Toast.Duration, function()
		if thisToken ~= toastToken or not frame.Parent then return end
		if uiAnimator and type(uiAnimator.Close) == "function" then
			uiAnimator.Close(frame)
		else
			frame.Visible = false
		end
	end)
end

function UIController.SetDependencies(_cardViewModule: any, soundControllerModule: any)
	soundController = soundControllerModule
end

function UIController.SetUIAnimator(animator: any)
	uiAnimator = animator
end

function UIController.RegisterPodiumCleanup(name: string, callback: () -> ())
	if type(name) == "string" and name ~= "" and type(callback) == "function" then
		podiumCleanupHandlers[name] = callback
	end
end

function UIController.Init(screenGui: ScreenGui)
	gui = screenGui
	gui.Enabled = true
	for _, object in ipairs(gui:GetDescendants()) do
		if object:IsA("TextLabel") and object.Name == "BrandLabel" then
			object.Text = Config.Game.DisplayName
		end
	end
	UIController.SetState("Lobby", true)
end

function UIController.OnMatchStarted(payload: {[string]: any})
	if type(payload) ~= "table" then return end
	localParticipantId = if type(payload.you) == "string" then payload.you else nil
	UIController.SetState("Intro")
	setText({ "MatchTitle", "ArenaLabel" }, string.format("%s — %s", Config.Game.DisplayName, tostring(payload.arenaName or "")))
	if UIController.IsTutorial() then
		setText({ "RoundLabel" }, Config.Tutorial.Text.RoundLabel)
		local timerLabel = findNamed(gui, { "TimerLabel", "MatchTimer", "CountdownLabel" })
		if timerLabel and timerLabel:IsA("GuiObject") then timerLabel.Visible = false end
		local practiceBanner = findNamed(gui, { "PracticeBanner" })
		if practiceBanner and practiceBanner:IsA("GuiObject") then practiceBanner.Visible = false end
	end
	playSound("Click")
end

function UIController.OnRoundReveal(payload: {[string]: any})
	if type(payload) ~= "table" then return end
	UIController.SetState("Reveal")
	if UIController.IsTutorial() then
		local timerLabel = findNamed(gui, { "TimerLabel", "MatchTimer", "CountdownLabel" })
		if timerLabel and timerLabel:IsA("GuiObject") then timerLabel.Visible = false end
		local skipPracticeButton = findFrame("SkipPracticeButton")
		if skipPracticeButton then skipPracticeButton.Visible = false end
		return
	end
	local skipPracticeButton = findFrame("SkipPracticeButton")
	if skipPracticeButton then
		if payload.isPractice == true and uiAnimator and type(uiAnimator.Open) == "function" then
			uiAnimator.Open(skipPracticeButton)
		elseif payload.isPractice ~= true and uiAnimator and type(uiAnimator.Close) == "function" then
			uiAnimator.Close(skipPracticeButton)
		end
	end
	if type(payload.endsAt) == "number" then
		local label = findNamed(gui, { "TimerLabel", "MatchTimer", "CountdownLabel" })
		if label and label:IsA("GuiObject") then label.Visible = true end
		UIController.StartTimer(label, payload.endsAt, { Pulse = false, countdownKey = "Reveal" })
	end
end

function UIController.OnScoreUpdate(payload: {[string]: any})
	if type(payload) ~= "table" or type(payload.standings) ~= "table" then return end
	for _, entry in ipairs(payload.standings) do
		if entry.id == localParticipantId then
			setText({ "TotalScoreLabel", "PlayerTotalScore" }, string.format("Total: %d", tonumber(entry.score) or 0))
			break
		end
	end
end

function UIController.OnPodiumShow(payload: {[string]: any})
	if type(payload) ~= "table" then return end
	UIController.StopTimer()
	for _, callback in pairs(podiumCleanupHandlers) do
		local ok, failure = pcall(callback)
		if not ok then warn(string.format("%s: podium cleanup failed: %s", Config.Game.DisplayName, tostring(failure))) end
	end
	UIController.SetState("Podium")
end

function UIController.OnMatchEnded(_payload: any?)
	UIController.StopTimer()
	toastToken += 1
	localParticipantId = nil
	if uiAnimator and type(uiAnimator.ClearAll) == "function" then uiAnimator.ClearAll() end
	UIController.HideAll(true)
end

function UIController.OnNotify(payload: {[string]: any})
	if type(payload) == "table" and type(payload.text) == "string" then UIController.Toast(payload.text) end
end

return UIController
