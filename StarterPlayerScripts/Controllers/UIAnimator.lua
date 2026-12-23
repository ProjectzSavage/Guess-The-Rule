local Players = game:GetService("Players")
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
	NoScale: boolean,
}

local gui: ScreenGui? = nil
local soundController: any = nil
local objectStates: {[Instance]: ObjectState} = setmetatable({}, { __mode = "k" })
local screenStates: {[GuiObject]: ScreenState} = setmetatable({}, { __mode = "k" })
local buttonBindings: {[GuiButton]: ButtonBinding} = setmetatable({}, { __mode = "k" })
local scaleSnapshots: {[GuiObject]: any} = setmetatable({}, { __mode = "k" })
local popStates: {[GuiObject]: {Token: number, Tweens: {Tween}, Scale: UIScale, BaseScale: number, BasePosition: UDim2}} = setmetatable({}, { __mode = "k" })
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

local BASE_ATTRIBUTES: {[string]: string} = {
	TextColor3 = "BaseTextColor",
	TextStrokeColor3 = "BaseTextStrokeColor",
	TextTransparency = "BaseTextTransparency",
	TextStrokeTransparency = "BaseTextStrokeTransparency",
	Size = "BaseSize",
	Position = "BasePosition",
	Rotation = "BaseRotation",
	ZIndex = "BaseZIndex",
	BackgroundTransparency = "BaseBackgroundTransparency",
	BackgroundColor3 = "BaseBackgroundColor",
	ImageTransparency = "BaseImageTransparency",
	ImageColor3 = "BaseImageColor",
	GroupTransparency = "BaseGroupTransparency",
	Thickness = "BaseStrokeThickness",
	Transparency = "BaseStrokeTransparency",
	Color = "BaseStrokeColor",
	Scale = "BaseScale",
}

local function designValue(target: Instance, property: string): any
	local attribute = BASE_ATTRIBUTES[property]
	if attribute then
		local value = target:GetAttribute(attribute)
		if value ~= nil then return value end
	end
	local ok, value = pcall(function()
		return (target :: any)[property]
	end)
	return if ok then value else nil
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
	local value = designValue(target, property)
	if value ~= nil then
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
	scale:SetAttribute("BaseScale", UI_VALUES.One)
	scale.Parent = parent
	return scale
end

local function setDesignAttribute(object: Instance, property: string)
	local attribute = BASE_ATTRIBUTES[property]
	if not attribute or object:GetAttribute(attribute) ~= nil then return end
	local value = safeGetProperty(object, property)
	if value ~= nil then object:SetAttribute(attribute, value) end
end

local function snapshotObjectDesign(object: Instance)
	local activeState = objectStates[object]
	if activeState and #activeState.Tweens > 0 then return end
	if object:IsA("GuiObject") then
		for _, property in ipairs({ "Size", "Position", "Rotation", "ZIndex", "BackgroundTransparency", "BackgroundColor3" }) do
			setDesignAttribute(object, property)
		end
	end
	if object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
		for _, property in ipairs({ "TextColor3", "TextStrokeColor3", "TextTransparency", "TextStrokeTransparency" }) do
			setDesignAttribute(object, property)
		end
	end
	if object:IsA("ImageLabel") or object:IsA("ImageButton") then
		for _, property in ipairs({ "ImageColor3", "ImageTransparency" }) do
			setDesignAttribute(object, property)
		end
	end
	if object:IsA("CanvasGroup") then setDesignAttribute(object, "GroupTransparency") end
	if object:IsA("UIStroke") then
		for _, property in ipairs({ "Thickness", "Transparency", "Color" }) do
			if property == "Color" then
				if object:GetAttribute("BaseStrokeColor") == nil then object:SetAttribute("BaseStrokeColor", object.Color) end
			else
				setDesignAttribute(object, property)
			end
		end
	end
	if object:IsA("UIScale") then setDesignAttribute(object, "Scale") end
end

local function snapshotDesign(root: Instance)
	snapshotObjectDesign(root)
	for _, descendant in ipairs(root:GetDescendants()) do snapshotObjectDesign(descendant) end
end

local function appendTransparency(values: {RestoreValue}, object: Instance, property: string)
	local value = designValue(object, property)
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

