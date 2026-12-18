local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

export type ArenaData = {
	Model: Model,
	Name: string,
	Pillars: {BasePart},
	CameraPoint: BasePart,
	InUse: boolean,
}

local ArenaService = {}
local displayName = Config.Game.DisplayName
local arenaByModel: {[Model]: ArenaData} = {}
local arenaFolder: Folder? = nil
local initialized = false
local tutorialArenaWarned = false
local workspaceAddedConnection: RBXScriptConnection? = nil
local workspaceRemovedConnection: RBXScriptConnection? = nil
local folderAddedConnection: RBXScriptConnection? = nil
local folderRemovedConnection: RBXScriptConnection? = nil

local function warnArena(message: string)
	warn(string.format("%s: %s", displayName, message))
end

local function disconnect(connection: RBXScriptConnection?)
	if connection then
		connection:Disconnect()
	end
end

local function clearArenaFolderConnections()
	disconnect(folderAddedConnection)
	disconnect(folderRemovedConnection)
	folderAddedConnection = nil
	folderRemovedConnection = nil
end

local function clearPool()
	for _, arenaData in pairs(arenaByModel) do
		arenaData.InUse = false
	end
	table.clear(arenaByModel)
end

local function removeArena(instance: Instance)
	if instance:IsA("Model") then
		local arenaData = arenaByModel[instance]
		if arenaData then
			arenaData.InUse = false
			arenaByModel[instance] = nil
		end
	end
end

local function validateArena(model: Model): ArenaData?
	local pillarsFolder = model:FindFirstChild("Pillars")
	if not pillarsFolder or not pillarsFolder:IsA("Folder") then
		warnArena(string.format("skipping arena %s: missing Pillars folder", model.Name))
		return nil
	end

	local pillars: {BasePart} = {}
	for index = 1, 8 do
		local pillarName = string.format("Pillar_%d", index)
		local pillar = pillarsFolder:FindFirstChild(pillarName)
		if not pillar or not pillar:IsA("BasePart") then
			warnArena(string.format("skipping arena %s: missing BasePart %s", model.Name, pillarName))
			return nil
		end
		table.insert(pillars, pillar)
	end

	local cameraPoint = model:FindFirstChild("CameraPoint")
	if not cameraPoint or not cameraPoint:IsA("BasePart") then
		warnArena(string.format("skipping arena %s: missing CameraPoint BasePart", model.Name))
		return nil
	end

	for index, pillar in ipairs(pillars) do
		if not pillar.Anchored then
			warnArena(string.format("anchoring %s.Pillar_%d for safe pillar animation", model.Name, index))
			pillar.Anchored = true
		end
	end

	return {
		Model = model,
		Name = model.Name,
		Pillars = pillars,
		CameraPoint = cameraPoint,
		InUse = false,
	}
end

local function registerArena(instance: Instance)
	if not instance:IsA("Model") or arenaByModel[instance] then
		return
	end
	local tutorialArenaName = Config.Tutorial and Config.Tutorial.ArenaName
	if type(tutorialArenaName) == "string" and instance.Name == tutorialArenaName then
		if not tutorialArenaWarned then
			tutorialArenaWarned = true
			warnArena(string.format("ignoring %s under Workspace.Arenas; tutorial arenas must remain outside the arena pool", tutorialArenaName))
		end
		return
	end

	local arenaData = validateArena(instance)
	if arenaData then
		arenaByModel[instance] = arenaData
	end
end

local function attachArenaFolder(instance: Instance?)
	if instance == arenaFolder then
		return
	end

	clearArenaFolderConnections()
	clearPool()
	arenaFolder = nil

	if not instance or not instance:IsA("Folder") then
		return
	end

	arenaFolder = instance
	for _, child in ipairs(instance:GetChildren()) do
		registerArena(child)
	end

	folderAddedConnection = instance.ChildAdded:Connect(function(child)
		task.defer(registerArena, child)
	end)
	folderRemovedConnection = instance.ChildRemoved:Connect(removeArena)

	if next(arenaByModel) == nil then
		warnArena("no valid arenas were found under Workspace.Arenas")
	end
end

function ArenaService.Init()
	if initialized then
		return
	end
	initialized = true

	workspaceAddedConnection = Workspace.ChildAdded:Connect(function(child)
		if child.Name == "Arenas" then
			attachArenaFolder(child)
		end
	end)
	workspaceRemovedConnection = Workspace.ChildRemoved:Connect(function(child)
		if child == arenaFolder then
			attachArenaFolder(nil)
		end
	end)

	local currentFolder = Workspace:FindFirstChild("Arenas")
	if not currentFolder then
		warnArena("Workspace.Arenas is missing; waiting for the arena folder to be added")
	end
	attachArenaFolder(currentFolder)
end

function ArenaService.Acquire(): ArenaData?
	if not initialized then
		ArenaService.Init()
	end

	local available: {ArenaData} = {}
	for _, arenaData in pairs(arenaByModel) do
		if arenaData.Model.Parent == arenaFolder and not arenaData.InUse then
			table.insert(available, arenaData)
		end
	end

	table.sort(available, function(left: ArenaData, right: ArenaData): boolean
		return left.Name < right.Name
	end)

	local arenaData = available[1]
	if not arenaData then
		return nil
	end

	arenaData.InUse = true
	return arenaData
end

function ArenaService.Release(arenaData: ArenaData)
	if not arenaData then
		return
	end

	arenaData.InUse = false
	local currentData = arenaByModel[arenaData.Model]
	if currentData == arenaData then
		currentData.InUse = false
	end
end

function ArenaService.GetExitCFrame(): CFrame
	local intermission = Workspace:FindFirstChild("Intermission")
	local exitPoint = if intermission then intermission:FindFirstChild("ExitPoint") else nil
	if not exitPoint or not exitPoint:IsA("BasePart") then
		error(string.format("%s requires Workspace.Intermission.ExitPoint to be a BasePart", displayName))
	end
	return exitPoint.CFrame
end

return ArenaService
