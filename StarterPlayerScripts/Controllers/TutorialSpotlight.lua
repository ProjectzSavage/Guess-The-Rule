local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local TutorialSpotlight = {}

local gui: ScreenGui? = nil
local root: Frame? = nil
local dimFrames: {Frame} = {}
local ring: Frame? = nil
local ringStroke: UIStroke? = nil
local pointer: TextLabel? = nil
local holeSink: Frame? = nil
local renderConnection: RBXScriptConnection? = nil
local activeTweens: {Tween} = {}
local targets: {any} = {}
local settings: {[string]: any} = {}
local currentHole: {X: number, Y: number, W: number, H: number}? = nil
local currentDimTransparency = 1
local lastResolvedAt = 0
local waitExpired = false
local showing = false
local token = 0
local pointerClock = 0
local pointerBase = Vector2.zero
local markerTarget: any = nil
local timeoutCallback: (() -> ())? = nil
local timeoutWarned = false
local debugResolved = false
local stepName = "?"
local failedPath = "<unknown>"

local function cancelTweens()
	local pending = table.clone(activeTweens)
	table.clear(activeTweens)
	for _, tween in ipairs(pending) do pcall(function() tween:Cancel() end) end
end

local function disconnectRender()
	if renderConnection then
		renderConnection:Disconnect()
		renderConnection = nil
	end
end

local function setInteractable(object: GuiObject, value: boolean)
	pcall(function() object.Interactable = value end)
end

local function setFrameRect(frame: GuiObject, x: number, y: number, width: number, height: number)
	frame.Position = UDim2.fromOffset(x, y)
	frame.Size = UDim2.fromOffset(math.max(0, width), math.max(0, height))
end

local function intersect(rect: {X: number, Y: number, W: number, H: number}, clip: {X: number, Y: number, W: number, H: number}): {X: number, Y: number, W: number, H: number}?
	local left = math.max(rect.X, clip.X)
	local top = math.max(rect.Y, clip.Y)
	local right = math.min(rect.X + rect.W, clip.X + clip.W)
	local bottom = math.min(rect.Y + rect.H, clip.Y + clip.H)
	if right <= left or bottom <= top then return nil end
	return { X = left, Y = top, W = right - left, H = bottom - top }
end

local function isVisibleThroughAncestors(target: GuiObject): boolean
	local ancestor: Instance? = target
	while ancestor and ancestor ~= gui do
		if ancestor:IsA("GuiObject") and not ancestor.Visible then return false end
		ancestor = ancestor.Parent
	end
	return true
end

local function rectForTarget(target: Instance): {X: number, Y: number, W: number, H: number}?
	local activeRoot = root
	if not activeRoot or not gui or not gui.Enabled or not target:IsA("GuiObject") or not target.Parent or not target:IsDescendantOf(gui) or not isVisibleThroughAncestors(target) then return nil end
	local size = target.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then return nil end
	local origin = activeRoot.AbsolutePosition
	local rect = {
		X = target.AbsolutePosition.X - origin.X,
		Y = target.AbsolutePosition.Y - origin.Y,
		W = size.X,
		H = size.Y,
	}
	local ancestor = target.Parent
	while ancestor and ancestor ~= gui do
		if ancestor:IsA("GuiObject") and (ancestor:IsA("ScrollingFrame") or ancestor.ClipsDescendants) then
			local clipOrigin = ancestor.AbsolutePosition - origin
			local clipRect = {
				X = clipOrigin.X,
				Y = clipOrigin.Y,
				W = ancestor.AbsoluteSize.X,
				H = ancestor.AbsoluteSize.Y,
			}
			local clipped = intersect(rect, clipRect)
			if not clipped then return nil end
			rect = clipped
		end
		ancestor = ancestor.Parent
	end
	return rect
end

