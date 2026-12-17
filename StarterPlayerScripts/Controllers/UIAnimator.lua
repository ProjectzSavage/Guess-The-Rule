--!strict

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Config: any = nil
local UI_VALUES: any = nil
local UIAnimator: {[string]: any} = {}

type RestoreValue = {
	Object: Instance,
	Property: string,
	Value: any,
}

type ObjectState = {
	Tweens: {Tween},
	RestoreValues: {RestoreValue},
	RestoreKeys: {[Instance]: {[string]: boolean}},
	Token: number,
	DestroyingConnection: RBXScriptConnection?,
	BasePosition: UDim2?,
}

type ScreenState = {
	Token: number,
	Open: boolean,
	Closing: boolean,
	BasePosition: UDim2,
	BaseScale: number,
	FadeValues: {RestoreValue},
}

type ButtonBinding = {
	Button: GuiButton,
	Scale: UIScale,
	BaseScale: number,
	BaseBackgroundColor: Color3,
	BaseBackgroundTransparency: number,
	BaseTextColor: Color3?,
	BaseTextTransparency: number?,
	BaseImageColor: Color3?,
	BaseImageTransparency: number?,
	Stroke: UIStroke?,
	BaseStrokeThickness: number?,
	BaseStrokeTransparency: number?,
	Connections: {RBXScriptConnection},
	Hovered: boolean,
	Pressed: boolean,
}

local gui: ScreenGui? = nil
local soundController: any = nil
local objectStates: {[Instance]: ObjectState} = setmetatable({}, { __mode = "k" })
local screenStates: {[GuiObject]: ScreenState} = setmetatable({}, { __mode = "k" })
local buttonBindings: {[GuiButton]: ButtonBinding} = setmetatable({}, { __mode = "k" })
local autoBindConnection: RBXScriptConnection? = nil
local autoBindRootDestroying: RBXScriptConnection? = nil
local mouseAvailable = false

local function warnAnimator(message: string)
	warn(string.format("%s: %s", Config.Game.DisplayName, message))
end

local function getObjectState(object: Instance): ObjectState
	local existing = objectStates[object]
	if existing then
		return existing
	end
	local basePosition: UDim2? = nil
	if object:IsA("GuiObject") then
		basePosition = object.Position
	end
	local state: ObjectState = {
		Tweens = {},
		RestoreValues = {},
		RestoreKeys = {},
		Token = 0,
		DestroyingConnection = nil,
		BasePosition = basePosition,
	}
	objectStates[object] = state
	state.DestroyingConnection = object.Destroying:Connect(function()
		UIAnimator.Clear(object)
		local current = objectStates[object]
		if current and current.DestroyingConnection then
			current.DestroyingConnection:Disconnect()
			current.DestroyingConnection = nil
		end
		objectStates[object] = nil
		screenStates[object :: any] = nil
	end)
	return state
end

local function rememberValue(owner: Instance, target: Instance, property: string)
	local state = getObjectState(owner)
	local byProperty = state.RestoreKeys[target]
	if not byProperty then
		byProperty = {}
		state.RestoreKeys[target] = byProperty
	end
	if byProperty[property] then
		return
	end
	local ok, value = pcall(function()
		return (target :: any)[property]
	end)
	if ok then
		byProperty[property] = true
		table.insert(state.RestoreValues, {
			Object = target,
			Property = property,
			Value = value,
		})
	end
end

local function cancelTweens(object: Instance)
	local state = getObjectState(object)
	state.Token += 1
	local tweens = table.clone(state.Tweens)
	table.clear(state.Tweens)
	for _, tween in ipairs(tweens) do
		tween:Cancel()
	end
end

local function tweenObject(owner: Instance, target: Instance, info: TweenInfo, goals: {[string]: any}): Tween
	local state = getObjectState(owner)
	for property in pairs(goals) do
		rememberValue(owner, target, property)
	end
	local tween = TweenService:Create(target, info, goals)
	table.insert(state.Tweens, tween)
	tween.Completed:Once(function()
		local index = table.find(state.Tweens, tween)
		if index then
			table.remove(state.Tweens, index)
		end
	end)
	tween:Play()
	return tween
end

local function setProperty(object: Instance, property: string, value: any)
	pcall(function()
		(object :: any)[property] = value
	end)
end

local function safeGetProperty(object: Instance, property: string): any
	local ok, value = pcall(function()
		return (object :: any)[property]
	end)
	return if ok then value else nil
end

local function getOrCreateScale(parent: Instance, name: string): UIScale
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("UIScale") then
		return existing
	end
	local scale = Instance.new("UIScale")
	scale.Name = name
	scale.Scale = UI_VALUES.One
	scale.Parent = parent
	return scale
end

