# Task 15: UI animation core — complete paste-ready scripts

## Scripts delivered

- Config — `ReplicatedStorage.Shared.Config`
- UIAnimator — `StarterPlayer.StarterPlayerScripts.Controllers.UIAnimator` (new ModuleScript)
- UIController — `StarterPlayer.StarterPlayerScripts.Controllers.UIController`
- ClientMain — `StarterPlayer.StarterPlayerScripts.ClientMain` (LocalScript)
- CardView — `StarterPlayer.StarterPlayerScripts.Controllers.CardView`
- SoundController — `StarterPlayer.StarterPlayerScripts.Controllers.SoundController`

Replace the contents of each listed existing script; create only the new `UIAnimator` ModuleScript. Every script body below is complete, with no pasted script-name/type/location boilerplate.

## Wiring notes

- The configured screen keys are exactly `PadHUD`, `BotSetup`, `MatchHUD`, `RoundScreen`, `RulePanel`, `RevealScreen`, `PodiumScreen`, `Toast`, and `SkipPracticeButton`. Match the existing GUI hierarchy; `MatchHUD` contains the round/rule/reveal screens, and `Toast` must remain available as an overlay.
- `UIAnimator.Init(gui)` runs first and normalizes configured screen anchors while preserving visual positions. It creates/reuses `AnimScale` on those screen objects and hides them initially; original fade properties are captured and restored after transitions.
- Exact controller-to-animator API calls: `ClientMain` calls `UIAnimator.Init`, `UIAnimator.SetSoundController`, and `UIAnimator.AutoBind`; `UIController` calls `Open`, `Close`, and `ClearAll`; `CardView` calls `BindButton`, `Pulse`, and `Clear`. `SoundController` does not call UIAnimator. Other UI controllers use UIController/CardView APIs and do not call UIAnimator directly.
- `ClientMain` calls `UIAnimator.AutoBind(gui)` exactly once before UIController and the remaining UI controllers initialize. `AutoBind` creates/reuses `ButtonScale`, binds existing buttons, and binds cloned descendants as they are added.
- `UIController` uses `Open` / `Close` for state and toast transitions. `HideAll(true)` is instant; MatchEnded calls `ClearAll()` then instant hide.
- `CardView` hover/press/selection and raised ZIndex do not tween Position or Size, so grid layout remains authoritative. `StateOverlay` should start hidden; `SelectedStroke` should be a `UIStroke`.
- Additional public UIAnimator effects are `PopIn`, `Stagger`, `Shake`, `CountUp`, and `FadeText`; `Clear` and `ClearAll` cancel and restore animation state. Keep `Shake` targets outside UIListLayout/UIGridLayout/UIPageLayout containers.
- Put a `ToastLabel` inside `Toast` for notification text. Put `SkipPracticeButton` under `RevealScreen`; RevealUI owns practice visibility and remote behavior, while UIController/Animator provides its configured Pop transition.
- Configure usable asset IDs in `Config.Sounds.Hover`, `Open`, and `Close` if desired. Empty strings are ignored. Hover is throttled by `Config.UI.HoverSoundThrottle` (0.05 seconds), and an existing hover sound is stopped before another plays.
- All animation tuning, colors, reduced-motion values, and sound throttling are in Config. `Config.UI.ReducedMotion = true` uses reduced/fade-only screen transitions and brightness-only button feedback; `Config.UI.Enabled = false` makes screen open/close and card interactions immediate.

## Studio configuration needs

- Ensure the existing `GuessTheRuleGui` hierarchy contains all nine configured names above, with `SkipPracticeButton` as a `GuiButton`. Preserve the placement used by the project; no hierarchy rewrite is assumed.
- Ensure `Templates.CardTemplate` is a `GuiObject` with any existing card text/icon/button descendants. Add or retain optional `SelectedStroke` (`UIStroke`) and `StateOverlay` (`Frame`) descendants if those visual effects are wanted.
- Keep sound IDs blank unless valid, approved audio assets are configured. No remotes or payloads are changed.


## Config — `ReplicatedStorage.Shared.Config`