local function resolveTargets(): {X: number, Y: number, W: number, H: number}?
	local union: {X: number, Y: number, W: number, H: number}? = nil
	for _, targetEntry in ipairs(targets) do
		local candidate: any = targetEntry
		if type(candidate) == "function" then
			local ok, result = pcall(candidate)
			candidate = if ok then result else nil
		end
		if typeof(candidate) == "Instance" and candidate:IsA("GuiObject") then
			failedPath = candidate:GetFullName()
			local rect = rectForTarget(candidate)
			if rect then
				if not union then
					union = table.clone(rect)
				else
					local left = math.min(union.X, rect.X)
					local top = math.min(union.Y, rect.Y)
					local right = math.max(union.X + union.W, rect.X + rect.W)
					local bottom = math.max(union.Y + union.H, rect.Y + rect.H)
					union = { X = left, Y = top, W = right - left, H = bottom - top }
				end
			end
		end
	end
	if not union then return nil end
	local activeRoot = root
	if not activeRoot then return nil end
	local padding = math.max(0, tonumber(settings.Padding) or 0)
	local rootSize = activeRoot.AbsoluteSize
	local left = math.clamp(union.X - padding, 0, rootSize.X)
	local top = math.clamp(union.Y - padding, 0, rootSize.Y)
	local right = math.clamp(union.X + union.W + padding, 0, rootSize.X)
	local bottom = math.clamp(union.Y + union.H + padding, 0, rootSize.Y)
	if right <= left or bottom <= top then return nil end
	return { X = left, Y = top, W = right - left, H = bottom - top }
end

local function setBlocking(block: boolean, interactive: boolean)
	for _, frame in ipairs(dimFrames) do
		frame.Active = showing and block
		setInteractable(frame, showing and block)
	end
	if holeSink then
		local hasHole = currentHole ~= nil
		holeSink.Visible = showing and block and hasHole and not interactive
		holeSink.Active = showing and block and hasHole and not interactive
		setInteractable(holeSink, showing and block and hasHole and not interactive)
	end
end

local function arrangeDim(hole: {X: number, Y: number, W: number, H: number}?)
	local activeRoot = root
	if not activeRoot or #dimFrames < 4 then return end
	local width = activeRoot.AbsoluteSize.X
	local height = activeRoot.AbsoluteSize.Y
	if not hole then
		setFrameRect(dimFrames[1], 0, 0, width, height)
		for index = 2, 4 do setFrameRect(dimFrames[index], 0, 0, 0, 0) end
		if ring then ring.Visible = false end
		if pointer then pointer.Visible = false end
		if holeSink then
			holeSink.Visible = false
			holeSink.Active = false
			setInteractable(holeSink, false)
		end
		return
	end
	local left = math.clamp(hole.X, 0, width)
	local top = math.clamp(hole.Y, 0, height)
	local right = math.clamp(hole.X + hole.W, 0, width)
	local bottom = math.clamp(hole.Y + hole.H, 0, height)
	local verticalStart = math.max(0, top - 1)
	local verticalEnd = math.min(height, bottom + 1)
	setFrameRect(dimFrames[1], 0, 0, width, top)
	setFrameRect(dimFrames[2], 0, bottom, width, height - bottom)
	setFrameRect(dimFrames[3], 0, verticalStart, left, verticalEnd - verticalStart)
	setFrameRect(dimFrames[4], right, verticalStart, width - right, verticalEnd - verticalStart)
	if ring then
		ring.Visible = settings.Ring == true
		setFrameRect(ring, left, top, right - left, bottom - top)
	end
	if pointer then
		pointer.Visible = settings.Pointer == true
		local markerRect: {X: number, Y: number, W: number, H: number}? = nil
		if type(markerTarget) == "function" then local ok, result = pcall(markerTarget); if ok and typeof(result) == "Instance" and result:IsA("GuiObject") then markerRect = rectForTarget(result) end end
		local x: number
		local y: number
		if markerRect then
			x = math.clamp(markerRect.X + markerRect.W * 0.5, left, right)
			y = math.clamp(markerRect.Y, top, bottom)
		else
			x = (left + right) * 0.5
			y = math.clamp(top, top, bottom)
		end
		pointerBase = Vector2.new(x, y)
		pointer.Position = UDim2.fromOffset(x, y)
	end
	if holeSink then
		local center = Vector2.new((left + right) * 0.5, (top + bottom) * 0.5)
		holeSink.AnchorPoint = Vector2.new(0.5, 0.5)
		holeSink.Position = UDim2.fromOffset(center.X, center.Y)
		holeSink.Size = UDim2.fromOffset(right - left, bottom - top)
	end
