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
