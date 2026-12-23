-- SCRIPT NAME: PillarService
-- SCRIPT TYPE: ModuleScript
-- EXACT LOCATION: ServerScriptService.Services.PillarService
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Util = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Util"))

local PillarService = {}
local displayName = Config.Game.DisplayName
local rootWaitTimeout = 5

type ArenaData = {
	Model: Model,
	Name: string,
	Pillars: {BasePart},
	CameraPoint: BasePart,
	InUse: boolean,
}

type PillarRecord = {
	Part: BasePart,
	BottomY: number,
	X: number,
	Z: number,
	Rotation: CFrame,
	BaseSize: Vector3,
	OriginalColor: Color3,
	OriginalMaterial: Enum.Material,
	NameLabel: TextLabel?,
	ScoreLabel: TextLabel?,
	OriginalNameTextColor: Color3?,
	OriginalScoreTextColor: Color3?,
}

type ParticipantState = {
	State: any,
	Participant: any,
	Pillar: PillarRecord,
	Left: boolean,
	CharacterAddedConnection: RBXScriptConnection?,
	AnimationConnection: RBXScriptConnection?,
	WaitThread: thread?,
}

type ArenaState = {
	Arena: ArenaData,
	Pillars: {PillarRecord},
	Entries: {ParticipantState},
	ByParticipant: {[any]: ParticipantState},
	Connections: {RBXScriptConnection},
	AnchoredRoots: {[BasePart]: boolean},
	HighlightEmitters: {[ParticleEmitter]: boolean},
	HighlightTask: thread?,
	HighlightToken: number,
	Cleaned: boolean,
}

local stateByModel: {[Model]: ArenaState} = {}
local stateByParticipant: {[any]: ParticipantState} = {}

local function warnPillar(message: string)
	warn(string.format("%s: %s", displayName, message))
end

local function getLabels(pillar: BasePart): (TextLabel?, TextLabel?)
	local nameTag = pillar:FindFirstChild("NameTag")
	if not nameTag or not nameTag:IsA("BillboardGui") then
		return nil, nil
	end

	local nameLabel = nameTag:FindFirstChild("NameLabel", true)
	local scoreLabel = nameTag:FindFirstChild("ScoreLabel", true)
	local nameTextLabel: TextLabel? = nil
	local scoreTextLabel: TextLabel? = nil
	if nameLabel and nameLabel:IsA("TextLabel") then
		nameTextLabel = nameLabel
	end
	if scoreLabel and scoreLabel:IsA("TextLabel") then
		scoreTextLabel = scoreLabel
	end
	return nameTextLabel, scoreTextLabel
end

local function makePillarRecord(pillar: BasePart): PillarRecord
	local nameLabel, scoreLabel = getLabels(pillar)
	if not nameLabel or not scoreLabel then
		warnPillar(string.format("pillar %s is missing NameTag.NameLabel or NameTag.ScoreLabel", pillar:GetFullName()))
	end
	return {
		Part = pillar,
		BottomY = pillar.Position.Y - pillar.Size.Y / 2,
		X = pillar.Position.X,
		Z = pillar.Position.Z,
		Rotation = pillar.CFrame.Rotation,
		BaseSize = pillar.Size,
		OriginalColor = pillar.Color,
		OriginalMaterial = pillar.Material,
		NameLabel = nameLabel,
		ScoreLabel = scoreLabel,
		OriginalNameTextColor = if nameLabel then nameLabel.TextColor3 else nil,
		OriginalScoreTextColor = if scoreLabel then scoreLabel.TextColor3 else nil,
	}
end

local function setPillarHeight(record: PillarRecord, height: number)
	local pillar = record.Part
	if not pillar.Parent then
		return
	end

	pillar.Size = Vector3.new(record.BaseSize.X, height, record.BaseSize.Z)
	pillar.CFrame = CFrame.new(record.X, record.BottomY + height / 2, record.Z) * record.Rotation
end

local function setLabels(record: PillarRecord, name: string, score: string)
	if record.NameLabel and record.NameLabel.Parent then
		record.NameLabel.Text = name
	end
	if record.ScoreLabel and record.ScoreLabel.Parent then
		record.ScoreLabel.Text = score
	end
end

local function cancelThread(threadToCancel: thread?)
	if threadToCancel then
		pcall(task.cancel, threadToCancel)
	end
end

