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
local coachRectProvider: (() -> any)? = nil
local timeoutCallback: (() -> ())? = nil
local timeoutWarned = false
local debugResolved = false
local stepName = "?"
local failedPath = "<unknown>"
local stepRunToken = "0"
local loggedTargetStates: {[string]: string} = {}
local loggedVisualState = ""
local warnedTargetLookups: {[string]: boolean} = {}
local warnedShowErrors: {[string]: boolean} = {}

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
		local signature = if detail.Rect then string.format("yes:%s:%.1f:%.1f:%.1f:%.1f:%s:%s:%s", detail.Target:GetFullName(), detail.Rect.X, detail.Rect.Y, detail.Rect.W, detail.Rect.H, tostring(root and root.Visible), tostring(ring and ring.Visible), tostring(pointer and pointer.Visible)) else "no:" .. tostring(detail.Reason)
		local key = tostring(stepRunToken) .. ":" .. detail.Token
		if loggedTargetStates[key] ~= signature then
			loggedTargetStates[key] = signature
			if detail.Rect then
				print(string.format("%s: [Tutorial] step=%s target=%s resolved=yes reason=none fullName=%s rect=(%.1f,%.1f,%.1f,%.1f) dim=%s ring=%s pointer=%s", Config.Game.DisplayName, stepName, detail.Token, detail.Target:GetFullName(), detail.Rect.X, detail.Rect.Y, detail.Rect.W, detail.Rect.H, tostring(root and root.Visible), tostring(ring and ring.Visible), tostring(pointer and pointer.Visible)))
			else
				print(string.format("%s: [Tutorial] step=%s target=%s resolved=no reason=%s fullName=%s rect=none path=%s dim=%s ring=%s pointer=%s", Config.Game.DisplayName, stepName, detail.Token, tostring(detail.Reason), tostring(detail.FullName or "nil"), detail.Path, tostring(root and root.Visible), tostring(ring and ring.Visible), tostring(pointer and pointer.Visible)))
			end
		end
		if detail.Reason == "nil" then
			local warningKey = tostring(stepRunToken) .. ":" .. detail.Path
			if not warnedTargetLookups[warningKey] then
				warnedTargetLookups[warningKey] = true
				warn(string.format("%s: Tutorial step %s target lookup failed at %s; last existing ancestor children: %s", Config.Game.DisplayName, stepName, detail.Path, detail.Children))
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
	for _, frame in ipairs(dimFrames) do
		local shouldBlock = showing and block
		if shouldBlock and coachRect and overlaps(frameRect(frame), coachRect) then shouldBlock = false end
		frame.Active = shouldBlock
		setInteractable(frame, shouldBlock)
	end
	if holeSink then
		local hasHole = currentHole ~= nil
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
		frame.Active = settings.Block == true
		setInteractable(frame, settings.Block == true)
	end
	if ring then ring.Visible = false end
	if pointer then pointer.Visible = false; pointer.TextTransparency = 0 end
	if holeSink then holeSink.Visible = false; holeSink.Active = false; setInteractable(holeSink, false) end
	currentHole = nil
end

local function enableNextAfterFailure()
	if timeoutCallback then pcall(timeoutCallback) end
end

local function renderStep(dt: number, activeToken: number)
	if not showing or activeToken ~= token or not root or not root.Parent then return end
	if waitExpired then
		setFullScreenDim()
		setBlocking(settings.Block == true, settings.Interactive ~= false)
		return
	end
	local hole, details = resolveTargets()
	local hasRequestedTargets = #targets > 0
	if hasRequestedTargets and not hole then
		setFullScreenDim()
		reportTargetDetails(details)
		if os.clock() - lastResolvedAt >= settings.WaitTarget and not timeoutWarned then
			waitExpired = true
			timeoutWarned = true
			if Config.Debug.Tutorial == true then warn(string.format("%s: [Tutorial] step=%s target timeout token=%s path=%s; full-screen dim retained and NEXT enabled", Config.Game.DisplayName, stepName, tostring(activeToken), failedPath)) end
			enableNextAfterFailure()
		end
		setBlocking(settings.Block == true, settings.Interactive ~= false)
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
	end
	arrangeDim(currentHole)
	if pointer and pointer.Visible then
		if Config.UI.Enabled == true and Config.UI.ReducedMotion ~= true then
			pointerClock += dt
			pointer.Position = UDim2.fromOffset(pointerBase.X, pointerBase.Y + math.sin(pointerClock * 5) * 4)
		else
			pointer.Position = UDim2.fromOffset(pointerBase.X, pointerBase.Y)
		end
	end
	reportTargetDetails(details)
	local visualState = string.format("dim=%s ring=%s pointer=%s hole=%s", tostring(root.Visible and dimFrames[1].Visible), tostring(ring and ring.Visible), tostring(pointer and pointer.Visible), tostring(currentHole ~= nil))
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

