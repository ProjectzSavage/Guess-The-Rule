-- SCRIPT NAME: MatchService
-- SCRIPT TYPE: ModuleScript
-- EXACT LOCATION: ServerScriptService.Services.MatchService
--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Util = require(Shared:WaitForChild("Util"))
local ArenaService = require(script.Parent:WaitForChild("ArenaService"))
local BotService = require(script.Parent:WaitForChild("BotService"))
local ContentValidator = require(script.Parent:WaitForChild("ContentValidator"))
local Match = require(script.Parent:WaitForChild("Match"))
local PadService = require(script.Parent:WaitForChild("PadService"))
local PillarService = require(script.Parent:WaitForChild("PillarService"))

type ArenaData = {
	Model: Model,
	Name: string,
	Pillars: {BasePart},
	CameraPoint: BasePart,
	InUse: boolean,
}

local MatchService = {}
local displayName = Config.Game.DisplayName
local initialized = false
local seenPractice: {[number]: boolean} = {}
local activeByPlayer: {[Player]: any} = {}
local pendingByPlayer: {[Player]: any} = {}
local activeMatches: {[any]: boolean} = {}
local playersByMatch: {[any]: {Player}} = {}
local pendingExitConnections: {[Player]: RBXScriptConnection} = {}
local remoteConnections: {RBXScriptConnection} = {}
local playerRemovingConnection: RBXScriptConnection? = nil
local remotes: {[string]: RemoteEvent?} = {}
local lockCardLimiter = Util.RateLimiter(Config.Network.RemoteRateLimit)
local submitRuleLimiter = Util.RateLimiter(Config.Network.RemoteRateLimit)
local playAgainLimiter = Util.RateLimiter(Config.Network.RemoteRateLimit)
local skipPracticeLimiter = Util.RateLimiter(Config.Network.RemoteRateLimit)

local function warnMatch(message: string)
	warn(string.format("%s: %s", displayName, message))
end

local function notify(player: Player, message: string)
	local remote = remotes.Notify
	if remote and player.Parent == Players then
		remote:FireClient(player, {
			text = string.format("%s: %s", displayName, message),
		})
	end
end

local function notifyPlayers(players: {Player}, message: string)
	for _, player in ipairs(players) do
		notify(player, message)
	end
end

local function currentRequestPlayers(request: any): {Player}
	local result: {Player} = {}
	for _, player in ipairs(request.PlayerList) do
		if request.PlayerSet[player] == true and player.Parent == Players then
			table.insert(result, player)
		end
	end
	return result
end

local function clearPendingRequest(request: any)
	for _, player in ipairs(request.PlayerList) do
		if pendingByPlayer[player] == request then
			pendingByPlayer[player] = nil
		end
	end
end

local function getExitCFrame(): CFrame?
	local ok, result = pcall(ArenaService.GetExitCFrame)
	if ok and typeof(result) == "CFrame" then
		return result
	end
	warnMatch(string.format("could not get ExitPoint CFrame: %s", tostring(result)))
	return nil
end

local function clearPendingExit(player: Player)
	local connection = pendingExitConnections[player]
	if connection then
		connection:Disconnect()
		pendingExitConnections[player] = nil
	end
end

local function teleportPlayer(player: Player, target: CFrame)
	clearPendingExit(player)
	local function move(character: Model)
		clearPendingExit(player)
		if player.Parent == Players and player:GetAttribute("InMatch") ~= true then
			character:PivotTo(target)
		end
	end

	local character = player.Character
	if character then
		move(character)
	else
		pendingExitConnections[player] = player.CharacterAdded:Connect(move)
	end
end

local function sendMatchEnded(players: {Player})
	local remote = remotes.MatchEnded
	if not remote then
		return
	end
	for _, player in ipairs(players) do
		if player.Parent == Players then
			remote:FireClient(player, {})
		end
	end
end

