--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local PodiumUI = {}

local gui: ScreenGui? = nil
local uiController: any = nil
local soundController: any = nil
local remotes: {[string]: RemoteEvent} = {}
local connections: {RBXScriptConnection} = {}
local rowClones: {GuiObject} = {}
local riseTweens: {Tween} = {}
local confettiTweens: {Tween} = {}
local confettiParticles: {GuiObject} = {}
local basePlacePositions: {[GuiObject]: UDim2} = {}
local localParticipantId: string? = nil
local currentMode: string? = nil
local canPlayAgain = false
local choiceSent = false
local riseToken = 0
local timerToken = 0
local confettiToken = 0
local random = Random.new()

local function findNamed(root: Instance?, names: {string}): Instance?
	if not root then
		return nil
	end
	if table.find(names, root.Name) then
		return root
	end
	for _, name in ipairs(names) do
		local found = root:FindFirstChild(name, true)
		if found then
			return found
		end
	end
	return nil
end

local function podiumScreen(): Instance?
	return findNamed(gui, { "PodiumScreen", "Podium" }) or gui
end

local function findPodiumElement(names: {string}): Instance?
	return findNamed(podiumScreen(), names)
end

local function setText(root: Instance?, names: {string}, text: string)
	local object = findNamed(root, names)
	if object and (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then
		object.Text = text
	elseif root and (root:IsA("TextLabel") or root:IsA("TextButton") or root:IsA("TextBox")) then
		root.Text = text
	end
end

local function setPodiumText(names: {string}, text: string)
	setText(podiumScreen(), names, text)
end

local function setVisible(names: {string}, visible: boolean)
	local object = findPodiumElement(names)
	if object and object:IsA("GuiObject") then
		object.Visible = visible
	end
end

local function setButtonEnabled(button: GuiButton?, enabled: boolean)
	if button then
		button.Active = enabled
		button.AutoButtonColor = enabled
	end
end

local function playSound(name: string)
	if soundController and type(soundController.Play) == "function" then
		soundController.Play(name)
	end
end

local function clearConnections()
	for _, connection in ipairs(connections) do
		connection:Disconnect()
	end
	table.clear(connections)
end

local function cancelTweens(tweens: {Tween})
	for _, tween in ipairs(tweens) do
		tween:Cancel()
	end
	table.clear(tweens)
end

local function clearRows()
	for _, row in ipairs(rowClones) do
		if row.Parent then
			row:Destroy()
		end
	end
	table.clear(rowClones)
end

local function clearConfetti()
	confettiToken += 1
	cancelTweens(confettiTweens)
	for _, particle in ipairs(confettiParticles) do
		if particle.Parent then
			particle:Destroy()
		end
	end
	table.clear(confettiParticles)
end

local function getSortedStandings(standings: any): {any}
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
		local leftRank = tonumber(left.rank) or math.huge
		local rightRank = tonumber(right.rank) or math.huge
		if leftRank ~= rightRank then
			return leftRank < rightRank
		end
		local leftScore = tonumber(left.score) or 0
		local rightScore = tonumber(right.score) or 0
		if leftScore ~= rightScore then
			return leftScore > rightScore
		end
		return tostring(left.name or "") < tostring(right.name or "")
	end)
	return result
end

local function fillPlace(rank: number, entry: {[string]: any}?)
	local placeName = "Place" .. tostring(rank)
	local place = findPodiumElement({ placeName })
	if not place or not place:IsA("GuiObject") then
		return
	end
	place.Visible = entry ~= nil
	if not entry then
		return
	end

	setText(place, { "NameLabel", "PlayerNameLabel", "NameText" }, tostring(entry.name or ""))
	setText(place, { "ScoreLabel", "PointsLabel", "ScoreText" }, tostring(tonumber(entry.score) or 0))
	setText(place, { "RankLabel", "PlaceLabel" }, tostring(tonumber(entry.rank) or rank))
	if place:IsA("TextLabel") or place:IsA("TextButton") then
		place.Text = tostring(entry.name or "")
	end

	local stroke = place:FindFirstChildWhichIsA("UIStroke", true)
	if stroke then
		local isLocal = entry.id == localParticipantId
		stroke.Color = if isLocal then Config.Podium.LocalHighlightColor else Config.Podium.DefaultStrokeColor
		stroke.Thickness = if isLocal then 3 else 1
	end
end

local function capturePlacePosition(place: GuiObject): UDim2
	local position = basePlacePositions[place]
	if not position then
		position = place.Position
		basePlacePositions[place] = position
	end
	return position
end

