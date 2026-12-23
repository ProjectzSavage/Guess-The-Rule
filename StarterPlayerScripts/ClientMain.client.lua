local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(shared:WaitForChild("Config"))
local displayName = Config.Game.DisplayName
local controllersFolder = script.Parent:WaitForChild("Controllers")

local function loadController(moduleName: string): any?
	local moduleScript = controllersFolder:FindFirstChild(moduleName)
	if not moduleScript or not moduleScript:IsA("ModuleScript") then
		warn(string.format("%s: missing client controller %s", displayName, moduleName))
		return nil
	end
	local ok, result = pcall(require, moduleScript)
	if not ok then
		warn(string.format("%s: could not load %s: %s", displayName, moduleName, tostring(result)))
		return nil
	end
	if type(result) ~= "table" or type(result.Init) ~= "function" then
		warn(string.format("%s: %s must return a table with Init(gui)", displayName, moduleName))
		return nil
	end
	return result
end

local playerGui = player:WaitForChild("PlayerGui")
local gui = playerGui:WaitForChild("GuessTheRuleGui", 30)
if not gui or not gui:IsA("ScreenGui") then
	warn(string.format("%s: PlayerGui.GuessTheRuleGui was not found; client startup stopped", displayName))
	return
end
local matchHud = gui:FindFirstChild("MatchHUD")
local roundScreen = matchHud and matchHud:FindFirstChild("RoundScreen")
local focusLayer = roundScreen and roundScreen:FindFirstChild("FocusLayer")
local returnButton = (focusLayer and focusLayer:FindFirstChild("ReturnButton")) or (roundScreen and roundScreen:FindFirstChild("ReturnButton"))
if returnButton and returnButton:IsA("GuiButton") then
	returnButton:SetAttribute("UIAnimatorSkipBind", true)
	returnButton.Active = true
end

local controllers = {
	UIAnimator = loadController("UIAnimator"),
	UIController = loadController("UIController"),
	CardView = loadController("CardView"),
	CameraController = loadController("CameraController"),
	SoundController = loadController("SoundController"),
	MusicController = loadController("MusicController"),
	PadUI = loadController("PadUI"),
	RoundUI = loadController("RoundUI"),
	RevealUI = loadController("RevealUI"),
	ScoreboardUI = loadController("ScoreboardUI"),
	PodiumUI = loadController("PodiumUI"),
	TutorialController = loadController("TutorialController"),
}

local function initialize(name: string): boolean
	local controller = controllers[name]
	if not controller then return false end
	local ok, failure = pcall(controller.Init, gui)
	if not ok then
		warn(string.format("%s: %s.Init failed: %s", displayName, name, tostring(failure)))
		controllers[name] = nil
		return false
	end
	return true
end

local animatorReady = false
local initialAnimator = controllers.UIAnimator
if initialAnimator then
	local ok, failure = pcall(initialAnimator.Init, gui, Config)
	if ok then
		animatorReady = true
	else
		warn(string.format("%s: UIAnimator.Init failed: %s", displayName, tostring(failure)))
		controllers.UIAnimator = nil
	end
end
local UIAnimator = controllers.UIAnimator
local UIController = controllers.UIController
if UIController and UIAnimator and type(UIController.SetUIAnimator) == "function" then
	UIController.SetUIAnimator(UIAnimator)
end
if UIController and type(UIController.SetDependencies) == "function" then
	UIController.SetDependencies(controllers.CardView, controllers.SoundController)
end
initialize("UIController")
UIController = controllers.UIController

local SoundController = controllers.SoundController
if SoundController then
	local ok, failure = pcall(SoundController.Init, gui)
	if not ok then
		warn(string.format("%s: SoundController.Init failed: %s", displayName, tostring(failure)))
		controllers.SoundController = nil
		SoundController = nil
	end
end
local MusicController = controllers.MusicController
if MusicController then
	local ok, failure = pcall(MusicController.Init)
	if not ok then
		warn(string.format("%s: MusicController.Init failed: %s", displayName, tostring(failure)))
		controllers.MusicController = nil
	end
end
if UIAnimator and SoundController and type(UIAnimator.SetSoundController) == "function" then
	UIAnimator.SetSoundController(SoundController)
end
if animatorReady and UIAnimator and type(UIAnimator.AutoBind) == "function" then
	local ok, failure = pcall(UIAnimator.AutoBind, gui)
	if not ok then warn(string.format("%s: UIAnimator.AutoBind failed: %s", displayName, tostring(failure))) end
end

local CardView = controllers.CardView
if CardView and UIAnimator and type(CardView.SetUIAnimator) == "function" then
	CardView.SetUIAnimator(UIAnimator)
end
if CardView and SoundController and type(CardView.SetSoundController) == "function" then
	CardView.SetSoundController(SoundController)