local function cleanupMatch(match: any?, arena: any, players: {Player})
	if match then
		local bots = match.Bots or {}
		local allParticipants = match.AllParticipants or {}
		local destroyOk, destroyError = pcall(BotService.Destroy, bots)
		if not destroyOk then
			warnMatch(string.format("bot cleanup failed: %s", tostring(destroyError)))
		end
		if arena then
			local pillarOk, pillarError = pcall(PillarService.Cleanup, arena, allParticipants)
			if not pillarOk then
				warnMatch(string.format("pillar cleanup failed: %s", tostring(pillarError)))
			end
		end
	end

	if arena then
		local releaseOk, releaseError = pcall(ArenaService.Release, arena)
		if not releaseOk then
			warnMatch(string.format("arena release failed: %s", tostring(releaseError)))
		end
	end
	PadService.ReleasePlayers(players)
	for _, player in ipairs(players) do
		if activeByPlayer[player] == match then
			activeByPlayer[player] = nil
		end
	end
	if match then
		activeMatches[match] = nil
		playersByMatch[match] = nil
	end
end

local function finishMatch(request: any, arena: any, match: any?, choices: any, runFailure: any?)
	local players = currentRequestPlayers(request)
	if match then
		players = request.OriginalPlayers
	end
	cleanupMatch(match, arena, players)
	sendMatchEnded(players)

	if runFailure then
		notifyPlayers(players, "The match stopped because of a server error. Returning to intermission.")
	end

	local againPvP: {Player} = {}
	for _, player in ipairs(players) do
		if player.Parent == Players then
			local choice = if type(choices) == "table" then choices[player] else nil
			if choice == "Again" and request.Mode == "Bots" then
				PadService.ReturnToPad({ player }, "Bots", PadService.botCountByPlayer[player])
			elseif choice == "Again" and request.Mode == "PvP" then
				table.insert(againPvP, player)
			else
				local exitCFrame = getExitCFrame()
				if exitCFrame then
					teleportPlayer(player, exitCFrame)
				end
			end
		end
	end
	if #againPvP > 0 then
		PadService.ReturnToPad(againPvP, "PvP")
	end
	request.Finished = true
end

local function runRequestCore(request: any)
	local startedAt = os.clock()
	local arena: ArenaData? = nil
	local players: {Player} = {}
	while os.clock() - startedAt <= Config.Timing.ArenaAcquireTimeout do
		players = currentRequestPlayers(request)
		if #players == 0 then
			break
		end
		arena = ArenaService.Acquire()
		if arena then
			break
		end
		notifyPlayers(players, "Waiting for a free arena. The match will retry shortly.")
		local remaining = Config.Timing.ArenaAcquireTimeout - (os.clock() - startedAt)
		if remaining <= 0 then
			break
		end
		task.wait(math.min(Config.Timing.ArenaRetryInterval, remaining))
	end
	clearPendingRequest(request)

	players = currentRequestPlayers(request)
	if #players == 0 then
		if arena then
			ArenaService.Release(arena)
		end
		request.Finished = true
		return
	end
	if not arena then
		PadService.ReleasePlayers(players)
		notifyPlayers(players, "No arena became available. Returning to intermission.")
		local exitCFrame = getExitCFrame()
		if exitCFrame then
			for _, player in ipairs(players) do
				teleportPlayer(player, exitCFrame)
			end
		end
		request.Finished = true
		return
	end

	request.AcquiredArena = arena
	if request.Mode == "PvP" and #players < Config.Pads.PvP.Min then
		ArenaService.Release(arena)
		request.AcquiredArena = nil
		PadService.ReleasePlayers(players)
		notifyPlayers(players, "There are no longer enough players to start this match.")
		request.Finished = true
		return
	end

	local matchConfig = {
		mode = request.Mode,
		players = players,
		botCount = request.BotCount,
		arena = arena,
		runPractice = MatchService.NeedsPractice(players),
		isPracticeSeen = function(userId: number): boolean
			return seenPractice[userId] == true
		end,
		markPracticeSeen = MatchService.MarkPracticeSeen,
	}
	local createOk, match = pcall(Match.new, matchConfig)
	if not createOk then
		ArenaService.Release(arena)
		request.AcquiredArena = nil
		PadService.ReleasePlayers(players)
		notifyPlayers(players, "The match could not be prepared. Returning to intermission.")
		local exitCFrame = getExitCFrame()
		if exitCFrame then
			for _, player in ipairs(players) do
				teleportPlayer(player, exitCFrame)
			end
		end
		warnMatch(string.format("match construction failed: %s", tostring(match)))
		request.Finished = true
		return
	end

	request.OriginalPlayers = players
	request.ActiveMatch = match
	activeMatches[match] = true
	playersByMatch[match] = players
	for _, player in ipairs(players) do
		pendingByPlayer[player] = nil
		activeByPlayer[player] = match
		player:SetAttribute("InMatch", true)
	end

	local runOk, choices = pcall(function()
		return match:Run()
	end)
	local failure = if runOk then nil else choices
	if not runOk then
		if match.Abort then
			pcall(function()
				match:Abort(tostring(failure))
			end)
		end
		warnMatch(string.format("match run failed: %s", tostring(failure)))
		choices = nil
	end
	finishMatch(request, arena, match, choices, failure)
	request.ActiveMatch = nil
	request.AcquiredArena = nil
