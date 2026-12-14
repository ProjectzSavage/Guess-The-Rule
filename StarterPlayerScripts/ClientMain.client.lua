-- SCRIPT NAME: ClientMain
-- SCRIPT TYPE: LocalScript
-- EXACT LOCATION: StarterPlayer.StarterPlayerScripts.ClientMain

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(shared:WaitForChild("Config"))
local Remotes = require(shared:WaitForChild("Remotes"))
local displayName = Config.Game.DisplayName
local controllersFolder = script.Parent:WaitForChild("Controllers")

local function loadController(moduleName)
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

local CardView = loadController("CardView")
local CameraController = loadController("CameraController")
local SoundController = loadController("SoundController")
local UIController = loadController("UIController")
local PadUI = loadController("PadUI")
local RoundUI = loadController("RoundUI")
local RevealUI = loadController("RevealUI")
local ScoreboardUI = loadController("ScoreboardUI")
local PodiumUI = loadController("PodiumUI")
local controllers = {
	CardView = CardView,
	CameraController = CameraController,
	SoundController = SoundController,
	UIController = UIController,
	PadUI = PadUI,
	RoundUI = RoundUI,
	RevealUI = RevealUI,
	ScoreboardUI = ScoreboardUI,
	PodiumUI = PodiumUI,
}

for name, controller in pairs(controllers) do
	if controller then
		local ok, failure = pcall(controller.Init, gui)
		if not ok then
			warn(string.format("%s: %s.Init failed: %s", displayName, name, tostring(failure)))
			controllers[name] = nil
		end
	end
end

if UIController and controllers.UIController then
	if type(UIController.SetDependencies) == "function" then
		UIController.SetDependencies(controllers.CardView, controllers.SoundController)
	end
end
if PadUI and controllers.PadUI then
	if type(PadUI.SetUIController) == "function" then
		PadUI.SetUIController(controllers.UIController)
	end
end
if RoundUI and controllers.RoundUI then
	if type(RoundUI.SetDependencies) == "function" then
		RoundUI.SetDependencies(controllers.CardView, controllers.UIController)
	end
end
if RevealUI and controllers.RevealUI and type(RevealUI.SetDependencies) == "function" then
	RevealUI.SetDependencies(controllers.UIController, controllers.SoundController)
end
if PodiumUI and controllers.PodiumUI and type(PodiumUI.SetDependencies) == "function" then
	PodiumUI.SetDependencies(controllers.UIController, controllers.SoundController)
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

local remotes = {}
for _, remoteName in ipairs(remoteNames) do
	local ok, remote = pcall(Remotes.Get, remoteName)
	if ok and remote then
		remotes[remoteName] = remote
	else
		warn(string.format("%s: remote %s is unavailable: %s", displayName, remoteName, tostring(remote)))
	end
end

if PadUI and controllers.PadUI and type(PadUI.SetRemotes) == "function" then
	PadUI.SetRemotes(remotes)
end
if RoundUI and controllers.RoundUI and type(RoundUI.SetRemotes) == "function" then
	RoundUI.SetRemotes(remotes)
end
if RevealUI and controllers.RevealUI and type(RevealUI.SetRemotes) == "function" then
	RevealUI.SetRemotes(remotes)
end
if PodiumUI and controllers.PodiumUI and type(PodiumUI.SetRemotes) == "function" then
	PodiumUI.SetRemotes(remotes)
end

local function route(remoteName, callback)
	local remote = remotes[remoteName]
	if not remote then
		return
	end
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
		if RoundUI and controllers.RoundUI then
			RoundUI.OnMatchStarted(payload)
		end
		if PadUI and controllers.PadUI then
			PadUI.OnMatchStarted(payload)
		end
		if RevealUI and controllers.RevealUI then
			RevealUI.OnMatchStarted(payload)
		end
		if ScoreboardUI and controllers.ScoreboardUI then
			ScoreboardUI.OnMatchStarted(payload)
		end
		if PodiumUI and controllers.PodiumUI then
			PodiumUI.OnMatchStarted(payload)
		end
		if CameraController and controllers.CameraController then
			CameraController.OnMatchStarted(payload)
		end
	end)
	route("RoundStart", function(payload)
		if RoundUI and controllers.RoundUI then
			RoundUI.OnRoundStart(payload)
		end
		if RevealUI and controllers.RevealUI then
			RevealUI.OnRoundStart(payload)
		end
	end)
	if RoundUI and controllers.RoundUI then
		route("CardLockAck", RoundUI.OnCardLockAck)
		route("RuleOptions", RoundUI.OnRuleOptions)
		route("RuleLockAck", RoundUI.OnRuleLockAck)
		route("PickProgress", RoundUI.OnPickProgress)
	end
	route("RoundReveal", function(payload)
		if RoundUI and controllers.RoundUI then
			RoundUI.OnRoundReveal(payload)
		end
		UIController.OnRoundReveal(payload)
		if RevealUI and controllers.RevealUI then
			RevealUI.OnRoundReveal(payload)
		end
	end)
	route("ScoreUpdate", function(payload)
		UIController.OnScoreUpdate(payload)
		if ScoreboardUI and controllers.ScoreboardUI then
			ScoreboardUI.OnScoreUpdate(payload)
		end
	end)
	route("PodiumShow", function(payload)
		UIController.OnPodiumShow(payload)
		if PodiumUI and controllers.PodiumUI then
			PodiumUI.OnPodiumShow(payload)
		end
	end)
	route("MatchEnded", function(payload)
		UIController.OnMatchEnded(payload)
		if RoundUI and controllers.RoundUI then
			RoundUI.OnMatchEnded(payload)
		end
		if PadUI and controllers.PadUI then
			PadUI.OnMatchEnded(payload)
		end
		if RevealUI and controllers.RevealUI then
			RevealUI.OnMatchEnded(payload)
		end
		if ScoreboardUI and controllers.ScoreboardUI then
			ScoreboardUI.OnMatchEnded(payload)
		end
		if PodiumUI and controllers.PodiumUI then
			PodiumUI.OnMatchEnded(payload)
		end
		if CameraController and controllers.CameraController then
			CameraController.OnMatchEnded(payload)
		end
	end)
	route("Notify", UIController.OnNotify)
end


if PadUI and controllers.PadUI then
	route("PadStatus", PadUI.OnPadStatus)
	route("BotSetup", PadUI.OnBotSetup)
end

print(string.format("%s client ready", displayName))