end

local function configure(opts: {[string]: any}?)
	local defaults = Config.Tutorial.Spotlight
	local source = opts or {}
	local blockValue = if source.Block == nil then source.block else source.Block
	local interactiveValue = if source.Interactive == nil then source.interactive else source.Interactive
	settings = {
		Dim = tonumber(source.Dim) or defaults.Dim,
		DimColor = source.DimColor or defaults.DimColor,
		Padding = tonumber(source.Padding) or defaults.Padding,
		Follow = tonumber(source.Follow) or defaults.Follow,
		FadeTime = tonumber(source.FadeTime) or defaults.FadeTime,
		Block = if blockValue == nil then defaults.Block else blockValue == true,
		UnblockAfter = tonumber(source.UnblockAfter) or defaults.UnblockAfter,
		WaitTarget = tonumber(source.WaitTarget) or defaults.WaitTarget,
		Ring = if source.Ring == nil then defaults.Ring else source.Ring == true,
		RingColor = source.RingColor or defaults.RingColor,
		RingThickness = tonumber(source.RingThickness) or defaults.RingThickness,
		RingCorner = tonumber(source.RingCorner) or defaults.RingCorner,
		RingPulse = tonumber(source.RingPulse) or defaults.RingPulse,
		Pointer = if source.Pointer == nil then defaults.Pointer else source.Pointer == true,
		PointerText = source.PointerText or defaults.PointerText,
		Interactive = if interactiveValue == nil then defaults.Interactive else interactiveValue == true,
		Instant = source.Instant == nil and defaults.Instant == true or source.Instant == true,
	}
end

