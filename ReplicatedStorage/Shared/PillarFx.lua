local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local PillarFx = {}

local warnedFunctions: {[string]: boolean} = {}
local crownHeadConnections: {[BillboardGui]: {RBXScriptConnection}} = setmetatable({}, { __mode = "k" })
local crownPopTweens: {[BillboardGui]: Tween} = setmetatable({}, { __mode = "k" })
local crownCharacters: {[BillboardGui]: Model} = setmetatable({}, { __mode = "k" })
local soundFadeTweens: {[Sound]: Tween} = setmetatable({}, { __mode = "k" })
local soundFadeConnections: {[Sound]: RBXScriptConnection} = setmetatable({}, { __mode = "k" })
local crownDepthModeReported = false

local function debugFx(message: string)
	if Config.Debug and Config.Debug.PillarFx == true then
		print("[PillarFx] " .. message)
	end
end

local function normalizeAssetId(value: any): string?
	if type(value) ~= "string" then return nil end
	local trimmed = string.match(value, "^%s*(.-)%s*$") or ""
	if trimmed == "" then return nil end
	if string.match(trimmed, "^%d+$") then
		return "rbxassetid://" .. trimmed
	end
	if string.match(trimmed, "^rbxassetid://%d+$") then
		return trimmed
	end
	return nil
end

local function textureForDebug(): string
	return normalizeAssetId(Config.PillarFx.ParticleTexture) or "default"
end

local function debugEmitter(emitter: ParticleEmitter)
	if Config.Debug and Config.Debug.PillarFx == true then
		debugFx(string.format(
			"emitter %s parent=%s enabled=%s rate=%g texture=%s shapeStyle=%s direction=%s",
			emitter.Name,
			emitter.Parent and emitter.Parent:GetFullName() or "nil",
			tostring(emitter.Enabled),
			emitter.Rate,
			textureForDebug(),
			tostring(emitter.ShapeStyle),
			tostring(emitter.EmissionDirection)
		))
	end
end

local function protect(functionName: string, callback: () -> any): any
	local ok, result = pcall(callback)
	if not ok and not warnedFunctions[functionName] then
		warnedFunctions[functionName] = true
		warn(string.format("[PillarFx] %s failed: %s", functionName, tostring(result)))
	end
	return if ok then result else nil
end

local function getPart(pillar: Instance): BasePart?
	if pillar:IsA("BasePart") then
		return pillar
	end
	if pillar:IsA("Model") then
		if pillar.PrimaryPart then return pillar.PrimaryPart end
		return pillar:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function countCreated(pillar: BasePart)
	local oldCount = pillar:GetAttribute("PillarFxCreatedCount")
	local nextCount = (if type(oldCount) == "number" then oldCount else 0) + 1
	pcall(function() pillar:SetAttribute("PillarFxCreatedCount", nextCount) end)
end

local function markCreated(instance: Instance, pillar: BasePart, parent: Instance?)
	local targetParent = parent or pillar
	pcall(function() instance:SetAttribute("PillarFx", true) end)
	pcall(function() instance.Parent = targetParent end)
	if instance.Parent == targetParent then
		countCreated(pillar)
	end
end

local function readRange(value: any, fallbackMin: number, fallbackMax: number): (number, number)
	if type(value) == "table" then
		return tonumber(value[1]) or fallbackMin, tonumber(value[2]) or fallbackMax
	end
	return fallbackMin, fallbackMax
end

local function findEmitter(pillar: BasePart, name: string): ParticleEmitter?
	local existing = pillar:FindFirstChild(name)
	if existing and existing:IsA("ParticleEmitter") and existing:GetAttribute("PillarFx") == true then
		return existing
	end
	return nil
end

