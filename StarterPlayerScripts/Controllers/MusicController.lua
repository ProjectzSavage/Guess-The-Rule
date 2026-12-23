local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local MusicController = {}

type PlaybackState = {
	Index: number,
	Sound: Sound,
	Signal: BindableEvent,
	Advanced: boolean,
	Skipped: boolean,
}

local initialized = false
local runtimeEnabled = Config.Music.Enabled == true
local volume = math.clamp(tonumber(Config.Music.Volume) or 0.4, 0, 1)
local soundGroup: SoundGroup? = nil
local tracksFolder: Folder? = nil
local trackIds: {string} = {}
local trackSounds: {Sound} = {}
local ready: {[number]: boolean} = {}
local failed: {[number]: boolean} = {}
local preloadStarted: {[number]: boolean} = {}
local loadDeadlines: {[number]: number} = {}
local trackFailureWarned: {[number]: boolean} = {}
local skippedLogged: {[number]: boolean} = {}
local runToken = 0
local running = false
local currentSound: Sound? = nil
local currentPlayback: PlaybackState? = nil
local noTrackWarned = false

local function debugMusic(message: string)
	if Config.Music.Debug == true then print("[Music] " .. message) end
end

local function safeWrite(object: Instance, property: string, value: any): boolean
	local ok = pcall(function()
		(object :: any)[property] = value
	end)
	return ok
end

local function safeReadSoundLoaded(sound: Sound): boolean
	local ok, value = pcall(function() return sound.IsLoaded end)
	return ok and value == true
end

local function safeReadTimeLength(sound: Sound): number
	local ok, value = pcall(function() return sound.TimeLength end)
	return if ok and type(value) == "number" then value else 0
end

local function normalizedDigits(digits: string): string?
	local trimmed = string.gsub(digits, "^0+", "")
	if trimmed == "" then return nil end
	return trimmed
end

local function normalizeTrack(value: any): string?
	if type(value) == "number" then
		if value ~= value or value <= 0 or value == math.huge or value % 1 ~= 0 then return nil end
		local digits = normalizedDigits(string.format("%.0f", value))
		return if digits then "rbxassetid://" .. digits else nil
	end
	if type(value) ~= "string" then return nil end
	local digits = string.match(value, "^(%d+)$") or string.match(value, "^rbxassetid://(%d+)$")
	if not digits then return nil end
	digits = normalizedDigits(digits)
	return if digits then "rbxassetid://" .. digits else nil
end

