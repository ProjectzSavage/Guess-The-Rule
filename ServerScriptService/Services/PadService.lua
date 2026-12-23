-- SCRIPT NAME: PadService
-- SCRIPT TYPE: ModuleScript
-- EXACT LOCATION: ServerScriptService.Services.PadService
--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Util = require(Shared:WaitForChild("Util"))
local ArenaService = require(script.Parent:WaitForChild("ArenaService"))

export type MatchStarter = (mode: string, players: {Player}, botCount: number?) -> ()

type PadState = {
	Part: BasePart,
	Mode: string,
	Count: number,
	Players: {[Player]: number},
	EntryTimes: {[Player]: number},
	CountdownThread: thread?,
	CountdownToken: number,
	EndsAt: number?,
	CountdownReady: boolean,
	BotCount: number?,
	Owner: Player?,
	TitleLabel: TextLabel?,
	CountLabel: TextLabel?,
	StatusLabel: TextLabel?,
	DebugSignature: string?,
}

type Candidate = {
	Player: Player,
	State: PadState,
	EntryTime: number,
}

local displayName = Config.Game.DisplayName
local initialized = false
local matchStarter: MatchStarter? = nil
local padStates: {PadState} = {}
local stateByPart: {[BasePart]: PadState} = {}
local assignedPadByPlayer: {[Player]: BasePart} = {}
local botPadByPlayer: {[Player]: BasePart} = {}
local botCountByPlayer: {[Player]: number} = {}
local PadService: {[string]: any} = {
	botCountByPlayer = botCountByPlayer,
}
local botSetupVisible: {[Player]: boolean} = {}
local pendingCharacterConnections: {[Player]: RBXScriptConnection} = {}
local startBotLimiter = Util.RateLimiter(2)
local leavePadLimiter = Util.RateLimiter(2)
local pollAccumulator = 0
local heartbeatConnection: RBXScriptConnection? = nil
local playerAddedConnection: RBXScriptConnection? = nil
local playerRemovingConnection: RBXScriptConnection? = nil
local padsAddedConnection: RBXScriptConnection? = nil
local padsRemovedConnection: RBXScriptConnection? = nil
local padStatusRemote: RemoteEvent? = nil
local botSetupRemote: RemoteEvent? = nil
local notifyRemote: RemoteEvent? = nil
local startBotMatchRemote: RemoteEvent? = nil
local leavePadRemote: RemoteEvent? = nil

local function warnPad(message: string)
	warn(string.format("%s: %s", displayName, message))
end

local function isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function getBotCount(player: Player): number
	local current = botCountByPlayer[player]
	if type(current) ~= "number" or current % 1 ~= 0 then
		return Util.clamp(Config.Bots.DefaultBots, Config.Bots.MinBots, Config.Bots.MaxBots)
	end
	return Util.clamp(current, Config.Bots.MinBots, Config.Bots.MaxBots)
end

local function notify(player: Player, message: string)
	if player.Parent ~= Players then
		return
	end
	if notifyRemote then
		notifyRemote:FireClient(player, {
			text = string.format("%s: %s", displayName, message),
		})
	end
end

local function sendPadStatus(player: Player, stateName: string, count: number, maximum: number, endsAt: number?)
	if player.Parent ~= Players then
		return
	end
	if padStatusRemote then
		local payload = {
			state = stateName,
			count = count,
			max = maximum,
			endsAt = endsAt,
		}
		padStatusRemote:FireClient(player, payload)
	end
end

local function sendBotSetup(player: Player, show: boolean, force: boolean?)
	if botSetupVisible[player] == show and force ~= true then
		return
	end
	botSetupVisible[player] = show
	if player.Parent ~= Players then
		return
	end
	if botSetupRemote then
		botSetupRemote:FireClient(player, {
			show = show,
			minBots = Config.Bots.MinBots,
			maxBots = Config.Bots.MaxBots,
			defaultBots = getBotCount(player),
		})
	end
end

local function disconnectPendingCharacter(player: Player)
	local connection = pendingCharacterConnections[player]
	if connection then
		connection:Disconnect()
		pendingCharacterConnections[player] = nil
	end
end

local function getExitCFrame(): CFrame?
	local ok, result = pcall(ArenaService.GetExitCFrame)
	if ok and typeof(result) == "CFrame" then
		return result
	end
	warnPad(string.format("Workspace.Intermission.ExitPoint is unavailable: %s", tostring(result)))
	return nil
