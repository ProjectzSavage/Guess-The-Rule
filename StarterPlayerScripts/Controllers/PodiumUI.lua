--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local NOOP_ANIMATION: (...any) -> any = function(...: any): any
	return nil
end
local UIAnimator: any = setmetatable({}, {
	__index = function(_self: any, _key: string): (...any) -> any
		return NOOP_ANIMATION
	end,
})
local PodiumUI = {}

local gui: ScreenGui? = nil
local uiController: any = nil
local soundController: any = nil
local remotes: {[string]: RemoteEvent} = {}
local connections: {RBXScriptConnection} = {}
local rowClones: {GuiObject} = {}
local confettiParticles: {GuiObject} = {}
local animatedTargets: {Instance} = {}
local animatedTargetSet: {[Instance]: boolean} = {}
local basePlacePositions: {[GuiObject]: UDim2} = {}
local winnerNameLabel: TextLabel? = nil
local winnerBaseColor: Color3? = nil
local localParticipantId: string? = nil
local currentMode: string? = nil
local canPlayAgain = false
local choiceSent = false
local riseToken = 0
local timerToken = 0
local confettiToken = 0
local winnerPulseToken = 0
local random = Random.new()

local function findNamed(root: Instance?, names: {string}): Instance?
	if not root then return nil end
	if table.find(names, root.Name) then return root end
	for _, name in ipairs(names) do
		local found = root:FindFirstChild(name, true)
		if found then return found end
	end
	return nil
end

local function podiumScreen(): Instance?
	return findNamed(gui, { "PodiumScreen", "Podium" }) or gui
end

local function findPodiumElement(names: {string}): Instance?
	return findNamed(podiumScreen(), names)
end

local function track(object: Instance?)
	if object and not animatedTargetSet[object] then
		animatedTargetSet[object] = true
		table.insert(animatedTargets, object)
	end
end

local function clearAnimatedTargets()
	for _, object in ipairs(animatedTargets) do
		if object.Parent then UIAnimator.Clear(object) end
	end
	table.clear(animatedTargets)
	table.clear(animatedTargetSet)
end

