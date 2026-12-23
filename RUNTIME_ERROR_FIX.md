# Runtime error fixes

## What changed

- `Match.new` now returns its state table with the `Match` module as its metatable (`Match.__index = Match`). The constructor previously returned a plain table, so `match:Run()` and the other instance methods were missing at runtime.
- The scoreboard no longer reads or writes a nonexistent `UIListLayout.Enabled` property. It temporarily detaches the layout while tweening rows and restores it afterward, including on match end or a new render.
- No remotes, payloads, or Studio instances changed.

## Wiring

Replace the contents of the existing ModuleScripts below. The scoreboard still expects `PlayerGui.GuessTheRuleGui.MatchHUD.ScoreList` and `ScoreRowTemplate`; keep the `UIListLayout` parented under `ScoreList` in Studio.


## Match

**Script name:** Match
**Script type:** ModuleScript
**Exact location:** `ServerScriptService.Services.Match`

```luau
-- SCRIPT NAME: Match
-- SCRIPT TYPE: ModuleScript
-- EXACT LOCATION: ServerScriptService.Services.Match
--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Util = require(Shared:WaitForChild("Util"))
local BotService = require(script.Parent:WaitForChild("BotService"))
local PillarService = require(script.Parent:WaitForChild("PillarService"))
local RoundBuilder = require(script.Parent:WaitForChild("RoundBuilder"))
local ScoringService = require(script.Parent:WaitForChild("ScoringService"))

type PlayAgainChoice = "Again" | "Leave"

local Match = {}
Match.__index = Match
local displayName = Config.Game.DisplayName

local function getRemote(name: string): RemoteEvent?
	return Remotes.Get(name)
end

local function removeValue<T>(values: {T}, target: T)
	local index = table.find(values, target)
	if index then
		table.remove(values, index)
	end
end

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function participantDto(participant: any): any
	local dto: any = {
		id = tostring(participant.Id),
		name = tostring(participant.Name),
		isBot = participant.IsBot == true,
		score = if type(participant.Score) == "number" then participant.Score else 0,
	}
	if type(participant.UserId) == "number" then
		dto.userId = participant.UserId
	end
	return dto
end

local function cardDto(card: any): any
	if not card then
		return nil
	end
	return {
		id = card.id,
		name = card.name,
		icon = card.icon,
	}
end

local function activePlayer(self: any, player: Player): boolean
	return self.ActiveHumans[player] == true and player.Parent == Players
end

local function sendToPlayer(self: any, remoteName: string, player: Player, payload: any)
	local remote = self.Remotes[remoteName]
	if remote and activePlayer(self, player) then
		remote:FireClient(player, payload)
	end
end

local function sendToHumans(self: any, remoteName: string, payload: any)
	for player in pairs(self.ActiveHumans) do
		sendToPlayer(self, remoteName, player, payload)
	end
end

local function cancelScheduled(self: any)
	for _, scheduledThread in ipairs(self.ScheduledThreads) do
		pcall(task.cancel, scheduledThread)
	end
	table.clear(self.ScheduledThreads)
end

local function setPhase(self: any, phase: string): number
	cancelScheduled(self)
	self.PhaseToken += 1
	self.Phase = phase
	return self.PhaseToken
end

local function scheduleForPhase(self: any, delaySeconds: number, token: number, callback: () -> ())
	local scheduledThread: thread?
	scheduledThread = task.delay(math.max(0, delaySeconds), function()
		if scheduledThread then
			removeValue(self.ScheduledThreads, scheduledThread)
		end
		if self.Aborted or self.PhaseToken ~= token then
			return
		end
		local ok, failure = pcall(callback)
		if not ok then
			self:Abort(string.format("scheduled match action failed: %s", tostring(failure)))
		end
	end)
	table.insert(self.ScheduledThreads, scheduledThread)
end

local function allHumansLocked(self: any): boolean
	for player in pairs(self.ActiveHumans) do
		local participant = self.ParticipantByPlayer[player]
		if participant and participant.LockedCardId == nil then
			return false
		end
	end
	return true
end

local function allHumanRulesResolved(self: any): boolean
	for player in pairs(self.ActiveHumans) do
		local participant = self.ParticipantByPlayer[player]
		if participant and participant.LockedCardId ~= nil and participant.ChosenOptionId == nil then
			return false
		end
	end
	return true
end

local function allHumansSkippedPractice(self: any): boolean
	for player in pairs(self.ActiveHumans) do
		if self.PracticeSkipped[player] ~= true then
			return false
		end
	end
	return true
end

local function allHumansChosePlayAgain(self: any): boolean
	for player in pairs(self.ActiveHumans) do
		if self.PlayAgainChoices[player] == nil then
			return false
		end
	end
	return true
end

local function waitForCondition(self: any, token: number, endsAt: number, predicate: () -> boolean)
	while not self.Aborted
		and self.PhaseToken == token
		and now() < endsAt
		and not predicate()
	do
		task.wait()
	end
end

local function waitForTimestamp(self: any, token: number, targetTime: number)
	while not self.Aborted and self.PhaseToken == token and now() < targetTime do
		task.wait()
	end
end

local function getPickProgress(self: any): (number, number)
	local locked = 0
	local total = 0
	for player in pairs(self.ActiveHumans) do
		total += 1
		local participant = self.ParticipantByPlayer[player]
		if participant and participant.LockedCardId ~= nil then
			locked += 1
		end
	end
	return locked, total
end

local function broadcastPickProgress(self: any)
	local locked, total = getPickProgress(self)
	sendToHumans(self, "PickProgress", {
		locked = locked,
		total = total,
	})
end

local function makeHumanParticipant(player: Player): any
	return {
		Id = string.format("P%d", player.UserId),
		Name = player.DisplayName,
		UserId = player.UserId,
		IsBot = false,
		Player = player,
		Model = player.Character,
		Score = 0,
		PillarIndex = nil,
		LockedCardId = nil,
		ChosenOptionId = nil,
		Left = false,
	}
end

local function sendMatchStarted(self: any)
	local participants = {}
	for _, participant in ipairs(self.Participants) do
		table.insert(participants, participantDto(participant))
	end
	for player in pairs(self.ActiveHumans) do
		local participant = self.ParticipantByPlayer[player]
		if participant then
			sendToPlayer(self, "MatchStarted", player, {
				mode = self.Mode,
				arenaName = self.Arena.Name,
				cameraCFrame = self.Arena.CameraPoint.CFrame,
				totalRounds = Config.Game.TotalRounds,
				you = participant.Id,
				participants = participants,
			})
		end
	end
end

local function sendScoreUpdate(self: any)
	sendToHumans(self, "ScoreUpdate", {
		standings = ScoringService.GetStandings(self.Participants),
	})
end

local function resetRoundChoices(self: any)
	for _, participant in ipairs(self.Participants) do
		participant.LockedCardId = nil
		participant.ChosenOptionId = nil
	end
end

local function buildGridLookup(round: any): ({[string]: boolean}, {[string]: any})
	local gridIds: {[string]: boolean} = {}
	local cardDtos: {[string]: any} = {}
	for _, dto in ipairs(round.grid) do
		if type(dto) == "table" and type(dto.id) == "string" then
			gridIds[dto.id] = true
			cardDtos[dto.id] = dto
		end
	end
	return gridIds, cardDtos
end

local function startBotsPicking(self: any, round: any, token: number, pickEndsAt: number)
	for _, bot in ipairs(self.Bots) do
		if bot.Left ~= true then
			local cardId, delaySeconds = BotService.PlanPick(bot, round)
			scheduleForPhase(self, delaySeconds, token, function()
				if self.Phase ~= "Pick" or now() >= pickEndsAt or bot.Left == true then
					return
				end
				bot.LockedCardId = cardId
				broadcastPickProgress(self)
			end)
		end
	end
end

local function startBotsChoosingRule(self: any, round: any, token: number, ruleEndsAt: number)
	for _, bot in ipairs(self.Bots) do
		if bot.Left ~= true and type(bot.LockedCardId) == "string" then
			local pickWasValid = round.validSet[bot.LockedCardId] == true
			local optionId, delaySeconds = BotService.PlanRule(bot, round, pickWasValid)
			scheduleForPhase(self, delaySeconds, token, function()
				if self.Phase ~= "Rule" or now() >= ruleEndsAt or bot.Left == true then
					return
				end
				bot.ChosenOptionId = optionId
			end)
		end
	end
end

local function enterRound(self: any, roundIndex: number, isPractice: boolean): boolean
	if self.Aborted or #self.Participants == 0 then
		return false
	end
	resetRoundChoices(self)
	local round = RoundBuilder.Build(self.UsedRuleIds, isPractice)
	if not isPractice then
		self.UsedRuleIds[round.ruleId] = true
	end
	self.CurrentRound = round
	self.CurrentIsPractice = isPractice
	local gridIds, gridCardDtos = buildGridLookup(round)
	self.CurrentGridIds = gridIds
	self.CurrentGridCardDtos = gridCardDtos

	local roundStartTime = now()
	local introEndsAt = roundStartTime + Config.Timing.RoundIntro
	local pickEndsAt = introEndsAt + Config.Timing.PickTime + (if isPractice then Config.Timing.PracticePickBonus else 0)
	self.IntroEndsAt = introEndsAt
	self.PickEndsAt = pickEndsAt
	local introToken = setPhase(self, "Intro")
	sendToHumans(self, "RoundStart", {
		round = if isPractice then 0 else roundIndex,
		totalRounds = Config.Game.TotalRounds,
		isPractice = isPractice,
		green = round.green,
		red = round.red,
		grid = round.grid,
		introEndsAt = introEndsAt,
		pickEndsAt = pickEndsAt,
	})

	waitForTimestamp(self, introToken, introEndsAt)
	if self.Aborted then
		return false
	end

	local pickToken = setPhase(self, "Pick")
	self.PickEndsAt = pickEndsAt
	startBotsPicking(self, round, pickToken, pickEndsAt)
	waitForCondition(self, pickToken, pickEndsAt, function()
		return allHumansLocked(self)
	end)
	if self.Aborted then
		return false
	end

	local ruleToken = setPhase(self, "Rule")
	local ruleEndsAt = now() + Config.Timing.RuleTime
	self.RuleEndsAt = ruleEndsAt
	for player in pairs(self.ActiveHumans) do
		local participant = self.ParticipantByPlayer[player]
		if participant and participant.LockedCardId then
			sendToPlayer(self, "RuleOptions", player, {
				options = round.options,
				endsAt = ruleEndsAt,
				lockedCard = gridCardDtos[participant.LockedCardId],
			})
		end
	end
	startBotsChoosingRule(self, round, ruleToken, ruleEndsAt)
	waitForCondition(self, ruleToken, ruleEndsAt, function()
		return allHumanRulesResolved(self)
	end)
	if self.Aborted then
		return false
	end

	setPhase(self, "Resolving")
	local resolution = ScoringService.Resolve(round, self.Participants, isPractice)
	local revealEndsAt = now() + Config.Timing.RevealTime
	local revealPhase = if isPractice then "PracticeReveal" else "Reveal"
	local revealToken = setPhase(self, revealPhase)
	sendToHumans(self, "RoundReveal", {
		round = if isPractice then 0 else roundIndex,
		isPractice = isPractice,
		ruleText = round.ruleText,
		correctOptionId = round.correctOptionId,
		results = resolution.results,
		endsAt = revealEndsAt,
	})

	if not isPractice then
		for _, participant in ipairs(self.Participants) do
			PillarService.SetScore(participant, participant.Score, true)
		end
	end
	sendScoreUpdate(self)

	if isPractice then
		waitForCondition(self, revealToken, revealEndsAt, function()
			return allHumansSkippedPractice(self)
		end)
		if not self.Aborted then
			for _, player in ipairs(self.HumanPlayers) do
				self.MarkPracticeSeen(player.UserId)
			end
		end
	else
		waitForCondition(self, revealToken, revealEndsAt, function()
			return false
		end)
	end
	if self.Aborted then
		return false
	end
	setPhase(self, "BetweenRounds")
	return true
end

function Match.new(config: any): any
	local self: any = {
		Mode = config.mode,
		Players = table.clone(config.players),
		BotCount = config.botCount,
		Arena = config.arena,
		RunPractice = config.runPractice == true,
		IsPracticeSeen = config.isPracticeSeen or function(_userId: number): boolean return false end,
		MarkPracticeSeen = config.markPracticeSeen or function(_userId: number) end,
		Phase = "Created",
		PhaseToken = 0,
		Aborted = false,
		AbortReason = nil,
		Participants = {},
		AllParticipants = {},
		Bots = {},
		HumanPlayers = {},
		ActiveHumans = {},
		ParticipantByPlayer = {},
		PracticeSkipped = {},
		PlayAgainChoices = {},
		UsedRuleIds = {},
		ScheduledThreads = {},
		Remotes = {
			MatchStarted = getRemote("MatchStarted"),
			RoundStart = getRemote("RoundStart"),
			CardLockAck = getRemote("CardLockAck"),
			RuleOptions = getRemote("RuleOptions"),
			RuleLockAck = getRemote("RuleLockAck"),
			PickProgress = getRemote("PickProgress"),
			RoundReveal = getRemote("RoundReveal"),
			ScoreUpdate = getRemote("ScoreUpdate"),
			PodiumShow = getRemote("PodiumShow"),
			Notify = getRemote("Notify"),
		},
	}

	local seenPlayer: {[Player]: boolean} = {}
	for _, player in ipairs(self.Players) do
		if player.Parent == Players and not seenPlayer[player] then
			seenPlayer[player] = true
			local participant = makeHumanParticipant(player)
			table.insert(self.Participants, participant)
			table.insert(self.AllParticipants, participant)
			table.insert(self.HumanPlayers, player)
			self.ActiveHumans[player] = true
			self.ParticipantByPlayer[player] = participant
			self.PracticeSkipped[player] = self.IsPracticeSeen(player.UserId)
		end
	end
	return setmetatable(self, Match)
end

function Match:Abort(reason: string)
	if self.Aborted then
		return
	end
	self.Aborted = true
	self.AbortReason = reason
	self.PhaseToken += 1
	cancelScheduled(self)
	if reason ~= "no humans remain" then
		warn(string.format("%s: match aborted: %s", displayName, reason))
	end
end

function Match:RemovePlayer(player: Player)
	if self.ActiveHumans[player] ~= true then
		return
	end
	self.ActiveHumans[player] = nil
	local participant = self.ParticipantByPlayer[player]
	if participant then
		participant.Left = true
		PillarService.MarkLeft(participant)
		removeValue(self.Participants, participant)
	end
	if next(self.ActiveHumans) == nil then
		self:Abort("no humans remain")
	end
end

function Match:HandleLockCard(player: Player, cardId: string)
	local participant = self.ParticipantByPlayer[player]
	local ok = self.Phase == "Pick"
		and activePlayer(self, player)
		and type(cardId) == "string"
		and now() >= (self.IntroEndsAt or math.huge)
		and now() < (self.PickEndsAt or 0)
		and participant ~= nil
		and participant.LockedCardId == nil
		and self.CurrentGridIds[cardId] == true
	if ok then
		participant.LockedCardId = cardId
		broadcastPickProgress(self)
	end
	sendToPlayer(self, "CardLockAck", player, {
		ok = ok,
		cardId = if ok then cardId else nil,
	})
end

function Match:HandleSubmitRule(player: Player, optionId: string)
	local participant = self.ParticipantByPlayer[player]
	local optionIsValid = false
	if type(optionId) == "string" and self.CurrentRound then
		for _, option in ipairs(self.CurrentRound.options) do
			if option.id == optionId then
				optionIsValid = true
				break
			end
		end
	end
	local ok = self.Phase == "Rule"
		and activePlayer(self, player)
		and participant ~= nil
		and participant.LockedCardId ~= nil
		and participant.ChosenOptionId == nil
		and optionIsValid
		and now() < (self.RuleEndsAt or 0)
	if ok then
		participant.ChosenOptionId = optionId
	end
	sendToPlayer(self, "RuleLockAck", player, {
		ok = ok,
		optionId = if ok then optionId else nil,
	})
end

function Match:HandleSkipPractice(player: Player)
	if self.Phase ~= "PracticeReveal" or not activePlayer(self, player) then
		return
	end
	if self.PracticeSkipped[player] == true then
		return
	end
	self.PracticeSkipped[player] = true
	self.MarkPracticeSeen(player.UserId)
end

function Match:HandlePlayAgain(player: Player, choice: string)
	if self.Phase ~= "Podium" or not activePlayer(self, player) then
		return
	end
	if choice ~= "Again" and choice ~= "Leave" then
		return
	end
	if self.PlayAgainChoices[player] == nil then
		self.PlayAgainChoices[player] = choice
	end
end

function Match:Run(): {[Player]: PlayAgainChoice}
	local choices: {[Player]: PlayAgainChoice} = {}
	if #self.Participants == 0 or next(self.ActiveHumans) == nil then
		self:Abort("no humans remain")
		return choices
	end

	if self.Mode == "Bots" then
		self.Bots = BotService.CreateBots(self.BotCount, self.Arena)
		for _, bot in ipairs(self.Bots) do
			table.insert(self.Participants, bot)
			table.insert(self.AllParticipants, bot)
		end
	end

	PillarService.Setup(self.Arena, self.Participants)
	self.Phase = "Starting"
	sendMatchStarted(self)
	sendScoreUpdate(self)

	if self.RunPractice and not self.Aborted then
		enterRound(self, 0, true)
	end
	for roundIndex = 1, Config.Game.TotalRounds do
		if self.Aborted then
			break
		end
		if not enterRound(self, roundIndex, false) then
			break
		end
	end

	if not self.Aborted and next(self.ActiveHumans) ~= nil then
		PillarService.HighlightWinners(self.Participants)
		local podiumEndsAt = now() + Config.Timing.PodiumTime
		local podiumToken = setPhase(self, "Podium")
		sendToHumans(self, "PodiumShow", {
			standings = ScoringService.GetStandings(self.Participants),
			endsAt = podiumEndsAt,
			canPlayAgain = true,
		})
		waitForCondition(self, podiumToken, podiumEndsAt, function()
			return allHumansChosePlayAgain(self)
		end)
	end

	for _, player in ipairs(self.HumanPlayers) do
		if player.Parent == Players then
			choices[player] = self.PlayAgainChoices[player] or "Leave"
		end
	end
	self.Phase = "Ended"
	return choices
end

return Match

```

