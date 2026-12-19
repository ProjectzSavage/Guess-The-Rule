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
local ScoreboardUI = {}

local gui: ScreenGui? = nil
local scoreList: GuiObject? = nil
local matchHUD: GuiObject? = nil
local rowTemplate: GuiObject? = nil
local localParticipantId: string? = nil
local rowsById: {[string]: GuiObject} = {}
local detachedLayout: UIListLayout? = nil
local layoutParent: Instance? = nil
local gridLayout: UIGridLayout? = nil
local renderToken = 0

local function findNamed(root: Instance?, names: {string}): Instance?
	if not root then return nil end
	for _, name in ipairs(names) do
		local object = root:FindFirstChild(name, true)
		if object then return object end
	end
	return nil
end

local function setText(root: Instance, names: {string}, text: string): Instance?
	local object = findNamed(root, names)
	if object and (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then
		object.Text = text
		return object
	end
	return nil
end

local function clearRowAnimations(row: GuiObject)
	UIAnimator.Clear(row)
	for _, descendant in ipairs(row:GetDescendants()) do
		UIAnimator.Clear(descendant)
	end
end

local function clearRows()
	for participantId, row in pairs(rowsById) do
		if row.Parent then
			UIAnimator.Clear(row)
			row:Destroy()
		end
		rowsById[participantId] = nil
	end
end

local function applyLocalHighlight(row: GuiObject, isLocal: boolean)
	if row:GetAttribute("ScoreboardBaseColor") == nil then row:SetAttribute("ScoreboardBaseColor", row.BackgroundColor3) end
	local baseColor = row:GetAttribute("ScoreboardBaseColor")
	if typeof(baseColor) == "Color3" then
		row.BackgroundColor3 = if isLocal then Config.Podium.LocalHighlightBackgroundColor else baseColor
	end
	local stroke = row:FindFirstChildWhichIsA("UIStroke", true)
	if stroke then
		stroke.Thickness = if isLocal then 2 else 1
		stroke.Color = if isLocal then Config.Podium.LocalHighlightColor else Config.Podium.DefaultStrokeColor
	end
end

local function copyAndSort(standings: any): {any}
	local result = {}
	if type(standings) ~= "table" then return result end
	for _, entry in ipairs(standings) do
		if type(entry) == "table" and type(entry.id) == "string" then table.insert(result, entry) end
	end
	table.sort(result, function(left, right)
		local leftScore = tonumber(left.score) or 0
		local rightScore = tonumber(right.score) or 0
		if leftScore ~= rightScore then return leftScore > rightScore end
		local leftRank = tonumber(left.rank) or math.huge
		local rightRank = tonumber(right.rank) or math.huge
		if leftRank ~= rightRank then return leftRank < rightRank end
		return tostring(left.name or "") < tostring(right.name or "")
	end)
	return result
end

local function rowHeightScale(parent: GuiObject): number
	if not rowTemplate then return Config.UI.Stagger.Step end
	local height = parent.AbsoluteSize.Y
	if height <= 0 then height = gui and gui.AbsoluteSize.Y or 0 end
	local size = rowTemplate.Size.Y
	if size.Scale > 0 then return size.Scale end
	if height > 0 then return size.Offset / height end
	return Config.UI.Stagger.Step
end

local function targetPosition(index: number, row: GuiObject): UDim2
	local parent = row.Parent
	if not parent or not parent:IsA("GuiObject") or not rowTemplate then return row.Position end
	local height = parent.AbsoluteSize.Y
	if height <= 0 then height = gui and gui.AbsoluteSize.Y or 1 end
	local rowHeight = rowHeightScale(parent)
	local paddingScale = 0
	if detachedLayout then
		paddingScale = detachedLayout.Padding.Scale + detachedLayout.Padding.Offset / math.max(height, 1)
	end
	local y = (index - 1) * (rowHeight + paddingScale)
	return UDim2.new(rowTemplate.Position.X.Scale, rowTemplate.Position.X.Offset, y, 0)
end

local function updateRow(row: GuiObject, entry: {[string]: any}, rank: number): (Instance?, number)
	row.LayoutOrder = rank
	row.Visible = true
	setText(row, { "RankLabel", "PlaceLabel" }, tostring(tonumber(entry.rank) or rank))
	setText(row, { "NameLabel", "PlayerNameLabel" }, tostring(entry.name or ""))
	local oldScore = tonumber(row:GetAttribute("ScoreValue")) or 0
	local score = tonumber(entry.score) or 0
	local scoreLabel = setText(row, { "ScoreLabel", "PointsLabel" }, tostring(score))
	row:SetAttribute("ScoreValue", score)
	applyLocalHighlight(row, entry.id == localParticipantId)
	return scoreLabel, oldScore
end

function ScoreboardUI.SetUIAnimator(animator: any)
	if type(animator) == "table" then UIAnimator = animator end
end

function ScoreboardUI.Init(screenGui: ScreenGui)
	if detachedLayout and layoutParent and detachedLayout.Parent == nil then
		detachedLayout.Parent = layoutParent
	end
	clearRows()
	scoreList = nil
	matchHUD = nil
	rowTemplate = nil
	detachedLayout = nil
	layoutParent = nil
	gridLayout = nil
	gui = screenGui
	local matchHudCandidate = findNamed(gui, { "MatchHUD" })
	if matchHudCandidate and matchHudCandidate:IsA("GuiObject") then matchHUD = matchHudCandidate end
	local root = matchHudCandidate or gui
	local list = findNamed(root, { "ScoreList" })
	local template = findNamed(gui, { "ScoreRowTemplate" })
	if list and list:IsA("GuiObject") then scoreList = list end
	if template and template:IsA("GuiObject") then
		rowTemplate = template
		rowTemplate.Visible = false
	end
	if not scoreList or not rowTemplate then
		warn(string.format("%s: ScoreboardUI requires MatchHUD.ScoreList and ScoreRowTemplate", Config.Game.DisplayName))
		return
	end
	local title = setText(screenGui, { "ScoreboardTitle", "ScoreListTitle" }, string.format("%s — STANDINGS", Config.Game.DisplayName))
	if title then UIAnimator.FadeText(title, title.Text) end
	gridLayout = scoreList:FindFirstChildWhichIsA("UIGridLayout")
	if gridLayout then
		gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	else
		detachedLayout = scoreList:FindFirstChildWhichIsA("UIListLayout")
		if detachedLayout then
			layoutParent = detachedLayout.Parent
			detachedLayout.Parent = nil
		else
			warn(string.format("%s: ScoreList has no UIGridLayout or UIListLayout; rows will be placed manually", Config.Game.DisplayName))
		end
	end
end

function ScoreboardUI.OnMatchStarted(payload: {[string]: any})
	localParticipantId = if type(payload.you) == "string" then payload.you else nil
end

function ScoreboardUI.OnScoreUpdate(payload: {[string]: any})
	if not scoreList or not rowTemplate or type(payload) ~= "table" then return end
	local standings = copyAndSort(payload.standings)
	if #standings == 0 then return end
	local animate = matchHUD ~= nil and matchHUD.Visible
	renderToken += 1
	local token = renderToken
	if not animate then
		for _, row in pairs(rowsById) do
			if row.Parent then clearRowAnimations(row) end
		end
	end
	local validIds: {[string]: boolean} = {}
	for _, entry in ipairs(standings) do validIds[entry.id] = true end

	for participantId, row in pairs(rowsById) do
		if not validIds[participantId] then
			rowsById[participantId] = nil
			if row.Parent then
				if animate then
					UIAnimator.Close(row, false, function()
						if row.Parent then row:Destroy() end
					end)
				else
					clearRowAnimations(row)
					row:Destroy()
				end
			end
		end
	end

	local movingRows: {Instance} = {}
	local positionTargets: {[Instance]: {From: UDim2, To: UDim2}} = {}
	local newRows: {GuiObject} = {}
	for index, entry in ipairs(standings) do
		local row = rowsById[entry.id]
		local isNew = row == nil
		local oldPosition: UDim2? = nil
		if not row then
			row = rowTemplate:Clone()
			row.Name = "ScoreRow_" .. entry.id
			row.Visible = true
			row.LayoutOrder = index
			row.Parent = scoreList
			if not gridLayout then row.Position = targetPosition(index, row) end
			rowsById[entry.id] = row
			table.insert(newRows, row)
		else
			oldPosition = row.Position
		end
		local scoreLabel, oldScore = updateRow(row, entry, index)
		local score = tonumber(entry.score) or 0
		local destination = targetPosition(index, row)
		if animate and not gridLayout and not isNew and oldPosition and oldPosition ~= destination then
			table.insert(movingRows, row)
			positionTargets[row] = { From = oldPosition, To = destination }
		elseif not gridLayout then
			row.Position = destination
		end
		if animate and scoreLabel and score > oldScore then
			local animatedScoreLabel = scoreLabel
			UIAnimator.CountUp(animatedScoreLabel, oldScore, score)
			task.delay(Config.UI.CountUp.Time + Config.UI.Stagger.Step, function()
				if token == renderToken and animatedScoreLabel.Parent then UIAnimator.Pulse(animatedScoreLabel) end
			end)
		end
	end

	if #movingRows > 0 then
		UIAnimator.Stagger(movingRows, {
			PositionTargets = positionTargets,
			PositionDuration = Config.UI.CardTween.Time,
			PositionStyle = Config.UI.CardTween.Style,
			PositionDirection = Config.UI.CardTween.Direction,
			Step = Config.UI.Stagger.Step,
		})
	end
	if animate then
		for _, row in ipairs(newRows) do
			UIAnimator.Open(row)
		end
	end
end

function ScoreboardUI.OnMatchEnded(_payload: any?)
	renderToken += 1
	clearRows()
	localParticipantId = nil
end

return ScoreboardUI