local function risePlaces(token: number)
	cancelTweens(riseTweens)
	local order = { 3, 2, 1 }
	for sequence, rank in ipairs(order) do
		local place = findPodiumElement({ "Place" .. tostring(rank) })
		if place and place:IsA("GuiObject") and place.Visible then
			local target = capturePlacePosition(place)
			place.Position = UDim2.new(target.X.Scale, target.X.Offset, target.Y.Scale, target.Y.Offset + Config.Podium.RiseOffset)
			task.delay((sequence - 1) * Config.Podium.RiseStagger, function()
				if token ~= riseToken or not place.Parent then
					return
				end
				local tween = TweenService:Create(place, TweenInfo.new(Config.Podium.RiseTime, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
					Position = target,
				})
				table.insert(riseTweens, tween)
				tween:Play()
			end)
		end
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

	local layout = list:FindFirstChildWhichIsA("UIListLayout")
	if layout then
		layout.SortOrder = Enum.SortOrder.LayoutOrder
	end
	for index, entry in ipairs(standings) do
		local row = template:Clone()
		row.Name = "StandingRow_" .. entry.id
		row.Visible = true
		row.LayoutOrder = index
		row.Parent = list
		table.insert(rowClones, row)
		setText(row, { "RankLabel", "PlaceLabel" }, tostring(tonumber(entry.rank) or index))
		setText(row, { "NameLabel", "PlayerNameLabel" }, tostring(entry.name or ""))
		setText(row, { "ScoreLabel", "PointsLabel" }, tostring(tonumber(entry.score) or 0))

		local stroke = row:FindFirstChildWhichIsA("UIStroke", true)
		local isLocal = entry.id == localParticipantId
		if isLocal then
			row.BackgroundColor3 = Config.Podium.LocalHighlightBackgroundColor
		end
		if stroke then
			stroke.Color = if isLocal then Config.Podium.LocalHighlightColor else Config.Podium.DefaultStrokeColor
			stroke.Thickness = if isLocal then 2 else 1
		end
	end
end