end

local function runRequest(request: any)
	local ok, failure = pcall(runRequestCore, request)
	if ok or request.Finished then
		return
	end

	clearPendingRequest(request)
	local players = request.OriginalPlayers or currentRequestPlayers(request)
	local match = request.ActiveMatch
	local arena = request.AcquiredArena
	if match and match.Abort then
		pcall(function()
			match:Abort(tostring(failure))
		end)
	end
	cleanupMatch(match, arena, players)
	if match then
		sendMatchEnded(players)
	end
	notifyPlayers(players, "A server error interrupted the match. Returning to intermission.")
	local exitCFrame = getExitCFrame()
	if exitCFrame then
		for _, player in ipairs(players) do
			teleportPlayer(player, exitCFrame)
		end
	end
	request.Finished = true
	warnMatch(string.format("match request failed unexpectedly: %s", tostring(failure)))
end

local function sendInvalidAck(remoteName: string, player: Player)
	local remote = remotes[remoteName]
	if remote and player.Parent == Players then
		remote:FireClient(player, { ok = false })
	end
end

local function routeToMatch(player: Player, methodName: string, value: any)
	local match = activeByPlayer[player]
	if not match then
		return
	end
	local ok, failure = pcall(function()
		if methodName == "LockCard" then
			match:HandleLockCard(player, value)
		elseif methodName == "SubmitRule" then
			match:HandleSubmitRule(player, value)
		elseif methodName == "PlayAgainChoice" then
			match:HandlePlayAgain(player, value)
		elseif methodName == "SkipPractice" then
			match:HandleSkipPractice(player)
		end
	end)
	if not ok then
		warnMatch(string.format("could not route %s from %s: %s", methodName, player.Name, tostring(failure)))
	end
end

local function onLockCard(player: Player, payload: any)
	if not lockCardLimiter:Allow(player) then
		return
	end
	if type(payload) ~= "table" or type(payload.cardId) ~= "string" then
		sendInvalidAck("CardLockAck", player)
		return
	end
	routeToMatch(player, "LockCard", payload.cardId)
end

local function onSubmitRule(player: Player, payload: any)
	if not submitRuleLimiter:Allow(player) then
		return
	end
	if type(payload) ~= "table" or type(payload.optionId) ~= "string" then
		sendInvalidAck("RuleLockAck", player)
		return
	end
	routeToMatch(player, "SubmitRule", payload.optionId)
end

local function onPlayAgainChoice(player: Player, payload: any)
	if not playAgainLimiter:Allow(player) then
		return
	end
	if type(payload) ~= "table" or (payload.choice ~= "Again" and payload.choice ~= "Leave") then
		return
	end
	routeToMatch(player, "PlayAgainChoice", payload.choice)
end

local function onSkipPractice(player: Player, ...: any)
	if not skipPracticeLimiter:Allow(player) then
		return
	end
	if select("#", ...) ~= 0 then
		return
	end
	routeToMatch(player, "SkipPractice", nil)
end

local function handlePlayerRemoving(player: Player)
	clearPendingExit(player)
	local request = pendingByPlayer[player]
	if request then
		request.PlayerSet[player] = nil
		pendingByPlayer[player] = nil
	end

	local match = activeByPlayer[player]
	if match then
		activeByPlayer[player] = nil
		local ok, failure = pcall(function()
			match:RemovePlayer(player)
		end)
		if not ok then
			warnMatch(string.format("failed to remove %s from a match: %s", player.Name, tostring(failure)))
		end
	end

	lockCardLimiter:Clear(player)
	submitRuleLimiter:Clear(player)
	playAgainLimiter:Clear(player)
	skipPracticeLimiter:Clear(player)