local function normalizeAnchor(frame: GuiObject)
	local oldAnchor = frame.AnchorPoint
	if oldAnchor == UI_VALUES.CenterAnchor then
		return
	end
	local size = frame.Size
	local position = frame.Position
	frame.Position = UDim2.new(
		position.X.Scale + size.X.Scale * (UI_VALUES.Half - oldAnchor.X),
		position.X.Offset + size.X.Offset * (UI_VALUES.Half - oldAnchor.X),
		position.Y.Scale + size.Y.Scale * (UI_VALUES.Half - oldAnchor.Y),
		position.Y.Offset + size.Y.Offset * (UI_VALUES.Half - oldAnchor.Y)
	)
	frame.AnchorPoint = UI_VALUES.CenterAnchor
end

local function appendTransparency(values: {RestoreValue}, object: Instance, property: string)
	local value = safeGetProperty(object, property)
	if type(value) == "number" then
		table.insert(values, { Object = object, Property = property, Value = value })
	end
end

local function captureFadeValues(frame: GuiObject): {RestoreValue}
	local values: {RestoreValue} = {}
	if frame:IsA("CanvasGroup") then
		appendTransparency(values, frame, "GroupTransparency")
		return values
	end
	local objects: {Instance} = { frame }
	for _, descendant in ipairs(frame:GetDescendants()) do
		table.insert(objects, descendant)
	end
	for _, object in ipairs(objects) do
		local nestedScreen = false
		local ancestor = object
		while ancestor and ancestor ~= frame do
			if ancestor:IsA("GuiObject") and Config.UI.Screens[ancestor.Name] ~= nil then
				nestedScreen = true
				break
			end
			ancestor = ancestor.Parent
		end
		if nestedScreen then
			continue
		end
		if object:IsA("GuiObject") then
			appendTransparency(values, object, "BackgroundTransparency")
		end
		if object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
			appendTransparency(values, object, "TextTransparency")
			appendTransparency(values, object, "TextStrokeTransparency")
		end
		if object:IsA("ImageLabel") or object:IsA("ImageButton") then
			appendTransparency(values, object, "ImageTransparency")
		end
		if object:IsA("UIStroke") then
			appendTransparency(values, object, "Transparency")
		end
	end
	return values
end

local function rememberFadeValues(owner: Instance, values: {RestoreValue})
	for _, value in ipairs(values) do
		rememberValue(owner, value.Object, value.Property)
	end
end

local function setFade(values: {RestoreValue}, alpha: number)
	for _, value in ipairs(values) do
		setProperty(value.Object, value.Property, alpha)
	end
end

local function fadeTweens(owner: Instance, values: {RestoreValue}, alpha: number, info: TweenInfo)
	local grouped: {[Instance]: {[string]: any}} = {}
	for _, value in ipairs(values) do
		local goals = grouped[value.Object]
		if not goals then
			goals = {}
			grouped[value.Object] = goals
		end
		goals[value.Property] = alpha == UI_VALUES.One and UI_VALUES.One or value.Value
	end
	for object, goals in pairs(grouped) do
		tweenObject(owner, object, info, goals)
	end
end

local function restoreFade(values: {RestoreValue})
	for _, value in ipairs(values) do
		setProperty(value.Object, value.Property, value.Value)
	end
end

local function configuredFrame(name: string): GuiObject?
	if not gui then
		return nil
	end
	local object = gui:FindFirstChild(name, true)
	if object and object:IsA("GuiObject") then
		return object
	end
	return nil
end

local function screenStateFor(frame: GuiObject): ScreenState
	local existing = screenStates[frame]
	if existing then
		return existing
	end
	local scale = getOrCreateScale(frame, "AnimScale")
	local state: ScreenState = {
		Token = 0,
		Open = false,
		Closing = false,
		BasePosition = frame.Position,
		BaseScale = scale.Scale,
		FadeValues = captureFadeValues(frame),
	}
	screenStates[frame] = state
	return state
end

local function screenStyle(frame: GuiObject): string
	return tostring(Config.UI.Screens[frame.Name] or "Fade")
end

local function reducedMotion(): boolean
	return Config.UI.Enabled ~= true or Config.UI.ReducedMotion == true
end

local function tweenInfo(duration: number, style: Enum.EasingStyle, direction: Enum.EasingDirection): TweenInfo
	return TweenInfo.new(duration, style, direction)
end

local function slidePosition(frame: GuiObject, base: UDim2, style: string): UDim2
	local config = Config.UI.Slide
	local size = if gui then gui.AbsoluteSize else Vector2.zero
	local xOffset = 0
	local yOffset = 0
	if style == "SlideDown" then
		yOffset = size.Y * config.Offset
	elseif style == "SlideUp" then
		yOffset = -size.Y * config.Offset
	elseif style == "SlideLeft" then
		xOffset = -size.X * config.Offset
	elseif style == "SlideRight" then
		xOffset = size.X * config.Offset
	end
	return UDim2.new(base.X.Scale, base.X.Offset + xOffset, base.Y.Scale, base.Y.Offset + yOffset)
end

local function setScale(scale: UIScale, value: number)
	scale.Scale = value