```lua
--!strict

local Config: {[string]: any} = {}

Config.Game = {
	DisplayName = "Guess The Rule",
	TotalRounds = 7,
	GridSize = 30,
	GreenCount = 4,
	RedCount = 3,
	RuleOptionCount = 4,
	MinValidGridCount = 9,
	MaxValidGridCount = 13,
	MinObscurity3GridCount = 3,
	RuleSupply = {
		MinValidCards = 18,
		MinInvalidCards = 20,
		MinObscurity1ValidCards = 4,
		MinObscurity2ValidCards = 3,
		MinObscurity3ValidCards = 3,
		HardMinObscurity3ValidCards = 2,
	},
}

Config.Timing = {
	RoundIntro = 4,
	PickTime = 20,
	RuleTime = 12,
	RevealTime = 9,
	PodiumTime = 20,
	PracticePickBonus = 10,
	ArenaRetryInterval = 2,
	ArenaAcquireTimeout = 20,
}

Config.UI = {
	Enabled = true,
	ReducedMotion = false,
	Open = {
		Time = 0.28,
		Style = Enum.EasingStyle.Back,
		Direction = Enum.EasingDirection.Out,
		FromScale = 0.85,
	},
	Close = {
		Time = 0.18,
		Style = Enum.EasingStyle.Quad,
		Direction = Enum.EasingDirection.In,
		ToScale = 0.9,
	},
	ReducedMotionTime = 0.12,
	Values = {
		Zero = 0,
		One = 1,
		Half = 0.5,
		Positive = 1,
		Negative = -1,
		White = Color3.new(1, 1, 1),
		Black = Color3.new(0, 0, 0),
		CenterAnchor = Vector2.new(0.5, 0.5),
	},
	Reduced = {
		Style = Enum.EasingStyle.Quad,
		OpenDirection = Enum.EasingDirection.Out,
		CloseDirection = Enum.EasingDirection.In,
	},
	Hover = {
		Scale = 1.06,
		Time = 0.12,
		Brighten = 0.12,
		StrokeBoost = 1,
		Style = Enum.EasingStyle.Quad,
		Direction = Enum.EasingDirection.Out,
	},
	Press = {
		Scale = 0.94,
		Time = 0.07,
		Brighten = 0.08,
		Style = Enum.EasingStyle.Quad,
		Direction = Enum.EasingDirection.Out,
	},
	Release = {
		Time = 0.18,
		Style = Enum.EasingStyle.Back,
		Direction = Enum.EasingDirection.Out,
	},
	Disabled = {
		Brightness = 0.45,
		Transparency = 0.25,
	},
	Stagger = {
		Step = 0.04,
		Max = 0.6,
		MobileStep = 0.025,
	},
	Slide = {
		Offset = 0.06,
	},
	Pulse = {
		Scale = 1.08,
		Time = 0.16,
		Style = Enum.EasingStyle.Back,
		Direction = Enum.EasingDirection.Out,
		SettleStyle = Enum.EasingStyle.Quad,
		SettleDirection = Enum.EasingDirection.Out,
	},
	PopIn = {
		Time = 0.28,
		Style = Enum.EasingStyle.Back,
		Direction = Enum.EasingDirection.Out,
	},
	Shake = {
		Offset = 8,
		Time = 0.28,
		Oscillations = 4,
		Style = Enum.EasingStyle.Quad,
		Direction = Enum.EasingDirection.Out,
	},
	CountUp = {
		Time = 0.45,
		Style = Enum.EasingStyle.Quad,
		Direction = Enum.EasingDirection.Out,
	},
	FadeText = {
		Time = 0.12,
		Style = Enum.EasingStyle.Quad,
		Direction = Enum.EasingDirection.Out,
	},
	CardTween = {
		Time = 0.18,
		Style = Enum.EasingStyle.Quad,
		Direction = Enum.EasingDirection.Out,
		FlashStyle = Enum.EasingStyle.Quad,
		FlashDirection = Enum.EasingDirection.Out,
	},
	Toast = {
		Duration = 3,
	},
	HoverSoundThrottle = 0.05,
	Card = {
		NormalColor = Color3.fromRGB(38, 48, 68),
		ValidColor = Color3.fromRGB(38, 112, 76),
		InvalidColor = Color3.fromRGB(128, 55, 60),
		LockedColor = Color3.fromRGB(56, 89, 150),
		DimColor = Color3.fromRGB(34, 37, 45),
		LockedFlashColor = Color3.fromRGB(255, 224, 110),
		SelectedStrokeColor = Color3.fromRGB(255, 224, 110),
		DefaultStrokeColor = Color3.fromRGB(180, 190, 210),
		HoverScale = 1.08,
		PressScale = 0.94,
		HoverZIndexBoost = 1,
		SelectedStrokeTransparency = 0,
		SelectedStrokeThickness = 3,
		NormalStrokeThickness = 1,
		StateOverlayTransparency = 0.35,
		DimTransparency = 0.5,
		FlashTime = 0.12,
	},
	Screens = {
		PadHUD = "Pop",
		BotSetup = "Pop",
		MatchHUD = "SlideDown",
		RoundScreen = "Fade",
		RulePanel = "Pop",
		RevealScreen = "Pop",
		PodiumScreen = "Pop",
		Toast = "SlideDown",
		SkipPracticeButton = "Pop",
	},
}

Config.Podium = {
	RiseTime = 0.5,
	RiseStagger = 0.25,
	RiseOffset = 72,
	ConfettiCount = 24,
	ConfettiDuration = 2.5,
	ConfettiHorizontalSpread = 240,
	ConfettiVerticalTravel = 180,
	ConfettiRotation = 360,
	CountdownRefreshInterval = 0.1,
	LocalHighlightColor = Color3.fromRGB(255, 215, 0),
	LocalHighlightBackgroundColor = Color3.fromRGB(59, 54, 38),
	DefaultStrokeColor = Color3.fromRGB(100, 110, 130),
}

Config.Network = {
	RemoteRateLimit = 0.1,
}

Config.Scoring = {
	Valid = 10,
	Uncommon = 10,
	Rare = 30,
	Legendary = 50,
	Rule = 40,
	MaxRound = 100,
}

Config.Game.MaxScore = Config.Game.TotalRounds * (
	Config.Scoring.Valid + Config.Scoring.Legendary + Config.Scoring.Rule
)

Config.Rarity = {
	Common = "COMMON",
	Uncommon = "UNCOMMON",
	Rare = "RARE",
	Legendary = "LEGENDARY",
	None = "NONE",
	ByObscurity = { "COMMON", "UNCOMMON", "RARE" },
	MinLegendaryPerRound = 1,
	MaxLegendaryPerRound = 2,
}

Config.Pads = {
	PvP = {
		Min = 4,
		Max = 8,
		Countdown = 15,
		FullCountdown = 15,
		ShortenWhenFull = false,
		PollRate = 0.25,
		PlayAgainPad = "PvPPad_1",
		ReturnSpreadSpacing = 3,
		ReturnCharacterFootprint = 2,
	},
	Bots = {
		DisplayStart = 3,
		DisplayMax = 4,
		Countdown = 5,
	},
}

Config.Debug = {
	Pads = false,
}

--[[
Absolute pillar-height math:
0 points = 4 studs.
100 points = 4 + 100 * (26 / 700) ≈ 7.714 studs.
700 points = 4 + 700 * (26 / 700) = 30 studs.
]]
Config.Pillars = {
	BaseHeight = 4,
	MaxHeight = 30,
	MaxScore = Config.Game.MaxScore,
	StudsPerPoint = (30 - 4) / Config.Game.MaxScore,
	GrowTime = 1.6,
	HighlightDuration = 2,
	WinnerColor = Color3.fromRGB(255, 215, 0),
	LeftNameTagColor = Color3.fromRGB(145, 145, 145),
}

Config.Bots = {
	MinBots = 4,
	MaxBots = 7,
	DefaultBots = 4,
	Names = {
		"Avery", "Bailey", "Casey", "Dakota", "Emerson", "Finley",
		"Gray", "Harper", "Indigo", "Jordan", "Kai", "Logan",
		"Morgan", "Nova", "Oakley", "Parker", "Quinn", "Riley",
		"Sawyer", "Taylor", "Uma", "Val", "Winter", "Xander",
		"Yael", "Zion", "Alex", "Blake", "Cameron", "Drew",
	},
	UserIds = {},
	PickDelay = { 3, 14 },
	RuleDelay = { 2, 8 },
	ValidAccuracy = { 0.55, 0.85 },
	RuleAccuracy = { 0.45, 0.8 },
	ObscurityLove = { 0, 0.35 },
}

Config.Sounds = {
	Click = "",
	Hover = "",
	Open = "",
	Close = "",
	Lock = "",
	Tick = "",
	Correct = "",
	Wrong = "",
	Legendary = "",
	Win = "",
	Reveal = "",
}

Config.RemoteFolderName = "RemoteFolder"

Config.RemoteList = {
	"PadStatus",
	"BotSetup",
	"MatchStarted",
	"RoundStart",
	"CardLockAck",
	"RuleOptions",
	"RuleLockAck",
	"PickProgress",
	"RoundReveal",
	"ScoreUpdate",
	"PodiumShow",
	"MatchEnded",
	"Notify",
	"StartBotMatch",
	"LeavePad",
	"LockCard",
	"SubmitRule",
	"PlayAgainChoice",
	"SkipPractice",
}

return Config

```

