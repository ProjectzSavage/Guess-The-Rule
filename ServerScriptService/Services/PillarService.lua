local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Util = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Util"))
local PillarFx = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PillarFx"))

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

type PillarVisibilitySnapshot = {
	OriginalValues: {[Instance]: {[string]: any}},
	Tweens: {Tween},
	HiddenPillars: {BasePart},
}

type ParticipantState = {
	State: any,
	Participant: any,
	Pillar: PillarRecord,
	Left: boolean,
	CharacterAddedConnection: RBXScriptConnection?,
	AnimationConnection: RBXScriptConnection?,
	WaitThread: thread?,
	Growing: boolean,
	Bouncing: boolean,
	CurrentScore: number,
	BounceTweens: {Tween},
}

type ArenaState = {
	Arena: ArenaData,
	Pillars: {PillarRecord},
	Entries: {ParticipantState},
	ByParticipant: {[any]: ParticipantState},
	Connections: {RBXScriptConnection},
	AnchoredRoots: {[BasePart]: boolean},
	HighlightEmitters: {[ParticleEmitter]: boolean},
	Visibility: PillarVisibilitySnapshot,
	HighlightTask: thread?,
	HighlightToken: number,
	Cleaned: boolean,
	PendingGrowth: number,
	PendingBounces: number,
	CrownUpdatePending: boolean,
}

local stateByModel: {[Model]: ArenaState} = {}
local visibilityByModel: {[Model]: PillarVisibilitySnapshot} = {}
local updateLeaderCrowns: (ArenaState) -> ()
local startBounce: (ParticipantState, number) -> ()
local stateByParticipant: {[any]: ParticipantState} = {}

local function warnPillar(message: string)
	warn(string.format("%s: %s", displayName, message))
end

local function debugPillarFx(message: string)
	if Config.Debug and Config.Debug.PillarFx == true then
		print("[PillarFx] " .. message)
	end
end

local function saveOriginalValue(snapshot: PillarVisibilitySnapshot, instance: Instance, propertyName: string)
	local values = snapshot.OriginalValues[instance]
	if not values then
		values = {}
		snapshot.OriginalValues[instance] = values
	end
	if values[propertyName] ~= nil then return end
	local ok, value = pcall(function() return (instance :: any)[propertyName] end)
	if ok then values[propertyName] = value end
end

local function removeVisibilityTween(snapshot: PillarVisibilitySnapshot, tween: Tween)
	local index = table.find(snapshot.Tweens, tween)
	if index then table.remove(snapshot.Tweens, index) end
end

local function tweenPillarTransparency(snapshot: PillarVisibilitySnapshot, pillar: BasePart, target: number, duration: number, startAtOne: boolean)
	saveOriginalValue(snapshot, pillar, "Transparency")
	if duration <= 0 then
		pillar.Transparency = target
		return
	end
	if startAtOne then pillar.Transparency = 1 end
	local ok, tween = pcall(function()
		return TweenService:Create(pillar, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Transparency = target,
		})
	end)
	if not ok or not tween then
		pillar.Transparency = target
		return
	end
	table.insert(snapshot.Tweens, tween)
	tween.Completed:Once(function()
		removeVisibilityTween(snapshot, tween)
	end)
	local played = pcall(function() tween:Play() end)
	if not played then
		pcall(function() tween:Cancel() end)
		removeVisibilityTween(snapshot, tween)
		pillar.Transparency = target
	end
end

local function saveAndDisablePart(snapshot: PillarVisibilitySnapshot, part: BasePart)
	saveOriginalValue(snapshot, part, "Transparency")
	saveOriginalValue(snapshot, part, "CanCollide")
	saveOriginalValue(snapshot, part, "CanTouch")
	saveOriginalValue(snapshot, part, "CanQuery")
	part.Transparency = 1
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
end