local function configureEmitter(emitter: ParticleEmitter, settings: any, direction: Enum.NormalId)
	local lifeMin, lifeMax = readRange(settings.Lifetime, 0.5, 1)
	local speedMin, speedMax = readRange(settings.Speed, 0, 0)
	local rotationMin, rotationMax = readRange(settings.Rotation, 0, 0)
	local rotSpeedMin, rotSpeedMax = readRange(settings.RotSpeed, 0, 0)
	emitter.Shape = Enum.ParticleEmitterShape.Box
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	emitter.EmissionDirection = direction
	emitter.Rate = tonumber(settings.Rate) or 0
	emitter.Color = ColorSequence.new(settings.Color or Color3.new(1, 1, 1))
	local startSize = tonumber(settings.Size) or 1
	local endSize = tonumber(settings.EndSize) or 0
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, startSize),
		NumberSequenceKeypoint.new(1, endSize),
	})
	emitter.LightEmission = math.clamp(tonumber(settings.LightEmission) or 0, 0, 1)
	emitter.Lifetime = NumberRange.new(math.max(0.01, lifeMin), math.max(0.01, lifeMax))
	emitter.Speed = NumberRange.new(math.max(0, speedMin), math.max(0, speedMax))
	emitter.SpreadAngle = settings.SpreadAngle or Vector2.new(0, 0)
	emitter.Acceleration = settings.Acceleration or Vector3.zero
	emitter.Rotation = NumberRange.new(rotationMin, rotationMax)
	emitter.RotSpeed = NumberRange.new(rotSpeedMin, rotSpeedMax)
	emitter.Enabled = false
	local transparencyMin, transparencyMax = readRange(settings.Transparency, 0, 1)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, math.clamp(transparencyMin, 0, 1)),
		NumberSequenceKeypoint.new(1, math.clamp(transparencyMax, 0, 1)),
	})
	local texture = normalizeAssetId(Config.PillarFx.ParticleTexture)
	if texture then
		pcall(function() emitter.Texture = texture end)
	end
end

local function ensureEmitter(pillar: BasePart, name: string, settings: any, direction: Enum.NormalId): ParticleEmitter
	local emitter = findEmitter(pillar, name)
	if not emitter then
		emitter = Instance.new("ParticleEmitter")
		emitter.Name = name
		markCreated(emitter, pillar)
	end
	configureEmitter(emitter, settings, direction)
	return emitter
end

local function findSound(pillar: BasePart, name: string): Sound?
	local existing = pillar:FindFirstChild(name)
	if existing and existing:IsA("Sound") and existing:GetAttribute("PillarFx") == true then
		return existing
	end
	return nil
end

local function makeSound(pillar: BasePart, name: string, settings: any, parent: Instance?): Sound?
	local assetId = normalizeAssetId(settings and settings.Id)
	if not assetId then return nil end
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.Volume = math.max(0, tonumber(settings.Volume) or 0.5)
	sound.RollOffMaxDistance = math.max(1, tonumber(Config.PillarFx.Sounds.RollOffMaxDistance) or 120)
	pcall(function() sound.SoundId = assetId end)
	markCreated(sound, pillar, parent)
	return sound
end

local function cancelSoundFade(sound: Sound)
	local connection = soundFadeConnections[sound]
	if connection then
		connection:Disconnect()
		soundFadeConnections[sound] = nil
	end
	local tween = soundFadeTweens[sound]
	if tween then
		tween:Cancel()
		soundFadeTweens[sound] = nil
	end
end

local function playGrowLoop(pillar: BasePart)
	local soundConfig = Config.PillarFx.Sounds and Config.PillarFx.Sounds.GrowLoop
	if not normalizeAssetId(soundConfig and soundConfig.Id) then return end
	local sound = findSound(pillar, "PillarFxGrowLoop")
	if not sound then
		sound = makeSound(pillar, "PillarFxGrowLoop", soundConfig, pillar)
	end
	if not sound then return end
	cancelSoundFade(sound)
	sound.Volume = math.max(0, tonumber(soundConfig.Volume) or 0.5)
	sound.Looped = true
	if not sound.IsPlaying then sound:Play() end
end

local function fadeGrowLoop(pillar: BasePart)
	local sound = findSound(pillar, "PillarFxGrowLoop")
	if not sound then return end
	cancelSoundFade(sound)
	local tween = TweenService:Create(sound, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Volume = 0 })
	soundFadeTweens[sound] = tween
	soundFadeConnections[sound] = tween.Completed:Connect(function(playbackState)
		soundFadeConnections[sound] = nil
		soundFadeTweens[sound] = nil
		if playbackState == Enum.PlaybackState.Completed and sound.Parent then
			sound:Stop()
			sound:Destroy()
		end
	end)
	tween:Play()