## UIAnimator — `StarterPlayer.StarterPlayerScripts.Controllers.UIAnimator`

```luau
--!strict

local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UI_VALUES = Config.UI.Values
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

function UIAnimator.Init(screenGui: ScreenGui)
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
	local peak = baseScale * cfg.Scale
	local grow = TweenService:Create(scale, tweenInfo(cfg.Time * UI_VALUES.Half, cfg.Style, cfg.Direction), { Scale = peak })
	table.insert(state.Tweens, grow)
	grow.Completed:Once(function(playbackState)
		local index = table.find(state.Tweens, grow)
		if index then table.remove(state.Tweens, index) end
		if playbackState ~= Enum.PlaybackState.Completed or state.Token ~= token or not object.Parent then return end
		local settle = TweenService:Create(scale, tweenInfo(cfg.Time * UI_VALUES.Half, cfg.SettleStyle, cfg.SettleDirection), { Scale = baseScale })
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
	for index, object in ipairs(objects) do
		UIAnimator.PopIn(object, math.min((index - 1) * step, maximum))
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

```

## UIController — `StarterPlayer.StarterPlayerScripts.Controllers.UIController`

```luau
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))

local UIController = {}

local gui: ScreenGui? = nil
local soundController: any = nil
local uiAnimator: any = nil
local screenState = "Lobby"
local timerToken = 0
local toastToken = 0
local localParticipantId: string? = nil

local stateFrames: {[string]: {string}} = {
	Lobby = {},
	Pad = { "PadHUD" },
	BotSetup = { "BotSetup" },
	Intro = { "MatchHUD", "RoundScreen" },
	Pick = { "MatchHUD", "RoundScreen" },
	Rule = { "MatchHUD", "RulePanel" },
	Reveal = { "MatchHUD", "RevealScreen" },
	Podium = { "PodiumScreen" },
}

local function findNamed(root: Instance?, names: {string}): Instance?
	if not root then return nil end
	for _, name in ipairs(names) do
		local found = root:FindFirstChild(name, true)
		if found then return found end
	end
	return nil
end

local function findFrame(name: string): GuiObject?
	local object = gui and gui:FindFirstChild(name, true)
	if object and object:IsA("GuiObject") then return object end
	return nil
end

local function setText(names: {string}, text: string)
	local object = findNamed(gui, names)
	if object and (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then
		object.Text = text
	end
end

local function playSound(name: string)
	if soundController and type(soundController.Play) == "function" then
		soundController.Play(name)
	end
end

local function configuredScreenNames(): {string}
	local result: {string} = {}
	for name in pairs(Config.UI.Screens) do
		table.insert(result, name)
	end
	table.sort(result)
	return result
end

local function stateTargetSet(names: {string}): {[string]: boolean}
	local result: {[string]: boolean} = {}
	for _, name in ipairs(names) do result[name] = true end
	return result
end

function UIController.SetState(name: string, immediate: boolean?): boolean
	if not gui then return false end
	local targetNames = stateFrames[name]
	if not targetNames then
		warn(string.format("%s: unknown UI state %s", Config.Game.DisplayName, name))
		return false
	end

	local target = stateTargetSet(targetNames)
	local hasOpen = false
	local hasClose = false
	gui.Enabled = true
	for _, screenName in ipairs(configuredScreenNames()) do
		if screenName == "Toast" or screenName == "SkipPracticeButton" then
			continue
		end
		local frame = findFrame(screenName)
		if not frame then continue end
		if target[screenName] then
			if not frame.Visible then hasOpen = true end
			if uiAnimator and type(uiAnimator.Open) == "function" then
				uiAnimator.Open(frame)
			else
				frame.Visible = true
			end
		else
			if frame.Visible then hasClose = true end
			if uiAnimator and type(uiAnimator.Close) == "function" then
				uiAnimator.Close(frame, immediate == true)
			else
				frame.Visible = false
			end
		end
	end

	local skipButton = findFrame("SkipPracticeButton")
	if skipButton and name ~= "Reveal" then
		if uiAnimator and type(uiAnimator.Close) == "function" then
			uiAnimator.Close(skipButton, immediate == true)
		else
			skipButton.Visible = false
		end
	end
	screenState = name
	if hasOpen then playSound("Open") end
	if hasClose then playSound("Close") end
	return true
end

function UIController.HideAll(immediate: boolean?)
	if uiAnimator and type(uiAnimator.Close) == "function" then
		for _, screenName in ipairs(configuredScreenNames()) do
			local frame = findFrame(screenName)
			if frame then uiAnimator.Close(frame, immediate == true) end
		end
	else
		for _, screenName in ipairs(configuredScreenNames()) do
			local frame = findFrame(screenName)
			if frame then frame.Visible = false end
		end
	end
	screenState = "Lobby"
end

function UIController.Hide(name: string)
	if stateFrames[name] then
		if screenState == name then UIController.SetState("Lobby") end
		return
	end
	local frame = findFrame(name)
	if frame then
		local wasVisible = frame.Visible
		if uiAnimator and type(uiAnimator.Close) == "function" then
			uiAnimator.Close(frame)
		else
			frame.Visible = false
		end
		if wasVisible then playSound("Close") end
	end
	if screenState == name then screenState = "Lobby" end
end

function UIController.Show(name: string)
	if not gui then return end
	if stateFrames[name] then
		UIController.SetState(name)
		return
	end
	local frame = findFrame(name)
	if not frame then
		warn(string.format("%s: required UI screen %s was not found", Config.Game.DisplayName, name))
		return
	end
	local wasVisible = frame.Visible
	if name ~= "Toast" and name ~= "SkipPracticeButton" then
		for _, otherName in ipairs(configuredScreenNames()) do
			if otherName ~= name and otherName ~= "Toast" and otherName ~= "SkipPracticeButton" then
				local other = findFrame(otherName)
				if other then
					if uiAnimator and type(uiAnimator.Close) == "function" then uiAnimator.Close(other) else other.Visible = false end
				end
			end
		end
		screenState = name
	end
	gui.Enabled = true
	if uiAnimator and type(uiAnimator.Open) == "function" then
		uiAnimator.Open(frame)
	else
		frame.Visible = true
	end
	if not wasVisible then playSound("Open") end
end

function UIController.StartTimer(endsAt: number)
	timerToken += 1
	local thisToken = timerToken
	local labelNames = { "MatchTimer", "TimerLabel", "CountdownLabel" }
	local label = findNamed(gui, labelNames)
	if label and label:IsA("GuiObject") then label.Visible = true end
	task.spawn(function()
		while thisToken == timerToken do
			local remaining = math.max(0, endsAt - workspace:GetServerTimeNow())
			setText(labelNames, tostring(math.ceil(remaining)))
			if remaining <= 0 then break end
			task.wait(math.min(0.1, remaining))
		end
	end)
end

function UIController.Toast(text: string)
	if type(text) ~= "string" then return end
	toastToken += 1
	local thisToken = toastToken
	local frame = findFrame("Toast")
	if not frame then
		local fallback = findNamed(gui, { "ToastLabel", "ToastText" })
		if fallback and fallback:IsA("GuiObject") then frame = fallback end
	end
	if not frame then
		warn(string.format("%s: Toast screen was not found", Config.Game.DisplayName))
		return
	end
	local textObject = if frame:IsA("TextLabel") or frame:IsA("TextButton") or frame:IsA("TextBox") then frame else findNamed(frame, { "ToastLabel", "ToastText", "MessageLabel" })
	if textObject and (textObject:IsA("TextLabel") or textObject:IsA("TextButton") or textObject:IsA("TextBox")) then
		textObject.Text = text
	end
	local wasVisible = frame.Visible
	if uiAnimator and type(uiAnimator.Open) == "function" then
		uiAnimator.Open(frame)
	else
		frame.Visible = true
	end
	if not wasVisible then playSound("Open") end
	task.delay(Config.UI.Toast.Duration, function()
		if thisToken ~= toastToken or not frame.Parent then return end
		if uiAnimator and type(uiAnimator.Close) == "function" then
			uiAnimator.Close(frame)
		else
			frame.Visible = false
		end
		playSound("Close")
	end)
end

function UIController.SetDependencies(_cardViewModule: any, soundControllerModule: any)
	soundController = soundControllerModule
end

function UIController.SetUIAnimator(animator: any)
	uiAnimator = animator
end

function UIController.Init(screenGui: ScreenGui)
	gui = screenGui
	gui.Enabled = true
	for _, object in ipairs(gui:GetDescendants()) do
		if object:IsA("TextLabel") and object.Name == "BrandLabel" then
			object.Text = Config.Game.DisplayName
		end
	end
	UIController.SetState("Lobby", true)
end

function UIController.OnMatchStarted(payload: {[string]: any})
	if type(payload) ~= "table" then return end
	localParticipantId = if type(payload.you) == "string" then payload.you else nil
	UIController.SetState("Intro")
	setText({ "MatchTitle", "ArenaLabel" }, string.format("%s — %s", Config.Game.DisplayName, tostring(payload.arenaName or "")))
	playSound("Click")
end

function UIController.OnRoundReveal(payload: {[string]: any})
	if type(payload) ~= "table" then return end
	UIController.SetState("Reveal")
	local skipPracticeButton = findFrame("SkipPracticeButton")
	if skipPracticeButton then
		if payload.isPractice == true and uiAnimator and type(uiAnimator.Open) == "function" then
			uiAnimator.Open(skipPracticeButton)
		elseif payload.isPractice ~= true and uiAnimator and type(uiAnimator.Close) == "function" then
			uiAnimator.Close(skipPracticeButton)
		end
	end
	if type(payload.endsAt) == "number" then UIController.StartTimer(payload.endsAt) end
end

function UIController.OnScoreUpdate(payload: {[string]: any})
	if type(payload) ~= "table" or type(payload.standings) ~= "table" then return end
	for _, entry in ipairs(payload.standings) do
		if entry.id == localParticipantId then
			setText({ "TotalScoreLabel", "PlayerTotalScore" }, string.format("Total: %d", tonumber(entry.score) or 0))
			break
		end
	end
end

function UIController.OnPodiumShow(payload: {[string]: any})
	if type(payload) == "table" then UIController.SetState("Podium") end
end

function UIController.OnMatchEnded(_payload: any?)
	timerToken += 1
	toastToken += 1
	localParticipantId = nil
	if uiAnimator and type(uiAnimator.ClearAll) == "function" then uiAnimator.ClearAll() end
	UIController.HideAll(true)
end

function UIController.OnNotify(payload: {[string]: any})
	if type(payload) == "table" and type(payload.text) == "string" then UIController.Toast(payload.text) end
end

return UIController

```