end

local function getScreenScale(frame: GuiObject): UIScale
	return getOrCreateScale(frame, "AnimScale")
end

local function doneCallback(callback: (() -> ())?)
	if callback then
		callback()
	end
end

function UIAnimator.Init(screenGui: ScreenGui, config: any)
	assert(type(config) == "table" and type(config.UI) == "table", "UIAnimator.Init requires the shared Config module")
	Config = config
	UI_VALUES = config.UI.Values
	if autoBindConnection then
		autoBindConnection:Disconnect()
		autoBindConnection = nil
	end
	if autoBindRootDestroying then
		autoBindRootDestroying:Disconnect()
		autoBindRootDestroying = nil
	end
	gui = screenGui
	mouseAvailable = not (UserInputService.TouchEnabled and not UserInputService.MouseEnabled)
	for screenName in pairs(Config.UI.Screens) do
		local frame = configuredFrame(screenName)
		if not frame then
			warnAnimator(string.format("configured UI screen %s was not found", screenName))
			continue
		end
		if screenName == "MatchHUD" and Config.UI.GameplayBackdrop.Enabled == true then
			frame.BackgroundColor3 = Config.UI.GameplayBackdrop.Color
			frame.BackgroundTransparency = Config.UI.GameplayBackdrop.Transparency
		end
		normalizeAnchor(frame)
		local scale = getOrCreateScale(frame, "AnimScale")
		local screenState = screenStateFor(frame)
		screenState.BasePosition = frame.Position
		screenState.BaseScale = scale.Scale
		screenState.FadeValues = captureFadeValues(frame)
		rememberFadeValues(frame, screenState.FadeValues)
		rememberValue(frame, frame, "Position")
		rememberValue(frame, scale, "Scale")
		frame.Visible = false
	end
end

function UIAnimator.SetSoundController(controller: any)
	soundController = controller
end

function UIAnimator.Open(frame: GuiObject, onDone: (() -> ())?)
	if not frame or not frame:IsA("GuiObject") or not frame.Parent then
		doneCallback(onDone)
		return
	end
	local state = screenStateFor(frame)
	if frame.Visible and state.Open and not state.Closing then
		doneCallback(onDone)
		return
	end
	state.Token += 1
	local token = state.Token
	cancelTweens(frame)
	state.Token = token
	local reversingClose = state.Closing
	state.Open = true
	state.Closing = false
	local scale = getScreenScale(frame)
	if not reversingClose then
		state.FadeValues = captureFadeValues(frame)
		rememberFadeValues(frame, state.FadeValues)
	end
	frame.Visible = true

	local style = screenStyle(frame)
	local cfg = Config.UI.Open
	local duration = cfg.Time
	local easingStyle = cfg.Style
	local easingDirection = cfg.Direction
	if reducedMotion() then
		duration = Config.UI.ReducedMotionTime
		style = "Fade"
		easingStyle = Config.UI.Reduced.Style
		easingDirection = Config.UI.Reduced.OpenDirection
	end
	if Config.UI.Enabled ~= true then
		duration = UI_VALUES.Zero
	end
	local info = tweenInfo(duration, easingStyle, easingDirection)
	setFade(state.FadeValues, UI_VALUES.One)
	if style == "Pop" and not reducedMotion() then
		setScale(scale, state.BaseScale * cfg.FromScale)
	elseif string.sub(style, 1, 5) == "Slide" and not reducedMotion() then
		frame.Position = slidePosition(frame, state.BasePosition, style)
	else
		frame.Position = state.BasePosition
		setScale(scale, state.BaseScale)
	end

	if duration == UI_VALUES.Zero then
		restoreFade(state.FadeValues)
		frame.Position = state.BasePosition
		setScale(scale, state.BaseScale)
		doneCallback(onDone)
		return
	end

	fadeTweens(frame, state.FadeValues, UI_VALUES.Zero, info)
	if style == "Pop" and not reducedMotion() then
		tweenObject(frame, scale, info, { Scale = state.BaseScale })
	elseif string.sub(style, 1, 5) == "Slide" and not reducedMotion() then
		tweenObject(frame, frame, info, { Position = state.BasePosition })
	end
	local expectedToken = state.Token
	task.delay(duration, function()
		if state.Token ~= expectedToken or state.Closing or not frame.Parent then
			return
		end
		frame.Position = state.BasePosition
		if style == "Pop" then
			setScale(scale, state.BaseScale)
		end
		restoreFade(state.FadeValues)
		doneCallback(onDone)
	end)
end