end

local function playOneShot(pillar: BasePart, name: string, settings: any, parent: Instance?): Sound?
	local sound = makeSound(pillar, name, settings, parent)
	if not sound then return nil end
	sound:Play()
	Debris:AddItem(sound, 6)
	return sound
end

local function crownHeadConnectionsClear(gui: BillboardGui)
	local connections = crownHeadConnections[gui]
	if connections then
		for _, connection in ipairs(connections) do connection:Disconnect() end
		crownHeadConnections[gui] = nil
	end
end

local function cancelCrownPop(gui: BillboardGui)
	local tween = crownPopTweens[gui]
	if tween then
		tween:Cancel()
		crownPopTweens[gui] = nil
	end
end

local function destroyCrown(gui: BillboardGui)
	crownHeadConnectionsClear(gui)
	cancelCrownPop(gui)
	crownCharacters[gui] = nil
	if gui.Parent then gui:Destroy() end
end

local function crownSizeStuds(config: any): number
	return math.max(0, tonumber(config.SizeStuds) or 0)
end

local function chooseCrownAnchor(
	pillar: BasePart,
	config: any,
	adorneePart: BasePart?,
	storedCharacter: Model?,
	forcePillar: boolean?
): (BasePart, string, number, BasePart?, Model?)
	local character = storedCharacter
	if adorneePart and adorneePart:IsA("BasePart") then
		local parentModel = adorneePart.Parent
		if parentModel and parentModel:IsA("Model") then character = parentModel end
	end
	local head: BasePart? = nil
	if adorneePart and adorneePart:IsA("BasePart") and adorneePart.Name == "Head" and adorneePart.Parent == character then
		head = adorneePart
	elseif character and character.Parent then
		local foundHead = character:FindFirstChild("Head")
		if foundHead and foundHead:IsA("BasePart") then head = foundHead end
	end
	local root: BasePart? = nil
	if character and character.Parent then
		local foundRoot = character:FindFirstChild("HumanoidRootPart")
		if foundRoot and foundRoot:IsA("BasePart") then root = foundRoot end
	end
	if not forcePillar and head and head.Parent == character and tostring(config.Anchor or "Head") == "Head" then
		local sizeStuds = crownSizeStuds(config)
		local offsetY = head.Size.Y / 2 + sizeStuds / 2 + (tonumber(config.HeadTopOffset) or 0)
		return head, "head", offsetY, head, character
	end
	if not forcePillar and root then
		return root, "root", tonumber(config.FallbackRootHeight) or 2.7, head, character
	end
	local pillarOffset = pillar.Size.Y / 2 + (tonumber(config.FallbackAbovePillarTop) or 5.6)
	return pillar, "pillar", pillarOffset, head, character
end

local function crownOffsetForPillar(pillar: BasePart, config: any): number
	return pillar.Size.Y / 2 + (tonumber(config.FallbackAbovePillarTop) or 5.6)
end

local function fallbackCrownToPillar(gui: BillboardGui, pillar: BasePart)
	if not gui.Parent or gui:GetAttribute("PillarFxDying") == true then return end
	crownHeadConnectionsClear(gui)
	local character = crownCharacters[gui]
	local root: BasePart? = nil
	if character and character.Parent then
		local foundRoot = character:FindFirstChild("HumanoidRootPart")
		if foundRoot and foundRoot:IsA("BasePart") then root = foundRoot end
	end
	if root then
		gui.Adornee = root
		gui.StudsOffset = Vector3.new(0, tonumber(Config.PillarFx.Crown.FallbackRootHeight) or 2.7, 0)
		debugFx(string.format("crown anchor fallback %s anchor=root", pillar.Name))
	else
		gui.Adornee = pillar
		gui.StudsOffset = Vector3.new(0, crownOffsetForPillar(pillar, Config.PillarFx.Crown), 0)
		debugFx(string.format("crown anchor fallback %s anchor=pillar", pillar.Name))
	end
end