local function disconnectAnimation(entry: ParticipantState)
	if entry.AnimationConnection then
		entry.AnimationConnection:Disconnect()
		entry.AnimationConnection = nil
	end
end

local function getParticipantModel(participant: any): Model?
	local player = participant.Player
	if typeof(player) == "Instance" and player.ClassName == "Player" then
		return (player :: Player).Character
	end

	local model = participant.Model
	if typeof(model) == "Instance" and model.ClassName == "Model" then
		return model :: Model
	end
	return nil
end

local function placeCharacter(entry: ParticipantState, suppliedModel: Model?)
	local state = entry.State :: ArenaState
	if state.Cleaned or entry.Left or not entry.Pillar.Part.Parent then
		return
	end

	local model = suppliedModel or getParticipantModel(entry.Participant)
	if not model or not model.Parent then
		return
	end

	local root = model:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		if entry.WaitThread then
			return
		end

		entry.WaitThread = task.spawn(function()
			local waitedRoot = model:WaitForChild("HumanoidRootPart", rootWaitTimeout)
			entry.WaitThread = nil
			if state.Cleaned or entry.Left or not model.Parent then
				return
			end
			if waitedRoot and waitedRoot:IsA("BasePart") then
				placeCharacter(entry, model)
			else
				warnPillar(string.format(
					"participant %s character did not receive HumanoidRootPart within %d seconds",
					tostring(entry.Participant.Name or "unknown"),
					rootWaitTimeout
				))
			end
		end)
		return
	end

	local rootPart = root :: BasePart
	if state.AnchoredRoots[rootPart] == nil then
		state.AnchoredRoots[rootPart] = rootPart.Anchored
	end
	rootPart.Anchored = true

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local hipHeight = if humanoid then humanoid.HipHeight else 0
	local heightOffset = hipHeight + rootPart.Size.Y / 2
	local pillarTop = entry.Pillar.BottomY + entry.Pillar.Part.Size.Y
	local position = Vector3.new(entry.Pillar.X, pillarTop + heightOffset, entry.Pillar.Z)
	local cameraPosition = state.Arena.CameraPoint.Position
	local lookAt = Vector3.new(cameraPosition.X, position.Y, cameraPosition.Z)
	if (lookAt - position).Magnitude < 0.001 then
		lookAt = position + Vector3.new(0, 0, -1)
	end

	local targetRootCFrame = CFrame.lookAt(position, lookAt)
	local pivotToRoot = model:GetPivot():ToObjectSpace(rootPart.CFrame)
	model:PivotTo(targetRootCFrame * pivotToRoot:Inverse())
	entry.Participant.Model = model
end

local function addParticipantEntry(state: ArenaState, participant: any, record: PillarRecord)
	local entry: ParticipantState = {
		State = state,
		Participant = participant,
		Pillar = record,
		Left = false,
		CharacterAddedConnection = nil,
		AnimationConnection = nil,
		WaitThread = nil,
	}

	table.insert(state.Entries, entry)
	state.ByParticipant[participant] = entry
	stateByParticipant[participant] = entry
	participant.PillarIndex = table.find(state.Pillars, record)
	setLabels(record, tostring(participant.Name or ""), "0")

	local player = participant.Player
	if typeof(player) == "Instance" and player.ClassName == "Player" then
		local typedPlayer = player :: Player
		entry.CharacterAddedConnection = typedPlayer.CharacterAdded:Connect(function(character)
			if state.Cleaned or entry.Left then
				return
			end
			cancelThread(entry.WaitThread)
			entry.WaitThread = nil
			placeCharacter(entry, character)
		end)
	end

	placeCharacter(entry, getParticipantModel(participant))
end

local function restoreHighlight(state: ArenaState)
	for _, record in ipairs(state.Pillars) do
		if record.Part.Parent then
			record.Part.Color = record.OriginalColor
			record.Part.Material = record.OriginalMaterial
		end
	end
	for emitter, wasEnabled in pairs(state.HighlightEmitters) do
		if emitter.Parent then
			emitter.Enabled = wasEnabled
		end
	end
	table.clear(state.HighlightEmitters)
end

local function cancelHighlightTask(state: ArenaState)
	cancelThread(state.HighlightTask)
	state.HighlightTask = nil
	state.HighlightToken += 1
end