local function renderStep(dt: number, activeToken: number)
	if not showing or activeToken ~= token or not root or not root.Parent then return end
	local hole = if #targets == 0 then nil else resolveTargets()
	if waitExpired then
		currentHole = nil; arrangeDim(nil)
		for _, frame in ipairs(dimFrames) do frame.Visible = true; frame.Active = settings.Block == true; frame.BackgroundTransparency = settings.Dim; frame.BackgroundColor3 = settings.DimColor end
		if ring then ring.Visible = false end; if pointer then pointer.Visible = false end
		if holeSink then holeSink.Visible = false; holeSink.Active = false end
		setBlocking(settings.Block == true, settings.Interactive ~= false)
		return
	end
	if #targets > 0 and not hole then
		currentHole = nil
		arrangeDim(nil)
		for _, frame in ipairs(dimFrames) do frame.Visible = true; frame.Active = settings.Block == true; frame.BackgroundTransparency = settings.Dim; frame.BackgroundColor3 = settings.DimColor end
		if ring then ring.Visible = false end
		if pointer then pointer.Visible = false end
		if holeSink then holeSink.Visible = false; holeSink.Active = false end
		setBlocking(settings.Block == true, settings.Interactive ~= false)
		if os.clock() - lastResolvedAt > settings.WaitTarget and not timeoutWarned then
			waitExpired = true; timeoutWarned = true
			if Config.Debug.Tutorial == true then warn(string.format("%s: [Tutorial] step %s spotlight target unresolved token=%d path=%s; keeping full dim", Config.Game.DisplayName, stepName, activeToken, failedPath)) end
			if timeoutCallback then pcall(timeoutCallback) end
		end
		return
	end
	if #targets > 0 then
		waitExpired = false
		if not debugResolved and Config.Debug.Tutorial == true then
			debugResolved = true
			for _, entry in ipairs(targets) do
				local candidate: any = entry; if type(candidate) == "function" then local ok, value = pcall(candidate); candidate = if ok then value else nil end
				if typeof(candidate) == "Instance" and candidate:IsA("GuiObject") then local r = rectForTarget(candidate); if r then print(string.format("%s: [Tutorial] step %s target %s rect=(%.1f,%.1f,%.1f,%.1f)", Config.Game.DisplayName, stepName, candidate:GetFullName(), r.X, r.Y, r.W, r.H)) end end
			end
			if markerTarget then
				local ok, marker = pcall(markerTarget)
				local markerRect = if ok and typeof(marker) == "Instance" and marker:IsA("GuiObject") then rectForTarget(marker) else nil
				if markerRect then print(string.format("%s: [Tutorial] step %s marker %s rect=(%.1f,%.1f,%.1f,%.1f) fallback=none", Config.Game.DisplayName, stepName, marker:GetFullName(), markerRect.X, markerRect.Y, markerRect.W, markerRect.H))
				else print(string.format("%s: [Tutorial] step %s marker unresolved fallback=top-of-hole", Config.Game.DisplayName, stepName)) end
			elseif settings.Pointer == true then print(string.format("%s: [Tutorial] step %s pointer fallback=top-of-hole", Config.Game.DisplayName, stepName)) end
		end
		if Config.UI.Enabled ~= true or Config.UI.ReducedMotion == true or settings.Instant == true or settings.FadeTime <= 0 then
			currentDimTransparency = settings.Dim
		else
			local fadeAlpha = math.clamp(math.max(0, dt) / settings.FadeTime, 0, 1)
			currentDimTransparency += (settings.Dim - currentDimTransparency) * fadeAlpha
		end
		for _, frame in ipairs(dimFrames) do
			frame.Visible = true
			frame.BackgroundColor3 = settings.DimColor
			frame.BackgroundTransparency = currentDimTransparency
		end
	end
	if not currentHole or not hole then
		currentHole = if hole then table.clone(hole) else nil
		arrangeDim(currentHole)
	else
		local alpha = if Config.UI.Enabled ~= true or Config.UI.ReducedMotion == true or settings.Instant == true
			then 1
			else 1 - math.exp(-math.max(0, tonumber(settings.Follow) or 14) * math.max(0, dt))
		currentHole = {
			X = currentHole.X + (hole.X - currentHole.X) * alpha,
			Y = currentHole.Y + (hole.Y - currentHole.Y) * alpha,
			W = currentHole.W + (hole.W - currentHole.W) * alpha,
			H = currentHole.H + (hole.H - currentHole.H) * alpha,
		}
		arrangeDim(currentHole)
	end
	if #targets == 0 then
		for _, frame in ipairs(dimFrames) do
			frame.Visible = true
			frame.BackgroundColor3 = settings.DimColor
			frame.BackgroundTransparency = settings.Dim
		end
	end
	if pointer and pointer.Visible then
		if Config.UI.Enabled == true and Config.UI.ReducedMotion ~= true then
			pointerClock += dt
			pointer.Position = UDim2.fromOffset(pointerBase.X, pointerBase.Y + math.sin(pointerClock * 5) * 4)
		else
			pointer.Position = UDim2.fromOffset(pointerBase.X, pointerBase.Y)
		end
	end
	setBlocking(settings.Block == true, settings.Interactive ~= false)
end

local function makeDim(name: string): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = Config.Tutorial.Spotlight.DimColor
	frame.BackgroundTransparency = 1
	frame.Active = false
	frame.ZIndex = Config.Tutorial.ZIndex.Spotlight
	setInteractable(frame, false)
	return frame
end