local function startConfetti(token: number)
	local standingsWinner = findPodiumElement({ "Place1" })
	local container = findPodiumElement({ "ConfettiContainer" })
	local template = findNamed(gui, { "ConfettiParticleTemplate" })
	if not standingsWinner or not standingsWinner:IsA("GuiObject") or not container or not container:IsA("GuiObject") or not template or not template:IsA("GuiObject") then
		return
	end

	local containerPosition = container.AbsolutePosition
	local winnerCenter = standingsWinner.AbsolutePosition + standingsWinner.AbsoluteSize / 2
	local origin = winnerCenter - containerPosition
	for _ = 1, Config.Podium.ConfettiCount do
		if token ~= confettiToken then
			return
		end
		local particle = template:Clone()
		particle.Visible = true
		particle.AnchorPoint = Vector2.new(0.5, 0.5)
		particle.Position = UDim2.fromOffset(origin.X, origin.Y)
		particle.Rotation = random:NextNumber(-Config.Podium.ConfettiRotation, Config.Podium.ConfettiRotation)
		particle.Parent = container
		table.insert(confettiParticles, particle)

		local destination = UDim2.fromOffset(
			origin.X + random:NextNumber(-Config.Podium.ConfettiHorizontalSpread, Config.Podium.ConfettiHorizontalSpread),
			origin.Y + random:NextNumber(0, Config.Podium.ConfettiVerticalTravel)
		)
		local goals: {[string]: any} = {
			Position = destination,
			Rotation = particle.Rotation + random:NextNumber(-Config.Podium.ConfettiRotation, Config.Podium.ConfettiRotation),
			BackgroundTransparency = 1,
		}
		if particle:IsA("ImageLabel") or particle:IsA("ImageButton") then
			goals.ImageTransparency = 1
		end
		local tween = TweenService:Create(particle, TweenInfo.new(Config.Podium.ConfettiDuration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goals)
		table.insert(confettiTweens, tween)
		tween.Completed:Once(function()
			if particle.Parent then
				particle:Destroy()
			end
		end)
		tween:Play()
	end
end

local function startCountdown(endsAt: number)
	timerToken += 1
	local token = timerToken
	task.spawn(function()
		while token == timerToken do
			local remaining = math.max(0, endsAt - workspace:GetServerTimeNow())
			setPodiumText({ "PodiumCountdown", "CountdownLabel", "TimerLabel" }, string.format("ENDING IN %d", math.ceil(remaining)))
			if remaining <= 0 then
				break
			end
			task.wait(math.min(Config.Podium.CountdownRefreshInterval, remaining))
		end
	end)
end

local function setChoiceButtonsEnabled(enabled: boolean)
	local againButton = findPodiumElement({ "PlayAgainButton", "AgainButton" })
	local leaveButton = findPodiumElement({ "LeaveButton", "PlayAgainLeaveButton", "PodiumLeaveButton", "LeaveMatchButton" })
	if againButton and againButton:IsA("GuiButton") then
		setButtonEnabled(againButton, enabled and canPlayAgain)
	end
	if leaveButton and leaveButton:IsA("GuiButton") then
		setButtonEnabled(leaveButton, enabled)
	end
end

local function choose(choice: string)
	if choiceSent or (choice == "Again" and not canPlayAgain) then
		return
	end
	local remote = remotes.PlayAgainChoice
	if not remote then
		warn(string.format("%s: PlayAgainChoice remote is unavailable", Config.Game.DisplayName))
		return
	end
	choiceSent = true
	remote:FireServer({ choice = choice })
	setChoiceButtonsEnabled(false)
	local chosenButtonNames = if choice == "Again" then { "PlayAgainButton", "AgainButton" } else { "LeaveButton", "PlayAgainLeaveButton", "PodiumLeaveButton", "LeaveMatchButton" }
	local chosenButton = findPodiumElement(chosenButtonNames)
	if chosenButton and chosenButton:IsA("TextButton") then
		chosenButton.Text = "Waiting…"
	end
end

local function bindButtons()
	local againButton = findPodiumElement({ "PlayAgainButton", "AgainButton" })
	if againButton and againButton:IsA("GuiButton") then
		table.insert(connections, againButton.Activated:Connect(function()
			if not choiceSent then
				playSound("Click")
				choose("Again")
			end
		end))
	end
	local leaveButton = findPodiumElement({ "LeaveButton", "PlayAgainLeaveButton", "PodiumLeaveButton", "LeaveMatchButton" })
	if leaveButton and leaveButton:IsA("GuiButton") then
		table.insert(connections, leaveButton.Activated:Connect(function()
			if not choiceSent then
				playSound("Click")
				choose("Leave")
			end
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

function PodiumUI.Init(screenGui: ScreenGui)
	clearConnections()
	gui = screenGui
	local template = findNamed(gui, { "FullStandingRowTemplate", "StandingRowTemplate" })
	if template and template:IsA("GuiObject") then
		template.Visible = false
	end
	local confettiTemplate = findNamed(gui, { "ConfettiParticleTemplate" })
	if confettiTemplate and confettiTemplate:IsA("GuiObject") then
		confettiTemplate.Visible = false
	end
	bindButtons()
	setVisible({ "PlayAgainButton", "AgainButton" }, false)
end

function PodiumUI.OnMatchStarted(payload: {[string]: any})
	if type(payload) ~= "table" then
		return
	end
	localParticipantId = if type(payload.you) == "string" then payload.you else nil
	currentMode = if type(payload.mode) == "string" then payload.mode else nil
	choiceSent = false
	timerToken += 1
	riseToken += 1
	clearRows()
	clearConfetti()
end

function PodiumUI.OnPodiumShow(payload: {[string]: any})
	if type(payload) ~= "table" then
		return
	end
	choiceSent = false
	timerToken += 1
	clearConfetti()
	canPlayAgain = payload.canPlayAgain == true
	local standings = getSortedStandings(payload.standings)
	setPodiumText({ "PodiumTitle" }, string.format("%s — FINAL STANDINGS", Config.Game.DisplayName))
	setPodiumText({ "PlayAgainCaption", "ReturnCaption" }, "You'll return to the pad.")

	for rank = 1, 3 do
		fillPlace(rank, standings[rank])
	end
	populateFullStandings(standings)
	setVisible({ "PlayAgainButton", "AgainButton" }, canPlayAgain)
	local againButton = findPodiumElement({ "PlayAgainButton", "AgainButton" })
	if againButton and againButton:IsA("TextButton") then
		againButton.Text = if currentMode == "Bots" then "BACK TO BOT PAD" else "PLAY AGAIN"
	end
	local leaveButtonNames = { "LeaveButton", "PlayAgainLeaveButton", "PodiumLeaveButton", "LeaveMatchButton" }
	setVisible(leaveButtonNames, true)
	local leaveButton = findPodiumElement(leaveButtonNames)
	if leaveButton and leaveButton:IsA("TextButton") then
		leaveButton.Text = "LEAVE"
	end
	setChoiceButtonsEnabled(true)

	if type(payload.endsAt) == "number" then
		startCountdown(payload.endsAt)
	end
	playSound("Win")
	riseToken += 1
	local currentRiseToken = riseToken
	risePlaces(currentRiseToken)
	confettiToken += 1
	local currentConfettiToken = confettiToken
	local confettiDelay = Config.Podium.RiseStagger * 2 + Config.Podium.RiseTime
	task.delay(confettiDelay, function()
		if currentConfettiToken == confettiToken then
			startConfetti(currentConfettiToken)
		end
	end)
end

function PodiumUI.OnMatchEnded(_payload: any?)
	timerToken += 1
	riseToken += 1
	canPlayAgain = false
	choiceSent = false
	clearRows()
	clearConfetti()
	setVisible({ "PodiumScreen", "Podium" }, false)
	setVisible({ "PlayAgainButton", "AgainButton" }, false)
	setChoiceButtonsEnabled(false)
	if uiController and type(uiController.Hide) == "function" then
		uiController.Hide("Podium")
	end
	localParticipantId = nil
	currentMode = nil
end

return PodiumUI