local function cleanupArenaState(state: ArenaState)
	if state.Cleaned then
		return
	end
	state.Cleaned = true
	cancelHighlightTask(state)
	restoreHighlight(state)

	for _, connection in ipairs(state.Connections) do
		connection:Disconnect()
	end
	table.clear(state.Connections)

	for _, entry in ipairs(state.Entries) do
		disconnectAnimation(entry)
		if entry.CharacterAddedConnection then
			entry.CharacterAddedConnection:Disconnect()
			entry.CharacterAddedConnection = nil
		end
		cancelThread(entry.WaitThread)
		entry.WaitThread = nil
		if stateByParticipant[entry.Participant] == entry then
			stateByParticipant[entry.Participant] = nil
		end
		entry.Participant.PillarIndex = nil
	end

	for root, wasAnchored in pairs(state.AnchoredRoots) do
		if root.Parent then
			root.Anchored = wasAnchored
		end
	end
	table.clear(state.AnchoredRoots)

	for _, record in ipairs(state.Pillars) do
		if record.Part.Parent then
			setPillarHeight(record, Config.Pillars.BaseHeight)
			setLabels(record, "", "0")
		end
		if record.NameLabel and record.NameLabel.Parent and record.OriginalNameTextColor then
			record.NameLabel.TextColor3 = record.OriginalNameTextColor
		end
		if record.ScoreLabel and record.ScoreLabel.Parent and record.OriginalScoreTextColor then
			record.ScoreLabel.TextColor3 = record.OriginalScoreTextColor
		end
	end

	stateByModel[state.Arena.Model] = nil
end

function PillarService.Setup(arena: ArenaData, participants: {any})
	local existingState = stateByModel[arena.Model]
	if existingState then
		cleanupArenaState(existingState)
	end

	local state: ArenaState = {
		Arena = arena,
		Pillars = {},
		Entries = {},
		ByParticipant = {},
		Connections = {},
		AnchoredRoots = {},
		HighlightEmitters = {},
		HighlightTask = nil,
		HighlightToken = 0,
		Cleaned = false,
	}

	for _, pillar in ipairs(arena.Pillars) do
		if pillar and pillar:IsA("BasePart") then
			pillar.Anchored = true
			local record = makePillarRecord(pillar)
			table.insert(state.Pillars, record)
			setPillarHeight(record, Config.Pillars.BaseHeight)
			setLabels(record, "", "0")
		end
	end

	stateByModel[arena.Model] = state
	if #participants > #state.Pillars then
		warnPillar(string.format(
			"arena %s has %d pillars but received %d participants; extra participants will not be assigned",
			tostring(arena.Name),
			#state.Pillars,
			#participants
		))
	end

	for index, participant in ipairs(participants) do
		local record = state.Pillars[index]
		if not record then
			break
		end
		addParticipantEntry(state, participant, record)
	end
end

function PillarService.PlaceCharacter(participant: any)
	local entry = stateByParticipant[participant]
	if entry then
		placeCharacter(entry, nil)
	end
end

