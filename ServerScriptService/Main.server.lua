local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local displayName = Config.Game.DisplayName

local function warnFailure(label, failure)
	warn(string.format("%s: %s failed: %s", displayName, label, tostring(failure)))
end

local function safeRequire(parent, moduleName)
	local moduleScript = parent:FindFirstChild(moduleName)
	if not moduleScript or moduleScript.ClassName ~= "ModuleScript" then
		warnFailure(string.format("loading %s", moduleName), "ModuleScript not found")
		return nil
	end

	local ok, result = pcall(require, moduleScript)
	if not ok then
		warnFailure(string.format("loading %s", moduleName), result)
		return nil
	end
	return result
end

local function safeInit(label, callback)
	if type(callback) ~= "function" then
		warnFailure(label, "initializer is unavailable")
		return false
	end
	local ok, failure = pcall(callback)
	if not ok then
		warnFailure(label, failure)
		return false
	end
	return true
end

local function isBasePart(instance)
	return instance:IsA("BasePart")
end

local function getExitCFrame()
	local intermission = Workspace:FindFirstChild("Intermission")
	local exitPoint = if intermission then intermission:FindFirstChild("ExitPoint") else nil
	if exitPoint and isBasePart(exitPoint) then
		return exitPoint.CFrame
	end
	return nil
end

local warnedMissingExit = false
local function placeAtLobby(player, character)
	if player:GetAttribute("InMatch") == true then
		return
	end
	local target = getExitCFrame()
	if target then
		character:PivotTo(target)
	elseif not warnedMissingExit then
		warnedMissingExit = true
		warn(string.format("%s: Workspace.Intermission.ExitPoint is missing; players will use the default spawn", displayName))
	end
end

Players.CharacterAutoLoads = true
local handledPlayers = {}
local characterConnections = {}
local function handlePlayerAdded(player)
	if handledPlayers[player] then
		return
	end
	handledPlayers[player] = true
	player:SetAttribute("InMatch", false)
	characterConnections[player] = player.CharacterAdded:Connect(function(character)
		placeAtLobby(player, character)
	end)
	if player.Character then
		placeAtLobby(player, player.Character)
	end
end

Players.PlayerAdded:Connect(handlePlayerAdded)
Players.PlayerRemoving:Connect(function(player)
	local connection = characterConnections[player]
	if connection then
		connection:Disconnect()
	end
	characterConnections[player] = nil
	handledPlayers[player] = nil
end)
for _, player in ipairs(Players:GetPlayers()) do
	handlePlayerAdded(player)
end

local servicesFolder = ServerScriptService:WaitForChild("Services")
local Remotes = safeRequire(Shared, "Remotes")
local ContentValidator = safeRequire(servicesFolder, "ContentValidator")
local ArenaService = safeRequire(servicesFolder, "ArenaService")
local PillarService = safeRequire(servicesFolder, "PillarService")
local MatchService = safeRequire(servicesFolder, "MatchService")
local PadService = safeRequire(servicesFolder, "PadService")
local Cards = safeRequire(ServerStorage:WaitForChild("Content"), "Cards")
local Rules = safeRequire(ServerStorage:WaitForChild("Content"), "Rules")

if Remotes then
	safeInit("Remotes.Init", Remotes.Init)
end

if ContentValidator then
	local ok, failure = pcall(ContentValidator.Run)
	if not ok then
		warn(string.format(
			"!!!!!!!! %s CONTENT VALIDATION ASSERT FAILED; SERVER WILL CONTINUE: %s !!!!!!!!",
			displayName,
			tostring(failure)
		))
	end
else
	warn(string.format("!!!!!!!! %s CONTENT VALIDATOR COULD NOT BE LOADED; SERVER WILL CONTINUE !!!!!!!!", displayName))
end

if ArenaService then
	safeInit("ArenaService.Init", ArenaService.Init)
end

if MatchService then
	safeInit("MatchService.Init", MatchService.Init)
end

if PadService then
	safeInit("PadService.Init", PadService.Init)
end

local function getArenaCounts()
	local arenasFolder = Workspace:FindFirstChild("Arenas")
	if not arenasFolder then
		return 0, 0
	end
	local total = 0
	local valid = 0
	for _, arena in ipairs(arenasFolder:GetChildren()) do
		if arena.ClassName == "Model" then
			total += 1
			local pillarsFolder = arena:FindFirstChild("Pillars")
			local hasPillars = pillarsFolder ~= nil and pillarsFolder.ClassName == "Folder"
			if hasPillars then
				for index = 1, 8 do
					local pillar = pillarsFolder:FindFirstChild(string.format("Pillar_%d", index))
					if not pillar or not isBasePart(pillar) then
						hasPillars = false
						break
					end
				end
			end
			local cameraPoint = arena:FindFirstChild("CameraPoint")
			if hasPillars and cameraPoint and isBasePart(cameraPoint) then
				valid += 1
			end
		end
	end
	return total, valid
end

local function getPadCounts()
	local intermission = Workspace:FindFirstChild("Intermission")
	local padsFolder = if intermission then intermission:FindFirstChild("Pads") else nil
	local pvpCount = 0
	local botsCount = 0
	if not padsFolder then
		return pvpCount, botsCount
	end
	for _, pad in ipairs(padsFolder:GetChildren()) do
		if pad.ClassName == "Part" then
			local mode = pad:GetAttribute("Mode")
			if mode == "PvP" then
				pvpCount += 1
			elseif mode == "Bots" then
				botsCount += 1
			end
		end
	end
	return pvpCount, botsCount
end

local function getRemoteCount()
	local remoteFolder = ReplicatedStorage:FindFirstChild(Config.RemoteFolderName)
	if not remoteFolder then
		return 0
	end
	local count = 0
	for _, child in ipairs(remoteFolder:GetChildren()) do
		if child.ClassName == "RemoteEvent" then
			count += 1
		end
	end
	return count
end

local arenaCount, validArenaCount = getArenaCounts()
local pvpPadCount, botPadCount = getPadCounts()
local ruleCount = if Rules and type(Rules.List) == "table" then #Rules.List else 0
local cardCount = if Cards and type(Cards.List) == "table" then #Cards.List else 0
local remoteCount = getRemoteCount()
local pillarConfig = Config.Pillars
local computedMaxHeight = pillarConfig.BaseHeight + pillarConfig.MaxScore * pillarConfig.StudsPerPoint

print(string.format("%s server ready", displayName))
print(string.format(
	"%s startup summary: arenas %d found (%d valid), pads PvP %d / Bots %d, rules %d, cards %d, remotes %d (required 19)",
	displayName,
	arenaCount,
	validArenaCount,
	pvpPadCount,
	botPadCount,
	ruleCount,
	cardCount,
	remoteCount
))
print(string.format(
	"%s pillar scale: BaseHeight=%g, MaxHeight=%g, MaxScore=%g, StudsPerPoint=%.9f, computed max height=%.3f",
	displayName,
	pillarConfig.BaseHeight,
	pillarConfig.MaxHeight,
	pillarConfig.MaxScore,
	pillarConfig.StudsPerPoint,
	computedMaxHeight
))
if remoteCount ~= 19 then
	warn(string.format("%s: startup found %d RemoteEvents; exactly 19 are required", displayName, remoteCount))
end
