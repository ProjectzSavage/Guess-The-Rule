--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local UIController = {}

local gui: ScreenGui? = nil
local soundController: any = nil
local screenState = "Lobby"
local timerToken = 0
local toastToken = 0
local toastTween: Tween? = nil
local localParticipantId: string? = nil

local stateFrames: {[string]: {string}} = {
	Lobby = {},
	Pad = { "PadHUD" },
	BotSetup = { "BotSetup" },
	Intro = { "MatchHUD", "RoundScreen" },
	Pick = { "MatchHUD", "RoundScreen" },
	Rule = { "MatchHUD", "RulePanel" },
	Reveal = { "MatchHUD", "RevealScreen" },
	Podium = { "PodiumScreen" },
}

local managedFrameNames: {[string]: boolean} = {}
for _, names in pairs(stateFrames) do
	for _, name in ipairs(names) do
		managedFrameNames[name] = true
	end
end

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

local function findFrame(name: string): GuiObject?
	local object = gui and gui:FindFirstChild(name, true)
	if object and object:IsA("GuiObject") then
		return object
	end
	return nil
end

local function hideEverything()
	if not gui then
		return
	end

	for _, child in ipairs(gui:GetChildren()) do
		if child:IsA("GuiObject") then
			child.Visible = false
		end
	end
	for frameName in pairs(managedFrameNames) do
		local frame = findFrame(frameName)
		if frame then
			frame.Visible = false
		end
	end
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

local function playSound(name: string)
	if soundController and type(soundController.Play) == "function" then
		soundController.Play(name)
	end
end

function UIController.SetState(name: string): boolean
	if not gui then
		return false
	end

	local frames = stateFrames[name]
	if not frames then
		warn(string.format("%s: unknown UI state %s", Config.Game.DisplayName, name))
		return false
	end

	hideEverything()
	gui.Enabled = true
	for _, frameName in ipairs(frames) do
		local frame = findFrame(frameName)
		if frame then
			frame.Visible = true
		else
			warn(string.format("%s: required UI frame %s is missing", Config.Game.DisplayName, frameName))
		end
	end
	screenState = name
	return true
end

function UIController.HideAll()
	UIController.SetState("Lobby")
end

function UIController.Hide(name: string)
	if stateFrames[name] then
		if screenState == name then
			UIController.SetState("Lobby")
		end
		return
	end

	local frame = findFrame(name)
	if frame then
		frame.Visible = false
	end
	if screenState == name then
		screenState = "Lobby"
	end
end

function UIController.Show(name: string)
	if not gui then
		return
	end

	-- Existing controllers pass logical state names. Route those to SetState;
	-- real frame names are handled separately and never turn Lobby into a screen.
	if stateFrames[name] then
		UIController.SetState(name)
		return
	end

	hideEverything()
	local frame = findFrame(name)
	if not frame then
		warn(string.format("%s: required UI frame %s is missing", Config.Game.DisplayName, name))
		return
	end
	frame.Visible = true
	gui.Enabled = true
	screenState = name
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

function UIController.SetDependencies(_cardViewModule: any, soundControllerModule: any)
	soundController = soundControllerModule
end

function UIController.Init(screenGui: ScreenGui)
	gui = screenGui
	gui.Enabled = true
	UIController.SetState("Lobby")
	setText({ "BrandLabel" }, Config.Game.DisplayName)
	for _, object in ipairs(allDescendants(gui)) do
		if object:IsA("TextLabel") and object.Name == "BrandLabel" then
			object.Text = Config.Game.DisplayName
		end
	end
end

function UIController.OnMatchStarted(payload: {[string]: any})
	if type(payload) ~= "table" then
		return
	end
	localParticipantId = if type(payload.you) == "string" then payload.you else nil
	UIController.SetState("Intro")
	setText({ "MatchTitle", "ArenaLabel" }, string.format("%s — %s", Config.Game.DisplayName, tostring(payload.arenaName or "")))
	playSound("Click")
end

function UIController.OnRoundReveal(payload: {[string]: any})
	if type(payload) ~= "table" then
		return
	end
	UIController.SetState("Reveal")
	if type(payload.endsAt) == "number" then
		UIController.StartTimer(payload.endsAt)
	end
end

function UIController.OnScoreUpdate(payload: {[string]: any})
	if type(payload) ~= "table" or type(payload.standings) ~= "table" then
		return
	end
	for _, entry in ipairs(payload.standings) do
		if entry.id == localParticipantId then
			setText({ "TotalScoreLabel", "PlayerTotalScore" }, string.format("Total: %d", tonumber(entry.score) or 0))
			break
		end
	end
end

function UIController.OnPodiumShow(payload: {[string]: any})
	if type(payload) == "table" then
		UIController.SetState("Podium")
	end
end

function UIController.OnMatchEnded(_payload: any?)
	timerToken += 1
	localParticipantId = nil
	UIController.SetState("Lobby")
end

function UIController.OnNotify(payload: {[string]: any})
	if type(payload) == "table" and type(payload.text) == "string" then
		UIController.Toast(payload.text)
	end
end

return UIController