local function watchCrownHead(gui: BillboardGui, pillar: BasePart, head: BasePart?, character: Model?)
	crownHeadConnectionsClear(gui)
	if not head or not character then return end
	crownCharacters[gui] = character
	local function checkHead()
		if not head.Parent or head.Parent ~= character or not head:IsDescendantOf(character) then
			fallbackCrownToPillar(gui, pillar)
		end
	end
	local ancestryConnection = head.AncestryChanged:Connect(checkHead)
	local destroyingConnection = head.Destroying:Connect(function()
		fallbackCrownToPillar(gui, pillar)
	end)
	crownHeadConnections[gui] = { ancestryConnection, destroyingConnection }
end

local function getHeadTopY(head: BasePart?): string
	if not head or not head.Parent then return "none" end
	return string.format("%.3f", head.Position.Y + head.Size.Y / 2)
end

local function nameTagWorldY(pillar: BasePart): string
	local nameTag = pillar:FindFirstChild("NameTag")
	if nameTag and nameTag:IsA("BillboardGui") then
		return string.format("%.3f", pillar.Position.Y + nameTag.StudsOffset.Y)
	end
	return "none"
end

local function makeCrown(pillar: BasePart, anchor: BasePart, anchorName: string, offsetY: number): (BillboardGui, UIScale, string)
	local config = Config.PillarFx.Crown
	local gui = Instance.new("BillboardGui")
	gui.Name = "Crown"
	gui.Adornee = anchor
	gui.AlwaysOnTop = config.AlwaysOnTop == true
	gui.MaxDistance = tonumber(config.MaxDistance) or 250
	local sizeStuds = crownSizeStuds(config)
	if sizeStuds > 0 then
		gui.Size = UDim2.fromScale(sizeStuds, sizeStuds)
	else
		local legacySize = math.max(1, tonumber(config.Size) or 48)
		gui.Size = UDim2.fromOffset(legacySize, legacySize)
	end
	gui.StudsOffset = Vector3.new(0, offsetY, 0)
	markCreated(gui, pillar)

	local content = Instance.new("Frame")
	content.Name = "CrownContent"
	content.BackgroundTransparency = 1
	content.BorderSizePixel = 0
	content.AnchorPoint = Vector2.new(0.5, 0.5)
	content.Position = UDim2.fromScale(0.5, 0.5)
	content.Size = UDim2.fromScale(1, 1)
	markCreated(content, pillar, gui)

	local scale = Instance.new("UIScale")
	scale.Name = "CrownPopScale"
	scale.Scale = 0
	markCreated(scale, pillar, content)

	local imageId = normalizeAssetId(config.ImageId)
	local mode = if imageId then "image" else "text"
	if imageId then
		local image = Instance.new("ImageLabel")
		image.Name = "CrownImage"
		image.BackgroundTransparency = 1
		image.Size = UDim2.fromScale(1, 1)
		image.ScaleType = Enum.ScaleType.Fit
		pcall(function() image.Image = imageId end)
		markCreated(image, pillar, content)
	else
		local label = Instance.new("TextLabel")
		label.Name = "CrownText"
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Text = tostring(config.Text or "👑")
		label.TextScaled = true
		label.Font = config.Font or Enum.Font.GothamBlack
		label.TextColor3 = config.TextColor or Color3.fromRGB(255, 214, 64)
		label.TextStrokeColor3 = config.TextStrokeColor or Color3.fromRGB(40, 30, 10)
		label.TextStrokeTransparency = tonumber(config.TextStrokeTransparency) or 0.15
		markCreated(label, pillar, content)
	end

	local popTime = math.max(0, tonumber(config.PopTime) or 0.25)
	local popStyle = config.PopEasing or Enum.EasingStyle.Back
	local popTween = TweenService:Create(scale, TweenInfo.new(popTime, popStyle, Enum.EasingDirection.Out), { Scale = 1 })
	popTween:Play()
	debugFx(string.format(
		"crown created %s anchor=%s offsetY=%.3f sizeStuds=%.3f",
		pillar.Name,
		anchorName,
		offsetY,
		sizeStuds
	))
	local worldY = anchor.Position.Y + offsetY
	debugFx(string.format(
		"crown worldY=%.3f nameTagWorldY=%s headTopWorldY=%s",
		worldY,
		nameTagWorldY(pillar),
		getHeadTopY(if anchorName == "head" then anchor else nil)
	))
	return gui, scale, mode
