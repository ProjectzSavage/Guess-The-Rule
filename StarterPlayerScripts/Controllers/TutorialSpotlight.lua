local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local TutorialSpotlight = {}

local gui: ScreenGui? = nil
local root: Frame? = nil
local dimFrames: {Frame} = {}
local blockFrames: {Frame} = {}
local ring: Frame? = nil
local ringStroke: UIStroke? = nil
local hand: GuiObject? = nil
local handImage: ImageLabel? = nil
local handLabel: TextLabel? = nil
local handScale: UIScale? = nil
local handBobValue: NumberValue? = nil
local handBobConnection: RBXScriptConnection? = nil
local handBase = Vector2.zero
local handDirection = Vector2.zero
local handBobDistance = 0
local handTapClock = 0
local handTapRunning = false
local handAllowed = true
local handShowing = false
local handWantedByStep = false
local holeSink: Frame? = nil
local renderConnection: RBXScriptConnection? = nil
local activeTweens: {Tween} = {}
local targets: {any} = {}
local settings: {[string]: any} = {}
local currentHole: {X: number, Y: number, W: number, H: number}? = nil
local holeTransitionFrom: {X: number, Y: number, W: number, H: number}? = nil
local holeTransitionStarted = 0
local holeTransitionActive = false
local currentDimTransparency = 1
local lastResolvedAt = 0
local showing = false
local token = 0
local markerTarget: any = nil
local coachRectProvider: (() -> any)? = nil
local clippedCallback: ((GuiObject) -> ())? = nil
local lastClipCallbackAt = 0
local timeoutWarned = false
local stepName = "?"
local failedPath = "<unknown>"
local stepRunToken = "0"
local loggedTargetStates: {[string]: string} = {}
local loggedVisualState = ""
local warnedShowErrors: {[string]: boolean} = {}
local confettiFrames: {Frame} = {}
local confettiConnection: RBXScriptConnection? = nil
local confettiParticles: {{Frame: Frame, Position: Vector2, Velocity: Vector2, Rotation: number, Spin: number, Age: number, Duration: number}} = {}
local confettiToken = 0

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

local function trackTween(tween: Tween): Tween
	table.insert(activeTweens, tween)
	tween.Completed:Once(function()
		local index = table.find(activeTweens, tween)
		if index then table.remove(activeTweens, index) end
	end)
	return tween
end

local function setHandTransparency(value: number)
	if handLabel then handLabel.TextTransparency = value end
	if handImage then handImage.ImageTransparency = value end
end

local function fadeHand(visible: boolean)
	if not hand then return end
	if visible == handShowing then return end
	handShowing = visible
	if visible then
		hand.Visible = true
		setHandTransparency(1)
		local duration = math.max(0, tonumber(settings.FadeTime) or Config.Tutorial.Spotlight.FadeTime)
		if duration <= 0 or Config.UI.Enabled ~= true then
			setHandTransparency(0)
			return
		end
		local target = if handLabel then handLabel else handImage
		local tween = trackTween(TweenService:Create(target :: Instance, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			[if handLabel then "TextTransparency" else "ImageTransparency"] = 0,
		}))
		tween:Play()
	else
		local duration = math.max(0, tonumber(settings.FadeTime) or Config.Tutorial.Spotlight.FadeTime)
		if duration <= 0 or Config.UI.Enabled ~= true or not hand.Parent then
			setHandTransparency(1)
			hand.Visible = false
			return
		end
		local target = if handLabel then handLabel else handImage
		local tween = trackTween(TweenService:Create(target :: Instance, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			[if handLabel then "TextTransparency" else "ImageTransparency"] = 1,
		}))
		tween.Completed:Once(function(playbackState)
			if playbackState == Enum.PlaybackState.Completed and not handShowing and hand then hand.Visible = false end
		end)
		tween:Play()
	end
end

local function handWanted(): boolean
	if not handAllowed or not Config.Tutorial.Hand or Config.Tutorial.Hand.Enabled ~= true then return false end
	if settings.HandOverride ~= nil then return settings.HandOverride == true end
	if #targets == 0 then return false end
	if tostring(Config.Tutorial.Hand.Mode or "Interactive") == "All" then return true end
	if settings.Advance == "event" then return true end
	for _, entry in ipairs(targets) do
		local name = if type(entry) == "table" then entry.token else nil
		if name == "ReturnButton" then return true end
	end
	return false
end

