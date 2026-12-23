local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local SoundController = {}

local POOL_SIZE = 3
local soundGroup: SoundGroup? = nil
local pools: {[string]: {Sound}} = {}
local poolIndices: {[string]: number} = {}
local lastPlayedByName: {[string]: number} = {}
local lastHoverByObject: {[Instance]: number} = setmetatable({}, { __mode = "k" })
local missingReported: {[string]: boolean} = {}
local random = Random.new()
local runtimeEnabled = Config.Sounds.Enabled == true
local preloadStarted = false

local function soundConfig(name: string): {[string]: any}
	local raw = Config.Sounds[name]
	if type(raw) == "string" then
		return {
			Id = raw,
			Volume = 0.65,
			Speed = 1,
			SpeedJitter = 0,
			Cooldown = Config.UI.HoverSoundThrottle or 0,
		}
	end
	if type(raw) == "table" then return raw end
	return { Id = "", Volume = 0, Speed = 1, SpeedJitter = 0, Cooldown = 0 }
end

local function soundId(value: any): string?
	if type(value) ~= "string" or value == "" then return nil end
	if string.find(value, "rbxassetid://", 1, true) then return value end
	if string.match(value, "^%d+$") then return "rbxassetid://" .. value end
	return value
end

local function reportMissing(name: string)
	if Config.Sounds.Debug ~= true or missingReported[name] then return end
	missingReported[name] = true
	warn(string.format("%s: sound %s has no Id", Config.Game.DisplayName, name))
end

local function getPool(name: string): {Sound}
	local existing = pools[name]
	if existing then return existing end
	local created: {Sound} = {}
	for index = 1, POOL_SIZE do
		local sound = Instance.new("Sound")
		sound.Name = string.format("GuessTheRule_%s_%d", name, index)
		sound.Volume = 0
		sound.Parent = SoundService
		if soundGroup then sound.SoundGroup = soundGroup end
		table.insert(created, sound)
	end
	pools[name] = created
	poolIndices[name] = 0
	return created
end

local function soundNameForObject(attributeName: string, defaultName: string, object: GuiObject?): (string?, boolean)
	if not object then return defaultName, true end
	local override = object:GetAttribute(attributeName)
	if override == nil then return defaultName, true end
	if type(override) ~= "string" or override == "" then return nil, false end
	return override, true
end

local function playInternal(name: string, opts: {[string]: any}?, hoverObject: GuiObject?): boolean
	if not runtimeEnabled then return false end
	local config = soundConfig(name)
	local id = soundId(config.Id)
	if not id then
		reportMissing(name)
		return false
	end

	local now = os.clock()
	local cooldown = math.max(0, tonumber(config.Cooldown) or 0)
	local lastPlayed = lastPlayedByName[name]
	if lastPlayed and now - lastPlayed < cooldown then return false end
	if hoverObject then
		local perObjectCooldown = math.max(0, tonumber(config.Cooldown) or 0)
		local objectLastPlayed = lastHoverByObject[hoverObject]
		if objectLastPlayed and now - objectLastPlayed < perObjectCooldown then return false end
		lastHoverByObject[hoverObject] = now
	end
	lastPlayedByName[name] = now

	local pool = getPool(name)
	local index = (poolIndices[name] or 0) % #pool + 1
	poolIndices[name] = index
	local sound = pool[index]
	if sound.IsPlaying then sound:Stop() end
	local idOk = pcall(function() sound.SoundId = id end)
	if not idOk then return false end
	local volume = if opts and type(opts.Volume) == "number" then opts.Volume else tonumber(config.Volume) or 1
	local speed = if opts and type(opts.Speed) == "number" then opts.Speed else tonumber(config.Speed) or 1
	local jitter = math.max(0, tonumber(config.SpeedJitter) or 0)
	sound.Volume = math.max(0, volume)
	sound.PlaybackSpeed = math.max(0.01, speed + random:NextNumber(-jitter, jitter))
	local requestedParent = opts and opts.Parent
	sound.Parent = if typeof(requestedParent) == "Instance" then requestedParent else SoundService
	if soundGroup then sound.SoundGroup = soundGroup end
	sound.TimePosition = 0
	sound:Play()
	return true