end

local function emitCrownBurst(pillar: BasePart, head: BasePart?, soundConfig: any)
	local crownConfig = Config.PillarFx.Crown
	local burstConfig = crownConfig.Burst
	local burstEnabled = burstConfig and burstConfig.Enabled == true
	local soundId = normalizeAssetId(soundConfig and soundConfig.Id)
	if not burstEnabled and not soundId then return end

	local attachment = Instance.new("Attachment")
	attachment.Name = "PillarFxCrownFxPoint"
	if head and head.Parent then
		local headTop = head.Position + Vector3.new(0, head.Size.Y / 2 + (tonumber(crownConfig.HeadTopOffset) or 0), 0)
		attachment.Position = pillar.CFrame:PointToObjectSpace(headTop)
	else
		attachment.Position = Vector3.new(0, pillar.Size.Y / 2 + 0.08, 0)
	end
	markCreated(attachment, pillar)

	if burstEnabled then
		local sparks = Config.PillarFx.GrowSparks
		if sparks then
			local settings = table.clone(sparks)
			settings.Rate = 0
			settings.Color = Color3.fromRGB(255, 214, 64)
			settings.Lifetime = { 0.35, 0.7 }
			settings.Speed = { 3, 7 }
			settings.Acceleration = Vector3.new(0, 2, 0)
			local emitter = Instance.new("ParticleEmitter")
			emitter.Name = "PillarFxCrownBurst"
			configureEmitter(emitter, settings, Enum.NormalId.Top)
			markCreated(emitter, pillar, attachment)
			emitter:Emit(math.max(0, math.floor(tonumber(burstConfig.Count) or 0)))
			debugFx(string.format("crown burst %s emit=%d", pillar.Name, math.max(0, math.floor(tonumber(burstConfig.Count) or 0))))
		end
	end

	if soundId then
		local sound = makeSound(pillar, "PillarFxCrownSound", soundConfig, attachment)
		if sound then
			sound:Play()
			Debris:AddItem(sound, 6)
		end
	end
	Debris:AddItem(attachment, if soundId then 6 else 1)
end

local function startGrowSideEmitters(part: BasePart, settings: any)
	if not settings or settings.Enabled ~= true then return end
	local faces = {
		{ Name = "Front", Direction = Enum.NormalId.Front },
		{ Name = "Back", Direction = Enum.NormalId.Back },
		{ Name = "Left", Direction = Enum.NormalId.Left },
		{ Name = "Right", Direction = Enum.NormalId.Right },
	}
	for _, face in ipairs(faces) do
		local emitter = ensureEmitter(part, "PillarFxGrowSide" .. face.Name, settings, face.Direction)
		emitter.Enabled = true
		debugEmitter(emitter)
	end
end

local function stopGrowSideEmitters(part: BasePart)
	for _, faceName in ipairs({ "Front", "Back", "Left", "Right" }) do
		local emitter = findEmitter(part, "PillarFxGrowSide" .. faceName)
		if emitter then emitter.Enabled = false end
	end
end

function PillarFx.StartGrow(pillar: Instance)
	protect("StartGrow", function()
		if not Config.PillarFx or Config.PillarFx.Enabled ~= true then return end
		local part = getPart(pillar)
		if not part then return end
		local config = Config.PillarFx
		if config.GrowDust and config.GrowDust.Enabled == true then
			local dust = ensureEmitter(part, "PillarFxGrowDust", config.GrowDust, Enum.NormalId.Bottom)
			dust.Enabled = true
			debugEmitter(dust)
		end
		if config.GrowSparks and config.GrowSparks.Enabled == true then
			local sparks = ensureEmitter(part, "PillarFxGrowSparks", config.GrowSparks, Enum.NormalId.Top)
			sparks.Enabled = true
			debugEmitter(sparks)
		end
		startGrowSideEmitters(part, config.GrowSide)
		playGrowLoop(part)
	end)
end

