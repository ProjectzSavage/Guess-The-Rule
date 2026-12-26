local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local PillarFx = {}

local warnedFunctions: {[string]: boolean} = {}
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
		if pillar.PrimaryPart then
			return pillar.PrimaryPart
		end
		return pillar:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function countCreated(pillar: BasePart)
	local oldCount = pillar:GetAttribute("PillarFxCreatedCount")
	local nextCount = (if type(oldCount) == "number" then oldCount else 0) + 1
	pcall(function() pillar:SetAttribute("PillarFxCreatedCount", nextCount) end)
end

local function markCreated(instance: Instance, pillar: BasePart)
	pcall(function() instance:SetAttribute("PillarFx", true) end)
	pcall(function() instance.Parent = pillar end)
	if instance.Parent == pillar then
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

local function crownOffset(part: BasePart, config: any): (Vector3, number)
	local nameTag = part:FindFirstChild("NameTag")
	local tagOffset = Vector3.zero
	local tagHeightStuds = 0
	if nameTag and nameTag:IsA("BillboardGui") then
		tagOffset = nameTag.StudsOffset
		tagHeightStuds = nameTag.Size.Y.Scale * 2 + nameTag.Size.Y.Offset / 32
	end
	local yOffset = part.Size.Y / 2 + tagOffset.Y + tagHeightStuds + (tonumber(config.ExtraOffset) or 1.5)
	return Vector3.new(tagOffset.X, yOffset, tagOffset.Z), yOffset
end

local function makeCrown(pillar: BasePart): (BillboardGui, string, number)
	local config = Config.PillarFx.Crown
	local gui = Instance.new("BillboardGui")
	gui.Name = "Crown"
	gui.Adornee = pillar
	gui.AlwaysOnTop = true
	gui.MaxDistance = tonumber(config.MaxDistance) or 250
	local size = math.max(1, tonumber(config.Size) or 48)
	gui.Size = UDim2.fromOffset(size, size)
	local offset, offsetY = crownOffset(pillar, config)
	gui.StudsOffset = offset
	markCreated(gui, pillar)

	local content = Instance.new("Frame")
	content.Name = "CrownContent"
	content.BackgroundTransparency = 1
	content.BorderSizePixel = 0
	content.AnchorPoint = Vector2.new(0.5, 0.5)
	content.Position = UDim2.fromScale(0.5, 0.5)
	content.Size = UDim2.fromScale(1, 1)
	markCreated(content, pillar)
	content.Parent = gui

	local scale = Instance.new("UIScale")
	scale.Name = "CrownPopScale"
	scale.Scale = 0
	markCreated(scale, pillar)
	scale.Parent = content

	local imageId = normalizeAssetId(config.ImageId)
	local mode = if imageId then "image" else "text"
	if imageId then
		local image = Instance.new("ImageLabel")
		image.Name = "CrownImage"
		image.BackgroundTransparency = 1
		image.Size = UDim2.fromScale(1, 1)
		image.ScaleType = Enum.ScaleType.Fit
		pcall(function() image.Image = imageId end)
		markCreated(image, pillar)
		image.Parent = content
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
		markCreated(label, pillar)
		label.Parent = content
	end

	local tweenInfo = TweenInfo.new(
		math.max(0, tonumber(config.PopTime) or 0.25),
		config.PopEasing or Enum.EasingStyle.Back,
		Enum.EasingDirection.Out
	)
	local popTween = TweenService:Create(scale, tweenInfo, { Scale = 1 })
	popTween:Play()
	return gui, mode, offsetY
end

function PillarFx.StartGrow(pillar: Instance)
	protect("StartGrow", function()
		if not Config.PillarFx or Config.PillarFx.Enabled ~= true then return end
		local part = getPart(pillar)
		if not part then return end
		local config = Config.PillarFx
		local dust = config.GrowDust
		local sparks = config.GrowSparks
		if dust and dust.Enabled == true then
			local emitter = ensureEmitter(part, "PillarFxGrowDust", dust, Enum.NormalId.Bottom)
			emitter.Enabled = true
			debugEmitter(emitter)
		end
		if sparks and sparks.Enabled == true then
			local emitter = ensureEmitter(part, "PillarFxGrowSparks", sparks, Enum.NormalId.Top)
			emitter.Enabled = true
			debugEmitter(emitter)
		end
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
	end)
end

function PillarFx.Landed(pillar: Instance)
	protect("Landed", function()
		if not Config.PillarFx or Config.PillarFx.Enabled ~= true then return end
		local landing = Config.PillarFx.Landing
		local dustConfig = Config.PillarFx.GrowDust
		if not landing or landing.Enabled ~= true or not dustConfig or dustConfig.Enabled ~= true then return end
		local part = getPart(pillar)
		if not part then return end
		local dust = ensureEmitter(part, "PillarFxGrowDust", dustConfig, Enum.NormalId.Bottom)
		dust.Enabled = false
		local emitCount = math.max(0, math.floor(tonumber(landing.DustCount) or 0))
		dust:Emit(emitCount)
		debugFx(string.format("landed %s emit=%d", part.Name, emitCount))
	end)
end

function PillarFx.SetCrown(pillar: Instance, on: boolean, score: number?)
	protect("SetCrown", function()
		if not Config.PillarFx then return end
		if on and Config.PillarFx.Enabled ~= true then return end
		local crownConfig = Config.PillarFx.Crown
		if on and (not crownConfig or crownConfig.Enabled ~= true) then return end
		local part = getPart(pillar)
		if not part then return end
		local existing = part:FindFirstChild("Crown")
		local hasFxCrown = existing ~= nil and existing:GetAttribute("PillarFx") == true
		if on then
			if hasFxCrown then
				local offset, offsetY = crownOffset(part, crownConfig)
				local crown = existing :: BillboardGui
				crown.StudsOffset = offset
				crown.AlwaysOnTop = true
				debugFx(string.format("crown refresh %s offsetY=%.3f", part.Name, offsetY))
			else
				local _, mode, offsetY = makeCrown(part)
				debugFx(string.format("crown created %s mode=%s offsetY=%.3f size=%g", part.Name, mode, offsetY, tonumber(crownConfig.Size) or 48))
				if not crownDepthModeReported and Config.Debug and Config.Debug.PillarFx == true then
					crownDepthModeReported = true
					debugFx("crown AlwaysOnTop=true")
				end
			end
		elseif hasFxCrown then
			existing:Destroy()
			debugFx("crown off " .. part.Name)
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
				Enabled = false,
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
				Drag = config.Drag,
			}, Enum.NormalId.Top)
			emitter.Drag = tonumber(config.Drag) or 0
			markCreated(emitter, part)
			emitter.Enabled = false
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
			if instance.Parent then instance:Destroy() end
		end
		pcall(function() part:SetAttribute("PillarFxCreatedCount", nil) end)
		if removedCount > 0 then debugFx("clear " .. part.Name) end
	end)
end

if Config.Debug and Config.Debug.PillarFx == true then
	print("[PillarFx] module loaded")
end

return PillarFx