local function normalizeTracks(): {string}
	local normalized: {string} = {}
	local configuredTracks = Config.Music.Tracks
	if type(configuredTracks) == "table" then
		for _, value in ipairs(configuredTracks) do
			local assetId = normalizeTrack(value)
			if assetId then table.insert(normalized, assetId) end
		end
	end
	trackIds = normalized
	debugMusic(string.format("track list size after normalization: %d", #trackIds))
	return trackIds
end

local function warnTrackFailure(index: number)
	if trackFailureWarned[index] then return end
	trackFailureWarned[index] = true
	warn("[Music] track failed to load, skipping: " .. (trackIds[index] or ""))
end

local function markTrackSkipped(index: number)
	if skippedLogged[index] then return end
	skippedLogged[index] = true
	debugMusic(string.format("skipped %d", index))
end

local function markTrackFailed(index: number)
	if failed[index] then return end
	failed[index] = true
	ready[index] = false
	warnTrackFailure(index)
	markTrackSkipped(index)
end

local function markTrackReady(index: number): boolean
	if failed[index] then return false end
	local sound = trackSounds[index]
	if not sound or not safeReadSoundLoaded(sound) or safeReadTimeLength(sound) <= 0 then return false end
	if not ready[index] then
		ready[index] = true
		debugMusic(string.format("preload done %d", index))
	end
	return true
end

local function getOrCreateFolder(name: string, className: string): Instance?
	local existing = SoundService:FindFirstChild(name)
	if existing and existing.ClassName ~= className then
		pcall(function() existing:Destroy() end)
		existing = nil
	end
	if existing then return existing end
	local created = Instance.new(className)
	if not safeWrite(created, "Name", name) or not safeWrite(created, "Parent", SoundService) then
		pcall(function() created:Destroy() end)
		return nil
	end
	return created
end

local function ensureTrackSounds()
	local groupObject = getOrCreateFolder("MusicGroup", "SoundGroup")
	local folderObject = getOrCreateFolder("MusicTracks", "Folder")
	if not groupObject or not groupObject:IsA("SoundGroup") or not folderObject or not folderObject:IsA("Folder") then
		return false
	end
	soundGroup = groupObject
	tracksFolder = folderObject
	safeWrite(soundGroup, "Volume", volume)

	local existingByIndex: {[number]: Sound} = {}
	for _, child in ipairs(tracksFolder:GetChildren()) do
		local existingIndex = tonumber(string.match(child.Name, "^Track_(%d+)$"))
		if existingIndex then
			if existingIndex <= #trackIds and child:IsA("Sound") and not existingByIndex[existingIndex] then
				existingByIndex[existingIndex] = child
			else
				pcall(function() child:Destroy() end)
			end
		end
	end
	for index, assetId in ipairs(trackIds) do
		local soundName = string.format("Track_%d", index)
		local sound = existingByIndex[index]
		if not sound then sound = Instance.new("Sound") end
		local propertiesOk = safeWrite(sound, "Name", soundName)
			and safeWrite(sound, "Looped", false)
			and safeWrite(sound, "Volume", 1)
			and safeWrite(sound, "SoundGroup", soundGroup)
			and safeWrite(sound, "Parent", tracksFolder)
		local idOk = safeWrite(sound, "SoundId", assetId)
		trackSounds[index] = sound
		if not propertiesOk or not idOk then markTrackFailed(index) end
	end
	return true
end

local function observeLoadedTrack(index: number)
	local deadline = loadDeadlines[index]
	if deadline and os.clock() > deadline then return end
	markTrackReady(index)
end

local function beginPreload(index: number)
	if not trackSounds[index] or failed[index] or ready[index] or preloadStarted[index] then return end
	preloadStarted[index] = true
	local timeout = math.max(0, tonumber(Config.Music.LoadTimeout) or 8)
	loadDeadlines[index] = os.clock() + timeout

	if markTrackReady(index) then return end
	local sound = trackSounds[index]
	if safeReadSoundLoaded(sound) then return end

	task.spawn(function()
		local ok = pcall(function()
			ContentProvider:PreloadAsync({ sound })
		end)
		if ok then observeLoadedTrack(index) end
	end)
end

local function awaitTrackReady(index: number, token: number): boolean
	beginPreload(index)
	if ready[index] then return true end
	local deadline = loadDeadlines[index]
	while token == runToken and runtimeEnabled and not failed[index] do
		if not deadline or os.clock() >= deadline then
			markTrackFailed(index)
			return false
		end
		if markTrackReady(index) then return true end
		task.wait(math.min(0.05, math.max(0.01, deadline - os.clock())))
	end
	return ready[index] == true and failed[index] ~= true
end

local function nextTrackIndex(index: number): number
	if index >= #trackIds then
		debugMusic("loop wrapped to 1")
		return 1
	end
	return index + 1
end

local function waitGap(token: number)
	local gap = math.max(0, tonumber(Config.Music.GapBetween) or 0.5)
	local deadline = os.clock() + gap
	while token == runToken and runtimeEnabled and os.clock() < deadline do
		task.wait(math.min(0.05, math.max(0.01, deadline - os.clock())))
	end
end

local function releasePlayback(state: PlaybackState, endedConnection: RBXScriptConnection)
	endedConnection:Disconnect()
	if currentPlayback == state then
		currentPlayback = nil
		if currentSound == state.Sound then currentSound = nil end
	end
	pcall(function() state.Signal:Destroy() end)
end

local function playTrack(index: number, token: number): (string, boolean)
	if token ~= runToken or not runtimeEnabled then return "stopped", false end
	local sound = trackSounds[index]
	if not sound then
		markTrackFailed(index)
		return "failed", false
	end

	local state: PlaybackState = {
		Index = index,
		Sound = sound,
		Signal = Instance.new("BindableEvent"),
		Advanced = false,
		Skipped = false,
	}
	local endedConnection = sound.Ended:Connect(function()
		if state.Advanced then return end
		state.Advanced = true
		state.Signal:Fire()
	end)
	currentSound = sound
	currentPlayback = state

	if not safeWrite(sound, "TimePosition", 0) then
		releasePlayback(state, endedConnection)
		markTrackFailed(index)
		return "failed", false
	end
	local playOk = pcall(function() sound:Play() end)
	if not playOk then
		releasePlayback(state, endedConnection)
		markTrackFailed(index)
		return "failed", false
	end
	debugMusic(string.format("playing %d %s", index, trackIds[index]))

	local followingIndex = if index >= #trackIds then 1 else index + 1
	if followingIndex ~= index then beginPreload(followingIndex) end
	if not state.Advanced then state.Signal.Event:Wait() end
	local skipped = state.Skipped
	releasePlayback(state, endedConnection)
	if token ~= runToken then return "stopped", skipped end
	return "played", skipped
end

local function stopForFailures(token: number)
	if token ~= runToken then return end
	runToken += 1
	running = false
	if not noTrackWarned then
		noTrackWarned = true
		warn("[Music] no track could be loaded, music stopped")
	end
	for _, sound in ipairs(trackSounds) do pcall(function() sound:Stop() end) end
end

local function runPlaylist(token: number)
	if #trackIds == 0 then
		running = false
		return
	end
	local index = 1
	local consecutiveFailures = 0
	while token == runToken and runtimeEnabled do
		if awaitTrackReady(index, token) then
			consecutiveFailures = 0
			local result = playTrack(index, token)
			if result == "stopped" then break end
			if result == "failed" then
				consecutiveFailures += 1
				if consecutiveFailures >= #trackIds then
					stopForFailures(token)
					return
				end
				task.wait()
				index = nextTrackIndex(index)
			else
				if token ~= runToken then break end
				waitGap(token)
				if token ~= runToken then break end
				index = nextTrackIndex(index)
			end
		else
			if token ~= runToken then break end
			consecutiveFailures += 1
			if consecutiveFailures >= #trackIds then
				stopForFailures(token)
				return
			end
			task.wait()
			index = nextTrackIndex(index)
		end
	end
	if token == runToken then running = false end
end

local function ensureInitialized(): boolean
	if initialized then return true end
	normalizeTracks()
	table.clear(trackSounds)
	table.clear(ready)
	table.clear(failed)
	table.clear(preloadStarted)
	table.clear(loadDeadlines)
	table.clear(trackFailureWarned)
	table.clear(skippedLogged)
	local ok = ensureTrackSounds()
	if ok then initialized = true end
	return ok
end

function MusicController.Start()
	if not ensureInitialized() or not runtimeEnabled or #trackIds == 0 or running then return end
	runToken += 1
	local token = runToken
	running = true
	task.spawn(function() runPlaylist(token) end)
end

function MusicController.Init()
	if not ensureInitialized() then
		warn("[Music] could not initialize music playback")
		return
	end
	if runtimeEnabled then MusicController.Start() end
end

function MusicController.Stop()
	runToken += 1
	running = false
	local state = currentPlayback
	if state and not state.Advanced then
		state.Advanced = true
		if currentSound then pcall(function() currentSound:Stop() end) end
		state.Signal:Fire()
	end
	for _, sound in ipairs(trackSounds) do pcall(function() sound:Stop() end) end
end

function MusicController.Skip()
	local state = currentPlayback
	if not state or state.Advanced then return end
	state.Skipped = true
	state.Advanced = true
	debugMusic(string.format("skipped %d", state.Index))
	pcall(function() state.Sound:Stop() end)
	state.Signal:Fire()
end

function MusicController.SetVolume(value: number)
	if type(value) ~= "number" or value ~= value then return end
	volume = math.clamp(value, 0, 1)
	if soundGroup then safeWrite(soundGroup, "Volume", volume) end
end

function MusicController.SetEnabled(enabled: boolean)
	runtimeEnabled = enabled == true
	if runtimeEnabled then
		MusicController.Start()
	else
		MusicController.Stop()
	end
end

function MusicController.IsPlaying(): boolean
	if not currentSound then return false end
	local ok, value = pcall(function() return currentSound.IsPlaying end)
	return ok and value == true
end

return MusicController