end

function MatchService.NeedsPractice(players: {Player}): boolean
	for _, player in ipairs(players) do
		if player.Parent == Players and seenPractice[player.UserId] ~= true then
			return true
		end
	end
	return false
end

function MatchService.MarkPracticeSeen(userId: number)
	if type(userId) == "number" and userId > 0 and userId % 1 == 0 then
		seenPractice[userId] = true
	end
end

function MatchService.StartMatch(mode: string, players: {Player}, botCount: number?)
	if mode ~= "PvP" and mode ~= "Bots" then
		notifyPlayers(players, "The selected match mode is invalid.")
		PadService.ReleasePlayers(players)
		return
	end

	local uniquePlayers: {Player} = {}
	local seen: {[Player]: boolean} = {}
	for _, player in ipairs(players) do
		if player.Parent == Players
			and not seen[player]
			and activeByPlayer[player] == nil
			and pendingByPlayer[player] == nil
		then
			seen[player] = true
			table.insert(uniquePlayers, player)
		end
	end

	if mode == "PvP" and (#uniquePlayers < Config.Pads.PvP.Min or #uniquePlayers > Config.Pads.PvP.Max) then
		notifyPlayers(uniquePlayers, "The player count is no longer valid for a PvP match.")
		PadService.ReleasePlayers(uniquePlayers)
		return
	end
	if mode == "Bots" then
		local selectedBotCount = botCount or Config.Bots.DefaultBots
		if #uniquePlayers ~= 1 or type(selectedBotCount) ~= "number"
			or selectedBotCount % 1 ~= 0
			or selectedBotCount < Config.Bots.MinBots
			or selectedBotCount > Config.Bots.MaxBots
		then
			notifyPlayers(uniquePlayers, "The bot match settings are invalid.")
			PadService.ReleasePlayers(uniquePlayers)
			return
		end
		botCount = selectedBotCount
	end
	if #uniquePlayers == 0 then
		return
	end

	local request: any = {
		Mode = mode,
		BotCount = botCount,
		PlayerList = uniquePlayers,
		PlayerSet = {},
		OriginalPlayers = uniquePlayers,
	}
	for _, player in ipairs(uniquePlayers) do
		request.PlayerSet[player] = true
		pendingByPlayer[player] = request
		player:SetAttribute("InMatch", true)
	end

	task.spawn(runRequest, request)
end

function MatchService.Init()
	if initialized then
		return
	end
	initialized = true

	Remotes.Init()
	remotes.Notify = Remotes.Get("Notify")
	remotes.MatchEnded = Remotes.Get("MatchEnded")
	remotes.CardLockAck = Remotes.Get("CardLockAck")
	remotes.RuleLockAck = Remotes.Get("RuleLockAck")

	ContentValidator.Run()
	ArenaService.Init()
	PadService.SetMatchStarter(function(mode: string, players: {Player}, botCount: number?)
		MatchService.StartMatch(mode, players, botCount)
	end)
	PadService.Init()

	local lockRemote = Remotes.Get("LockCard")
	local ruleRemote = Remotes.Get("SubmitRule")
	local playAgainRemote = Remotes.Get("PlayAgainChoice")
	local skipRemote = Remotes.Get("SkipPractice")
	if lockRemote then
		table.insert(remoteConnections, lockRemote.OnServerEvent:Connect(onLockCard))
	end
	if ruleRemote then
		table.insert(remoteConnections, ruleRemote.OnServerEvent:Connect(onSubmitRule))
	end
	if playAgainRemote then
		table.insert(remoteConnections, playAgainRemote.OnServerEvent:Connect(onPlayAgainChoice))
	end
	if skipRemote then
		table.insert(remoteConnections, skipRemote.OnServerEvent:Connect(onSkipPractice))
	end

	playerRemovingConnection = Players.PlayerRemoving:Connect(handlePlayerRemoving)
end

return MatchService