function PillarFx.StopGrow(pillar: Instance)
	protect("StopGrow", function()
		local part = getPart(pillar)
		if not part then return end
		local dust = findEmitter(part, "PillarFxGrowDust")
		local sparks = findEmitter(part, "PillarFxGrowSparks")
		if dust then dust.Enabled = false end
		if sparks then sparks.Enabled = false end
		stopGrowSideEmitters(part)
		fadeGrowLoop(part)
	end)
end

function PillarFx.Landed(pillar: Instance)
	protect("Landed", function()
		if not Config.PillarFx or Config.PillarFx.Enabled ~= true then return end
		local landing = Config.PillarFx.Landing
		if not landing or landing.Enabled ~= true then return end
		local part = getPart(pillar)
		if not part then return end
		local dustConfig = Config.PillarFx.GrowDust
		local dustCount = math.max(0, math.floor(tonumber(landing.DustCount) or 0))
		if dustConfig and dustConfig.Enabled == true then
			local dust = ensureEmitter(part, "PillarFxGrowDust", dustConfig, Enum.NormalId.Bottom)
			dust.Enabled = false
			dust:Emit(dustCount)
		end
		debugFx(string.format("landed %s emit=%d", part.Name, dustCount))

		local topBurst = landing.TopBurst
		local sparks = Config.PillarFx.GrowSparks
		if topBurst and topBurst.Enabled == true and sparks and sparks.Enabled == true then
			local settings = table.clone(sparks)
			settings.Rate = 0
			settings.Lifetime = { 0.18, 0.35 }
			settings.Speed = { 7, 12 }
			local emitter = ensureEmitter(part, "PillarFxLandingTopBurst", settings, Enum.NormalId.Top)
			emitter.Enabled = false
			local topCount = math.max(0, math.floor(tonumber(topBurst.Count) or 0))
			emitter:Emit(topCount)
			Debris:AddItem(emitter, 0.75)
			debugFx(string.format("landed top %s emit=%d", part.Name, topCount))
		end
		local sounds = Config.PillarFx.Sounds
		if sounds then playOneShot(part, "PillarFxLandSound", sounds.Land, part) end
	end)
end

function PillarFx.SetCrown(pillar: Instance, on: boolean, score: number?, adorneePart: BasePart?)
	protect("SetCrown", function()
		if not Config.PillarFx then return end
		local part = getPart(pillar)
		if not part then return end
		local crownConfig = Config.PillarFx.Crown
		if not crownConfig then return end
		local existing = part:FindFirstChild("Crown")
		local hasFxCrown = existing ~= nil and existing:GetAttribute("PillarFx") == true and existing:IsA("BillboardGui")
		if on then
			if Config.PillarFx.Enabled ~= true or crownConfig.Enabled ~= true then return end
			if hasFxCrown and existing:GetAttribute("PillarFxDying") == true then
				destroyCrown(existing :: BillboardGui)
				existing = nil
				hasFxCrown = false
			end
			if hasFxCrown then
				local crown = existing :: BillboardGui
				cancelCrownPop(crown)
				local storedCharacter = crownCharacters[crown]
				local anchor, anchorName, offsetY, head, character = chooseCrownAnchor(part, crownConfig, adorneePart, storedCharacter)
				crown.Adornee = anchor
				crown.AlwaysOnTop = crownConfig.AlwaysOnTop == true
				crown.StudsOffset = Vector3.new(0, offsetY, 0)
				local sizeStuds = crownSizeStuds(crownConfig)
				if sizeStuds > 0 then
					crown.Size = UDim2.fromScale(sizeStuds, sizeStuds)
				end
				crownCharacters[crown] = character
				watchCrownHead(crown, part, head, character)
				debugFx(string.format("crown refresh %s anchor=%s offsetY=%.3f", part.Name, anchorName, offsetY))
			else
				local storedCharacter = if adorneePart and adorneePart.Parent and adorneePart.Parent:IsA("Model") then adorneePart.Parent else nil
				local anchor, anchorName, offsetY, head, character = chooseCrownAnchor(part, crownConfig, adorneePart, storedCharacter)
				local crown, _scale, mode = makeCrown(part, anchor, anchorName, offsetY)
				crownCharacters[crown] = character
				debugFx(string.format("crown mode %s=%s", part.Name, mode))
				watchCrownHead(crown, part, head, character)
				emitCrownBurst(part, head, Config.PillarFx.Sounds and Config.PillarFx.Sounds.Crown)
				if Config.Debug and Config.Debug.PillarFx == true and not crownDepthModeReported then
					crownDepthModeReported = true
					debugFx("crown AlwaysOnTop=" .. tostring(crownConfig.AlwaysOnTop == true))
				end
			end
		elseif hasFxCrown then
			local crown = existing :: BillboardGui
			if crown:GetAttribute("PillarFxDying") ~= true then
				crownHeadConnectionsClear(crown)
				crown:SetAttribute("PillarFxDying", true)
				local scale = crown:FindFirstChild("CrownContent")
				local uiScale = scale and scale:FindFirstChild("CrownPopScale")
				if uiScale and uiScale:IsA("UIScale") then
					local tween = TweenService:Create(
						uiScale,
						TweenInfo.new(math.max(0, tonumber(crownConfig.PopOutTime) or 0.15), Enum.EasingStyle.Back, Enum.EasingDirection.In),
						{ Scale = 0 }
					)
					crownPopTweens[crown] = tween
					tween.Completed:Once(function(playbackState)
						if playbackState == Enum.PlaybackState.Completed then destroyCrown(crown) end
					end)
					tween:Play()
				else
					destroyCrown(crown)
				end
				debugFx("crown off " .. part.Name)
			end
		end
	end)