local function fadeToTransparency(owner: Instance, values: {RestoreValue}, transparency: number, info: TweenInfo)
	local grouped: {[Instance]: {[string]: any}} = {}
	for _, value in ipairs(values) do
		local goals = grouped[value.Object]
		if not goals then
			goals = {}
			grouped[value.Object] = goals
		end
		goals[value.Property] = transparency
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
		BasePosition = designValue(frame, "Position") or frame.Position,
		BaseScale = designValue(scale, "Scale") or scale.Scale,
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

function UIAnimator.SnapshotDesign(root: Instance)
	if root then snapshotDesign(root) end
end

function UIAnimator.RestoreDesign(root: Instance)
	if not root then return end
	snapshotDesign(root)
	local objects: {Instance} = { root }
	for _, descendant in ipairs(root:GetDescendants()) do table.insert(objects, descendant) end
	for _, object in ipairs(objects) do
		for property, attribute in pairs(BASE_ATTRIBUTES) do
			local value = object:GetAttribute(attribute)
			if value ~= nil then setProperty(object, property, value) end
		end
		local strokeColor = object:GetAttribute("BaseStrokeColor")
		if strokeColor ~= nil and object:IsA("UIStroke") then object.Color = strokeColor end
	end
end

function UIAnimator.SetHidden(root: GuiObject, hidden: boolean)
	if not root or not root.Parent then return end
	snapshotDesign(root)
	local values = captureFadeValues(root)
	if hidden then
		setFade(values, UI_VALUES.One)
	else
		restoreFade(values)
	end
end

function UIAnimator.Cancel(object: Instance)
	if not object then return end
	cancelTweens(object)
end

function UIAnimator.Init(screenGui: ScreenGui, config: any)
	assert(type(config) == "table" and type(config.UI) == "table", "UIAnimator.Init requires the shared Config module")
	Config = config
	UI_VALUES = config.UI.Values
	snapshotDesign(screenGui)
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
		local scale = getOrCreateScale(frame, "AnimScale")
		local screenState = screenStateFor(frame)
		screenState.BasePosition = designValue(frame, "Position") or frame.Position
		screenState.BaseScale = designValue(scale, "Scale") or scale.Scale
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

function UIAnimator.IsOpen(frame: GuiObject): boolean
	local state = screenStates[frame]
	return frame ~= nil and frame.Parent ~= nil and frame.Visible and state ~= nil and state.Open and not state.Closing
end

function UIAnimator.IsClosing(frame: GuiObject): boolean
	local state = screenStates[frame]
	return state ~= nil and state.Closing
end

local function playScreenSound(frame: GuiObject, opening: boolean)
	if not soundController or type(soundController.Play) ~= "function" then return end
	if frame.Name == "Toast" then
		if opening then soundController.Play("Notify") end
		return
	end
	soundController.Play(if opening then "Open" else "Close")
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
	playScreenSound(frame, true)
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
	playScreenSound(frame, false)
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
	return button.Active == false or button.Interactable == false or button:GetAttribute("Disabled") == true
end