local function setText(root: Instance?, names: {string}, text: string, animate: boolean?)
	local object = findNamed(root, names)
	if not object and root and (root:IsA("TextLabel") or root:IsA("TextButton") or root:IsA("TextBox")) then object = root end
	if not object or not (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then return nil end
	if animate and object.Text ~= text then
		track(object)
		UIAnimator.FadeText(object, text)
	else
		object.Text = text
	end
	return object
end

local function setPodiumText(names: {string}, text: string, animate: boolean?)
	return setText(podiumScreen(), names, text, animate)
end

local function setVisible(names: {string}, visible: boolean)
	local object = findPodiumElement(names)
	if object and object:IsA("GuiObject") then object.Visible = visible end
end

local function setButtonEnabled(button: GuiButton?, enabled: boolean)
	if button then
		button.Active = enabled
		button.AutoButtonColor = enabled
	end
end

local function playSound(name: string)
	if soundController and type(soundController.Play) == "function" then soundController.Play(name) end
end

local function clearConnections()
	for _, connection in ipairs(connections) do connection:Disconnect() end
	table.clear(connections)
end

local function clearRows()
	for _, row in ipairs(rowClones) do
		if row.Parent then
			UIAnimator.Clear(row)
			row:Destroy()
		end
	end
	table.clear(rowClones)
end

local function clearConfetti()
	confettiToken += 1
	for _, particle in ipairs(confettiParticles) do
		if particle.Parent then
			UIAnimator.Clear(particle)
			particle:Destroy()
		end
	end
	table.clear(confettiParticles)
end

local function getSortedStandings(standings: any): {any}
	local result = {}
	if type(standings) ~= "table" then return result end
	for _, entry in ipairs(standings) do
		if type(entry) == "table" and type(entry.id) == "string" then table.insert(result, entry) end
	end
	table.sort(result, function(left, right)
		local leftRank = tonumber(left.rank) or math.huge
		local rightRank = tonumber(right.rank) or math.huge
		if leftRank ~= rightRank then return leftRank < rightRank end
		local leftScore = tonumber(left.score) or 0
		local rightScore = tonumber(right.score) or 0
		if leftScore ~= rightScore then return leftScore > rightScore end
		return tostring(left.name or "") < tostring(right.name or "")
	end)
	return result
end

local function fillPlace(rank: number, entry: {[string]: any}?)
	local place = findPodiumElement({ "Place" .. tostring(rank) })
	if not place or not place:IsA("GuiObject") then return end
	place.Visible = entry ~= nil
	if not entry then return end
	track(place)
	setText(place, { "NameLabel", "PlayerNameLabel", "NameText" }, tostring(entry.name or ""))
	setText(place, { "ScoreLabel", "PointsLabel", "ScoreText" }, tostring(tonumber(entry.score) or 0))
	setText(place, { "RankLabel", "PlaceLabel" }, tostring(tonumber(entry.rank) or rank))
	if place:IsA("TextLabel") or place:IsA("TextButton") then place.Text = tostring(entry.name or "") end
	local stroke = place:FindFirstChildWhichIsA("UIStroke", true)
	if stroke then
		local isLocal = entry.id == localParticipantId
		stroke.Color = if isLocal then Config.Podium.LocalHighlightColor else Config.Podium.DefaultStrokeColor
		stroke.Thickness = if isLocal then 3 else 1
	end
end

local function capturePlacePosition(place: GuiObject): UDim2
	local base = basePlacePositions[place]
	if not base then
		base = place.Position
		basePlacePositions[place] = base
	end
	return base
end

local function risePlaces(token: number)
	local placeNames = { "Place3", "Place2", "Place1" }
	local objects: {Instance} = {}
	local positionTargets: {[Instance]: {From: UDim2, To: UDim2}} = {}
	for _, name in ipairs(placeNames) do
		local place = findPodiumElement({ name })
		if place and place:IsA("GuiObject") and place.Visible then
			local target = capturePlacePosition(place)
			local from = UDim2.new(target.X.Scale, target.X.Offset, target.Y.Scale, target.Y.Offset + Config.Podium.RiseOffset)
			table.insert(objects, place)
			positionTargets[place] = { From = from, To = target }
		end
	end
	local stagger = Config.UI.Stagger.Max / 2
	UIAnimator.Stagger(objects, {
		Step = stagger,
		Max = Config.UI.Stagger.Max,
		PositionTargets = positionTargets,
		PositionDuration = Config.UI.Podium.RiseTime,
		PositionStyle = Config.UI.PopIn.Style,
		PositionDirection = Config.UI.PopIn.Direction,
	})
	for _, object in ipairs(objects) do track(object) end
	if token ~= riseToken then
		for _, object in ipairs(objects) do UIAnimator.Clear(object) end
	end
end

local function populateFullStandings(standings: {any})
	clearRows()
	local list = findPodiumElement({ "FullStandings" })
	local template = findNamed(gui, { "FullStandingRowTemplate", "StandingRowTemplate" })
	if not list or not list:IsA("GuiObject") or not template or not template:IsA("GuiObject") then
		warn(string.format("%s: PodiumUI requires PodiumScreen.FullStandings and FullStandingRowTemplate", Config.Game.DisplayName))
		return
	end
	for index, entry in ipairs(standings) do
		local row = template:Clone()
		row.Name = "StandingRow_" .. entry.id
		row.Visible = true
		row.LayoutOrder = index
		row.Parent = list
		table.insert(rowClones, row)
		track(row)
		setText(row, { "RankLabel", "PlaceLabel" }, tostring(tonumber(entry.rank) or index))
		setText(row, { "NameLabel", "PlayerNameLabel" }, tostring(entry.name or ""))
		setText(row, { "ScoreLabel", "PointsLabel" }, tostring(tonumber(entry.score) or 0))
		local stroke = row:FindFirstChildWhichIsA("UIStroke", true)
		local isLocal = entry.id == localParticipantId
		if isLocal then row.BackgroundColor3 = Config.Podium.LocalHighlightBackgroundColor end
		if stroke then
			stroke.Color = if isLocal then Config.Podium.LocalHighlightColor else Config.Podium.DefaultStrokeColor
			stroke.Thickness = if isLocal then 2 else 1
		end
	end
	UIAnimator.Stagger(rowClones :: {Instance})
end

local function startConfetti(token: number)
	local winner = findPodiumElement({ "Place1" })
	local container = findPodiumElement({ "ConfettiContainer" })
	local template = findNamed(gui, { "ConfettiParticleTemplate" })
	if not winner or not winner:IsA("GuiObject") or not container or not container:IsA("GuiObject") or not template or not template:IsA("GuiObject") then return end
	local containerPosition = container.AbsolutePosition
	local winnerCenter = winner.AbsolutePosition + winner.AbsoluteSize / 2
	local origin = winnerCenter - containerPosition
	local positions: {[Instance]: {From: UDim2, To: UDim2}} = {}
	for _ = 1, Config.Podium.ConfettiCount do
		if token ~= confettiToken then return end
		local particle = template:Clone()
		particle.Visible = true
		particle.AnchorPoint = Config.UI.Values.CenterAnchor
		particle.Position = UDim2.fromOffset(origin.X, origin.Y)
		particle.Rotation = random:NextNumber(-Config.Podium.ConfettiRotation, Config.Podium.ConfettiRotation)
		particle.Parent = container
		table.insert(confettiParticles, particle)
		track(particle)
		local destination = UDim2.fromOffset(
			origin.X + random:NextNumber(-Config.Podium.ConfettiHorizontalSpread, Config.Podium.ConfettiHorizontalSpread),
			origin.Y + random:NextNumber(0, Config.Podium.ConfettiVerticalTravel)
		)
		positions[particle] = { From = particle.Position, To = destination }
	end
	UIAnimator.Stagger(confettiParticles :: {Instance}, {
		PositionTargets = positions,
		PositionDuration = Config.UI.Podium.ConfettiDuration,
		PositionStyle = Config.UI.CardTween.Style,
		PositionDirection = Config.UI.CardTween.Direction,
		Step = Config.UI.Stagger.MobileStep,
		Max = Config.UI.Stagger.Max,
	})
	task.delay(Config.UI.Podium.ConfettiDuration + Config.UI.Stagger.Max, function()
		if token ~= confettiToken then return end
		for _, particle in ipairs(confettiParticles) do
			if particle.Parent then
				UIAnimator.Clear(particle)
				particle:Destroy()
			end
		end
		table.clear(confettiParticles)
	end)
end

local function startCountdown(endsAt: number)
	timerToken += 1
	local token = timerToken
	local lastSecond: number? = nil
	task.spawn(function()
		while token == timerToken do
			local remaining = math.max(0, endsAt - workspace:GetServerTimeNow())
			local second = math.ceil(remaining)
			if second ~= lastSecond then
				lastSecond = second
				setPodiumText({ "PodiumCountdown", "CountdownLabel", "TimerLabel" }, string.format("ENDING IN %d", second), true)
			end
			if remaining <= 0 then break end
			task.wait(math.min(Config.Podium.CountdownRefreshInterval, remaining))
		end
	end)
end

local function setChoiceButtonsEnabled(enabled: boolean)
	local againButton = findPodiumElement({ "PlayAgainButton", "AgainButton" })
	local leaveButton = findPodiumElement({ "LeaveButton", "PlayAgainLeaveButton", "PodiumLeaveButton", "LeaveMatchButton" })
	if againButton and againButton:IsA("GuiButton") then setButtonEnabled(againButton, enabled and canPlayAgain) end
	if leaveButton and leaveButton:IsA("GuiButton") then setButtonEnabled(leaveButton, enabled) end
end

local function stopWinnerPulse()
	winnerPulseToken += 1
	if winnerNameLabel and winnerBaseColor then winnerNameLabel.TextColor3 = winnerBaseColor end
	winnerNameLabel = nil
	winnerBaseColor = nil
end

local function startWinnerPulse()
	stopWinnerPulse()
	local place = findPodiumElement({ "Place1" })
	local nameLabel = if place then findNamed(place, { "NameLabel", "PlayerNameLabel", "NameText" }) else nil
	if not nameLabel or not nameLabel:IsA("TextLabel") then return end
	winnerNameLabel = nameLabel
	winnerBaseColor = nameLabel.TextColor3
	nameLabel.TextColor3 = Config.Podium.LocalHighlightColor
	track(nameLabel)
	if Config.UI.ReducedMotion or Config.UI.Enabled ~= true then return end
	local token = winnerPulseToken
	local interval = Config.UI.PopIn.Time + Config.UI.Stagger.Max
	local function loop()
		task.delay(interval, function()
			if token ~= winnerPulseToken or not nameLabel.Parent or not nameLabel.Visible then return end
			UIAnimator.Pulse(nameLabel)
			loop()
		end)
	end
	UIAnimator.Pulse(nameLabel)
	loop()
end

local function setChoiceButtonsVisible(visible: boolean)
	local again = findPodiumElement({ "PlayAgainButton", "AgainButton" })
	local leave = findPodiumElement({ "LeaveButton", "PlayAgainLeaveButton", "PodiumLeaveButton", "LeaveMatchButton" })
	if again and again:IsA("GuiButton") then again.Visible = visible and canPlayAgain end
	if leave and leave:IsA("GuiButton") then leave.Visible = visible end
	if visible then
		local buttons: {Instance} = {}
		if again and again:IsA("GuiButton") and canPlayAgain then track(again); table.insert(buttons, again) end
		if leave and leave:IsA("GuiButton") then track(leave); table.insert(buttons, leave) end
		UIAnimator.Stagger(buttons, { Step = Config.UI.Stagger.Max / 2, Max = Config.UI.Stagger.Max })
	end
end

local function choose(choice: string)
	if choiceSent or (choice == "Again" and not canPlayAgain) then return end
	local remote = remotes.PlayAgainChoice
	if not remote then
		warn(string.format("%s: PlayAgainChoice remote is unavailable", Config.Game.DisplayName))
		return
	end
	choiceSent = true
	remote:FireServer({ choice = choice })
	local chosenNames = if choice == "Again" then { "PlayAgainButton", "AgainButton" } else { "LeaveButton", "PlayAgainLeaveButton", "PodiumLeaveButton", "LeaveMatchButton" }
	local chosen = findPodiumElement(chosenNames)
	if chosen and chosen:IsA("TextButton") then
		track(chosen)
		setButtonEnabled(chosen, false)
		chosen.Text = "Waiting…"
		UIAnimator.Pulse(chosen)
	end
	setChoiceButtonsEnabled(false)
end

local function bindButtons()
	local againButton = findPodiumElement({ "PlayAgainButton", "AgainButton" })
	if againButton and againButton:IsA("GuiButton") then
		UIAnimator.BindButton(againButton)
		table.insert(connections, againButton.Activated:Connect(function()
			if not choiceSent then playSound("Click"); choose("Again") end
		end))
	end
	local leaveButton = findPodiumElement({ "LeaveButton", "PlayAgainLeaveButton", "PodiumLeaveButton", "LeaveMatchButton" })
	if leaveButton and leaveButton:IsA("GuiButton") then
		UIAnimator.BindButton(leaveButton)
		table.insert(connections, leaveButton.Activated:Connect(function()
			if not choiceSent then playSound("Click"); choose("Leave") end
		end))
	end
end

function PodiumUI.SetDependencies(uiControllerModule: any, soundControllerModule: any)
	uiController = uiControllerModule
	soundController = soundControllerModule
end

function PodiumUI.SetRemotes(remoteMap: {[string]: RemoteEvent})
	remotes = remoteMap
end

function PodiumUI.SetUIAnimator(animator: any)
	if type(animator) == "table" then UIAnimator = animator end
end

function PodiumUI.Init(screenGui: ScreenGui)
	clearConnections()
	clearRows()
	clearConfetti()
	clearAnimatedTargets()
	gui = screenGui
	local template = findNamed(gui, { "FullStandingRowTemplate", "StandingRowTemplate" })
	if template and template:IsA("GuiObject") then template.Visible = false end
	local confettiTemplate = findNamed(gui, { "ConfettiParticleTemplate" })
	if confettiTemplate and confettiTemplate:IsA("GuiObject") then confettiTemplate.Visible = false end
	bindButtons()
	setChoiceButtonsVisible(false)
end

function PodiumUI.OnMatchStarted(payload: {[string]: any})
	if type(payload) ~= "table" then return end
	localParticipantId = if type(payload.you) == "string" then payload.you else nil
	currentMode = if type(payload.mode) == "string" then payload.mode else nil
	choiceSent = false
	timerToken += 1
	riseToken += 1
	stopWinnerPulse()
	clearRows()
	clearConfetti()
	clearAnimatedTargets()
end

function PodiumUI.OnPodiumShow(payload: {[string]: any})
	if type(payload) ~= "table" then return end
	choiceSent = false
	timerToken += 1
	clearConfetti()
	canPlayAgain = payload.canPlayAgain == true
	local standings = getSortedStandings(payload.standings)
	setPodiumText({ "PodiumTitle" }, string.format("%s — FINAL STANDINGS", Config.Game.DisplayName), true)
	setPodiumText({ "PlayAgainCaption", "ReturnCaption" }, "You'll return to the pad.", true)
	for rank = 1, 3 do fillPlace(rank, standings[rank]) end
	populateFullStandings(standings)

	local again = findPodiumElement({ "PlayAgainButton", "AgainButton" })
	if again and again:IsA("TextButton") then again.Text = if currentMode == "Bots" then "BACK TO BOT PAD" else "PLAY AGAIN" end
	local leave = findPodiumElement({ "LeaveButton", "PlayAgainLeaveButton", "PodiumLeaveButton", "LeaveMatchButton" })
	if leave and leave:IsA("TextButton") then leave.Text = "LEAVE" end
	setChoiceButtonsEnabled(true)

	if type(payload.endsAt) == "number" then startCountdown(payload.endsAt) end
	playSound("Win")
	riseToken += 1
	local currentRiseToken = riseToken
	risePlaces(currentRiseToken)
	startWinnerPulse()

	local confettiDelay = Config.UI.Stagger.Max + Config.UI.Podium.RiseTime
	confettiToken += 1
	local currentConfettiToken = confettiToken
	task.delay(confettiDelay, function()
		if currentConfettiToken == confettiToken then startConfetti(currentConfettiToken) end
	end)

	task.delay(Config.UI.Stagger.Max + Config.UI.Podium.RiseTime, function()
		if currentRiseToken ~= riseToken then return end
		setChoiceButtonsVisible(true)
	end)
end

function PodiumUI.OnMatchEnded(_payload: any?)
	timerToken += 1
	riseToken += 1
	canPlayAgain = false
	choiceSent = false
	stopWinnerPulse()
	clearRows()
	clearConfetti()
	clearAnimatedTargets()
	setChoiceButtonsVisible(false)
	setVisible({ "PodiumScreen", "Podium" }, false)
	if uiController and type(uiController.Hide) == "function" then uiController.Hide("Podium") end
	localParticipantId = nil
	currentMode = nil
end

return PodiumUI