## ClientMain — `StarterPlayer.StarterPlayerScripts.ClientMain`

```lua
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(shared:WaitForChild("Config"))
local Remotes = require(shared:WaitForChild("Remotes"))
local displayName = Config.Game.DisplayName
local controllersFolder = script.Parent:WaitForChild("Controllers")

local function loadController(moduleName: string): any?
	local moduleScript = controllersFolder:FindFirstChild(moduleName)
	if not moduleScript or not moduleScript:IsA("ModuleScript") then
		warn(string.format("%s: missing client controller %s", displayName, moduleName))
		return nil
	end
	local ok, result = pcall(require, moduleScript)
	if not ok then
		warn(string.format("%s: could not load %s: %s", displayName, moduleName, tostring(result)))
		return nil
	end
	if type(result) ~= "table" or type(result.Init) ~= "function" then
		warn(string.format("%s: %s must return a table with Init(gui)", displayName, moduleName))
		return nil
	end
	return result
end

local gui = player:WaitForChild("PlayerGui"):WaitForChild("GuessTheRuleGui", 30)
if not gui or not gui:IsA("ScreenGui") then
	warn(string.format("%s: PlayerGui.GuessTheRuleGui was not found; client startup stopped", displayName))
	return
end

local UIAnimator = loadController("UIAnimator")
local UIController = loadController("UIController")
local CardView = loadController("CardView")
local CameraController = loadController("CameraController")
local SoundController = loadController("SoundController")
local PadUI = loadController("PadUI")
local RoundUI = loadController("RoundUI")
local RevealUI = loadController("RevealUI")
local ScoreboardUI = loadController("ScoreboardUI")
local PodiumUI = loadController("PodiumUI")

local animatorReady = false
if UIAnimator then
	local ok, failure = pcall(UIAnimator.Init, gui)
	if ok then
		animatorReady = true
	else
		warn(string.format("%s: UIAnimator.Init failed: %s", displayName, tostring(failure)))
		UIAnimator = nil
	end
end
if SoundController then
	local ok, failure = pcall(SoundController.Init, gui)
	if not ok then
		warn(string.format("%s: SoundController.Init failed: %s", displayName, tostring(failure)))
		SoundController = nil
	end
end
if UIAnimator and SoundController and type(UIAnimator.SetSoundController) == "function" then
	UIAnimator.SetSoundController(SoundController)
end
if animatorReady and UIAnimator and type(UIAnimator.AutoBind) == "function" then
	UIAnimator.AutoBind(gui)
end

if UIController and UIAnimator and type(UIController.SetUIAnimator) == "function" then
	UIController.SetUIAnimator(UIAnimator)
end
if UIController and SoundController and type(UIController.SetDependencies) == "function" then
	UIController.SetDependencies(CardView, SoundController)
end
if CardView and UIAnimator and type(CardView.SetUIAnimator) == "function" then
	CardView.SetUIAnimator(UIAnimator)
end
if PadUI and UIController and type(PadUI.SetUIController) == "function" then
	PadUI.SetUIController(UIController)
end
if RoundUI and UIController and type(RoundUI.SetDependencies) == "function" then
	RoundUI.SetDependencies(CardView, UIController)
end
if RevealUI and type(RevealUI.SetDependencies) == "function" then
	RevealUI.SetDependencies(UIController, SoundController)
end
if PodiumUI and type(PodiumUI.SetDependencies) == "function" then
	PodiumUI.SetDependencies(UIController, SoundController)
end

local controllers = {
	UIController = UIController,
	CardView = CardView,
	CameraController = CameraController,
	SoundController = SoundController,
	PadUI = PadUI,
	RoundUI = RoundUI,
	RevealUI = RevealUI,
	ScoreboardUI = ScoreboardUI,
	PodiumUI = PodiumUI,
}
local initOrder = {
	"CardView",
	"CameraController",
	"PadUI",
	"RoundUI",
	"RevealUI",
	"ScoreboardUI",
	"PodiumUI",
	"UIController",
}
for _, name in ipairs(initOrder) do
	local controller = controllers[name]
	if controller then
		local ok, failure = pcall(controller.Init, gui)
		if not ok then
			warn(string.format("%s: %s.Init failed: %s", displayName, name, tostring(failure)))
			controllers[name] = nil
		end
	end
end

local remoteNames = {
	"PadStatus",
	"BotSetup",
	"MatchStarted",
	"RoundStart",
	"CardLockAck",
	"RuleOptions",
	"RuleLockAck",
	"PickProgress",
	"RoundReveal",
	"ScoreUpdate",
	"PodiumShow",
	"MatchEnded",
	"Notify",
	"StartBotMatch",
	"LeavePad",
	"LockCard",
	"SubmitRule",
	"PlayAgainChoice",
	"SkipPractice",
}
local remotes: {[string]: RemoteEvent} = {}
for _, remoteName in ipairs(remoteNames) do
	local ok, remote = pcall(Remotes.Get, remoteName)
	if ok and remote then
		remotes[remoteName] = remote
	else
		warn(string.format("%s: remote %s is unavailable: %s", displayName, remoteName, tostring(remote)))
	end
end

for _, name in ipairs({ "PadUI", "RoundUI", "RevealUI", "PodiumUI" }) do
	local controller = controllers[name]
	if controller and type(controller.SetRemotes) == "function" then controller.SetRemotes(remotes) end
end

local function route(remoteName: string, callback: (any) -> ())
	local remote = remotes[remoteName]
	if not remote then return end
	remote.OnClientEvent:Connect(function(payload)
		local ok, failure = pcall(callback, payload)
		if not ok then
			warn(string.format("%s: handling %s failed: %s", displayName, remoteName, tostring(failure)))
		end
	end)
end

if UIController and controllers.UIController then
	route("MatchStarted", function(payload)
		UIController.OnMatchStarted(payload)
		if controllers.RoundUI then controllers.RoundUI.OnMatchStarted(payload) end
		if controllers.PadUI then controllers.PadUI.OnMatchStarted(payload) end
		if controllers.RevealUI then controllers.RevealUI.OnMatchStarted(payload) end
		if controllers.ScoreboardUI then controllers.ScoreboardUI.OnMatchStarted(payload) end
		if controllers.PodiumUI then controllers.PodiumUI.OnMatchStarted(payload) end
		if controllers.CameraController then controllers.CameraController.OnMatchStarted(payload) end
	end)
	route("RoundStart", function(payload)
		if controllers.RoundUI then controllers.RoundUI.OnRoundStart(payload) end
		if controllers.RevealUI then controllers.RevealUI.OnRoundStart(payload) end
	end)
	if controllers.RoundUI then
		route("CardLockAck", controllers.RoundUI.OnCardLockAck)
		route("RuleOptions", controllers.RoundUI.OnRuleOptions)
		route("RuleLockAck", controllers.RoundUI.OnRuleLockAck)
		route("PickProgress", controllers.RoundUI.OnPickProgress)
	end
	route("RoundReveal", function(payload)
		if controllers.RoundUI then controllers.RoundUI.OnRoundReveal(payload) end
		UIController.OnRoundReveal(payload)
		if controllers.RevealUI then controllers.RevealUI.OnRoundReveal(payload) end
	end)
	route("ScoreUpdate", function(payload)
		UIController.OnScoreUpdate(payload)
		if controllers.ScoreboardUI then controllers.ScoreboardUI.OnScoreUpdate(payload) end
	end)
	route("PodiumShow", function(payload)
		UIController.OnPodiumShow(payload)
		if controllers.PodiumUI then controllers.PodiumUI.OnPodiumShow(payload) end
	end)
	route("MatchEnded", function(payload)
		UIController.OnMatchEnded(payload)
		if controllers.RoundUI then controllers.RoundUI.OnMatchEnded(payload) end
		if controllers.PadUI then controllers.PadUI.OnMatchEnded(payload) end
		if controllers.RevealUI then controllers.RevealUI.OnMatchEnded(payload) end
		if controllers.ScoreboardUI then controllers.ScoreboardUI.OnMatchEnded(payload) end
		if controllers.PodiumUI then controllers.PodiumUI.OnMatchEnded(payload) end
		if controllers.CameraController then controllers.CameraController.OnMatchEnded(payload) end
	end)
	route("Notify", UIController.OnNotify)
end

if controllers.PadUI then
	route("PadStatus", controllers.PadUI.OnPadStatus)
	route("BotSetup", controllers.PadUI.OnBotSetup)
end

print(string.format("%s client ready", displayName))

```