local function hideUnusedPillar(snapshot: PillarVisibilitySnapshot, pillar: BasePart, fadeTime: number): boolean
	if pillar:GetAttribute("PillarFx") == true then return false end
	table.insert(snapshot.HiddenPillars, pillar)
	saveOriginalValue(snapshot, pillar, "Transparency")
	saveOriginalValue(snapshot, pillar, "CanCollide")
	saveOriginalValue(snapshot, pillar, "CanTouch")
	saveOriginalValue(snapshot, pillar, "CanQuery")
	pillar.CanCollide = false
	pillar.CanTouch = false
	pillar.CanQuery = false
	tweenPillarTransparency(snapshot, pillar, 1, fadeTime, false)
	for _, descendant in ipairs(pillar:GetDescendants()) do
		if descendant:GetAttribute("PillarFx") == true then continue end
		local typedDescendant = descendant :: any
		if descendant:IsA("Decal") or descendant:IsA("Texture") then
			saveOriginalValue(snapshot, descendant, "Transparency")
			typedDescendant.Transparency = 1
		elseif descendant:IsA("BillboardGui") or descendant:IsA("SurfaceGui") then
			saveOriginalValue(snapshot, descendant, "Enabled")
			typedDescendant.Enabled = false
		elseif descendant:IsA("ParticleEmitter") or descendant:IsA("Light") or descendant:IsA("Beam") or descendant:IsA("Trail") then
			saveOriginalValue(snapshot, descendant, "Enabled")
			typedDescendant.Enabled = false
		elseif descendant:IsA("BasePart") then
			saveAndDisablePart(snapshot, descendant)
		end
	end
	return true
end

local function revealUsedPillar(snapshot: PillarVisibilitySnapshot, pillar: BasePart, fadeTime: number)
	if fadeTime <= 0 or pillar:GetAttribute("PillarFx") == true then return end
	local originalTransparency = pillar.Transparency
	tweenPillarTransparency(snapshot, pillar, originalTransparency, fadeTime, true)
end

local function restorePillarVisibility(snapshot: PillarVisibilitySnapshot): number
	for _, tween in ipairs(table.clone(snapshot.Tweens)) do
		pcall(function() tween:Cancel() end)
	end
	table.clear(snapshot.Tweens)
	local restoredCount = #snapshot.HiddenPillars
	for instance, values in pairs(snapshot.OriginalValues) do
		if instance.Parent then
			for propertyName, value in pairs(values) do
				pcall(function() (instance :: any)[propertyName] = value end)
			end
		end
	end
	table.clear(snapshot.OriginalValues)
	table.clear(snapshot.HiddenPillars)
	return restoredCount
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
	if entry.Growing then
		entry.Growing = false
		PillarFx.StopGrow(entry.Pillar.Part)
		local state = entry.State :: ArenaState
		state.PendingGrowth = math.max(0, state.PendingGrowth - 1)
	end
	for _, tween in ipairs(entry.BounceTweens) do
		tween:Cancel()
	end
	table.clear(entry.BounceTweens)
	if entry.Bouncing then
		entry.Bouncing = false
		local state = entry.State :: ArenaState
		state.PendingBounces = math.max(0, state.PendingBounces - 1)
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
		Growing = false,
		Bouncing = false,
		CurrentScore = 0,
		BounceTweens = {},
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

	local fxCreated = 0
	for _, record in ipairs(state.Pillars) do
		local createdCount = record.Part:GetAttribute("PillarFxCreatedCount")
		if type(createdCount) == "number" then fxCreated += createdCount end
		PillarFx.Clear(record.Part)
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

	local restoredCount = restorePillarVisibility(state.Visibility)
	stateByModel[state.Arena.Model] = nil
	visibilityByModel[state.Arena.Model] = nil
	debugPillarFx(string.format("restored %d hidden pillars", restoredCount))
	if Config.Debug and Config.Debug.PillarFx == true then
		local leftover = 0
		for _, record in ipairs(state.Pillars) do
			for _, descendant in ipairs(record.Part:GetDescendants()) do
				if descendant:GetAttribute("PillarFx") == true then leftover += 1 end
			end
		end
		print(string.format("[PillarFx] cleanup created=%d", fxCreated))
		print(string.format("[PillarFx] cleanup leftover=%d", leftover))
	end
end