function UIAnimator.Close(frame: GuiObject, immediate: boolean?, onDone: (() -> ())?)
	if not frame or not frame:IsA("GuiObject") or not frame.Parent then
		doneCallback(onDone)
		return
	end
	local state = screenStateFor(frame)
	if not frame.Visible then
		state.Token += 1
		cancelTweens(frame)
		state.Open = false
		state.Closing = false
		frame.Position = state.BasePosition
		setScale(getScreenScale(frame), state.BaseScale)
		restoreFade(state.FadeValues)
		doneCallback(onDone)
		return
	end
	state.Token += 1
	local token = state.Token
	cancelTweens(frame)
	state.Token = token
	state.Open = false
	state.Closing = true
	local scale = getScreenScale(frame)
	local style = screenStyle(frame)
	local cfg = Config.UI.Close
	local duration = cfg.Time
	local easingStyle = cfg.Style
	local easingDirection = cfg.Direction
	if reducedMotion() then
		duration = Config.UI.ReducedMotionTime
		style = "Fade"
		easingStyle = Config.UI.Reduced.Style
		easingDirection = Config.UI.Reduced.CloseDirection
	end
	if immediate == true or Config.UI.Enabled ~= true then
		duration = UI_VALUES.Zero
	end
	local info = tweenInfo(duration, easingStyle, easingDirection)
	if state.FadeValues == nil or #state.FadeValues == 0 then
		state.FadeValues = captureFadeValues(frame)
		rememberFadeValues(frame, state.FadeValues)
	end
	if duration == UI_VALUES.Zero then
		frame.Visible = false
		frame.Position = state.BasePosition
		setScale(scale, state.BaseScale)
		restoreFade(state.FadeValues)
		state.Closing = false
		doneCallback(onDone)
		return
	end

	if style == "Pop" and not reducedMotion() then
		tweenObject(frame, scale, info, { Scale = cfg.ToScale })
	elseif string.sub(style, 1, 5) == "Slide" and not reducedMotion() then
		tweenObject(frame, frame, info, { Position = slidePosition(frame, state.BasePosition, style) })
	end
	fadeTweens(frame, state.FadeValues, UI_VALUES.One, info)
	task.delay(duration, function()
		if state.Token ~= token or not state.Closing then
			return
		end
		frame.Visible = false
		frame.Position = state.BasePosition
		setScale(scale, state.BaseScale)
		restoreFade(state.FadeValues)
		state.Closing = false
		doneCallback(onDone)
	end)
end

local function buttonIsDisabled(button: GuiButton): boolean
	return button.Active == false or button:GetAttribute("Disabled") == true
end

local function bindConnections(binding: ButtonBinding)
	for _, connection in ipairs(binding.Connections) do
		connection:Disconnect()
	end
	table.clear(binding.Connections)
end

local function tweenButtonScale(binding: ButtonBinding, targetScale: number, time: number, style: Enum.EasingStyle, direction: Enum.EasingDirection)
	local button = binding.Button
	if not button.Parent then
		return
	end
	cancelTweens(button)
	if reducedMotion() then
		binding.Scale.Scale = binding.BaseScale
		return
	end
	local info = tweenInfo(time, style, direction)
	tweenObject(button, binding.Scale, info, { Scale = targetScale })
end

local function applyDisabledVisual(binding: ButtonBinding, disabled: boolean)
	local button = binding.Button
	if disabled then
		local cfg = Config.UI.Disabled
		button.BackgroundColor3 = binding.BaseBackgroundColor:Lerp(UI_VALUES.Black, cfg.Brightness)
		button.BackgroundTransparency = binding.BaseBackgroundTransparency + (UI_VALUES.One - binding.BaseBackgroundTransparency) * cfg.Transparency
		if binding.BaseTextColor and binding.BaseTextTransparency then
			if button:IsA("TextButton") then
				button.TextColor3 = binding.BaseTextColor:Lerp(UI_VALUES.Black, cfg.Brightness)
				button.TextTransparency = binding.BaseTextTransparency + (UI_VALUES.One - binding.BaseTextTransparency) * cfg.Transparency
			end
		end
		if binding.BaseImageColor and binding.BaseImageTransparency and button:IsA("ImageButton") then
			button.ImageColor3 = binding.BaseImageColor:Lerp(UI_VALUES.Black, cfg.Brightness)
			button.ImageTransparency = binding.BaseImageTransparency + (UI_VALUES.One - binding.BaseImageTransparency) * cfg.Transparency
		end
		if binding.Stroke and binding.BaseStrokeThickness then
			binding.Stroke.Thickness = binding.BaseStrokeThickness
		end
		binding.Scale.Scale = binding.BaseScale
		return
	end
	button.BackgroundColor3 = binding.BaseBackgroundColor
	button.BackgroundTransparency = binding.BaseBackgroundTransparency
	if binding.BaseTextColor and binding.BaseTextTransparency and button:IsA("TextButton") then
		button.TextColor3 = binding.BaseTextColor
		button.TextTransparency = binding.BaseTextTransparency
	end
	if binding.BaseImageColor and binding.BaseImageTransparency and button:IsA("ImageButton") then
		button.ImageColor3 = binding.BaseImageColor
		button.ImageTransparency = binding.BaseImageTransparency
	end
	if binding.Stroke then
		if binding.BaseStrokeThickness then
			binding.Stroke.Thickness = binding.BaseStrokeThickness
		end
		if binding.BaseStrokeTransparency then
			binding.Stroke.Transparency = binding.BaseStrokeTransparency
		end
	end
