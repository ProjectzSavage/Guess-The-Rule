-- SCRIPT NAME: CameraController
-- SCRIPT TYPE: ModuleScript
-- EXACT LOCATION: StarterPlayer.StarterPlayerScripts.Controllers.CameraController

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CameraController = {}
local player = Players.LocalPlayer
local active = false
local cameraTween: Tween? = nil
local characterConnection: RBXScriptConnection? = nil
local savedCameraSubject: Instance? = nil
local savedFieldOfView: number? = nil

local function currentCamera(): Camera?
	return workspace.CurrentCamera
end

local function cancelTween()
	if cameraTween then
		cameraTween:Cancel()
		cameraTween = nil
	end
end

function CameraController.Init(_gui: ScreenGui)
	if characterConnection then
		characterConnection:Disconnect()
	end
	characterConnection = player.CharacterAdded:Connect(function(character)
		if not active then
			local camera = currentCamera()
			local humanoid = character:FindFirstChildOfClass("Humanoid") or character:WaitForChild("Humanoid", 10)
			if camera and humanoid and humanoid:IsA("Humanoid") then
				camera.CameraType = Enum.CameraType.Custom
				camera.CameraSubject = humanoid
			end
		end
	end)
end

function CameraController.OnMatchStarted(payload: {[string]: any})
	if type(payload) ~= "table" or typeof(payload.cameraCFrame) ~= "CFrame" then
		return
	end
	local camera = currentCamera()
	if not camera then
		return
	end
	if not active then
		savedCameraSubject = camera.CameraSubject
		savedFieldOfView = camera.FieldOfView
	end
	active = true
	cancelTween()
	camera.CameraType = Enum.CameraType.Scriptable
	if payload.tutorialMode == true then
		camera.CFrame = payload.cameraCFrame
		cameraTween = nil
		return
	end
	local tweenInfo = TweenInfo.new(Config.Timing.RoundIntro, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	cameraTween = TweenService:Create(camera, tweenInfo, { CFrame = payload.cameraCFrame })
	cameraTween:Play()
end

function CameraController.OnMatchEnded(_payload: any?)
	active = false
	cancelTween()
	local camera = currentCamera()
	if not camera then
		return
	end
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid then
		camera.CameraSubject = humanoid
	elseif savedCameraSubject and savedCameraSubject.Parent then
		camera.CameraSubject = savedCameraSubject
	end
	camera.CameraType = Enum.CameraType.Custom
	if savedFieldOfView then
		camera.FieldOfView = savedFieldOfView
	end
	savedCameraSubject = nil
	savedFieldOfView = nil
end

return CameraController