## CardView — `StarterPlayer.StarterPlayerScripts.Controllers.CardView`

```luau
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UI_VALUES = Config.UI.Values
local CardView = {}

local template: GuiObject? = nil
local uiAnimator: any = nil
local cardConfig = Config.UI.Card

local function cardTweenInfo(duration: number, flash: boolean?): TweenInfo
	local config = Config.UI.CardTween
	local actualDuration = if Config.UI.Enabled ~= true
		then UI_VALUES.Zero
		elseif Config.UI.ReducedMotion == true
		then Config.UI.ReducedMotionTime
		else duration
	local easingStyle = if Config.UI.ReducedMotion == true and Config.UI.Enabled == true
		then Config.UI.Reduced.Style
		elseif flash
		then config.FlashStyle
		else config.Style
	local easingDirection = if Config.UI.ReducedMotion == true and Config.UI.Enabled == true
		then Config.UI.Reduced.OpenDirection
		elseif flash
		then config.FlashDirection
		else config.Direction
	return TweenInfo.new(actualDuration, easingStyle, easingDirection)
end

local function findDescendant(root: Instance, names: {string}): Instance?
	for _, name in ipairs(names) do
		local found = root:FindFirstChild(name, true)
		if found then return found end
	end
	return nil
end

local function setText(root: Instance, names: {string}, value: string)
	local object = findDescendant(root, names)
	if object and (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then
		object.Text = value
	end
end

local function getOrCreateScale(parent: Instance, name: string): UIScale
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("UIScale") then return existing end
	local scale = Instance.new("UIScale")
	scale.Name = name
	scale.Scale = UI_VALUES.One
	scale.Parent = parent
	return scale
end

function CardView.Init(gui: ScreenGui)
	local templates = gui:FindFirstChild("Templates", true)
	local candidate = if templates then templates:FindFirstChild("CardTemplate") else nil
	if candidate and candidate:IsA("GuiObject") then
		template = candidate
	else
		template = nil
		warn(string.format("%s: GuessTheRuleGui.Templates.CardTemplate is missing or is not a GuiObject", Config.Game.DisplayName))
	end
end

function CardView.SetUIAnimator(animator: any)
	uiAnimator = animator
end

function CardView.Create(cardDTO: {[string]: any}, parent: Instance, options: {[string]: any}?): any
	if not template or not template.Parent then
		warn(string.format("%s: CardView.Create cannot clone CardTemplate", Config.Game.DisplayName))
		return nil
	end
	if type(cardDTO) ~= "table" or type(cardDTO.id) ~= "string" then return nil end

	local card = template:Clone()
	card.Name = "Card_" .. cardDTO.id
	card.Visible = true
	card.Parent = parent
	card:SetAttribute("CardId", cardDTO.id)
	setText(card, { "IconLabel", "CardIcon", "Icon" }, tostring(cardDTO.icon or ""))
	setText(card, { "NameLabel", "CardName", "NameText" }, tostring(cardDTO.name or ""))

	local clickedEvent = Instance.new("BindableEvent")
	local connections: {RBXScriptConnection} = {}
	local activeTweens: {Tween} = {}
	local destroyed = false
	local isHovered = false
	local isPressed = false
	local isSelected = options and options.selected == true or false
	local currentState = "Normal"
	local clickTarget: GuiButton? = nil
	local hoverScale = getOrCreateScale(card, "CardHoverScale")
	local baseHoverScale = hoverScale.Scale
	local baseCardZ = card.ZIndex
	local overlayCandidate = findDescendant(card, { "StateOverlay" })
	local stateOverlay = if overlayCandidate and overlayCandidate:IsA("GuiObject") then overlayCandidate else nil
	local selectedStrokeCandidate = findDescendant(card, { "SelectedStroke" })
	local selectedStroke = if selectedStrokeCandidate and selectedStrokeCandidate:IsA("UIStroke") then selectedStrokeCandidate else nil
	local baseStrokeThickness = if selectedStroke then selectedStroke.Thickness else cardConfig.NormalStrokeThickness
	local baseStrokeTransparency = if selectedStroke then selectedStroke.Transparency else UI_VALUES.One
	local baseStrokeColor = if selectedStroke then selectedStroke.Color else cardConfig.DefaultStrokeColor
	local originalZIndexes: {[GuiObject]: number} = {}
	for _, descendant in ipairs(card:GetDescendants()) do
		if descendant:IsA("GuiObject") then originalZIndexes[descendant] = descendant.ZIndex end
	end

	if card:IsA("GuiButton") then
		clickTarget = card
	else
		local candidate = findDescendant(card, { "CardButton", "ClickButton", "Button" })
		if candidate and candidate:IsA("GuiButton") then
			clickTarget = candidate
		else
			for _, descendant in ipairs(card:GetDescendants()) do
				if descendant:IsA("GuiButton") then
					clickTarget = descendant
					break
				end
			end
		end
	end

	local function addTween(object: Instance, info: TweenInfo, goals: {[string]: any}, completed: (() -> ())?)
		local tween = TweenService:Create(object, info, goals)
		table.insert(activeTweens, tween)
		tween.Completed:Once(function(playbackState)
			local index = table.find(activeTweens, tween)
			if index then table.remove(activeTweens, index) end
			if playbackState == Enum.PlaybackState.Completed and completed then completed() end
		end)
		tween:Play()
		return tween
	end

	local function cancelTweens()
		local tweens = table.clone(activeTweens)
		table.clear(activeTweens)
		for _, tween in ipairs(tweens) do tween:Cancel() end
	end

	local function applyZIndex(raised: boolean)
		card.ZIndex = baseCardZ + if raised then cardConfig.HoverZIndexBoost else UI_VALUES.Zero
		for object, zIndex in pairs(originalZIndexes) do
			if object.Parent then object.ZIndex = zIndex + if raised then cardConfig.HoverZIndexBoost else UI_VALUES.Zero end
		end
	end

	local function animateHover()
		if Config.UI.Enabled ~= true or Config.UI.ReducedMotion == true then
			hoverScale.Scale = baseHoverScale
			return
		end
			local target = if isPressed
				then baseHoverScale * cardConfig.PressScale
				elseif isHovered
				then baseHoverScale * cardConfig.HoverScale
				else baseHoverScale
		addTween(hoverScale, cardTweenInfo(if isPressed then Config.UI.Press.Time else Config.UI.Hover.Time), { Scale = target }, nil)
	end

	local function restoreStroke()
		if not selectedStroke then return end
		selectedStroke.Thickness = if isSelected then cardConfig.SelectedStrokeThickness else baseStrokeThickness
		selectedStroke.Transparency = if isSelected then cardConfig.SelectedStrokeTransparency else baseStrokeTransparency
		selectedStroke.Color = if isSelected then cardConfig.SelectedStrokeColor else baseStrokeColor
	end

	local function setOverlay(color: Color3, transparency: number, visible: boolean)
		if not stateOverlay then return end
		stateOverlay.Visible = visible
		stateOverlay.BackgroundColor3 = color
		stateOverlay.BackgroundTransparency = transparency
	end

	local object: {[string]: any} = {}
	object.Instance = card
	object.Clicked = clickedEvent.Event
	object.CardId = cardDTO.id
	object.SetSelected = function(_self: any, selected: boolean)
		isSelected = selected
		if not selectedStroke then
			selectedStrokeCandidate = findDescendant(card, { "SelectedStroke" })
			selectedStroke = if selectedStrokeCandidate and selectedStrokeCandidate:IsA("UIStroke") then selectedStrokeCandidate else nil
		end
		if selectedStroke then
			cancelTweens()
			hoverScale.Scale = baseHoverScale
			if selected then
				selectedStroke.Transparency = UI_VALUES.One
				selectedStroke.Color = cardConfig.SelectedStrokeColor
				addTween(selectedStroke, cardTweenInfo(Config.UI.CardTween.Time), {
					Transparency = cardConfig.SelectedStrokeTransparency,
					Thickness = cardConfig.SelectedStrokeThickness,
				}, function()
					if uiAnimator and type(uiAnimator.Pulse) == "function" then uiAnimator.Pulse(card) end
				end)
			else
				addTween(selectedStroke, cardTweenInfo(Config.UI.CardTween.Time), {
					Transparency = baseStrokeTransparency,
					Thickness = baseStrokeThickness,
					Color = baseStrokeColor,
				}, nil)
			end
		end
	end
	object.SetState = function(_self: any, state: string)
		cancelTweens()
		hoverScale.Scale = baseHoverScale
		currentState = state
		local colors = {
			Normal = cardConfig.NormalColor,
			Valid = cardConfig.ValidColor,
			Invalid = cardConfig.InvalidColor,
			Locked = cardConfig.LockedColor,
			Dim = cardConfig.DimColor,
		}
		local color = colors[state] or cardConfig.NormalColor
		if state == "Valid" or state == "Invalid" then
			if stateOverlay then
				cancelTweens()
				setOverlay(if state == "Valid" then cardConfig.ValidColor else cardConfig.InvalidColor, UI_VALUES.One, true)
				addTween(stateOverlay, cardTweenInfo(cardConfig.FlashTime, true), {
					BackgroundTransparency = cardConfig.StateOverlayTransparency,
				}, function()
					addTween(stateOverlay, cardTweenInfo(Config.UI.CardTween.Time), {
						BackgroundTransparency = UI_VALUES.One,
					}, function() stateOverlay.Visible = false end)
				end)
			else
				addTween(card, cardTweenInfo(Config.UI.CardTween.Time), { BackgroundColor3 = color }, nil)
			end
		elseif state == "Locked" then
			cancelTweens()
			if stateOverlay then
				setOverlay(cardConfig.LockedFlashColor, UI_VALUES.One, true)
				addTween(stateOverlay, cardTweenInfo(cardConfig.FlashTime, true), {
					BackgroundTransparency = cardConfig.StateOverlayTransparency,
				}, function()
					card.BackgroundColor3 = cardConfig.LockedColor
					addTween(stateOverlay, cardTweenInfo(Config.UI.CardTween.Time), {
						BackgroundTransparency = UI_VALUES.One,
					}, function() stateOverlay.Visible = false end)
				end)
			else
				addTween(card, cardTweenInfo(cardConfig.FlashTime, true), { BackgroundColor3 = cardConfig.LockedFlashColor }, function()
					addTween(card, cardTweenInfo(Config.UI.CardTween.Time), { BackgroundColor3 = cardConfig.LockedColor }, nil)
				end)
			end
		elseif state == "Dim" then
			if stateOverlay then
				cancelTweens()
				setOverlay(cardConfig.DimColor, UI_VALUES.One, true)
				addTween(stateOverlay, cardTweenInfo(Config.UI.CardTween.Time), {
					BackgroundTransparency = cardConfig.DimTransparency,
				}, nil)
			else
				addTween(card, cardTweenInfo(Config.UI.CardTween.Time), { BackgroundColor3 = cardConfig.DimColor }, nil)
			end
		else
			if stateOverlay then stateOverlay.Visible = false end
			addTween(card, cardTweenInfo(Config.UI.CardTween.Time), { BackgroundColor3 = color }, nil)
		end
		if clickTarget then
			local enabled = state == "Normal"
			clickTarget.Active = enabled
			clickTarget.AutoButtonColor = enabled
		end
		restoreStroke()
	end
	object.Destroy = function()
		if destroyed then return end
		destroyed = true
		for _, connection in ipairs(connections) do connection:Disconnect() end
		table.clear(connections)
		cancelTweens()
		if uiAnimator and type(uiAnimator.Clear) == "function" then uiAnimator.Clear(card) end
		clickedEvent:Destroy()
		card:Destroy()
	end

	if clickTarget and uiAnimator and type(uiAnimator.BindButton) == "function" then
		uiAnimator.BindButton(clickTarget)
	end
	if clickTarget and options and options.clickable == false then
		clickTarget.Active = false
		clickTarget.AutoButtonColor = false
	elseif clickTarget then
		table.insert(connections, clickTarget.Activated:Connect(function()
			if not destroyed and currentState == "Normal" then clickedEvent:Fire(cardDTO.id) end
		end))
		if UserInputService.MouseEnabled and not UserInputService.TouchEnabled then
			table.insert(connections, clickTarget.MouseEnter:Connect(function()
				if currentState ~= "Normal" then return end
				isHovered = true
				applyZIndex(true)
				animateHover()
			end))
			table.insert(connections, clickTarget.MouseLeave:Connect(function()
				isHovered = false
				isPressed = false
				applyZIndex(false)
				animateHover()
			end))
		end
		table.insert(connections, clickTarget.MouseButton1Down:Connect(function()
			if currentState ~= "Normal" then return end
			isPressed = true
			animateHover()
		end))
		table.insert(connections, clickTarget.MouseButton1Up:Connect(function()
			isPressed = false
			animateHover()
		end))
	end
	table.insert(connections, card.Destroying:Connect(function()
		if uiAnimator and type(uiAnimator.Clear) == "function" then uiAnimator.Clear(card) end
	end))
	if isSelected then object.SetSelected(object, true) end
	return object
end

return CardView

```

## SoundController — `StarterPlayer.StarterPlayerScripts.Controllers.SoundController`

```luau
--!strict

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local SoundController = {}

local lastHoverPlayedAt = -math.huge
local activeHoverSound: Sound? = nil

local function toSoundId(value: any): string?
	if type(value) ~= "string" or value == "" then return nil end
	if string.find(value, "rbxassetid://", 1, true) then return value end
	if string.match(value, "^%d+$") then return "rbxassetid://" .. value end
	return value
end

function SoundController.Init(_gui: ScreenGui)
	lastHoverPlayedAt = -math.huge
	activeHoverSound = nil
end

function SoundController.Play(soundName: string)
	if type(soundName) ~= "string" then return end
	local sounds = Config.Sounds :: {[string]: any}
	local soundId = toSoundId(sounds[soundName])
	if not soundId then return end
	if soundName == "Hover" then
		local now = os.clock()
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

```
