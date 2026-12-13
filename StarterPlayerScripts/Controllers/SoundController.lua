-- SCRIPT NAME: SoundController
-- SCRIPT TYPE: ModuleScript
-- EXACT LOCATION: StarterPlayer.StarterPlayerScripts.Controllers.SoundController

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local SoundController = {}

local function toSoundId(value: any): string?
	if type(value) ~= "string" or value == "" then
		return nil
	end
	if string.find(value, "rbxassetid://", 1, true) then
		return value
	end
	if string.match(value, "^%d+$") then
		return "rbxassetid://" .. value
	end
	return value
end

function SoundController.Init(_gui: ScreenGui)
end

function SoundController.Play(soundName: string)
	local soundId = toSoundId(Config.Sounds[soundName])
	if not soundId then
		return
	end

	local sound = Instance.new("Sound")
	sound.Name = "GuessTheRule_" .. soundName
	sound.SoundId = soundId
	sound.Volume = 0.65
	sound.Parent = SoundService
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	Debris:AddItem(sound, Config.Timing.PodiumTime + Config.Timing.RevealTime + Config.Timing.RoundIntro)
	SoundService:PlayLocalSound(sound)
end

return SoundController