local function showInternal(targetList: {any}, opts: {[string]: any}?)
	if not gui or not root then error("TutorialSpotlight is not initialized") end
	configure(opts)
	markerTarget = if opts and type(opts.marker) == "function" then opts.marker else nil
	coachRectProvider = if opts and type(opts.coachRect) == "function" then opts.coachRect else nil
	timeoutCallback = if opts and type(opts.onTargetTimeout) == "function" then opts.onTargetTimeout else nil
	stepName = if opts and type(opts.stepId) == "string" then opts.stepId else "?"
	stepRunToken = tostring(if opts and opts.stepToken ~= nil then opts.stepToken else token)
	failedPath = if opts and type(opts.targetPath) == "string" then opts.targetPath else "<unresolved>"
	timeoutWarned = false
	waitExpired = false
	lastResolvedAt = os.clock()
	pointerClock = 0
	currentHole = nil
	loggedVisualState = ""
	for key in pairs(loggedTargetStates) do if string.sub(key, 1, #stepRunToken + 1) == stepRunToken .. ":" then loggedTargetStates[key] = nil end end
	setFullScreenDim()
	if not root:IsDescendantOf(gui) or root.Parent ~= gui then root.Parent = gui end
	root.ZIndex = Config.Tutorial.ZIndex.Spotlight
	root.Position = UDim2.fromScale(0, 0)
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundTransparency = 1
	root.Active = false
	root.Visible = true
	if ring then ring.ZIndex = Config.Tutorial.ZIndex.Spotlight + 1; ring.BackgroundTransparency = 1; ring.Visible = false end
	if ringStroke then ringStroke.Color = settings.RingColor; ringStroke.Thickness = settings.RingThickness; ringStroke.Transparency = 0.08 end
	if pointer then pointer.ZIndex = Config.Tutorial.ZIndex.Spotlight + 2; pointer.Text = settings.PointerText; pointer.TextColor3 = settings.RingColor; pointer.TextTransparency = 0; pointer.Visible = false end
	if holeSink then holeSink.ZIndex = Config.Tutorial.ZIndex.Spotlight + 3; holeSink.Visible = false; holeSink.Active = false end
	targets = {}
	if type(targetList) == "table" then
		for _, entry in ipairs(targetList) do
			local validEntry = entry ~= nil and entry ~= ""
			if type(entry) == "table" and type(entry.resolve) ~= "function" and type(entry.token) ~= "string" then validEntry = false end
			if validEntry then table.insert(targets, entry) end
		end
	end
	currentDimTransparency = settings.Dim
	showing = true
	for index, frame in ipairs(dimFrames) do
		frame.ZIndex = Config.Tutorial.ZIndex.Spotlight
		frame.BackgroundColor3 = settings.DimColor
		frame.BackgroundTransparency = settings.Dim
		frame.Active = settings.Block == true
		frame.Visible = true
		setInteractable(frame, settings.Block == true)
	end
	arrangeDim(nil)
	setBlocking(settings.Block == true, settings.Interactive ~= false)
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
			waitExpired = true
			setFullScreenDim()
			setBlocking(settings.Block == true, settings.Interactive ~= false)
			enableNextAfterFailure()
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
		local pulse = TweenService:Create(ringStroke, TweenInfo.new(settings.RingPulse, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.55 })
		table.insert(activeTweens, pulse)
		pulse:Play()
	end
	if Config.Debug.Tutorial == true then
		print(string.format("%s: [Tutorial] step=%s Show tokens=%d dim=visible ring=hidden pointer=hidden targets=%d", Config.Game.DisplayName, stepName, activeToken, #targets))
	end
end

function TutorialSpotlight.Show(targetList: {any}, opts: {[string]: any}?)
	token += 1
	local activeStep = if opts and type(opts.stepId) == "string" then opts.stepId else "?"
	if opts and type(opts.onTargetTimeout) == "function" then timeoutCallback = opts.onTargetTimeout end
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
		waitExpired = true
		setBlocking(settings.Block == true, settings.Interactive ~= false)
		enableNextAfterFailure()
	end
end

function TutorialSpotlight.Hide(instant: boolean?)
	token += 1
	local hideToken = token
	showing = false
	disconnectRender()
	for _, frame in ipairs(dimFrames) do frame.Active = false; setInteractable(frame, false) end
	if holeSink then holeSink.Active = false; setInteractable(holeSink, false) end
	cancelTweens()
	if not root then currentHole = nil; return end
	local immediate = instant == true or Config.UI.Enabled ~= true or Config.UI.ReducedMotion == true
	local function finishHide()
		if hideToken ~= token then return end
		for _, frame in ipairs(dimFrames) do frame.Visible = false end
		if ring then ring.Visible = false end
		if pointer then pointer.Visible = false end
		if holeSink then holeSink.Visible = false end
		if root then root.Visible = false end
		currentHole = nil
	end
	if immediate then
		for _, frame in ipairs(dimFrames) do frame.BackgroundTransparency = 1; frame.Visible = false end
		if ringStroke then ringStroke.Transparency = 1 end
		if pointer then pointer.TextTransparency = 1; pointer.Visible = false end
		if ring then ring.Visible = false end
		if holeSink then holeSink.Visible = false end
		if root then root.Visible = false end
		currentHole = nil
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
			table.insert(activeTweens, tween)
			tween.Completed:Once(oneDone)
			tween:Play()
		else
			for property, value in pairs(goals) do pcall(function() (object :: any)[property] = value end) end
			oneDone()
		end
	end
	for _, frame in ipairs(dimFrames) do if frame.Visible then fade(frame, { BackgroundTransparency = 1 }) end end
	if ring and ring.Visible and ringStroke then fade(ringStroke, { Transparency = 1 }) end
	if pointer and pointer.Visible then fade(pointer, { TextTransparency = 1 }) end
	if pending == 0 then finishHide() else task.delay(duration + 0.1, finishHide) end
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
	table.clear(loggedTargetStates)
	table.clear(warnedTargetLookups)
	markerTarget = nil
	coachRectProvider = nil
	timeoutCallback = nil
end

return TutorialSpotlight
