local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local SoundController = {}

local lastHoverPlayedAt = -math.huge
local lastInteractionPlayedAt = -math.huge
local activeHoverSound: Sound? = nil

local function toSoundId(value: any): string?
	if type(value) ~= "string" or value == "" then return nil end
	if string.find(value, "rbxassetid://", 1, true) then return value end
	if string.match(value, "^%d+$") then return "rbxassetid://" .. value end
	return value
end

function SoundController.Init(_gui: ScreenGui)
	lastHoverPlayedAt = -math.huge
	lastInteractionPlayedAt = -math.huge
	activeHoverSound = nil
end

function SoundController.Play(soundName: string)
	if type(soundName) ~= "string" then return end
	local sounds = Config.Sounds :: {[string]: any}
	local soundId = toSoundId(sounds[soundName])
	if not soundId then return end
	local now = os.clock()
	if soundName == "Select" or soundName == "Back" then
		if now - lastInteractionPlayedAt < Config.UI.HoverSoundThrottle then return end
		lastInteractionPlayedAt = now
	end
	if soundName == "Hover" then
		if now - lastHoverPlayedAt < Config.UI.HoverSoundThrottle then return end
		lastHoverPlayedAt = now
		if activeHoverSound then
			activeHoverSound:Stop()
			activeHoverSound:Destroy()
			activeHoverSound = nil
		end
	end

	local sound = Instance.new("Sound")
	sound.Name = "GuessTheRule_" .. soundName
	sound.SoundId = soundId
	sound.Volume = 0.65
	sound.Parent = SoundService
	if soundName == "Hover" then activeHoverSound = sound end
	sound.Ended:Once(function()
		if activeHoverSound == sound then activeHoverSound = nil end
		sound:Destroy()
	end)
	Debris:AddItem(sound, Config.Timing.PodiumTime + Config.Timing.RevealTime + Config.Timing.RoundIntro)
	SoundService:PlayLocalSound(sound)
end

return SoundController