local function logGuiHit(inputObject: InputObject?)
	if not Config or Config.Debug.GuiHit ~= true then return end
	local position = if inputObject and typeof(inputObject.Position) == "Vector3"
		then Vector2.new(inputObject.Position.X, inputObject.Position.Y)
		else UserInputService:GetMouseLocation()
	local player = Players.LocalPlayer
	local playerGui = player and player:FindFirstChildOfClass("PlayerGui")
	if not playerGui then return end
	local stack = playerGui:GetGuiObjectsAtPosition(math.floor(position.X), math.floor(position.Y))
	print(string.format("%s: GuiHit at %.0f,%.0f (%d objects)", Config.Game.DisplayName, position.X, position.Y, #stack))
	for index = 1, math.min(5, #stack) do
		local object = stack[index]
		print(string.format("  %d %s Active=%s Visible=%s ZIndex=%d", index, object:GetFullName(), tostring(object.Active), tostring(object.Visible), object.ZIndex))
	end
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
	-- Preserve designer-authored colors and transparency; button state changes are scale-only.
	if disabled then binding.Scale.Scale = binding.BaseScale end
end

local function updateButton(binding: ButtonBinding)
	if buttonIsDisabled(binding.Button) then
		binding.Hovered = false
		binding.Pressed = false
		applyDisabledVisual(binding, true)
		return
	end
	applyDisabledVisual(binding, false)
	if binding.NoScale then
		binding.Scale.Scale = binding.BaseScale
		return
	end
	if binding.Pressed then
		tweenButtonScale(binding, Config.UI.Press.Scale, Config.UI.Press.Time, Config.UI.Press.Style, Config.UI.Press.Direction)
	elseif binding.Hovered then
		local cfg = Config.UI.Hover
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
	if binding.Scale.Parent then
		binding.Scale.Scale = binding.BaseScale
	end
end

function UIAnimator.BindButton(button: GuiButton)
	if not button or not button:IsA("GuiButton") or not button.Parent or button:GetAttribute("UIAnimatorSkipBind") == true or buttonBindings[button] then
		return
	end
	local scale = getOrCreateScale(button, "ButtonScale")
	local textColor: Color3? = if button:IsA("TextButton") then designValue(button, "TextColor3") else nil
	local textTransparency: number? = if button:IsA("TextButton") then designValue(button, "TextTransparency") else nil
	local imageColor: Color3? = if button:IsA("ImageButton") then designValue(button, "ImageColor3") else nil
	local imageTransparency: number? = if button:IsA("ImageButton") then designValue(button, "ImageTransparency") else nil
	local stroke = button:FindFirstChildWhichIsA("UIStroke", true)
	local binding: ButtonBinding = {
		Button = button,
		Scale = scale,
		BaseScale = designValue(scale, "Scale") or scale.Scale,
		BaseBackgroundColor = designValue(button, "BackgroundColor3") or button.BackgroundColor3,
		BaseBackgroundTransparency = designValue(button, "BackgroundTransparency") or button.BackgroundTransparency,
		BaseTextColor = textColor,
		BaseTextTransparency = textTransparency,
		BaseImageColor = imageColor,
		BaseImageTransparency = imageTransparency,
		Stroke = stroke,
		BaseStrokeThickness = if stroke then designValue(stroke, "Thickness") else nil,
		BaseStrokeTransparency = if stroke then designValue(stroke, "Transparency") else nil,
		Connections = {},
		Hovered = false,
		Pressed = false,
		NoScale = button:GetAttribute("UIAnimatorNoScale") == true,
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
			if soundController and type(soundController.PlayHover) == "function" then
				soundController.PlayHover(button)
			elseif soundController and type(soundController.Play) == "function" then
				soundController.Play("Hover")
			end
		end))
		table.insert(binding.Connections, button.MouseLeave:Connect(function()
			binding.Hovered = false
			binding.Pressed = false
			updateButton(binding)
		end))
	end
	table.insert(binding.Connections, button.Activated:Connect(function(inputObject: InputObject?)
		logGuiHit(inputObject)
		if not soundController then return end
		if buttonIsDisabled(button) then
			if type(soundController.Play) == "function" then soundController.Play("Error") end
		elseif type(soundController.PlayClick) == "function" then
			soundController.PlayClick(button)
		elseif type(soundController.Play) == "function" then
			soundController.Play("Click")
		end
	end))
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
	table.insert(binding.Connections, button:GetPropertyChangedSignal("Interactable"):Connect(function()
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
		if object:IsA("GuiButton") and object:GetAttribute("UIAnimatorSkipBind") ~= true then
			UIAnimator.BindButton(object)
		end
	end
	autoBindConnection = root.DescendantAdded:Connect(function(object)
		snapshotObjectDesign(object)
		if object:IsA("GuiButton") and object:GetAttribute("UIAnimatorSkipBind") ~= true then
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

function UIAnimator.PopSettle(object: Instance)
	if not object or not object:IsA("GuiObject") then return end
	local state = popStates[object]
	if not state then return end
	state.Token += 1
	for _, tween in ipairs(state.Tweens) do tween:Cancel() end
	table.clear(state.Tweens)
	if object.Parent then
		setProperty(state.Scale, "Scale", state.BaseScale)
		setProperty(object, "Position", state.BasePosition)
	end
	popStates[object] = nil
end

function UIAnimator.PopGrow(object: Instance)
	if not object or not object:IsA("GuiObject") or reducedMotion() then return end
	local config = Config.UI.CountdownPop or {}
	if config.Enabled ~= true then return end
	UIAnimator.PopSettle(object)
	local scale = getOrCreateScale(object, "CountPopScale")
	local baseScale = tonumber(scale:GetAttribute("BaseScale")) or scale.Scale
	pcall(function() scale:SetAttribute("BaseScale", baseScale) end)
	local basePosition = object:GetAttribute("BasePosition")
	if typeof(basePosition) ~= "UDim2" then basePosition = object.Position; pcall(function() object:SetAttribute("BasePosition", basePosition) end) end
	local state = { Token = 1, Tweens = {}, Scale = scale, BaseScale = baseScale, BasePosition = basePosition }
	popStates[object] = state
	local token = state.Token
	local peak = baseScale * math.max(1, tonumber(config.Scale) or 1.5)
	local growTime = math.max(0, tonumber(config.GrowTime) or 0.15)
	local style = Enum.EasingStyle[tostring(config.GrowEasing or "Quad")] or Enum.EasingStyle.Quad
	local centerOffset = (object.AnchorPoint - Vector2.new(0.5, 0.5)) * object.AbsoluteSize * (peak - baseScale)
	local growPosition = UDim2.new(basePosition.X.Scale, basePosition.X.Offset - centerOffset.X, basePosition.Y.Scale, basePosition.Y.Offset - centerOffset.Y)
	local tween = TweenService:Create(scale, tweenInfo(growTime, style, Enum.EasingDirection.Out), { Scale = peak })
	local posTween = TweenService:Create(object, tweenInfo(growTime, style, Enum.EasingDirection.Out), { Position = growPosition })
	table.insert(state.Tweens, tween); table.insert(state.Tweens, posTween)
	tween.Completed:Once(function(playback)
		if playback ~= Enum.PlaybackState.Completed or popStates[object] ~= state or state.Token ~= token or not object.Parent then return end
		local settleStyle = Enum.EasingStyle[tostring(config.SettleEasing or "Back")] or Enum.EasingStyle.Back
		local settleTime = math.max(0, tonumber(config.SettleTime) or 0.25)
		local settle = TweenService:Create(scale, tweenInfo(settleTime, settleStyle, Enum.EasingDirection.Out), { Scale = baseScale })
		local settlePosition = TweenService:Create(object, tweenInfo(settleTime, settleStyle, Enum.EasingDirection.Out), { Position = basePosition })
		table.insert(state.Tweens, settle); table.insert(state.Tweens, settlePosition)
		settle.Completed:Once(function()
			if popStates[object] == state and state.Token == token then popStates[object] = nil end
		end)
		settle:Play(); settlePosition:Play()
	end)
	tween:Play(); posTween:Play()
end

function UIAnimator.PopNumber(object: Instance, numberValue: number?)
	if not object or not object:IsA("GuiObject") or reducedMotion() then return end
	local config = Config.UI.CountdownPop or {}
	if config.Enabled ~= true then return end
	UIAnimator.PopGrow(object)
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
	local baseScale = designValue(scale, "Scale") or scale.Scale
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
	local baseScale = designValue(scale, "Scale") or scale.Scale
	cancelTweens(object)
	local token = tokenState.Token
	task.delay(math.max(UI_VALUES.Zero, delaySeconds or UI_VALUES.Zero), function()
		if tokenState.Token ~= token or not object.Parent then return end
		scale.Scale = UI_VALUES.Zero
		tweenObject(object, scale, tweenInfo(cfg.Time, cfg.Style, cfg.Direction), { Scale = baseScale })
	end)
end

local function scaleSnapshotFor(object: GuiObject): any
	local existing = scaleSnapshots[object]
	if existing then return existing end
	local scale = getOrCreateScale(object, "FocusScale")
	local fadeValues = captureFadeValues(object)
	local buttonValues = {}
	local buttons: {Instance} = { object }
	for _, descendant in ipairs(object:GetDescendants()) do table.insert(buttons, descendant) end
	for _, candidate in ipairs(buttons) do
		if candidate:IsA("GuiButton") then
			table.insert(buttonValues, {
				Button = candidate,
				Active = candidate.Active,
				AutoButtonColor = candidate.AutoButtonColor,
			})
			rememberValue(object, candidate, "Active")
			rememberValue(object, candidate, "AutoButtonColor")
		end
	end
	rememberValue(object, scale, "Scale")
	rememberFadeValues(object, fadeValues)
	local snapshot = {
		Scale = scale,
		BaseScale = designValue(scale, "Scale") or scale.Scale,
		FadeValues = fadeValues,
		Buttons = buttonValues,
	}
	scaleSnapshots[object] = snapshot
	return snapshot
end

local function setScaleButtons(snapshot: any, enabled: boolean)
	for _, entry in ipairs(snapshot.Buttons) do
		local button = entry.Button
		if button.Parent then
			button.Active = if enabled then entry.Active else false
			button.AutoButtonColor = if enabled then entry.AutoButtonColor else false
		end
	end
end

local function animateScaleBatch(objects: {Instance}, opts: {[string]: any}?, isOut: boolean, onDone: (() -> ())?)
	local reduced = reducedMotion()
	local instant = Config.UI.Enabled ~= true
	local cfg = Config.UI.Focus
	local duration = if opts and type(opts.Time) == "number" then opts.Time else cfg.GridHideTime
	if reduced then duration = Config.UI.ReducedMotionTime end
	local step = if reduced then 0 elseif opts and type(opts.Step) == "number" then opts.Step else cfg.GridStep
	local maximum = if opts and type(opts.Max) == "number" then opts.Max else Config.UI.Stagger.Max
	local shouldScale = not reduced and (not opts or opts.Scale ~= false)
	local targetTransparency = if opts and type(opts.Transparency) == "number" then opts.Transparency else UI_VALUES.One
	local validObjects: {GuiObject} = {}
	for _, candidate in ipairs(objects) do
		if candidate:IsA("GuiObject") and candidate.Parent then
			table.insert(validObjects, candidate)
		end
	end
	if #validObjects == 0 then
		if onDone then onDone() end
		return
	end
	local completed = 0
	local function finishOne()
		completed += 1
		if completed == #validObjects and onDone then onDone() end
	end
	for index, object in ipairs(validObjects) do
		if not isOut and opts and opts.Reset == true then
			local resetSnapshot = scaleSnapshotFor(object)
			cancelTweens(object)
			scaleSnapshots[object] = resetSnapshot
			resetSnapshot.Scale.Scale = UI_VALUES.Zero
			setFade(resetSnapshot.FadeValues, UI_VALUES.One)
		end
		local snapshot = scaleSnapshotFor(object)
		local state = getObjectState(object)
		cancelTweens(object)
		local token = state.Token
		local delaySeconds = math.min((index - 1) * step, maximum)
		local function begin()
			if state.Token ~= token or not object.Parent then return end
			if not isOut then object.Visible = true end
			if instant or duration <= 0 then
				if isOut then
					if shouldScale then snapshot.Scale.Scale = 0 end
					for _, value in ipairs(snapshot.FadeValues) do setProperty(value.Object, value.Property, targetTransparency) end
					setScaleButtons(snapshot, false)
				else
				snapshot.Scale.Scale = snapshot.BaseScale
				restoreFade(snapshot.FadeValues)
				setScaleButtons(snapshot, true)
				scaleSnapshots[object] = nil
			end
				finishOne()
				return
			end
			local info = tweenInfo(duration, Config.UI.CardTween.Style, Config.UI.CardTween.Direction)
			if isOut then
				if shouldScale then tweenObject(object, snapshot.Scale, info, { Scale = 0 }) end
				fadeToTransparency(object, snapshot.FadeValues, targetTransparency, info)
				setScaleButtons(snapshot, false)
			else
				if shouldScale then
					tweenObject(object, snapshot.Scale, info, { Scale = snapshot.BaseScale })
				else
					snapshot.Scale.Scale = snapshot.BaseScale
				end
				fadeTweens(object, snapshot.FadeValues, UI_VALUES.Zero, info)
			end
			task.delay(duration, function()
				if state.Token ~= token or not object.Parent then return end
				if not isOut then
					setScaleButtons(snapshot, true)
					scaleSnapshots[object] = nil
				end
				finishOne()
			end)
		end
		if delaySeconds == 0 then
			begin()
		else
			task.delay(delaySeconds, begin)
		end
	end
end

function UIAnimator.FlyTo(object: Instance, target: {[string]: any}, duration: number?, onDone: (() -> ())?)
	if not object or not object:IsA("GuiObject") or not object.Parent or type(target) ~= "table" then
		if onDone then onDone() end
		return
	end
	local goals: {[string]: any} = {}
	if typeof(target.Position) == "UDim2" then goals.Position = target.Position end
	if typeof(target.Size) == "UDim2" then goals.Size = target.Size end
	if typeof(target.AnchorPoint) == "Vector2" then goals.AnchorPoint = target.AnchorPoint end
	local state = getObjectState(object)
	cancelTweens(object)
	local token = state.Token
	rememberValue(object, object, "Position")
	rememberValue(object, object, "Size")
	rememberValue(object, object, "AnchorPoint")
	object.Visible = true
	local function finish()
		if state.Token == token and object.Parent and onDone then onDone() end
	end
	if Config.UI.Enabled ~= true then
		for property, value in pairs(goals) do setProperty(object, property, value) end
		if onDone then onDone() end
		return
	end
	if reducedMotion() then
		local values = captureFadeValues(object)
		rememberFadeValues(object, values)
		setFade(values, UI_VALUES.One)
		for property, value in pairs(goals) do setProperty(object, property, value) end
		local actualDuration = Config.UI.ReducedMotionTime
		if #values == 0 or actualDuration <= 0 then
			restoreFade(values)
			finish()
			return
		end
		local info = tweenInfo(actualDuration, Config.UI.Reduced.Style, Config.UI.Reduced.OpenDirection)
		fadeTweens(object, values, UI_VALUES.Zero, info)
		task.delay(actualDuration, finish)
		return
	end
	if next(goals) == nil then
		if onDone then onDone() end
		return
	end
	local info = tweenInfo(duration or Config.UI.Focus.Time, Config.UI.PopIn.Style, Config.UI.PopIn.Direction)
	local tween = tweenObject(object, object, info, goals)
	tween.Completed:Once(function(playbackState)
		if playbackState == Enum.PlaybackState.Completed then finish() end
	end)
end

function UIAnimator.ScaleOut(objects: {Instance}, opts: {[string]: any}?, onDone: (() -> ())?)
	animateScaleBatch(objects, opts, true, onDone)
end

function UIAnimator.ScaleIn(objects: {Instance}, opts: {[string]: any}?, onDone: (() -> ())?)
	animateScaleBatch(objects, opts, false, onDone)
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
	local base = designValue(object, "Position") or state.BasePosition or object.Position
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
	snapshotObjectDesign(label)
	local textLabel = label :: TextLabel
	local format = formatter or function(value: number): string return tostring(math.floor(value)) end
	local ownerState = getObjectState(label)
	rememberValue(label, label, "Text")
	rememberValue(label, label, "TextColor3")
	rememberValue(label, label, "TextStrokeColor3")
	rememberValue(label, label, "TextTransparency")
	rememberValue(label, label, "TextStrokeTransparency")
	if Config.UI.Enabled ~= true or Config.UI.ReducedMotion == true then
		cancelTweens(label)
		label.TextTransparency = designValue(label, "TextTransparency") or label.TextTransparency
		label.TextColor3 = designValue(label, "TextColor3") or label.TextColor3
		label.TextStrokeColor3 = designValue(label, "TextStrokeColor3") or label.TextStrokeColor3
		label.TextStrokeTransparency = designValue(label, "TextStrokeTransparency") or label.TextStrokeTransparency
		textLabel.Text = format(targetValue)
		return
	end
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
	snapshotObjectDesign(label)
	local textLabel = label :: TextLabel
	local ownerState = getObjectState(label)
	rememberValue(label, label, "Text")
	rememberValue(label, label, "TextTransparency")
	rememberValue(label, label, "TextColor3")
	rememberValue(label, label, "TextStrokeColor3")
	rememberValue(label, label, "TextStrokeTransparency")
	local originalTransparency = designValue(label, "TextTransparency") or label.TextTransparency
	if Config.UI.Enabled ~= true then
		cancelTweens(label)
		label.TextTransparency = originalTransparency
		label.TextColor3 = designValue(label, "TextColor3") or label.TextColor3
		label.TextStrokeColor3 = designValue(label, "TextStrokeColor3") or label.TextStrokeColor3
		label.TextStrokeTransparency = designValue(label, "TextStrokeTransparency") or label.TextStrokeTransparency
		textLabel.Text = newText
		return
	end
	cancelTweens(label)
	label.TextTransparency = originalTransparency
	local token = ownerState.Token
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
	if object:IsA("GuiObject") then UIAnimator.PopSettle(object) end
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
		local basePosition = designValue(object, "Position") or state.BasePosition
		if basePosition and object:IsA("GuiObject") and object.Parent then
			object.Position = basePosition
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
	if object.Parent then UIAnimator.RestoreDesign(object) end
	if object:IsA("GuiObject") then scaleSnapshots[object] = nil end
end

function UIAnimator.ClearAll()
	for object in pairs(popStates) do UIAnimator.PopSettle(object) end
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