end

local function teleportToCFrame(player: Player, target: CFrame): boolean
	local function placeCharacter(character: Model)
		disconnectPendingCharacter(player)
		if player.Parent ~= Players or player:GetAttribute("InMatch") == true then
			return
		end
		character:PivotTo(target)
	end

	local character = player.Character
	if character then
		placeCharacter(character)
		return true
	end

	disconnectPendingCharacter(player)
	pendingCharacterConnections[player] = player.CharacterAdded:Connect(placeCharacter)
	return false
end

local function teleportToExit(player: Player): boolean
	local exitCFrame = getExitCFrame()
	if not exitCFrame then
		return false
	end
	return teleportToCFrame(player, exitCFrame)
end

local function getRootPart(character: Model): BasePart?
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and (root.ClassName == "Part" or root.ClassName == "MeshPart") then
		return root :: BasePart
	end
	return nil
end

local function placeCharacterInsidePad(
	player: Player,
	pad: BasePart,
	offsetX: number,
	offsetZ: number
): boolean
	local function placeCharacter(character: Model)
		disconnectPendingCharacter(player)
		if player.Parent ~= Players or player:GetAttribute("InMatch") == true then
			return
		end
		local root = getRootPart(character)
		if not root then
			warnPad(string.format("cannot place %s on pad %s without a HumanoidRootPart", player.Name, pad.Name))
			return
		end

		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local hipHeight = if humanoid then humanoid.HipHeight else 0
		local rootHeight = root.Size.Y
		local yOffset = pad.Size.Y / 2 + hipHeight + rootHeight / 2
		local targetRoot = pad.CFrame * CFrame.new(offsetX, yOffset, offsetZ)
		local pivotToRoot = character:GetPivot():ToObjectSpace(root.CFrame)
		character:PivotTo(targetRoot * pivotToRoot:Inverse())
		disconnectPendingCharacter(player)
	end

	local character = player.Character
	if character then
		placeCharacter(character)
		return true
	end

	disconnectPendingCharacter(player)
	pendingCharacterConnections[player] = player.CharacterAdded:Connect(placeCharacter)
	return false
end

local function cancelCountdown(state: PadState)
	state.CountdownToken += 1
	if state.CountdownThread then
		pcall(task.cancel, state.CountdownThread)
		state.CountdownThread = nil
	end
	state.EndsAt = nil
	state.CountdownReady = false
	state.BotCount = nil
end

local function hidePlayerFromPad(player: Player, oldPart: BasePart?)
	if oldPart then
		local oldState = stateByPart[oldPart]
		if oldState then
			oldState.Players[player] = nil
			if oldState.Owner == player then
				cancelCountdown(oldState)
				oldState.Owner = nil
			end
		end
	end
	assignedPadByPlayer[player] = nil
	sendPadStatus(player, "Hidden", 0, 0, nil)
	sendBotSetup(player, false)
end

local function registerPlayer(player: Player)
	if botCountByPlayer[player] == nil then
		botCountByPlayer[player] = Config.Bots.DefaultBots
	end
end

local function removePad(instance: Instance)
	if not instance:IsA("BasePart") then
		return
	end
	local part = instance :: BasePart
	local state = stateByPart[part]
	if not state then
		return
	end

	cancelCountdown(state)
	for player in pairs(state.Players) do
		if assignedPadByPlayer[player] == part then
			hidePlayerFromPad(player, part)
		end
	end
	if state.Owner and assignedPadByPlayer[state.Owner] == part then
		hidePlayerFromPad(state.Owner, part)
	end
	stateByPart[part] = nil
	for index, existing in ipairs(padStates) do
		if existing == state then
			table.remove(padStates, index)
			break
		end
	end
end

