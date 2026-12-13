
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(script.Parent:WaitForChild("Config"))

local Remotes = {}

local function getOrCreateFolder(): Folder
	local existing = ReplicatedStorage:FindFirstChild(Config.RemoteFolderName)
	if existing then
		assert(existing:IsA("Folder"), string.format("ReplicatedStorage.%s must be a Folder", Config.RemoteFolderName))
		return existing
	end

	local folder = Instance.new("Folder")
	folder.Name = Config.RemoteFolderName
	folder.Parent = ReplicatedStorage
	return folder
end

function Remotes.Init(): Folder
	assert(RunService:IsServer(), "Remotes.Init() may only be called by the server")
	local folder = getOrCreateFolder()

	for _, remoteName in ipairs(Config.RemoteList) do
		local existing = folder:FindFirstChild(remoteName)
		if existing then
			assert(existing:IsA("RemoteEvent"), string.format("RemoteFolder.%s must be a RemoteEvent", remoteName))
		else
			local remote = Instance.new("RemoteEvent")
			remote.Name = remoteName
			remote.Parent = folder
		end
	end

	return folder
end

function Remotes.Get(name: string): RemoteEvent?
	assert(type(name) == "string" and name ~= "", "Remotes.Get(name) requires a non-empty name")

	local folder: Instance?
	if RunService:IsServer() then
		folder = ReplicatedStorage:FindFirstChild(Config.RemoteFolderName)
		if not folder then
			warn(string.format("Remotes.Get(%s): %s has not been initialized", name, Config.RemoteFolderName))
			return nil
		end
	else
		folder = ReplicatedStorage:WaitForChild(Config.RemoteFolderName, 10)
		if not folder then
			warn(string.format("Remotes.Get(%s): timed out waiting for %s", name, Config.RemoteFolderName))
			return nil
		end
	end

	if not folder:IsA("Folder") then
		warn(string.format("Remotes.Get(%s): %s is not a Folder", name, Config.RemoteFolderName))
		return nil
	end

	local remote: Instance?
	if RunService:IsServer() then
		remote = folder:FindFirstChild(name)
	else
		remote = folder:WaitForChild(name, 10)
		if not remote then
			warn(string.format("Remotes.Get(%s): timed out waiting for remote", name))
			return nil
		end
	end

	if not remote or not remote:IsA("RemoteEvent") then
		warn(string.format("Remotes.Get(%s): expected a RemoteEvent", name))
		return nil
	end

	return remote
end

return Remotes