local function setHandPosition(rect: {X: number, Y: number, W: number, H: number})
	if not root or not hand then return end
	local size = math.max(1, tonumber(Config.Tutorial.Hand.Size) or 56)
	local gap = math.max(0, tonumber(Config.Tutorial.Hand.Gap) or 10)
	local view = root.AbsoluteSize
	local choices = {
		{ Side = "below", Space = view.Y - (rect.Y + rect.H), Position = Vector2.new(rect.X + rect.W * 0.5, rect.Y + rect.H + gap + size * 0.5), Rotation = 0 },
		{ Side = "above", Space = rect.Y, Position = Vector2.new(rect.X + rect.W * 0.5, rect.Y - gap - size * 0.5), Rotation = 180 },
		{ Side = "right", Space = view.X - (rect.X + rect.W), Position = Vector2.new(rect.X + rect.W + gap + size * 0.5, rect.Y + rect.H * 0.5), Rotation = -90 },
		{ Side = "left", Space = rect.X, Position = Vector2.new(rect.X - gap - size * 0.5, rect.Y + rect.H * 0.5), Rotation = 90 },
	}
	local chosen = choices[1]
	for index = 2, #choices do
		if choices[index].Space > chosen.Space then chosen = choices[index] end
	end
	local half = size * 0.5
	handBase = Vector2.new(
		math.clamp(chosen.Position.X, half, math.max(half, view.X - half)),
		math.clamp(chosen.Position.Y, half, math.max(half, view.Y - half))
	)
	local towardTarget = Vector2.new(rect.X + rect.W * 0.5, rect.Y + rect.H * 0.5) - handBase
	handDirection = if towardTarget.Magnitude > 0 then towardTarget.Unit else Vector2.new(0, -1)
	handBobDistance = math.max(0, tonumber(Config.Tutorial.Hand.BobDistance) or 10)
	hand.Size = UDim2.fromOffset(size, size)
	hand.Rotation = chosen.Rotation
	local bob = if Config.UI.ReducedMotion == true then 0 else (handBobValue and handBobValue.Value or 0)
	hand.Position = UDim2.fromOffset(handBase.X + handDirection.X * handBobDistance * bob, handBase.Y + handDirection.Y * handBobDistance * bob)
end

local function updateHand(dt: number)
	local wanted = handWanted() and currentHole ~= nil
	fadeHand(wanted)
	if not wanted or not currentHole or not hand then return end
	setHandPosition(currentHole)
	if Config.UI.ReducedMotion == true then
		if handScale then handScale.Scale = 1 end
		return
	end
	handTapClock += math.max(0, dt)
	local tapEvery = math.max(0, tonumber(Config.Tutorial.Hand.TapEvery) or 1.4)
	if not handTapRunning and tapEvery > 0 and handTapClock >= tapEvery and handScale then
		handTapClock = 0
		handTapRunning = true
		local tapTime = math.max(0.01, tonumber(Config.Tutorial.Hand.TapTime) or 0.12)
		local tapScale = math.max(0.1, tonumber(Config.Tutorial.Hand.TapScale) or 0.85)
		local shrink = trackTween(TweenService:Create(handScale, TweenInfo.new(tapTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = tapScale }))
		shrink.Completed:Once(function(playbackState)
			if playbackState ~= Enum.PlaybackState.Completed or not handShowing or not handScale then handTapRunning = false; return end
			local grow = trackTween(TweenService:Create(handScale, TweenInfo.new(tapTime, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }))
			grow.Completed:Once(function() handTapRunning = false end)
			grow:Play()
		end)
		shrink:Play()
	end
end

local function destroyConfetti()
	confettiToken += 1
	if confettiConnection then confettiConnection:Disconnect(); confettiConnection = nil end
	for _, particle in ipairs(confettiFrames) do
		if particle.Parent then particle:Destroy() end
	end
	table.clear(confettiFrames)
	table.clear(confettiParticles)
end

local function intersect(rect: {X: number, Y: number, W: number, H: number}, clip: {X: number, Y: number, W: number, H: number}): {X: number, Y: number, W: number, H: number}?
	local left = math.max(rect.X, clip.X)
	local top = math.max(rect.Y, clip.Y)
	local right = math.min(rect.X + rect.W, clip.X + clip.W)
	local bottom = math.min(rect.Y + rect.H, clip.Y + clip.H)
	if right <= left or bottom <= top then return nil end
	return { X = left, Y = top, W = right - left, H = bottom - top }
end

local function rectForTarget(target: GuiObject): {X: number, Y: number, W: number, H: number}?
	if not gui or not root or not target:IsDescendantOf(gui) then return nil end
	local ancestor: Instance? = target
	while ancestor and ancestor ~= gui do
		if ancestor:IsA("GuiObject") and not ancestor.Visible then return nil end
		ancestor = ancestor.Parent
	end
	if ancestor ~= gui then return nil end
	local size = target.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then return nil end
	return {
		X = target.AbsolutePosition.X - root.AbsolutePosition.X,
		Y = target.AbsolutePosition.Y - root.AbsolutePosition.Y,
		W = size.X,
		H = size.Y,
	}
end

local function entryToken(entry: any, index: number): string
	if type(entry) == "table" and type(entry.token) == "string" then return entry.token end
	if typeof(entry) == "Instance" then
		local ok, name = pcall(function() return entry:GetFullName() end)
		if ok then return name end
	end
	return "target#" .. tostring(index)
end

local function entryPath(entry: any, tokenName: string): string
	if type(entry) == "table" then
		if type(entry.path) == "string" then return entry.path end
		if type(entry.path) == "function" then local ok, path = pcall(entry.path); if ok and type(path) == "string" then return path end end
	end
	return if typeof(entry) == "Instance" then entry:GetFullName() else tokenName
end

local function entryChildren(entry: any): string
	if type(entry) == "table" and type(entry.children) == "function" then
		local ok, result = pcall(entry.children)
		return if ok and type(result) == "string" then result else "<ancestor unavailable>"
	end
	return "<no existing ancestor supplied>"
end