local function updateBillboard(state: PadState, now: number)
	local countText: string
	local statusText: string
	local remoteState: string
	local remoteCount: number
	local remoteMaximum: number
	local endsAt: number? = nil

	if state.Mode == "PvP" then
		local displayCount = math.min(state.Count, Config.Pads.PvP.Max)
		countText = string.format("%d/%d players", displayCount, Config.Pads.PvP.Max)
		remoteCount = displayCount
		remoteMaximum = Config.Pads.PvP.Max
		if state.EndsAt then
			local secondsLeft = math.max(0, math.ceil(state.EndsAt - now))
			statusText = string.format("Starting in %ds", secondsLeft)
			remoteState = "Countdown"
			endsAt = state.EndsAt
		else
			statusText = string.format("Need %d players", Config.Pads.PvP.Min)
			remoteState = "Waiting"
		end
	else
		local occupied = state.Owner ~= nil
		countText = string.format(
			"%d/%d players",
			if occupied then Config.Pads.Bots.DisplayMax else Config.Pads.Bots.DisplayStart,
			Config.Pads.Bots.DisplayMax
		)
		if state.EndsAt then
			local secondsLeft = math.max(0, math.ceil(state.EndsAt - now))
			statusText = string.format("Starting in %ds", secondsLeft)
			remoteState = "Countdown"
			remoteCount = 1
			remoteMaximum = 1
			endsAt = state.EndsAt
		else
			statusText = if occupied then "Choose your bots" else "Step in to play"
			remoteState = "Waiting"
			remoteCount = if occupied then 1 else Config.Pads.Bots.DisplayStart
			remoteMaximum = if occupied then 1 else Config.Pads.Bots.DisplayMax
		end
	end

	if state.TitleLabel and state.TitleLabel.Parent then
		state.TitleLabel.Text = string.format("%s | %s", displayName, state.Mode)
	end
	if state.CountLabel and state.CountLabel.Parent then
		state.CountLabel.Text = countText
	end
	if state.StatusLabel and state.StatusLabel.Parent then
		state.StatusLabel.Text = statusText
	end

	local debugState = if state.EndsAt then "Countdown" else "Waiting"
	local signature = string.format("%d|%s|%s", state.Count, debugState, tostring(state.EndsAt))
	if Config.Debug.Pads == true and state.DebugSignature ~= signature then
		print(string.format(
			"%s pad state: name=%s Mode=%s count=%d state=%s endsAt=%s",
			displayName,
			state.Part.Name,
			state.Mode,
			state.Count,
			debugState,
			tostring(state.EndsAt)
		))
	end
	state.DebugSignature = signature

	for player in pairs(state.Players) do
		if player.Parent == Players then
			sendPadStatus(player, remoteState, remoteCount, remoteMaximum, endsAt)
		end
	end
end

local function registerPad(instance: Instance)
	if not instance:IsA("BasePart") then
		warnPad(string.format("ignoring non-BasePart pad instance %s", instance:GetFullName()))
		return
	end
	local part = instance :: BasePart
	if stateByPart[part] then
		return
	end

	local rawMode = part:GetAttribute("Mode")
	local mode = if type(rawMode) == "string" then rawMode else nil
	print(string.format("%s pad found: name=%s Mode=%s", displayName, part.Name, tostring(rawMode)))
	if mode ~= "PvP" and mode ~= "Bots" then
		warnPad(string.format("ignoring pad %s: Mode must be exactly PvP or Bots (case-sensitive); got %s", part:GetFullName(), tostring(rawMode)))
		return
	end

	local billboard = part:FindFirstChild("PadBillboard")
	local titleLabel: TextLabel? = nil
	local countLabel: TextLabel? = nil
	local statusLabel: TextLabel? = nil
	if billboard and billboard:IsA("BillboardGui") then
		local title = billboard:FindFirstChild("TitleLabel", true)
		local count = billboard:FindFirstChild("CountLabel", true)
		local status = billboard:FindFirstChild("StatusLabel", true)
		if title and title:IsA("TextLabel") then
			titleLabel = title
		end
		if count and count:IsA("TextLabel") then
			countLabel = count
		end
		if status and status:IsA("TextLabel") then
			statusLabel = status
		end
	end
	if not titleLabel or not countLabel or not statusLabel then
		warnPad(string.format("pad %s is missing PadBillboard.TitleLabel, CountLabel, or StatusLabel", part:GetFullName()))
	end

	local state: PadState = {
		Part = part,
		Mode = mode,
		Count = 0,
		Players = {},
		EntryTimes = {},
		CountdownThread = nil,
		CountdownToken = 0,
		EndsAt = nil,
		CountdownReady = false,
		BotCount = nil,
		Owner = nil,
		TitleLabel = titleLabel,
		CountLabel = countLabel,
		StatusLabel = statusLabel,
		DebugSignature = nil,
	}
	stateByPart[part] = state
	table.insert(padStates, state)
	table.sort(padStates, function(left: PadState, right: PadState): boolean
		return left.Part.Name < right.Part.Name
	end)