--[[
Absolute height examples using the configured scale:
0 points = 4 studs, 100 points ≈ 7.714 studs, and 700 points = 30 studs.
]]
function PillarService.SetScore(participant: any, score: number, animate: boolean)
	local entry = stateByParticipant[participant]
	if not entry or entry.Left or entry.Pillar.Part.Parent == nil then
		return
	end

	local safeScore = Util.clamp(score, 0, Config.Pillars.MaxScore)
	local targetHeight = Util.clamp(
		Config.Pillars.BaseHeight + safeScore * Config.Pillars.StudsPerPoint,
		Config.Pillars.BaseHeight,
		Config.Pillars.MaxHeight
	)
	setLabels(entry.Pillar, tostring(participant.Name or ""), tostring(math.floor(safeScore)))
	disconnectAnimation(entry)

	local startHeight = entry.Pillar.Part.Size.Y
	local duration = math.max(0, Config.Pillars.GrowTime)
	if not animate or duration == 0 or math.abs(targetHeight - startHeight) < 0.001 then
		setPillarHeight(entry.Pillar, targetHeight)
		PillarService.PlaceCharacter(participant)
		return
	end

	local elapsed = 0
	entry.AnimationConnection = RunService.Heartbeat:Connect(function(deltaTime)
		local state = entry.State :: ArenaState
		if state.Cleaned or entry.Left or not entry.Pillar.Part.Parent then
			disconnectAnimation(entry)
			return
		end

		elapsed += deltaTime
		local rawAlpha = math.clamp(elapsed / duration, 0, 1)
		local easedAlpha = TweenService:GetValue(rawAlpha, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local currentHeight = startHeight + (targetHeight - startHeight) * easedAlpha
		setPillarHeight(entry.Pillar, currentHeight)
		PillarService.PlaceCharacter(participant)

		if rawAlpha >= 1 then
			setPillarHeight(entry.Pillar, targetHeight)
			disconnectAnimation(entry)
			PillarService.PlaceCharacter(participant)
		end
	end)
end

function PillarService.MarkLeft(participant: any)
	local entry = stateByParticipant[participant]
	if not entry then
		return
	end

	entry.Left = true
	disconnectAnimation(entry)
	cancelThread(entry.WaitThread)
	entry.WaitThread = nil
	if entry.CharacterAddedConnection then
		entry.CharacterAddedConnection:Disconnect()
		entry.CharacterAddedConnection = nil
	end

	local grey = Config.Pillars.LeftNameTagColor
	if entry.Pillar.NameLabel and entry.Pillar.NameLabel.Parent then
		entry.Pillar.NameLabel.TextColor3 = grey
	end
	if entry.Pillar.ScoreLabel and entry.Pillar.ScoreLabel.Parent then
		entry.Pillar.ScoreLabel.TextColor3 = grey
	end
	local model = getParticipantModel(participant)
	local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		root.Anchored = false
	end
end

function PillarService.HighlightWinners(participants: {any})
	local highestScore: number? = nil
	for _, participant in ipairs(participants) do
		local entry = stateByParticipant[participant]
		local score = if type(participant.Score) == "number" then participant.Score else 0
		if entry and not entry.Left and (highestScore == nil or score > highestScore) then
			highestScore = score
		end
	end
	if highestScore == nil then
		return
	end

	local states: {[Model]: ArenaState} = {}
	for _, participant in ipairs(participants) do
		local score = if type(participant.Score) == "number" then participant.Score else 0
		local entry = stateByParticipant[participant]
		if score == highestScore and entry and not entry.Left then
			local state = entry.State :: ArenaState
			if not state.Cleaned then
				states[state.Arena.Model] = state
			end
		end
	end

	for _, state in pairs(states) do
		cancelHighlightTask(state)
		restoreHighlight(state)
		for _, participant in ipairs(participants) do
			local score = if type(participant.Score) == "number" then participant.Score else 0
			local entry = stateByParticipant[participant]
			if score == highestScore and entry and not entry.Left and entry.State == state and entry.Pillar.Part.Parent then
				entry.Pillar.Part.Material = Enum.Material.Neon
				entry.Pillar.Part.Color = Config.Pillars.WinnerColor
				for _, descendant in ipairs(entry.Pillar.Part:GetDescendants()) do
					if descendant:IsA("ParticleEmitter") then
						state.HighlightEmitters[descendant] = descendant.Enabled
						descendant.Enabled = true
					end
				end
			end
		end

		local token = state.HighlightToken
		state.HighlightTask = task.delay(Config.Pillars.HighlightDuration, function()
			if state.Cleaned or state.HighlightToken ~= token then
				return
			end
			state.HighlightTask = nil
			restoreHighlight(state)
		end)
	end
end

function PillarService.Cleanup(arena: ArenaData, _participants: {any})
	local state = stateByModel[arena.Model]
	if state then
		cleanupArenaState(state)
		return
	end

	for _, pillar in ipairs(arena.Pillars or {}) do
		if pillar and pillar:IsA("BasePart") then
			local bottomY = pillar.Position.Y - pillar.Size.Y / 2
			local rotation = pillar.CFrame.Rotation
			pillar.Anchored = true
			pillar.Size = Vector3.new(pillar.Size.X, Config.Pillars.BaseHeight, pillar.Size.Z)
			pillar.CFrame = CFrame.new(pillar.Position.X, bottomY + Config.Pillars.BaseHeight / 2, pillar.Position.Z) * rotation
			local nameLabel, scoreLabel = getLabels(pillar)
			if nameLabel then
				nameLabel.Text = ""
			end
			if scoreLabel then
				scoreLabel.Text = "0"
			end
		end
	end

	for _, participant in ipairs(_participants) do
		local model = getParticipantModel(participant)
		local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then
			root.Anchored = false
		end
		participant.PillarIndex = nil
		stateByParticipant[participant] = nil
	end
end

return PillarService