function TutorialSpotlight.Init(screenGui: ScreenGui)
	TutorialSpotlight.Destroy()
	gui = screenGui
	local spotlightRoot = Instance.new("Frame")
	spotlightRoot.Name = "TutorialSpotlight"
	spotlightRoot.Size = UDim2.fromScale(1, 1)
	spotlightRoot.Position = UDim2.fromOffset(0, 0)
	spotlightRoot.BackgroundTransparency = 1
	spotlightRoot.BorderSizePixel = 0
	spotlightRoot.Active = false
	spotlightRoot.ClipsDescendants = false
	spotlightRoot.ZIndex = Config.Tutorial.ZIndex.Spotlight
	spotlightRoot.Visible = false
	spotlightRoot.Parent = screenGui
	root = spotlightRoot

	table.clear(dimFrames)
	for _, name in ipairs({ "DimTop", "DimBottom", "DimLeft", "DimRight" }) do
		local frame = makeDim(name)
		frame.Parent = spotlightRoot
		table.insert(dimFrames, frame)
	end
	local ringFrame = Instance.new("Frame")
	ringFrame.Name = "Ring"
	ringFrame.BackgroundTransparency = 1
	ringFrame.BorderSizePixel = 0
	ringFrame.ZIndex = Config.Tutorial.ZIndex.Spotlight + 1
	ringFrame.Visible = false
	ringFrame.Parent = spotlightRoot
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, Config.Tutorial.Spotlight.RingCorner)
	corner.Parent = ringFrame
	local stroke = Instance.new("UIStroke")
	stroke.Color = Config.Tutorial.Spotlight.RingColor
	stroke.Thickness = Config.Tutorial.Spotlight.RingThickness
	stroke.Transparency = 0.08
	stroke.Parent = ringFrame
	ring = ringFrame
	ringStroke = stroke

	local pointerLabel = Instance.new("TextLabel")
	pointerLabel.Name = "Pointer"
	pointerLabel.BackgroundTransparency = 1
	pointerLabel.BorderSizePixel = 0
	pointerLabel.Size = UDim2.fromOffset(36, 36)
	pointerLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	pointerLabel.Font = Enum.Font.GothamBold
	pointerLabel.TextSize = 28
	pointerLabel.TextColor3 = Config.Tutorial.Spotlight.RingColor
	pointerLabel.Text = Config.Tutorial.Spotlight.PointerText
	pointerLabel.ZIndex = Config.Tutorial.ZIndex.Spotlight + 2
	pointerLabel.Visible = false
	pointerLabel.Parent = spotlightRoot
	pointer = pointerLabel

	local sink = Instance.new("Frame")
	sink.Name = "HoleSink"
	sink.BackgroundTransparency = 1
	sink.BorderSizePixel = 0
	sink.Active = false
	sink.ZIndex = Config.Tutorial.ZIndex.Spotlight + 3
	sink.Visible = false
	setInteractable(sink, false)
	sink.Parent = spotlightRoot
	holeSink = sink
end

function TutorialSpotlight.Show(targetList: {any}, opts: {[string]: any}?)
	if not root or not root.Parent then return end
	token += 1
	targets = {}
	currentHole = nil
	if ring then ring.Visible = false end
	if pointer then pointer.Visible = false end
	if holeSink then holeSink.Visible = false; holeSink.Active = false end
	cancelTweens()
	disconnectRender()
	configure(opts)
	markerTarget = if opts and type(opts.marker) == "function" then opts.marker else nil
	timeoutCallback = if opts and type(opts.onTargetTimeout) == "function" then opts.onTargetTimeout else nil
	stepName = if opts and type(opts.stepId) == "string" then opts.stepId else "?"
	timeoutWarned = false
	debugResolved = false
	failedPath = if opts and type(opts.targetPath) == "string" then opts.targetPath else "<unresolved>"
	if ring then local corner = ring:FindFirstChildOfClass("UICorner"); if corner then corner.CornerRadius = UDim.new(0, settings.RingCorner) end end
	targets = if type(targetList) == "table" then table.clone(targetList) else {}
	local animateSpotlight = Config.UI.Enabled == true and Config.UI.ReducedMotion ~= true and settings.Instant ~= true and settings.FadeTime > 0
	currentDimTransparency = if animateSpotlight then 1 else settings.Dim
	showing = true
	waitExpired = false
	lastResolvedAt = os.clock()
	currentHole = nil
	pointerClock = 0
	root.Visible = true
	for _, frame in ipairs(dimFrames) do
		frame.Visible = false
		frame.BackgroundColor3 = settings.DimColor
		frame.BackgroundTransparency = 1
		frame.Active = false
		setInteractable(frame, false)
	end
	if holeSink then
		holeSink.Visible = false
		holeSink.Active = false
		setInteractable(holeSink, false)
	end
	if ring then ring.Visible = false end
	if pointer then pointer.Visible = false end

	if #targets == 0 then
		showing = false
		currentHole = nil
		root.Visible = false
		for _, frame in ipairs(dimFrames) do
			frame.Visible = false
			frame.Active = false
			setInteractable(frame, false)
		end
		if holeSink then
			holeSink.Visible = false
			holeSink.Active = false
			setInteractable(holeSink, false)
		end
		disconnectRender()
		return
	else
		local firstHole = resolveTargets()
		if firstHole then
			if not currentHole or settings.Instant then currentHole = table.clone(firstHole) end
			for _, frame in ipairs(dimFrames) do
				frame.Visible = true
				frame.BackgroundTransparency = currentDimTransparency
			end
			arrangeDim(currentHole)
			setBlocking(settings.Block == true, settings.Interactive ~= false)
		else
			arrangeDim(nil)
			for _, frame in ipairs(dimFrames) do frame.Visible = true; frame.BackgroundTransparency = settings.Dim; frame.BackgroundColor3 = settings.DimColor end
			setBlocking(settings.Block == true, settings.Interactive ~= false)
		end
	end

	local activeToken = token
	renderConnection = RunService.RenderStepped:Connect(function(dt)
		renderStep(dt, activeToken)
	end)
	if settings.Block and settings.UnblockAfter > 0 then
		task.delay(settings.UnblockAfter, function()
			if showing and activeToken == token then
				settings.Block = false
				setBlocking(false, settings.Interactive ~= false)
			end
		end)
	end
	if ringStroke and settings.Ring and Config.UI.Enabled == true and Config.UI.ReducedMotion ~= true then
		local pulse = TweenService:Create(ringStroke, TweenInfo.new(settings.RingPulse, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.55 })
		table.insert(activeTweens, pulse)
		pulse:Play()
	end
