<!-- Historical Task 16 bundle. The source modules below supersede these code samples; do not paste the stale samples into Studio. -->

# Task 16 — UI animation integration (historical bundle)

> **Superseded code samples:** use the current repository modules instead of copying scripts from this historical bundle. In particular, use `StarterPlayerScripts/Controllers/PadUI.lua` for the stable, number-only pad countdown, `StarterPlayerScripts/Controllers/UIAnimator.lua` for animations that preserve authored UI styling, and `ReplicatedStorage/Shared/Config.lua` for current configuration. The old samples below predate the fixes and can reintroduce the countdown flicker and UI recoloring.

## Delivered scripts

The five requested controllers are included, plus the two required dependencies whose Config and animator behavior were extended:

- `Config`
- `UIAnimator`
- `PadUI`
- `RoundUI`
- `RevealUI`
- `ScoreboardUI`
- `PodiumUI`

Replace each existing module's contents with the matching complete script below. No remotes, event names, payloads, or public controller dependency APIs changed. No `ClientMain` edit is needed; the five modules require the existing sibling `UIAnimator` module.

## Wiring notes

- Direct UIAnimator calls by controller: `PadUI` → `Clear`, `FadeText`, `Pulse`, `Shake`; `RoundUI` → `BindButton`, `Clear`, `Close`, `FadeText`, `Pulse`, `Stagger`; `RevealUI` → `BindButton`, `Clear`, `Close`, `CountUp`, `FadeText`, `Open`, `Pulse`, `Shake`, `Stagger`; `ScoreboardUI` → `Clear`, `Close`, `CountUp`, `FadeText`, `Open`, `Pulse`, `Stagger`; `PodiumUI` → `BindButton`, `Clear`, `FadeText`, `Pulse`, `Stagger`.
- Backward-compatible animator extensions: `UIAnimator.Stagger(objects, opts)` accepts optional `PositionTargets` keyed by `GuiObject`, each with `From` and `To` `UDim2` values, plus optional `PositionDuration`, `PositionStyle`, and `PositionDirection`. It owns/cancels those position tweens. `UIAnimator.Pulse` reads optional per-object attributes `UIAnimatorPulseScale`, `UIAnimatorPulseStyle`, `UIAnimatorPulseDirection`, `UIAnimatorPulseSettleStyle`, and `UIAnimatorPulseSettleDirection`; RevealUI uses these for the configured 1.6 Back/Out badge slam and clears them immediately afterward. Existing callers and method names remain compatible. The modules using these additions are `RoundUI`, `RevealUI`, `ScoreboardUI`, `PodiumUI`, and `UIAnimator` itself.
- The animation settings added under `Config.UI` cover countdown urgency, reveal stage spacing, badge/points/Legendary pulse scales, podium effect durations, and the gameplay backdrop. `Config.UI.GameplayBackdrop` tints the existing `MatchHUD` frame; it creates no GUI instances. It defaults to dark slate at 0.45 transparency to match the intended darker gameplay background. Set `Enabled = false` or tune `Transparency` if your existing MatchHUD design uses another treatment.
- `ScoreboardUI.Init` disables the `UIListLayout` inside `ScoreList` and leaves it disabled while the scoreboard is active; rows are manually placed using scale-based Y positions. The same layout may remain in Studio because the script disables it. Keep the row template's height nonzero and the list sized to fit standings.
- `ResultsList` and `FullStandings` can keep their UIListLayouts: their stagger effects use UIScale only and do not animate row positions. The position-target stagger is used only for the sample cards, scoreboard rank changes, podium rises, and confetti particles.
- Keep `MatchHUD` stretched to the intended gameplay viewport if you want its backdrop tint to cover the entire 3D scene. The controller hierarchy is unchanged. An optional `LegendarySparkle`/`Sparkle` GuiObject under `RevealScreen` gets pulsed if present; the rarity text also includes sparkle glyphs without that optional instance.
- UIAnimator handles reduced motion and disabled animation settings. Countdown and remote sends remain immediate/nonblocking; cosmetic tasks are asynchronous and invalidate/clear their targets on the next round or match end.

## Studio configuration needs

- Replace the existing Config and UIAnimator modules, and the five controller modules at their existing locations. Do not add or rename remotes or GUI instances.
- Verify the existing `MatchHUD`, `ScoreList`, `ScoreRowTemplate`, `RoundScreen`, `GreenPanel`, `RedPanel`, `CardGrid`, `RulePanel`, `YourCardSlot`, `RuleOptionsContainer`, `RevealScreen`, `ResultsList`, `PodiumScreen`, `FullStandings`, and podium button instances are present using the established hierarchy.
- The configured background treatment is applied to `MatchHUD.BackgroundColor3` and `BackgroundTransparency` by UIAnimator during Init. No new overlay Frame is required.