end

local function applyInteractiveColor(binding: ButtonBinding, brighten: number)
	binding.Button.BackgroundColor3 = binding.BaseBackgroundColor:Lerp(UI_VALUES.White, brighten)
	if binding.BaseTextColor and binding.Button:IsA("TextButton") then
		binding.Button.TextColor3 = binding.BaseTextColor:Lerp(UI_VALUES.White, brighten)
	end
	if binding.BaseImageColor and binding.Button:IsA("ImageButton") then
		binding.Button.ImageColor3 = binding.BaseImageColor:Lerp(UI_VALUES.White, brighten)
	end
	if binding.Stroke and binding.BaseStrokeThickness then
		binding.Stroke.Thickness = binding.BaseStrokeThickness + Config.UI.Hover.StrokeBoost
	end
end

local function updateButton(binding: ButtonBinding)
	if buttonIsDisabled(binding.Button) then
		binding.Hovered = false
		binding.Pressed = false
		applyDisabledVisual(binding, true)
		return
	end
	applyDisabledVisual(binding, false)
	if binding.Pressed then
		if reducedMotion() then applyInteractiveColor(binding, Config.UI.Press.Brighten) end
		tweenButtonScale(binding, Config.UI.Press.Scale, Config.UI.Press.Time, Config.UI.Press.Style, Config.UI.Press.Direction)
	elseif binding.Hovered then
		local cfg = Config.UI.Hover
		applyInteractiveColor(binding, cfg.Brighten)
		tweenButtonScale(binding, if reducedMotion() then binding.BaseScale else cfg.Scale * binding.BaseScale, cfg.Time, cfg.Style, cfg.Direction)
	else
		applyDisabledVisual(binding, false)
		tweenButtonScale(binding, binding.BaseScale, Config.UI.Release.Time, Config.UI.Release.Style, Config.UI.Release.Direction)
	end
end

local function cleanupButton(button: GuiButton)
	local binding = buttonBindings[button]
	if not binding then
		return
	end
	buttonBindings[button] = nil
	bindConnections(binding)
	cancelTweens(button)
	setProperty(button, "BackgroundColor3", binding.BaseBackgroundColor)
	setProperty(button, "BackgroundTransparency", binding.BaseBackgroundTransparency)
	if binding.BaseTextColor then
		setProperty(button, "TextColor3", binding.BaseTextColor)
	end
	if binding.BaseTextTransparency then
		setProperty(button, "TextTransparency", binding.BaseTextTransparency)
	end
	if binding.BaseImageColor then
		setProperty(button, "ImageColor3", binding.BaseImageColor)
	end
	if binding.BaseImageTransparency then
		setProperty(button, "ImageTransparency", binding.BaseImageTransparency)
	end
	if binding.Stroke then
		if binding.BaseStrokeThickness then
			binding.Stroke.Thickness = binding.BaseStrokeThickness
		end
		if binding.BaseStrokeTransparency then
			binding.Stroke.Transparency = binding.BaseStrokeTransparency
		end
	end
	if binding.Scale.Parent then
		binding.Scale.Scale = binding.BaseScale
	end
end

function UIAnimator.BindButton(button: GuiButton)
	if not button or not button:IsA("GuiButton") or not button.Parent or buttonBindings[button] then
		return
	end
	local scale = getOrCreateScale(button, "ButtonScale")
	local textColor: Color3? = if button:IsA("TextButton") then button.TextColor3 else nil
	local textTransparency: number? = if button:IsA("TextButton") then button.TextTransparency else nil
	local imageColor: Color3? = if button:IsA("ImageButton") then button.ImageColor3 else nil
	local imageTransparency: number? = if button:IsA("ImageButton") then button.ImageTransparency else nil
	local stroke = button:FindFirstChildWhichIsA("UIStroke", true)
	local binding: ButtonBinding = {
		Button = button,
		Scale = scale,
		BaseScale = scale.Scale,
		BaseBackgroundColor = button.BackgroundColor3,
		BaseBackgroundTransparency = button.BackgroundTransparency,
		BaseTextColor = textColor,
		BaseTextTransparency = textTransparency,
		BaseImageColor = imageColor,
		BaseImageTransparency = imageTransparency,
		Stroke = stroke,
		BaseStrokeThickness = if stroke then stroke.Thickness else nil,
		BaseStrokeTransparency = if stroke then stroke.Transparency else nil,
		Connections = {},
		Hovered = false,
		Pressed = false,
	}
	buttonBindings[button] = binding
	getObjectState(button)

	if mouseAvailable then
		table.insert(binding.Connections, button.MouseEnter:Connect(function()
			if buttonIsDisabled(button) then
				return
			end
			binding.Hovered = true
			updateButton(binding)
			if soundController and type(soundController.Play) == "function" then
				soundController.Play("Hover")
			end
		end))
		table.insert(binding.Connections, button.MouseLeave:Connect(function()
			binding.Hovered = false
			binding.Pressed = false
			updateButton(binding)
		end))
	end
	table.insert(binding.Connections, button.MouseButton1Down:Connect(function()
		if buttonIsDisabled(button) then
			return
		end
		binding.Pressed = true
		updateButton(binding)
	end))
	table.insert(binding.Connections, button.MouseButton1Up:Connect(function()
		binding.Pressed = false
		updateButton(binding)
	end))
	table.insert(binding.Connections, button:GetPropertyChangedSignal("Active"):Connect(function()
		updateButton(binding)
	end))
	table.insert(binding.Connections, button:GetAttributeChangedSignal("Disabled"):Connect(function()
		updateButton(binding)
	end))
	table.insert(binding.Connections, button:GetPropertyChangedSignal("AutoButtonColor"):Connect(function()
		updateButton(binding)
	end))
	table.insert(binding.Connections, button.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			cleanupButton(button)
		end
	end))
	table.insert(binding.Connections, button.Destroying:Connect(function()
		cleanupButton(button)
	end))
	if buttonIsDisabled(button) then
		applyDisabledVisual(binding, true)
	else
		applyDisabledVisual(binding, false)
		binding.Scale.Scale = binding.BaseScale
	end