end

function SoundController.Init(_gui: ScreenGui)
	runtimeEnabled = Config.Sounds.Enabled == true
	local existing = SoundService:FindFirstChild("UI")
	if existing and existing:IsA("SoundGroup") then
		soundGroup = existing
	else
		if existing then existing:Destroy() end
		soundGroup = Instance.new("SoundGroup")
		soundGroup.Name = "UI"
		soundGroup.Parent = SoundService
	end
	soundGroup.Volume = math.max(0, tonumber(Config.Sounds.MasterVolume) or 1)
	for _, child in ipairs(SoundService:GetChildren()) do
		if child:IsA("Sound") and string.sub(child.Name, 1, #"GuessTheRule_") == "GuessTheRule_" then
			child:Destroy()
		end
	end
	table.clear(pools)
	table.clear(poolIndices)
	table.clear(lastPlayedByName)
	table.clear(missingReported)
	for name, value in pairs(Config.Sounds) do
		if name ~= "Enabled" and name ~= "MasterVolume" and name ~= "Debug" and (type(value) == "string" or type(value) == "table") then
			getPool(name)
		end
	end
	local preloadOk, preloadFailure = pcall(SoundController.Preload)
	if not preloadOk then warn(string.format("%s: SoundController.Preload failed: %s", Config.Game.DisplayName, tostring(preloadFailure))) end
end

function SoundController.Play(name: string, opts: {[string]: any}?)
	if type(name) ~= "string" or name == "" then return false end
	return playInternal(name, opts, nil)
end

function SoundController.PlayCountdown(value: any): boolean
	local name: string
	if value == "GO" or value == 0 then
		name = "CountGo"
		if not soundId(soundConfig(name).Id) then return false end
	elseif type(value) == "number" and value >= 1 and value <= 5 then
		name = "Count" .. tostring(math.floor(value))
		if not soundId(soundConfig(name).Id) then name = "Tick" end
	else
		return false
	end
	return playInternal(name, nil, nil)
end

function SoundController.PlayHover(guiObject: GuiObject)
	if not guiObject then return false end
	local name, enabled = soundNameForObject("SoundHover", "Hover", guiObject)
	if not enabled or not name then return false end
	return playInternal(name, nil, guiObject)
end

function SoundController.PlayClick(guiObject: GuiObject)
	if not guiObject then return false end
	local name, enabled = soundNameForObject("SoundClick", "Click", guiObject)
	if not enabled or not name then return false end
	return playInternal(name, nil, nil)
end

function SoundController.SetEnabled(enabled: boolean)
	runtimeEnabled = enabled == true
end

function SoundController.Preload()
	if preloadStarted then return end
	preloadStarted = true
	task.spawn(function()
		local preloadSounds: {Sound} = {}
		for name, raw in pairs(Config.Sounds) do
			if name ~= "Enabled" and name ~= "MasterVolume" and name ~= "Debug" and (type(raw) == "string" or type(raw) == "table") then
				local config = soundConfig(name)
				local rawId = config.Id
				if type(rawId) == "string" and rawId ~= "" then
					local id = soundId(rawId)
					if id then
						local temporary = Instance.new("Sound")
					local nameOk = pcall(function() temporary.Name = string.format("GuessTheRule_Preload_%s", name) end)
					local idOk = pcall(function() temporary.SoundId = id end)
					local parentOk = pcall(function() temporary.Parent = SoundService end)
					if nameOk and idOk and parentOk then
						table.insert(preloadSounds, temporary)
					else
						temporary:Destroy()
					end
					end
				end
			end
		end
		if #preloadSounds > 0 then pcall(ContentProvider.PreloadAsync, ContentProvider, preloadSounds) end
		for _, temporary in ipairs(preloadSounds) do temporary:Destroy() end
	end)
end

return SoundController