local function inspectEntry(entry: any, index: number): {[string]: any}
	local tokenName = entryToken(entry, index)
	local path = entryPath(entry, tokenName)
	local candidate: any = entry
	local reason: string? = nil
	local children = entryChildren(entry)
	if type(entry) == "table" and type(entry.resolve) == "function" then
		local ok, value = pcall(entry.resolve)
		candidate = if ok then value else nil
		if not ok then reason = "nil" end
	elseif type(entry) == "function" then
		local ok, value = pcall(entry)
		candidate = if ok then value else nil
		if not ok then reason = "nil" end
	end
	local detail: {[string]: any} = {
		Token = tokenName,
		Path = path,
		Children = children,
		Target = nil,
		Rect = nil,
		Reason = reason,
	}
	if candidate == nil then detail.Reason = reason or "nil"; return detail end
	if typeof(candidate) ~= "Instance" then
		detail.Reason = "nil"
		return detail
	end
	local parentOk, candidateParent = pcall(function() return candidate.Parent end)
	if not parentOk or candidateParent == nil or not candidate:IsA("GuiObject") then
		detail.Reason = "nil"
		return detail
	end
	local target: GuiObject = candidate
	detail.Target = target
	local fullNameOk, fullName = pcall(function() return target:GetFullName() end)
	detail.FullName = if fullNameOk then fullName else "<unavailable>"
	if not gui or not target:IsDescendantOf(gui) then
		detail.Reason = "not in ScreenGui"
		return detail
	end
	local ancestor: Instance? = target
	local reachesScreen = false
	while ancestor do
		if ancestor:IsA("GuiObject") and not ancestor.Visible then
			detail.Reason = "ancestor " .. ancestor:GetFullName() .. " invisible"
			return detail
		end
		if ancestor == gui then reachesScreen = true; break end
		ancestor = ancestor.Parent
	end
	if not reachesScreen then
		detail.Reason = "not in ScreenGui"
		return detail
	end
	local size = target.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then
		detail.Reason = "zero size"
		return detail
	end
	local origin = if root then root.AbsolutePosition else Vector2.zero
	local rect = {
		X = target.AbsolutePosition.X - origin.X,
		Y = target.AbsolutePosition.Y - origin.Y,
		W = size.X,
		H = size.Y,
	}
	local clipAncestor = target.Parent
	while clipAncestor and clipAncestor ~= gui do
		if clipAncestor:IsA("GuiObject") and (clipAncestor:IsA("ScrollingFrame") or clipAncestor.ClipsDescendants) then
			local clipOrigin = clipAncestor.AbsolutePosition - origin
			local clipped = intersect(rect, {
				X = clipOrigin.X,
				Y = clipOrigin.Y,
				W = clipAncestor.AbsoluteSize.X,
				H = clipAncestor.AbsoluteSize.Y,
			})
			if not clipped then
				detail.Reason = "clipped"
				return detail
			end
			if clipped.X > rect.X or clipped.Y > rect.Y or clipped.X + clipped.W < rect.X + rect.W or clipped.Y + clipped.H < rect.Y + rect.H then
				detail.Reason = "clipped"
				return detail
			end
			rect = clipped
		end
		clipAncestor = clipAncestor.Parent
	end
	detail.Rect = rect
	detail.Reason = nil
	return detail
end

local function reportTargetDetails(details: {{[string]: any}})
	if Config.Debug.Tutorial ~= true then return end
	for _, detail in ipairs(details) do
		local signature = if detail.Rect then "yes:" .. tostring(detail.FullName) else "no:" .. tostring(detail.Reason) .. ":" .. tostring(detail.FullName)
		local key = tostring(stepRunToken) .. ":" .. detail.Token
		if loggedTargetStates[key] ~= signature then
			loggedTargetStates[key] = signature
			if detail.Rect then
				print(string.format("%s: [Tutorial] step=%s target=%s resolved=yes reason=none fullName=%s rect=(%.1f,%.1f,%.1f,%.1f) dim=%s ring=%s hand=%s", Config.Game.DisplayName, stepName, detail.Token, detail.Target:GetFullName(), detail.Rect.X, detail.Rect.Y, detail.Rect.W, detail.Rect.H, tostring(root and root.Visible), tostring(ring and ring.Visible), tostring(hand and hand.Visible)))
			else
				print(string.format("%s: [Tutorial] step=%s target=%s resolved=no reason=%s fullName=%s rect=none path=%s dim=%s ring=%s hand=%s", Config.Game.DisplayName, stepName, detail.Token, tostring(detail.Reason), tostring(detail.FullName or "nil"), detail.Path, tostring(root and root.Visible), tostring(ring and ring.Visible), tostring(hand and hand.Visible)))
			end
		end
	end
end

local function resolveTargets(): ({X: number, Y: number, W: number, H: number}?, {{[string]: any}})
	local union: {X: number, Y: number, W: number, H: number}? = nil
	local details = {}
	for index, entry in ipairs(targets) do
		local detail = inspectEntry(entry, index)
		table.insert(details, detail)
		local rect = detail.Rect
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
	if not union or not root then return nil, details end
	local padding = math.max(0, tonumber(settings.Padding) or 0)
	local rootSize = root.AbsoluteSize
	local left = math.clamp(union.X - padding, 0, rootSize.X)
	local top = math.clamp(union.Y - padding, 0, rootSize.Y)
	local right = math.clamp(union.X + union.W + padding, 0, rootSize.X)
	local bottom = math.clamp(union.Y + union.H + padding, 0, rootSize.Y)
	if right <= left or bottom <= top then return nil, details end
	return { X = left, Y = top, W = right - left, H = bottom - top }, details
end