end

local function getCharacterParts(): ({BasePart}, {[BasePart]: Player})
	local parts: {BasePart} = {}
	local partOwners: {[BasePart]: Player} = {}
	for _, player in ipairs(Players:GetPlayers()) do
		if player:GetAttribute("InMatch") ~= true then
			local character = player.Character
			if character then
				for _, descendant in ipairs(character:GetDescendants()) do
					if descendant:IsA("BasePart") then
						local bodyPart = descendant :: BasePart
						table.insert(parts, bodyPart)
						partOwners[bodyPart] = player
					end
				end
			end
		end
	end
	return parts, partOwners
end

local function collectOccupants(parts: {BasePart}, partOwners: {[BasePart]: Player}): {[PadState]: {[Player]: number}}
	local occupants: {[PadState]: {[Player]: number}} = {}
	local filterParts: {Instance} = {}
	for _, part in ipairs(parts) do
		table.insert(filterParts, part)
	end

	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Include
	overlapParams.FilterDescendantsInstances = filterParts

	for _, state in ipairs(padStates) do
		local found: {[Player]: boolean} = {}
		local overlappingParts = Workspace:GetPartBoundsInBox(state.Part.CFrame, state.Part.Size, overlapParams)
		for _, overlapPart in ipairs(overlappingParts) do
			local player = partOwners[overlapPart]
			if player and not found[player] then
				found[player] = true
				if state.EntryTimes[player] == nil then
					state.EntryTimes[player] = os.clock()
				end
			end
		end

		for player in pairs(state.EntryTimes) do
			if not found[player] then
				state.EntryTimes[player] = nil
			end
		end

		local padOccupants: {[Player]: number} = {}
		for player in pairs(found) do
			padOccupants[player] = state.EntryTimes[player] or os.clock()
		end
		occupants[state] = padOccupants
	end
	return occupants
end

local function assignPlayers(occupants: {[PadState]: {[Player]: number}}): {[Player]: PadState}
	local assigned: {[Player]: PadState} = {}
	local candidates: {Candidate} = {}

	for _, state in ipairs(padStates) do
		local present = occupants[state] or {}
		if state.Mode == "Bots" and state.Owner then
			if present[state.Owner] ~= nil then
				assigned[state.Owner] = state
			else
				cancelCountdown(state)
				state.Owner = nil
			end
		end
		for player, entryTime in pairs(present) do
			table.insert(candidates, {
				Player = player,
				State = state,
				EntryTime = entryTime,
			})
		end
	end

	table.sort(candidates, function(left: Candidate, right: Candidate): boolean
		if left.EntryTime ~= right.EntryTime then
			return left.EntryTime < right.EntryTime
		end
		if left.State.Part.Name ~= right.State.Part.Name then
			return left.State.Part.Name < right.State.Part.Name
		end
		return left.Player.UserId < right.Player.UserId
	end)

	for _, candidate in ipairs(candidates) do
		if assigned[candidate.Player] == nil then
			local state = candidate.State
			if state.Mode == "PvP" then
				assigned[candidate.Player] = state
			elseif state.Owner == nil then
				state.Owner = candidate.Player
				assigned[candidate.Player] = state
			elseif state.Owner == candidate.Player then
				assigned[candidate.Player] = state
			end
		end
	end

	for _, state in ipairs(padStates) do
		state.Players = {}
		if state.Mode == "Bots" and state.Owner and assigned[state.Owner] ~= state then
			cancelCountdown(state)
			state.Owner = nil
		end
	end
	for player, state in pairs(assigned) do
		state.Players[player] = state.EntryTimes[player] or os.clock()
	end
	return assigned
end

local function setCountdownDeadline(state: PadState, endsAt: number)
	if state.CountdownThread then
		pcall(task.cancel, state.CountdownThread)
	end
	state.CountdownToken += 1
	local token = state.CountdownToken
	state.EndsAt = endsAt
	state.CountdownReady = false
	local delaySeconds = math.max(0, endsAt - Workspace:GetServerTimeNow())
	state.CountdownThread = task.delay(delaySeconds, function()
		if state.CountdownToken == token and state.EndsAt == endsAt then
			state.CountdownReady = true
		end
	end)