end

function TutorialSpotlight.Hide(instant: boolean?)
	token += 1
	local hideToken = token
	showing = false
	disconnectRender()
	for _, frame in ipairs(dimFrames) do
		frame.Active = false
		setInteractable(frame, false)
	end
	if holeSink then
		holeSink.Active = false
		setInteractable(holeSink, false)
	end
	cancelTweens()
	if not root then currentHole = nil; return end
	local immediate = instant == true or Config.UI.Enabled ~= true or Config.UI.ReducedMotion == true
	if immediate then
		for _, frame in ipairs(dimFrames) do frame.BackgroundTransparency = 1; frame.Visible = false end
		if ring then ring.Visible = false end
		if pointer then pointer.Visible = false end
		if holeSink then holeSink.Visible = false end
		root.Visible = false
		currentHole = nil
		return
	end
	local pending = 0
	local function finishOne()
		if hideToken ~= token then return end
		pending -= 1
		if pending <= 0 then
			for _, frame in ipairs(dimFrames) do frame.Visible = false end
			if ring then ring.Visible = false end
			if pointer then pointer.Visible = false end
			if holeSink then holeSink.Visible = false end
			if root then root.Visible = false end
			currentHole = nil
		end
	end
	for _, frame in ipairs(dimFrames) do
		if frame.Visible then
			pending += 1
			local ok, tween = pcall(function()
				return TweenService:Create(frame, TweenInfo.new(math.max(0, settings.FadeTime or Config.Tutorial.Spotlight.FadeTime)), { BackgroundTransparency = 1 })
			end)
			if ok and tween then
				table.insert(activeTweens, tween)
				tween.Completed:Once(function() finishOne() end)
				tween:Play()
			else
				frame.BackgroundTransparency = 1
				finishOne()
			end
		end
	end
	if pending == 0 then
		if root then root.Visible = false end
		currentHole = nil
	else
		task.delay(math.max(0, settings.FadeTime or Config.Tutorial.Spotlight.FadeTime) + 0.1, function()
			if hideToken == token and root then root.Visible = false; currentHole = nil end
		end)
	end
end

function TutorialSpotlight.IsShowing(): boolean
	return showing and root ~= nil and root.Visible
end

function TutorialSpotlight.GetHoleRect(): {X: number, Y: number, W: number, H: number}?
	return if currentHole then table.clone(currentHole) else nil
end

function TutorialSpotlight.SetBlock(block: boolean)
	settings.Block = block == true
	setBlocking(settings.Block, settings.Interactive ~= false)
end

function TutorialSpotlight.Destroy()
	token += 1
	showing = false
	disconnectRender()
	cancelTweens()
	if root then root:Destroy() end
	root = nil
	gui = nil
	table.clear(dimFrames)
	ring = nil
	ringStroke = nil
	pointer = nil
	holeSink = nil
	currentHole = nil
	targets = {}
	settings = {}
	markerTarget = nil
	timeoutCallback = nil
end

return TutorialSpotlight
