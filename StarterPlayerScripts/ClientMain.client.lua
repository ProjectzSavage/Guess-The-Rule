local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(shared:WaitForChild("Config"))
local Remotes = require(shared:WaitForChild("Remotes"))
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

local gui = player:WaitForChild("PlayerGui"):WaitForChild("GuessTheRuleGui", 30)
if not gui or not gui:IsA("ScreenGui") then
	warn(string.format("%s: PlayerGui.GuessTheRuleGui was not found; client startup stopped", displayName))
	return
end

local UIAnimator = loadController("UIAnimator")
local UIController = loadController("UIController")
local CardView = loadController("CardView")
local CameraController = loadController("CameraController")
local SoundController = loadController("SoundController")
local PadUI = loadController("PadUI")
local RoundUI = loadController("RoundUI")
local RevealUI = loadController("RevealUI")
local ScoreboardUI = loadController("ScoreboardUI")
local PodiumUI = loadController("PodiumUI")

local animatorReady = false
if UIAnimator then
	local ok, failure = pcall(UIAnimator.Init, gui, Config)
	if ok then
		animatorReady = true
	else
		warn(string.format("%s: UIAnimator.Init failed: %s", displayName, tostring(failure)))
		UIAnimator = nil
	end
end
if SoundController then
	local ok, failure = pcall(SoundController.Init, gui)
	if not ok then
		warn(string.format("%s: SoundController.Init failed: %s", displayName, tostring(failure)))
		SoundController = nil
	end
end
if UIAnimator and SoundController and type(UIAnimator.SetSoundController) == "function" then
	UIAnimator.SetSoundController(SoundController)
end
if animatorReady and UIAnimator and type(UIAnimator.AutoBind) == "function" then
	UIAnimator.AutoBind(gui)
end

if UIController and UIAnimator and type(UIController.SetUIAnimator) == "function" then
	UIController.SetUIAnimator(UIAnimator)
end
if UIController and SoundController and type(UIController.SetDependencies) == "function" then
	UIController.SetDependencies(CardView, SoundController)
end
if CardView and UIAnimator and type(CardView.SetUIAnimator) == "function" then
	CardView.SetUIAnimator(UIAnimator)
end
if PadUI and UIController and type(PadUI.SetUIController) == "function" then
	PadUI.SetUIController(UIController)
end
if RoundUI and UIController and type(RoundUI.SetDependencies) == "function" then
	RoundUI.SetDependencies(CardView, UIController, SoundController)
end
if RevealUI and type(RevealUI.SetDependencies) == "function" then
	RevealUI.SetDependencies(UIController, SoundController)
end
if PodiumUI and type(PodiumUI.SetDependencies) == "function" then
	PodiumUI.SetDependencies(UIController, SoundController)
end

local controllers = {
	UIController = UIController,
	CardView = CardView,
	CameraController = CameraController,
	SoundController = SoundController,
	PadUI = PadUI,
	RoundUI = RoundUI,
	RevealUI = RevealUI,
	ScoreboardUI = ScoreboardUI,
	PodiumUI = PodiumUI,
}
for _, name in ipairs({ "PadUI", "RoundUI", "RevealUI", "ScoreboardUI", "PodiumUI" }) do
	local controller = controllers[name]
	if controller and UIAnimator and type(controller.SetUIAnimator) == "function" then
		controller.SetUIAnimator(UIAnimator)
	end
end

local initOrder = {
	"CardView",
	"CameraController",
	"PadUI",
	"RoundUI",
	"RevealUI",
	"ScoreboardUI",
	"PodiumUI",
	"UIController",
}
for _, name in ipairs(initOrder) do
	local controller = controllers[name]
	if controller then
		local ok, failure = pcall(controller.Init, gui)
		if not ok then
			warn(string.format("%s: %s.Init failed: %s", displayName, name, tostring(failure)))
			controllers[name] = nil
		end
	end
end