end

local function beginCountdown(state: PadState)
	local duration = if state.Mode == "Bots" then Config.Pads.Bots.Countdown else Config.Pads.PvP.Countdown
	if state.Mode == "PvP" and state.Count >= Config.Pads.PvP.Max and Config.Pads.PvP.ShortenWhenFull == true then
		duration = Config.Pads.PvP.FullCountdown
	end
	setCountdownDeadline(state, Workspace:GetServerTimeNow() + duration)
end

local function shortenCountdownWhenFull(state: PadState, now: number)
	if state.EndsAt
		and state.Count >= Config.Pads.PvP.Max
		and Config.Pads.PvP.ShortenWhenFull == true
	then
		local shortenedEndsAt = now + Config.Pads.PvP.FullCountdown
		if shortenedEndsAt < state.EndsAt then
			setCountdownDeadline(state, shortenedEndsAt)
		end
	end
end

local function clearPlayerAssignment(player: Player, state: PadState?)
	local oldPart = assignedPadByPlayer[player]
	if oldPart then
		hidePlayerFromPad(player, oldPart)
	elseif state then
		sendPadStatus(player, "Hidden", 0, 0, nil)
		sendBotSetup(player, false)
	end
end

local function launchMatch(mode: string, players: {Player}, botCount: number?, sourceState: PadState?)
	local starter = matchStarter
	if not starter then
		warnPad(string.format("cannot start %s match: match starter is nil", mode))
		for _, player in ipairs(players) do
			player:SetAttribute("InMatch", false)
			notify(player, "Match service is not ready yet. Please try again.")
		end
		return
	end

	for _, player in ipairs(players) do
		player:SetAttribute("InMatch", true)
		if mode == "Bots" and sourceState then
			botPadByPlayer[player] = sourceState.Part
		end
		clearPlayerAssignment(player, sourceState)
	end
	if sourceState and sourceState.Mode == "PvP" then
		cancelCountdown(sourceState)
	end

	task.spawn(function()
		local ok, failure = pcall(starter, mode, players, botCount)
		if not ok then
			warnPad(string.format("match starter failed: %s", tostring(failure)))
			for _, player in ipairs(players) do
				if player.Parent == Players then
					player:SetAttribute("InMatch", false)
					notify(player, "The match could not start. Please try again.")
				end
			end
		end
	end)
end