## ScoreboardUI

**Script name:** ScoreboardUI
**Script type:** ModuleScript
**Exact location:** `StarterPlayer.StarterPlayerScripts.Controllers.ScoreboardUI`

```luau
-- SCRIPT NAME: ScoreboardUI
-- SCRIPT TYPE: ModuleScript
-- EXACT LOCATION: StarterPlayer.StarterPlayerScripts.Controllers.ScoreboardUI

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local ScoreboardUI = {}

local gui: ScreenGui? = nil
local scoreList: GuiObject? = nil
local rowTemplate: GuiObject? = nil
local localParticipantId: string? = nil
local rowsById: {[string]: GuiObject} = {}
local activeTweens: {Tween} = {}
local detachedLayout: UIListLayout? = nil
local renderToken = 0

local function findNamed(root: Instance?, names: {string}): Instance?
	if not root then
		return nil
	end
	for _, name in ipairs(names) do
		local object = root:FindFirstChild(name, true)
		if object then
			return object
		end
	end
	return nil
end

local function setText(root: Instance, names: {string}, text: string)
	local object = findNamed(root, names)
	if object and (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then
		object.Text = text
	end
end

local function cancelTweens()
	for _, tween in ipairs(activeTweens) do
		tween:Cancel()
	end
	table.clear(activeTweens)
end

local function restoreLayout()
	local layout = detachedLayout
	if layout then
		detachedLayout = nil
		if layout.Parent == nil and scoreList and scoreList.Parent then
			layout.Parent = scoreList
		end
	end
end

local function applyLocalHighlight(row: GuiObject, isLocal: boolean)
	if row:GetAttribute("ScoreboardBaseColor") == nil then
		row:SetAttribute("ScoreboardBaseColor", row.BackgroundColor3)
	end
	local baseColor = row:GetAttribute("ScoreboardBaseColor")
	if typeof(baseColor) == "Color3" then
		row.BackgroundColor3 = if isLocal then Color3.fromRGB(59, 54, 38) else baseColor
	end
	local stroke = row:FindFirstChildWhichIsA("UIStroke", true)
	if stroke then
		stroke.Thickness = if isLocal then 2 else 1
		stroke.Color = if isLocal then Color3.fromRGB(255, 215, 0) else Color3.fromRGB(90, 105, 125)
	end
end

local function removeAbsentRows(validIds: {[string]: boolean})
	for participantId, row in pairs(rowsById) do
		if not validIds[participantId] then
			row:Destroy()
			rowsById[participantId] = nil
		end
	end
end

local function copyAndSort(standings: any): {any}
	local result = {}
	if type(standings) ~= "table" then
		return result
	end
	for _, entry in ipairs(standings) do
		if type(entry) == "table" and type(entry.id) == "string" then
			table.insert(result, entry)
		end
	end
	table.sort(result, function(left, right)
		local leftScore = tonumber(left.score) or 0
		local rightScore = tonumber(right.score) or 0
		if leftScore ~= rightScore then
			return leftScore > rightScore
		end
		local leftRank = tonumber(left.rank) or math.huge
		local rightRank = tonumber(right.rank) or math.huge
		if leftRank ~= rightRank then
			return leftRank < rightRank
		end
		return tostring(left.name or "") < tostring(right.name or "")
	end)
	return result
end

local function targetPosition(index: number, row: GuiObject, layout: UIListLayout?): UDim2
	local parent = row.Parent
	local parentHeight = if parent and parent:IsA("GuiObject") then parent.AbsoluteSize.Y else 0
	local rowHeight = row.AbsoluteSize.Y
	if rowHeight <= 0 and parentHeight > 0 and rowTemplate then
		rowHeight = rowTemplate.Size.Y.Scale * parentHeight + rowTemplate.Size.Y.Offset
	end
	if rowHeight <= 0 then
		rowHeight = 36
	end
	local paddingPixels = 0
	if layout and parentHeight > 0 then
		paddingPixels = layout.Padding.Scale * parentHeight + layout.Padding.Offset
	end
	local yScale = if parentHeight > 0 then ((index - 1) * (rowHeight + paddingPixels)) / parentHeight else 0
	return UDim2.new(row.Position.X.Scale, row.Position.X.Offset, yScale, 0)
end

local function updateRow(row: GuiObject, entry: {[string]: any}, rank: number)
	row.LayoutOrder = rank
	row.Visible = true
	setText(row, { "RankLabel", "PlaceLabel" }, tostring(tonumber(entry.rank) or rank))
	setText(row, { "NameLabel", "PlayerNameLabel" }, tostring(entry.name or ""))
	setText(row, { "ScoreLabel", "PointsLabel" }, tostring(tonumber(entry.score) or 0))
	applyLocalHighlight(row, entry.id == localParticipantId)
end

function ScoreboardUI.Init(screenGui: ScreenGui)
	gui = screenGui
	local root = findNamed(gui, { "MatchHUD" }) or gui
	local list = findNamed(root, { "ScoreList" })
	local template = findNamed(gui, { "ScoreRowTemplate" })
	if list and list:IsA("GuiObject") then
		scoreList = list
	end
	if template and template:IsA("GuiObject") then
		rowTemplate = template
		rowTemplate.Visible = false
	end
	if not scoreList or not rowTemplate then
		warn(string.format("%s: ScoreboardUI requires MatchHUD.ScoreList and ScoreRowTemplate", Config.Game.DisplayName))
		return
	end
	setText(screenGui, { "ScoreboardTitle", "ScoreListTitle" }, string.format("%s — STANDINGS", Config.Game.DisplayName))
	local layout = scoreList:FindFirstChildWhichIsA("UIListLayout")
	if not layout then
		warn(string.format("%s: ScoreList needs a UIListLayout", Config.Game.DisplayName))
	else
		layout.SortOrder = Enum.SortOrder.LayoutOrder
	end
end

function ScoreboardUI.OnMatchStarted(payload: {[string]: any})
	localParticipantId = if type(payload.you) == "string" then payload.you else nil
end

function ScoreboardUI.OnScoreUpdate(payload: {[string]: any})
	if not scoreList or not rowTemplate or type(payload) ~= "table" then
		return
	end
	local standings = copyAndSort(payload.standings)
	if #standings == 0 then
		return
	end

	renderToken += 1
	local token = renderToken
	cancelTweens()
	restoreLayout()
	local layout = scoreList:FindFirstChildWhichIsA("UIListLayout")
	if layout then
		detachedLayout = layout
		layout.Parent = nil
	end

	local validIds: {[string]: boolean} = {}
	for _, entry in ipairs(standings) do
		validIds[entry.id] = true
	end
	removeAbsentRows(validIds)

	for index, entry in ipairs(standings) do
		local row = rowsById[entry.id]
		local isNew = row == nil
		local oldPosition: UDim2? = nil
		if not row then
			row = rowTemplate:Clone()
			row.Name = "ScoreRow_" .. entry.id
			row.Visible = true
			row.Parent = scoreList
			rowsById[entry.id] = row
		else
			oldPosition = row.Position
		end
		updateRow(row, entry, index)
		local destination = targetPosition(index, row, layout)
		if isNew then
			row.Position = UDim2.new(destination.X.Scale, destination.X.Offset, destination.Y.Scale, destination.Y.Offset - row.AbsoluteSize.Y * 0.2)
			row.BackgroundTransparency = 1
		else
			row.Position = oldPosition or row.Position
		end
		local tween = TweenService:Create(row, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = destination,
			BackgroundTransparency = if isNew then rowTemplate.BackgroundTransparency else row.BackgroundTransparency,
		})
		table.insert(activeTweens, tween)
		tween:Play()
	end

	task.delay(0.3, function()
		if token == renderToken then
			restoreLayout()
		end
	end)
end

function ScoreboardUI.OnMatchEnded(_payload: any?)
	renderToken += 1
	cancelTweens()
	for participantId, row in pairs(rowsById) do
		row:Destroy()
		rowsById[participantId] = nil
	end
	localParticipantId = nil
	restoreLayout()
end

return ScoreboardUI

```