local function overlaps(a: {X: number, Y: number, W: number, H: number}, b: {X: number, Y: number, W: number, H: number}): boolean
	return a.X < b.X + b.W and a.X + a.W > b.X and a.Y < b.Y + b.H and a.Y + a.H > b.Y
end

local function getCoachRect(): {X: number, Y: number, W: number, H: number}?
	if not root or not coachRectProvider then return nil end
	local ok, rect = pcall(coachRectProvider)
	if not ok or type(rect) ~= "table" then return nil end
	if type(rect.X) ~= "number" or type(rect.Y) ~= "number" or type(rect.W) ~= "number" or type(rect.H) ~= "number" then return nil end
	local origin = root.AbsolutePosition
	return { X = rect.X - origin.X, Y = rect.Y - origin.Y, W = rect.W, H = rect.H }
end

local function frameRect(frame: GuiObject): {X: number, Y: number, W: number, H: number}
	local position = frame.AbsolutePosition - (root and root.AbsolutePosition or Vector2.zero)
	return { X = position.X, Y = position.Y, W = frame.AbsoluteSize.X, H = frame.AbsoluteSize.Y }
end

local function setBlocking(block: boolean, interactive: boolean)
	local coachRect = getCoachRect()
	local hasHole = currentHole ~= nil
	local mayBlock = showing and block and hasHole
	for _, frame in ipairs(dimFrames) do
		frame.Active = false
		setInteractable(frame, false)
	end
	for _, frame in ipairs(blockFrames) do
		local shouldBlock = mayBlock
		if shouldBlock and coachRect and overlaps(frameRect(frame), coachRect) then shouldBlock = false end
		frame.Active = shouldBlock
		setInteractable(frame, shouldBlock)
	end
	if holeSink then
		local shouldBlock = showing and block and hasHole and not interactive
		if shouldBlock and coachRect and overlaps(frameRect(holeSink), coachRect) then shouldBlock = false end
		holeSink.Visible = showing and block and hasHole and not interactive
		holeSink.Active = shouldBlock
		setInteractable(holeSink, shouldBlock)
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
		setFrameRect(blockFrames[1], 0, 0, width, height)
		for index = 2, 4 do setFrameRect(blockFrames[index], 0, 0, 0, 0) end
		if ring then ring.Visible = false end
		if hand then hand.Visible = false end
		if holeSink then
			holeSink.Visible = false
			holeSink.Active = false
			setInteractable(holeSink, false)
		end
		return
	end
	local left = math.round(math.clamp(hole.X, 0, width))
	local top = math.round(math.clamp(hole.Y, 0, height))
	local right = math.round(math.clamp(hole.X + hole.W, 0, width))
	local bottom = math.round(math.clamp(hole.Y + hole.H, 0, height))
	local verticalStart = top
	local verticalEnd = bottom
	setFrameRect(dimFrames[1], 0, 0, width, top)
	setFrameRect(dimFrames[2], 0, bottom, width, height - bottom)
	setFrameRect(dimFrames[3], 0, verticalStart, left, verticalEnd - verticalStart)
	setFrameRect(dimFrames[4], right, verticalStart, width - right, verticalEnd - verticalStart)
	setFrameRect(blockFrames[1], 0, 0, width, top)
	setFrameRect(blockFrames[2], 0, bottom, width, height - bottom)
	setFrameRect(blockFrames[3], 0, verticalStart, left, verticalEnd - verticalStart)
	setFrameRect(blockFrames[4], right, verticalStart, width - right, verticalEnd - verticalStart)
	if ring then
		ring.Visible = settings.Ring == true
		setFrameRect(ring, left, top, right - left, bottom - top)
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
		Interactive = if interactiveValue == nil then defaults.Interactive else interactiveValue == true,
		Advance = source.advance or source.Advance,
		HandOverride = source.handOverride,
		Instant = source.Instant == nil and defaults.Instant == true or source.Instant == true,
	}
end

local function setFullScreenDim()
	if not root then return end
	if gui and root.Parent ~= gui then root.Parent = gui end
	root.Position = UDim2.fromScale(0, 0)
	root.Size = UDim2.fromScale(1, 1)
	root.Visible = true
	root.ZIndex = Config.Tutorial.ZIndex.Spotlight
	arrangeDim(nil)
	for index, frame in ipairs(dimFrames) do
		frame.Visible = index == 1
		frame.BackgroundColor3 = settings.DimColor
		frame.BackgroundTransparency = settings.Dim
		frame.Active = false
		setInteractable(frame, false)
	end
	if ring then ring.Visible = false end
	if hand then fadeHand(false) end
	if holeSink then holeSink.Visible = false; holeSink.Active = false; setInteractable(holeSink, false) end
	currentHole = nil
	holeTransitionActive = false
	holeTransitionFrom = nil
end