local function getSnapshot(state: PadState): {Player}
	local candidates: {{player: Player, entryTime: number}} = {}
	for player, entryTime in pairs(state.Players) do
		if player.Parent == Players and player:GetAttribute("InMatch") ~= true then
			table.insert(candidates, { player = player, entryTime = entryTime })
		end
	end
	table.sort(candidates, function(left, right)
		if left.entryTime ~= right.entryTime then
			return left.entryTime < right.entryTime
		end
		return left.player.UserId < right.player.UserId
	end)

	local snapshot: {Player} = {}
	for index = 1, math.min(#candidates, Config.Pads.PvP.Max) do
		table.insert(snapshot, candidates[index].player)
	end
	return snapshot
end

local function updatePadStates(now: number)
	for _, state in ipairs(padStates) do
		state.Count = 0
		for _ in pairs(state.Players) do
			state.Count += 1
		end

		if state.Mode == "PvP" then
			if state.Count >= Config.Pads.PvP.Min then
				if state.EndsAt == nil then
					beginCountdown(state)
				else
					shortenCountdownWhenFull(state, now)
				end
			else
				cancelCountdown(state)
			end
		elseif state.EndsAt then
			local owner = state.Owner
			if not owner
				or owner.Parent ~= Players
				or owner:GetAttribute("InMatch") == true
				or state.Players[owner] == nil
			then
				cancelCountdown(state)
			end
		end
		updateBillboard(state, now)
	end

	local expired: {PadState} = {}
	for _, state in ipairs(padStates) do
		if state.EndsAt and (state.CountdownReady or now >= state.EndsAt) then
			table.insert(expired, state)
		end
	end

	for _, state in ipairs(expired) do
		if state.Mode == "PvP" then
			local snapshot = getSnapshot(state)
			cancelCountdown(state)
			if #snapshot >= Config.Pads.PvP.Min then
				launchMatch("PvP", snapshot, nil, state)
			end
		else
			local owner = state.Owner
			local chosenBotCount = state.BotCount
			local ownerPresent = owner ~= nil
				and owner.Parent == Players
				and owner:GetAttribute("InMatch") ~= true
				and state.Players[owner] ~= nil
				and assignedPadByPlayer[owner] == state.Part
			cancelCountdown(state)
			if ownerPresent and owner and chosenBotCount then
				botCountByPlayer[owner] = chosenBotCount
				launchMatch("Bots", { owner }, chosenBotCount, state)
			end
		end
	end
end

local function pollPads()
	if #padStates == 0 then
		return
	end
	local parts, partOwners = getCharacterParts()
	local occupants = collectOccupants(parts, partOwners)
	local assigned = assignPlayers(occupants)

	local previousAssignments = table.clone(assignedPadByPlayer)
	for player, oldPart in pairs(previousAssignments) do
		local newState = assigned[player]
		if not newState or newState.Part ~= oldPart then
			hidePlayerFromPad(player, oldPart)
		end
	end

	for player, state in pairs(assigned) do
		local oldPart = previousAssignments[player]
		assignedPadByPlayer[player] = state.Part
		if state.Mode == "Bots" and state.Owner == player then
			botPadByPlayer[player] = state.Part
			if oldPart ~= state.Part then
				sendBotSetup(player, true, true)
			end
		end
	end

	local now = Workspace:GetServerTimeNow()
	updatePadStates(now)
end

local function findPadByName(name: string, mode: string?): PadState?
	for _, state in ipairs(padStates) do
		if state.Part.Name == name and (mode == nil or state.Mode == mode) then
			return state
		end
	end
	return nil
end

local function sendAllHidden(player: Player)
	sendPadStatus(player, "Hidden", 0, 0, nil)
	sendBotSetup(player, false, true)
end

local function clearPlayerFromPadStates(player: Player)
	for _, state in ipairs(padStates) do
		state.Players[player] = nil
		state.EntryTimes[player] = nil
		if state.Owner == player then
			cancelCountdown(state)
			state.Owner = nil
		end
	end
	local part = assignedPadByPlayer[player]
	if part then
		hidePlayerFromPad(player, part)
	else
		assignedPadByPlayer[player] = nil
	end
end

local function startBotMatch(player: Player, payload: any)
	if not startBotLimiter:Allow(player) then
		return
	end
	if player:GetAttribute("InMatch") == true then
		return
	end
	if type(payload) ~= "table" or not isFiniteNumber(payload.botCount) or payload.botCount % 1 ~= 0 then
		return
	end
	local botCount = payload.botCount
	if botCount < Config.Bots.MinBots or botCount > Config.Bots.MaxBots then
		return
	end

	local part = assignedPadByPlayer[player]
	local state = if part then stateByPart[part] else nil
	if not state or state.Mode ~= "Bots" or state.Owner ~= player or state.EndsAt ~= nil then
		return
	end

	local characterParts: {BasePart} = {}
	local character = player.Character
	if character then
		for _, descendant in ipairs(character:GetDescendants()) do
			if descendant:IsA("BasePart") then
				table.insert(characterParts, descendant :: BasePart)
			end
		end
	end
	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Include
	local filter: {Instance} = {}
	for _, bodyPart in ipairs(characterParts) do
		table.insert(filter, bodyPart)
	end
	overlapParams.FilterDescendantsInstances = filter
	local stillInside = false
	for _, overlapPart in ipairs(Workspace:GetPartBoundsInBox(state.Part.CFrame, state.Part.Size, overlapParams)) do
		if table.find(characterParts, overlapPart) then
			stillInside = true
			break
		end
	end
	if not stillInside or state.Players[player] == nil then
		return
	end

	botCountByPlayer[player] = botCount
	state.BotCount = botCount
	beginCountdown(state)
	local endsAt = state.EndsAt
	if endsAt then
		sendPadStatus(player, "Countdown", 1, 1, endsAt)
	end
	sendBotSetup(player, false, true)
end

local function leavePad(player: Player)
	if not leavePadLimiter:Allow(player) then
		return
	end
	if player:GetAttribute("InMatch") == true then
		return
	end
	clearPlayerFromPadStates(player)
	sendAllHidden(player)
	teleportToExit(player)
end

local function handlePlayerRemoving(player: Player)
	clearPlayerFromPadStates(player)
	disconnectPendingCharacter(player)
	botCountByPlayer[player] = nil
	botSetupVisible[player] = nil
	botPadByPlayer[player] = nil
	startBotLimiter:Clear(player)
	leavePadLimiter:Clear(player)
end

function PadService.SetMatchStarter(starter: MatchStarter)
	assert(type(starter) == "function", "PadService.SetMatchStarter requires a function")
	matchStarter = starter
end

function PadService.Init()
	if initialized then
		return
	end
	initialized = true

	padStatusRemote = Remotes.Get("PadStatus")
	botSetupRemote = Remotes.Get("BotSetup")
	notifyRemote = Remotes.Get("Notify")
	startBotMatchRemote = Remotes.Get("StartBotMatch")
	leavePadRemote = Remotes.Get("LeavePad")

	for _, player in ipairs(Players:GetPlayers()) do
		registerPlayer(player)
	end
	playerAddedConnection = Players.PlayerAdded:Connect(registerPlayer)
	playerRemovingConnection = Players.PlayerRemoving:Connect(handlePlayerRemoving)

	local intermission = Workspace:FindFirstChild("Intermission")
	local padsFolder = if intermission then intermission:FindFirstChild("Pads") else nil
	if not padsFolder or padsFolder.ClassName ~= "Folder" then
		warnPad("Workspace.Intermission.Pads is missing or is not a Folder")
	else
		for _, child in ipairs(padsFolder:GetChildren()) do
			registerPad(child)
		end
		padsAddedConnection = padsFolder.ChildAdded:Connect(registerPad)
		padsRemovedConnection = padsFolder.ChildRemoved:Connect(removePad)
		if #padStates == 0 then
			warnPad("no valid PvP or Bots pads were found under Workspace.Intermission.Pads")
		end
	end

	assert(Config.Pads.PvP.PollRate > 0, "Config.Pads.PvP.PollRate must be greater than zero")
	assert(Config.Pads.PvP.ReturnSpreadSpacing > 0, "Config.Pads.PvP.ReturnSpreadSpacing must be greater than zero")
	assert(Config.Pads.PvP.ReturnCharacterFootprint > 0, "Config.Pads.PvP.ReturnCharacterFootprint must be greater than zero")

	if startBotMatchRemote then
		startBotMatchRemote.OnServerEvent:Connect(startBotMatch)
	end
	if leavePadRemote then
		leavePadRemote.OnServerEvent:Connect(leavePad)
	end

	heartbeatConnection = RunService.Heartbeat:Connect(function(deltaTime)
		pollAccumulator += deltaTime
		local pollRate = Config.Pads.PvP.PollRate
		if pollAccumulator >= pollRate then
			pollAccumulator %= pollRate
			pollPads()
		end
	end)
end

function PadService.ReleasePlayers(players: {Player})
	for _, player in ipairs(players) do
		if player.Parent == Players then
			player:SetAttribute("InMatch", false)
			clearPlayerFromPadStates(player)
			sendAllHidden(player)
		end
	end
end

function PadService.ReturnToPad(players: {Player}, mode: "PvP" | "Bots", botCount: number?)
	if mode ~= "PvP" and mode ~= "Bots" then
		error(string.format("%s received invalid ReturnToPad mode %s", displayName, tostring(mode)))
	end

	if mode == "PvP" then
		local state = findPadByName(Config.Pads.PvP.PlayAgainPad, "PvP")
		if not state then
			local exitCFrame = getExitCFrame()
			warnPad(string.format("play-again pad %s was not found; returning players to ExitPoint", Config.Pads.PvP.PlayAgainPad))
			for _, player in ipairs(players) do
				if player.Parent == Players then
					player:SetAttribute("InMatch", false)
					clearPlayerFromPadStates(player)
					sendAllHidden(player)
					if exitCFrame then
						teleportToCFrame(player, exitCFrame)
					end
				end
			end
			return
		end

		local spacing = math.max(0, Config.Pads.PvP.ReturnSpreadSpacing)
		local activePlayers: {Player} = {}
		local returningPlayers: {[Player]: boolean} = {}
		local maxRootX = Config.Pads.PvP.ReturnCharacterFootprint
		local maxRootZ = Config.Pads.PvP.ReturnCharacterFootprint
		for _, player in ipairs(players) do
			if player.Parent == Players then
				player:SetAttribute("InMatch", false)
				clearPlayerFromPadStates(player)
				sendAllHidden(player)
				table.insert(activePlayers, player)
				returningPlayers[player] = true
				local character = player.Character
				local root = if character then getRootPart(character) else nil
				if root then
					maxRootX = math.max(maxRootX, root.Size.X)
					maxRootZ = math.max(maxRootZ, root.Size.Z)
				end
			end
		end

		local occupiedCount = 0
		for occupant in pairs(state.Players) do
			if not returningPlayers[occupant]
				and occupant.Parent == Players
				and occupant:GetAttribute("InMatch") ~= true
			then
				occupiedCount += 1
			end
		end
		local freeSlots = math.max(0, Config.Pads.PvP.Max - occupiedCount)
		if #activePlayers > freeSlots then
			local exitCFrame = getExitCFrame()
			warnPad(string.format(
				"play-again pad %s has %d occupied slots and cannot fit %d returning players",
				state.Part.Name,
				occupiedCount,
				#activePlayers
			))
			for _, player in ipairs(activePlayers) do
				if exitCFrame then
					teleportToCFrame(player, exitCFrame)
				end
				notify(player, "The play-again pad is full; returning to the exit.")
			end
			return
		end

		local safeSpacing = math.max(spacing, maxRootX, maxRootZ)
		local availableX = math.max(0, state.Part.Size.X - maxRootX)
		local availableZ = math.max(0, state.Part.Size.Z - maxRootZ)
		local maxColumns = math.max(1, math.floor(availableX / math.max(safeSpacing, 0.01)) + 1)
		local maxRows = math.max(1, math.floor(availableZ / math.max(safeSpacing, 0.01)) + 1)
		local columns = math.min(#activePlayers, maxColumns)
		local rows = if columns > 0 then math.ceil(#activePlayers / columns) else 0
		if rows > maxRows then
			local exitCFrame = getExitCFrame()
			warnPad(string.format("play-again pad %s is too small for a non-overlapping return formation", state.Part.Name))
			for _, player in ipairs(activePlayers) do
				if exitCFrame then
					teleportToCFrame(player, exitCFrame)
				end
				notify(player, "The play-again pad is too small; returning to the exit.")
			end
			return
		end

		for index, player in ipairs(activePlayers) do
			local row = math.floor((index - 1) / columns)
			local column = (index - 1) % columns
			local rowCount = math.min(columns, #activePlayers - row * columns)
			local offsetX = (column - (rowCount - 1) / 2) * safeSpacing
			local offsetZ = (row - (rows - 1) / 2) * safeSpacing
			placeCharacterInsidePad(player, state.Part, offsetX, offsetZ)
		end
		return
	end

	for _, player in ipairs(players) do
		if player.Parent == Players then
			local current = getBotCount(player)
			if botCount ~= nil and isFiniteNumber(botCount) then
				current = math.floor(botCount)
			end
			botCountByPlayer[player] = Util.clamp(current, Config.Bots.MinBots, Config.Bots.MaxBots)
			player:SetAttribute("InMatch", false)
			clearPlayerFromPadStates(player)
			sendAllHidden(player)

			local originalPart = botPadByPlayer[player]
			local selected = if originalPart then stateByPart[originalPart] else nil
			if not selected or selected.Mode ~= "Bots" or (selected.Owner ~= nil and selected.Owner ~= player) then
				selected = nil
				for _, candidate in ipairs(padStates) do
					if candidate.Mode == "Bots" and candidate.Owner == nil then
						selected = candidate
						break
					end
				end
			end

			if selected then
				botPadByPlayer[player] = selected.Part
				placeCharacterInsidePad(player, selected.Part, 0, 0)
				sendBotSetup(player, true, true)
			else
				if not teleportToExit(player) then
					warnPad(string.format("no free Bot pad or ExitPoint was available for %s", player.Name))
				end
				notify(player, "No Bot pad is available; you have been returned to the exit.")
			end
		end
	end
end

return PadService