## Config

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
	BadgeSlam = {
		Scale = 1.6,
		Style = Enum.EasingStyle.Back,
		Direction = Enum.EasingDirection.Out,
		SettleStyle = Enum.EasingStyle.Back,
		SettleDirection = Enum.EasingDirection.Out,
	},
	BigPointsPulse = {
		Scale = 1.35,
	},
	LegendaryPulse = {
		Scale = 1.18,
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
	Reveal = {
		StageDelay = 0.8,
	},
	Countdown = {
		UrgentUnder = 4,
	},
	GameplayBackdrop = {
		Enabled = true,
		Color = Color3.fromRGB(16, 20, 28),
		Transparency = 0.45,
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

Config.UI.Podium = {
	RiseTime = Config.Podium.RiseTime,
	ConfettiDuration = Config.Podium.ConfettiDuration,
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

## UIAnimator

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

```

## PadUI

```luau
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local UIAnimator = require(script.Parent:WaitForChild("UIAnimator"))

local PadUI = {}

local gui: ScreenGui? = nil
local uiController: any = nil
local remotes: {[string]: RemoteEvent} = {}
local connections: {RBXScriptConnection} = {}
local botCount = Config.Bots.DefaultBots
local minBots = Config.Bots.MinBots
local maxBots = Config.Bots.MaxBots
local startPending = false
local matchActive = false
local countdownToken = 0
local startPulseToken = 0
local countdownLabelBaseColor: Color3? = nil
local countdownNumberBaseColor: Color3? = nil

local function findNamed(names: {string}): Instance?
	if not gui then return nil end
	for _, name in ipairs(names) do
		local object = gui:FindFirstChild(name, true)
		if object then return object end
	end
	return nil
end

local function setText(names: {string}, text: string, animate: boolean?)
	local object = findNamed(names)
	if not object or not (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then return end
	if animate and object.Text ~= text then
		UIAnimator.FadeText(object, text)
	else
		object.Text = text
	end
end

local function setVisible(names: {string}, visible: boolean)
	local object = findNamed(names)
	if object and object:IsA("GuiObject") then object.Visible = visible end
end

local function getButton(names: {string}): GuiButton?
	local object = findNamed(names)
	return if object and object:IsA("GuiButton") then object else nil
end

local function setButtonEnabled(button: GuiButton?, enabled: boolean)
	if not button then return end
	button.Active = enabled
	button.AutoButtonColor = enabled
end

local function showScreen(name: string)
	if uiController and type(uiController.Show) == "function" then
		uiController.Show(name)
	end
end

local function hideScreen(name: string)
	if uiController and type(uiController.Hide) == "function" then
		uiController.Hide(name)
	else
		local object = findNamed({ name })
		if object and object:IsA("GuiObject") then object.Visible = false end
	end
end

local function sendLeavePad()
	local remote = remotes.LeavePad
	if not remote then
		warn(string.format("%s: LeavePad remote is unavailable", Config.Game.DisplayName))
		return
	end
	remote:FireServer()
end

local function updateBotLabels(animate: boolean?)
	setText({ "BotCountLabel", "BotsCount", "SelectedBotCount" }, string.format("Bots: %d", botCount), animate)
	setText({ "BotSummaryLabel", "BotSummary" }, string.format("YOU + %d BOTS = %d PLAYERS", botCount, botCount + 1), animate)
end

local function updateBotButtons()
	local minusButton = getButton({ "BotCountMinus", "BotsMinus", "DecreaseBotsButton" })
	local plusButton = getButton({ "BotCountPlus", "BotsPlus", "IncreaseBotsButton" })
	setButtonEnabled(minusButton, true)
	setButtonEnabled(plusButton, true)
end

local function setBotCount(value: number, hitButton: GuiButton?)
	local nextCount = math.clamp(math.floor(value), minBots, maxBots)
	if nextCount == botCount then
		if hitButton then UIAnimator.Shake(hitButton) end
		return
	end
	botCount = nextCount
	updateBotLabels(false)
	updateBotButtons()
	local countLabel = findNamed({ "BotCountLabel", "BotsCount", "SelectedBotCount" })
	local summaryLabel = findNamed({ "BotSummaryLabel", "BotSummary" })
	if countLabel then UIAnimator.Pulse(countLabel) end
	if summaryLabel then UIAnimator.Pulse(summaryLabel) end
end

local function cancelStartPulse()
	startPulseToken += 1
	local button = getButton({ "StartButton", "StartBotMatchButton", "StartBotsButton", "BotStartButton" })
	if button then UIAnimator.Clear(button) end
end

local function clearBotSetupAnimations()
	cancelStartPulse()
	for _, names in ipairs({
		{ "BotCountLabel", "BotsCount", "SelectedBotCount" },
		{ "BotSummaryLabel", "BotSummary" },
		{ "BotCountMinus", "BotsMinus", "DecreaseBotsButton" },
		{ "BotCountPlus", "BotsPlus", "IncreaseBotsButton" },
	}) do
		local object = findNamed(names)
		if object and object.Parent then UIAnimator.Clear(object) end
	end
end

local function effectivelyVisible(object: Instance): boolean
	local current: Instance? = object
	while current and current ~= gui do
		if current:IsA("GuiObject") and not current.Visible then return false end
		current = current.Parent
	end
	return true
end

local function startIdlePulse(button: GuiButton)
	startPulseToken += 1
	local token = startPulseToken
	if Config.UI.ReducedMotion or Config.UI.Enabled ~= true then return end
	local interval = Config.UI.PopIn.Time + Config.UI.Stagger.Max
	local function schedulePulse()
		task.delay(interval, function()
			if token ~= startPulseToken or not button.Parent or not effectivelyVisible(button) or not button.Active or startPending or matchActive then
				return
			end
			UIAnimator.Pulse(button)
			schedulePulse()
		end)
	end
	UIAnimator.Pulse(button)
	schedulePulse()
end

local function clearCountdownUrgency()
	local label = findNamed({ "PadStatusLabel", "PadStatusText", "StatusLabel" })
	if label and (label:IsA("TextLabel") or label:IsA("TextButton") or label:IsA("TextBox")) then
		if countdownLabelBaseColor then label.TextColor3 = countdownLabelBaseColor end
		countdownLabelBaseColor = nil
	end
	local numberLabel = findNamed({ "CountdownLabel", "PadCountdownLabel" })
	if numberLabel and (numberLabel:IsA("TextLabel") or numberLabel:IsA("TextButton")) then
		if countdownNumberBaseColor then numberLabel.TextColor3 = countdownNumberBaseColor end
		countdownNumberBaseColor = nil
	end
end

local function stopCountdown()
	countdownToken += 1
	local statusLabel = findNamed({ "PadStatusLabel", "PadStatusText", "StatusLabel" })
	local numberLabel = findNamed({ "CountdownLabel", "PadCountdownLabel" })
	if statusLabel and statusLabel.Parent then UIAnimator.Clear(statusLabel) end
	if numberLabel and numberLabel.Parent then UIAnimator.Clear(numberLabel) end
	clearCountdownUrgency()
end

local function startCountdown(endsAt: number)
	stopCountdown()
	local token = countdownToken
	local label = findNamed({ "PadStatusLabel", "PadStatusText", "StatusLabel" })
	if label and (label:IsA("TextLabel") or label:IsA("TextButton") or label:IsA("TextBox")) then
		countdownLabelBaseColor = label.TextColor3
	end
	local numberLabel = findNamed({ "CountdownLabel", "PadCountdownLabel" })
	if numberLabel and (numberLabel:IsA("TextLabel") or numberLabel:IsA("TextButton")) then
		countdownNumberBaseColor = numberLabel.TextColor3
	end
	task.spawn(function()
		local lastSecond: number? = nil
		while token == countdownToken and not matchActive do
			local remaining = math.max(0, endsAt - workspace:GetServerTimeNow())
			local second = math.ceil(remaining)
			if second ~= lastSecond then
				lastSecond = second
				setText({ "PadStatusLabel", "PadStatusText", "StatusLabel" }, string.format("Starting in %ds", second), true)
				local numberLabel = findNamed({ "CountdownLabel", "PadCountdownLabel" })
				if numberLabel and (numberLabel:IsA("TextLabel") or numberLabel:IsA("TextButton")) then
					numberLabel.Text = tostring(second)
					UIAnimator.Pulse(numberLabel)
				elseif label then
					task.delay(Config.UI.FadeText.Time + Config.UI.Stagger.Step, function()
						if token == countdownToken and label.Parent then UIAnimator.Pulse(label) end
					end)
				end
				local urgent = remaining < Config.UI.Countdown.UrgentUnder
				if label and (label:IsA("TextLabel") or label:IsA("TextButton") or label:IsA("TextBox")) then
					label.TextColor3 = if urgent then Config.UI.Card.InvalidColor else (countdownLabelBaseColor or label.TextColor3)
				end
				if numberLabel and (numberLabel:IsA("TextLabel") or numberLabel:IsA("TextButton")) then
					numberLabel.TextColor3 = if urgent then Config.UI.Card.InvalidColor else (countdownNumberBaseColor or numberLabel.TextColor3)
				end
			end
			if remaining <= 0 then break end
			task.wait(math.min(Config.UI.Stagger.MobileStep, remaining))
		end
		if token == countdownToken then clearCountdownUrgency() end
	end)
end

local function hidePadViews()
	stopCountdown()
	clearBotSetupAnimations()
	hideScreen("Pad")
	hideScreen("BotSetup")
	if not uiController then
		setVisible({ "PadHUD", "PadHud", "PadScreen", "BotSetup", "BotSetupScreen" }, false)
	end
end

local function bindButton(names: {string}, callback: (GuiButton) -> ())
	local button = getButton(names)
	if not button then return end
	table.insert(connections, button.Activated:Connect(function()
		callback(button)
	end))
end

local function bindControls()
	bindButton({ "LeavePadButton", "LeaveButton", "LeavePad" }, function()
		sendLeavePad()
	end)
	bindButton({ "CancelButton", "BotSetupCancelButton" }, function()
		sendLeavePad()
	end)
	bindButton({ "BotCountMinus", "BotsMinus", "DecreaseBotsButton" }, function(button)
		setBotCount(botCount - 1, button)
	end)
	bindButton({ "BotCountPlus", "BotsPlus", "IncreaseBotsButton" }, function(button)
		setBotCount(botCount + 1, button)
	end)

	local startButton = getButton({ "StartButton", "StartBotMatchButton", "StartBotsButton", "BotStartButton" })
	if startButton then
		table.insert(connections, startButton.Activated:Connect(function()
			if startPending or matchActive then return end
			local remote = remotes.StartBotMatch
			if not remote then
				warn(string.format("%s: StartBotMatch remote is unavailable", Config.Game.DisplayName))
				return
			end
			startPending = true
			cancelStartPulse()
			UIAnimator.Pulse(startButton)
			startButton:SetAttribute("RequestPending", true)
			setButtonEnabled(startButton, false)
			remote:FireServer({ botCount = botCount })
		end))
		startButton:SetAttribute("RequestPending", false)
	end
end

function PadUI.SetUIController(controller: any)
	uiController = controller
end

function PadUI.SetRemotes(remoteMap: {[string]: RemoteEvent})
	remotes = remoteMap
end

function PadUI.Init(screenGui: ScreenGui)
	for _, connection in ipairs(connections) do connection:Disconnect() end
	table.clear(connections)
	gui = screenGui
	bindControls()
	hidePadViews()
end

function PadUI.OnPadStatus(payload: {[string]: any})
	if type(payload) ~= "table" then return end
	stopCountdown()
	if matchActive then
		hidePadViews()
		return
	end
	if payload.state == "Hidden" then
		hidePadViews()
		showScreen("Lobby")
		return
	end

	local botSetupView = findNamed({ "BotSetup", "BotSetupScreen" })
	local botSetupVisible = botSetupView ~= nil and botSetupView:IsA("GuiObject") and botSetupView.Visible
	if payload.state == "Waiting" and tonumber(payload.count) == 1 and tonumber(payload.max) == 1 and botSetupVisible then
		return
	end

	showScreen("Pad")
	if not uiController then
		setVisible({ "PadHUD", "PadHud", "PadScreen" }, true)
		setVisible({ "BotSetup", "BotSetupScreen" }, false)
	end
	setVisible({ "LeavePadButton", "LeaveButton", "LeavePad" }, true)
	setVisible({ "CancelButton", "BotSetupCancelButton" }, true)
	setText({ "PadCountLabel", "PadCount", "CountLabel" }, string.format("%d/%d players", tonumber(payload.count) or 0, tonumber(payload.max) or 0))
	if payload.state == "Countdown" and type(payload.endsAt) == "number" then
		startCountdown(payload.endsAt)
	else
		setText({ "PadStatusLabel", "PadStatusText", "StatusLabel" }, "Waiting", true)
	end
end

function PadUI.OnBotSetup(payload: {[string]: any})
	if type(payload) ~= "table" then return end
	if payload.show ~= true then
		startPending = false
		cancelStartPulse()
		hideScreen("BotSetup")
		return
	end
	startPending = false
	if matchActive then return end

	minBots = math.max(1, math.floor(tonumber(payload.minBots) or Config.Bots.MinBots))
	maxBots = math.max(minBots, math.floor(tonumber(payload.maxBots) or Config.Bots.MaxBots))
	local serverDefault = tonumber(payload.defaultBots)
	if not serverDefault then
		warn(string.format("%s: BotSetup was missing server-provided defaultBots", Config.Game.DisplayName))
		serverDefault = minBots
	end
	botCount = math.clamp(math.floor(serverDefault), minBots, maxBots)

	local startButton = getButton({ "StartButton", "StartBotMatchButton", "StartBotsButton", "BotStartButton" })
	if startButton then
		startButton:SetAttribute("RequestPending", false)
		setButtonEnabled(startButton, true)
	end
	updateBotLabels(false)
	updateBotButtons()
	showScreen("BotSetup")
	if not uiController then
		setVisible({ "PadHUD", "PadHud", "PadScreen" }, false)
		setVisible({ "BotSetup", "BotSetupScreen" }, true)
	end
	if startButton then startIdlePulse(startButton) end
end

function PadUI.OnMatchStarted(_payload: any?)
	matchActive = true
	startPending = false
	hidePadViews()
end

function PadUI.OnMatchEnded(_payload: any?)
	matchActive = false
	startPending = false
	hidePadViews()
	local startButton = getButton({ "StartButton", "StartBotMatchButton", "StartBotsButton", "BotStartButton" })
	if startButton then
		startButton:SetAttribute("RequestPending", false)
		setButtonEnabled(startButton, true)
	end
end

return PadUI

```

## RoundUI

```luau
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UIAnimator = require(script.Parent:WaitForChild("UIAnimator"))
local RoundUI = {}

local gui: ScreenGui? = nil
local cardView: any = nil
local uiController: any = nil
local remotes: {[string]: RemoteEvent} = {}
local connections: {RBXScriptConnection} = {}
local cardConnections: {RBXScriptConnection} = {}
local optionConnections: {RBXScriptConnection} = {}
local cardViews: {any} = {}
local gridViews: {any} = {}
local optionClones: {GuiObject} = {}
local lockedCardView: any = nil
local animatedTargets: {Instance} = {}
local animatedTargetSet: {[Instance]: boolean} = {}
local roundToken = 0
local timerToken = 0
local selectedCardId: string? = nil
local selectedOptionId: string? = nil
local lockPending = false
local locked = false
local rulePending = false
local ruleSubmitted = false
local gridActive = false
local autoLockHandled = false
local currentPickEndsAt: number? = nil

local function findNamed(root: Instance?, names: {string}): Instance?
	if not root then return nil end
	for _, name in ipairs(names) do
		local object = root:FindFirstChild(name, true)
		if object then return object end
	end
	return nil
end

local function trackAnimation(object: Instance?)
	if object and not animatedTargetSet[object] then
		animatedTargetSet[object] = true
		table.insert(animatedTargets, object)
	end
end

local function clearAnimationTargets()
	for _, object in ipairs(animatedTargets) do
		if object.Parent then UIAnimator.Clear(object) end
	end
	table.clear(animatedTargets)
	table.clear(animatedTargetSet)
end

local function setText(names: {string}, text: string, animate: boolean?)
	local object = findNamed(gui, names)
	if not object or not (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then return end
	if animate and object.Text ~= text then
		trackAnimation(object)
		UIAnimator.FadeText(object, text)
	else
		object.Text = text
	end
end

local function setVisible(names: {string}, visible: boolean)
	local object = findNamed(gui, names)
	if object and object:IsA("GuiObject") then object.Visible = visible end
end

local function setButtonEnabled(button: GuiButton?, enabled: boolean)
	if button then
		button.Active = enabled
		button.AutoButtonColor = enabled
	end
end

local function clearConnections(list: {RBXScriptConnection})
	for _, connection in ipairs(list) do connection:Disconnect() end
	table.clear(list)
end

local function cancelTimer()
	timerToken += 1
end

local function cancelRoundTasks()
	roundToken += 1
	cancelTimer()
end

local function clearCards()
	clearConnections(cardConnections)
	for _, view in ipairs(cardViews) do
		if view and type(view.Destroy) == "function" then view:Destroy() end
	end
	table.clear(cardViews)
	table.clear(gridViews)
	if lockedCardView then
		lockedCardView:Destroy()
		lockedCardView = nil
	end
end

local function clearOptions()
	clearConnections(optionConnections)
	for _, object in ipairs(optionClones) do
		if object.Parent then
			UIAnimator.Clear(object)
			object:Destroy()
		end
	end
	table.clear(optionClones)
end

local function hideSkipPractice()
	local button = findNamed(gui, { "SkipPracticeButton" })
	if button and button:IsA("GuiButton") then
		button.Active = false
		UIAnimator.Close(button)
	end
end

local function showRoundScreen(phase: string)
	if uiController and type(uiController.Show) == "function" then uiController.Show(phase) end
	setVisible({ "RoundScreen" }, true)
end

local function staggerViews(views: {any}, horizontalDirection: number?)
	local objects: {Instance} = {}
	local positionTargets: {[Instance]: {From: UDim2, To: UDim2}} = {}
	for _, view in ipairs(views) do
		local instance = view and view.Instance
		if instance and instance:IsA("GuiObject") and instance.Parent then
			trackAnimation(instance)
			table.insert(objects, instance)
			if horizontalDirection then
				local target = instance.Position
				local from = UDim2.new(
					target.X.Scale + horizontalDirection * Config.UI.Slide.Offset,
					target.X.Offset,
					target.Y.Scale,
					target.Y.Offset
				)
				positionTargets[instance] = { From = from, To = target }
			end
		end
	end
	local opts: {[string]: any} = {}
	if horizontalDirection then opts.PositionTargets = positionTargets end
	UIAnimator.Stagger(objects, opts)
end

local function setGridEnabled(enabled: boolean)
	gridActive = enabled
	for _, view in ipairs(gridViews) do
		if view.CardId then view:SetState(if enabled then "Normal" else "Dim") end
	end
	local button = findNamed(gui, { "LockInButton", "LockCardButton" })
	if button and button:IsA("GuiButton") then
		setButtonEnabled(button, enabled and selectedCardId ~= nil and not locked and not lockPending)
	end
end

local function populateSampleCards(cardDtos: any, containerNames: {string}, state: string, direction: number)
	if not cardView or type(cardView.Create) ~= "function" or type(cardDtos) ~= "table" then return end
	local container = findNamed(gui, containerNames)
	if not container then return end
	local views = {}
	for _, dto in ipairs(cardDtos) do
		local view = cardView.Create(dto, container, { clickable = false })
		if view then
			view:SetState(state)
			table.insert(cardViews, view)
			table.insert(views, view)
		end
	end
	staggerViews(views, direction)
end

local function findCardGrid(): GuiObject?
	local candidate = findNamed(gui, {
		"CardGrid", "CardGridFrame", "CardsGrid", "GridContainer", "GridFrame",
		"CardContainer", "CardsContainer", "Grid",
	})
	if candidate and candidate:IsA("GuiObject") then return candidate end
	local roundScreen = findNamed(gui, { "RoundScreen" })
	if roundScreen then
		for _, descendant in ipairs(roundScreen:GetDescendants()) do
			if descendant:IsA("UIGridLayout") then
				local parent = descendant.Parent
				local insideSamplePanel = false
				local ancestor = parent
				while ancestor and ancestor ~= roundScreen do
					if ancestor.Name == "GreenPanel" or ancestor.Name == "RedPanel" then
						insideSamplePanel = true
						break
					end
					ancestor = ancestor.Parent
				end
				if parent and parent:IsA("GuiObject") and not insideSamplePanel then return parent end
			end
		end
	end
	return nil
end

local function populateGrid(cardDtos: any)
	if not cardView or type(cardView.Create) ~= "function" or type(cardDtos) ~= "table" then return end
	local grid = findCardGrid()
	if not grid then
		warn(string.format("%s: RoundUI could not find a card grid under RoundScreen", Config.Game.DisplayName))
		return
	end
	local layout = grid:FindFirstChildWhichIsA("UIGridLayout")
	if not layout then
		warn(string.format("%s: CardGrid needs a UIGridLayout", Config.Game.DisplayName))
	else
		layout.FillDirectionMaxCells = math.ceil(math.sqrt(Config.Game.GridSize))
	end

	local views = {}
	for index, dto in ipairs(cardDtos) do
		local view = cardView.Create(dto, grid, { clickable = true })
		if view then
			view.Instance.LayoutOrder = index
			view:SetState("Dim")
			table.insert(cardViews, view)
			table.insert(gridViews, view)
			table.insert(views, view)
			local clicked = view.Clicked
			if clicked then
				table.insert(cardConnections, clicked:Connect(function(cardId: string)
					if not gridActive or locked or lockPending or type(cardId) ~= "string" then return end
					if selectedCardId == cardId then
						selectedCardId = nil
						for _, item in ipairs(gridViews) do
							item:SetSelected(false)
							item:SetState("Normal")
						end
						setText({ "SelectedCardName", "SelectedCardLabel" }, "", true)
						setButtonEnabled(findNamed(gui, { "LockInButton", "LockCardButton" }) :: GuiButton?, false)
						return
					end
					selectedCardId = cardId
					for _, item in ipairs(gridViews) do
						if item.CardId == cardId then
							item:SetSelected(true)
						else
							item:SetSelected(false)
						end
				end
				setText({ "SelectedCardName", "SelectedCardLabel" }, tostring(dto.name or ""), true)
				local lockButton = findNamed(gui, { "LockInButton", "LockCardButton" })
				if lockButton and lockButton:IsA("GuiButton") then
					setButtonEnabled(lockButton, true)
					trackAnimation(lockButton)
					UIAnimator.Pulse(lockButton)
				end
			end))
			end
		end
	end
	staggerViews(views)
end

local function sendLockCard(isAutomatic: boolean): boolean
	if not selectedCardId or locked or lockPending then return false end
	local remote = remotes.LockCard
	if not remote then
		warn(string.format("%s: LockCard remote is unavailable", Config.Game.DisplayName))
		return false
	end
	lockPending = true
	setButtonEnabled(findNamed(gui, { "LockInButton", "LockCardButton" }) :: GuiButton?, false)
	if isAutomatic then setText({ "PickStatusLabel" }, "Locking your selected card…", true) end
	remote:FireServer({ cardId = selectedCardId })
	return true
end

local function runIntroAndPick(introEndsAt: number, pickEndsAt: number, token: number)
	setText({ "PhaseLabel" }, "GET READY", true)
	local timerLabel = findNamed(gui, { "TimerLabel", "MatchTimer", "CountdownLabel" })
	if timerLabel then trackAnimation(timerLabel) end
	task.spawn(function()
		local lastSecond: number? = nil
		while token == roundToken do
			local remaining = math.max(0, introEndsAt - workspace:GetServerTimeNow())
			local second = math.ceil(remaining)
			if timerLabel and (timerLabel:IsA("TextLabel") or timerLabel:IsA("TextButton")) then
				timerLabel.Text = tostring(second)
			end
			if second ~= lastSecond and second <= 5 and timerLabel then
				lastSecond = second
				UIAnimator.Pulse(timerLabel)
			end
			if remaining <= 0 then break end
			task.wait(math.min(Config.Network.RemoteRateLimit, remaining))
		end
		if token ~= roundToken then return end

		setText({ "PhaseLabel" }, "PICK A CARD", true)
		showRoundScreen("Pick")
		setGridEnabled(true)
		local grid = findCardGrid()
		if grid then
			trackAnimation(grid)
			UIAnimator.Pulse(grid)
		end
		if uiController and type(uiController.StartTimer) == "function" then uiController.StartTimer(pickEndsAt) end
		currentPickEndsAt = pickEndsAt

		while token == roundToken do
			local remaining = pickEndsAt - workspace:GetServerTimeNow()
			if remaining <= Config.Network.RemoteRateLimit then break end
			local second = math.ceil(remaining)
			if second <= 5 and second ~= lastSecond and timerLabel then
				lastSecond = second
				UIAnimator.Pulse(timerLabel)
			end
			task.wait(math.min(Config.Network.RemoteRateLimit, remaining))
		end
		if token ~= roundToken then return end
		if selectedCardId and not locked and not lockPending and not autoLockHandled then
			autoLockHandled = true
			sendLockCard(true)
		end
	end)
end

local function onLockButtonActivated()
	if not gridActive or locked or lockPending or not selectedCardId then return end
	sendLockCard(false)
end

local function optionButtonFor(template: GuiObject): GuiButton?
	if template:IsA("GuiButton") then return template end
	local candidate = template:FindFirstChildWhichIsA("GuiButton", true)
	return if candidate and candidate:IsA("GuiButton") then candidate else nil
end

local function optionButtons(): {GuiButton}
	local result = {}
	for _, clone in ipairs(optionClones) do
		local button = optionButtonFor(clone)
		if button then table.insert(result, button) end
	end
	return result
end

local function optionButtons(): {GuiButton}
	local result: {GuiButton} = {}
	for _, clone in ipairs(optionClones) do
		local candidate: Instance? = if clone:IsA("GuiButton") then clone else clone:FindFirstChildWhichIsA("GuiButton", true)
		if candidate and candidate:IsA("GuiButton") then table.insert(result, candidate) end
	end
	return result
end

local function updateOptionSelection()
	for _, button in ipairs(optionButtons()) do
		local optionId = button:GetAttribute("OptionId")
		local selected = optionId == selectedOptionId
		setButtonEnabled(button, not ruleSubmitted and (not selectedOptionId or selected))
		if selected then
			trackAnimation(button)
			UIAnimator.Pulse(button)
		end
	end
end

local function submitRule(optionId: string)
	if ruleSubmitted or rulePending or type(optionId) ~= "string" then return end
	local remote = remotes.SubmitRule
	if not remote then
		warn(string.format("%s: SubmitRule remote is unavailable", Config.Game.DisplayName))
		return
	end
	selectedOptionId = optionId
	rulePending = true
	updateOptionSelection()
	remote:FireServer({ optionId = optionId })
end

local function populateOptions(options: any)
	clearOptions()
	local template = findNamed(gui, { "RuleOptionTemplate" })
	local container = findNamed(gui, { "RuleOptionsContainer", "RuleOptions" })
	if not template or not template:IsA("GuiObject") or not container then
		warn(string.format("%s: RuleOptionsContainer and RuleOptionTemplate are required", Config.Game.DisplayName))
		return
	end
	template.Visible = false
	if type(options) ~= "table" then return end
	for index, option in ipairs(options) do
		if index > Config.Game.RuleOptionCount then break end
		local clone = template:Clone()
		clone.Name = "RuleOption_" .. tostring(index)
		clone.Visible = true
		clone.LayoutOrder = index
		clone.Parent = container
		clone:SetAttribute("OptionId", option.id)
		table.insert(optionClones, clone)
		trackAnimation(clone)
		local button = optionButtonFor(clone)
		if button then
			button:SetAttribute("OptionId", option.id)
			UIAnimator.BindButton(button)
			if button:IsA("TextButton") then
				button.Text = tostring(option.text)
			else
				local label = button:FindFirstChildWhichIsA("TextLabel", true)
				if label then label.Text = tostring(option.text) end
			end
			table.insert(optionConnections, button.Activated:Connect(function()
				if not ruleSubmitted and not rulePending then submitRule(option.id) end
			end))
		end
	end
	UIAnimator.Stagger(optionClones :: {Instance})
end

local function populateLockedCard(cardDto: any)
	if lockedCardView then
		lockedCardView:Destroy()
		lockedCardView = nil
	end
	if not cardDto then
		local note = findNamed(gui, { "NoCardPointsNote", "NoCardNote" })
		if note and (note:IsA("TextLabel") or note:IsA("TextButton")) then
			trackAnimation(note)
			UIAnimator.FadeText(note, "No card was locked; no card points are possible.")
		end
		setVisible({ "NoCardPointsNote", "NoCardNote" }, true)
		return
	end
	setVisible({ "NoCardPointsNote", "NoCardNote" }, false)
	local slot = findNamed(gui, { "YourCardSlot" })
	if not slot then return end
	if cardView and type(cardView.Create) == "function" then
		lockedCardView = cardView.Create(cardDto, slot, { clickable = false })
		if lockedCardView then
			lockedCardView.Instance.Name = "LockedCardView"
			lockedCardView:SetState("Locked")
			trackAnimation(lockedCardView.Instance)
			UIAnimator.PopIn(lockedCardView.Instance)
		end
	end
end

local function onLockButtonActivated()
	if not gridActive or locked or lockPending or not selectedCardId then return end
	local remote = remotes.LockCard
	if not remote then
		warn(string.format("%s: LockCard remote is unavailable", Config.Game.DisplayName))
		return
	end
	lockPending = true
	setButtonEnabled(findNamed(gui, { "LockInButton", "LockCardButton" }) :: GuiButton?, false)
	setText({ "PickStatusLabel" }, "Locking your selected card…", true)
	remote:FireServer({ cardId = selectedCardId })
end

local function bindLockButton()
	local button = findNamed(gui, { "LockInButton", "LockCardButton" })
	if not button or not button:IsA("GuiButton") then
		warn(string.format("%s: LockInButton is missing", Config.Game.DisplayName))
		return
	end
	setButtonEnabled(button, false)
	trackAnimation(button)
	table.insert(connections, button.Activated:Connect(onLockButtonActivated))
end

function RoundUI.SetDependencies(cardViewModule: any, uiControllerModule: any)
	cardView = cardViewModule
	uiController = uiControllerModule
end

function RoundUI.SetRemotes(remoteMap: {[string]: RemoteEvent})
	remotes = remoteMap
end

function RoundUI.Init(screenGui: ScreenGui)
	clearConnections(connections)
	clearCards()
	clearOptions()
	clearAnimationTargets()
	gui = screenGui
	bindLockButton()
	hideSkipPractice()
	setVisible({ "PracticeBanner" }, false)
end

function RoundUI.OnMatchStarted(_payload: any?)
	currentPickEndsAt = nil
	clearAnimationTargets()
	clearCards()
	clearOptions()
	cancelRoundTasks()
	selectedCardId = nil
	selectedOptionId = nil
	locked = false
	lockPending = false
	ruleSubmitted = false
	rulePending = false
	hideSkipPractice()
	setVisible({ "PracticeBanner" }, false)
end

function RoundUI.OnRoundStart(payload: {[string]: any})
	if type(payload) ~= "table" or type(payload.introEndsAt) ~= "number" or type(payload.pickEndsAt) ~= "number" then return end
	cancelRoundTasks()
	clearAnimationTargets()
	roundToken += 1
	local token = roundToken
	currentPickEndsAt = payload.pickEndsAt
	selectedCardId = nil
	selectedOptionId = nil
	locked = false
	lockPending = false
	ruleSubmitted = false
	rulePending = false
	autoLockHandled = false
	gridActive = false
	clearCards()
	clearOptions()
	hideSkipPractice()

	local roundLabel = if payload.isPractice == true then "PRACTICE" else string.format("Round %d/%d", tonumber(payload.round) or 0, tonumber(payload.totalRounds) or Config.Game.TotalRounds)
	setText({ "RoundLabel" }, roundLabel, true)
	local practiceBanner = findNamed(gui, { "PracticeBanner" })
	if practiceBanner and practiceBanner:IsA("GuiObject") then
		practiceBanner.Visible = payload.isPractice == true
		if payload.isPractice == true then
			local label = if practiceBanner:IsA("TextLabel") then practiceBanner else practiceBanner:FindFirstChildWhichIsA("TextLabel", true)
			if label then
				trackAnimation(label)
				UIAnimator.FadeText(label, "PRACTICE - no points")
			end
		end
	end
	setText({ "PhaseLabel" }, "GET READY", true)
	setVisible({ "NoCardPointsNote", "NoCardNote" }, false)
	populateSampleCards(payload.green, { "GreenPanel" }, "Valid", -1)
	populateSampleCards(payload.red, { "RedPanel" }, "Invalid", 1)
	populateGrid(payload.grid)
	showRoundScreen("Intro")
	setGridEnabled(false)
	setButtonEnabled(findNamed(gui, { "LockInButton", "LockCardButton" }) :: GuiButton?, false)
	runIntroAndPick(payload.introEndsAt, payload.pickEndsAt, token)
end

function RoundUI.OnCardLockAck(payload: {[string]: any})
	if type(payload) ~= "table" then return end
	lockPending = false
	if payload.ok == true then
		locked = true
		if type(payload.cardId) == "string" then selectedCardId = payload.cardId end
		gridActive = false
		for _, view in ipairs(gridViews) do
			if view.CardId == selectedCardId then
				view:SetState("Locked")
				UIAnimator.Pulse(view.Instance)
			else
				view:SetState("Dim")
			end
		end
		setButtonEnabled(findNamed(gui, { "LockInButton", "LockCardButton" }) :: GuiButton?, false)
		setText({ "PickStatusLabel" }, "Card locked", true)
	elseif currentPickEndsAt and workspace:GetServerTimeNow() < currentPickEndsAt then
		setText({ "PickStatusLabel" }, string.format("%s: card could not be locked; choose again", Config.Game.DisplayName), true)
		setGridEnabled(true)
	end
end

function RoundUI.OnPickProgress(payload: {[string]: any})
	if type(payload) == "table" then
		setText({ "PickProgressLabel", "LockedCountLabel" }, string.format("%d/%d locked", tonumber(payload.locked) or 0, tonumber(payload.total) or 0), true)
	end
end

function RoundUI.OnRuleOptions(payload: {[string]: any})
	if type(payload) ~= "table" then return end
	roundToken += 1
	cancelTimer()
	selectedOptionId = nil
	rulePending = false
	ruleSubmitted = false
	clearOptions()
	showRoundScreen("Rule")
	setVisible({ "RoundScreen" }, true)
	local panel = findNamed(gui, { "RulePanel" })
	if panel and panel:IsA("GuiObject") then panel.Visible = true end
	populateLockedCard(payload.lockedCard)
	populateOptions(payload.options)
	if type(payload.endsAt) == "number" and uiController and type(uiController.StartTimer) == "function" then
		uiController.StartTimer(payload.endsAt)
	end
end

function RoundUI.OnRuleLockAck(payload: {[string]: any})
	if type(payload) ~= "table" then return end
	rulePending = false
	if payload.ok == true then
		ruleSubmitted = true
		for _, button in ipairs(optionButtons()) do setButtonEnabled(button, false) end
	elseif selectedOptionId then
		selectedOptionId = nil
		for _, button in ipairs(optionButtons()) do setButtonEnabled(button, true) end
	end
end

function RoundUI.OnRoundReveal(_payload: any?)
	roundToken += 1
	cancelTimer()
	clearOptions()
	setGridEnabled(false)
end

function RoundUI.OnMatchEnded(_payload: any?)
	cancelRoundTasks()
	clearAnimationTargets()
	clearCards()
	clearOptions()
	selectedCardId = nil
	selectedOptionId = nil
	locked = false
	lockPending = false
	ruleSubmitted = false
	rulePending = false
	gridActive = false
	currentPickEndsAt = nil
	setVisible({ "RoundScreen", "PracticeBanner", "RulePanel" }, false)
	setButtonEnabled(findNamed(gui, { "LockInButton", "LockCardButton" }) :: GuiButton?, false)
	setText({ "RoundLabel", "PhaseLabel", "PickStatusLabel", "PickProgressLabel" }, "")
end

return RoundUI

```

## RevealUI

```luau
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UIAnimator = require(script.Parent:WaitForChild("UIAnimator"))
local RevealUI = {}

local gui: ScreenGui? = nil
local uiController: any = nil
local soundController: any = nil
local remotes: {[string]: RemoteEvent} = {}
local connections: {RBXScriptConnection} = {}
local resultRows: {GuiObject} = {}
local animatedTargets: {Instance} = {}
local animatedTargetSet: {[Instance]: boolean} = {}
local originalTextColors: {[Instance]: Color3} = {}
local activeLegendarySparkle: GuiObject? = nil
local animationToken = 0
local revealToken = 0
local legendaryLoopToken = 0
local skipSent = false
local localParticipantId: string? = nil
local currentIsPractice = false

local function findNamed(root: Instance?, names: {string}): Instance?
	if not root then return nil end
	for _, name in ipairs(names) do
		local object = root:FindFirstChild(name, true)
		if object then return object end
	end
	return nil
end

local function findRevealElement(names: {string}): Instance?
	local revealScreen = findNamed(gui, { "RevealScreen" })
	if revealScreen then
		local element = findNamed(revealScreen, names)
		if element then return element end
	end
	return findNamed(gui, names)
end

local function track(object: Instance?)
	if object and not animatedTargetSet[object] then
		animatedTargetSet[object] = true
		table.insert(animatedTargets, object)
	end
end

local function clearAnimatedTargets()
	for _, object in ipairs(animatedTargets) do
		if object.Parent then UIAnimator.Clear(object) end
	end
	for object, color in pairs(originalTextColors) do
		if object.Parent and (object:IsA("TextLabel") or object:IsA("TextButton")) then object.TextColor3 = color end
	end
	table.clear(originalTextColors)
	table.clear(animatedTargets)
	table.clear(animatedTargetSet)
end

local function setText(names: {string}, text: string, animate: boolean?)
	local object = findRevealElement(names)
	if not object or not (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then return end
	if animate and object.Text ~= text then
		track(object)
		UIAnimator.FadeText(object, text)
	else
		object.Text = text
	end
end

local function setVisible(names: {string}, visible: boolean)
	local object = if table.find(names, "RevealScreen") then findNamed(gui, names) else findRevealElement(names)
	if object and object:IsA("GuiObject") then object.Visible = visible end
end

local function playSound(name: string)
	if soundController and type(soundController.Play) == "function" then soundController.Play(name) end
end

local function pulseWithScale(object: GuiObject, scale: number, badgeSlam: boolean?)
	object:SetAttribute("UIAnimatorPulseScale", scale)
	if badgeSlam then
		local config = Config.UI.BadgeSlam
		object:SetAttribute("UIAnimatorPulseStyle", config.Style)
		object:SetAttribute("UIAnimatorPulseDirection", config.Direction)
		object:SetAttribute("UIAnimatorPulseSettleStyle", config.SettleStyle)
		object:SetAttribute("UIAnimatorPulseSettleDirection", config.SettleDirection)
	end
	UIAnimator.Pulse(object)
	object:SetAttribute("UIAnimatorPulseScale", nil)
	object:SetAttribute("UIAnimatorPulseStyle", nil)
	object:SetAttribute("UIAnimatorPulseDirection", nil)
	object:SetAttribute("UIAnimatorPulseSettleStyle", nil)
	object:SetAttribute("UIAnimatorPulseSettleDirection", nil)
end

local function rarityBonus(rarity: string): number
	if rarity == Config.Rarity.Uncommon then return Config.Scoring.Uncommon end
	if rarity == Config.Rarity.Rare then return Config.Scoring.Rare end
	if rarity == Config.Rarity.Legendary then return Config.Scoring.Legendary end
	return 0
end

local function resultBreakdown(result: {[string]: any})
	local valid = result.valid == true
	local rarity = if type(result.rarity) == "string" then result.rarity else Config.Rarity.None
	local validPoints = if valid then Config.Scoring.Valid else 0
	local rarityPoints = if valid then rarityBonus(rarity) else 0
	local rulePoints = if result.ruleCorrect == true then Config.Scoring.Rule else 0
	return valid, rarity, validPoints, rarityPoints, rulePoints, validPoints + rarityPoints + rulePoints
end

local function setBadge(names: {string}, text: string, visible: boolean, color: Color3?): GuiObject?
	local badge = findRevealElement(names)
	if not badge or not badge:IsA("GuiObject") then return nil end
	badge.Visible = visible
	local label: Instance? = if badge:IsA("TextLabel") or badge:IsA("TextButton") then badge else badge:FindFirstChildWhichIsA("TextLabel", true)
	if label and (label:IsA("TextLabel") or label:IsA("TextButton")) then
		label.Text = text
		if color then
			if originalTextColors[label] == nil then originalTextColors[label] = label.TextColor3 end
			label.TextColor3 = color
		end
	end
	return badge
end

local function setRarityBadge(badge: GuiObject?, rarity: string, valid: boolean): GuiObject?
	if not badge then return nil end
	if not valid or rarity == Config.Rarity.None then
		badge.Visible = false
		return badge
	end
	local text = rarity
	if rarity == Config.Rarity.Uncommon then
		text = string.format("UNCOMMON +%d", Config.Scoring.Uncommon)
	elseif rarity == Config.Rarity.Rare then
		text = string.format("RARE +%d", Config.Scoring.Rare)
	elseif rarity == Config.Rarity.Legendary then
		text = string.format("✨ LEGENDARY +%d ✨", Config.Scoring.Legendary)
	end
	local color = if rarity == Config.Rarity.Legendary then Config.Podium.LocalHighlightColor else nil
	setBadge({ "RarityBadge", "RarityLabel", "ResultRarity" }, text, true, color)
	return badge
end

local function stopLegendaryLoop()
	legendaryLoopToken += 1
	if activeLegendarySparkle and activeLegendarySparkle.Parent then
		activeLegendarySparkle.Visible = false
		UIAnimator.Clear(activeLegendarySparkle)
	end
	activeLegendarySparkle = nil
end

local function pulseLegendarySparkle(token: number)
	local sparkle = findRevealElement({ "LegendarySparkle", "Sparkle" })
	if not sparkle or not sparkle:IsA("GuiObject") then return end
	sparkle.Visible = true
	activeLegendarySparkle = sparkle
	track(sparkle)
	UIAnimator.Pulse(sparkle)
	task.delay(Config.UI.PopIn.Time, function()
		if token == legendaryLoopToken and sparkle.Parent then sparkle.Visible = false end
	end)
end

local function startLegendaryLoop(badge: GuiObject)
	stopLegendaryLoop()
	local token = legendaryLoopToken
	if Config.UI.ReducedMotion or Config.UI.Enabled ~= true then return end
	local interval = Config.UI.PopIn.Time + Config.UI.Stagger.Max
	local function repeatPulse()
		task.delay(interval, function()
			if token ~= legendaryLoopToken or not badge.Parent or not badge.Visible then return end
			pulseWithScale(badge, Config.UI.LegendaryPulse.Scale)
			pulseLegendarySparkle(token)
			repeatPulse()
		end)
	end
	track(badge)
	pulseWithScale(badge, Config.UI.LegendaryPulse.Scale)
	pulseLegendarySparkle(token)
	repeatPulse()
end

local function clearResultRows()
	for _, row in ipairs(resultRows) do
		if row.Parent then
			UIAnimator.Clear(row)
			row:Destroy()
		end
	end
	table.clear(resultRows)
end

local function makeResultRow(result: {[string]: any}, index: number, practice: boolean)
	local template = findRevealElement({ "ResultRowTemplate" }) or findNamed(gui, { "ResultRowTemplate" })
	local container = findRevealElement({ "ResultsList" })
	if not template or not template:IsA("GuiObject") or not container then return end
	local row = template:Clone()
	row.Name = "ResultRow_" .. tostring(result.id or index)
	row.Visible = true
	row.LayoutOrder = index
	row.Parent = container
	table.insert(resultRows, row)
	track(row)

	local valid, rarity, validPoints, _, rulePoints = resultBreakdown(result)
	local cardText = if result.cardName then tostring(result.cardName) else "No card locked"
	local icon = if type(result.cardIcon) == "string" then result.cardIcon .. " " else ""
	local nameLabel = findNamed(row, { "NameLabel", "PlayerNameLabel" })
	if nameLabel and (nameLabel:IsA("TextLabel") or nameLabel:IsA("TextButton")) then nameLabel.Text = tostring(result.name or "") end
	local cardLabel = findNamed(row, { "CardLabel", "CardNameLabel" })
	if cardLabel and (cardLabel:IsA("TextLabel") or cardLabel:IsA("TextButton")) then cardLabel.Text = icon .. cardText end
	local validBadge = findNamed(row, { "ValidBadge", "ValidityLabel" })
	if validBadge and validBadge:IsA("GuiObject") then
		validBadge.Visible = true
		local label = if validBadge:IsA("TextLabel") or validBadge:IsA("TextButton") then validBadge else validBadge:FindFirstChildWhichIsA("TextLabel", true)
		if label and (label:IsA("TextLabel") or label:IsA("TextButton")) then
			label.Text = if valid then string.format("VALID +%d", validPoints) else "INVALID"
		end
	end
	local rarityBadge = findNamed(row, { "RarityBadge", "RarityLabel" })
	if rarityBadge and rarityBadge:IsA("GuiObject") then
		local rarityText = if valid and rarity ~= Config.Rarity.None then rarity else ""
		if rarity == Config.Rarity.Uncommon then rarityText = string.format("UNCOMMON +%d", Config.Scoring.Uncommon) end
		if rarity == Config.Rarity.Rare then rarityText = string.format("RARE +%d", Config.Scoring.Rare) end
		if rarity == Config.Rarity.Legendary then rarityText = string.format("✨ LEGENDARY +%d ✨", Config.Scoring.Legendary) end
		rarityBadge.Visible = valid and rarity ~= Config.Rarity.None
		local label = if rarityBadge:IsA("TextLabel") or rarityBadge:IsA("TextButton") then rarityBadge else rarityBadge:FindFirstChildWhichIsA("TextLabel", true)
		if label and (label:IsA("TextLabel") or label:IsA("TextButton")) then label.Text = rarityText end
	end
	local ruleBadge = findNamed(row, { "RuleBadge", "RuleResultLabel" })
	if ruleBadge and ruleBadge:IsA("GuiObject") then
		ruleBadge.Visible = true
		local label = if ruleBadge:IsA("TextLabel") or ruleBadge:IsA("TextButton") then ruleBadge else ruleBadge:FindFirstChildWhichIsA("TextLabel", true)
		if label and (label:IsA("TextLabel") or label:IsA("TextButton")) then
			label.Text = if result.ruleCorrect == true then string.format("RULE +%d", rulePoints) else "WRONG RULE"
		end
	end
	local pointsLabel = findNamed(row, { "PointsLabel", "ResultPointsLabel" })
	if pointsLabel and (pointsLabel:IsA("TextLabel") or pointsLabel:IsA("TextButton")) then
		pointsLabel.Text = if practice then "0 POINTS" else string.format("+%d", tonumber(result.points) or 0)
	end
end

local function populateResults(results: any, practice: boolean)
	clearResultRows()
	if type(results) ~= "table" then return end
	local sorted = table.clone(results)
	table.sort(sorted, function(left, right)
		local leftPoints = tonumber(left.points) or 0
		local rightPoints = tonumber(right.points) or 0
		if leftPoints ~= rightPoints then return leftPoints > rightPoints end
		return tostring(left.name or "") < tostring(right.name or "")
	end)
	for index, result in ipairs(sorted) do
		if type(result) == "table" then makeResultRow(result, index, practice) end
	end
	UIAnimator.Stagger(resultRows :: {Instance})
end

local function localResult(results: any): {[string]: any}?
	if type(results) ~= "table" or not localParticipantId then return nil end
	for _, result in ipairs(results) do
		if type(result) == "table" and result.id == localParticipantId then return result end
	end
	return nil
end

local function showValidBadge(result: {[string]: any}, token: number)
	local valid, _, validPoints = resultBreakdown(result)
	local badge = setBadge({ "ValidBadge", "ValidityLabel", "CardValidity" }, if valid then string.format("VALID +%d", validPoints) else "INVALID", true)
	if badge then
		track(badge)
		pulseWithScale(badge, Config.UI.BadgeSlam.Scale, true)
		if not valid then
			task.delay(Config.UI.Pulse.Time + Config.UI.Stagger.Step, function()
				if token == animationToken and badge.Parent then UIAnimator.Shake(badge) end
			end)
		end
	end
end

local function showRuleBadge(result: {[string]: any}, token: number)
	local _, _, _, _, rulePoints = resultBreakdown(result)
	local correct = result.ruleCorrect == true
	local badge = setBadge({ "RuleBadge", "RuleResultLabel", "RuleCorrectness" }, if correct then string.format("RULE +%d", rulePoints) else "WRONG RULE", true)
	if badge then
		track(badge)
		pulseWithScale(badge, Config.UI.BadgeSlam.Scale, true)
		if not correct then
			task.delay(Config.UI.Pulse.Time + Config.UI.Stagger.Step, function()
				if token == animationToken and badge.Parent then UIAnimator.Shake(badge) end
			end)
		end
	end
	playSound(if correct then "Correct" else "Wrong")
end

local function runRevealSteps(payload: {[string]: any}, token: number)
	local result = localResult(payload.results)
	local ruleLabel = findRevealElement({ "RuleReveal", "CorrectRuleLabel", "RuleTextLabel" })
	if ruleLabel and (ruleLabel:IsA("TextLabel") or ruleLabel:IsA("TextButton")) then
		track(ruleLabel)
		ruleLabel.Text = string.format("THE RULE: %s", tostring(payload.ruleText or ""))
		UIAnimator.Open(ruleLabel)
	end
	if not result then return end

	local valid, rarity, _, _, _, hypotheticalTotal = resultBreakdown(result)
	task.wait(Config.UI.Reveal.StageDelay)
	if token ~= animationToken then return end
	showValidBadge(result, token)

	task.wait(Config.UI.Reveal.StageDelay)
	if token ~= animationToken then return end
	local rarityBadge = findRevealElement({ "RarityBadge", "RarityLabel", "ResultRarity" })
	if rarityBadge and rarityBadge:IsA("GuiObject") then
		setRarityBadge(rarityBadge, rarity, valid)
		if rarityBadge.Visible then
			track(rarityBadge)
			pulseWithScale(rarityBadge, Config.UI.BadgeSlam.Scale, true)
			if valid and rarity == Config.Rarity.Legendary then
				playSound("Legendary")
				task.delay(Config.UI.Pulse.Time + Config.UI.Stagger.Step, function()
					if token == animationToken and rarityBadge.Parent then startLegendaryLoop(rarityBadge) end
				end)
			else
				playSound("Reveal")
			end
		end
	end

	task.wait(Config.UI.Reveal.StageDelay)
	if token ~= animationToken then return end
	showRuleBadge(result, token)

	task.wait(Config.UI.Reveal.StageDelay)
	if token ~= animationToken then return end
	local pointsLabel = findRevealElement({ "PointsLabel", "RoundPoints" })
	if pointsLabel and (pointsLabel:IsA("TextLabel") or pointsLabel:IsA("TextButton")) then
		pointsLabel.Visible = true
		track(pointsLabel)
		if payload.isPractice == true then
			UIAnimator.FadeText(pointsLabel, "PRACTICE - no points")
			return
		end
		local points = tonumber(result.points) or hypotheticalTotal
		UIAnimator.CountUp(pointsLabel, 0, points, function(value: number): string
			local count = math.floor(value)
			if count == Config.Scoring.MaxRound then return string.format("%d POINTS!", count) end
			return string.format("+%d POINTS", count)
		end)
		if points >= Config.Scoring.MaxRound then
			task.delay(Config.UI.CountUp.Time + Config.UI.Stagger.Step, function()
				if token == animationToken and pointsLabel.Parent then pulseWithScale(pointsLabel, Config.UI.BigPointsPulse.Scale) end
			end)
		end
	end
end

local function closeSkipButton()
	local button = findRevealElement({ "SkipPracticeButton" })
	if button and button:IsA("GuiButton") then
		button.Active = false
		UIAnimator.Close(button)
	end
end

local function sendSkipPractice(button: GuiButton)
	if skipSent or not currentIsPractice then return end
	local remote = remotes.SkipPractice
	if not remote then
		warn(string.format("%s: SkipPractice remote is unavailable", Config.Game.DisplayName))
		return
	end
	skipSent = true
	if button:IsA("TextButton") then button.Text = "Waiting…" end
	button.Active = false
	button.AutoButtonColor = false
	remote:FireServer()
	UIAnimator.Close(button)
end

local function bindSkipButton()
	local button = findRevealElement({ "SkipPracticeButton" })
	if not button or not button:IsA("GuiButton") then return end
	UIAnimator.BindButton(button)
	table.insert(connections, button.Activated:Connect(function() sendSkipPractice(button) end))
end

local function clearRevealScreen()
	stopLegendaryLoop()
	setVisible({ "RevealScreen" }, false)
	setVisible({ "ValidBadge", "ValidityLabel", "CardValidity" }, false)
	setVisible({ "RarityBadge", "RarityLabel", "ResultRarity" }, false)
	setVisible({ "RuleBadge", "RuleResultLabel", "RuleCorrectness" }, false)
	setVisible({ "PointsLabel", "RoundPoints" }, false)
	closeSkipButton()
	local skipButton = findRevealElement({ "SkipPracticeButton" })
	if skipButton then UIAnimator.Clear(skipButton) end
	clearResultRows()
	clearAnimatedTargets()
end

function RevealUI.SetDependencies(uiControllerModule: any, soundControllerModule: any)
	uiController = uiControllerModule
	soundController = soundControllerModule
end

function RevealUI.SetRemotes(remoteMap: {[string]: RemoteEvent})
	remotes = remoteMap
end

function RevealUI.Init(screenGui: ScreenGui)
	for _, connection in ipairs(connections) do connection:Disconnect() end
	table.clear(connections)
	gui = screenGui
	local template = findNamed(gui, { "ResultRowTemplate" })
	if template and template:IsA("GuiObject") then template.Visible = false end
	bindSkipButton()
	clearRevealScreen()
end

function RevealUI.OnMatchStarted(payload: {[string]: any})
	localParticipantId = if type(payload.you) == "string" then payload.you else nil
	animationToken += 1
	revealToken += 1
	legendaryLoopToken += 1
	skipSent = false
	currentIsPractice = false
	clearRevealScreen()
end

function RevealUI.OnRoundStart(_payload: any?)
	animationToken += 1
	revealToken += 1
	stopLegendaryLoop()
	skipSent = false
	currentIsPractice = false
	closeSkipButton()
	clearAnimatedTargets()
end

function RevealUI.OnRoundReveal(payload: {[string]: any})
	if type(payload) ~= "table" then return end
	animationToken += 1
	revealToken += 1
	local token = animationToken
	local thisReveal = revealToken
	currentIsPractice = payload.isPractice == true
	skipSent = false
	stopLegendaryLoop()
	if uiController and type(uiController.Show) == "function" then uiController.Show("Reveal") end
	setVisible({ "RevealScreen" }, true)
	setText({ "RevealTitle" }, string.format("%s — REVEAL", Config.Game.DisplayName), true)
	local result = localResult(payload.results)
	setText({ "RevealCardName", "ResultCardName", "CardNameLabel" }, tostring((result or {}).cardName or "No card locked"), true)
	setText({ "RevealCardIcon", "ResultCardIcon", "CardIconLabel" }, tostring((result or {}).cardIcon or ""), true)
	setText({ "RuleReveal", "CorrectRuleLabel", "RuleTextLabel" }, string.format("THE RULE: %s", tostring(payload.ruleText or "")), false)
	setVisible({ "ValidBadge", "ValidityLabel", "CardValidity" }, false)
	setVisible({ "RarityBadge", "RarityLabel", "ResultRarity" }, false)
	setVisible({ "RuleBadge", "RuleResultLabel", "RuleCorrectness" }, false)
	setVisible({ "PointsLabel", "RoundPoints" }, false)
	populateResults(payload.results, currentIsPractice)

	local skipButton = findRevealElement({ "SkipPracticeButton" })
	if skipButton and skipButton:IsA("GuiButton") then
		if skipButton:IsA("TextButton") then skipButton.Text = "SKIP PRACTICE" end
		skipButton.Active = currentIsPractice
		skipButton.AutoButtonColor = currentIsPractice
		if currentIsPractice then
			skipButton.Visible = true
			UIAnimator.Open(skipButton)
		else
			closeSkipButton()
		end
	end

	task.spawn(function() runRevealSteps(payload, token) end)
	task.spawn(function()
		while thisReveal == revealToken and type(payload.endsAt) == "number" do
			local remaining = payload.endsAt - workspace:GetServerTimeNow()
			if remaining <= 0 then break end
			task.wait(math.min(Config.Network.RemoteRateLimit, remaining))
		end
		if thisReveal == revealToken then
			stopLegendaryLoop()
			closeSkipButton()
		end
	end)
end

function RevealUI.OnMatchEnded(_payload: any?)
	animationToken += 1
	revealToken += 1
	legendaryLoopToken += 1
	skipSent = false
	currentIsPractice = false
	localParticipantId = nil
	clearRevealScreen()
end

return RevealUI

```

## ScoreboardUI

```luau
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UIAnimator = require(script.Parent:WaitForChild("UIAnimator"))
local ScoreboardUI = {}

local gui: ScreenGui? = nil
local scoreList: GuiObject? = nil
local rowTemplate: GuiObject? = nil
local localParticipantId: string? = nil
local rowsById: {[string]: GuiObject} = {}
local detachedLayout: UIListLayout? = nil
local renderToken = 0

local function findNamed(root: Instance?, names: {string}): Instance?
	if not root then return nil end
	for _, name in ipairs(names) do
		local object = root:FindFirstChild(name, true)
		if object then return object end
	end
	return nil
end

local function setText(root: Instance, names: {string}, text: string): Instance?
	local object = findNamed(root, names)
	if object and (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then
		object.Text = text
		return object
	end
	return nil
end

local function clearRows()
	for participantId, row in pairs(rowsById) do
		if row.Parent then
			UIAnimator.Clear(row)
			row:Destroy()
		end
		rowsById[participantId] = nil
	end
end

local function applyLocalHighlight(row: GuiObject, isLocal: boolean)
	if row:GetAttribute("ScoreboardBaseColor") == nil then row:SetAttribute("ScoreboardBaseColor", row.BackgroundColor3) end
	local baseColor = row:GetAttribute("ScoreboardBaseColor")
	if typeof(baseColor) == "Color3" then
		row.BackgroundColor3 = if isLocal then Config.Podium.LocalHighlightBackgroundColor else baseColor
	end
	local stroke = row:FindFirstChildWhichIsA("UIStroke", true)
	if stroke then
		stroke.Thickness = if isLocal then 2 else 1
		stroke.Color = if isLocal then Config.Podium.LocalHighlightColor else Config.Podium.DefaultStrokeColor
	end
end

local function copyAndSort(standings: any): {any}
	local result = {}
	if type(standings) ~= "table" then return result end
	for _, entry in ipairs(standings) do
		if type(entry) == "table" and type(entry.id) == "string" then table.insert(result, entry) end
	end
	table.sort(result, function(left, right)
		local leftScore = tonumber(left.score) or 0
		local rightScore = tonumber(right.score) or 0
		if leftScore ~= rightScore then return leftScore > rightScore end
		local leftRank = tonumber(left.rank) or math.huge
		local rightRank = tonumber(right.rank) or math.huge
		if leftRank ~= rightRank then return leftRank < rightRank end
		return tostring(left.name or "") < tostring(right.name or "")
	end)
	return result
end

local function rowHeightScale(parent: GuiObject): number
	if not rowTemplate then return Config.UI.Stagger.Step end
	local height = parent.AbsoluteSize.Y
	if height <= 0 then height = gui and gui.AbsoluteSize.Y or 0 end
	local size = rowTemplate.Size.Y
	if size.Scale > 0 then return size.Scale end
	if height > 0 then return size.Offset / height end
	return Config.UI.Stagger.Step
end

local function targetPosition(index: number, row: GuiObject): UDim2
	local parent = row.Parent
	if not parent or not parent:IsA("GuiObject") or not rowTemplate then return row.Position end
	local height = parent.AbsoluteSize.Y
	if height <= 0 then height = gui and gui.AbsoluteSize.Y or 1 end
	local rowHeight = rowHeightScale(parent)
	local paddingScale = 0
	if detachedLayout then
		paddingScale = detachedLayout.Padding.Scale + detachedLayout.Padding.Offset / math.max(height, 1)
	end
	local y = (index - 1) * (rowHeight + paddingScale)
	return UDim2.new(rowTemplate.Position.X.Scale, rowTemplate.Position.X.Offset, y, 0)
end

local function updateRow(row: GuiObject, entry: {[string]: any}, rank: number): (Instance?, number)
	row.LayoutOrder = rank
	row.Visible = true
	setText(row, { "RankLabel", "PlaceLabel" }, tostring(tonumber(entry.rank) or rank))
	setText(row, { "NameLabel", "PlayerNameLabel" }, tostring(entry.name or ""))
	local oldScore = tonumber(row:GetAttribute("ScoreValue")) or 0
	local score = tonumber(entry.score) or 0
	local scoreLabel = setText(row, { "ScoreLabel", "PointsLabel" }, tostring(score))
	row:SetAttribute("ScoreValue", score)
	applyLocalHighlight(row, entry.id == localParticipantId)
	return scoreLabel, oldScore
end

function ScoreboardUI.Init(screenGui: ScreenGui)
	clearRows()
	scoreList = nil
	rowTemplate = nil
	detachedLayout = nil
	gui = screenGui
	local root = findNamed(gui, { "MatchHUD" }) or gui
	local list = findNamed(root, { "ScoreList" })
	local template = findNamed(gui, { "ScoreRowTemplate" })
	if list and list:IsA("GuiObject") then scoreList = list end
	if template and template:IsA("GuiObject") then
		rowTemplate = template
		rowTemplate.Visible = false
	end
	if not scoreList or not rowTemplate then
		warn(string.format("%s: ScoreboardUI requires MatchHUD.ScoreList and ScoreRowTemplate", Config.Game.DisplayName))
		return
	end
	local title = setText(screenGui, { "ScoreboardTitle", "ScoreListTitle" }, string.format("%s — STANDINGS", Config.Game.DisplayName))
	if title then UIAnimator.FadeText(title, title.Text) end
	detachedLayout = scoreList:FindFirstChildWhichIsA("UIListLayout")
	if detachedLayout then
		detachedLayout.SortOrder = Enum.SortOrder.LayoutOrder
		detachedLayout.Enabled = false
	else
		warn(string.format("%s: ScoreList has no UIListLayout; rows will still be placed manually", Config.Game.DisplayName))
	end
end

function ScoreboardUI.OnMatchStarted(payload: {[string]: any})
	localParticipantId = if type(payload.you) == "string" then payload.you else nil
end

function ScoreboardUI.OnScoreUpdate(payload: {[string]: any})
	if not scoreList or not rowTemplate or type(payload) ~= "table" then return end
	local standings = copyAndSort(payload.standings)
	if #standings == 0 then return end
	renderToken += 1
	local token = renderToken
	local validIds: {[string]: boolean} = {}
	for _, entry in ipairs(standings) do validIds[entry.id] = true end

	for participantId, row in pairs(rowsById) do
		if not validIds[participantId] then
			rowsById[participantId] = nil
			if row.Parent then
				UIAnimator.Close(row, false, function()
					if row.Parent then row:Destroy() end
				end)
			end
		end
	end

	local movingRows: {Instance} = {}
	local positionTargets: {[Instance]: {From: UDim2, To: UDim2}} = {}
	local newRows: {GuiObject} = {}
	for index, entry in ipairs(standings) do
		local row = rowsById[entry.id]
		local isNew = row == nil
		local oldPosition: UDim2? = nil
		if not row then
			row = rowTemplate:Clone()
			row.Name = "ScoreRow_" .. entry.id
			row.Visible = true
			row.Parent = scoreList
			row.Position = targetPosition(index, row)
			rowsById[entry.id] = row
			table.insert(newRows, row)
		else
			oldPosition = row.Position
		end
		local scoreLabel, oldScore = updateRow(row, entry, index)
		local score = tonumber(entry.score) or 0
		local destination = targetPosition(index, row)
		if not isNew and oldPosition and oldPosition ~= destination then
			table.insert(movingRows, row)
			positionTargets[row] = { From = oldPosition, To = destination }
		else
			row.Position = destination
		end
		if scoreLabel and score > oldScore then
			local animatedScoreLabel = scoreLabel
			UIAnimator.CountUp(animatedScoreLabel, oldScore, score)
			task.delay(Config.UI.CountUp.Time + Config.UI.Stagger.Step, function()
				if token == renderToken and animatedScoreLabel.Parent then UIAnimator.Pulse(animatedScoreLabel) end
			end)
		end
	end

	if #movingRows > 0 then
		UIAnimator.Stagger(movingRows, {
			PositionTargets = positionTargets,
			PositionDuration = Config.UI.CardTween.Time,
			PositionStyle = Config.UI.CardTween.Style,
			PositionDirection = Config.UI.CardTween.Direction,
			Step = Config.UI.Stagger.Step,
		})
	end
	for _, row in ipairs(newRows) do
		UIAnimator.Open(row)
	end
end

function ScoreboardUI.OnMatchEnded(_payload: any?)
	renderToken += 1
	clearRows()
	localParticipantId = nil
end

return ScoreboardUI

```

## PodiumUI

```luau
--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UIAnimator = require(script.Parent:WaitForChild("UIAnimator"))
local PodiumUI = {}

local gui: ScreenGui? = nil
local uiController: any = nil
local soundController: any = nil
local remotes: {[string]: RemoteEvent} = {}
local connections: {RBXScriptConnection} = {}
local rowClones: {GuiObject} = {}
local confettiParticles: {GuiObject} = {}
local animatedTargets: {Instance} = {}
local animatedTargetSet: {[Instance]: boolean} = {}
local basePlacePositions: {[GuiObject]: UDim2} = {}
local winnerNameLabel: TextLabel? = nil
local winnerBaseColor: Color3? = nil
local localParticipantId: string? = nil
local currentMode: string? = nil
local canPlayAgain = false
local choiceSent = false
local riseToken = 0
local timerToken = 0
local confettiToken = 0
local winnerPulseToken = 0
local random = Random.new()

local function findNamed(root: Instance?, names: {string}): Instance?
	if not root then return nil end
	if table.find(names, root.Name) then return root end
	for _, name in ipairs(names) do
		local found = root:FindFirstChild(name, true)
		if found then return found end
	end
	return nil
end

local function podiumScreen(): Instance?
	return findNamed(gui, { "PodiumScreen", "Podium" }) or gui
end

local function findPodiumElement(names: {string}): Instance?
	return findNamed(podiumScreen(), names)
end

local function track(object: Instance?)
	if object and not animatedTargetSet[object] then
		animatedTargetSet[object] = true
		table.insert(animatedTargets, object)
	end
end

local function clearAnimatedTargets()
	for _, object in ipairs(animatedTargets) do
		if object.Parent then UIAnimator.Clear(object) end
	end
	table.clear(animatedTargets)
	table.clear(animatedTargetSet)
end

local function setText(root: Instance?, names: {string}, text: string, animate: boolean?)
	local object = findNamed(root, names)
	if not object and root and (root:IsA("TextLabel") or root:IsA("TextButton") or root:IsA("TextBox")) then object = root end
	if not object or not (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then return nil end
	if animate and object.Text ~= text then
		track(object)
		UIAnimator.FadeText(object, text)
	else
		object.Text = text
	end
	return object
end

local function setPodiumText(names: {string}, text: string, animate: boolean?)
	return setText(podiumScreen(), names, text, animate)
end

local function setVisible(names: {string}, visible: boolean)
	local object = findPodiumElement(names)
	if object and object:IsA("GuiObject") then object.Visible = visible end
end

local function setButtonEnabled(button: GuiButton?, enabled: boolean)
	if button then
		button.Active = enabled
		button.AutoButtonColor = enabled
	end
end

local function playSound(name: string)
	if soundController and type(soundController.Play) == "function" then soundController.Play(name) end
end

local function clearConnections()
	for _, connection in ipairs(connections) do connection:Disconnect() end
	table.clear(connections)
end

local function clearRows()
	for _, row in ipairs(rowClones) do
		if row.Parent then
			UIAnimator.Clear(row)
			row:Destroy()
		end
	end
	table.clear(rowClones)
end

local function clearConfetti()
	confettiToken += 1
	for _, particle in ipairs(confettiParticles) do
		if particle.Parent then
			UIAnimator.Clear(particle)
			particle:Destroy()
		end
	end
	table.clear(confettiParticles)
end

local function getSortedStandings(standings: any): {any}
	local result = {}
	if type(standings) ~= "table" then return result end
	for _, entry in ipairs(standings) do
		if type(entry) == "table" and type(entry.id) == "string" then table.insert(result, entry) end
	end
	table.sort(result, function(left, right)
		local leftRank = tonumber(left.rank) or math.huge
		local rightRank = tonumber(right.rank) or math.huge
		if leftRank ~= rightRank then return leftRank < rightRank end
		local leftScore = tonumber(left.score) or 0
		local rightScore = tonumber(right.score) or 0
		if leftScore ~= rightScore then return leftScore > rightScore end
		return tostring(left.name or "") < tostring(right.name or "")
	end)
	return result
end

local function fillPlace(rank: number, entry: {[string]: any}?)
	local place = findPodiumElement({ "Place" .. tostring(rank) })
	if not place or not place:IsA("GuiObject") then return end
	place.Visible = entry ~= nil
	if not entry then return end
	track(place)
	setText(place, { "NameLabel", "PlayerNameLabel", "NameText" }, tostring(entry.name or ""))
	setText(place, { "ScoreLabel", "PointsLabel", "ScoreText" }, tostring(tonumber(entry.score) or 0))
	setText(place, { "RankLabel", "PlaceLabel" }, tostring(tonumber(entry.rank) or rank))
	if place:IsA("TextLabel") or place:IsA("TextButton") then place.Text = tostring(entry.name or "") end
	local stroke = place:FindFirstChildWhichIsA("UIStroke", true)
	if stroke then
		local isLocal = entry.id == localParticipantId
		stroke.Color = if isLocal then Config.Podium.LocalHighlightColor else Config.Podium.DefaultStrokeColor
		stroke.Thickness = if isLocal then 3 else 1
	end
end

local function capturePlacePosition(place: GuiObject): UDim2
	local base = basePlacePositions[place]
	if not base then
		base = place.Position
		basePlacePositions[place] = base
	end
	return base
end

local function risePlaces(token: number)
	local placeNames = { "Place3", "Place2", "Place1" }
	local objects: {Instance} = {}
	local positionTargets: {[Instance]: {From: UDim2, To: UDim2}} = {}
	for _, name in ipairs(placeNames) do
		local place = findPodiumElement({ name })
		if place and place:IsA("GuiObject") and place.Visible then
			local target = capturePlacePosition(place)
			local from = UDim2.new(target.X.Scale, target.X.Offset, target.Y.Scale, target.Y.Offset + Config.Podium.RiseOffset)
			table.insert(objects, place)
			positionTargets[place] = { From = from, To = target }
		end
	end
	local stagger = Config.UI.Stagger.Max / 2
	UIAnimator.Stagger(objects, {
		Step = stagger,
		Max = Config.UI.Stagger.Max,
		PositionTargets = positionTargets,
		PositionDuration = Config.UI.Podium.RiseTime,
		PositionStyle = Config.UI.PopIn.Style,
		PositionDirection = Config.UI.PopIn.Direction,
	})
	for _, object in ipairs(objects) do track(object) end
	if token ~= riseToken then
		for _, object in ipairs(objects) do UIAnimator.Clear(object) end
	end
end

local function populateFullStandings(standings: {any})
	clearRows()
	local list = findPodiumElement({ "FullStandings" })
	local template = findNamed(gui, { "FullStandingRowTemplate", "StandingRowTemplate" })
	if not list or not list:IsA("GuiObject") or not template or not template:IsA("GuiObject") then
		warn(string.format("%s: PodiumUI requires PodiumScreen.FullStandings and FullStandingRowTemplate", Config.Game.DisplayName))
		return
	end
	for index, entry in ipairs(standings) do
		local row = template:Clone()
		row.Name = "StandingRow_" .. entry.id
		row.Visible = true
		row.LayoutOrder = index
		row.Parent = list
		table.insert(rowClones, row)
		track(row)
		setText(row, { "RankLabel", "PlaceLabel" }, tostring(tonumber(entry.rank) or index))
		setText(row, { "NameLabel", "PlayerNameLabel" }, tostring(entry.name or ""))
		setText(row, { "ScoreLabel", "PointsLabel" }, tostring(tonumber(entry.score) or 0))
		local stroke = row:FindFirstChildWhichIsA("UIStroke", true)
		local isLocal = entry.id == localParticipantId
		if isLocal then row.BackgroundColor3 = Config.Podium.LocalHighlightBackgroundColor end
		if stroke then
			stroke.Color = if isLocal then Config.Podium.LocalHighlightColor else Config.Podium.DefaultStrokeColor
			stroke.Thickness = if isLocal then 2 else 1
		end
	end
	UIAnimator.Stagger(rowClones :: {Instance})
end

local function startConfetti(token: number)
	local winner = findPodiumElement({ "Place1" })
	local container = findPodiumElement({ "ConfettiContainer" })
	local template = findNamed(gui, { "ConfettiParticleTemplate" })
	if not winner or not winner:IsA("GuiObject") or not container or not container:IsA("GuiObject") or not template or not template:IsA("GuiObject") then return end
	local containerPosition = container.AbsolutePosition
	local winnerCenter = winner.AbsolutePosition + winner.AbsoluteSize / 2
	local origin = winnerCenter - containerPosition
	local positions: {[Instance]: {From: UDim2, To: UDim2}} = {}
	for _ = 1, Config.Podium.ConfettiCount do
		if token ~= confettiToken then return end
		local particle = template:Clone()
		particle.Visible = true
		particle.AnchorPoint = Config.UI.Values.CenterAnchor
		particle.Position = UDim2.fromOffset(origin.X, origin.Y)
		particle.Rotation = random:NextNumber(-Config.Podium.ConfettiRotation, Config.Podium.ConfettiRotation)
		particle.Parent = container
		table.insert(confettiParticles, particle)
		track(particle)
		local destination = UDim2.fromOffset(
			origin.X + random:NextNumber(-Config.Podium.ConfettiHorizontalSpread, Config.Podium.ConfettiHorizontalSpread),
			origin.Y + random:NextNumber(0, Config.Podium.ConfettiVerticalTravel)
		)
		positions[particle] = { From = particle.Position, To = destination }
	end
	UIAnimator.Stagger(confettiParticles :: {Instance}, {
		PositionTargets = positions,
		PositionDuration = Config.UI.Podium.ConfettiDuration,
		PositionStyle = Config.UI.CardTween.Style,
		PositionDirection = Config.UI.CardTween.Direction,
		Step = Config.UI.Stagger.MobileStep,
		Max = Config.UI.Stagger.Max,
	})
	task.delay(Config.UI.Podium.ConfettiDuration + Config.UI.Stagger.Max, function()
		if token ~= confettiToken then return end
		for _, particle in ipairs(confettiParticles) do
			if particle.Parent then
				UIAnimator.Clear(particle)
				particle:Destroy()
			end
		end
		table.clear(confettiParticles)
	end)
end

local function startCountdown(endsAt: number)
	timerToken += 1
	local token = timerToken
	local lastSecond: number? = nil
	task.spawn(function()
		while token == timerToken do
			local remaining = math.max(0, endsAt - workspace:GetServerTimeNow())
			local second = math.ceil(remaining)
			if second ~= lastSecond then
				lastSecond = second
				setPodiumText({ "PodiumCountdown", "CountdownLabel", "TimerLabel" }, string.format("ENDING IN %d", second), true)
			end
			if remaining <= 0 then break end
			task.wait(math.min(Config.Podium.CountdownRefreshInterval, remaining))
		end
	end)
end

local function setChoiceButtonsEnabled(enabled: boolean)
	local againButton = findPodiumElement({ "PlayAgainButton", "AgainButton" })
	local leaveButton = findPodiumElement({ "LeaveButton", "PlayAgainLeaveButton", "PodiumLeaveButton", "LeaveMatchButton" })
	if againButton and againButton:IsA("GuiButton") then setButtonEnabled(againButton, enabled and canPlayAgain) end
	if leaveButton and leaveButton:IsA("GuiButton") then setButtonEnabled(leaveButton, enabled) end
end

local function stopWinnerPulse()
	winnerPulseToken += 1
	if winnerNameLabel and winnerBaseColor then winnerNameLabel.TextColor3 = winnerBaseColor end
	winnerNameLabel = nil
	winnerBaseColor = nil
end

local function startWinnerPulse()
	stopWinnerPulse()
	local place = findPodiumElement({ "Place1" })
	local nameLabel = if place then findNamed(place, { "NameLabel", "PlayerNameLabel", "NameText" }) else nil
	if not nameLabel or not nameLabel:IsA("TextLabel") then return end
	winnerNameLabel = nameLabel
	winnerBaseColor = nameLabel.TextColor3
	nameLabel.TextColor3 = Config.Podium.LocalHighlightColor
	track(nameLabel)
	if Config.UI.ReducedMotion or Config.UI.Enabled ~= true then return end
	local token = winnerPulseToken
	local interval = Config.UI.PopIn.Time + Config.UI.Stagger.Max
	local function loop()
		task.delay(interval, function()
			if token ~= winnerPulseToken or not nameLabel.Parent or not nameLabel.Visible then return end
			UIAnimator.Pulse(nameLabel)
			loop()
		end)
	end
	UIAnimator.Pulse(nameLabel)
	loop()
end

local function setChoiceButtonsVisible(visible: boolean)
	local again = findPodiumElement({ "PlayAgainButton", "AgainButton" })
	local leave = findPodiumElement({ "LeaveButton", "PlayAgainLeaveButton", "PodiumLeaveButton", "LeaveMatchButton" })
	if again and again:IsA("GuiButton") then again.Visible = visible and canPlayAgain end
	if leave and leave:IsA("GuiButton") then leave.Visible = visible end
	if visible then
		local buttons: {Instance} = {}
		if again and again:IsA("GuiButton") and canPlayAgain then track(again); table.insert(buttons, again) end
		if leave and leave:IsA("GuiButton") then track(leave); table.insert(buttons, leave) end
		UIAnimator.Stagger(buttons, { Step = Config.UI.Stagger.Max / 2, Max = Config.UI.Stagger.Max })
	end
end

local function choose(choice: string)
	if choiceSent or (choice == "Again" and not canPlayAgain) then return end
	local remote = remotes.PlayAgainChoice
	if not remote then
		warn(string.format("%s: PlayAgainChoice remote is unavailable", Config.Game.DisplayName))
		return
	end
	choiceSent = true
	remote:FireServer({ choice = choice })
	local chosenNames = if choice == "Again" then { "PlayAgainButton", "AgainButton" } else { "LeaveButton", "PlayAgainLeaveButton", "PodiumLeaveButton", "LeaveMatchButton" }
	local chosen = findPodiumElement(chosenNames)
	if chosen and chosen:IsA("TextButton") then
		track(chosen)
		setButtonEnabled(chosen, false)
		chosen.Text = "Waiting…"
		UIAnimator.Pulse(chosen)
	end
	setChoiceButtonsEnabled(false)
end

local function bindButtons()
	local againButton = findPodiumElement({ "PlayAgainButton", "AgainButton" })
	if againButton and againButton:IsA("GuiButton") then
		UIAnimator.BindButton(againButton)
		table.insert(connections, againButton.Activated:Connect(function()
			if not choiceSent then playSound("Click"); choose("Again") end
		end))
	end
	local leaveButton = findPodiumElement({ "LeaveButton", "PlayAgainLeaveButton", "PodiumLeaveButton", "LeaveMatchButton" })
	if leaveButton and leaveButton:IsA("GuiButton") then
		UIAnimator.BindButton(leaveButton)
		table.insert(connections, leaveButton.Activated:Connect(function()
			if not choiceSent then playSound("Click"); choose("Leave") end
		end))
	end
end

function PodiumUI.SetDependencies(uiControllerModule: any, soundControllerModule: any)
	uiController = uiControllerModule
	soundController = soundControllerModule
end

function PodiumUI.SetRemotes(remoteMap: {[string]: RemoteEvent})
	remotes = remoteMap
end

function PodiumUI.Init(screenGui: ScreenGui)
	clearConnections()
	clearRows()
	clearConfetti()
	clearAnimatedTargets()
	gui = screenGui
	local template = findNamed(gui, { "FullStandingRowTemplate", "StandingRowTemplate" })
	if template and template:IsA("GuiObject") then template.Visible = false end
	local confettiTemplate = findNamed(gui, { "ConfettiParticleTemplate" })
	if confettiTemplate and confettiTemplate:IsA("GuiObject") then confettiTemplate.Visible = false end
	bindButtons()
	setChoiceButtonsVisible(false)
end

function PodiumUI.OnMatchStarted(payload: {[string]: any})
	if type(payload) ~= "table" then return end
	localParticipantId = if type(payload.you) == "string" then payload.you else nil
	currentMode = if type(payload.mode) == "string" then payload.mode else nil
	choiceSent = false
	timerToken += 1
	riseToken += 1
	stopWinnerPulse()
	clearRows()
	clearConfetti()
	clearAnimatedTargets()
end

function PodiumUI.OnPodiumShow(payload: {[string]: any})
	if type(payload) ~= "table" then return end
	choiceSent = false
	timerToken += 1
	clearConfetti()
	canPlayAgain = payload.canPlayAgain == true
	local standings = getSortedStandings(payload.standings)
	setPodiumText({ "PodiumTitle" }, string.format("%s — FINAL STANDINGS", Config.Game.DisplayName), true)
	setPodiumText({ "PlayAgainCaption", "ReturnCaption" }, "You'll return to the pad.", true)
	for rank = 1, 3 do fillPlace(rank, standings[rank]) end
	populateFullStandings(standings)

	local again = findPodiumElement({ "PlayAgainButton", "AgainButton" })
	if again and again:IsA("TextButton") then again.Text = if currentMode == "Bots" then "BACK TO BOT PAD" else "PLAY AGAIN" end
	local leave = findPodiumElement({ "LeaveButton", "PlayAgainLeaveButton", "PodiumLeaveButton", "LeaveMatchButton" })
	if leave and leave:IsA("TextButton") then leave.Text = "LEAVE" end
	setChoiceButtonsEnabled(true)

	if type(payload.endsAt) == "number" then startCountdown(payload.endsAt) end
	playSound("Win")
	riseToken += 1
	local currentRiseToken = riseToken
	risePlaces(currentRiseToken)
	startWinnerPulse()

	local confettiDelay = Config.UI.Stagger.Max + Config.UI.Podium.RiseTime
	confettiToken += 1
	local currentConfettiToken = confettiToken
	task.delay(confettiDelay, function()
		if currentConfettiToken == confettiToken then startConfetti(currentConfettiToken) end
	end)

	task.delay(Config.UI.Stagger.Max + Config.UI.Podium.RiseTime, function()
		if currentRiseToken ~= riseToken then return end
		setChoiceButtonsVisible(true)
	end)
end

function PodiumUI.OnMatchEnded(_payload: any?)
	timerToken += 1
	riseToken += 1
	canPlayAgain = false
	choiceSent = false
	stopWinnerPulse()
	clearRows()
	clearConfetti()
	clearAnimatedTargets()
	setChoiceButtonsVisible(false)
	setVisible({ "PodiumScreen", "Podium" }, false)
	if uiController and type(uiController.Hide) == "function" then uiController.Hide("Podium") end
	localParticipantId = nil
	currentMode = nil
end

return PodiumUI

```