end

function UIAnimator.AutoBind(root: Instance)
	if autoBindConnection then
		autoBindConnection:Disconnect()
		autoBindConnection = nil
	end
	if autoBindRootDestroying then
		autoBindRootDestroying:Disconnect()
		autoBindRootDestroying = nil
	end
	for _, object in ipairs(root:GetDescendants()) do
		if object:IsA("GuiButton") then
			UIAnimator.BindButton(object)
		end
	end
	autoBindConnection = root.DescendantAdded:Connect(function(object)
		if object:IsA("GuiButton") then
			UIAnimator.BindButton(object)
		end
	end)
	autoBindRootDestroying = root.Destroying:Connect(function()
		if autoBindConnection then
			autoBindConnection:Disconnect()
			autoBindConnection = nil
		end
		autoBindRootDestroying = nil
	end)
end

function UIAnimator.Pulse(object: Instance)
	if not object:IsA("GuiObject") or reducedMotion() then
		return
	end
	local scale = getOrCreateScale(object, "AnimScale")
	local state = getObjectState(object)
	rememberValue(object, scale, "Scale")
	cancelTweens(object)
	state.Token += 1
	local token = state.Token
	local cfg = Config.UI.Pulse
	local baseScale = scale.Scale
	-- Optional per-object peak supports configured reveal slams without caller-owned tweens.
	local requestedPulseScale = object:GetAttribute("UIAnimatorPulseScale")
	local pulseScale = if type(requestedPulseScale) == "number" and requestedPulseScale > UI_VALUES.Zero
		then requestedPulseScale
		else cfg.Scale
	local peak = baseScale * pulseScale
	local requestedStyle = object:GetAttribute("UIAnimatorPulseStyle")
	local requestedDirection = object:GetAttribute("UIAnimatorPulseDirection")
	local requestedSettleStyle = object:GetAttribute("UIAnimatorPulseSettleStyle")
	local requestedSettleDirection = object:GetAttribute("UIAnimatorPulseSettleDirection")
	local growStyle = if typeof(requestedStyle) == "EnumItem" then requestedStyle else cfg.Style
	local growDirection = if typeof(requestedDirection) == "EnumItem" then requestedDirection else cfg.Direction
	local settleStyle = if typeof(requestedSettleStyle) == "EnumItem" then requestedSettleStyle else cfg.SettleStyle
	local settleDirection = if typeof(requestedSettleDirection) == "EnumItem" then requestedSettleDirection else cfg.SettleDirection
	local grow = TweenService:Create(scale, tweenInfo(cfg.Time * UI_VALUES.Half, growStyle, growDirection), { Scale = peak })
	table.insert(state.Tweens, grow)
	grow.Completed:Once(function(playbackState)
		local index = table.find(state.Tweens, grow)
		if index then table.remove(state.Tweens, index) end
		if playbackState ~= Enum.PlaybackState.Completed or state.Token ~= token or not object.Parent then return end
		local settle = TweenService:Create(scale, tweenInfo(cfg.Time * UI_VALUES.Half, settleStyle, settleDirection), { Scale = baseScale })
		table.insert(state.Tweens, settle)
		settle.Completed:Once(function()
			local settleIndex = table.find(state.Tweens, settle)
			if settleIndex then table.remove(state.Tweens, settleIndex) end
		end)
		settle:Play()
	end)
	grow:Play()
end