end
local PadUI = controllers.PadUI
local RoundUI = controllers.RoundUI
local RevealUI = controllers.RevealUI
local ScoreboardUI = controllers.ScoreboardUI
local PodiumUI = controllers.PodiumUI
if CardView and RoundUI and type(CardView.SetRoundUI) == "function" then CardView.SetRoundUI(RoundUI) end
if PadUI and UIController and type(PadUI.SetUIController) == "function" then PadUI.SetUIController(UIController) end
if RoundUI and UIController and type(RoundUI.SetDependencies) == "function" then
	RoundUI.SetDependencies(CardView, UIController, SoundController)
end
if RevealUI and type(RevealUI.SetDependencies) == "function" then RevealUI.SetDependencies(UIController, SoundController) end
if PodiumUI and type(PodiumUI.SetDependencies) == "function" then PodiumUI.SetDependencies(UIController, SoundController) end

for _, name in ipairs({ "CardView", "CameraController", "PadUI", "RoundUI", "RevealUI", "ScoreboardUI", "PodiumUI" }) do
	initialize(name)
end

local subscriptions: {any} = {}
local function listen(remoteName: string, handler: (any, boolean) -> ())
	if not UIController or type(UIController.Listen) ~= "function" then return end
	local ok, subscription = pcall(UIController.Listen, remoteName, handler)
	if ok and subscription then
		table.insert(subscriptions, subscription)
	elseif not ok then
		warn(string.format("%s: could not listen to %s: %s", displayName, remoteName, tostring(subscription)))
	end
end

local function listenMethod(remoteName: string, controllerName: string, methodName: string)
	local controller = controllers[controllerName]
	local callback = controller and controller[methodName]
	if type(callback) == "function" then
		listen(remoteName, function(payload)
			callback(payload)
		end)
	end
end

listenMethod("MatchStarted", "UIController", "OnMatchStarted")
listenMethod("MatchStarted", "RoundUI", "OnMatchStarted")
listenMethod("MatchStarted", "PadUI", "OnMatchStarted")
listenMethod("MatchStarted", "RevealUI", "OnMatchStarted")
listenMethod("MatchStarted", "ScoreboardUI", "OnMatchStarted")
listenMethod("MatchStarted", "PodiumUI", "OnMatchStarted")
listenMethod("MatchStarted", "CameraController", "OnMatchStarted")
listenMethod("RoundStart", "RoundUI", "OnRoundStart")
listenMethod("RoundStart", "RevealUI", "OnRoundStart")
listenMethod("CardLockAck", "RoundUI", "OnCardLockAck")
listenMethod("RuleOptions", "RoundUI", "OnRuleOptions")
listenMethod("RuleLockAck", "RoundUI", "OnRuleLockAck")
listenMethod("PickProgress", "RoundUI", "OnPickProgress")
listenMethod("RoundReveal", "RoundUI", "OnRoundReveal")
listenMethod("RoundReveal", "UIController", "OnRoundReveal")
listenMethod("RoundReveal", "RevealUI", "OnRoundReveal")
listenMethod("ScoreUpdate", "UIController", "OnScoreUpdate")
listenMethod("ScoreUpdate", "ScoreboardUI", "OnScoreUpdate")
listenMethod("PodiumShow", "UIController", "OnPodiumShow")
listenMethod("PodiumShow", "PodiumUI", "OnPodiumShow")
listenMethod("MatchEnded", "UIController", "OnMatchEnded")
listenMethod("MatchEnded", "RoundUI", "OnMatchEnded")
listenMethod("MatchEnded", "PadUI", "OnMatchEnded")
listenMethod("MatchEnded", "RevealUI", "OnMatchEnded")
listenMethod("MatchEnded", "ScoreboardUI", "OnMatchEnded")
listenMethod("MatchEnded", "PodiumUI", "OnMatchEnded")
listenMethod("MatchEnded", "CameraController", "OnMatchEnded")
listenMethod("Notify", "UIController", "OnNotify")
listenMethod("PadStatus", "PadUI", "OnPadStatus")
listenMethod("BotSetup", "PadUI", "OnBotSetup")

if script.Destroying then
	script.Destroying:Connect(function()
		for _, subscription in ipairs(subscriptions) do
			if subscription and type(subscription.Disconnect) == "function" then subscription:Disconnect() end
		end
		table.clear(subscriptions)
	end)
end

local TutorialController = controllers.TutorialController
if TutorialController then
	if type(TutorialController.SetDependencies) == "function" then
		TutorialController.SetDependencies(UIController, UIAnimator, SoundController)
	end
	initialize("TutorialController")
	if controllers.TutorialController and type(TutorialController.Start) == "function" then
		local ok, failure = pcall(TutorialController.Start)
		if not ok then warn(string.format("%s: TutorialController.Start failed: %s", displayName, tostring(failure))) end
	end
end

print(string.format("%s client ready", displayName))