end

function PillarFx.Confetti(pillar: Instance)
	protect("Confetti", function()
		if not Config.PillarFx or Config.PillarFx.Enabled ~= true then return end
		local config = Config.PillarFx.Confetti
		if not config or config.Enabled ~= true then return end
		local part = getPart(pillar)
		if not part then return end
		local colors = config.Colors
		if type(colors) ~= "table" or #colors == 0 then return end
		local count = math.max(0, math.floor(tonumber(config.Count) or 0))
		local perColor = math.floor(count / #colors)
		local extra = count - perColor * #colors
		for index, color in ipairs(colors) do
			local emitter = Instance.new("ParticleEmitter")
			emitter.Name = "PillarFxConfetti"
			configureEmitter(emitter, {
				Rate = config.Rate,
				Color = color,
				Size = config.Size,
				EndSize = config.EndSize,
				LightEmission = config.LightEmission,
				Lifetime = config.Lifetime,
				Speed = config.Speed,
				SpreadAngle = config.SpreadAngle,
				Acceleration = config.Acceleration,
				RotSpeed = config.RotSpeed,
				Rotation = config.Rotation,
				Transparency = config.Transparency,
			}, Enum.NormalId.Top)
			emitter.Drag = tonumber(config.Drag) or 0
			markCreated(emitter, part)
			local burstCount = perColor + (if index <= extra then 1 else 0)
			emitter:Emit(burstCount)
			Debris:AddItem(emitter, math.max(0.1, tonumber(config.Duration) or 3))
			debugFx(string.format("confetti burst %s color=%d count=%d", part.Name, index, burstCount))
		end
		debugFx(string.format("confetti %s emitters=%d total=%d perColor=%d", part.Name, #colors, count, perColor))
	end)
end

function PillarFx.Clear(pillar: Instance)
	protect("Clear", function()
		local part = getPart(pillar)
		if not part then return end
		local marked: {Instance} = {}
		for _, descendant in ipairs(part:GetDescendants()) do
			if descendant:GetAttribute("PillarFx") == true then
				table.insert(marked, descendant)
			end
		end
		local removedCount = #marked
		for _, instance in ipairs(marked) do
			if instance:IsA("BillboardGui") then
				destroyCrown(instance)
			elseif instance:IsA("Sound") then
				cancelSoundFade(instance)
				instance:Destroy()
			elseif instance.Parent then
				instance:Destroy()
			end
		end
		pcall(function() part:SetAttribute("PillarFxCreatedCount", nil) end)
		if removedCount > 0 then debugFx("clear " .. part.Name) end
	end)
end

if Config.Debug and Config.Debug.PillarFx == true then
	print("[PillarFx] module loaded")
end

return PillarFx