local remoteNames = {
	"PadStatus",
	"BotSetup",
	"MatchStarted",
	"RoundStart",
	"CardLockAck",
	"RuleOptions",
	"RuleLockAck",
	"PickProgress",
	"RoundReveal",
	"ScoreUpdate",
	"PodiumShow",
	"MatchEnded",
	"Notify",
	"StartBotMatch",
	"LeavePad",
	"LockCard",
	"SubmitRule",
	"PlayAgainChoice",
	"SkipPractice",
}
local remotes: {[string]: RemoteEvent} = {}
for _, remoteName in ipairs(remoteNames) do
	local ok, remote = pcall(Remotes.Get, remoteName)
	if ok and remote then
		remotes[remoteName] = remote
	else
		warn(string.format("%s: remote %s is unavailable: %s", displayName, remoteName, tostring(remote)))
	end
end

for _, name in ipairs({ "PadUI", "RoundUI", "RevealUI", "PodiumUI" }) do
	local controller = controllers[name]
	if controller and type(controller.SetRemotes) == "function" then controller.SetRemotes(remotes) end
end

local function route(remoteName: string, callback: (any) -> ())
	local remote = remotes[remoteName]
	if not remote then return end
	remote.OnClientEvent:Connect(function(payload)
		local ok, failure = pcall(callback, payload)
		if not ok then
			warn(string.format("%s: handling %s failed: %s", displayName, remoteName, tostring(failure)))
		end
	end)
end

if UIController and controllers.UIController then
	route("MatchStarted", function(payload)
		UIController.OnMatchStarted(payload)
		if controllers.RoundUI then controllers.RoundUI.OnMatchStarted(payload) end
		if controllers.PadUI then controllers.PadUI.OnMatchStarted(payload) end
		if controllers.RevealUI then controllers.RevealUI.OnMatchStarted(payload) end
		if controllers.ScoreboardUI then controllers.ScoreboardUI.OnMatchStarted(payload) end
		if controllers.PodiumUI then controllers.PodiumUI.OnMatchStarted(payload) end
		if controllers.CameraController then controllers.CameraController.OnMatchStarted(payload) end
	end)
	route("RoundStart", function(payload)
		if controllers.RoundUI then controllers.RoundUI.OnRoundStart(payload) end
		if controllers.RevealUI then controllers.RevealUI.OnRoundStart(payload) end
	end)
	if controllers.RoundUI then
		route("CardLockAck", controllers.RoundUI.OnCardLockAck)
		route("RuleOptions", controllers.RoundUI.OnRuleOptions)
		route("RuleLockAck", controllers.RoundUI.OnRuleLockAck)
		route("PickProgress", controllers.RoundUI.OnPickProgress)
	end
	route("RoundReveal", function(payload)
		if controllers.RoundUI then controllers.RoundUI.OnRoundReveal(payload) end
		UIController.OnRoundReveal(payload)
		if controllers.RevealUI then controllers.RevealUI.OnRoundReveal(payload) end
	end)
	route("ScoreUpdate", function(payload)
		UIController.OnScoreUpdate(payload)
		if controllers.ScoreboardUI then controllers.ScoreboardUI.OnScoreUpdate(payload) end
	end)
	route("PodiumShow", function(payload)
		UIController.OnPodiumShow(payload)
		if controllers.PodiumUI then controllers.PodiumUI.OnPodiumShow(payload) end
	end)
	route("MatchEnded", function(payload)
		UIController.OnMatchEnded(payload)
		if controllers.RoundUI then controllers.RoundUI.OnMatchEnded(payload) end
		if controllers.PadUI then controllers.PadUI.OnMatchEnded(payload) end
		if controllers.RevealUI then controllers.RevealUI.OnMatchEnded(payload) end
		if controllers.ScoreboardUI then controllers.ScoreboardUI.OnMatchEnded(payload) end
		if controllers.PodiumUI then controllers.PodiumUI.OnMatchEnded(payload) end
		if controllers.CameraController then controllers.CameraController.OnMatchEnded(payload) end
	end)
	route("Notify", UIController.OnNotify)
end

if controllers.PadUI then
	route("PadStatus", controllers.PadUI.OnPadStatus)
	route("BotSetup", controllers.PadUI.OnBotSetup)
end

print(string.format("%s client ready", displayName))