local function renderStep(dt: number, activeToken: number)
	if not showing or activeToken ~= token or not root or not root.Parent then return end
	local hole, details = resolveTargets()
	local hasRequestedTargets = #targets > 0
	if clippedCallback and os.clock() - lastClipCallbackAt >= 0.2 then
		for _, detail in ipairs(details) do
			if detail.Reason == "clipped" and detail.Target and detail.Target:IsA("GuiObject") then
				lastClipCallbackAt = os.clock()
				pcall(clippedCallback, detail.Target)
				break
			end
		end
	end
	local unresolved = false
	for _, detail in ipairs(details) do if detail.Reason ~= nil then unresolved = true; break end end
	if hasRequestedTargets and (not hole or unresolved) then
		setFullScreenDim()
		reportTargetDetails(details)
		if os.clock() - lastResolvedAt >= settings.WaitTarget and not timeoutWarned then
			timeoutWarned = true
			local first = details[1]
			for _, detail in ipairs(details) do if detail.Reason ~= nil then first = detail; break end end
			local path = if first then first.Path else failedPath
			local children = if first then first.Children else "<none>"
			warn(string.format("%s: [Tutorial] step=%s target unresolved after WaitTarget token=%s path=%s children=%s; retrying unresolved target", Config.Game.DisplayName, stepName, tostring(stepRunToken), path, children))
		end
			setBlocking(false, settings.Interactive ~= false)
			return
	end
	if hasRequestedTargets then
		if Config.UI.Enabled ~= true or Config.UI.ReducedMotion == true or settings.Instant == true or settings.FadeTime <= 0 then
			currentDimTransparency = settings.Dim
		else
			local fadeAlpha = math.clamp(math.max(0, dt) / settings.FadeTime, 0, 1)
			currentDimTransparency += (settings.Dim - currentDimTransparency) * fadeAlpha
		end
	else
		currentDimTransparency = settings.Dim
	end
	for _, frame in ipairs(dimFrames) do
		frame.Visible = true
		frame.BackgroundColor3 = settings.DimColor
		frame.BackgroundTransparency = currentDimTransparency
	end
	if not currentHole or not hole then
		currentHole = if hole then table.clone(hole) else nil
	elseif settings.Instant == true or Config.UI.Enabled ~= true or Config.UI.ReducedMotion == true then
		currentHole = table.clone(hole)
		holeTransitionActive = false
		holeTransitionFrom = nil
	elseif holeTransitionActive and holeTransitionFrom then
		local holeTime = math.max(0, tonumber(Config.Tutorial.Transition.HoleTime) or 0.25)
		local linearAlpha = if holeTime > 0 then math.clamp((os.clock() - holeTransitionStarted) / holeTime, 0, 1) else 1
		local easeOk, easedAlpha = pcall(function()
			return TweenService:GetValue(linearAlpha, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		end)
		local alpha = if easeOk and type(easedAlpha) == "number" then easedAlpha else linearAlpha
		currentHole = {
			X = holeTransitionFrom.X + (hole.X - holeTransitionFrom.X) * alpha,
			Y = holeTransitionFrom.Y + (hole.Y - holeTransitionFrom.Y) * alpha,
			W = holeTransitionFrom.W + (hole.W - holeTransitionFrom.W) * alpha,
			H = holeTransitionFrom.H + (hole.H - holeTransitionFrom.H) * alpha,
		}
		if linearAlpha >= 1 then
			holeTransitionActive = false
			holeTransitionFrom = nil
		end
	else
		local alpha = 1 - math.exp(-math.max(0, tonumber(settings.Follow) or 14) * math.max(0, dt))
		currentHole = {
			X = currentHole.X + (hole.X - currentHole.X) * alpha,
			Y = currentHole.Y + (hole.Y - currentHole.Y) * alpha,
			W = currentHole.W + (hole.W - currentHole.W) * alpha,
			H = currentHole.H + (hole.H - currentHole.H) * alpha,
		}
	end
	arrangeDim(currentHole)
	updateHand(dt)
	reportTargetDetails(details)
	local visualState = string.format("dim=%s ring=%s hand=%s hole=%s", tostring(root.Visible and dimFrames[1].Visible), tostring(ring and ring.Visible), tostring(hand and hand.Visible), tostring(currentHole ~= nil))
	if Config.Debug.Tutorial == true and visualState ~= loggedVisualState then
		loggedVisualState = visualState
		print(string.format("%s: [Tutorial] step=%s visual %s", Config.Game.DisplayName, stepName, visualState))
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
	setInteractable(spotlightRoot, false)
	spotlightRoot.ClipsDescendants = false
	spotlightRoot.ZIndex = Config.Tutorial.ZIndex.Spotlight
	spotlightRoot.Visible = false
	spotlightRoot.Parent = screenGui
	root = spotlightRoot

	table.clear(dimFrames)
	table.clear(blockFrames)
	for index, name in ipairs({ "DimTop", "DimBottom", "DimLeft", "DimRight" }) do
		local frame = makeDim(name)
		frame.Parent = spotlightRoot
		table.insert(dimFrames, frame)
		local blocker = Instance.new("Frame")
		blocker.Name = "InputBlocker" .. tostring(index)
		blocker.BackgroundTransparency = 1
		blocker.BorderSizePixel = 0
		blocker.Active = false
		setInteractable(blocker, false)
		blocker.ZIndex = Config.Tutorial.ZIndex.Spotlight + 1
		blocker.Parent = spotlightRoot
		table.insert(blockFrames, blocker)
	end
	local ringFrame = Instance.new("Frame")
	ringFrame.Name = "Ring"
	ringFrame.BackgroundTransparency = 1
	ringFrame.BorderSizePixel = 0
	ringFrame.Active = false
	setInteractable(ringFrame, false)
	ringFrame.ZIndex = Config.Tutorial.ZIndex.Spotlight + 2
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

	local handConfig = Config.Tutorial.Hand
	local imageId = tostring(handConfig.ImageId or "")
	local createdHand: GuiObject
	if imageId ~= "" then
		local image = Instance.new("ImageLabel")
		image.Name = "TutorialHand"
		image.BackgroundTransparency = 1
		image.BorderSizePixel = 0
		image.Image = if string.match(imageId, "^%d+$") then "rbxassetid://" .. imageId else imageId
		image.ImageTransparency = 1
		image.Size = UDim2.fromOffset(handConfig.Size, handConfig.Size)
		image.Active = false
		setInteractable(image, false)
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.ZIndex = Config.Tutorial.ZIndex.Spotlight + 3
		image.Visible = false
		image.Parent = spotlightRoot
		handImage = image
		createdHand = image
	else
		local label = Instance.new("TextLabel")
		label.Name = "TutorialHand"
		label.BackgroundTransparency = 1
		label.BorderSizePixel = 0
		label.Text = tostring(handConfig.Emoji or "👆")
		label.TextScaled = true
		label.Font = Enum.Font.GothamBold
		label.TextColor3 = Color3.new(1, 1, 1)
		label.TextTransparency = 1
		label.Size = UDim2.fromOffset(handConfig.Size, handConfig.Size)
		label.Active = false
		setInteractable(label, false)
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.ZIndex = Config.Tutorial.ZIndex.Spotlight + 3
		label.Visible = false
		label.Parent = spotlightRoot
		handLabel = label
		createdHand = label
	end
	hand = createdHand
	local scale = Instance.new("UIScale")
	scale.Name = "TutorialHandScale"
	scale.Scale = 1
	scale.Parent = createdHand
	handScale = scale
	handBobValue = Instance.new("NumberValue")
	handBobValue.Value = 0
	handBobConnection = handBobValue.Changed:Connect(function(value)
		if not hand or not hand.Visible then return end
		hand.Position = UDim2.fromOffset(handBase.X + handDirection.X * handBobDistance * value, handBase.Y + handDirection.Y * handBobDistance * value)
	end)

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

local function showInternal(targetList: {any}, opts: {[string]: any}?)
	if not gui or not root then error("TutorialSpotlight is not initialized") end
	local previousHole = if showing and currentHole then table.clone(currentHole) else nil
	configure(opts)
	markerTarget = if opts and type(opts.marker) == "function" then opts.marker else nil
	coachRectProvider = if opts and type(opts.coachRect) == "function" then opts.coachRect else nil
	clippedCallback = if opts and type(opts.onClipped) == "function" then opts.onClipped else nil
	lastClipCallbackAt = 0
	stepName = if opts and type(opts.stepId) == "string" then opts.stepId else "?"
	stepRunToken = tostring(if opts and opts.stepToken ~= nil then opts.stepToken else token)
	failedPath = if opts and type(opts.targetPath) == "string" then opts.targetPath else "<unresolved>"
	timeoutWarned = false
	lastResolvedAt = os.clock()
	handTapClock = 0
	handTapRunning = false
	if handScale then handScale.Scale = 1 end
	currentHole = previousHole
	holeTransitionFrom = previousHole
	holeTransitionStarted = os.clock()
	holeTransitionActive = previousHole ~= nil and settings.Instant ~= true and Config.UI.Enabled == true and Config.UI.ReducedMotion ~= true
	loggedVisualState = ""
	for key in pairs(loggedTargetStates) do if string.sub(key, 1, #stepRunToken + 1) == stepRunToken .. ":" then loggedTargetStates[key] = nil end end
	if not previousHole then setFullScreenDim() end
	if not root:IsDescendantOf(gui) or root.Parent ~= gui then root.Parent = gui end
	root.ZIndex = Config.Tutorial.ZIndex.Spotlight
	root.Position = UDim2.fromScale(0, 0)
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Active = false
	root.Visible = true
	if ring then ring.ZIndex = Config.Tutorial.ZIndex.Spotlight + 2; ring.BackgroundTransparency = 1; ring.Visible = previousHole ~= nil and settings.Ring == true end
	if ringStroke then ringStroke.Color = settings.RingColor; ringStroke.Thickness = settings.RingThickness; ringStroke.Transparency = 0.08 end
	for _, blocker in ipairs(blockFrames) do blocker.ZIndex = Config.Tutorial.ZIndex.Spotlight + 1; blocker.Active = false; setInteractable(blocker, false) end
	if hand then hand.ZIndex = Config.Tutorial.ZIndex.Spotlight + 3; hand.Active = false; setInteractable(hand, false) end
	if holeSink then holeSink.ZIndex = Config.Tutorial.ZIndex.Spotlight + 5; holeSink.Visible = false; holeSink.Active = false end
	targets = {}
	if type(targetList) == "table" then
		for _, entry in ipairs(targetList) do
			local validEntry = entry ~= nil and entry ~= ""
			if type(entry) == "table" and type(entry.resolve) ~= "function" and type(entry.token) ~= "string" then validEntry = false end
			if validEntry then table.insert(targets, entry) end
		end
	end
	if not previousHole then currentDimTransparency = 1 end
	showing = true
	for _, frame in ipairs(dimFrames) do
		frame.ZIndex = Config.Tutorial.ZIndex.Spotlight
		frame.BackgroundColor3 = settings.DimColor
		frame.BackgroundTransparency = currentDimTransparency
		frame.Active = false
		frame.Visible = true
		setInteractable(frame, false)
	end
	for _, blocker in ipairs(blockFrames) do
		blocker.BackgroundTransparency = 1
		blocker.Active = false
		setInteractable(blocker, false)
	end
	if previousHole then arrangeDim(previousHole) else arrangeDim(nil) end
	setBlocking(false, settings.Interactive ~= false)
	local activeToken = token
	if #targets > 0 then
		local _, details = resolveTargets()
		if details then reportTargetDetails(details) end
	end
	disconnectRender()
	renderConnection = RunService.RenderStepped:Connect(function(dt)
		local ok, failure = xpcall(function() renderStep(dt, activeToken) end, debug.traceback)
		if not ok and showing and activeToken == token then
			local key = tostring(stepName) .. ":render-error"
			if not warnedShowErrors[key] then
				warnedShowErrors[key] = true
				warn(string.format("%s: TutorialSpotlight render failed for step %s:\n%s", Config.Game.DisplayName, stepName, tostring(failure)))
			end
			setFullScreenDim()
			setBlocking(false, true)
		end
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
		local pulse = trackTween(TweenService:Create(ringStroke, TweenInfo.new(settings.RingPulse, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.55 }))
		pulse:Play()
	end
	if handBobValue and handWanted() and Config.UI.Enabled == true and Config.UI.ReducedMotion ~= true then
		handBobValue.Value = 0
		local bobTime = math.max(0.05, tonumber(Config.Tutorial.Hand.BobTime) or 0.5)
		local bob = trackTween(TweenService:Create(handBobValue, TweenInfo.new(bobTime, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Value = 1 }))
		bob:Play()
	end
	if Config.Debug.Tutorial == true then
		print(string.format("%s: [Tutorial] step=%s Show tokens=%d dim=visible ring=%s hand=%s targets=%d", Config.Game.DisplayName, stepName, activeToken, tostring(settings.Ring), tostring(handWanted()), #targets))
	end
end

function TutorialSpotlight.Show(targetList: {any}, opts: {[string]: any}?)
	cancelTweens()
	if hand then
		setHandTransparency(if handShowing then 0 else 1)
		hand.Visible = handShowing
	end
	token += 1
	local activeStep = if opts and type(opts.stepId) == "string" then opts.stepId else "?"
	stepName = activeStep
	stepRunToken = tostring(if opts and opts.stepToken ~= nil then opts.stepToken else token)
	local ok, failure = xpcall(function()
		showInternal(if type(targetList) == "table" then targetList else {}, opts)
	end, debug.traceback)
	if not ok then
		local key = tostring(activeStep) .. ":show-error"
		if not warnedShowErrors[key] then
			warnedShowErrors[key] = true
			warn(string.format("%s: TutorialSpotlight.Show failed for step %s:\n%s", Config.Game.DisplayName, activeStep, tostring(failure)))
		end
		showing = true
		setFullScreenDim()
		setBlocking(false, true)
	end
end

function TutorialSpotlight.Hide(instant: boolean?)
	token += 1
	local hideToken = token
	showing = false
	disconnectRender()
	for _, frame in ipairs(dimFrames) do frame.Active = false; setInteractable(frame, false) end
	for _, frame in ipairs(blockFrames) do frame.Active = false; setInteractable(frame, false) end
	if holeSink then holeSink.Active = false; setInteractable(holeSink, false) end
	destroyConfetti()
	cancelTweens()
	if not root then currentHole = nil; return end
	local immediate = instant == true or Config.UI.Enabled ~= true or Config.UI.ReducedMotion == true
	local function finishHide()
		if hideToken ~= token then return end
		for _, frame in ipairs(dimFrames) do frame.Visible = false end
		for _, frame in ipairs(blockFrames) do frame.Visible = false end
		if ring then ring.Visible = false end
		if hand then hand.Visible = false; setHandTransparency(1) end
		handShowing = false
		if holeSink then holeSink.Visible = false end
		if root then root.Visible = false end
		currentHole = nil
		holeTransitionActive = false
		holeTransitionFrom = nil
	end
	if immediate then
		for _, frame in ipairs(dimFrames) do frame.BackgroundTransparency = 1; frame.Visible = false end
		for _, frame in ipairs(blockFrames) do frame.Visible = false end
		if ringStroke then ringStroke.Transparency = 1 end
		if hand then setHandTransparency(1); hand.Visible = false end
		handShowing = false
		if handScale then handScale.Scale = 1 end
		if ring then ring.Visible = false end
		if holeSink then holeSink.Visible = false end
		if root then root.Visible = false end
		currentHole = nil
		holeTransitionActive = false
		holeTransitionFrom = nil
		return
	end
	local pending = 0
	local duration = math.max(0, settings.FadeTime or Config.Tutorial.Spotlight.FadeTime)
	local function oneDone()
		if hideToken ~= token then return end
		pending -= 1
		if pending <= 0 then finishHide() end
	end
	local function fade(object: Instance?, goals: {[string]: any})
		if not object then return end
		pending += 1
		local ok, tween = pcall(function() return TweenService:Create(object, TweenInfo.new(duration), goals) end)
		if ok and tween then
			trackTween(tween)
			tween.Completed:Once(oneDone)
			tween:Play()
		else
			for property, value in pairs(goals) do pcall(function() (object :: any)[property] = value end) end
			oneDone()
		end
	end
	for _, frame in ipairs(dimFrames) do if frame.Visible then fade(frame, { BackgroundTransparency = 1 }) end end
	if ring and ring.Visible and ringStroke then fade(ringStroke, { Transparency = 1 }) end
	if hand and hand.Visible then
		if handLabel then fade(handLabel, { TextTransparency = 1 }) end
		if handImage then fade(handImage, { ImageTransparency = 1 }) end
	end
	if pending == 0 then finishHide() else task.delay(duration + 0.1, finishHide) end
end

function TutorialSpotlight.SetHandEnabled(enabled: boolean)
	handAllowed = enabled == true
	if showing then updateHand(0) end
end

function TutorialSpotlight.Confetti(originGuiObject: GuiObject?, requestedCount: number?)
	local config = Config.Tutorial.Confetti
	if not root or not config or config.Enabled ~= true then return end
	local count = math.max(0, math.floor(tonumber(requestedCount) or tonumber(config.Count) or 0))
	local reducedMotion = Config.UI.ReducedMotion == true
	if reducedMotion then count = math.floor(count / 4) end
	if count <= 0 then return end
	local viewport = root.AbsoluteSize
	local origin = Vector2.new(viewport.X * 0.5, 0)
	if originGuiObject and originGuiObject.Parent then
		local rect = rectForTarget(originGuiObject)
		if rect then origin = Vector2.new(rect.X + rect.W * 0.5, rect.Y + rect.H * 0.5) end
	end
	local speedRange = config.Speed or { 250, 520 }
	local sizeRange = config.Size or { 6, 12 }
	local minSpeed = tonumber(speedRange[1]) or 250
	local maxSpeed = tonumber(speedRange[2]) or 520
	local minSize = tonumber(sizeRange[1]) or 6
	local maxSize = tonumber(sizeRange[2]) or 12
	local colors = config.Colors or { Color3.fromRGB(255, 214, 64) }
	if type(colors) ~= "table" or #colors == 0 then return end
	local duration = math.max(0.1, tonumber(config.Duration) or 2.2)
	local rng = Random.new()
	for _ = 1, count do
		local size = rng:NextNumber(math.min(minSize, maxSize), math.max(minSize, maxSize))
		local particle = Instance.new("Frame")
		particle.Name = "TutorialConfetti"
		particle.BorderSizePixel = 0
		particle.BackgroundColor3 = colors[rng:NextInteger(1, #colors)]
		particle.BackgroundTransparency = 0
		particle.Size = UDim2.fromOffset(size, size * rng:NextNumber(0.55, 1.25))
		particle.AnchorPoint = Vector2.new(0.5, 0.5)
		particle.Position = UDim2.fromOffset(origin.X, origin.Y)
		particle.Rotation = rng:NextNumber(0, 360)
		particle.Active = false
		setInteractable(particle, false)
		particle.ZIndex = Config.Tutorial.ZIndex.Spotlight + 4
		particle.Parent = root
		table.insert(confettiFrames, particle)
		local angle = rng:NextNumber(0, math.pi * 2)
		local speed = rng:NextNumber(math.min(minSpeed, maxSpeed), math.max(minSpeed, maxSpeed))
		table.insert(confettiParticles, {
			Frame = particle,
			Position = origin,
			Velocity = Vector2.new(math.cos(angle), math.sin(angle)) * speed,
			Rotation = particle.Rotation,
			Spin = if reducedMotion then 0 else rng:NextNumber(-500, 500),
			Age = 0,
			Duration = duration,
		})
	end
	if confettiConnection then return end
	local activeToken = confettiToken
	confettiConnection = RunService.Heartbeat:Connect(function(dt)
		if activeToken ~= confettiToken then return end
		for index = #confettiParticles, 1, -1 do
			local particle = confettiParticles[index]
			particle.Age += math.max(0, dt)
			if particle.Age >= particle.Duration or not particle.Frame.Parent then
				if particle.Frame.Parent then particle.Frame:Destroy() end
				table.remove(confettiParticles, index)
				local frameIndex = table.find(confettiFrames, particle.Frame)
				if frameIndex then table.remove(confettiFrames, frameIndex) end
			else
				particle.Velocity += Vector2.new(0, tonumber(config.Gravity) or 900) * dt
				particle.Position += particle.Velocity * dt
				particle.Rotation += particle.Spin * dt
				particle.Frame.Position = UDim2.fromOffset(particle.Position.X, particle.Position.Y)
				particle.Frame.Rotation = particle.Rotation
				local fadeStart = particle.Duration * 0.72
				if particle.Age > fadeStart then
					particle.Frame.BackgroundTransparency = math.clamp((particle.Age - fadeStart) / math.max(0.01, particle.Duration - fadeStart), 0, 1)
				end
			end
		end
		if #confettiParticles == 0 and confettiConnection then
			confettiConnection:Disconnect()
			confettiConnection = nil
		end
	end)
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
	destroyConfetti()
	cancelTweens()
	if handBobConnection then handBobConnection:Disconnect(); handBobConnection = nil end
	if handBobValue then handBobValue:Destroy(); handBobValue = nil end
	if root then root:Destroy() end
	root = nil
	gui = nil
	table.clear(dimFrames)
	table.clear(blockFrames)
	ring = nil
	ringStroke = nil
	hand = nil
	handImage = nil
	handLabel = nil
	handScale = nil
	handShowing = false
	handTapRunning = false
	holeSink = nil
	currentHole = nil
	holeTransitionFrom = nil
	holeTransitionActive = false
	targets = {}
	settings = {}
	table.clear(loggedTargetStates)
	markerTarget = nil
	coachRectProvider = nil
	clippedCallback = nil
end

return TutorialSpotlight