function UIAnimator.PopIn(object: Instance, delaySeconds: number?)
	if not object:IsA("GuiObject") then return end
	object.Visible = true
	if Config.UI.Enabled ~= true then
		local state = objectStates[object]
		if state then cancelTweens(object) end
		restoreFade(captureFadeValues(object))
		return
	end
	if reducedMotion() then
		local values = captureFadeValues(object)
		setFade(values, UI_VALUES.One)
		local info = tweenInfo(Config.UI.ReducedMotionTime, Config.UI.Reduced.Style, Config.UI.Reduced.OpenDirection)
		fadeTweens(object, values, UI_VALUES.Zero, info)
		return
	end
	local scale = getOrCreateScale(object, "AnimScale")
	local cfg = Config.UI.PopIn
	local tokenState = getObjectState(object)
	rememberValue(object, scale, "Scale")
	local baseScale = scale.Scale
	cancelTweens(object)
	local token = tokenState.Token
	task.delay(math.max(UI_VALUES.Zero, delaySeconds or UI_VALUES.Zero), function()
		if tokenState.Token ~= token or not object.Parent then return end
		scale.Scale = UI_VALUES.Zero
		tweenObject(object, scale, tweenInfo(cfg.Time, cfg.Style, cfg.Direction), { Scale = baseScale })
	end)
end

function UIAnimator.Stagger(objects: {Instance}, opts: {[string]: any}?)
	local cfg = Config.UI.Stagger
	local defaultStep = if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then cfg.MobileStep else cfg.Step
	local step = if opts and type(opts.Step) == "number" then opts.Step else defaultStep
	local maximum = if opts and type(opts.Max) == "number" then opts.Max else cfg.Max
	-- Optional PositionTargets are animated here so callers never manage tweens directly.
	local positionTargets = if opts then opts.PositionTargets else nil
	local positionDuration = if opts and type(opts.PositionDuration) == "number"
		then opts.PositionDuration
		else Config.UI.CardTween.Time
	local positionStyle = if opts and typeof(opts.PositionStyle) == "EnumItem"
		then opts.PositionStyle
		else Config.UI.CardTween.Style
	local positionDirection = if opts and typeof(opts.PositionDirection) == "EnumItem"
		then opts.PositionDirection
		else Config.UI.CardTween.Direction

	for index, object in ipairs(objects) do
		local delaySeconds = math.min((index - 1) * step, maximum)
		UIAnimator.PopIn(object, delaySeconds)
		local target = if type(positionTargets) == "table" then positionTargets[object] else nil
		if target and object:IsA("GuiObject") and typeof(target.From) == "UDim2" and typeof(target.To) == "UDim2" then
			if Config.UI.Enabled ~= true or reducedMotion() then
				object.Position = target.To
				continue
			end
			local state = getObjectState(object)
			rememberValue(object, object, "Position")
			object.Position = target.From
			local token = state.Token
			task.delay(delaySeconds, function()
				if state.Token ~= token or not object.Parent then return end
				tweenObject(object, object, tweenInfo(positionDuration, positionStyle, positionDirection), {
					Position = target.To,
				})
			end)
		end
	end
end

function UIAnimator.Shake(object: Instance)
	if not object:IsA("GuiObject") or reducedMotion() then return end
	local parent = object.Parent
	if not parent or parent:FindFirstChildWhichIsA("UIListLayout") or parent:FindFirstChildWhichIsA("UIGridLayout") or parent:FindFirstChildWhichIsA("UIPageLayout") then
		return
	end
	local state = getObjectState(object)
	if not state.BasePosition then state.BasePosition = object.Position end
	rememberValue(object, object, "Position")
	cancelTweens(object)
	local token = state.Token
	local cfg = Config.UI.Shake
	local base = state.BasePosition or object.Position
	state.BasePosition = base
	local offset = cfg.Offset
	task.spawn(function()
		for index = 1, cfg.Oscillations do
			if state.Token ~= token or not object.Parent then return end
			local direction = if index % 2 == 1 then UI_VALUES.Positive else UI_VALUES.Negative
			local outTween = tweenObject(object, object, tweenInfo(cfg.Time / (cfg.Oscillations * 2), cfg.Style, cfg.Direction), {
				Position = UDim2.new(base.X.Scale, base.X.Offset + offset * direction, base.Y.Scale, base.Y.Offset),
			})
			if outTween.Completed:Wait() ~= Enum.PlaybackState.Completed or state.Token ~= token then return end
			local returnTween = tweenObject(object, object, tweenInfo(cfg.Time / (cfg.Oscillations * 2), cfg.Style, cfg.Direction), { Position = base })
			if returnTween.Completed:Wait() ~= Enum.PlaybackState.Completed or state.Token ~= token then return end
		end
		object.Position = base
	end)
end