function PillarService.Setup(arena: ArenaData, participants: {any})
	local existingState = stateByModel[arena.Model]
	if existingState then
		cleanupArenaState(existingState)
	else
		local existingVisibility = visibilityByModel[arena.Model]
		if existingVisibility then
			local restoredCount = restorePillarVisibility(existingVisibility)
			visibilityByModel[arena.Model] = nil
			debugPillarFx(string.format("restored %d hidden pillars", restoredCount))
		end
	end

	local state: ArenaState = {
		Arena = arena,
		Pillars = {},
		Entries = {},
		ByParticipant = {},
		Connections = {},
		AnchoredRoots = {},
		HighlightEmitters = {},
		Visibility = {
			OriginalValues = {},
			Tweens = {},
			HiddenPillars = {},
		},
		HighlightTask = nil,
		HighlightToken = 0,
		Cleaned = false,
		PendingGrowth = 0,
		PendingBounces = 0,
		CrownUpdatePending = false,
	}

	local sortedPillars: {{Part: BasePart, OriginalIndex: number, Number: number?}} = {}
	for originalIndex, pillar in ipairs(arena.Pillars) do
		if pillar and pillar:IsA("BasePart") then
			local parsedNumber = string.match(pillar.Name, "Pillar_(%d+)")
			table.insert(sortedPillars, {
				Part = pillar,
				OriginalIndex = originalIndex,
				Number = if parsedNumber then tonumber(parsedNumber) else nil,
			})
		end
	end
	table.sort(sortedPillars, function(left, right)
		if left.Number ~= nil and right.Number ~= nil then
			if left.Number == right.Number then return left.OriginalIndex < right.OriginalIndex end
			return left.Number < right.Number
		end
		if left.Number ~= nil then return true end
		if right.Number ~= nil then return false end
		return left.OriginalIndex < right.OriginalIndex
	end)
	for _, item in ipairs(sortedPillars) do
		local pillar = item.Part
		PillarFx.Clear(pillar)
		pillar.Anchored = true
		local record = makePillarRecord(pillar)
		table.insert(state.Pillars, record)
		setPillarHeight(record, Config.Pillars.BaseHeight)
		setLabels(record, "", "0")
	end

	stateByModel[arena.Model] = state
	visibilityByModel[arena.Model] = state.Visibility
	if #participants > #state.Pillars then
		warnPillar(string.format(
			"arena %s has %d pillars but received %d participants; extra participants will not be assigned",
			tostring(arena.Name),
			#state.Pillars,
			#participants
		))
	end

	local usedCount = math.min(#participants, #state.Pillars)
	local fadeTime = math.max(0, tonumber(Config.Pillars.HideFadeTime) or 0)
	local hiddenNames = {}
	for index, record in ipairs(state.Pillars) do
		if index <= usedCount then
			revealUsedPillar(state.Visibility, record.Part, fadeTime)
		elseif Config.Pillars.HideUnused == true and hideUnusedPillar(state.Visibility, record.Part, fadeTime) then
			table.insert(hiddenNames, record.Part.Name)
		end
	end
	if #hiddenNames > 0 then
		debugPillarFx(string.format("hidden unused pillars: %s (used=%d)", table.concat(hiddenNames, ", "), usedCount))
	end

	for index, participant in ipairs(participants) do
		local record = state.Pillars[index]
		if not record then
			break
		end
		addParticipantEntry(state, participant, record)
	end
	if Config.Debug and Config.Debug.PillarFx == true then
		print(string.format("[PillarFx] setup pillars=%d participants=%d", #state.Pillars, #participants))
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
updateLeaderCrowns = function(state: ArenaState)
	if state.Cleaned then return end
	local highestScore = 0
	for _, entry in ipairs(state.Entries) do
		local score = if type(entry.Participant.Score) == "number" then entry.Participant.Score else 0
		if not entry.Left and entry.Pillar.Part.Parent and score > highestScore then
			highestScore = score
		end
	end
	for _, record in ipairs(state.Pillars) do
		local entry: ParticipantState? = nil
		for _, candidate in ipairs(state.Entries) do
			if candidate.Pillar == record then entry = candidate; break end
		end
		local score = if entry and type(entry.Participant.Score) == "number" then entry.Participant.Score else 0
		local isLeader = highestScore > 0 and entry ~= nil and not entry.Left and score == highestScore
		local character = if entry and not entry.Left then getParticipantModel(entry.Participant) else nil
		local head = if character then character:FindFirstChild("Head") else nil
		if not head and character then head = character:FindFirstChild("HumanoidRootPart") end
		PillarFx.SetCrown(record.Part, isLeader, score, if head and head:IsA("BasePart") then head else nil)
	end
end

local function resolveEasingStyle(value: any, fallback: Enum.EasingStyle): Enum.EasingStyle
	local ok, result = pcall(function()
		if typeof(value) == "EnumItem" then return value end
		if type(value) == "string" then return Enum.EasingStyle[value] end
		return nil
	end)
	if ok and typeof(result) == "EnumItem" and result.EnumType == Enum.EasingStyle then
		return result
	end
	return fallback
end

local function resolveEasingDirection(value: any, fallback: Enum.EasingDirection): Enum.EasingDirection
	local ok, result = pcall(function()
		if typeof(value) == "EnumItem" then return value end
		if type(value) == "string" then return Enum.EasingDirection[value] end
		return nil
	end)
	if ok and typeof(result) == "EnumItem" and result.EnumType == Enum.EasingDirection then
		return result
	end
	return fallback
end

startBounce = function(entry: ParticipantState, targetHeight: number)
	local config = Config.PillarFx
	local bounceConfig = config and config.Bounce
	if not config or config.Enabled ~= true or not bounceConfig or bounceConfig.Enabled ~= true then return end
	local requestedTime = math.max(0, tonumber(bounceConfig.Time) or 0)
	local growHoldCap = math.max(0, (tonumber(Config.Timing.GrowHold) or 0) - 0.2)
	local duration = math.min(requestedTime, growHoldCap)
	local bounceHeight = math.max(0, tonumber(bounceConfig.Height) or 0)
	if duration <= 0 or bounceHeight <= 0 then return end
	local state = entry.State :: ArenaState
	local part = entry.Pillar.Part
	local peakHeight = targetHeight + bounceHeight
	local squashConfig = bounceConfig.SquashStretch or {}
	local squashEnabled = squashConfig.Enabled == true
	local stretchWidth = if squashEnabled then math.max(0.01, tonumber(squashConfig.StretchWidth) or 1.04) else 1
	local squashWidth = if squashEnabled then math.max(0.01, tonumber(squashConfig.SquashWidth) or 0.96) else 1
	local function goals(height: number, widthScale: number): {[string]: any}
		return {
			Size = Vector3.new(entry.Pillar.BaseSize.X * widthScale, height, entry.Pillar.BaseSize.Z * widthScale),
			CFrame = CFrame.new(entry.Pillar.X, entry.Pillar.BottomY + height / 2, entry.Pillar.Z) * entry.Pillar.Rotation,
		}
	end
	local function runPhase(phaseIndex: number)
		if state.Cleaned or entry.Left or not entry.Bouncing then return end
		local phaseTime = if phaseIndex == 3 then duration * 0.2 else duration * 0.4
		local phaseGoals = if phaseIndex == 1 then goals(peakHeight, stretchWidth)
			elseif phaseIndex == 2 then goals(targetHeight, squashWidth)
			else goals(targetHeight, 1)
		local phaseEasing = if phaseIndex == 2 then resolveEasingStyle(bounceConfig.SettleEasing, Enum.EasingStyle.Quad)
			else resolveEasingStyle(bounceConfig.RiseEasing, Enum.EasingStyle.Quad)
		local phaseDirection = if phaseIndex == 2 then Enum.EasingDirection.In else Enum.EasingDirection.Out
		local tween = TweenService:Create(part, TweenInfo.new(phaseTime, phaseEasing, phaseDirection), phaseGoals)
		table.insert(entry.BounceTweens, tween)
		tween.Completed:Once(function(playbackState)
			if playbackState ~= Enum.PlaybackState.Completed or state.Cleaned or entry.Left or not entry.Bouncing then return end
			if phaseIndex < 3 then
				runPhase(phaseIndex + 1)
				return
			end
			setPillarHeight(entry.Pillar, targetHeight)
			if entry.AnimationConnection then entry.AnimationConnection:Disconnect(); entry.AnimationConnection = nil end
			table.clear(entry.BounceTweens)
			entry.Bouncing = false
			state.PendingBounces = math.max(0, state.PendingBounces - 1)
			PillarService.PlaceCharacter(entry.Participant)
			if state.PendingGrowth == 0 and state.PendingBounces == 0 and state.CrownUpdatePending then
				state.CrownUpdatePending = false
				updateLeaderCrowns(state)
			end
		end)
		tween:Play()
	end
	entry.Bouncing = true
	state.PendingBounces += 1
	debugPillarFx(string.format("bounce %s peak=%.3f final=%.3f duration=%.3f", part.Name, peakHeight, targetHeight, duration))
	entry.AnimationConnection = part:GetPropertyChangedSignal("Size"):Connect(function()
		if entry.Bouncing and not state.Cleaned and not entry.Left then
			PillarService.PlaceCharacter(entry.Participant)
		end
	end)
	runPhase(1)
end

function PillarService.SetScore(participant: any, score: number, animate: boolean)
	local entry = stateByParticipant[participant]
	local participantName = if participant and participant.Name ~= nil then tostring(participant.Name) else "unknown"
	if not entry then
		debugPillarFx("setscore early no entry " .. participantName)
		return
	end
	if entry.Left then
		debugPillarFx("setscore early left " .. participantName)
		return
	end
	if entry.Pillar.Part.Parent == nil then
		debugPillarFx("setscore early no parent " .. participantName)
		return
	end

	local safeScore = Util.clamp(score, 0, Config.Pillars.MaxScore)
	local scoreGain = math.abs(safeScore - entry.CurrentScore)
	entry.CurrentScore = safeScore
	local targetHeight = Util.clamp(
		Config.Pillars.BaseHeight + safeScore * Config.Pillars.StudsPerPoint,
		Config.Pillars.BaseHeight,
		Config.Pillars.MaxHeight
	)
	setLabels(entry.Pillar, tostring(participant.Name or ""), tostring(math.floor(safeScore)))
	disconnectAnimation(entry)

	local startHeight = entry.Pillar.Part.Size.Y
	local growTime = math.max(0, tonumber(Config.Pillars.GrowTime) or 0)
	local maxRound = math.max(0.001, tonumber(Config.Scoring.MaxRound) or 1)
	local studsPerPoint = math.max(0, tonumber(Config.Pillars.StudsPerPoint) or 0)
	local totalGainStuds = maxRound * studsPerPoint
	local gainStuds = scoreGain * studsPerPoint
	local gainFraction = if totalGainStuds > 0 then math.clamp(gainStuds / totalGainStuds, 0, 1) else 0
	local minFraction = math.clamp(tonumber(Config.Pillars.GrowMinFraction) or 0, 0, 1)
	if scoreGain > 0 then gainFraction = math.max(gainFraction, minFraction) end
	local duration = math.min(growTime, growTime * gainFraction)
	if not animate or duration == 0 or math.abs(targetHeight - startHeight) < 0.001 then
		debugPillarFx(string.format(
			"setscore noanim %s animate=%s start=%.3f target=%.3f",
			participantName,
			tostring(animate),
			startHeight,
			targetHeight
		))
		setPillarHeight(entry.Pillar, targetHeight)
		PillarService.PlaceCharacter(participant)
		if stateByParticipant[participant] == entry then
			local state = entry.State :: ArenaState
			if state.PendingGrowth == 0 and state.PendingBounces == 0 then
				state.CrownUpdatePending = false
				updateLeaderCrowns(state)
			else
				state.CrownUpdatePending = true
			end
		end
		return
	end

	local elapsed = 0
	local state = entry.State :: ArenaState
	state.PendingGrowth += 1
	entry.Growing = true
	if Config.PillarFx and Config.PillarFx.Enabled == true then
		debugPillarFx(string.format("grow start %s from %.3f to %.3f duration=%.3f gain=%.3f", entry.Pillar.Part.Name, startHeight, targetHeight, duration, scoreGain))
	end
	PillarFx.StartGrow(entry.Pillar.Part)
	entry.AnimationConnection = RunService.Heartbeat:Connect(function(deltaTime)
		local state = entry.State :: ArenaState
		if state.Cleaned or entry.Left or not entry.Pillar.Part.Parent then
			disconnectAnimation(entry)
			return
		end

		elapsed += deltaTime
		local rawAlpha = math.clamp(elapsed / duration, 0, 1)
		local easingStyle = resolveEasingStyle(Config.Pillars.GrowEasing, Enum.EasingStyle.Quad)
		local easingDirection = resolveEasingDirection(Config.Pillars.GrowDirection, Enum.EasingDirection.Out)
		local easingOk, easedResult = pcall(function()
			return TweenService:GetValue(rawAlpha, easingStyle, easingDirection)
		end)
		local easedAlpha = if easingOk and type(easedResult) == "number" then easedResult
			else TweenService:GetValue(rawAlpha, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local currentHeight = startHeight + (targetHeight - startHeight) * easedAlpha
		setPillarHeight(entry.Pillar, currentHeight)
		PillarService.PlaceCharacter(participant)

		if rawAlpha >= 1 then
			setPillarHeight(entry.Pillar, targetHeight)
			if entry.AnimationConnection then entry.AnimationConnection:Disconnect(); entry.AnimationConnection = nil end
			if entry.Growing then
				entry.Growing = false
				state.PendingGrowth = math.max(0, state.PendingGrowth - 1)
			end
			PillarFx.StopGrow(entry.Pillar.Part)
			PillarFx.Landed(entry.Pillar.Part)
			PillarService.PlaceCharacter(participant)
			startBounce(entry, targetHeight)
			if state.PendingGrowth == 0 then
				if state.PendingBounces == 0 then
					state.CrownUpdatePending = false
					updateLeaderCrowns(state)
				else
					state.CrownUpdatePending = true
				end
			end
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
	PillarFx.SetCrown(entry.Pillar.Part, false)
	local state = entry.State :: ArenaState
	if state.PendingGrowth == 0 and state.PendingBounces == 0 then
		state.CrownUpdatePending = false
		updateLeaderCrowns(state)
	else
		state.CrownUpdatePending = true
	end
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
	local winnerCount = 0
	if highestScore ~= nil then
		for _, participant in ipairs(participants) do
			local entry = stateByParticipant[participant]
			local score = if type(participant.Score) == "number" then participant.Score else 0
			if entry and not entry.Left and score == highestScore then
				winnerCount += 1
			end
		end
	end
	debugPillarFx(string.format("highlight winners count=%d", winnerCount))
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
				PillarFx.Confetti(entry.Pillar.Part)
				entry.Pillar.Part.Material = Enum.Material.Neon
				entry.Pillar.Part.Color = Config.Pillars.WinnerColor
				for _, descendant in ipairs(entry.Pillar.Part:GetDescendants()) do
					if descendant:IsA("ParticleEmitter") and descendant:GetAttribute("PillarFx") ~= true then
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

	local fxCreated = 0
	local fxPillars: {BasePart} = {}
	for _, pillar in ipairs(arena.Pillars or {}) do
		if pillar and pillar:IsA("BasePart") then
			local createdCount = pillar:GetAttribute("PillarFxCreatedCount")
			if type(createdCount) == "number" then fxCreated += createdCount end
			table.insert(fxPillars, pillar)
			PillarFx.Clear(pillar)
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

	local restoredCount = 0
	local visibility = visibilityByModel[arena.Model]
	if visibility then
		restoredCount = restorePillarVisibility(visibility)
		visibilityByModel[arena.Model] = nil
	end
	debugPillarFx(string.format("restored %d hidden pillars", restoredCount))

	if Config.Debug and Config.Debug.PillarFx == true then
		local leftover = 0
		for _, pillar in ipairs(fxPillars) do
			for _, descendant in ipairs(pillar:GetDescendants()) do
				if descendant:GetAttribute("PillarFx") == true then leftover += 1 end
			end
		end
		print(string.format("[PillarFx] cleanup created=%d", fxCreated))
		print(string.format("[PillarFx] cleanup leftover=%d", leftover))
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

if Config.Debug and Config.Debug.PillarFx == true then
	print("[PillarFx] PillarService loaded")
end

return PillarService