function UIAnimator.CountUp(label: Instance, fromValue: number, targetValue: number, formatter: ((number) -> string)?)
	if not (label:IsA("TextLabel") or label:IsA("TextButton") or label:IsA("TextBox")) then return end
	local textLabel = label :: TextLabel
	local format = formatter or function(value: number): string return tostring(math.floor(value)) end
	if Config.UI.Enabled ~= true or Config.UI.ReducedMotion == true then
		cancelTweens(label)
		textLabel.Text = format(targetValue)
		return
	end
	local ownerState = getObjectState(label)
	rememberValue(label, label, "Text")
	cancelTweens(label)
	local token = ownerState.Token
	local counter = Instance.new("NumberValue")
	counter.Value = fromValue
	textLabel.Text = format(fromValue)
	local connection = counter.Changed:Connect(function(value)
		if ownerState.Token == token and label.Parent then
			textLabel.Text = format(value)
		end
	end)
	local tween = TweenService:Create(counter, tweenInfo(Config.UI.CountUp.Time, Config.UI.CountUp.Style, Config.UI.CountUp.Direction), { Value = targetValue })
	table.insert(ownerState.Tweens, tween)
	tween.Completed:Once(function()
		connection:Disconnect()
		local index = table.find(ownerState.Tweens, tween)
		if index then table.remove(ownerState.Tweens, index) end
		if ownerState.Token == token and label.Parent then
			textLabel.Text = format(targetValue)
		end
		counter:Destroy()
	end)
	tween:Play()
end

function UIAnimator.FadeText(label: Instance, newText: string)
	if not (label:IsA("TextLabel") or label:IsA("TextButton") or label:IsA("TextBox")) then return end
	local textLabel = label :: TextLabel
	if Config.UI.Enabled ~= true then
		cancelTweens(label)
		textLabel.Text = newText
		return
	end
	local ownerState = getObjectState(label)
	rememberValue(label, label, "Text")
	rememberValue(label, label, "TextTransparency")
	cancelTweens(label)
	local token = ownerState.Token
	local originalTransparency = label.TextTransparency
	local cfg = Config.UI.FadeText
	local duration = if reducedMotion() then Config.UI.ReducedMotionTime else cfg.Time
	local fadeOut = TweenService:Create(label, tweenInfo(duration * UI_VALUES.Half, cfg.Style, cfg.Direction), { TextTransparency = UI_VALUES.One })
	table.insert(ownerState.Tweens, fadeOut)
	fadeOut.Completed:Once(function(playbackState)
		local index = table.find(ownerState.Tweens, fadeOut)
		if index then table.remove(ownerState.Tweens, index) end
		if playbackState ~= Enum.PlaybackState.Completed or ownerState.Token ~= token or not label.Parent then return end
		textLabel.Text = newText
		local fadeIn = TweenService:Create(label, tweenInfo(duration * UI_VALUES.Half, cfg.Style, cfg.Direction), { TextTransparency = originalTransparency })
		table.insert(ownerState.Tweens, fadeIn)
		fadeIn.Completed:Once(function()
			local fadeIndex = table.find(ownerState.Tweens, fadeIn)
			if fadeIndex then table.remove(ownerState.Tweens, fadeIndex) end
		end)
		fadeIn:Play()
	end)
	fadeOut:Play()
end

function UIAnimator.Clear(object: Instance)
	local state = objectStates[object]
	if state then
		state.Token += 1
		local tweens = table.clone(state.Tweens)
		table.clear(state.Tweens)
		for _, tween in ipairs(tweens) do tween:Cancel() end
		for _, restore in ipairs(state.RestoreValues) do
			if restore.Object.Parent then
				setProperty(restore.Object, restore.Property, restore.Value)
			end
		end
		if state.BasePosition and object:IsA("GuiObject") and object.Parent then
			object.Position = state.BasePosition
		end
	end
	local binding = buttonBindings[object :: any]
	if binding then
		binding.Hovered = false
		binding.Pressed = false
		applyDisabledVisual(binding, buttonIsDisabled(binding.Button))
		if not buttonIsDisabled(binding.Button) then binding.Scale.Scale = binding.BaseScale end
	end
	local screenState = screenStates[object :: any]
	if screenState then
		screenState.Token += 1
		screenState.Open = false
		screenState.Closing = false
		if object:IsA("GuiObject") and object.Parent then object.Visible = false end
		restoreFade(screenState.FadeValues)
		local scale = object:FindFirstChild("AnimScale")
		if scale and scale:IsA("UIScale") then scale.Scale = screenState.BaseScale end
		if object:IsA("GuiObject") then object.Position = screenState.BasePosition end
	end
end

function UIAnimator.ClearAll()
	for object in pairs(objectStates) do
		UIAnimator.Clear(object)
	end
	for frame, state in pairs(screenStates) do
		state.Token += 1
		state.Open = false
		state.Closing = false
		if frame.Parent then
			frame.Visible = false
			restoreFade(state.FadeValues)
			frame.Position = state.BasePosition
			local scale = frame:FindFirstChild("AnimScale")
			if scale and scale:IsA("UIScale") then scale.Scale = state.BaseScale end
		end
	end
end

return UIAnimator
