FIX 13 — COMPLETE SOURCE DELIVERABLE

DIAGNOSIS

F1 — CONFIRMED path-map mismatch, with successful fallback resolution. The provided audit shows GreenPanel and RedPanel actually at RoundScreen.ExamplesPanel.GreenPanel/RedPanel, while the expected paths omitted ExamplesPanel; the unique-name fallback still found them. Paths now match the observed hierarchy in TutorialController.lua:245–246 and RoundUI.lua:2234–2235; GUI_HIERARCHY.md now reflects it. RevealScreen resolution still supports both direct and MatchHUD nesting (TutorialController.lua:273–279).

F2 — PARTIALLY CONFIRMED (static target-resolution robustness), not confirmed as a specific runtime failure. TutorialController.lua:297–333 uses exact configured paths, live RoundUI accessors, and a unique-name fallback; guide-card/option paths use IDs at :335–355. The audit prints actual resolved names, visibility, positions, and sizes at :358–368. These are source-level checks; they do not prove why a prior screenshot lookup failed.

F3 — REFUTED as a current-source defect: NEXT is visible/enabled only when advance == "next" (TutorialController.lua:900–907), and clicks are ignored for other advance types (:1650–1656). Watchdog restoration is likewise restricted to next-advance steps (:1172–1177), and failure fallback uses the same condition (:933–936). The checked source does not establish that an event step exposed NEXT.

F4 — CONFIRMED as a spotlight risk and corrected: unresolved targets now render a non-interactive full-screen dim and call setBlocking(false) (TutorialSpotlight.lua:371–389, :407–419); the initial dim is nonblocking too (:584–594). A resolved, clipped target invokes the scrolling callback (:396–404), while unresolved targets continue to be resolved on render retries and issue a WaitTarget diagnostic (:410–417). Render/show error recovery also explicitly unblocks (:599–610, :637–647).

F5 — PARTIALLY CONFIRMED: current source now implements the requested Review-to-Pick route, but cannot establish that any earlier screenshot showed it failing. Review routes Return's Returning or Browsing focus-state notification back to Pick (TutorialController.lua:1425–1430); RoundUI publishes Returning to listeners at RoundUI.lua:827–833. Review copy and spotlight are in TutorialData.lua:131–135.

F6 — CONFIRMED by the supplied runtime log: both Return clicks were intercepted by TutorialSpotlight.Ring at the button hit location, before its Activated handler. The ring and pointer adornments are disabled in Config.lua (Spotlight Ring=false, Pointer=false), leaving the dim cutout without overlays atop the target. Return diagnostics remain at RoundUI.lua:1813–1854, with stuck-Returning recovery at :835–850.

UNCHANGED: CardView.lua and UIAnimator.lua. Roblox Studio/runtime behavior remains unverified.

Config | ModuleScript | ReplicatedStorage/Shared/Config.lua
```lua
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
	GuiCloseTime = 0.6,
	GrowHold = 1.5,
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
	Focus = {
		Time = 0.35,
		GridHideTime = 0.18,
		GridStep = 0.008,
		ReturnTime = 0.3,
		ExamplesDim = 1,
		MaxHeightFraction = 0.62,
		Padding = 0.04,
		Gap = 12,
		Easing = "Quint",
		Dim = 0.35,
		PopDelay = 0.12,
		MinCardSize = 80,
		UseFocusSlot = true,
		HideHintWhenTight = true,
	},
	TimerPulse = {
		Enabled = true,
		LastSeconds = 5,
	},
	Colors = {
		Text = Color3.new(1, 1, 1),
		Urgent = Color3.fromRGB(255, 95, 95),
	},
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
		HoverEdgePadding = 8,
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
		TutorialPrompt = "Pop",
		TutorialConfirm = "Pop",
		TutorialCoach = "SlideUp",
	},
}

Config.Tutorial = {
	Enabled = true,
	LockPickToGuide = true,
	LockRuleToGuide = true,
	JoinCountdown = 5,
	StartDelay = 1,
	PauseCountdownOnConfirm = false,
	ArenaName = "Arena_0",
	BotCount = 4,
	IntroSeconds = 1,
	NoTimeout = 3600,
	FadeTime = 0.3,
	ShowAvatar = true,
	PrepareTimeout = 1.5,
	ZIndex = {
		Spotlight = 400,
		Prompt = 405,
		Coach = 410,
		Confirm = 420,
		Fade = 430,
	},
	Spotlight = {
		Dim = 0.45,
		DimColor = Color3.new(0, 0, 0),
		Padding = 8,
		Follow = 14,
		FadeTime = 0.2,
		Block = true,
		Interactive = true,
		Instant = false,
		UnblockAfter = 25,
		WaitTarget = 2,
		Ring = false,
		RingColor = Color3.fromRGB(255, 214, 64),
		RingThickness = 3,
		RingCorner = 10,
		RingPulse = 0.8,
		Pointer = false,
		PointerText = "▼",
	},
	Coach = {
		Movable = true,
		Margin = 12,
		MoveTime = 0.25,
		MaxWidth = 520,
	},
	Text = {
		JoinTitle = "Joining tutorial in {s}s",
		JoinSub = "Learn how to play in about a minute.",
		Cancel = "CANCEL",
		ConfirmQuestion = "Skip the tutorial?",
		ConfirmBody = "You can still learn as you play.",
		Yes = "YES, SKIP",
		No = "NO, KEEP IT",
		Skipped = "Tutorial skipped",
		RoundLabel = "TUTORIAL",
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
	CardFocus = false,
	GuiHit = false,
	Tutorial = false,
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
	Enabled = true,
	MasterVolume = 1,
	Debug = false,
	Hover = { Id = "", Volume = 0.35, Speed = 1, SpeedJitter = 0.05, Cooldown = 0.06 },
	Click = { Id = "", Volume = 0.5, Speed = 1, SpeedJitter = 0.03, Cooldown = 0.04 },
	Open = { Id = "", Volume = 0.45, Speed = 1, SpeedJitter = 0.03, Cooldown = 0.08 },
	Close = { Id = "", Volume = 0.4, Speed = 1, SpeedJitter = 0.03, Cooldown = 0.08 },
	Select = { Id = "", Volume = 0.55, Speed = 1, SpeedJitter = 0.04, Cooldown = 0.08 },
	Back = { Id = "", Volume = 0.45, Speed = 1, SpeedJitter = 0.03, Cooldown = 0.08 },
	Lock = { Id = "", Volume = 0.6, Speed = 1, SpeedJitter = 0.03, Cooldown = 0.08 },
	Tick = { Id = "", Volume = 0.3, Speed = 1, SpeedJitter = 0.02, Cooldown = 0.05 },
	Correct = { Id = "", Volume = 0.65, Speed = 1, SpeedJitter = 0.03, Cooldown = 0.08 },
	Wrong = { Id = "", Volume = 0.55, Speed = 1, SpeedJitter = 0.03, Cooldown = 0.08 },
	Legendary = { Id = "", Volume = 0.8, Speed = 1, SpeedJitter = 0.04, Cooldown = 0.08 },
	Win = { Id = "", Volume = 0.8, Speed = 1, SpeedJitter = 0.03, Cooldown = 0.1 },
	Reveal = { Id = "", Volume = 0.6, Speed = 1, SpeedJitter = 0.03, Cooldown = 0.08 },
	Notify = { Id = "", Volume = 0.45, Speed = 1, SpeedJitter = 0.02, Cooldown = 0.08 },
	Error = { Id = "", Volume = 0.5, Speed = 1, SpeedJitter = 0.02, Cooldown = 0.08 },
	TutorialStep = { Id = "", Volume = 0.5, Speed = 1, SpeedJitter = 0.03, Cooldown = 0.08 },
	Whoosh = { Id = "", Volume = 0.55, Speed = 1, SpeedJitter = 0.05, Cooldown = 0.08 },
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

ClientMain | LocalScript | StarterPlayerScripts/ClientMain.client.lua
```lua
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(shared:WaitForChild("Config"))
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

local playerGui = player:WaitForChild("PlayerGui")
local gui = playerGui:WaitForChild("GuessTheRuleGui", 30)
if not gui or not gui:IsA("ScreenGui") then
	warn(string.format("%s: PlayerGui.GuessTheRuleGui was not found; client startup stopped", displayName))
	return
end
local matchHud = gui:FindFirstChild("MatchHUD")
local roundScreen = matchHud and matchHud:FindFirstChild("RoundScreen")
local focusLayer = roundScreen and roundScreen:FindFirstChild("FocusLayer")
local returnButton = (focusLayer and focusLayer:FindFirstChild("ReturnButton")) or (roundScreen and roundScreen:FindFirstChild("ReturnButton"))
if returnButton and returnButton:IsA("GuiButton") then
	returnButton:SetAttribute("UIAnimatorSkipBind", true)
	returnButton.Active = true
end

local controllers = {
	UIAnimator = loadController("UIAnimator"),
	UIController = loadController("UIController"),
	CardView = loadController("CardView"),
	CameraController = loadController("CameraController"),
	SoundController = loadController("SoundController"),
	PadUI = loadController("PadUI"),
	RoundUI = loadController("RoundUI"),
	RevealUI = loadController("RevealUI"),
	ScoreboardUI = loadController("ScoreboardUI"),
	PodiumUI = loadController("PodiumUI"),
	TutorialController = loadController("TutorialController"),
}

local function initialize(name: string): boolean
	local controller = controllers[name]
	if not controller then return false end
	local ok, failure = pcall(controller.Init, gui)
	if not ok then
		warn(string.format("%s: %s.Init failed: %s", displayName, name, tostring(failure)))
		controllers[name] = nil
		return false
	end
	return true
end

local animatorReady = false
local initialAnimator = controllers.UIAnimator
if initialAnimator then
	local ok, failure = pcall(initialAnimator.Init, gui, Config)
	if ok then
		animatorReady = true
	else
		warn(string.format("%s: UIAnimator.Init failed: %s", displayName, tostring(failure)))
		controllers.UIAnimator = nil
	end
end
local UIAnimator = controllers.UIAnimator
local UIController = controllers.UIController
if UIController and UIAnimator and type(UIController.SetUIAnimator) == "function" then
	UIController.SetUIAnimator(UIAnimator)
end
if UIController and type(UIController.SetDependencies) == "function" then
	UIController.SetDependencies(controllers.CardView, controllers.SoundController)
end
initialize("UIController")
UIController = controllers.UIController

local SoundController = controllers.SoundController
if SoundController then
	local ok, failure = pcall(SoundController.Init, gui)
	if not ok then
		warn(string.format("%s: SoundController.Init failed: %s", displayName, tostring(failure)))
		controllers.SoundController = nil
		SoundController = nil
	end
end
if UIAnimator and SoundController and type(UIAnimator.SetSoundController) == "function" then
	UIAnimator.SetSoundController(SoundController)
end
if animatorReady and UIAnimator and type(UIAnimator.AutoBind) == "function" then
	local ok, failure = pcall(UIAnimator.AutoBind, gui)
	if not ok then warn(string.format("%s: UIAnimator.AutoBind failed: %s", displayName, tostring(failure))) end
end

local CardView = controllers.CardView
if CardView and UIAnimator and type(CardView.SetUIAnimator) == "function" then
	CardView.SetUIAnimator(UIAnimator)
end
if CardView and SoundController and type(CardView.SetSoundController) == "function" then
	CardView.SetSoundController(SoundController)
end
local PadUI = controllers.PadUI
local RoundUI = controllers.RoundUI
local RevealUI = controllers.RevealUI
local ScoreboardUI = controllers.ScoreboardUI
local PodiumUI = controllers.PodiumUI
if CardView and RoundUI and type(CardView.SetRoundUI) == "function" then CardView.SetRoundUI(RoundUI) end
if PadUI and UIController and type(PadUI.SetUIController) == "function" then PadUI.SetUIController(UIController) end
if RoundUI and UIController and type(RoundUI.SetDependencies) == "function" then
	RoundUI.SetDependencies(CardView, UIController, SoundController)
end
if RevealUI and type(RevealUI.SetDependencies) == "function" then RevealUI.SetDependencies(UIController, SoundController) end
if PodiumUI and type(PodiumUI.SetDependencies) == "function" then PodiumUI.SetDependencies(UIController, SoundController) end

for _, name in ipairs({ "CardView", "CameraController", "PadUI", "RoundUI", "RevealUI", "ScoreboardUI", "PodiumUI" }) do
	initialize(name)
end

local subscriptions: {any} = {}
local function listen(remoteName: string, handler: (any, boolean) -> ())
	if not UIController or type(UIController.Listen) ~= "function" then return end
	local ok, subscription = pcall(UIController.Listen, remoteName, handler)
	if ok and subscription then
		table.insert(subscriptions, subscription)
	elseif not ok then
		warn(string.format("%s: could not listen to %s: %s", displayName, remoteName, tostring(subscription)))
	end
end

local function listenMethod(remoteName: string, controllerName: string, methodName: string)
	local controller = controllers[controllerName]
	local callback = controller and controller[methodName]
	if type(callback) == "function" then
		listen(remoteName, function(payload)
			callback(payload)
		end)
	end
end

listenMethod("MatchStarted", "UIController", "OnMatchStarted")
listenMethod("MatchStarted", "RoundUI", "OnMatchStarted")
listenMethod("MatchStarted", "PadUI", "OnMatchStarted")
listenMethod("MatchStarted", "RevealUI", "OnMatchStarted")
listenMethod("MatchStarted", "ScoreboardUI", "OnMatchStarted")
listenMethod("MatchStarted", "PodiumUI", "OnMatchStarted")
listenMethod("MatchStarted", "CameraController", "OnMatchStarted")
listenMethod("RoundStart", "RoundUI", "OnRoundStart")
listenMethod("RoundStart", "RevealUI", "OnRoundStart")
listenMethod("CardLockAck", "RoundUI", "OnCardLockAck")
listenMethod("RuleOptions", "RoundUI", "OnRuleOptions")
listenMethod("RuleLockAck", "RoundUI", "OnRuleLockAck")
listenMethod("PickProgress", "RoundUI", "OnPickProgress")
listenMethod("RoundReveal", "RoundUI", "OnRoundReveal")
listenMethod("RoundReveal", "UIController", "OnRoundReveal")
listenMethod("RoundReveal", "RevealUI", "OnRoundReveal")
listenMethod("ScoreUpdate", "UIController", "OnScoreUpdate")
listenMethod("ScoreUpdate", "ScoreboardUI", "OnScoreUpdate")
listenMethod("PodiumShow", "UIController", "OnPodiumShow")
listenMethod("PodiumShow", "PodiumUI", "OnPodiumShow")
listenMethod("MatchEnded", "UIController", "OnMatchEnded")
listenMethod("MatchEnded", "RoundUI", "OnMatchEnded")
listenMethod("MatchEnded", "PadUI", "OnMatchEnded")
listenMethod("MatchEnded", "RevealUI", "OnMatchEnded")
listenMethod("MatchEnded", "ScoreboardUI", "OnMatchEnded")
listenMethod("MatchEnded", "PodiumUI", "OnMatchEnded")
listenMethod("MatchEnded", "CameraController", "OnMatchEnded")
listenMethod("Notify", "UIController", "OnNotify")
listenMethod("PadStatus", "PadUI", "OnPadStatus")
listenMethod("BotSetup", "PadUI", "OnBotSetup")

if script.Destroying then
	script.Destroying:Connect(function()
		for _, subscription in ipairs(subscriptions) do
			if subscription and type(subscription.Disconnect) == "function" then subscription:Disconnect() end
		end
		table.clear(subscriptions)
	end)
end

local TutorialController = controllers.TutorialController
if TutorialController then
	if type(TutorialController.SetDependencies) == "function" then
		TutorialController.SetDependencies(UIController, UIAnimator, SoundController)
	end
	initialize("TutorialController")
	if controllers.TutorialController and type(TutorialController.Start) == "function" then
		local ok, failure = pcall(TutorialController.Start)
		if not ok then warn(string.format("%s: TutorialController.Start failed: %s", displayName, tostring(failure))) end
	end
end

print(string.format("%s client ready", displayName))
```

RoundUI | ModuleScript | StarterPlayerScripts/Controllers/RoundUI.lua
```lua
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local NOOP_ANIMATION: (...any) -> any = function(...: any): any
	return nil
end
local UIAnimator: any = setmetatable({}, {
	__index = function(_self: any, _key: string): (...any) -> any
		return NOOP_ANIMATION
	end,
})
local RoundUI = {}

local gui: ScreenGui? = nil
local player = Players.LocalPlayer
local cardView: any = nil
local uiController: any = nil
local soundController: any = nil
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
local selectedCardId: string? = nil
local selectedOptionId: string? = nil
local lockPending = false
local locked = false
local rulePending = false
local ruleSubmitted = false
local gridActive = false
local introFinished = false
local autoLockHandled = false
local currentPickEndsAt: number? = nil
local lockButtonOriginalText: string? = nil
local focusHintOriginalText: string? = nil
local focusHintTextObject: Instance? = nil
local selectedCardNameOriginalText: string? = nil
local selectedCardNameObject: Instance? = nil
local roundScreen: GuiObject? = nil
local gridPanel: GuiObject? = nil
local gridContainer: GuiObject? = nil
local lockInButton: GuiButton? = nil
local lockButtonLabel: Instance? = nil
local focusLayer: GuiObject? = nil
local returnButton: GuiButton? = nil
local focusHint: GuiObject? = nil
local examplesPanel: GuiObject? = nil
local greenPanel: GuiObject? = nil
local redPanel: GuiObject? = nil
local greenContainer: GuiObject? = nil
local redContainer: GuiObject? = nil
local focusModeAvailable = false
local focusFallbackForRound = false
local focusState = "Browsing"
local focusBusy = false
local focusArrivalComplete = false
local pendingAutoLock = false
local focusToken = 0
local focusedView: any = nil
local focusedCardId: string? = nil
local cachedGridPayload: {any} = {}
local gridViewById: {[string]: any} = {}
local tutorialCardFilter: ((string) -> boolean)? = nil
local tutorialOptionFilter: ((string) -> boolean)? = nil
local warnedOptionVisuals: {[string]: boolean} = {}
local warnedFocusRecoveries: {[string]: boolean} = {}
local tutorialGuideCardId = "t_truck"
local tutorialGuideOptionId = "t_opt1"
local focusStage: GuiObject? = nil
local focusSlot: GuiObject? = nil
local gridDtoById: {[string]: {[string]: any}} = {}
local focusClone: any = nil
local focusDim: Frame? = nil
local focusTweens: {Tween} = {}
local focusThreads: {thread} = {}
local focusControlDesign: {[GuiObject]: any} = {}
local focusHintTargetPosition: UDim2? = nil
local layoutFocusStack: ((GuiObject) -> any)? = nil
local verifyFocusControlsAfterAnimation: (() -> ())? = nil
local focusCloneDestroyConnection: RBXScriptConnection? = nil
local focusHintFitVisible = true
local returnButtonTargetPosition: UDim2? = nil
local focusScrollSnapshot: any = nil
local warnedGuiObjects: {[string]: boolean} = {}
local warnedFocusAncestors: {[string]: boolean} = {}
local namedGuiCache: {[Instance]: {[string]: Instance}} = {}
local focusCard: ((any, {[string]: any}) -> ())? = nil
local returnFocusedCard: (() -> ())? = nil
local clearFocus: (() -> ())? = nil
local failFocusToSelection: (() -> ())? = nil
local sendLockCard: ((boolean) -> boolean)? = nil
local cardGui: (any) -> GuiObject?
local debugCardFocus: (string) -> ()
local setInteractable: (GuiObject, boolean) -> ()
local focusChangedListeners: {any} = {}
local gridScrollTween: Tween? = nil
local tutorialStatusVisibility: {[GuiObject]: {Visible: boolean, Text: string?}} = {}

local function liveInstance(inst: any): Instance?
	if typeof(inst) ~= "Instance" then return nil end
	local ok, parent = pcall(function() return inst.Parent end)
	return if ok and parent ~= nil then inst else nil
end

local function findNamed(root: Instance?, names: {string}): Instance?
	if not root then return nil end
	local paths: {[string]: {string}} = {
		RoundScreen = {"MatchHUD", "RoundScreen"}, MatchTitle = {"MatchHUD", "MatchTitle"}, TotalScoreLabel = {"MatchHUD", "TotalScoreLabel"},
		RoundLabel = {"MatchHUD", "RoundScreen", "RoundLabel"}, PhaseLabel = {"MatchHUD", "RoundScreen", "PhaseLabel"}, TimerLabel = {"MatchHUD", "RoundScreen", "TimerLabel"},
		MatchTimer = {"MatchHUD", "RoundScreen", "MatchTimer"}, CountdownLabel = {"MatchHUD", "RoundScreen", "CountdownLabel"}, PickStatusLabel = {"MatchHUD", "RoundScreen", "PickStatusLabel"},
		PickProgressLabel = {"MatchHUD", "RoundScreen", "PickProgressLabel"}, LockedCountLabel = {"MatchHUD", "RoundScreen", "LockedCountLabel"}, WaitingForOthersLabel = {"MatchHUD", "RoundScreen", "WaitingForOthersLabel"},
		PracticeBanner = {"MatchHUD", "RoundScreen", "PracticeBanner"}, GreenPanel = {"MatchHUD", "RoundScreen", "GreenPanel"}, RedPanel = {"MatchHUD", "RoundScreen", "RedPanel"},
		ExamplesPanel = {"MatchHUD", "RoundScreen", "ExamplesPanel"}, GridPanel = {"MatchHUD", "RoundScreen", "GridPanel"}, LockInButton = {"MatchHUD", "RoundScreen", "LockInButton"},
		FocusLayer = {"MatchHUD", "RoundScreen", "FocusLayer"}, RulePanel = {"MatchHUD", "RulePanel"}, YourCardSlot = {"MatchHUD", "RulePanel", "YourCardSlot"},
		NoCardPointsNote = {"MatchHUD", "RulePanel", "NoCardPointsNote"}, NoCardNote = {"MatchHUD", "RulePanel", "NoCardNote"},
		RuleOptionsContainer = {"MatchHUD", "RulePanel", "RuleOptionsContainer"}, RuleOptions = {"MatchHUD", "RulePanel", "RuleOptions"},
		SkipPracticeButton = {"MatchHUD", "RevealScreen", "SkipPracticeButton"},
	}
	local generic = { Container = true, Panel = true, Title = true, Label = true, Button = true }
	local cache = namedGuiCache[root]
	if not cache then cache = {}; namedGuiCache[root] = cache end
	for _, name in ipairs(names) do
		local cached = cache[name]
		if cached and cached.Parent then return cached end
		local path = paths[name]
		if path and root == gui then
			local object: Instance? = root
			for _, part in ipairs(path) do object = object and object:FindFirstChild(part) end
			if object then cache[name] = object; return object end
			if generic[name] then continue end
			local fallback = root:FindFirstChild(name, true)
			if fallback then cache[name] = fallback; return fallback end
		elseif generic[name] then
			local object = root:FindFirstChild(name)
			if object then cache[name] = object; return object end
		else
			local object = root:FindFirstChild(name, true)
			if object then cache[name] = object; return object end
		end
	end
	return nil
end

local function setTutorialStatusHidden(hidden: boolean)
	local names = { "TimerLabel", "MatchTimer", "CountdownLabel", "PickStatusLabel", "PickProgressLabel", "LockedCountLabel", "WaitingForOthersLabel", "WaitingForOthers" }
	if hidden then
		for _, name in ipairs(names) do
			local status = findNamed(gui, { name })
			if status and status:IsA("GuiObject") then
				if tutorialStatusVisibility[status] == nil then
					local text = if status:IsA("TextLabel") or status:IsA("TextButton") or status:IsA("TextBox") then status.Text else nil
					tutorialStatusVisibility[status] = { Visible = status.Visible, Text = text }
				end
				status.Visible = false
			end
		end
	else
		for status, snapshot in pairs(tutorialStatusVisibility) do
			if status.Parent then
				status.Visible = snapshot.Visible
				if snapshot.Text ~= nil and (status:IsA("TextLabel") or status:IsA("TextButton") or status:IsA("TextBox")) then status.Text = snapshot.Text end
			end
		end
		table.clear(tutorialStatusVisibility)
	end
end

local function findTextTarget(root: Instance): Instance?
	if root:IsA("TextLabel") or root:IsA("TextButton") or root:IsA("TextBox") then return root end
	for _, descendant in ipairs(root:GetDescendants()) do
		if descendant:IsA("TextLabel") or descendant:IsA("TextButton") or descendant:IsA("TextBox") then return descendant end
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
	if table.find(names, "SelectedCardName") or table.find(names, "SelectedCardLabel") then
		if selectedCardNameObject ~= object then
			selectedCardNameObject = object
			selectedCardNameOriginalText = object.Text
		end
	end
	if animate and object.Text ~= text then
		trackAnimation(object)
		UIAnimator.FadeText(object, text)
	else
		object.Text = text
	end
end

local function restoreSelectedCardName()
	if selectedCardNameObject and selectedCardNameObject.Parent and selectedCardNameOriginalText ~= nil
		and (selectedCardNameObject:IsA("TextLabel") or selectedCardNameObject:IsA("TextButton") or selectedCardNameObject:IsA("TextBox")) then
		selectedCardNameObject.Text = selectedCardNameOriginalText
	end
end

local function lockButtonTextTarget(): Instance?
	return lockButtonLabel
end

local function setLockButtonText(text: string)
	local target = lockButtonTextTarget()
	if target and target.Parent and (target:IsA("TextButton") or target:IsA("TextLabel") or target:IsA("TextBox")) then
		target.Text = text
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

local function resolveChild(parent: Instance?, name: string): Instance?
	if not parent then return nil end
	return parent:FindFirstChild(name)
end

local function childNames(parent: Instance?): string
	if not parent then return "<parent missing>" end
	local names = {}
	for _, child in ipairs(parent:GetChildren()) do table.insert(names, child.Name) end
	return if #names > 0 then table.concat(names, ", ") else "<none>"
end

local function warnMissingGui(path: string, parent: Instance?)
	if warnedGuiObjects[path] then return end
	warnedGuiObjects[path] = true
	local parentName = if parent then parent.Name else "parent"
	warn(string.format("%s: %s not found. %s children: %s", Config.Game.DisplayName, path, parentName, childNames(parent)))
end

local function resolveGuiObject(parent: Instance?, name: string, path: string): GuiObject?
	local object = resolveChild(parent, name)
	if object and object:IsA("GuiObject") then return object end
	warnMissingGui(path, parent or roundScreen)
	return nil
end

local function resolveFocusReferences(root: ScreenGui)
	local matchHud = root:FindFirstChild("MatchHUD")
	local roundScreenCandidate = matchHud and matchHud:FindFirstChild("RoundScreen")
	roundScreen = if roundScreenCandidate and roundScreenCandidate:IsA("GuiObject") then roundScreenCandidate else nil
	if not roundScreen then warnMissingGui("GuessTheRuleGui.MatchHUD.RoundScreen", matchHud) end
	gridPanel = resolveGuiObject(roundScreen, "GridPanel", "GuessTheRuleGui.MatchHUD.RoundScreen.GridPanel")
	gridContainer = resolveGuiObject(gridPanel, "Container", "GuessTheRuleGui.MatchHUD.RoundScreen.GridPanel.Container")
	local lockCandidate = resolveChild(roundScreen, "LockInButton")
	lockInButton = if lockCandidate and lockCandidate:IsA("GuiButton") then lockCandidate else nil
	if not lockInButton then warnMissingGui("GuessTheRuleGui.MatchHUD.RoundScreen.LockInButton", roundScreen) end
	lockButtonLabel = if lockInButton then findTextTarget(lockInButton) else nil
	local focusCandidate = roundScreen and roundScreen:FindFirstChild("FocusLayer")
	local focusSlotCandidate = roundScreen and roundScreen:FindFirstChild("FocusSlot")
	focusSlot = if focusSlotCandidate and focusSlotCandidate:IsA("Frame") then focusSlotCandidate else nil
	focusLayer = if focusCandidate and focusCandidate:IsA("GuiObject") then focusCandidate else nil
	if not focusLayer then
		warnMissingGui("GuessTheRuleGui.MatchHUD.RoundScreen.FocusLayer (direct child)", roundScreen)
	else
		local unsupported = false
		for _, child in ipairs(focusLayer:GetChildren()) do
			if child:IsA("UIListLayout") or child:IsA("UIGridLayout") or child:IsA("UIPageLayout") or child:IsA("UIPadding") or child:IsA("UIScale") then
				unsupported = true
				break
			end
		end
		local ancestor: Instance? = focusLayer
		while ancestor and ancestor ~= roundScreen.Parent do
			if ancestor:IsA("GuiObject") then
				local scale = ancestor:FindFirstChildWhichIsA("UIScale")
				if scale and math.abs(scale.Scale - 1) > 0.001 then unsupported = true; break end
				if ancestor ~= roundScreen and ancestor:FindFirstChildWhichIsA("UIPadding") then unsupported = true; break end
			end
			ancestor = ancestor.Parent
		end
		if unsupported then
			warnMissingGui("GuessTheRuleGui.MatchHUD.RoundScreen.FocusLayer (must be direct with no affecting layout/padding/UIScale)", roundScreen)
			focusLayer = nil
		end
	end
	local returnCandidate = focusLayer and (focusLayer:FindFirstChild("ReturnButton") or (roundScreen and roundScreen:FindFirstChild("ReturnButton")))
	returnButton = if returnCandidate and returnCandidate:IsA("GuiButton") then returnCandidate else nil
	if not returnButton then warnMissingGui("GuessTheRuleGui.MatchHUD.RoundScreen.FocusLayer.ReturnButton (direct child)", focusLayer) end
	if returnButton and returnButton.Parent ~= focusLayer and focusLayer then returnButton.Parent = focusLayer end
	local hintCandidate = focusLayer and (focusLayer:FindFirstChild("FocusHint") or (roundScreen and roundScreen:FindFirstChild("FocusHint")))
	focusHint = if hintCandidate and hintCandidate:IsA("GuiObject") then hintCandidate else nil
	if focusHint and focusHint.Parent ~= focusLayer and focusLayer then focusHint.Parent = focusLayer end
	if not focusHint then warnMissingGui("GuessTheRuleGui.MatchHUD.RoundScreen.FocusLayer.FocusHint (direct child)", focusLayer) end
	focusHintTextObject = if focusHint then findTextTarget(focusHint) else nil
	if focusHint and not focusHintTextObject then
		warnMissingGui("GuessTheRuleGui.MatchHUD.RoundScreen.FocusLayer.FocusHint text", focusHint)
		focusHint = nil
	end
	if focusHintTextObject and (focusHintTextObject:IsA("TextLabel") or focusHintTextObject:IsA("TextButton") or focusHintTextObject:IsA("TextBox")) then
		focusHintOriginalText = focusHintTextObject.Text
	end

	local examplesCandidate = resolveChild(roundScreen, "ExamplesPanel")
	examplesPanel = if examplesCandidate and examplesCandidate:IsA("GuiObject") then examplesCandidate else nil
	if not examplesPanel then
		if not warnedGuiObjects.ExamplesPanel then
			warnedGuiObjects.ExamplesPanel = true
			warn(string.format("%s: GuessTheRuleGui.MatchHUD.RoundScreen.ExamplesPanel not found; examples will not be shown/dimmed", Config.Game.DisplayName))
		end
		greenPanel = nil
		redPanel = nil
		greenContainer = nil
		redContainer = nil
	else
		greenPanel = resolveGuiObject(examplesPanel, "GreenPanel", "GuessTheRuleGui.MatchHUD.RoundScreen.ExamplesPanel.GreenPanel")
		redPanel = resolveGuiObject(examplesPanel, "RedPanel", "GuessTheRuleGui.MatchHUD.RoundScreen.ExamplesPanel.RedPanel")
		greenContainer = resolveGuiObject(greenPanel, "Container", "GuessTheRuleGui.MatchHUD.RoundScreen.ExamplesPanel.GreenPanel.Container")
		redContainer = resolveGuiObject(redPanel, "Container", "GuessTheRuleGui.MatchHUD.RoundScreen.ExamplesPanel.RedPanel.Container")
	end

	focusModeAvailable = roundScreen ~= nil
		and gridPanel ~= nil
		and gridContainer ~= nil
		and lockInButton ~= nil
		and focusLayer ~= nil
		and returnButton ~= nil
		and focusHint ~= nil
end

local function focusReferencesAvailable(): boolean
	return focusModeAvailable
		and not focusFallbackForRound
		and roundScreen ~= nil and roundScreen.Parent ~= nil
		and gridPanel ~= nil and gridPanel.Parent ~= nil
		and gridContainer ~= nil and gridContainer.Parent ~= nil
		and lockInButton ~= nil and lockInButton.Parent ~= nil
		and focusLayer ~= nil and focusLayer.Parent == roundScreen
		and returnButton ~= nil and returnButton.Parent == focusLayer
		and focusHint ~= nil and focusHint.Parent == focusLayer
			and focusHintTextObject ~= nil and focusHintTextObject.Parent ~= nil
end

local function setFocusHint(text: string)
	if not focusHint then return end
	local object = focusHintTextObject
	if object and (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then
		object.Text = text
	end
end

local function ToLayer(rect: {pos: Vector2, size: Vector2}): {center: Vector2, size: Vector2}
	local layer = focusLayer
	if not layer then return { center = Vector2.zero, size = Vector2.zero } end
	return {
		center = rect.pos + rect.size * 0.5 - layer.AbsolutePosition,
		size = rect.size,
	}
end

local function focusEasingStyle(): Enum.EasingStyle
	local ok, style = pcall(function()
		return Enum.EasingStyle[Config.UI.Focus.Easing]
	end)
	return if ok and typeof(style) == "EnumItem" then style else Enum.EasingStyle.Quint
end

local function removeFocusTween(tween: Tween)
	local index = table.find(focusTweens, tween)
	if index then table.remove(focusTweens, index) end
end

local function removeFocusThread(threadToRemove: thread)
	local index = table.find(focusThreads, threadToRemove)
	if index then table.remove(focusThreads, index) end
end

local function cancelFocusAnimations()
	local tweens = table.clone(focusTweens)
	table.clear(focusTweens)
	for _, tween in ipairs(tweens) do pcall(function() tween:Cancel() end) end
	local threads = table.clone(focusThreads)
	table.clear(focusThreads)
	for _, thread in ipairs(threads) do pcall(task.cancel, thread) end
end

local function scheduleFocus(delaySeconds: number, token: number, callback: () -> ())
	local thread: thread
	thread = task.delay(math.max(0, delaySeconds), function()
		removeFocusThread(thread)
		if token ~= focusToken or not callback then return end
		local ok, failure = pcall(callback)
		if not ok then
			debugCardFocus("scheduled focus callback failed: " .. tostring(failure))
			if failFocusToSelection then failFocusToSelection() end
		end
	end)
	table.insert(focusThreads, thread)
	return thread
end

local function setFocusProperty(object: Instance, property: string, value: any)
	pcall(function() (object :: any)[property] = value end)
end

local function createFocusTween(object: Instance, goals: {[string]: any}, duration: number, direction: Enum.EasingDirection, token: number, onDone: (() -> ())?): Tween?
	if not object.Parent or token ~= focusToken then return nil end
	local animate = Config.UI.Enabled == true and Config.UI.ReducedMotion ~= true and duration > 0
	if not animate then
		for property, value in pairs(goals) do setFocusProperty(object, property, value) end
		if onDone then onDone() end
		return nil
	end
	local ok, tween = pcall(function()
		return TweenService:Create(object, TweenInfo.new(duration, focusEasingStyle(), direction), goals)
	end)
	if not ok or not tween then
		for property, value in pairs(goals) do setFocusProperty(object, property, value) end
		if onDone then onDone() end
		return nil
	end
	table.insert(focusTweens, tween)
	tween.Completed:Once(function(playbackState)
		removeFocusTween(tween)
		if token ~= focusToken or playbackState ~= Enum.PlaybackState.Completed then return end
		if onDone then onDone() end
	end)
	tween:Play()
	return tween
end

local function captureFocusControl(root: GuiObject?)
	if not root or not root.Visible then return end
	local snapshot: {[string]: any} = {
		Position = root.Position,
		AnchorPoint = root.AnchorPoint,
		Size = root.Size,
		Visible = root.Visible,
		Active = root.Active,
		ZIndexes = {},
		Transparency = {},
	}
	pcall(function() snapshot.Interactable = root.Interactable end)
	if root:IsA("GuiButton") then snapshot.AutoButtonColor = root.AutoButtonColor end
	local objects: {Instance} = { root }
	for _, descendant in ipairs(root:GetDescendants()) do table.insert(objects, descendant) end
	for _, object in ipairs(objects) do
		if object:IsA("GuiObject") then snapshot.ZIndexes[object] = object.ZIndex end
		local properties: {string} = {}
		if object:IsA("GuiObject") then table.insert(properties, "BackgroundTransparency") end
		if object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
			table.insert(properties, "TextTransparency")
			table.insert(properties, "TextStrokeTransparency")
		end
		if object:IsA("ImageLabel") or object:IsA("ImageButton") then table.insert(properties, "ImageTransparency") end
		if object:IsA("UIStroke") then table.insert(properties, "Transparency") end
		local values: {[string]: number} = {}
		for _, property in ipairs(properties) do
			local ok, value = pcall(function() return (object :: any)[property] end)
			if ok and type(value) == "number" then values[property] = value end
		end
		if next(values) then snapshot.Transparency[object] = values end
	end
	focusControlDesign[root] = snapshot
end

local function animateControl(root: GuiObject?, hidden: boolean, duration: number, token: number, targetPosition: UDim2?, onDone: (() -> ())?)
	if not root or not root.Parent then if onDone then onDone() end; return end
	local goalsByObject: {[Instance]: {[string]: any}} = {}
	local rootGoals: {[string]: any} = {}
	goalsByObject[root] = rootGoals
	if targetPosition then rootGoals.Position = targetPosition end
	if not hidden then root.Visible = true end
	local keys = 0
	local completed = 0
	local function oneDone()
		completed += 1
		if completed >= keys and token == focusToken then
			if hidden and root.Parent then root.Visible = false end
			if onDone then onDone() end
		end
	end
	for object, properties in pairs(goalsByObject) do
		keys += 1
		createFocusTween(object, properties, duration, Enum.EasingDirection.Out, token, oneDone)
	end
	if keys == 0 then
		if hidden and root.Parent then root.Visible = false end
		if onDone then onDone() end
	end
end

local function snapControl(root: GuiObject?, visible: boolean, position: UDim2?)
	if not root or not root.Parent then return end
	if position then root.Position = position end
	root.Visible = visible
	root.Active = false
	setInteractable(root, false)
end

local function controlStartPosition(position: UDim2): UDim2
	return UDim2.fromOffset(position.X.Offset, position.Y.Offset + Config.UI.Focus.Gap)
end

local function setFocusLayerInput(enabled: boolean)
	if not focusLayer then return end
	focusLayer.Active = false
	setInteractable(focusLayer, false)
	if returnButton then
		returnButton.Active = enabled and returnButton.Visible
		setInteractable(returnButton, enabled and returnButton.Visible)
	end
	if focusHint then
		focusHint.Active = false
		setInteractable(focusHint, false)
	end
end

local function hideFocusLayer()
	if not focusLayer then return end
	for _, descendant in ipairs(focusLayer:GetDescendants()) do
		if descendant:IsA("GuiObject") then
			descendant.Visible = false
			descendant.Active = false
			setInteractable(descendant, false)
		end
	end
	focusLayer.Active = false
	setInteractable(focusLayer, false)
	focusLayer.Visible = false
end

local function debugFocusControls()
	if Config.Debug.CardFocus ~= true then return end
	for _, control in ipairs({ returnButton, focusHint }) do
		if control then
			local ancestorStates = {}
			local ancestor: Instance? = control
			while ancestor do
				if ancestor:IsA("GuiObject") then
					table.insert(ancestorStates, string.format("%s Visible=%s", ancestor:GetFullName(), tostring(ancestor.Visible)))
				elseif ancestor:IsA("ScreenGui") then
					table.insert(ancestorStates, string.format("%s Enabled=%s", ancestor:GetFullName(), tostring(ancestor.Enabled)))
				else
					table.insert(ancestorStates, ancestor:GetFullName())
				end
				ancestor = ancestor.Parent
			end
			local textObject = if control:IsA("TextLabel") or control:IsA("TextButton") or control:IsA("TextBox") then control else findTextTarget(control)
			local bg = "n/a"
			local text = "n/a"
			local bgOk, bgValue = pcall(function() return control.BackgroundTransparency end)
			if bgOk then bg = tostring(bgValue) end
			if textObject then
				local textOk, textValue = pcall(function() return (textObject :: any).TextTransparency end)
				if textOk then text = tostring(textValue) end
			end
			debugCardFocus(string.format("focus control fullName=%s Visible=%s AbsolutePosition=%s AbsoluteSize=%s ZIndex=%d BackgroundTransparency=%s TextTransparency=%s ancestors={%s}", control:GetFullName(), tostring(control.Visible), tostring(control.AbsolutePosition), tostring(control.AbsoluteSize), control.ZIndex, bg, text, table.concat(ancestorStates, " <- ")))
		end
	end
end

local function ensureFocusAncestorsVisible(control: GuiObject?)
	if not control then return end
	local ancestor: Instance? = control
	while ancestor do
		if ancestor:IsA("GuiObject") and not ancestor.Visible then
			ancestor.Visible = true
			local name = ancestor:GetFullName()
			if not warnedFocusAncestors[name] then
				warnedFocusAncestors[name] = true
				warn(string.format("%s: [CardFocus] restored hidden focus ancestor Visible=true: %s", Config.Game.DisplayName, name))
			end
		end
		if ancestor == gui then break end
		ancestor = ancestor.Parent
	end
end

local function setFocusControlsVisible(visible: boolean, animate: boolean?)
	local token = focusToken
	if visible then
		if focusLayer then focusLayer.Visible = true end
		if not focusHintTargetPosition or not returnButtonTargetPosition then
			snapControl(focusHint, focusHintFitVisible, nil)
			snapControl(returnButton, true, nil)
			setFocusLayerInput(true)
			return
		end
		local hintStart = controlStartPosition(focusHintTargetPosition)
		local buttonStart = controlStartPosition(returnButtonTargetPosition)
		if animate == true then
			snapControl(focusHint, true, hintStart)
			snapControl(returnButton, true, buttonStart)
		else
			snapControl(focusHint, focusHintFitVisible, focusHintTargetPosition)
			snapControl(returnButton, true, returnButtonTargetPosition)
		end
		if returnButton then
			local returnEnabled = focusState == "Focused" and returnButton.Visible
			returnButton.Active = returnEnabled
			setInteractable(returnButton, returnEnabled)
		end
		setFocusLayerInput(focusState == "Focused")
		if animate == true then
			scheduleFocus(Config.UI.Focus.PopDelay, token, function()
			if focusState ~= "Focused" and focusState ~= "Locked" then return end
			if focusHint then focusHint.Visible = true end
			if returnButton then returnButton.Visible = true end
			if focusHintFitVisible then animateControl(focusHint, false, 0.22, token, focusHintTargetPosition, nil) end
			animateControl(returnButton, false, 0.22, token, returnButtonTargetPosition, function()
					if token == focusToken and focusState == "Focused" then
						returnButton.Active = true
						setInteractable(returnButton, true)
						setFocusLayerInput(true)
						if verifyFocusControlsAfterAnimation then verifyFocusControlsAfterAnimation() else debugFocusControls() end
					end
				end)
				if lockInButton then setButtonEnabled(lockInButton, true) end
			end)
		else
			if returnButton then
				returnButton.Active = focusState == "Focused"
				setInteractable(returnButton, focusState == "Focused")
			end
			if focusHint then focusHint.Visible = true end
			setFocusLayerInput(focusState == "Focused")
			if focusState == "Focused" then
				if verifyFocusControlsAfterAnimation then verifyFocusControlsAfterAnimation() else debugFocusControls() end
			end
		end
	else
		if animate == true then
			local hintPosition = focusHintTargetPosition and controlStartPosition(focusHintTargetPosition) or nil
			local buttonPosition = returnButtonTargetPosition and controlStartPosition(returnButtonTargetPosition) or nil
			animateControl(focusHint, true, 0.15, token, hintPosition, nil)
			animateControl(returnButton, true, 0.15, token, buttonPosition, function()
				if returnButton then returnButton.Visible = false end
			end)
		else
			snapControl(focusHint, false, focusHintTargetPosition)
			snapControl(returnButton, false, returnButtonTargetPosition)
		end
		setFocusLayerInput(false)
		if returnButton then
			returnButton.Active = false
			setInteractable(returnButton, false)
		end
	end
end

local function focusScreenRect(object: GuiObject): {pos: Vector2, size: Vector2}
	return { pos = object.AbsolutePosition, size = object.AbsoluteSize }
end

local function saveGridPresentation()
	if not gridContainer then return end
	focusScrollSnapshot = nil
	if gridContainer:IsA("ScrollingFrame") then
		focusScrollSnapshot = {
			ScrollingEnabled = gridContainer.ScrollingEnabled,
			ScrollBarImageTransparency = gridContainer.ScrollBarImageTransparency,
			CanvasPosition = gridContainer.CanvasPosition,
		}
		gridContainer.ScrollingEnabled = false
		gridContainer.ScrollBarImageTransparency = 1
	end
end

local function restoreGridPresentation()
	if gridContainer and gridContainer.Parent then
		gridContainer.Visible = true
		if gridContainer:IsA("ScrollingFrame") and focusScrollSnapshot then
			gridContainer.ScrollingEnabled = focusScrollSnapshot.ScrollingEnabled
			gridContainer.ScrollBarImageTransparency = focusScrollSnapshot.ScrollBarImageTransparency
			gridContainer.CanvasPosition = focusScrollSnapshot.CanvasPosition
		end
	end
	focusScrollSnapshot = nil
end

local function restoreGridCards(animate: boolean, token: number?, excludedView: any?)
	for index, view in ipairs(gridViews) do
		local object = cardGui(view)
		if object and object.Parent then
			if view == excludedView then
				object.Visible = true
				if cardView and type(cardView.SetCardGhostHidden) == "function" then cardView.SetCardGhostHidden(view, true) end
			else
				if cardView and type(cardView.SetCardGhostHidden) == "function" then cardView.SetCardGhostHidden(view, false) end
				if type(view.RestoreGridState) == "function" then
					view:RestoreGridState()
				else
					if UIAnimator.Cancel then UIAnimator.Cancel(object) end
					if UIAnimator.RestoreDesign then UIAnimator.RestoreDesign(object) end
					object.Visible = true
				end
				if animate and type(view.SetScaleFactor) == "function" then
					view:SetScaleFactor("Hide", 0, false)
					local stagger = math.min((index - 1) * Config.UI.Focus.GridStep, Config.UI.Stagger.Max)
					scheduleFocus(stagger, token or focusToken, function()
						if object.Parent then view:SetScaleFactor("Hide", 1, true, math.max(0.01, Config.UI.Focus.ReturnTime - stagger)) end
					end)
				end
			end
		end
	end
	if examplesPanel and examplesPanel.Parent then
		if UIAnimator.RestoreDesign then UIAnimator.RestoreDesign(examplesPanel) end
		examplesPanel.Visible = true
		if animate then
			UIAnimator.ScaleIn({ examplesPanel }, { Step = 0, Time = Config.UI.Focus.ReturnTime, Scale = false, Reset = true })
		end
	end
end

local function restoreFocusGeometry()
	if focusDim then focusDim:Destroy(); focusDim = nil end
	for object, snapshot in pairs(focusControlDesign) do
		if object.Parent then
			if UIAnimator.Cancel then UIAnimator.Cancel(object) end
			if UIAnimator.RestoreDesign then UIAnimator.RestoreDesign(object) end
			object.Position = snapshot.Position
			object.AnchorPoint = snapshot.AnchorPoint
			object.Size = snapshot.Size
			object.Active = snapshot.Active
			if snapshot.Interactable ~= nil then setInteractable(object, snapshot.Interactable) end
			if object:IsA("GuiButton") and snapshot.AutoButtonColor ~= nil then object.AutoButtonColor = snapshot.AutoButtonColor end
			for descendant, zIndex in pairs(snapshot.ZIndexes) do
				if descendant.Parent then descendant.ZIndex = zIndex end
			end
			object.Visible = snapshot.Visible
		end
	end
	if lockInButton and lockInButton.Parent then
		if UIAnimator.Cancel then UIAnimator.Cancel(lockInButton) end
		if UIAnimator.RestoreDesign then UIAnimator.RestoreDesign(lockInButton) end
	end
	focusHintTargetPosition = nil
	returnButtonTargetPosition = nil
end

cardGui = function(view: any): GuiObject?
	if not view then return nil end
	if typeof(view) == "Instance" and view:IsA("GuiObject") then return view end
	if type(view.GetGui) == "function" then
		local result = view:GetGui()
		return if result and result:IsA("GuiObject") then result else nil
	end
	local result = view.Instance
	return if result and result:IsA("GuiObject") then result else nil
end

debugCardFocus = function(message: string)
	if Config.Debug.CardFocus == true then print(string.format("%s: [CardFocus] %s", Config.Game.DisplayName, message)) end
end

local function countFocusClones(): number
	if not roundScreen then return 0 end
	local count = 0
	for _, object in ipairs(roundScreen:GetDescendants()) do
		if object.Name == "FocusedCardClone" then count += 1 end
	end
	return count
end

local function debugFocusGeometry(stage: string, original: GuiObject?, stageRect: {pos: Vector2, size: Vector2}?, target: {center: Vector2, size: Vector2}?, clone: GuiObject?)
	if Config.Debug.CardFocus ~= true then return end
	local originalText = if original then string.format("pos=%s size=%s", tostring(original.AbsolutePosition), tostring(original.AbsoluteSize)) else "missing"
	local layerText = if focusLayer then string.format("pos=%s size=%s", tostring(focusLayer.AbsolutePosition), tostring(focusLayer.AbsoluteSize)) else "missing"
	local stageText = if stageRect then string.format("pos=%s size=%s", tostring(stageRect.pos), tostring(stageRect.size)) else "missing"
	local targetText = if target then string.format("center=%s size=%s", tostring(target.center), tostring(target.size)) else "missing"
	local cloneText = if clone then string.format("parent=%s anchor=%s pos=%s size=%s", clone.Parent and clone.Parent:GetFullName() or "nil", tostring(clone.AnchorPoint), tostring(clone.Position), tostring(clone.Size)) else "missing"
	print(string.format("%s: [CardFocus:%s] original{%s} layer{%s} stage{%s} target{%s} clone{%s} clones=%d", Config.Game.DisplayName, stage, originalText, layerText, stageText, targetText, cloneText, countFocusClones()))
end

setInteractable = function(object: GuiObject, enabled: boolean)
	pcall(function() object.Interactable = enabled end)
end

local function clearGridPointerStates()
	for _, view in ipairs(gridViews) do
		if type(view.ClearHoverPress) == "function" then view:ClearHoverPress() end
	end
end

local function transitionFocusState(nextState: string, cardId: string?)
	if focusState == nextState and (nextState ~= "Focused" or focusedCardId == cardId) then return end
	local previous = focusState
	focusState = nextState
	focusedCardId = if nextState == "Focused" then cardId else nil
	debugCardFocus(string.format("%s->%s card=%s", previous, nextState, cardId or selectedCardId or "none"))
	if nextState ~= "Browsing" then clearGridPointerStates() end
	if focusClone and focusLayer and (nextState == "Focused" or nextState == "Browsing" or nextState == "Locking" or nextState == "Returning") then
		focusLayer.Visible = true
	end
	if nextState == "Focused" or nextState == "Browsing" or nextState == "Locking" or nextState == "Locked" or nextState == "Returning" then
		for _, listener in ipairs(table.clone(focusChangedListeners)) do
			if listener.Connected then
				local ok, failure = pcall(listener.Callback, nextState, if nextState == "Focused" then cardId else selectedCardId)
				if not ok then warn(string.format("%s: focus listener failed: %s", Config.Game.DisplayName, tostring(failure))) end
			end
		end
	end
	if nextState == "Returning" then
		local stateToken = focusToken
		local timeout = math.max(1, Config.UI.Focus.ReturnTime + 0.5)
		task.delay(timeout, function()
			if focusToken ~= stateToken or focusState ~= nextState then return end
			local warningKey = nextState .. ":" .. tostring(stateToken)
			if not warnedFocusRecoveries[warningKey] then
				warnedFocusRecoveries[warningKey] = true
				warn(string.format("%s: [CardFocus] recovering stuck focus state=%s token=%d", Config.Game.DisplayName, nextState, stateToken))
			end
			focusBusy = false
			pendingAutoLock = false
			lockPending = false
			if clearFocus then clearFocus() elseif failFocusToSelection then failFocusToSelection() end
			if focusState ~= "Browsing" and not locked then transitionFocusState("Browsing") end
		end)
	end
end

local lastGridGateDebug: string? = nil

local function IsGridInteractive(): boolean
	local allowed = true
	local reason = "ready"
	if focusState ~= "Browsing" then
		allowed = false
		reason = "focus state is " .. focusState
	elseif not introFinished then
		allowed = false
		reason = "intro is not finished"
	elseif type(UIAnimator.IsClosing) == "function" and roundScreen and UIAnimator.IsClosing(roundScreen) then
		allowed = false
		reason = "RoundScreen is closing"
	elseif focusLayer and focusLayer.Visible then
		allowed = false
		reason = "FocusLayer is visible"
	end
	local gateDebug = string.format("IsGridInteractive=%s reason=%s", tostring(allowed), reason)
	if gateDebug ~= lastGridGateDebug then
		debugCardFocus(gateDebug)
		lastGridGateDebug = gateDebug
	end
	if not allowed then clearGridPointerStates() end
	return allowed
end

local function attemptFocusCleanup(label: string, callback: () -> ())
	local ok, failure = pcall(callback)
	if not ok then debugCardFocus(label .. " cleanup failed: " .. tostring(failure)) end
	return ok
end

local function deterministicFocusRestore(clearSelection: boolean)
	cancelFocusAnimations()
	if focusCloneDestroyConnection then focusCloneDestroyConnection:Disconnect(); focusCloneDestroyConnection = nil end
	if focusClone then
		local cloneObject = focusClone
		local cloneGui = cardGui(cloneObject)
		if cloneGui and UIAnimator.Clear then attemptFocusCleanup("clone animator", function() UIAnimator.Clear(cloneGui) end) end
		if type(cloneObject.Destroy) == "function" then attemptFocusCleanup("clone destroy", function() cloneObject:Destroy() end)
		elseif cloneGui and cloneGui.Parent then attemptFocusCleanup("clone gui destroy", function() cloneGui:Destroy() end) end
		focusClone = nil
	end
	if focusDim then attemptFocusCleanup("dim destroy", function() focusDim:Destroy() end); focusDim = nil end
	attemptFocusCleanup("grid presentation", restoreGridPresentation)
	attemptFocusCleanup("grid cards", function() restoreGridCards(false) end)
	attemptFocusCleanup("control geometry", restoreFocusGeometry)
	attemptFocusCleanup("control visibility", function() setFocusControlsVisible(false, false) end)
	attemptFocusCleanup("focus layer", hideFocusLayer)
	if clearSelection then
		focusedView = nil
		selectedCardId = nil
		attemptFocusCleanup("selected card label", restoreSelectedCardName)
	end
	focusBusy = false
	focusArrivalComplete = false
	pendingAutoLock = false
end

failFocusToSelection = function()
	local selected = selectedCardId
	focusToken += 1
	focusFallbackForRound = true
	focusModeAvailable = false
	transitionFocusState(if locked then "Locked" else "Browsing", nil)
	deterministicFocusRestore(false)
	focusedView = nil
	selectedCardId = selected
	if selected then
		for _, view in ipairs(gridViews) do view:SetSelected(view.CardId == selected) end
	end
	if lockButtonOriginalText then setLockButtonText(lockButtonOriginalText) end
	setButtonEnabled(lockInButton, gridActive and selectedCardId ~= nil and not locked and not lockPending)
end

clearFocus = function()
	focusToken += 1
	transitionFocusState("Browsing", nil)
	deterministicFocusRestore(true)
	if lockButtonOriginalText then setLockButtonText(lockButtonOriginalText) end
	lockPending = false
	clearGridPointerStates()
end


local function cancelTimer()
	if uiController and type(uiController.StopTimer) == "function" then uiController.StopTimer() end
end

local function cancelRoundTasks()
	roundToken += 1
	cancelTimer()
end

local function clearCards()
	if clearFocus then clearFocus() end
	clearConnections(cardConnections)
	for _, view in ipairs(cardViews) do
		if view and type(view.Destroy) == "function" then view:Destroy() end
	end
	table.clear(cardViews)
	table.clear(gridViews)
	table.clear(gridViewById)
	table.clear(gridDtoById)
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
	if roundScreen and roundScreen.Parent then roundScreen.Visible = true end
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
	introFinished = enabled
	if not enabled then clearGridPointerStates() end
	for _, view in ipairs(gridViews) do
		if view.CardId then view:SetState(if enabled then "Normal" else "Dim") end
	end
	setButtonEnabled(lockInButton, enabled and selectedCardId ~= nil and not locked and not lockPending)
end

local function populateSampleCards(cardDtos: any, container: GuiObject?, state: string, direction: number)
	if not container or not container.Parent or not cardView or type(cardView.Create) ~= "function" or type(cardDtos) ~= "table" then return end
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
	return if gridContainer and gridContainer.Parent then gridContainer else nil
end

local function populateGrid(cardDtos: any)
	if not cardView or type(cardView.Create) ~= "function" or type(cardDtos) ~= "table" then return end
	local grid = findCardGrid()
	if not grid then return end
	local edgePadding = math.max(0, tonumber(Config.UI.Card.HoverEdgePadding) or 0)
	if edgePadding > 0 and not grid:FindFirstChildWhichIsA("UIPadding") then
		local padding = Instance.new("UIPadding")
		padding.Name = "CardHoverPadding"
		padding.PaddingLeft = UDim.new(0, edgePadding)
		padding.PaddingRight = UDim.new(0, edgePadding)
		padding.PaddingTop = UDim.new(0, edgePadding)
		padding.PaddingBottom = UDim.new(0, edgePadding)
		padding.Parent = grid
	end
	local layout = grid:FindFirstChildWhichIsA("UIGridLayout")
	if not layout then
		warnMissingGui("GuessTheRuleGui.MatchHUD.RoundScreen.GridPanel.Container.UIGridLayout", grid)
	else
		layout.FillDirectionMaxCells = math.ceil(math.sqrt(Config.Game.GridSize))
	end

	local views = {}
	for index, dto in ipairs(cardDtos) do
		local view = cardView.Create(dto, grid, { clickable = true, IsGridInteractive = IsGridInteractive })
		if view then
			view.Instance.LayoutOrder = index
			view:SetState(if introFinished then "Normal" else "Dim", true)
			table.insert(cardViews, view)
			table.insert(gridViews, view)
			gridViewById[dto.id] = view
			gridDtoById[dto.id] = dto
			table.insert(views, view)
			local clicked = view.Clicked
			if clicked then
				table.insert(cardConnections, clicked:Connect(function(cardId: string)
					if type(cardId) ~= "string" or not IsGridInteractive() then return end
					if tutorialCardFilter and not tutorialCardFilter(cardId) then
						if cardView and type(cardView.Shake) == "function" then cardView.Shake(gridViewById[cardId]) end
						return
					end
					local liveView = gridViewById[cardId]
					local liveDto = gridDtoById[cardId]
					if liveView and liveDto and focusCard then focusCard(liveView, liveDto) end
				end))
			end
		end
	end
	staggerViews(views)
end

local function checkGridIntegrity(): (boolean, string)
	if #gridViews ~= #cachedGridPayload then return false, string.format("card count %d expected %d", #gridViews, #cachedGridPayload) end
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	for index, view in ipairs(gridViews) do
		local object = cardGui(view)
		if not object or not object.Parent then return false, string.format("card %d instance missing", index) end
		if not object.Visible then return false, string.format("%s is hidden", object.Name) end
		if type(view.IsHitTargetReady) ~= "function" or not view:IsHitTargetReady() then
			return false, string.format("%s hit target is not active/interactable", object.Name)
		end
		if type(view.IsScaleReset) ~= "function" or not view:IsScaleReset() then
			return false, string.format("%s CardScale is not reset", object.Name)
		end
		if type(view.IsZIndexReset) == "function" and not view:IsZIndexReset() then
			return false, string.format("%s ZIndex values are not at BaseZIndex", object.Name)
		end
		local scaleCount = 0
		for _, descendant in ipairs(object:GetDescendants()) do
			if descendant:IsA("UIScale") then
				scaleCount += 1
				if descendant.Name ~= "CardScale" then return false, string.format("%s has extra UIScale %s", object.Name, descendant.Name) end
			end
		end
		if scaleCount ~= 1 then return false, string.format("%s has %d UIScale instances", object.Name, scaleCount) end
		if playerGui and view.ClickTarget and view.ClickTarget:IsA("GuiObject") then
			local center = object.AbsolutePosition + object.AbsoluteSize * 0.5
			local stack = playerGui:GetGuiObjectsAtPosition(math.floor(center.X), math.floor(center.Y))
			local targetIndex = table.find(stack, view.ClickTarget)
			if not targetIndex then return false, string.format("%s HitArea is not in the card-center hit stack", object.Name) end
			for stackIndex = 1, targetIndex - 1 do
				local overlay = stack[stackIndex]
				if overlay.Active and overlay.Interactable and overlay.Visible and not overlay:IsDescendantOf(object) then
					return false, string.format("%s is blocked at card center by %s", object.Name, overlay:GetFullName())
				end
			end
		end
	end
	return true, "all cards restored"
end

local function destroyGridViewsOnly()
	clearConnections(cardConnections)
	for _, view in ipairs(gridViews) do
		if view and type(view.Destroy) == "function" then view:Destroy() end
		local index = table.find(cardViews, view)
		if index then table.remove(cardViews, index) end
	end
	table.clear(gridViews)
	table.clear(gridViewById)
	table.clear(gridDtoById)
end

local function RebuildGrid()
	debugCardFocus("RebuildGrid invoked from Return integrity failure")
	destroyGridViewsOnly()
	if gridContainer then gridContainer.Visible = true end
	setFocusControlsVisible(false, false)
	transitionFocusState("Browsing")
	hideFocusLayer()
	selectedCardId = nil
	focusedCardId = nil
	focusedView = nil
	populateGrid(cachedGridPayload)
	for _, view in ipairs(gridViews) do view:RestoreGridState() end
	setButtonEnabled(lockInButton, false)
end

sendLockCard = function(isAutomatic: boolean): boolean
	if not selectedCardId or locked or lockPending then return false end
	if focusReferencesAvailable() and focusState ~= "Focused" then return false end
	if not uiController or type(uiController.Send) ~= "function" then
		warn(string.format("%s: UIController.Send is unavailable for LockCard", Config.Game.DisplayName))
		return false
	end
	lockPending = true
	transitionFocusState("Locking", selectedCardId)
	pendingAutoLock = false
	clearGridPointerStates()
	setButtonEnabled(lockInButton, false)
	setLockButtonText("LOCKING…")
	setFocusControlsVisible(false, false)
	if isAutomatic then setText({ "PickStatusLabel" }, "Locking your selected card…", true) end
	uiController.Send("LockCard", { cardId = selectedCardId })
	return true
end

local function legacySelectCard(view: any, dto: {[string]: any})
	if selectedCardId == view.CardId then
		selectedCardId = nil
		for _, item in ipairs(gridViews) do
			item:SetSelected(false)
			item:SetState("Normal")
		end
		restoreSelectedCardName()
		setButtonEnabled(lockInButton, false)
		return
	end
	selectedCardId = view.CardId
	for _, item in ipairs(gridViews) do item:SetSelected(item.CardId == selectedCardId) end
	setText({ "SelectedCardName", "SelectedCardLabel" }, tostring(dto.name or ""), true)
	local lockButton = lockInButton
	if lockButton and lockButton:IsA("GuiButton") then
		setButtonEnabled(lockButton, true)
		trackAnimation(lockButton)
		UIAnimator.Pulse(lockButton)
	end
end

layoutFocusStack = function(original: GuiObject): any
	if not focusLayer or not gridPanel then return nil end
	focusHintFitVisible = true
	focusStage = if Config.UI.Focus.UseFocusSlot == true and focusSlot and focusSlot.Parent then focusSlot else gridContainer or gridPanel
	local stage = focusStage
	local stageTop = stage.AbsolutePosition.Y
	local stageBottom = stageTop + stage.AbsoluteSize.Y
	local title = findNamed(roundScreen, { "MatchTitle", "RoundTitle", "RoundLabel", "PhaseLabel", "Title" })
	if title and title:IsA("GuiObject") and title.Visible then
		local titleBottom = title.AbsolutePosition.Y + title.AbsoluteSize.Y
		if titleBottom > stageTop and title.AbsolutePosition.Y < stageBottom then stageTop = titleBottom + Config.UI.Focus.Gap end
	end
	local stageRect = {
		pos = Vector2.new(stage.AbsolutePosition.X, stageTop),
		size = Vector2.new(stage.AbsoluteSize.X, math.max(0, stageBottom - stageTop)),
	}
	local stagePadding = math.max(0, tonumber(Config.UI.Focus.Padding) or 0) * math.min(stageRect.size.X, stageRect.size.Y)
	stageRect.pos += Vector2.new(stagePadding, stagePadding)
	stageRect.size -= Vector2.new(stagePadding * 2, stagePadding * 2)
	local function dimensionFromDesign(control: GuiObject?, axis: "X" | "Y"): number
		if not control then return 0 end
		local absolute = if axis == "X" then control.AbsoluteSize.X else control.AbsoluteSize.Y
		if absolute > 0 then return absolute end
		local design = if axis == "X" then control.Size.X else control.Size.Y
		return math.max(0, design.Scale * (if axis == "X" then stageRect.size.X else stageRect.size.Y) + design.Offset)
	end
	local hintWidth = math.clamp(math.max(dimensionFromDesign(focusHint, "X"), 160), 1, math.max(1, stageRect.size.X))
	local buttonWidth = math.clamp(math.max(dimensionFromDesign(returnButton, "X"), 120), 1, math.max(1, stageRect.size.X))
	local hintHeight = math.max(dimensionFromDesign(focusHint, "Y"), 28)
	local buttonHeight = math.max(dimensionFromDesign(returnButton, "Y"), 40)
	local gap = math.max(0, tonumber(Config.UI.Focus.Gap) or 12)
	local maxWidth = math.max(1, stageRect.size.X * 0.78)
	local controlsHeight = hintHeight + buttonHeight + gap * 2
	local availableHeight = math.max(1, stageRect.size.Y - controlsHeight - gap)
	local maxFraction = math.clamp(tonumber(Config.UI.Focus.MaxHeightFraction) or 0.62, 0.05, 1)
	local maxHeight = math.max(1, math.min(stageRect.size.Y * maxFraction, availableHeight))
	local source = original.AbsoluteSize
	local aspect = if source.Y > 0 then source.X / source.Y else 0.75
	local cardHeight = math.min(maxHeight, maxWidth / math.max(aspect, 0.2))
	local cardWidth = cardHeight * aspect
	local minSize = math.max(1, tonumber(Config.UI.Focus.MinCardSize) or 80)
	if cardHeight >= minSize and cardWidth >= minSize then
		cardHeight = math.max(cardHeight, minSize)
		cardWidth = math.max(cardWidth, minSize)
	end
	cardWidth = math.min(cardWidth, maxWidth)
	cardHeight = math.min(cardHeight, maxHeight)
	local available = math.max(1, stageRect.size.Y - 2 * gap)
	local function requiredStackHeight(): number
		return cardHeight + hintHeight + buttonHeight + gap * (if hintHeight > 0 then 2 else 1)
	end
	if requiredStackHeight() > available and cardHeight > minSize then
		cardHeight = minSize
		cardWidth = math.min(maxWidth, math.max(minSize, cardHeight * aspect))
	end
	if requiredStackHeight() > available then gap = math.min(gap, 6) end
	if requiredStackHeight() > available then buttonHeight = math.max(1, buttonHeight * 0.8) end
	if requiredStackHeight() > available then
		cardHeight = math.max(1, available - hintHeight - buttonHeight - gap * (if hintHeight > 0 then 2 else 1))
		cardWidth = math.min(cardWidth, cardHeight * aspect)
	end
	local totalHeight = requiredStackHeight()
	local groupTop = math.clamp(stageRect.pos.Y + (stageRect.size.Y - totalHeight) * 0.5, stageRect.pos.Y, math.max(stageRect.pos.Y, stageRect.pos.Y + stageRect.size.Y - totalHeight))
	local centerX = stageRect.pos.X + stageRect.size.X * 0.5
	local cardRect = { pos = Vector2.new(centerX - cardWidth * 0.5, groupTop), size = Vector2.new(cardWidth, cardHeight) }
	local hintRect = { pos = Vector2.new(centerX - hintWidth * 0.5, groupTop + cardHeight + gap), size = Vector2.new(hintWidth, hintHeight) }
	local buttonY = hintRect.pos.Y + hintHeight + gap
	local buttonRect = { pos = Vector2.new(centerX - buttonWidth * 0.5, buttonY), size = Vector2.new(buttonWidth, buttonHeight) }
	local cardTarget = ToLayer(cardRect)
	local hintTarget = ToLayer(hintRect)
	local buttonTarget = ToLayer(buttonRect)
	focusHintTargetPosition = UDim2.fromOffset(hintTarget.center.X, hintTarget.center.Y)
	returnButtonTargetPosition = UDim2.fromOffset(buttonTarget.center.X, buttonTarget.center.Y)
	local controls: {GuiObject} = {}
	if focusHint then table.insert(controls, focusHint) end
	if returnButton then table.insert(controls, returnButton) end
	for _, control in ipairs(controls) do
		control.AnchorPoint = Vector2.new(0.5, 0.5)
		control.ZIndex = 9998
		for _, descendant in ipairs(control:GetDescendants()) do
			if descendant:IsA("GuiObject") then descendant.ZIndex = 9998 end
		end
	end
	if focusHint then focusHintFitVisible = true; focusHint.Size = UDim2.fromOffset(hintRect.size.X, hintRect.size.Y) end
	if returnButton then returnButton.Size = UDim2.fromOffset(buttonRect.size.X, buttonRect.size.Y) end
	local stackBottom = buttonRect.pos.Y + buttonRect.size.Y
	local overflow = math.max(0, stageRect.pos.Y - groupTop) + math.max(0, stackBottom - (stageRect.pos.Y + stageRect.size.Y))
	debugCardFocus(string.format("focus fit stage=%s stackTop=%.1f stackBottom=%.1f overflow=%.1f card=%.1fx%.1f gap=%.1f hint=%.1f return=%.1f", tostring(stage:GetFullName()), groupTop, stackBottom, overflow, cardWidth, cardHeight, gap, hintHeight, buttonHeight))
	return stageRect, cardTarget, hintTarget, buttonTarget
end

verifyFocusControlsAfterAnimation = function()
	if not focusLayer then return end
	focusLayer.Visible = true
	ensureFocusAncestorsVisible(returnButton)
	ensureFocusAncestorsVisible(focusHint)
	if returnButton then returnButton.Visible = true end
	if focusHint then focusHint.Visible = true end
	local needsLayout = false
	for _, control in ipairs({ returnButton, focusHint }) do
		if control and (control.AbsoluteSize.X <= 0 or control.AbsoluteSize.Y <= 0) then needsLayout = true end
	end
	if needsLayout then
		local original = cardGui(focusedView)
		if original and layoutFocusStack then
			local ok, failure = pcall(layoutFocusStack, original)
			if not ok then debugCardFocus("focus control one-time layout recompute failed: " .. tostring(failure)) end
		end
		if returnButton and returnButtonTargetPosition then
			returnButton.Position = returnButtonTargetPosition
			returnButton.Visible = true
		end
		if focusHint and focusHintTargetPosition then
			focusHint.Position = focusHintTargetPosition
			focusHint.Visible = true
		end
	end
	if returnButton then
		returnButton.Active = focusState == "Focused"
		setInteractable(returnButton, focusState == "Focused")
	end
	task.defer(debugFocusControls)
end

local function setCloneTarget(clone: GuiObject, target: {center: Vector2, size: Vector2})
	clone.AnchorPoint = Vector2.new(0.5, 0.5)
	clone.Position = UDim2.fromOffset(target.center.X, target.center.Y)
	clone.Size = UDim2.fromOffset(target.size.X, target.size.Y)
end

local function finishFocusArrival(token: number, clone: GuiObject)
	if token ~= focusToken or focusClone ~= clone or focusState ~= "Focused" or not focusBusy then return end
	if not focusReferencesAvailable() then
		if failFocusToSelection then failFocusToSelection() end
		return
	end
	focusArrivalComplete = true
	focusBusy = false
	setFocusControlsVisible(true, true)
	debugFocusGeometry("arrived", cardGui(focusedView), nil, nil, clone)

	local tutorialMode = uiController and type(uiController.IsTutorial) == "function" and uiController.IsTutorial()
	if not tutorialMode and (pendingAutoLock or (currentPickEndsAt and workspace:GetServerTimeNow() >= currentPickEndsAt)) then
		pendingAutoLock = false
		autoLockHandled = true
		if sendLockCard then sendLockCard(true) end
	end
end

local function raiseFocusClone(cloneGui: GuiObject)
	local z = 9997
	cloneGui.ZIndex = z
	for _, descendant in ipairs(cloneGui:GetDescendants()) do
		if descendant:IsA("GuiObject") then descendant.ZIndex = z end
	end
end

focusCard = function(view: any, dto: {[string]: any})
	if not IsGridInteractive() then return end
	if not focusReferencesAvailable() then
		focusFallbackForRound = true
		focusModeAvailable = false
		legacySelectCard(view, dto)
		return
	end
	local original = cardGui(view)
	local layer = focusLayer
	if not original or not original.Parent or not layer or not cardView then
		focusFallbackForRound = true
		focusModeAvailable = false
		legacySelectCard(view, dto)
		return
	end
	if focusClone and clearFocus then clearFocus() end
	layer.Visible = true
	layer.Active = false
	setFocusLayerInput(false)
	saveGridPresentation()
	focusToken += 1
	local token = focusToken
	focusBusy = true
	focusArrivalComplete = false
	pendingAutoLock = false
	selectedCardId = view.CardId
	focusedView = view
	local ok, stageRect, target, hintTarget, buttonTarget = pcall(function()
		RunService.Heartbeat:Wait()
		if token ~= focusToken or not original.Parent then return nil end
		return layoutFocusStack(original)
	end)
	if not ok or not stageRect or not target or not hintTarget or not buttonTarget or token ~= focusToken then
		if failFocusToSelection then failFocusToSelection() end
		return
	end
	local startTarget = ToLayer(focusScreenRect(original))
	local clone = cardView.Create(dto, layer, { clickable = false, Large = true, FocusClone = true })
	if not clone then
		if failFocusToSelection then failFocusToSelection() end
		return
	end
	focusClone = clone
	local cloneGui = cardGui(clone)
	if not cloneGui or cloneGui.Parent ~= layer then
		if failFocusToSelection then failFocusToSelection() end
		return
	end
	cloneGui.Name = "FocusedCardClone"
	if focusCloneDestroyConnection then focusCloneDestroyConnection:Disconnect() end
	focusCloneDestroyConnection = cloneGui.Destroying:Connect(function()
		if focusClone ~= clone then return end
		task.defer(function()
			if focusClone == clone and failFocusToSelection then failFocusToSelection() end
		end)
	end)
	for _, descendant in ipairs(cloneGui:GetDescendants()) do
		if descendant:IsA("UIScale") or descendant.Name == "HitArea" or descendant:IsA("GuiButton") or descendant:IsA("TextBox") then
			debugCardFocus("invalid focus clone descendant removed: " .. descendant.Name)
			descendant:Destroy()
		elseif descendant:IsA("GuiObject") then
			local interactive = descendant.Active
			pcall(function() interactive = interactive or descendant.Interactable or descendant.Selectable end)
			if interactive then
				debugCardFocus("interactive focus clone descendant disabled: " .. descendant.Name)
				descendant.Active = false
				pcall(function() descendant.Interactable = false; descendant.Selectable = false end)
			end
		end
	end
	cloneGui.AnchorPoint = Vector2.new(0.5, 0.5)
	cloneGui.Position = UDim2.fromOffset(startTarget.center.X, startTarget.center.Y)
	cloneGui.Size = UDim2.fromOffset(startTarget.size.X, startTarget.size.Y)
	cloneGui.Visible = true
	raiseFocusClone(cloneGui)
	if focusLayer then focusLayer.Visible = true end
	if focusHint then snapControl(focusHint, true, focusHintTargetPosition and controlStartPosition(focusHintTargetPosition) or nil) end
	if returnButton then snapControl(returnButton, true, returnButtonTargetPosition and controlStartPosition(returnButtonTargetPosition) or nil) end
	view:SetSelected(true)
	if cardView and type(cardView.SetCardGhostHidden) == "function" then cardView.SetCardGhostHidden(view, true) end
	original.Visible = true
	if focusDim then focusDim:Destroy() end
	focusDim = Instance.new("Frame")
	focusDim.Name = "FocusDim"
	focusDim.BorderSizePixel = 0
	focusDim.BackgroundColor3 = Color3.new(0, 0, 0)
	focusDim.BackgroundTransparency = 1
	focusDim.Active = false
	focusDim.ZIndex = 9000
	local dimTarget = ToLayer(focusScreenRect(gridPanel :: GuiObject))
	focusDim.AnchorPoint = Vector2.new(0.5, 0.5)
	focusDim.Position = UDim2.fromOffset(dimTarget.center.X, dimTarget.center.Y)
	focusDim.Size = UDim2.fromOffset(dimTarget.size.X, dimTarget.size.Y)
	focusDim.Parent = layer
	createFocusTween(focusDim, { BackgroundTransparency = math.clamp(tonumber(Config.UI.Focus.Dim) or 0.35, 0, 1) }, Config.UI.Focus.Time, Enum.EasingDirection.Out, token, nil)
	setText({ "SelectedCardName", "SelectedCardLabel" }, tostring(dto.name or ""), true)
	setFocusHint("Choose another card or lock this one.")
	snapControl(focusHint, true, UDim2.fromOffset(hintTarget.center.X, hintTarget.center.Y))
	snapControl(returnButton, true, UDim2.fromOffset(buttonTarget.center.X, buttonTarget.center.Y))
	transitionFocusState("Focused", view.CardId)
	for index, gridView in ipairs(gridViews) do
		if gridView ~= view and type(gridView.SetScaleFactor) == "function" then
			local stagger = math.min((index - 1) * Config.UI.Focus.GridStep, Config.UI.Stagger.Max)
			scheduleFocus(stagger, token, function()
				if focusState == "Focused" and gridView.SetScaleFactor then gridView:SetScaleFactor("Hide", 0, true, Config.UI.Focus.GridHideTime) end
			end)
		end
	end
	if examplesPanel and examplesPanel.Parent then
		trackAnimation(examplesPanel)
		UIAnimator.ScaleOut({ examplesPanel }, { Step = 0, Time = Config.UI.Focus.GridHideTime, Scale = false, Transparency = Config.UI.Focus.ExamplesDim })
	end
	if lockInButton then
		setButtonEnabled(lockInButton, true)
		trackAnimation(lockInButton)
		UIAnimator.Pulse(lockInButton)
	end
	if soundController and type(soundController.Play) == "function" then soundController.Play("Select") end
	debugFocusGeometry("start", original, stageRect, target, cloneGui)
	local completed = false
	local function arrived()
		if completed then return end
		completed = true
		if token ~= focusToken or focusClone ~= clone then return end
		setCloneTarget(cloneGui, target)
		finishFocusArrival(token, cloneGui)
	end
	local tween = createFocusTween(cloneGui, {
		Position = UDim2.fromOffset(target.center.X, target.center.Y),
		Size = UDim2.fromOffset(target.size.X, target.size.Y),
	}, Config.UI.Focus.Time, Enum.EasingDirection.Out, token, arrived)
	scheduleFocus(Config.UI.Focus.Time + 0.25, token, arrived)
	if not tween then arrived() end
end

returnFocusedCard = function()
	if focusState ~= "Focused" or not focusClone or not focusedView then return end
	local clone = focusClone
	local view = focusedView
	local cloneGui = cardGui(clone)
	local original = cardGui(view)
	if not cloneGui or not original or not focusLayer then
		if failFocusToSelection then failFocusToSelection() end
		return
	end
	focusBusy = true
	focusToken += 1
	local token = focusToken
	cancelFocusAnimations()
	transitionFocusState("Returning", focusedCardId)
	setButtonEnabled(lockInButton, false)
	if focusDim then createFocusTween(focusDim, { BackgroundTransparency = 1 }, Config.UI.Focus.ReturnTime, Enum.EasingDirection.InOut, token, nil) end
	setFocusControlsVisible(false, true)
	if soundController and type(soundController.Play) == "function" then soundController.Play("Back") end
	local finished = false
	local function finishReturn()
		if finished or token ~= focusToken then return end
		finished = true
		cancelFocusAnimations()
		if focusCloneDestroyConnection then focusCloneDestroyConnection:Disconnect(); focusCloneDestroyConnection = nil end
		if cloneGui.Parent then
			if UIAnimator.Cancel then attemptFocusCleanup("return tween cancel", function() UIAnimator.Cancel(cloneGui) end) end
			if UIAnimator.Clear then attemptFocusCleanup("return clone animator", function() UIAnimator.Clear(cloneGui) end) end
		end
		if clone and type(clone.Destroy) == "function" then attemptFocusCleanup("return clone destroy", function() clone:Destroy() end)
		elseif cloneGui.Parent then attemptFocusCleanup("return clone gui destroy", function() cloneGui:Destroy() end) end
		focusClone = nil
		if focusDim then attemptFocusCleanup("return dim destroy", function() focusDim:Destroy() end); focusDim = nil end
		attemptFocusCleanup("return grid presentation", restoreGridPresentation)
		attemptFocusCleanup("return grid cards", function() restoreGridCards(false) end)
		if original.Parent then
			attemptFocusCleanup("return original visibility", function()
				original.Visible = true
				if cardView and type(cardView.SetCardGhostHidden) == "function" then cardView.SetCardGhostHidden(view, false) end
			end)
		end
		attemptFocusCleanup("return control geometry", restoreFocusGeometry)
		attemptFocusCleanup("return control visibility", function() setFocusControlsVisible(false, false) end)
		transitionFocusState("Browsing")
		attemptFocusCleanup("return focus layer", hideFocusLayer)
		focusedView = nil
		selectedCardId = nil
		attemptFocusCleanup("return selected label", restoreSelectedCardName)
		if focusHintTextObject and focusHintTextObject.Parent and focusHintOriginalText ~= nil then
			attemptFocusCleanup("return hint text", function() (focusHintTextObject :: any).Text = focusHintOriginalText end)
		end
		if lockButtonOriginalText then attemptFocusCleanup("return lock label", function() setLockButtonText(lockButtonOriginalText :: string) end) end
		focusBusy = false
		pendingAutoLock = false
		focusToken += 1
		local integrityOk, reason = false, "integrity check failed"
		local checkOk, checkResult, checkReason = pcall(checkGridIntegrity)
		if checkOk then integrityOk = checkResult; reason = checkReason else reason = tostring(checkResult) end
		debugCardFocus("Return integrity=" .. tostring(integrityOk) .. " reason=" .. tostring(reason))
		if not integrityOk then attemptFocusCleanup("grid rebuild", RebuildGrid) end
		attemptFocusCleanup("lock button state", function() setButtonEnabled(lockInButton, false) end)
	end
	local function beginReturnTween()
		if token ~= focusToken or focusClone ~= clone then return end
		local ok, destination = pcall(function()
			if not original.Parent then error("original card detached") end
			return ToLayer(focusScreenRect(original))
		end)
		if not ok or not destination then finishReturn(); return end
		local done = false
		local function arrived()
			if done or token ~= focusToken then return end
			done = true
			finishReturn()
		end
		local tween = createFocusTween(cloneGui, {
			Position = UDim2.fromOffset(destination.center.X, destination.center.Y),
			Size = UDim2.fromOffset(destination.size.X, destination.size.Y),
		}, Config.UI.Focus.ReturnTime, Enum.EasingDirection.InOut, token, arrived)
		scheduleFocus(Config.UI.Focus.ReturnTime + 0.35, token, arrived)
		if not tween then arrived() end
	end
	local ok = pcall(function()
		restoreGridPresentation()
		if original.Parent then
			original.Visible = true
			if cardView and type(cardView.SetCardGhostHidden) == "function" then cardView.SetCardGhostHidden(view, false) end
		end
		RunService.Heartbeat:Wait()
		if token ~= focusToken then return end
		restoreGridCards(true, token)
		if examplesPanel and examplesPanel.Parent then
			UIAnimator.ScaleIn({ examplesPanel }, { Step = 0, Time = Config.UI.Focus.ReturnTime, Scale = false, Reset = true })
		end
		beginReturnTween()
	end)
	if not ok then finishReturn() end
end

local function finishPickPhase(token: number)
	if token ~= roundToken then return end
	if uiController and type(uiController.IsTutorial) == "function" and uiController.IsTutorial() then return end
	gridActive = false
	introFinished = false
	if focusState == "Browsing" then transitionFocusState("Locked") end
	setButtonEnabled(lockInButton, false)
	if not autoLockHandled then
		autoLockHandled = true
		if focusModeAvailable then
			if focusState == "Focused" then
				if focusBusy then
					pendingAutoLock = true
				elseif sendLockCard then
					sendLockCard(true)
				end
			end
		elseif selectedCardId and not locked and not lockPending and sendLockCard then
			sendLockCard(true)
		end
	end
end

local function runIntroAndPick(introEndsAt: number, pickEndsAt: number, token: number)
	setText({ "PhaseLabel" }, "GET READY", true)
	local timerLabel = findNamed(gui, { "TimerLabel", "MatchTimer", "CountdownLabel" })
	if timerLabel then trackAnimation(timerLabel) end
	if uiController and type(uiController.StartTimer) == "function" then
		uiController.StartTimer(timerLabel, introEndsAt, {
			Pulse = false,
			OnDone = function()
				if token ~= roundToken then return end
				setText({ "PhaseLabel" }, "PICK A CARD", true)
				showRoundScreen("Pick")
				setGridEnabled(true)
				local grid = findCardGrid()
				if grid then
					trackAnimation(grid)
					UIAnimator.Pulse(grid)
				end
				currentPickEndsAt = pickEndsAt
				if uiController and type(uiController.IsTutorial) == "function" and uiController.IsTutorial() then
					if timerLabel and timerLabel:IsA("GuiObject") then timerLabel.Visible = false end
					return
				end
				uiController.StartTimer(timerLabel, pickEndsAt, {
					Pulse = true,
					OnDone = function() finishPickPhase(token) end,
				})
			end,
		})
		if uiController and type(uiController.IsTutorial) == "function" and uiController.IsTutorial()
			and timerLabel and timerLabel:IsA("GuiObject") then
			timerLabel.Visible = false
		end
	end
end

local function optionButtonFor(template: GuiObject): GuiButton?
	if template:IsA("GuiButton") then return template end
	local candidate = template:FindFirstChildWhichIsA("GuiButton", true)
	return if candidate and candidate:IsA("GuiButton") then candidate else nil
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
	if not uiController or type(uiController.Send) ~= "function" then
		warn(string.format("%s: UIController.Send is unavailable for SubmitRule", Config.Game.DisplayName))
		return
	end
	selectedOptionId = optionId
	rulePending = true
	updateOptionSelection()
	uiController.Send("SubmitRule", { optionId = optionId })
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
	if Config.Debug.Tutorial == true then
		local details = {}
		for _, item in ipairs(options) do table.insert(details, tostring(item.id) .. "=" .. tostring(item.text)) end
		print(string.format("%s: [Tutorial] rule options shuffled=[%s] guide=%s", Config.Game.DisplayName, table.concat(details, ","), tostring(tutorialGuideOptionId)))
	end
	for index, option in ipairs(options) do
		if index > Config.Game.RuleOptionCount then break end
		local clone = template:Clone()
		if UIAnimator.SnapshotDesign then UIAnimator.SnapshotDesign(clone) end
		clone.Name = "RuleOption_" .. tostring(index)
		clone.Visible = true
		clone.LayoutOrder = index
		clone.Parent = container
		local function optionVisualBroken(): boolean
			if clone.AbsoluteSize.X <= 0 or clone.AbsoluteSize.Y <= 0 then return true end
			local hasVisual = false
			local visualObjects: {Instance} = { clone }
			for _, descendant in ipairs(clone:GetDescendants()) do table.insert(visualObjects, descendant) end
			for _, visual in ipairs(visualObjects) do
				if visual:IsA("TextLabel") or visual:IsA("TextButton") then
					if visual.Text ~= "" then
						hasVisual = true
						if visual.TextTransparency < 0.99 then return false end
					end
				elseif visual:IsA("ImageLabel") or visual:IsA("ImageButton") then
					if visual.Image ~= "" then
						hasVisual = true
						if visual.ImageTransparency < 0.99 then return false end
					end
				end
			end
			return clone.BackgroundTransparency >= 0.99 or hasVisual
		end
		if optionVisualBroken() and UIAnimator.RestoreDesign then UIAnimator.RestoreDesign(clone) end
		if Config.Debug.Tutorial == true then print(string.format("%s: [Tutorial] option id=%s text=%s size=(%.1f,%.1f) visible=%s", Config.Game.DisplayName, tostring(option.id), tostring(option.text), clone.AbsoluteSize.X, clone.AbsoluteSize.Y, tostring(clone.Visible))) end
		if optionVisualBroken() and not warnedOptionVisuals[tostring(option.id)] then
			warnedOptionVisuals[tostring(option.id)] = true
			warn(string.format("%s: Rule option %s remains transparent or zero-size after one-time visual restoration", Config.Game.DisplayName, tostring(option.id)))
		end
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
				if ruleSubmitted or rulePending then return end
				if tutorialOptionFilter and not tutorialOptionFilter(option.id) then
					if UIAnimator.Shake then UIAnimator.Shake(button) end
					if soundController and type(soundController.Play) == "function" then soundController.Play("Error") end
					if Config.Debug.Tutorial == true then print(string.format("%s: [Tutorial] rule option rejected id=%s text=%s", Config.Game.DisplayName, tostring(option.id), tostring(option.text))) end
					return
				end
				submitRule(option.id)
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
	if focusReferencesAvailable() and focusState ~= "Focused" then return end
	if sendLockCard then sendLockCard(false) end
end

local function bindFocusControls()
	table.clear(focusControlDesign)
	captureFocusControl(focusHint)
	captureFocusControl(returnButton)
	if focusLayer and focusLayer.Parent then
		transitionFocusState("Browsing")
		hideFocusLayer()
	end
	if returnButton and returnButton.Parent then
		returnButton.Visible = false
		returnButton.Active = false
		setInteractable(returnButton, false)
		local boundReturn = returnButton
		if Config.Debug.CardFocus == true or Config.Debug.Tutorial == true then
			table.insert(connections, UserInputService.InputBegan:Connect(function(inputObject: InputObject, processed: boolean)
				if inputObject.UserInputType ~= Enum.UserInputType.MouseButton1 and inputObject.UserInputType ~= Enum.UserInputType.Touch then return end
				if not boundReturn.Visible or not boundReturn:IsDescendantOf(gui :: ScreenGui) then return end
				local position = inputObject.Position
				local topLeft = boundReturn.AbsolutePosition
				local size = boundReturn.AbsoluteSize
				if position.X < topLeft.X or position.X > topLeft.X + size.X or position.Y < topLeft.Y or position.Y > topLeft.Y + size.Y then return end
				local activePlayerGui = player:FindFirstChildOfClass("PlayerGui")
				local ok, stack = pcall(function() return activePlayerGui and activePlayerGui:GetGuiObjectsAtPosition(position.X, position.Y) or {} end)
				local topObject = if ok and stack and stack[1] then stack[1] else nil
				local top = if topObject then topObject:GetFullName() else "<none>"
				print(string.format("%s: [CardFocus] ReturnButton input state=%s processed=%s top=%s", Config.Game.DisplayName, tostring(focusState), tostring(processed), top))
				local topIsReturn = topObject == boundReturn or (topObject ~= nil and topObject:IsDescendantOf(boundReturn))
				if not topIsReturn then
					print(string.format("%s: [Return] clicked, state=%s, handled=false, reason=intercepted-by:%s, topmost=%s", Config.Game.DisplayName, tostring(focusState), top, top))
				elseif focusState ~= "Focused" or not boundReturn.Active then
					print(string.format("%s: [Return] clicked, state=%s, handled=false, reason=inactive-or-invalid-state, topmost=%s", Config.Game.DisplayName, tostring(focusState), top))
				end
			end))
		end
		table.insert(connections, boundReturn.Activated:Connect(function(inputObject: InputObject?)
			local reason = "handled"
			local handled = false
			local state = focusState
			if state == "Focused" and boundReturn.Parent and boundReturn:IsDescendantOf(gui :: ScreenGui) then
				if returnFocusedCard then returnFocusedCard(); handled = focusState == "Returning" or focusState == "Browsing"; if not handled then reason = "return-handler-guard" end else reason = "handler-unavailable" end
			elseif state == "Returning" or state == "Locking" then
				reason = "recover-stuck-" .. state
				if focusState == "Returning" and clearFocus then clearFocus() elseif failFocusToSelection then failFocusToSelection() end
			else
				reason = "invalid-focus-state-" .. tostring(state)
			end
			if Config.Debug.CardFocus == true or Config.Debug.Tutorial == true then
				local position = inputObject and inputObject.Position or UserInputService:GetMouseLocation()
				local activePlayerGui = player:FindFirstChildOfClass("PlayerGui")
				local ok, stack = pcall(function() return activePlayerGui and activePlayerGui:GetGuiObjectsAtPosition(position.X, position.Y) or {} end)
				local top = if ok and stack and stack[1] then stack[1]:GetFullName() else "<none>"
				print(string.format("%s: [Return] clicked, state=%s, handled=%s, reason=%s, topmost=%s", Config.Game.DisplayName, tostring(state), tostring(handled), reason, top))
				if state == "Focused" and handled then
					print(string.format("%s: [CardFocus] ReturnButton handled state=Focused result=%s", Config.Game.DisplayName, tostring(focusState)))
				end
			end
		end))
	end
	if roundScreen and roundScreen.Parent then
		table.insert(connections, roundScreen:GetPropertyChangedSignal("Visible"):Connect(function()
			if not roundScreen.Visible then
				introFinished = false
				clearGridPointerStates()
				if focusClone and clearFocus then clearFocus() end
			end
		end))
	end
	if gui then
		table.insert(connections, gui:GetPropertyChangedSignal("Enabled"):Connect(function()
			if not gui.Enabled then
				introFinished = false
				clearGridPointerStates()
				if focusClone and clearFocus then clearFocus() end
			end
		end))
	end
	local function monitorReference(object: Instance?)
		if not object then return end
		table.insert(connections, object.AncestryChanged:Connect(function()
			if focusClone and gui and not object:IsDescendantOf(gui) and failFocusToSelection then
				failFocusToSelection()
			end
		end))
	end
	monitorReference(gridPanel)
	monitorReference(gridContainer)
	monitorReference(lockInButton)
	monitorReference(focusLayer)
	monitorReference(returnButton)
	monitorReference(focusHint)
	monitorReference(focusHintTextObject)
end

local function bindLockButton()
	local button = lockInButton
	if not button then return end
	setButtonEnabled(button, false)
	if lockButtonOriginalText == nil and lockButtonLabel and (lockButtonLabel:IsA("TextButton") or lockButtonLabel:IsA("TextLabel") or lockButtonLabel:IsA("TextBox")) then
		lockButtonOriginalText = lockButtonLabel.Text
	end
	trackAnimation(button)
	table.insert(connections, button.Activated:Connect(onLockButtonActivated))
end

function RoundUI.SetDependencies(cardViewModule: any, uiControllerModule: any, soundControllerModule: any)
	cardView = cardViewModule
	uiController = uiControllerModule
	soundController = soundControllerModule
	if uiController and type(uiController.RegisterPodiumCleanup) == "function" then
		uiController.RegisterPodiumCleanup("RoundUI", function() RoundUI.OnPodiumShow() end)
	end
end

function RoundUI.SetUIAnimator(animator: any)
	if type(animator) == "table" then UIAnimator = animator end
end

function RoundUI.Init(screenGui: ScreenGui)
	setTutorialStatusHidden(false)
	clearConnections(connections)
	clearCards()
	clearOptions()
	clearAnimationTargets()
	gui = screenGui
	table.clear(namedGuiCache)
	for _, name in ipairs({ "RoundScreen", "MatchTitle", "TotalScoreLabel", "RoundLabel", "PhaseLabel", "TimerLabel", "MatchTimer", "CountdownLabel", "PickStatusLabel", "PickProgressLabel", "LockedCountLabel", "WaitingForOthersLabel", "PracticeBanner", "GreenPanel", "RedPanel", "GridPanel", "LockInButton", "FocusLayer", "RulePanel", "YourCardSlot", "NoCardPointsNote", "RuleOptionsContainer", "SkipPracticeButton" }) do
		findNamed(screenGui, { name })
	end
	lockButtonOriginalText = nil
	focusHintOriginalText = nil
	focusHintTextObject = nil
	selectedCardNameOriginalText = nil
	selectedCardNameObject = nil
	roundScreen = nil
	gridPanel = nil
	gridContainer = nil
	focusSlot = nil
	focusStage = nil
	lockInButton = nil
	lockButtonLabel = nil
	focusLayer = nil
	returnButton = nil
	focusHint = nil
	examplesPanel = nil
	greenPanel = nil
	redPanel = nil
	greenContainer = nil
	redContainer = nil
	focusFallbackForRound = false
	resolveFocusReferences(screenGui)
	bindFocusControls()
	bindLockButton()
	table.insert(connections, script.Destroying:Connect(function()
		RoundUI.Destroy()
	end))
	hideSkipPractice()
	setVisible({ "PracticeBanner" }, false)
end

function RoundUI.OnMatchStarted(_payload: any?)
	introFinished = false
	currentPickEndsAt = nil
	if clearFocus then clearFocus() end
	transitionFocusState("Browsing")
	focusBusy = false
	pendingAutoLock = false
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
	local isTutorial = uiController and type(uiController.IsTutorial) == "function" and uiController.IsTutorial()
	setTutorialStatusHidden(isTutorial == true)
end

function RoundUI.OnRoundStart(payload: {[string]: any})
	if type(payload) ~= "table" or type(payload.introEndsAt) ~= "number" or type(payload.pickEndsAt) ~= "number" then return end
	if uiController and type(uiController.OnRoundStart) == "function" then uiController.OnRoundStart(payload) end
	cancelRoundTasks()
	if clearFocus then clearFocus() end
	clearAnimationTargets()
	roundToken += 1
	local token = roundToken
	currentPickEndsAt = payload.pickEndsAt
	selectedCardId = nil
	selectedOptionId = nil
	transitionFocusState("Browsing")
	focusBusy = false
	focusFallbackForRound = false
	pendingAutoLock = false
	locked = false
	lockPending = false
	ruleSubmitted = false
	rulePending = false
	autoLockHandled = false
	gridActive = false
	introFinished = false
	clearCards()
	clearOptions()
	if lockButtonOriginalText then setLockButtonText(lockButtonOriginalText) end
	hideSkipPractice()

	local isTutorial = uiController and type(uiController.IsTutorial) == "function" and uiController.IsTutorial()
	local roundLabel = if isTutorial then Config.Tutorial.Text.RoundLabel
		elseif payload.isPractice == true then "PRACTICE"
		else string.format("Round %d/%d", tonumber(payload.round) or 0, tonumber(payload.totalRounds) or Config.Game.TotalRounds)
	setText({ "RoundLabel" }, roundLabel, true)
	setTutorialStatusHidden(isTutorial == true)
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
	populateSampleCards(payload.green, greenContainer, "Valid", -1)
	populateSampleCards(payload.red, redContainer, "Invalid", 1)
	table.clear(cachedGridPayload)
	if type(payload.grid) == "table" then
		for _, dto in ipairs(payload.grid) do
			if type(dto) == "table" then table.insert(cachedGridPayload, table.clone(dto)) end
		end
	end
	populateGrid(cachedGridPayload)
	showRoundScreen("Intro")
	setGridEnabled(false)
	setButtonEnabled(lockInButton, false)
	runIntroAndPick(payload.introEndsAt, payload.pickEndsAt, token)
end

function RoundUI.OnCardLockAck(payload: {[string]: any})
	local ackCardId = if type(payload) == "table" and type(payload.cardId) == "string" then payload.cardId else selectedCardId
	local function readAccessor(name: string, accessor: any): any
		if type(accessor) ~= "function" then return nil end
		local ok, value = pcall(accessor)
		return if ok then value else nil
	end
	local cardRaw = if ackCardId then readAccessor("GetGridCard", function() return RoundUI.GetGridCard(ackCardId) end) else nil
	local card = liveInstance(cardRaw)
	local focusLayerRaw = readAccessor("GetFocusLayer", RoundUI.GetFocusLayer)
	local returnRaw = readAccessor("GetReturnButton", RoundUI.GetReturnButton)
	local hintRaw = readAccessor("GetFocusHint", RoundUI.GetFocusHint)
	local stageRaw = readAccessor("GetFocusStage", RoundUI.GetFocusStage)
	local containerRaw = readAccessor("GetGridContainer", RoundUI.GetGridContainer)
	local focusLayerNow = liveInstance(focusLayerRaw)
	local returnNow = liveInstance(returnRaw)
	local hintNow = liveInstance(hintRaw)
	local stageNow = liveInstance(stageRaw)
	local containerNow = liveInstance(containerRaw)
	local attached = false
	if card and gui then
		local ok, result = pcall(function() return card:IsDescendantOf(gui) end)
		attached = ok and result == true
	end
	local guardReason = if type(payload) ~= "table" then "payload is not a table" elseif not ackCardId then "cardId is nil" elseif not card then "grid card is nil or dead" elseif not attached then "grid card is detached" elseif not lockPending then "no lock request is pending" else nil
	if Config.Debug.CardFocus == true then
		local function stateName(value: any): string
			if typeof(value) ~= "Instance" then return "nil" end
			return if liveInstance(value) then "live" else "dead"
		end
		print(string.format("%s: [CardFocus] CardLockAck cardId=%s gridCard=%s focusLayer=%s returnButton=%s focusHint=%s focusStage=%s gridContainer=%s guard=%s", Config.Game.DisplayName, tostring(ackCardId), stateName(cardRaw), stateName(focusLayerRaw), stateName(returnRaw), stateName(hintRaw), stateName(stageRaw), stateName(containerRaw), guardReason or "none"))
		if guardReason then print(string.format("%s: [CardFocus] CardLockAck guard traceback\n%s", Config.Game.DisplayName, debug.traceback())) end
	end
	if guardReason then return end
	local liveAckCard = card :: GuiObject
	if focusClone and not focusReferencesAvailable() and failFocusToSelection then failFocusToSelection() end
	lockPending = false
	if payload.ok == true then
		locked = true
		transitionFocusState("Locked", selectedCardId)
		focusBusy = false
		focusArrivalComplete = true
		pendingAutoLock = false
		if type(payload.cardId) == "string" then selectedCardId = payload.cardId end
		gridActive = false
		for _, view in ipairs(gridViews) do
			if view.CardId == selectedCardId then
				view:SetState("Locked")
			else
				view:SetState("Dim")
			end
		end
		if focusClone then focusClone:SetState("Locked") end
		setButtonEnabled(lockInButton, false)
		setLockButtonText("LOCKED")
		if not (uiController and type(uiController.IsTutorial) == "function" and uiController.IsTutorial()) then
			setText({ "PickStatusLabel" }, "Card locked", true)
		end
		if focusHint then
			snapControl(focusHint, true, focusHintTargetPosition)
			setFocusLayerInput(false)
			setFocusHint("Locked in! Waiting for others…")
			UIAnimator.PopIn(focusHint)
		end
	elseif currentPickEndsAt and workspace:GetServerTimeNow() < currentPickEndsAt then
		transitionFocusState(if focusModeAvailable and focusClone then "Focused" else "Browsing", if focusModeAvailable and focusClone then selectedCardId else nil)
		focusBusy = if focusModeAvailable and focusClone then not focusArrivalComplete else false
		if lockButtonOriginalText then setLockButtonText(lockButtonOriginalText) end
		if not (uiController and type(uiController.IsTutorial) == "function" and uiController.IsTutorial()) then
			setText({ "PickStatusLabel" }, string.format("%s: card could not be locked; choose again", Config.Game.DisplayName), true)
		end
		if uiController and type(uiController.Toast) == "function" then
			uiController.Toast(string.format("%s: card could not be locked; choose again", Config.Game.DisplayName))
		end
		setGridEnabled(true)
		if focusModeAvailable and focusClone then
			setFocusHint("Choose another card or lock this one.")
			setFocusControlsVisible(true)
			setButtonEnabled(lockInButton, true)
		end
	end
end

function RoundUI.OnPickProgress(payload: {[string]: any})
	if uiController and type(uiController.IsTutorial) == "function" and uiController.IsTutorial() then return end
	if type(payload) == "table" then
		setText({ "PickProgressLabel", "LockedCountLabel" }, string.format("%d/%d locked", tonumber(payload.locked) or 0, tonumber(payload.total) or 0), true)
	end
end

function RoundUI.OnRuleOptions(payload: {[string]: any})
	if type(payload) ~= "table" then return end
	introFinished = false
	if uiController and type(uiController.OnRuleOptions) == "function" then uiController.OnRuleOptions(payload) end
	if clearFocus then clearFocus() end
	roundToken += 1
	cancelTimer()
	selectedOptionId = nil
	rulePending = false
	ruleSubmitted = false
	clearOptions()
	showRoundScreen("Rule")
	local panel = findNamed(gui, { "RulePanel" })
	if panel and panel:IsA("GuiObject") then panel.Visible = true end
	populateLockedCard(payload.lockedCard)
	populateOptions(payload.options)
	if uiController and type(uiController.IsTutorial) == "function" and uiController.IsTutorial() then
		local timerLabel = findNamed(gui, { "TimerLabel", "MatchTimer", "CountdownLabel" })
		if timerLabel and timerLabel:IsA("GuiObject") then timerLabel.Visible = false end
	elseif type(payload.endsAt) == "number" and uiController and type(uiController.StartTimer) == "function" then
		local timerLabel = findNamed(gui, { "TimerLabel", "MatchTimer", "CountdownLabel" })
		if timerLabel then trackAnimation(timerLabel) end
		uiController.StartTimer(timerLabel, payload.endsAt, { Pulse = true })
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
	if clearFocus then clearFocus() end
	roundToken += 1
	cancelTimer()
	clearOptions()
	setGridEnabled(false)
end

function RoundUI.OnPodiumShow(_payload: any?)
	introFinished = false
	cancelRoundTasks()
	if clearFocus then clearFocus() end
	gridActive = false
	clearAnimationTargets()
	clearCards()
	clearOptions()
end

function RoundUI.OnMatchEnded(_payload: any?)
	setTutorialStatusHidden(false)
	introFinished = false
	cancelRoundTasks()
	if clearFocus then clearFocus() end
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
	setButtonEnabled(lockInButton, false)
	if lockButtonOriginalText then setLockButtonText(lockButtonOriginalText) end
	setText({ "RoundLabel", "PhaseLabel", "PickStatusLabel", "PickProgressLabel" }, "")
	transitionFocusState("Browsing")
	focusBusy = false
	pendingAutoLock = false
end

function RoundUI.GetCardTemplate(): GuiObject?
	local activeGui = liveInstance(gui)
	local templates = if activeGui then activeGui:FindFirstChild("Templates") else nil
	local candidate = if templates then templates:FindFirstChild("CardTemplate") else nil
	return if candidate and candidate:IsA("GuiObject") then candidate else nil
end
function RoundUI.GetGridPanel(): GuiObject? return liveInstance(gridPanel) :: GuiObject? end
function RoundUI.GetGridContainer(): GuiObject? return liveInstance(gridContainer) :: GuiObject? end
function RoundUI.GetFocusLayer(): GuiObject? return liveInstance(focusLayer) :: GuiObject? end
function RoundUI.GetReturnButton(): GuiButton? return liveInstance(returnButton) :: GuiButton? end
function RoundUI.GetFocusHint(): GuiObject? return liveInstance(focusHint) :: GuiObject? end
function RoundUI.GetFocusStage(): GuiObject? return liveInstance(focusStage or gridContainer or gridPanel) :: GuiObject? end
function RoundUI.SetTutorialCardFilter(filter: ((string) -> boolean)?) tutorialCardFilter = filter end
function RoundUI.SetTutorialOptionFilter(filter: ((string) -> boolean)?) tutorialOptionFilter = filter end
function RoundUI.SetTutorialTargetIds(cardId: string, optionId: string)
	if type(cardId) == "string" and cardId ~= "" then tutorialGuideCardId = cardId end
	if type(optionId) == "string" and optionId ~= "" then tutorialGuideOptionId = optionId end
end

local tutorialTargetPaths: {[string]: {string}} = {
	GreenPanel = {"MatchHUD", "RoundScreen", "ExamplesPanel", "GreenPanel"},
	RedPanel = {"MatchHUD", "RoundScreen", "ExamplesPanel", "RedPanel"},
	ExamplesPanel = {"MatchHUD", "RoundScreen", "ExamplesPanel"},
	LockInButton = {"MatchHUD", "RoundScreen", "LockInButton"},
	ReturnButton = {"MatchHUD", "RoundScreen", "FocusLayer", "ReturnButton"},
	FocusHint = {"MatchHUD", "RoundScreen", "FocusLayer", "FocusHint"},
	RuleOptionsContainer = {"MatchHUD", "RulePanel", "RuleOptionsContainer"},
	GridPanel = {"MatchHUD", "RoundScreen", "GridPanel"},
	GridContainer = {"MatchHUD", "RoundScreen", "GridPanel", "Container"},
	RulePanel = {"MatchHUD", "RulePanel"},
	BadgeRow = {"MatchHUD", "RevealScreen", "BadgeRow"},
	PointsLabel = {"MatchHUD", "RevealScreen", "PointsLabel"},
	RoundPoints = {"MatchHUD", "RevealScreen", "RoundPoints"},
}
local genericTargetNames = {Container = true, Panel = true, Title = true, Label = true, Button = true}
function RoundUI.GetTarget(name: string): GuiObject?
	if type(name) ~= "string" or name == "" then return nil end
	local ok, result = pcall(function(): Instance?
		if name == "@GuideCard" then return RoundUI.GetGridCard(tutorialGuideCardId) end
		if name == "@GuideOption" then return RoundUI.GetRuleOption(tutorialGuideOptionId) end
		if name == "@FocusCard" then return RoundUI.GetFocusCard() end
		local activeGui = liveInstance(gui)
		if not activeGui then return nil end
		local parts = tutorialTargetPaths[name]
		if parts then
			local object: Instance? = activeGui
			local scope: Instance = activeGui
			local firstPart = 1
			if parts[1] == "MatchHUD" and parts[2] then
				local hud = activeGui:FindFirstChild("MatchHUD")
				local screen = (hud and hud:FindFirstChild(parts[2])) or activeGui:FindFirstChild(parts[2])
				if screen then
					object = screen
					scope = screen
					firstPart = 3
				elseif hud then
					object = hud
					scope = hud
					firstPart = 2
				end
			end
			for index = firstPart, #parts do object = object and object:FindFirstChild(parts[index]) end
			if object and object:IsA("GuiObject") and object:IsDescendantOf(activeGui) then return object end
			if genericTargetNames[name] or name == "GridContainer" then return nil end
			local found: Instance? = nil
			for _, candidate in ipairs(scope:GetDescendants()) do
				if candidate.Name == name then
					if found then return nil end
					found = candidate
				end
			end
			return if found and found:IsA("GuiObject") then found else nil
		end
		if genericTargetNames[name] then return nil end
		return nil
	end)
	if not ok or not result then return nil end
	local valid, descendant = pcall(function()
		return result:IsA("GuiObject") and gui ~= nil and result:IsDescendantOf(gui)
	end)
	return if valid and descendant then result :: GuiObject else nil
end

function RoundUI.GetGridCard(cardId: string): GuiObject?
	if type(cardId) ~= "string" then return nil end
	return cardGui(gridViewById[cardId])
end

function RoundUI.ScrollToCard(cardId: string, animate: boolean)
	local card = RoundUI.GetGridCard(cardId)
	local container = gridContainer
	if not card or not card.Parent or not container or not container:IsA("ScrollingFrame") then return end
	local viewLeft = container.AbsolutePosition.X
	local viewTop = container.AbsolutePosition.Y
	local viewRight = viewLeft + container.AbsoluteSize.X
	local viewBottom = viewTop + container.AbsoluteSize.Y
	local cardLeft = card.AbsolutePosition.X
	local cardTop = card.AbsolutePosition.Y
	local cardRight = cardLeft + card.AbsoluteSize.X
	local cardBottom = cardTop + card.AbsoluteSize.Y
	local dx = if cardLeft < viewLeft then cardLeft - viewLeft elseif cardRight > viewRight then cardRight - viewRight else 0
	local dy = if cardTop < viewTop then cardTop - viewTop elseif cardBottom > viewBottom then cardBottom - viewBottom else 0
	if dx == 0 and dy == 0 then return end
	local canvas = container.CanvasPosition + Vector2.new(dx, dy)
	local maxCanvas = container.AbsoluteCanvasSize - container.AbsoluteWindowSize
	canvas = Vector2.new(math.clamp(canvas.X, 0, math.max(0, maxCanvas.X)), math.clamp(canvas.Y, 0, math.max(0, maxCanvas.Y)))
	if gridScrollTween then gridScrollTween:Cancel(); gridScrollTween = nil end
	if animate and Config.UI.Enabled == true and Config.UI.ReducedMotion ~= true then
		gridScrollTween = TweenService:Create(container, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CanvasPosition = canvas })
		gridScrollTween.Completed:Once(function() gridScrollTween = nil end)
		gridScrollTween:Play()
	else
		container.CanvasPosition = canvas
	end
end

function RoundUI.GetFocusCard(): GuiObject?
	return cardGui(focusClone)
end

function RoundUI.GetRuleOption(optionId: string): GuiObject?
	if type(optionId) ~= "string" then return nil end
	for _, button in ipairs(optionButtons()) do
		if button:GetAttribute("OptionId") == optionId then return button end
	end
	return nil
end
function RoundUI.ScrollToRuleOption(optionId: string)
	local option = RoundUI.GetRuleOption(optionId)
	local container = findNamed(gui, { "RuleOptionsContainer", "RuleOptions" })
	if not option or not container or not container:IsA("ScrollingFrame") then return end
	local delta = option.AbsolutePosition.Y + option.AbsoluteSize.Y - (container.AbsolutePosition.Y + container.AbsoluteSize.Y)
	if option.AbsolutePosition.Y < container.AbsolutePosition.Y then delta = option.AbsolutePosition.Y - container.AbsolutePosition.Y end
	if math.abs(delta) < 1 then return end
	local maximum = math.max(0, container.AbsoluteCanvasSize.Y - container.AbsoluteWindowSize.Y)
	container.CanvasPosition = Vector2.new(container.CanvasPosition.X, math.clamp(container.CanvasPosition.Y + delta, 0, maximum))
end

function RoundUI.OnFocusChanged(callback: (string, string?) -> ()): any
	if type(callback) ~= "function" then return { Disconnect = function() end } end
	local listener = { Callback = callback, Connected = true }
	table.insert(focusChangedListeners, listener)
	local handle = {}
	function handle:Disconnect()
		if not listener.Connected then return end
		listener.Connected = false
		local index = table.find(focusChangedListeners, listener)
		if index then table.remove(focusChangedListeners, index) end
	end
	return handle
end

function RoundUI.Destroy()
	setTutorialStatusHidden(false)
	tutorialCardFilter = nil
	tutorialOptionFilter = nil
	cancelRoundTasks()
	if gridScrollTween then gridScrollTween:Cancel(); gridScrollTween = nil end
	for _, listener in ipairs(focusChangedListeners) do listener.Connected = false end
	table.clear(focusChangedListeners)
	if clearFocus then clearFocus() end
	clearConnections(connections)
	clearConnections(cardConnections)
	clearConnections(optionConnections)
	clearAnimationTargets()
	clearCards()
	clearOptions()
	gui = nil
	tutorialCardFilter = nil
	focusStage = nil
	focusSlot = nil
end

return RoundUI
```

TutorialController | ModuleScript | StarterPlayerScripts/Controllers/TutorialController.lua
```lua
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local TutorialController = {}
local player = Players.LocalPlayer
local controllerFolder = script.Parent
local TutorialSpotlight = require(controllerFolder:WaitForChild("TutorialSpotlight"))
local RoundUI = require(controllerFolder:WaitForChild("RoundUI"))

local uiController: any = nil
local uiAnimator: any = nil
local soundController: any = nil
local tutorialData: {[string]: any}? = nil
local gui: ScreenGui? = nil
local promptFrame: GuiObject? = nil
local confirmFrame: GuiObject? = nil
local confirmPanel: GuiObject? = nil
local coachFrame: GuiObject? = nil
local fadeFrame: GuiObject? = nil
local titleLabel: TextLabel? = nil
local subLabel: TextLabel? = nil
local cancelButton: GuiButton? = nil
local questionLabel: TextLabel? = nil
local confirmBodyLabel: TextLabel? = nil
local yesButton: GuiButton? = nil
local noButton: GuiButton? = nil
local progressFill: GuiObject? = nil
local progressBaseSize: UDim2? = nil
local progressTween: Tween? = nil
local stepLabel: TextLabel? = nil
local coachBodyLabel: TextLabel? = nil
local nextButton: GuiButton? = nil
local skipButton: GuiButton? = nil
local connections: {RBXScriptConnection} = {}
local subscriptions: {any} = {}
local scheduledThreads: {thread} = {}
local activeTweens: {Tween} = {}
local warned: {[string]: boolean} = {}
local started = false
local initialized = false
local enabledByGui = true
local active = false
local promptActive = false
local exiting = false
local tutorialModeSet = false
local matchEmitted = false
local currentState = "Idle"
local confirmContext: string? = nil
local confirmStepToken: number? = nil
local flowToken = 0
local stepToken = 0
local preparationToken = 0
local promptEndsAt: number? = nil
local coachIndex = 0
local currentStep: {[string]: any}? = nil
local currentStepId: string? = nil
local selectedCardId: string? = nil
local selectedOptionId: string? = nil
local tutorialResult: {[string]: any}? = nil
local localParticipants: {{[string]: any}} = {}
local cardsById: {[string]: {[string]: any}} = {}
local prepared: {[string]: any}? = nil
local activeArena: Model? = nil
local activeAvatar: Model? = nil
local prepareCharacterConnection: RBXScriptConnection? = nil
local focusSubscription: any = nil
local bindStepEventListener: ((number?) -> ())? = nil
local coachMoveTween: Tween? = nil
local coachViewportConnection: RBXScriptConnection? = nil
local savedCoachSize: UDim2? = nil
local savedCoachPosition: UDim2? = nil
local savedCoachAnchor: Vector2? = nil
local fadeBaseTransparency = 1
local promptBaseSize: UDim2? = nil
local tutorialZeroClock: number? = nil
local exitGeneration = 0
local roundOptionsReady = false
local transitionRunning = false
local roundStartEmitted = false
local activeOptionOrder: {{[string]: any}} = {}
local promptTick: (number, number) -> ()
local PrepareTutorial: (number) -> ()
local beginTutorialAtZero: (number) -> ()
local runPreparedTutorial: (number) -> ()
local goToStep: (number, number?, string?) -> ()
local advanceToEvent: (string) -> ()
local onTutorialSend: (string, any) -> ()
local exitTutorial: (string, boolean, boolean) -> ()
local abortSilently: () -> ()
local beginGrow: (number) -> ()
local onNextActivated: (number?) -> ()
local updateCoachPlacement: () -> ()

local function warnOnce(key: string, message: string)
	if warned[key] then return end
	warned[key] = true
	warn(string.format("%s: %s", Config.Game.DisplayName, message))
end

local function debugTutorial(label: string)
	if Config.Debug.Tutorial ~= true then return end
	local elapsed = if tutorialZeroClock then os.clock() - tutorialZeroClock
		elseif promptEndsAt then Workspace:GetServerTimeNow() - promptEndsAt
		else 0
	print(string.format("%s: [Tutorial +%.3fs] %s", Config.Game.DisplayName, elapsed, label))
end

local function tutorialTimeline(label: string)
	if Config.Debug.Tutorial ~= true then return end
	print(string.format("%s: [Tutorial os.clock=%.6f] %s", Config.Game.DisplayName, os.clock(), label))
end

local function warnStepFailure(stepId: string, phase: string, failure: any)
	warnOnce("step:" .. stepId .. ":" .. phase, string.format("%s failed for step %s:\n%s", phase, stepId, tostring(failure)))
end

local function childNames(parent: Instance?): string
	if not parent then return "<parent missing>" end
	local names = {}
	for _, child in ipairs(parent:GetChildren()) do table.insert(names, child.Name) end
	table.sort(names)
	return if #names == 0 then "<none>" else table.concat(names, ", ")
end

local function findChild(parent: Instance?, name: string): Instance?
	if not parent then return nil end
	return parent:FindFirstChild(name)
end

local function requireGui(parent: Instance?, name: string, path: string, className: string): Instance?
	local object = findChild(parent, name)
	if not object or not object:IsA(className) then
		warnOnce("gui:" .. path, string.format("TutorialController requires %s; parent children: %s", path, childNames(parent)))
		return nil
	end
	return object
end

local function findText(parent: Instance?, name: string): TextLabel?
	local object = findChild(parent, name)
	if object and object:IsA("TextLabel") then return object end
	return nil
end

local function setInteractable(object: GuiObject?, value: boolean)
	if not object then return end
	pcall(function() object.Interactable = value end)
end

local function setButtonEnabled(button: GuiButton?, enabled: boolean)
	if not button then return end
	button.Active = enabled
	button.AutoButtonColor = enabled
	setInteractable(button, enabled)
end

local function setVisible(frame: GuiObject?, visible: boolean)
	if frame and frame.Parent then frame.Visible = visible end
end

local function setRootZ(frame: GuiObject?, value: number)
	if not frame then return end
	frame.ZIndex = value
	for _, descendant in ipairs(frame:GetDescendants()) do
		if descendant:IsA("GuiObject") then descendant.ZIndex = value + 1 end
	end
end

local function enforceCoachLayer()
	if not coachFrame then return end
	if gui and coachFrame.Parent ~= gui then coachFrame.Parent = gui end
	coachFrame.ZIndex = Config.Tutorial.ZIndex.Coach
	for _, descendant in ipairs(coachFrame:GetDescendants()) do
		if descendant:IsA("GuiObject") and descendant.ZIndex < Config.Tutorial.ZIndex.Coach + 1 then
			descendant.ZIndex = Config.Tutorial.ZIndex.Coach + 1
		end
	end
	coachFrame.Active = true
	setInteractable(coachFrame, true)
end

local function addTween(tween: Tween): Tween
	table.insert(activeTweens, tween)
	tween.Completed:Once(function()
		local index = table.find(activeTweens, tween)
		if index then table.remove(activeTweens, index) end
	end)
	return tween
end

local function cancelTweenList()
	local pending = table.clone(activeTweens)
	table.clear(activeTweens)
	for _, tween in ipairs(pending) do pcall(function() tween:Cancel() end) end
	if progressTween then pcall(function() progressTween:Cancel() end); progressTween = nil end
	if coachMoveTween then
		pcall(function() coachMoveTween:Cancel() end)
		coachMoveTween = nil
	end
end

local function cancelScheduled()
	local pending = table.clone(scheduledThreads)
	table.clear(scheduledThreads)
	for _, thread in ipairs(pending) do pcall(task.cancel, thread) end
end

local function schedule(delaySeconds: number, token: number, callback: () -> ())
	local scheduled: thread
	scheduled = task.delay(math.max(0, delaySeconds), function()
		local index = table.find(scheduledThreads, scheduled)
		if index then table.remove(scheduledThreads, index) end
		if token ~= flowToken or not active or exiting then return end
		local ok, failure = pcall(callback)
		if not ok then
			warnOnce("scheduled:error", "tutorial step callback failed: " .. tostring(failure))
			exitTutorial("error", true, true)
		end
	end)
	table.insert(scheduledThreads, scheduled)
	return scheduled
end

local function playSound(name: string)
	if soundController and type(soundController.Play) == "function" then soundController.Play(name) end
end

local function targetChildNames(parent: Instance?): string
	if not parent then return "<no ancestor>" end
	local ok, children = pcall(function()
		local names = {}
		for _, child in ipairs(parent:GetChildren()) do table.insert(names, child.Name) end
		table.sort(names)
		return if #names > 0 then table.concat(names, ", ") else "<none>"
	end)
	return if ok then children else "<ancestor unavailable>"
end

local targetPaths: {[string]: {Screen: string, Path: {string}}} = {
	GreenPanel = { Screen = "RoundScreen", Path = { "ExamplesPanel", "GreenPanel" } },
	RedPanel = { Screen = "RoundScreen", Path = { "ExamplesPanel", "RedPanel" } },
	ExamplesPanel = { Screen = "RoundScreen", Path = { "ExamplesPanel" } },
	LockInButton = { Screen = "RoundScreen", Path = { "LockInButton" } },
	ReturnButton = { Screen = "RoundScreen", Path = { "FocusLayer", "ReturnButton" } },
	FocusHint = { Screen = "RoundScreen", Path = { "FocusLayer", "FocusHint" } },
	RuleOptionsContainer = { Screen = "RulePanel", Path = { "RuleOptionsContainer" } },
	BadgeRow = { Screen = "RevealScreen", Path = { "BadgeRow" } },
	PointsLabel = { Screen = "RevealScreen", Path = { "PointsLabel" } },
	RoundPoints = { Screen = "RevealScreen", Path = { "RoundPoints" } },
	GridPanel = { Screen = "RoundScreen", Path = { "GridPanel" } },
	GridContainer = { Screen = "RoundScreen", Path = { "GridPanel", "Container" } },
	RulePanel = { Screen = "RulePanel", Path = {} },
}

local uniqueTargetNames = {
	GreenPanel = true,
	RedPanel = true,
	ExamplesPanel = true,
	LockInButton = true,
	ReturnButton = true,
	FocusHint = true,
	BadgeRow = true,
	PointsLabel = true,
	RoundPoints = true,
	RuleOptionsContainer = true,
}

local function screenRoot(screenName: string): Instance?
	if not gui then return nil end
	local screen = gui:FindFirstChild(screenName)
	if screen then return screen end
	local hud = gui:FindFirstChild("MatchHUD")
	return hud and hud:FindFirstChild(screenName) or nil
end

local function pathText(screenName: string, parts: {string}): string
	local prefix = "GuessTheRuleGui."
	if gui and not gui:FindFirstChild(screenName) and gui:FindFirstChild("MatchHUD") then prefix ..= "MatchHUD." end
	local suffix = if #parts > 0 then "." .. table.concat(parts, ".") else ""
	return prefix .. screenName .. suffix
end

local function targetAccessor(name: string): Instance?
	if name == "ReturnButton" then return RoundUI.GetReturnButton() end
	if name == "FocusHint" then return RoundUI.GetFocusHint() end
	if name == "GridPanel" then return RoundUI.GetGridPanel() end
	if name == "GridContainer" then return RoundUI.GetGridContainer() end
	if name == "FocusLayer" then return RoundUI.GetFocusLayer() end
	return nil
end

local function resolveGuiTarget(name: string): (Instance?, string, string)
	local config = targetPaths[name]
	if not config then return nil, "GuessTheRuleGui." .. name, "<no configured screen>" end
	local triedPath = pathText(config.Screen, config.Path)
	local accessorValue = targetAccessor(name)
	if accessorValue and gui and accessorValue:IsDescendantOf(gui) then
		return accessorValue, triedPath, targetChildNames(accessorValue.Parent)
	end

	local screen = screenRoot(config.Screen)
	local lastExisting: Instance? = if screen then screen else gui
	if screen then
		if #config.Path == 0 and screen:IsA("GuiObject") then
			return screen, triedPath, targetChildNames(screen.Parent)
		end
		local object: Instance? = screen
		for _, part in ipairs(config.Path) do
			local child = object and object:FindFirstChild(part)
			if not child then break end
			object = child
			lastExisting = child
		end
		if object and object ~= screen and object:IsA("GuiObject") then
			return object, triedPath, targetChildNames(object.Parent)
		end
		if uniqueTargetNames[name] then
			local matches = {}
			for _, descendant in ipairs(screen:GetDescendants()) do
				if descendant.Name == name then table.insert(matches, descendant) end
			end
			if #matches == 1 and matches[1]:IsA("GuiObject") then
				return matches[1], triedPath, targetChildNames(matches[1].Parent)
			end
		end
	end
	return nil, triedPath, targetChildNames(lastExisting)
end

local function resolveTargetInfo(name: string): (GuiObject?, string, string)
	if name == "@GuideCard" then
		local id = if tutorialData then tutorialData.GuideCardId else "<missing-id>"
		local parent = RoundUI.GetGridContainer()
		local path = (if parent then parent:GetFullName() else "GuessTheRuleGui.RoundScreen.GridPanel.Container") .. ".CardId=" .. tostring(id)
		local value = RoundUI.GetGridCard(id)
		return if value and value:IsA("GuiObject") then value else nil, path, targetChildNames(parent)
	elseif name == "@GuideOption" then
		local id = if tutorialData then tutorialData.GuideOptionId else "<missing-id>"
		local value = RoundUI.GetRuleOption(id)
		local container = resolveGuiTarget("RuleOptionsContainer")
		local basePath = if container then container:GetFullName() else pathText("RulePanel", { "RuleOptionsContainer" })
		local path = basePath .. ".OptionId=" .. tostring(id)
		return if value and value:IsA("GuiObject") then value else nil, path, targetChildNames(container)
	elseif name == "@FocusCard" then
		local value = RoundUI.GetFocusCard()
		local path = if value then value:GetFullName() else "GuessTheRuleGui.RoundScreen.FocusLayer.FocusedCardClone"
		return if value and value:IsA("GuiObject") then value else nil, path, targetChildNames(RoundUI.GetFocusLayer())
	end
	local value, path, children = resolveGuiTarget(name)
	return if value and value:IsA("GuiObject") then value else nil, path, children
end

local function auditTutorialTargets()
	if Config.Debug.Tutorial ~= true then return end
	for name in pairs(targetPaths) do
		local target, path = resolveGuiTarget(name)
		local found = target ~= nil and target:IsA("GuiObject")
		local fullName = if found then target:GetFullName() else "<none>"
		local visible = if found then tostring((target :: GuiObject).Visible) else "<none>"
		local position = if found then tostring((target :: GuiObject).AbsolutePosition) else "<none>"
		local size = if found then tostring((target :: GuiObject).AbsoluteSize) else "<none>"
		print(string.format("%s: [Tutorial] audit target=%s found=%s path=%s fullName=%s Visible=%s AbsolutePosition=%s AbsoluteSize=%s", Config.Game.DisplayName, name, if found then "yes" else "no", path, fullName, visible, position, size))
	end
end

local function scrollIntoView(guiObject: GuiObject)
	local scroller: ScrollingFrame? = nil
	local ancestor = guiObject.Parent
	while ancestor do
		if ancestor:IsA("ScrollingFrame") then scroller = ancestor; break end
		ancestor = ancestor.Parent
	end
	if not scroller or not guiObject.Parent then return end
	local margin = 8
	local viewportLeft = scroller.AbsolutePosition.X + margin
	local viewportTop = scroller.AbsolutePosition.Y + margin
	local viewportRight = scroller.AbsolutePosition.X + scroller.AbsoluteSize.X - margin
	local viewportBottom = scroller.AbsolutePosition.Y + scroller.AbsoluteSize.Y - margin
	local objectLeft = guiObject.AbsolutePosition.X
	local objectTop = guiObject.AbsolutePosition.Y
	local objectRight = objectLeft + guiObject.AbsoluteSize.X
	local objectBottom = objectTop + guiObject.AbsoluteSize.Y
	local dx = if objectLeft < viewportLeft then objectLeft - viewportLeft elseif objectRight > viewportRight then objectRight - viewportRight else 0
	local dy = if objectTop < viewportTop then objectTop - viewportTop elseif objectBottom > viewportBottom then objectBottom - viewportBottom else 0
	if dx == 0 and dy == 0 then return end
	local maximum = scroller.AbsoluteCanvasSize - scroller.AbsoluteWindowSize
	local desired = scroller.CanvasPosition + Vector2.new(dx, dy)
	scroller.CanvasPosition = Vector2.new(math.clamp(desired.X, 0, math.max(0, maximum.X)), math.clamp(desired.Y, 0, math.max(0, maximum.Y)))
end

local function getStepIndex(stepId: string): number?
	if not tutorialData then return nil end
	for index, step in ipairs(tutorialData.Coach.Steps) do
		if step.id == stepId then return index end
	end
	return nil
end

local function resolvedSpotlightTargets(step: {[string]: any}, activeStepToken: number): {any}
	local result: {any} = {}
	local spot = step.spot
	if not spot or type(spot.targets) ~= "table" then return result end
	for _, targetName in ipairs(spot.targets) do
		if type(targetName) == "string" then
			local stableName = targetName
			table.insert(result, {
				token = stableName,
				resolve = function() return resolveTargetInfo(stableName) end,
				path = function() local _, path = resolveTargetInfo(stableName); return path end,
				children = function() local _, _, names = resolveTargetInfo(stableName); return names end,
				stepToken = activeStepToken,
			})
		end
	end
	return result
end

local function substituteText(text: string): string
	local scoring = Config.Scoring
	local rarityName = "no rarity bonus"
	local validResult = "not valid"
	local ruleResult = "wrong"
	if tutorialResult then
		validResult = if tutorialResult.valid then "valid" else "not valid"
		if tutorialResult.valid then
			rarityName = string.lower(tostring(tutorialResult.rarity))
		end
		ruleResult = if tutorialResult.ruleCorrect then "right" else "wrong"
	end
	local values: {[string]: any} = {
		game = Config.Game.DisplayName,
		valid = scoring.Valid,
		uncommon = scoring.Uncommon,
		rare = scoring.Rare,
		legendary = scoring.Legendary,
		rule = scoring.Rule,
		rarity = rarityName,
		validResult = validResult,
		ruleResult = ruleResult,
	}
	return string.gsub(text, "{([%w_]+)}", function(key: string)
		local value = values[key]
		return if value == nil then "{" .. key .. "}" else tostring(value)
	end)
end

local function animateProgressCountdown(duration: number)
	if not progressFill or not progressBaseSize then return end
	if progressTween then progressTween:Cancel(); progressTween = nil end
	local base = progressBaseSize
	local emptySize = UDim2.new(0, 0, base.Y.Scale, base.Y.Offset)
	progressFill.Size = base
	if duration <= 0 then
		progressFill.Size = emptySize
		return
	end
	local tween = TweenService:Create(progressFill, TweenInfo.new(duration, Enum.EasingStyle.Linear, Enum.EasingDirection.Out), { Size = emptySize })
	progressTween = addTween(tween)
	tween.Completed:Once(function()
		if progressTween == tween then progressTween = nil end
	end)
	tween:Play()
end

local function updatePromptSeconds(seconds: number)
	if titleLabel then
		titleLabel.Text = string.gsub(Config.Tutorial.Text.JoinTitle, "{s}", tostring(math.max(0, seconds)))
	end
end

local function animateFade(value: number, token: number, callback: (() -> ())?)
	local frame = fadeFrame
	if not frame or not frame.Parent or token ~= flowToken then return end
	frame.Visible = true
	frame.Active = value < fadeBaseTransparency
	setInteractable(frame, value < fadeBaseTransparency)
	if Config.UI.Enabled ~= true or Config.UI.ReducedMotion == true or Config.Tutorial.FadeTime <= 0 then
		frame.BackgroundTransparency = value
		if callback and token == flowToken then callback() end
		return
	end
	local tween = addTween(TweenService:Create(frame, TweenInfo.new(Config.Tutorial.FadeTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = value }))
	tween.Completed:Once(function(playbackState)
		if token ~= flowToken then return end
		if playbackState == Enum.PlaybackState.Completed then
			if callback then callback() end
		end
	end)
	tween:Play()
end

local function setFrameClosed(frame: GuiObject?)
	if not frame then return end
	frame.Active = false
	setInteractable(frame, false)
	if uiAnimator and type(uiAnimator.Close) == "function" then
		uiAnimator.Close(frame, true)
	else
		frame.Visible = false
	end
end

local function openPrompt()
	if not promptFrame then return end
	promptFrame.Visible = true
	promptFrame.Active = true
	setInteractable(promptFrame, true)
	if uiAnimator and type(uiAnimator.Open) == "function" then uiAnimator.Open(promptFrame) end
end

local function setCountdownButtonText(button: GuiButton?, text: string)
	if button and button:IsA("TextButton") then button.Text = text end
end

local function cancelPreparedCharacterConnection()
	if prepareCharacterConnection then
		prepareCharacterConnection:Disconnect()
		prepareCharacterConnection = nil
	end
end

local function destroyPreparedRecord(record: {[string]: any}?)
	if not record then return end
	record.Cancelled = true
	cancelPreparedCharacterConnection()
	if record.Arena and record.Arena.Parent then record.Arena:Destroy()
	elseif record.Arena then record.Arena:Destroy() end
	if record.ReadySignal then
		pcall(function() record.ReadySignal:Destroy() end)
		record.ReadySignal = nil
	end
end

local function clearPrepared()
	preparationToken += 1
	local record = prepared
	prepared = nil
	if record and not record.Used then destroyPreparedRecord(record) end
	cancelPreparedCharacterConnection()
end

local function makeAvatarClone(character: Model, arena: Model): Model?
	local oldArchivable = character.Archivable
	local clone: Model? = nil
	local ok, failure = pcall(function()
		character.Archivable = true
		clone = character:Clone()
	end)
	pcall(function() character.Archivable = oldArchivable end)
	if not ok or not clone then
		warnOnce("avatar:clone", "could not clone the tutorial avatar: " .. tostring(failure))
		return nil
	end
	clone.Name = "TutorialAvatar_Client"
	for _, descendant in ipairs(clone:GetDescendants()) do
		if descendant:IsA("Script") or descendant:IsA("LocalScript") or descendant:IsA("ModuleScript") then
			descendant:Destroy()
		elseif descendant:IsA("BasePart") then
			descendant.Anchored = true
			pcall(function() descendant.CanCollide = false end)
			pcall(function() descendant.CanTouch = false end)
			pcall(function() descendant.CanQuery = false end)
		end
	end
	local humanoid = clone:FindFirstChildWhichIsA("Humanoid", true)
	if humanoid then humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end
	clone.Parent = arena
	return clone
end

local function placeAvatar(arena: Model, avatar: Model?)
	if not avatar or not avatar.Parent then return end
	local pillars = arena:FindFirstChild("Pillars")
	local pillar = pillars and pillars:FindFirstChild("Pillar_1")
	local rootPart = avatar:FindFirstChild("HumanoidRootPart")
	local humanoid = avatar:FindFirstChildWhichIsA("Humanoid", true)
	if not pillar or not pillar:IsA("BasePart") or not rootPart or not rootPart:IsA("BasePart") or not humanoid then return end
	local position = pillar.Position + Vector3.new(0, pillar.Size.Y * 0.5 + humanoid.HipHeight + rootPart.Size.Y * 0.5, 0)
	avatar:PivotTo(CFrame.new(position) * avatar:GetPivot().Rotation)
end

local function replacePreparedAvatar(record: {[string]: any}, character: Model)
	if prepared ~= record or record.Cancelled or record.Used or not record.Arena then return end
	if record.Avatar then record.Avatar:Destroy(); record.Avatar = nil end
	if Config.Tutorial.ShowAvatar == true then
		record.Avatar = makeAvatarClone(character, record.Arena)
		placeAvatar(record.Arena, record.Avatar)
	end
end

local function buildParticipants(record: {[string]: any}, pillars: Folder)
	local botCount = math.max(0, math.floor(Config.Tutorial.BotCount))
	local maxCount = botCount + 1
	local participants = {
		{ Id = "T_YOU", Name = player.DisplayName, IsBot = false, Score = 0, PillarIndex = 1 },
	}
	local botNames = table.clone(Config.Bots.Names)
	local rng = Random.new()
	for index = #botNames, 2, -1 do
		local other = rng:NextInteger(1, index)
		botNames[index], botNames[other] = botNames[other], botNames[index]
	end
	for index = 1, botCount do
		table.insert(participants, {
			Id = "T_B" .. tostring(index),
			Name = botNames[index] or string.format("Bot %d", index),
			IsBot = true,
			Score = 0,
			PillarIndex = index + 1,
		})
	end
	for _, child in ipairs(pillars:GetChildren()) do
		local index = tonumber(string.match(child.Name, "^Pillar_(%d+)$"))
		if index and index > maxCount then child:Destroy() end
	end
	for index = 1, maxCount do
		local part = pillars:FindFirstChild("Pillar_" .. tostring(index))
		if not part or not part:IsA("BasePart") then
			error(string.format("%s.Pillars.Pillar_%d is missing or not a BasePart", Config.Tutorial.ArenaName, index))
		end
		part.Anchored = true
		local bottom = part.Position.Y - part.Size.Y * 0.5
		part.Size = Vector3.new(part.Size.X, Config.Pillars.BaseHeight, part.Size.Z)
		part.Position = Vector3.new(part.Position.X, bottom + Config.Pillars.BaseHeight * 0.5, part.Position.Z)
		local tag = findChild(part, "NameTag")
		local nameLabel = findText(tag, "NameLabel")
		local scoreLabel = findText(tag, "ScoreLabel")
		if nameLabel then nameLabel.Text = participants[index].Name end
		if scoreLabel then scoreLabel.Text = "0" end
	end
	record.Participants = participants
	record.Pillars = pillars
end

PrepareTutorial = function(token: number)
	local record = prepared
	if not record or record.Token ~= token or record.Cancelled then return end
	local localArena: Model? = nil
	local ok, failure = pcall(function()
		local tutorialFolder = ReplicatedStorage:WaitForChild("Tutorial", Config.Tutorial.PrepareTimeout)
		if not tutorialFolder then error("ReplicatedStorage.Tutorial did not arrive before timeout") end
		local template = tutorialFolder:WaitForChild(Config.Tutorial.ArenaName, Config.Tutorial.PrepareTimeout)
		if not template or not template:IsA("Model") then error("ReplicatedStorage.Tutorial." .. Config.Tutorial.ArenaName .. " is missing or not a Model") end
		local cloneOk, cloneResult = pcall(function() return template:Clone() end)
		if not cloneOk or not cloneResult or not cloneResult:IsA("Model") then error("could not clone " .. Config.Tutorial.ArenaName .. ": " .. tostring(cloneResult)) end
		localArena = cloneResult
		localArena.Name = "TutorialArena_Client_" .. tostring(player.UserId)
		localArena.Parent = nil
		record.Arena = localArena
		local cameraPoint = localArena:FindFirstChild("CameraPoint", true)
		if not cameraPoint or not cameraPoint:IsA("BasePart") then error(Config.Tutorial.ArenaName .. ".CameraPoint is missing or not a BasePart") end
		local pillars = localArena:FindFirstChild("Pillars")
		if not pillars or not pillars:IsA("Folder") then error(Config.Tutorial.ArenaName .. ".Pillars folder is missing") end
		buildParticipants(record, pillars)
		record.CameraCFrame = cameraPoint.CFrame
		record.CardsById = {}
		for _, card in ipairs(tutorialData.Grid) do record.CardsById[card.id] = card end
		if Config.Tutorial.ShowAvatar == true and player.Character then
			record.Avatar = makeAvatarClone(player.Character, localArena)
			placeAvatar(localArena, record.Avatar)
		end
		record.Payloads = {
			Green = table.clone(tutorialData.Green),
			Red = table.clone(tutorialData.Red),
			Grid = table.clone(tutorialData.Grid),
			Options = table.clone(tutorialData.Options),
		}
	end)
	if prepared ~= record or record.Cancelled or token ~= preparationToken then
		if localArena then localArena:Destroy() end
		return
	end
	if not ok then
		record.Failure = tostring(failure)
		warnOnce("prepare:failed", "tutorial prebuild failed: " .. tostring(failure))
	end
	record.Ready = true
	debugTutorial(if record.Failure then "preparation failed" else "preparation ready")
	if localArena then
		local preloadJob = task.spawn(function()
			local preloadOk, preloadFailure = pcall(function() ContentProvider:PreloadAsync({ localArena :: Model }) end)
			record.Preloaded = preloadOk
			record.PreloadFailure = if preloadOk then nil else tostring(preloadFailure)
		end)
		record.PreloadJob = preloadJob
	end
	if record.ReadySignal then record.ReadySignal:Fire() end
end

local function beginPreparation()
	debugTutorial("preparation started")
	preparationToken += 1
	local token = preparationToken
	local record = {
		Token = token,
		Ready = false,
		Cancelled = false,
		Used = false,
		ReadySignal = Instance.new("BindableEvent"),
	}
	prepared = record
	cancelPreparedCharacterConnection()
	prepareCharacterConnection = player.CharacterAdded:Connect(function(character)
		if prepared == record and not record.Used and not record.Cancelled then
			task.spawn(replacePreparedAvatar, record, character)
		end
	end)
	task.spawn(PrepareTutorial, token)
end

local function waitForPrepared(token: number): (boolean, string?)
	local deadline = os.clock() + math.max(0, Config.Tutorial.PrepareTimeout)
	while active and not exiting and token == flowToken do
		local record = prepared
		if record and record.Ready then
			if record.Failure then return false, record.Failure end
			return true, nil
		end
		if os.clock() >= deadline then return false, "tutorial preparation exceeded its ready timeout" end
		task.wait(0.025)
	end
	return false, "tutorial start was cancelled"
end

local function sortedParticipants(): {{[string]: any}}
	local values = table.clone(localParticipants)
	table.sort(values, function(left, right)
		if left.Score == right.Score then return left.Id < right.Id end
		return left.Score > right.Score
	end)
	for rank, participant in ipairs(values) do participant.Rank = rank end
	return values
end

local function emitScoreUpdate()
	if not uiController or type(uiController.Emit) ~= "function" then return end
	local standings = {}
	for rank, participant in ipairs(sortedParticipants()) do
		table.insert(standings, {
			id = participant.Id,
			name = participant.Name,
			isBot = participant.IsBot,
			score = participant.Score,
			rank = rank,
		})
	end
	uiController.Emit("ScoreUpdate", { standings = standings })
end

local function scoreFor(valid: boolean, rarity: string, ruleCorrect: boolean): number
	local points = 0
	if valid then
		points += Config.Scoring.Valid
		if rarity == Config.Rarity.Uncommon then points += Config.Scoring.Uncommon
		elseif rarity == Config.Rarity.Rare then points += Config.Scoring.Rare
		elseif rarity == Config.Rarity.Legendary then points += Config.Scoring.Legendary end
	end
	if ruleCorrect then points += Config.Scoring.Rule end
	return points
end

local function buildResult(id: string, name: string, isBot: boolean, card: {[string]: any}, valid: boolean, rarity: string, ruleCorrect: boolean): {[string]: any}
	local points = scoreFor(valid, rarity, ruleCorrect)
	return {
		id = id,
		name = name,
		isBot = isBot,
		cardId = card.id,
		cardName = card.name,
		cardIcon = card.icon,
		valid = valid,
		rarity = if valid then rarity else Config.Rarity.None,
		ruleCorrect = ruleCorrect,
		points = points,
		total = points,
	}
end

local function resolveResults(): {{[string]: any}}
	if not tutorialData or not prepared and not activeArena or not selectedCardId or not selectedOptionId then return {} end
	local cards = if activeArena then cardsById else if prepared then prepared.CardsById else {}
	local selected = cards[selectedCardId]
	if not selected then return {} end
	local data = tutorialData
	local results = {}
	local rarity = data.RarityByCardId[selectedCardId] or Config.Rarity.None
	local valid = rarity ~= Config.Rarity.None
	table.insert(results, buildResult("T_YOU", player.DisplayName, false, selected, valid, rarity, selectedOptionId == data.CorrectOptionId))
	for index, bot in ipairs(data.BotResults) do
		local card = cards[bot.gridCardId]
		if card then
			local participant = localParticipants[index + 1]
			table.insert(results, buildResult(bot.id, participant and participant.Name or (Config.Bots.Names[index] or "Bot"), true, card, bot.valid, bot.rarity, bot.ruleCorrect))
		end
	end
	return results
end

local function updateScores(results: {{[string]: any}})
	local points: {[string]: number} = {}
	for _, result in ipairs(results) do points[result.id] = result.points end
	for _, participant in ipairs(localParticipants) do
		participant.Score = points[participant.Id] or participant.Score
	end
end

local function currentStepTargets(step: {[string]: any}, activeStepToken: number): {any}
	return resolvedSpotlightTargets(step, activeStepToken)
end

local function rectOverlaps(a: {X: number, Y: number, W: number, H: number}, b: {X: number, Y: number, W: number, H: number}): boolean
	return a.X < b.X + b.W and a.X + a.W > b.X and a.Y < b.Y + b.H and a.Y + a.H > b.Y
end

local function targetContainsName(step: {[string]: any}, name: string): boolean
	local spot = step.spot
	if not spot or type(spot.targets) ~= "table" then return false end
	return table.find(spot.targets, name) ~= nil
end

local function overlapArea(a: {X: number, Y: number, W: number, H: number}, b: {X: number, Y: number, W: number, H: number}): number
	local width = math.max(0, math.min(a.X + a.W, b.X + b.W) - math.max(a.X, b.X))
	local height = math.max(0, math.min(a.Y + a.H, b.Y + b.H) - math.max(a.Y, b.Y))
	return width * height
end

updateCoachPlacement = function()
	if not coachFrame or not coachFrame.Parent or not gui then return end
	if Config.Tutorial.Coach.Movable ~= true then
		if coachMoveTween then coachMoveTween:Cancel(); coachMoveTween = nil end
		return
	end
	local spotlightRoot = gui:FindFirstChild("TutorialSpotlight")
	if not spotlightRoot or not spotlightRoot:IsA("GuiObject") then return end
	local viewport = spotlightRoot.AbsoluteSize
	if viewport.X <= 0 or viewport.Y <= 0 then return end
	local margin = math.max(0, Config.Tutorial.Coach.Margin)
	local maxWidth = math.max(1, Config.Tutorial.Coach.MaxWidth)
	local baseSize = savedCoachSize or coachFrame.Size
	local wantedWidth = baseSize.X.Scale * viewport.X + baseSize.X.Offset
	local wantedHeight = baseSize.Y.Scale * viewport.Y + baseSize.Y.Offset
	local width = math.max(1, math.min(wantedWidth, maxWidth, viewport.X - margin * 2))
	local height = math.max(1, math.min(wantedHeight, viewport.Y - margin * 2))
	coachFrame.Size = UDim2.fromOffset(width, height)
	coachFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	local hole = TutorialSpotlight.GetHoleRect()
	local holeExpanded = if hole then {
		X = hole.X - margin,
		Y = hole.Y - margin,
		W = hole.W + margin * 2,
		H = hole.H + margin * 2,
	} else nil
	local candidates = {
		{ X = (viewport.X - width) * 0.5, Y = viewport.Y - height - margin },
		{ X = (viewport.X - width) * 0.5, Y = margin },
		{ X = margin, Y = viewport.Y - height - margin },
		{ X = viewport.X - width - margin, Y = viewport.Y - height - margin },
	}
	local lockTarget = resolveTargetInfo("LockInButton")
	local lockRect: {X: number, Y: number, W: number, H: number}? = nil
	if lockTarget and not targetContainsName(currentStep or {}, "LockInButton") then
		local origin = spotlightRoot.AbsolutePosition
		lockRect = {
			X = lockTarget.AbsolutePosition.X - origin.X - margin,
			Y = lockTarget.AbsolutePosition.Y - origin.Y - margin,
			W = lockTarget.AbsoluteSize.X + margin * 2,
			H = lockTarget.AbsoluteSize.Y + margin * 2,
		}
	end
	local chosen: {X: number, Y: number}? = nil
	local leastConflict: {X: number, Y: number}? = nil
	local leastConflictScore = math.huge
	for _, candidate in ipairs(candidates) do
		local clamped = {
			X = math.clamp(candidate.X, margin, math.max(margin, viewport.X - margin - width)),
			Y = math.clamp(candidate.Y, margin, math.max(margin, viewport.Y - margin - height)),
		}
		local fits = candidate.X >= margin and candidate.Y >= margin
			and candidate.X + width <= viewport.X - margin
			and candidate.Y + height <= viewport.Y - margin
		local rect = { X = clamped.X, Y = clamped.Y, W = width, H = height }
		local clearHole = not holeExpanded or not rectOverlaps(rect, holeExpanded)
		local clearLock = not lockRect or not rectOverlaps(rect, lockRect)
		local conflictScore = (if holeExpanded then overlapArea(rect, holeExpanded) else 0)
			+ (if lockRect then overlapArea(rect, lockRect) else 0)
		if not fits then conflictScore += viewport.X * viewport.Y end
		if conflictScore < leastConflictScore then
			leastConflictScore = conflictScore
			leastConflict = clamped
		end
		if fits and clearHole and clearLock then chosen = candidate; break end
	end
	if not chosen then chosen = leastConflict or candidates[1] end
	local x = math.clamp(chosen.X + width * 0.5, margin + width * 0.5, math.max(margin + width * 0.5, viewport.X - margin - width * 0.5))
	local y = math.clamp(chosen.Y + height * 0.5, margin + height * 0.5, math.max(margin + height * 0.5, viewport.Y - margin - height * 0.5))
	local position = UDim2.fromOffset(x, y)
	if coachMoveTween then coachMoveTween:Cancel(); coachMoveTween = nil end
	if Config.UI.Enabled == true and Config.UI.ReducedMotion ~= true and Config.Tutorial.Coach.MoveTime > 0 then
		coachMoveTween = addTween(TweenService:Create(coachFrame, TweenInfo.new(Config.Tutorial.Coach.MoveTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = position }))
		coachMoveTween:Play()
	else
		coachFrame.Position = position
	end
end

local function setNextButton(step: {[string]: any})
	if not nextButton or not tutorialData then return end
	local canAdvance = step.advance == "next"
	nextButton.Visible = canAdvance
	setButtonEnabled(nextButton, canAdvance)
	if nextButton:IsA("TextButton") then
		nextButton.Text = tostring(step.buttonText or (step.id == "Finish" and tutorialData.Coach.Finish or tutorialData.Coach.Next))
	end
end

local function showCoachStep(step: {[string]: any}, index: number, stepCount: number)
	if coachFrame then
		coachFrame.Visible = true
		coachFrame.Active = true
		setInteractable(coachFrame, true)
	end
	if stepLabel then
		local ok, failure = pcall(function() stepLabel.Text = string.format("STEP %d/%d", index, stepCount) end)
		if not ok then warnStepFailure(step.id, "coach step label", debug.traceback(tostring(failure), 2)) end
	end
	if coachBodyLabel then
		local ok, failure = xpcall(function()
			local body = substituteText(tostring(step.text or ""))
			coachBodyLabel.RichText = true
			coachBodyLabel.TextWrapped = true
			local shown = false
			if uiAnimator and type(uiAnimator.FadeText) == "function" then
				shown = pcall(uiAnimator.FadeText, coachBodyLabel, body)
			end
			if not shown then coachBodyLabel.Text = body end
		end, debug.traceback)
		if not ok then warnStepFailure(step.id, "coach body", failure) end
	end
	local nextOk, nextFailure = pcall(setNextButton, step)
	if not nextOk then
		warnStepFailure(step.id, "coach NextButton", debug.traceback(tostring(nextFailure), 2))
		if step.advance == "next" and nextButton then nextButton.Visible = true; setButtonEnabled(nextButton, true) end
	end
	if skipButton then
		pcall(function()
			skipButton.Visible = true
			setButtonEnabled(skipButton, true)
		end)
	end
	if coachFrame then
		coachFrame.Visible = true
		coachFrame.Active = true
		setInteractable(coachFrame, true)
	end
	enforceCoachLayer()
	if Config.Tutorial.Coach.Movable ~= true and coachFrame and uiAnimator and type(uiAnimator.Open) == "function" then
		pcall(uiAnimator.Open, coachFrame)
		coachFrame.Visible = true
	end
	playSound("TutorialStep")
	updateCoachPlacement()
	local camera = Workspace.CurrentCamera
	if camera and not coachViewportConnection then
		coachViewportConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			task.defer(updateCoachPlacement)
		end)
	end
end

local function emitTutorialRoundStartOnce()
	if roundStartEmitted then return end
	roundStartEmitted = true
	if not uiController or type(uiController.Emit) ~= "function" then error("UIController.Emit is unavailable for tutorial RoundStart") end
	local introEndsAt = Workspace:GetServerTimeNow() + Config.Tutorial.IntroSeconds
	local pickEndsAt = introEndsAt + Config.Tutorial.NoTimeout
	local payload = {
		round = 1,
		totalRounds = 1,
		isPractice = false,
		green = table.clone(tutorialData.Green),
		red = table.clone(tutorialData.Red),
		grid = table.clone(tutorialData.Grid),
		introEndsAt = introEndsAt,
		pickEndsAt = pickEndsAt,
	}
	uiController.Emit("RoundStart", payload)
end

local function debugRuleOptions()
	if Config.Debug.Tutorial ~= true or not tutorialData then return end
	local guideId = tutorialData.GuideOptionId
	local guideText = "<missing>"
	local expectedMatches = false
	for _, option in ipairs(activeOptionOrder) do
		if option.id == guideId then guideText = tostring(option.text); expectedMatches = option.text == tutorialData.RuleText end
	end
	print(string.format("%s: [Tutorial] Rule guide id=%s text=%s RuleText=%s matches=%s", Config.Game.DisplayName, tostring(guideId), guideText, tostring(tutorialData.RuleText), tostring(expectedMatches)))
	for _, option in ipairs(activeOptionOrder) do
		local object = RoundUI.GetRuleOption(option.id)
		local visible = "no-instance"
		local position = "none"
		local size = "none"
		local shownText = tostring(option.text)
		if object then
			visible = tostring(object.Visible)
			position = tostring(object.AbsolutePosition)
			size = tostring(object.AbsoluteSize)
			if object:IsA("TextButton") then shownText = object.Text
			else
				local label = object:FindFirstChildWhichIsA("TextLabel", true)
				if label then shownText = label.Text end
			end
		end
		print(string.format("%s: [Tutorial] Rule option id=%s text=%s Visible=%s AbsolutePosition=%s AbsoluteSize=%s", Config.Game.DisplayName, tostring(option.id), shownText, visible, position, size))
	end
end

local function runStepSideEffects(step: {[string]: any}, previousStep: {[string]: any}?)
	if previousStep and previousStep.id == "Welcome" and step.id == "Green" then
		emitTutorialRoundStartOnce()
		auditTutorialTargets()
	end
	local isPickStep = step.id == "Pick" or step.id == "Review"
	if tutorialData and type(RoundUI.SetTutorialTargetIds) == "function" then RoundUI.SetTutorialTargetIds(tutorialData.GuideCardId, tutorialData.GuideOptionId) end
	if isPickStep and Config.Tutorial.LockPickToGuide == true and tutorialData then
		RoundUI.SetTutorialCardFilter(function(cardId: string): boolean return cardId == tutorialData.GuideCardId end)
	else
		RoundUI.SetTutorialCardFilter(nil)
	end
	if step.id == "Rule" and tutorialData and Config.Tutorial.LockRuleToGuide == true then
		RoundUI.SetTutorialOptionFilter(function(optionId: string): boolean return optionId == tutorialData.GuideOptionId end)
	else
		RoundUI.SetTutorialOptionFilter(nil)
	end
	if step.id == "Pick" and tutorialData then RoundUI.ScrollToCard(tutorialData.GuideCardId, false) end
	if step.id == "Rule" and tutorialData then
		debugRuleOptions()
		local expectedToken = stepToken
		local deadline = os.clock() + math.max(0, tonumber(Config.Tutorial.Spotlight.WaitTarget) or 0)
		task.spawn(function()
			while active and not exiting and stepToken == expectedToken and currentStep == step and os.clock() <= deadline do
				local option = RoundUI.GetRuleOption(tutorialData.GuideOptionId)
				if option and option:IsA("GuiObject") and option.Parent then
					scrollIntoView(option)
					return
				end
				RunService.Heartbeat:Wait()
			end
		end)
	end
	if step.id == "Grow" and previousStep and previousStep.id == "Points" then beginGrow(flowToken) end
	if bindStepEventListener then bindStepEventListener(stepToken) end
end

local function forceStepUsable(step: {[string]: any}, token: number)
	if token ~= stepToken or not active or exiting then return end
	pcall(function()
		enforceCoachLayer()
		if coachFrame then
			if not coachFrame.Visible then coachFrame.Visible = true end
			if not coachFrame.Active then coachFrame.Active = true end
			setInteractable(coachFrame, true)
		end
		if skipButton and (not skipButton.Visible or not skipButton.Active) then
			skipButton.Visible = true
			setButtonEnabled(skipButton, true)
		end
		if step.advance == "next" and nextButton then
			nextButton.Visible = true
			setButtonEnabled(nextButton, true)
		end
	end)
end

goToStep = function(index: number, expectedToken: number?, requestedExitReason: string?)
	if transitionRunning or not active or exiting or not tutorialData then return end
	if expectedToken ~= nil and expectedToken ~= stepToken then return end
	if index < 1 then return end
	if index > #tutorialData.Coach.Steps then
		exitTutorial(requestedExitReason or (if currentStep and currentStep.id == "Finish" then "finished" else "skipped"), true, true)
		return
	end
	transitionRunning = true
	local previousStep = currentStep
	local step = tutorialData.Coach.Steps[index]
	stepToken += 1
	local currentStepToken = stepToken
	coachIndex = index
	currentStep = step
	currentStepId = step.id
	tutorialTimeline(string.format("goToStep begin step=%s index=%d token=%d", step.id, index, currentStepToken))
	local success, failure = xpcall(function()
		local hideOk, hideFailure = xpcall(function() TutorialSpotlight.Hide(true) end, debug.traceback)
		if not hideOk then warnStepFailure(step.id, "previous spotlight hide", hideFailure) end
		if currentStepToken ~= stepToken or not active or exiting then return end

		local coachOk, coachFailure = xpcall(function()
			showCoachStep(step, index, #tutorialData.Coach.Steps)
		end, debug.traceback)
		tutorialTimeline(string.format("coach text set step=%s token=%d", step.id, currentStepToken))
		if not coachOk then
			warnStepFailure(step.id, "coach update", coachFailure)
			forceStepUsable(step, currentStepToken)
		end
		if currentStepToken ~= stepToken or not active or exiting then return end

		local sideEffectsOk, sideEffectsFailure = xpcall(function()
			runStepSideEffects(step, previousStep)
		end, debug.traceback)
		if sideEffectsOk then
			tutorialTimeline(string.format("side effects success step=%s token=%d", step.id, currentStepToken))
		else
			tutorialTimeline(string.format("side effects failed step=%s token=%d", step.id, currentStepToken))
			warnStepFailure(step.id, "step side effects", sideEffectsFailure)
			forceStepUsable(step, currentStepToken)
		end
		if currentStepToken ~= stepToken or not active or exiting then return end

		tutorialTimeline(string.format("Spotlight.Show begin step=%s token=%d", step.id, currentStepToken))
		local showOk, showFailure = xpcall(function()
			local targetsForStep = currentStepTargets(step, currentStepToken)
			if Config.Debug.Tutorial == true and step.spot and type(step.spot.targets) == "table" then
				for _, tokenName in ipairs(step.spot.targets) do
					local resolved, targetPath, children = resolveTargetInfo(tokenName)
					print(string.format("%s: [Tutorial] audit step=%d target=%s path=%s resolved=%s", Config.Game.DisplayName, index, tokenName, targetPath, if resolved then "yes" else "no"))
					print(string.format("%s: [Tutorial] audit detail step=%d target=%s children=%s", Config.Game.DisplayName, index, tokenName, children))
				end
			end
			local spotOptions = if step.spot then table.clone(step.spot) else {
				Dim = 1,
				Block = false,
				Interactive = true,
				Ring = false,
				Pointer = false,
				Instant = true,
			}
			spotOptions.stepId = step.id
			spotOptions.stepToken = currentStepToken
			spotOptions.advance = step.advance
			spotOptions.onClipped = function(target: GuiObject) scrollIntoView(target) end
			spotOptions.targetPath = if step.id == "Pick" then "GuessTheRuleGui.MatchHUD.RoundScreen.GridPanel.Container" else table.concat((function()
				local paths = {}
				for _, targetName in ipairs(if step.spot then step.spot.targets else {}) do
					if type(targetName) == "string" then local _, path = resolveTargetInfo(targetName); table.insert(paths, path) end
				end
				return paths
			end)(), ", ")
			if step.id == "Pick" then
				spotOptions.marker = function() return RoundUI.GetGridCard(tutorialData.GuideCardId) end
			end
			spotOptions.coachRect = function()
				if not coachFrame or not coachFrame.Visible then return nil end
				return { X = coachFrame.AbsolutePosition.X, Y = coachFrame.AbsolutePosition.Y, W = coachFrame.AbsoluteSize.X, H = coachFrame.AbsoluteSize.Y }
			end

			TutorialSpotlight.Show(targetsForStep, spotOptions)
		end, debug.traceback)
		tutorialTimeline(string.format("Spotlight.Show end step=%s token=%d", step.id, currentStepToken))
		if not showOk then
			warnStepFailure(step.id, "Spotlight.Show", showFailure)
			forceStepUsable(step, currentStepToken)
		end

		if Config.Debug.Tutorial == true and step.id == "Welcome" then debugTutorial("Welcome visible") end
		task.delay(2, function()
			if currentStepToken ~= stepToken or not active or exiting then return end
			local current = currentStep
			if not current then return end
			local repaired = {}
			if coachFrame and not coachFrame.Visible then
				coachFrame.Visible = true
				table.insert(repaired, "coach")
			end
			if skipButton and not skipButton.Visible then
				skipButton.Visible = true
				table.insert(repaired, "skip")
			end
			if current.advance == "next" and nextButton then
				if not nextButton.Visible then nextButton.Visible = true; table.insert(repaired, "next-visible") end
				if not nextButton.Active then nextButton.Active = true; table.insert(repaired, "next-active") end
				local interactable = true
				pcall(function() interactable = nextButton.Interactable end)
				if not interactable then setInteractable(nextButton, true); table.insert(repaired, "next-interactable") end
			end
			if #repaired > 0 then
				local repairs = table.concat(repaired, ",")
				tutorialTimeline(string.format("watchdog restored step=%s controls=%s", current.id, repairs))
				warn(string.format("%s: [Tutorial] watchdog restored %s for step %s", Config.Game.DisplayName, repairs, current.id))
			end
		end)
	end, debug.traceback)
	transitionRunning = false
	if not success then
		warnStepFailure(step.id, "goToStep", failure)
		forceStepUsable(step, currentStepToken)
	end
end

advanceToEvent = function(eventName: string)
	if not active or exiting or not tutorialData then return end
	local eventStepIndex: number? = nil
	for index, step in ipairs(tutorialData.Coach.Steps) do
		if step.advance == "event" and step.event == eventName then eventStepIndex = index; break end
	end
	if not eventStepIndex then return end
	if coachIndex == eventStepIndex then goToStep(eventStepIndex + 1, stepToken) end
end

local function resolveStepIndexAfterNext(step: {[string]: any}): number?
	local index = getStepIndex(step.id)
	if not index then return nil end
	return index + 1
end

local function showConfirm(context: string)
	if not confirmFrame then return end
	confirmContext = context
	confirmStepToken = stepToken
	confirmFrame.Visible = true
	confirmFrame.Active = true
	setInteractable(confirmFrame, true)
	if uiAnimator and type(uiAnimator.Open) == "function" then uiAnimator.Open(confirmFrame) end
end

local function closePromptAtZero()
	if promptFrame then
		promptFrame.Active = false
		setInteractable(promptFrame, false)
		if uiAnimator and type(uiAnimator.Close) == "function" then uiAnimator.Close(promptFrame, false) else promptFrame.Visible = false end
	end
	if confirmFrame then
		confirmFrame.Active = false
		setInteractable(confirmFrame, false)
		if uiAnimator and type(uiAnimator.Close) == "function" then uiAnimator.Close(confirmFrame, false) else confirmFrame.Visible = false end
	end
	if coachFrame then coachFrame.Visible = false end
end

local function finishPromptCountdown(token: number)
	if token ~= flowToken or not active or exiting or not promptActive then return end
	promptActive = false
	promptEndsAt = nil
	if progressTween then progressTween:Cancel(); progressTween = nil end
	if progressFill and progressBaseSize then progressFill.Size = UDim2.new(0, 0, progressBaseSize.Y.Scale, progressBaseSize.Y.Offset) end
	currentState = "Starting"
	cancelScheduled()
	tutorialZeroClock = os.clock()
	debugTutorial("countdown zero")
	beginTutorialAtZero(token)
end

local function restoreFadeFrame()
	if not fadeFrame then return end
	fadeFrame.BackgroundTransparency = fadeBaseTransparency
	fadeFrame.Visible = false
	fadeFrame.Active = false
	setInteractable(fadeFrame, false)
end

local function destroyActiveArena()
	if activeArena then
		activeArena:Destroy()
		activeArena = nil
	end
	activeAvatar = nil
end

local function finishExit(token: number, toastText: string?, wasRealAbort: boolean)
	if token ~= flowToken then return end
	if matchEmitted and uiController and type(uiController.Emit) == "function" then
		uiController.Emit("MatchEnded", {})
	end
	matchEmitted = false
	if tutorialModeSet and uiController and type(uiController.SetTutorialMode) == "function" then uiController.SetTutorialMode(false) end
	tutorialModeSet = false
	if activeArena then destroyActiveArena() end
	clearPrepared()
	cancelPreparedCharacterConnection()
	if uiController and type(uiController.SetState) == "function" then uiController.SetState("Lobby", true) end
	if toastText and uiController and type(uiController.Toast) == "function" then uiController.Toast(toastText) end
	active = false
	promptActive = false
	exiting = false
	transitionRunning = false
	currentState = "Idle"
	confirmContext = nil
	confirmStepToken = nil
	currentStep = nil
	currentStepId = nil
	coachIndex = 0
	selectedCardId = nil
	selectedOptionId = nil
	tutorialResult = nil
	localParticipants = {}
	cardsById = {}
	activeOptionOrder = {}
	roundOptionsReady = false
	TutorialSpotlight.Hide(true)
	if coachFrame then
		coachFrame.Active = false
		setInteractable(coachFrame, false)
		coachFrame.Visible = false
		if Config.Tutorial.Coach.Movable == true then
			if savedCoachSize then coachFrame.Size = savedCoachSize end
			if savedCoachPosition then coachFrame.Position = savedCoachPosition end
			if savedCoachAnchor then coachFrame.AnchorPoint = savedCoachAnchor end
		end
	end
	if coachViewportConnection then coachViewportConnection:Disconnect(); coachViewportConnection = nil end
	restoreFadeFrame()
	cancelTweenList()
	if wasRealAbort then debugTutorial("real MatchStarted aborted tutorial") end
end

exitTutorial = function(reason: string, withFade: boolean, showToast: boolean)
	transitionRunning = false
	RoundUI.SetTutorialCardFilter(nil)
	RoundUI.SetTutorialOptionFilter(nil)
	roundStartEmitted = false
	if exiting then
		if reason == "destroyed" then
			flowToken += 1
			stepToken += 1
			preparationToken += 1
			cancelScheduled()
			cancelTweenList()
			TutorialSpotlight.Hide(true)
			finishExit(flowToken, nil, false)
		else
			TutorialSpotlight.Hide(true)
		end
		return
	end
	if not active and not prepared and not activeArena then
		TutorialSpotlight.Hide(true)
		return
	end
	exiting = true
	active = false
	promptActive = false
	currentState = "Exiting"
	flowToken += 1
	stepToken += 1
	preparationToken += 1
	local token = flowToken
	cancelScheduled()
	cancelTweenList()
	TutorialSpotlight.Hide(true)
	if focusSubscription and type(focusSubscription.Disconnect) == "function" then focusSubscription:Disconnect(); focusSubscription = nil end
	if promptFrame then promptFrame.Active = false; setInteractable(promptFrame, false) end
	if confirmFrame then confirmFrame.Active = false; setInteractable(confirmFrame, false) end
	if coachFrame then coachFrame.Active = false; setInteractable(coachFrame, false) end
	if skipButton then setButtonEnabled(skipButton, false) end
	if nextButton then setButtonEnabled(nextButton, false) end
	if uiController and type(uiController.SetTutorialMode) == "function" and tutorialModeSet then uiController.SetTutorialMode(false) end
	tutorialModeSet = false
	for _, frame in ipairs({ promptFrame, confirmFrame, coachFrame }) do
		if frame then
			if frame == coachFrame and Config.Tutorial.Coach.Movable ~= true then
				if uiAnimator and type(uiAnimator.Close) == "function" then uiAnimator.Close(frame, false) else frame.Visible = false end
			elseif uiAnimator and type(uiAnimator.Close) == "function" then uiAnimator.Close(frame, true)
			else frame.Visible = false end
		end
	end
	local toast: string? = nil
	if showToast then
		if reason == "skipped" then toast = Config.Tutorial.Text.Skipped
		elseif reason == "finished" then toast = "Step on a pad to play"
		elseif reason == "prepareFailed" then toast = "Tutorial could not start. Please try again."
		else toast = string.format("%s tutorial ended. Step on a pad to play", Config.Game.DisplayName) end
	end
	if withFade and fadeFrame and fadeFrame.Parent then
		fadeFrame.BackgroundTransparency = fadeBaseTransparency
		fadeFrame.Visible = true
		fadeFrame.Active = true
		setInteractable(fadeFrame, true)
		animateFade(0, token, function() finishExit(token, toast, reason == "realAbort") end)
	else
		finishExit(token, toast, reason == "realAbort")
	end
end

abortSilently = function()
	if active or prepared then exitTutorial("realAbort", false, false) end
end

local function onCancelPrompt()
	if not active or not promptActive or currentState ~= "Prompt" then return end
	currentState = "PromptConfirm"
	setButtonEnabled(cancelButton, false)
	if questionLabel then questionLabel.Text = Config.Tutorial.Text.ConfirmQuestion end
	if confirmBodyLabel then confirmBodyLabel.Text = Config.Tutorial.Text.ConfirmBody end
	showConfirm("Prompt")
end

local function onConfirmNo()
	if not active or not confirmContext then return end
	local context = confirmContext
	confirmContext = nil
	confirmStepToken = nil
	setFrameClosed(confirmFrame)
	if context == "Prompt" and currentState == "PromptConfirm" then
		currentState = "Prompt"
		setButtonEnabled(cancelButton, true)
	elseif context == "Tutorial" and currentState == "Running" and coachFrame then
		coachFrame.Visible = true
	end
end

local function onConfirmYes()
	if not active or not confirmContext then return end
	local context = confirmContext
	confirmContext = nil
	local tokenAtConfirm = confirmStepToken
	confirmStepToken = nil
	if context == "Prompt" and currentState ~= "PromptConfirm" then return end
	if context == "Tutorial" and (currentState ~= "Running" or tokenAtConfirm ~= stepToken) then return end
	if context == "Tutorial" then
		goToStep(if tutorialData then #tutorialData.Coach.Steps + 1 else coachIndex + 1, tokenAtConfirm, "skipped")
	else
		exitTutorial("skipped", false, true)
	end
end

local function onSkipTutorial(expectedToken: number?)
	tutorialTimeline(string.format("SKIP clicked step=%s token=%d", tostring(currentStepId), stepToken))
	if expectedToken ~= nil and expectedToken ~= stepToken then return end
	if transitionRunning or not active or exiting or currentState ~= "Running" then return end
	if confirmBodyLabel then confirmBodyLabel.Text = Config.Tutorial.Text.ConfirmBody end
	showConfirm("Tutorial")
end

local function prepareHighlightTargetEvent(state: string, cardId: string?)
	if not active or exiting then return end
	if currentStep and currentStep.id == "Review" and (state == "Returning" or state == "Browsing") then
		local pickIndex = getStepIndex("Pick")
		if pickIndex then goToStep(pickIndex, stepToken) end
		return
	end
	if state == "Focused" then
		local currentFocus = RoundUI.GetFocusCard()
		if not currentFocus then return end
		if cardId and currentFocus:GetAttribute("CardId") ~= cardId then return end
		if cardId then selectedCardId = cardId end
		advanceToEvent("CardFocused")
	elseif state == "Locking" then
		advanceToEvent("LockSent")
	end
end

local function payloadParticipants(): {{[string]: any}}
	local result = {}
	for _, participant in ipairs(localParticipants) do
		table.insert(result, {
			id = participant.Id,
			name = participant.Name,
			userId = if participant.Id == "T_YOU" then player.UserId else nil,
			isBot = participant.IsBot,
			score = participant.Score,
		})
	end
	return result
end

local function finishReadyStart(token: number)
	if token ~= flowToken or not active or exiting then return end
	local ready, failure = waitForPrepared(token)
	if not ready then
		warnOnce("prepare:late", tostring(failure))
		exitTutorial("prepareFailed", false, true)
		return
	end
	local record = prepared
	if not record or not record.Arena or not record.CameraCFrame then
		exitTutorial("prepareFailed", false, true)
		return
	end
	local arena = record.Arena :: Model
	arena.Parent = Workspace
	record.Used = true
	activeArena = arena
	activeAvatar = record.Avatar
	localParticipants = record.Participants
	cardsById = record.CardsById
	activeOptionOrder = record.Payloads.Options
	cancelPreparedCharacterConnection()
	prepared = nil
	if record.ReadySignal then record.ReadySignal:Destroy(); record.ReadySignal = nil end
	debugTutorial("arena parented")
	if uiController and type(uiController.SetTutorialMode) == "function" then
		uiController.SetTutorialMode(true, onTutorialSend, abortSilently)
		tutorialModeSet = true
	end
	if not uiController or type(uiController.Emit) ~= "function" then error("UIController.Emit is unavailable") end
	matchEmitted = true
	uiController.Emit("MatchStarted", {
		mode = "Bots",
		arenaName = "Tutorial",
		cameraCFrame = record.CameraCFrame,
		tutorialMode = true,
		totalRounds = 1,
		you = "T_YOU",
		participants = payloadParticipants(),
	})
	emitScoreUpdate()
	debugTutorial("MatchStarted emitted")
	local function welcome()
		if token ~= flowToken or not active or exiting then return end
		currentState = "Running"
		goToStep(1, stepToken)
	end
	animateFade(fadeBaseTransparency, token, function()
		if fadeFrame then
			fadeFrame.Visible = false
			fadeFrame.Active = false
			setInteractable(fadeFrame, false)
		end
		welcome()
	end)
end

runPreparedTutorial = function(token: number)
	if token ~= flowToken or not active or exiting then return end
	if not fadeFrame or not fadeFrame.Parent then
		exitTutorial("prepareFailed", false, true)
		return
	end
	debugTutorial("fade started")
	fadeFrame.Visible = true
	fadeFrame.BackgroundTransparency = fadeBaseTransparency
	fadeFrame.Active = true
	setInteractable(fadeFrame, true)
	animateFade(0, token, function()
		if token == flowToken and active and not exiting then finishReadyStart(token) end
	end)
end

beginTutorialAtZero = function(token: number)
	if token ~= flowToken or not active or exiting then return end
	task.spawn(runPreparedTutorial, token)
end

bindStepEventListener = function(activeStepToken: number?)
	if focusSubscription and type(focusSubscription.Disconnect) == "function" then focusSubscription:Disconnect() end
	focusSubscription = nil
	local subscribedToken = activeStepToken or stepToken
	if type(RoundUI.OnFocusChanged) == "function" then
		focusSubscription = RoundUI.OnFocusChanged(function(state: string, cardId: string?)
			if subscribedToken ~= stepToken or not active or exiting then return end
			prepareHighlightTargetEvent(state, cardId)
		end)
	end
end

local function renderPromptTickLater(endsAt: number, token: number)
	if token ~= flowToken or not active or not promptActive or promptEndsAt ~= endsAt then return end
	local remaining = math.max(0, endsAt - Workspace:GetServerTimeNow())
	if remaining <= 0 then return end
	local now = Workspace:GetServerTimeNow()
	local delaySeconds = math.max(0.025, math.min(remaining, math.floor(now) + 1 - now))
	schedule(delaySeconds, token, function()
		promptTick(endsAt, token)
	end)
end

promptTick = function(endsAt: number, token: number)
	if token ~= flowToken or not active or not promptActive or promptEndsAt ~= endsAt then return end
	local remaining = math.max(0, endsAt - Workspace:GetServerTimeNow())
	updatePromptSeconds(math.ceil(remaining))
	renderPromptTickLater(endsAt, token)
end

local function startPrompt()
	if not initialized or not enabledByGui or active or Config.Tutorial.Enabled ~= true then return end
	if player:GetAttribute("InMatch") == true then return end
	if uiController and type(uiController.GetState) == "function" and uiController.GetState() ~= "Lobby" then return end
	flowToken += 1
	local token = flowToken
	active = true
	promptActive = true
	exiting = false
	tutorialZeroClock = nil
	currentState = "Prompt"
	confirmContext = nil
	coachIndex = 0
	currentStep = nil
	currentStepId = nil
	selectedCardId = nil
	selectedOptionId = nil
	tutorialResult = nil
	setCountdownButtonText(cancelButton, Config.Tutorial.Text.Cancel)
	setCountdownButtonText(yesButton, Config.Tutorial.Text.Yes)
	setCountdownButtonText(noButton, Config.Tutorial.Text.No)
	if titleLabel then titleLabel.Text = string.gsub(Config.Tutorial.Text.JoinTitle, "{s}", tostring(Config.Tutorial.JoinCountdown)) end
	if subLabel then subLabel.Text = Config.Tutorial.Text.JoinSub end
	if questionLabel then questionLabel.Text = Config.Tutorial.Text.ConfirmQuestion end
	if confirmBodyLabel then confirmBodyLabel.Text = Config.Tutorial.Text.ConfirmBody end
	if progressTween then progressTween:Cancel(); progressTween = nil end
	if progressFill and progressBaseSize then progressFill.Size = progressBaseSize end
	setButtonEnabled(cancelButton, true)
	if skipButton and tutorialData then setCountdownButtonText(skipButton, tutorialData.Coach.Skip) end
	TutorialSpotlight.Hide(true)
	if uiController and type(uiController.SetTutorialMode) == "function" then
		uiController.SetTutorialMode(true, nil, abortSilently)
		tutorialModeSet = true
	end
	openPrompt()
	if bindStepEventListener then bindStepEventListener(stepToken) end
	local duration = math.max(0, Config.Tutorial.JoinCountdown)
	local endsAt = Workspace:GetServerTimeNow() + duration
	promptEndsAt = endsAt
	animateProgressCountdown(duration)
	beginPreparation()
	promptTick(endsAt, token)
	schedule(duration, token, function() finishPromptCountdown(token) end)
end

beginGrow = function(token: number)
	if token ~= flowToken or not active or exiting then return end
	TutorialSpotlight.Hide(true)
	if uiController and type(uiController.SetState) == "function" then uiController.SetState("Grow") end
	emitScoreUpdate()
	local arena = activeArena
	local pillars = arena and arena:FindFirstChild("Pillars")
	if not pillars or not pillars:IsA("Folder") then
		exitTutorial("error", true, true)
		return
	end
	local remaining = 0
	local completed = false
	local function finishGrowth()
		if completed or token ~= flowToken or not active or exiting then return end
		completed = true
	end
	for _, participant in ipairs(localParticipants) do
		local pillar = pillars:FindFirstChild("Pillar_" .. tostring(participant.PillarIndex))
		if pillar and pillar:IsA("BasePart") then
			local bottom = pillar.Position.Y - pillar.Size.Y * 0.5
			local height = math.clamp(Config.Pillars.BaseHeight + participant.Score * Config.Pillars.StudsPerPoint, Config.Pillars.BaseHeight, Config.Pillars.MaxHeight)
			local targetSize = Vector3.new(pillar.Size.X, height, pillar.Size.Z)
			local targetCFrame = CFrame.new(pillar.Position.X, bottom + height * 0.5, pillar.Position.Z) * pillar.CFrame.Rotation
			remaining += 1
			local tween = addTween(TweenService:Create(pillar, TweenInfo.new(Config.Pillars.GrowTime, Config.UI.Open.Style, Config.UI.Open.Direction), { Size = targetSize, CFrame = targetCFrame }))
			tween.Completed:Once(function(playbackState)
				if playbackState ~= Enum.PlaybackState.Completed then return end
				remaining -= 1
				if remaining <= 0 then finishGrowth() end
			end)
			tween:Play()
		end
	end
	if remaining == 0 then finishGrowth()
	else schedule(Config.Pillars.GrowTime + 0.15, token, finishGrowth) end
end

onNextActivated = function(expectedToken: number?)
	tutorialTimeline(string.format("NEXT clicked step=%s token=%d", tostring(currentStepId), stepToken))
	if transitionRunning or not active or exiting or not currentStep then return end
	local clickToken = expectedToken or stepToken
	if clickToken ~= stepToken then return end
	local step = currentStep
	if step.advance ~= "next" then return end
	local nextIndex = resolveStepIndexAfterNext(step)
	if nextIndex then goToStep(nextIndex, clickToken) end
end

onTutorialSend = function(name: string, payload: any)
	if not active or exiting or not tutorialData or not uiController then return end
	if name == "LockCard" then
		local cardId = if type(payload) == "table" then payload.cardId else nil
		if type(cardId) ~= "string" or not cardsById[cardId] then
			uiController.Emit("CardLockAck", { ok = false })
			return
		end
		selectedCardId = cardId
		uiController.Emit("CardLockAck", { ok = true, cardId = cardId })
		local card = cardsById[cardId]
		uiController.Emit("RuleOptions", {
			options = table.clone(activeOptionOrder),
			endsAt = Workspace:GetServerTimeNow() + Config.Tutorial.NoTimeout,
			lockedCard = table.clone(card),
		})
		advanceToEvent("LockSent")
	elseif name == "SubmitRule" then
		local optionId = if type(payload) == "table" then payload.optionId else nil
		local validOption = false
		for _, option in ipairs(tutorialData.Options) do
			if option.id == optionId then validOption = true; break end
		end
		if not validOption then
			uiController.Emit("RuleLockAck", { ok = false })
			return
		end
		selectedOptionId = optionId
		uiController.Emit("RuleLockAck", { ok = true, optionId = optionId })
		local results = resolveResults()
		if #results == 0 then
			exitTutorial("error", true, true)
			return
		end
		updateScores(results)
		tutorialResult = results[1]
		uiController.Emit("RoundReveal", {
			round = 1,
			isPractice = false,
			ruleText = tutorialData.RuleText,
			correctOptionId = tutorialData.CorrectOptionId,
			results = results,
			endsAt = Workspace:GetServerTimeNow() + Config.Tutorial.NoTimeout,
		})
		advanceToEvent("RuleSent")
	end
end

local function initializeReferences(screenGui: ScreenGui): boolean
	gui = screenGui
	promptFrame = if findChild(gui, "TutorialPrompt") and findChild(gui, "TutorialPrompt"):IsA("GuiObject") then findChild(gui, "TutorialPrompt") :: GuiObject else nil
	confirmFrame = if findChild(gui, "TutorialConfirm") and findChild(gui, "TutorialConfirm"):IsA("GuiObject") then findChild(gui, "TutorialConfirm") :: GuiObject else nil
	coachFrame = if findChild(gui, "TutorialCoach") and findChild(gui, "TutorialCoach"):IsA("GuiObject") then findChild(gui, "TutorialCoach") :: GuiObject else nil
	fadeFrame = if findChild(gui, "TutorialFade") and findChild(gui, "TutorialFade"):IsA("GuiObject") then findChild(gui, "TutorialFade") :: GuiObject else nil
	if not promptFrame then warnOnce("gui:TutorialPrompt", "GuessTheRuleGui.TutorialPrompt is missing; ScreenGui children: " .. childNames(gui)) end
	if not confirmFrame then warnOnce("gui:TutorialConfirm", "GuessTheRuleGui.TutorialConfirm is missing; ScreenGui children: " .. childNames(gui)) end
	if not coachFrame then warnOnce("gui:TutorialCoach", "GuessTheRuleGui.TutorialCoach is missing; ScreenGui children: " .. childNames(gui)) end
	if not fadeFrame then warnOnce("gui:TutorialFade", "GuessTheRuleGui.TutorialFade is missing; ScreenGui children: " .. childNames(gui)) end
	if not promptFrame or not confirmFrame or not coachFrame or not fadeFrame then return false end

	titleLabel = requireGui(promptFrame, "TitleLabel", "GuessTheRuleGui.TutorialPrompt.TitleLabel", "TextLabel") :: TextLabel?
	cancelButton = requireGui(promptFrame, "CancelButton", "GuessTheRuleGui.TutorialPrompt.CancelButton", "GuiButton") :: GuiButton?
	confirmPanel = requireGui(confirmFrame, "Panel", "GuessTheRuleGui.TutorialConfirm.Panel", "GuiObject") :: GuiObject?
	questionLabel = findText(confirmPanel, "QuestionLabel")
	confirmBodyLabel = findText(confirmPanel, "BodyLabel")
	yesButton = requireGui(confirmPanel, "YesButton", "GuessTheRuleGui.TutorialConfirm.Panel.YesButton", "GuiButton") :: GuiButton?
	noButton = requireGui(confirmPanel, "NoButton", "GuessTheRuleGui.TutorialConfirm.Panel.NoButton", "GuiButton") :: GuiButton?
	stepLabel = requireGui(coachFrame, "StepLabel", "GuessTheRuleGui.TutorialCoach.StepLabel", "TextLabel") :: TextLabel?
	coachBodyLabel = requireGui(coachFrame, "BodyLabel", "GuessTheRuleGui.TutorialCoach.BodyLabel", "TextLabel") :: TextLabel?
	nextButton = requireGui(coachFrame, "NextButton", "GuessTheRuleGui.TutorialCoach.NextButton", "GuiButton") :: GuiButton?
	skipButton = requireGui(coachFrame, "SkipButton", "GuessTheRuleGui.TutorialCoach.SkipButton", "GuiButton") :: GuiButton?
	if not titleLabel or not cancelButton or not yesButton or not noButton or not stepLabel or not coachBodyLabel or not nextButton or not skipButton then return false end

	subLabel = findText(promptFrame, "SubLabel")
	local progress = findChild(promptFrame, "ProgressFill")
	progressFill = if progress and progress:IsA("GuiObject") then progress else nil
	if progressFill then progressBaseSize = progressFill.Size end
	fadeBaseTransparency = fadeFrame.BackgroundTransparency
	savedCoachSize = coachFrame.Size
	savedCoachPosition = coachFrame.Position
	savedCoachAnchor = coachFrame.AnchorPoint
	if coachFrame.Parent ~= gui then coachFrame.Parent = gui end
	if gui.ZIndexBehavior ~= Enum.ZIndexBehavior.Sibling then
		warnOnce("gui:zindex", "GuessTheRuleGui.ZIndexBehavior should be Sibling for tutorial overlay ordering")
	end
	setRootZ(promptFrame, Config.Tutorial.ZIndex.Prompt)
	enforceCoachLayer()
	setRootZ(confirmFrame, Config.Tutorial.ZIndex.Confirm)
	setRootZ(fadeFrame, Config.Tutorial.ZIndex.Fade)
	TutorialSpotlight.Init(gui)
	for _, button in ipairs({ cancelButton, yesButton, noButton, nextButton, skipButton }) do
		if button and uiAnimator and type(uiAnimator.BindButton) == "function" then uiAnimator.BindButton(button) end
	end
	setFrameClosed(promptFrame)
	setFrameClosed(confirmFrame)
	if Config.Tutorial.Coach.Movable == true then setFrameClosed(coachFrame) else coachFrame.Visible = false end
	setVisible(fadeFrame, false)
	fadeFrame.Active = false
	setInteractable(fadeFrame, false)
	if confirmFrame then confirmFrame.Active = true end
	setCountdownButtonText(cancelButton, Config.Tutorial.Text.Cancel)
	setCountdownButtonText(yesButton, Config.Tutorial.Text.Yes)
	setCountdownButtonText(noButton, Config.Tutorial.Text.No)
	if skipButton and tutorialData then setCountdownButtonText(skipButton, tutorialData.Coach.Skip) end
	table.insert(connections, cancelButton.Activated:Connect(onCancelPrompt))
	table.insert(connections, yesButton.Activated:Connect(onConfirmYes))
	table.insert(connections, noButton.Activated:Connect(onConfirmNo))
	table.insert(connections, nextButton.Activated:Connect(function()
		local clickedToken = stepToken
		onNextActivated(clickedToken)
	end))
	table.insert(connections, skipButton.Activated:Connect(function()
		local clickedToken = stepToken
		onSkipTutorial(clickedToken)
	end))
	if coachFrame then
		coachViewportConnection = nil
	end
	return true
end

local function loadTutorialData(): boolean
	local module = controllerFolder:FindFirstChild("TutorialData")
	if not module or not module:IsA("ModuleScript") then
		warnOnce("data:missing", "TutorialData ModuleScript is missing; Controllers children: " .. childNames(controllerFolder))
		return false
	end
	local ok, result = pcall(require, module)
	if not ok or type(result) ~= "table" or type(result.Coach) ~= "table" or type(result.Coach.Steps) ~= "table" then
		warnOnce("data:load", "TutorialData could not be loaded: " .. tostring(result))
		return false
	end
	tutorialData = result
	activeOptionOrder = result.Options
	if type(RoundUI.SetTutorialTargetIds) == "function" then RoundUI.SetTutorialTargetIds(result.GuideCardId, result.GuideOptionId) end
	return true
end

function TutorialController.SetDependencies(controller: any, animator: any, sounds: any)
	uiController = controller
	uiAnimator = animator
	soundController = sounds
end

function TutorialController.Init(screenGui: ScreenGui)
	TutorialController.Destroy()
	gui = screenGui
	initialized = true
	started = false
	enabledByGui = loadTutorialData()
	if not enabledByGui then return end
	if not initializeReferences(screenGui) then enabledByGui = false; return end
	if bindStepEventListener then bindStepEventListener(stepToken) end
	local currentUi = uiController
	if currentUi and type(currentUi.SetTutorialMode) == "function" then currentUi.SetTutorialMode(false) end
	for _, remoteName in ipairs({ "MatchStarted", "PadStatus", "BotSetup" }) do
		if currentUi and type(currentUi.Listen) == "function" then
			local subscription = currentUi.Listen(remoteName, function(payload: any, isReal: boolean)
				if not isReal or not active then return end
				if remoteName == "MatchStarted" then abortSilently()
				elseif remoteName == "PadStatus" and type(payload) == "table" and payload.state ~= "Hidden" then abortSilently()
				elseif remoteName == "BotSetup" and type(payload) == "table" and payload.show == true then abortSilently() end
			end, { TutorialSafety = true })
			if subscription then table.insert(subscriptions, subscription) end
		end
	end
	table.insert(connections, screenGui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if not screenGui.Enabled and (active or prepared) then exitTutorial("disabled", false, false) end
	end))
	table.insert(connections, script.Destroying:Connect(function() TutorialController.Destroy() end))
end

function TutorialController.Start()
	if started then return end
	debugTutorial("coach placement mode: " .. (if Config.Tutorial.Coach.Movable == true then "movable" else "studio-position"))
	started = true
	if not initialized or not enabledByGui or Config.Tutorial.Enabled ~= true then return end
	local generation = flowToken
	task.spawn(function()
		if not game:IsLoaded() then game.Loaded:Wait() end
		if generation ~= flowToken or not initialized then return end
		task.delay(math.max(0, Config.Tutorial.StartDelay), function()
			if generation == flowToken and initialized and not active then startPrompt() end
		end)
	end)
end

function TutorialController.IsRunning(): boolean
	return active and currentState == "Running" and not exiting
end

function TutorialController.Destroy()
	if active or prepared or exiting then
		exitTutorial("destroyed", false, false)
	else
		TutorialSpotlight.Hide(true)
		clearPrepared()
	end
	started = false
	initialized = false
	for _, connection in ipairs(connections) do connection:Disconnect() end
	table.clear(connections)
	for _, subscription in ipairs(subscriptions) do
		if subscription and type(subscription.Disconnect) == "function" then subscription:Disconnect() end
	end
	table.clear(subscriptions)
	if focusSubscription and type(focusSubscription.Disconnect) == "function" then focusSubscription:Disconnect(); focusSubscription = nil end
	if coachViewportConnection then coachViewportConnection:Disconnect(); coachViewportConnection = nil end
	cancelScheduled()
	cancelTweenList()
	TutorialSpotlight.Destroy()
	gui = nil
end

return TutorialController
```

TutorialData | ModuleScript | StarterPlayerScripts/Controllers/TutorialData.lua
```lua
local ruleText = "Has wheels"
local options = {
	{ id = "t_opt1", text = "Has wheels" },
	{ id = "t_opt2", text = "Is edible" },
	{ id = "t_opt3", text = "Can fly" },
	{ id = "t_opt4", text = "Lives in water" },
}

local correctOptionId = "t_opt1"
local optionRng = Random.new()
for index = #options, 2, -1 do
	local swapIndex = optionRng:NextInteger(1, index)
	options[index], options[swapIndex] = options[swapIndex], options[index]
end

local guideOptionId: string? = nil
for _, option in ipairs(options) do
	if option.id == correctOptionId and option.text == ruleText then
		guideOptionId = option.id
		break
	end
end

local TutorialData = {
	RuleId = "tutorial_wheels",
	RuleText = ruleText,
	Green = {
		{ id = "t_green_car", name = "Car", icon = "🚗" },
		{ id = "t_green_bicycle", name = "Bicycle", icon = "🚲" },
		{ id = "t_green_skateboard", name = "Skateboard", icon = "🛹" },
		{ id = "t_green_bus", name = "Bus", icon = "🚌" },
	},
	Red = {
		{ id = "t_red_banana", name = "Banana", icon = "🍌" },
		{ id = "t_red_pizza", name = "Pizza", icon = "🍕" },
		{ id = "t_red_tree", name = "Tree", icon = "🌳" },
	},
	Grid = {
		{ id = "t_truck", name = "Truck", icon = "🚚" },
		{ id = "t_taxi", name = "Taxi", icon = "🚕" },
		{ id = "t_police_car", name = "Police Car", icon = "🚓" },
		{ id = "t_motorcycle", name = "Motorcycle", icon = "🏍️" },
		{ id = "t_scooter", name = "Scooter", icon = "🛵" },
		{ id = "t_tractor", name = "Tractor", icon = "🚜" },
		{ id = "t_ambulance", name = "Ambulance", icon = "🚑" },
		{ id = "t_fire_engine", name = "Fire Engine", icon = "🚒" },
		{ id = "t_race_car", name = "Race Car", icon = "🏎️" },
		{ id = "t_wheelchair", name = "Wheelchair", icon = "♿" },
		{ id = "t_roller_skate", name = "Roller Skate", icon = "🛼" },
		{ id = "t_apple", name = "Apple", icon = "🍎" },
		{ id = "t_book", name = "Book", icon = "📘" },
		{ id = "t_cloud", name = "Cloud", icon = "☁️" },
		{ id = "t_cup", name = "Cup", icon = "🥤" },
		{ id = "t_drum", name = "Drum", icon = "🥁" },
		{ id = "t_envelope", name = "Envelope", icon = "✉️" },
		{ id = "t_flower", name = "Flower", icon = "🌷" },
		{ id = "t_guitar", name = "Guitar", icon = "🎸" },
		{ id = "t_hat", name = "Hat", icon = "🎩" },
		{ id = "t_ice_cream", name = "Ice Cream", icon = "🍦" },
		{ id = "t_jar", name = "Jar", icon = "🫙" },
		{ id = "t_key", name = "Key", icon = "🔑" },
		{ id = "t_lamp", name = "Lamp", icon = "💡" },
		{ id = "t_moon", name = "Moon", icon = "🌙" },
		{ id = "t_notebook", name = "Notebook", icon = "📓" },
		{ id = "t_orange", name = "Orange", icon = "🍊" },
		{ id = "t_pillow", name = "Pillow", icon = "🛏️" },
		{ id = "t_quilt", name = "Quilt", icon = "🧶" },
		{ id = "t_rainbow", name = "Rainbow", icon = "🌈" },
	},
	Options = options,
	CorrectOptionId = correctOptionId,
	GuideCardId = "t_truck",
	GuideOptionId = guideOptionId,
	RarityByCardId = {
		t_truck = "COMMON",
		t_taxi = "COMMON",
		t_police_car = "COMMON",
		t_motorcycle = "COMMON",
		t_scooter = "UNCOMMON",
		t_tractor = "UNCOMMON",
		t_ambulance = "UNCOMMON",
		t_fire_engine = "RARE",
		t_race_car = "RARE",
		t_wheelchair = "RARE",
		t_roller_skate = "LEGENDARY",
	},
	BotResults = {
		{ id = "T_B1", gridCardId = "t_truck", valid = true, rarity = "COMMON", ruleCorrect = true },
		{ id = "T_B2", gridCardId = "t_book", valid = false, rarity = "NONE", ruleCorrect = true },
		{ id = "T_B3", gridCardId = "t_wheelchair", valid = true, rarity = "RARE", ruleCorrect = false },
		{ id = "T_B4", gridCardId = "t_scooter", valid = true, rarity = "UNCOMMON", ruleCorrect = true },
	},
	Coach = {
		Next = "NEXT",
		Finish = "FINISH",
		Skip = "SKIP TUTORIAL",
		Steps = {
			{
				id = "Welcome",
				text = "Welcome to {game}! We will play a private practice round and uncover a hidden rule. It takes about a minute.",
				spot = { targets = {}, dim = true, block = false, interactive = true },
				advance = "next",
				buttonText = "LET'S GO",
			},
			{
				id = "Green",
				text = "These GREEN cards all <b>FOLLOW</b> the secret rule.",
				spot = { targets = { "GreenPanel" }, dim = true, block = false, interactive = false },
				advance = "next",
			},
			{
				id = "Red",
				text = "These RED cards do <b>NOT</b> follow the secret rule.",
				spot = { targets = { "RedPanel" }, dim = true, block = false, interactive = false },
				advance = "next",
			},
			{
				id = "Pattern",
				text = "Find what the green cards share that the red ones don't: Car, Bicycle, Skateboard and Bus all have <b>wheels</b>. Banana, Pizza and Tree don't. So the secret rule is probably about wheels.",
				spot = { targets = { "ExamplesPanel" }, dim = true, block = false, interactive = false },
				advance = "next",
			},
			{
				id = "Pick",
				text = "Now pick a grid card that follows the same rule. The <b>Truck</b> has wheels just like the green cards, so it fits. Tap it!",
				spot = { targets = { "@GuideCard" }, dim = true, block = true, interactive = true },
				advance = "event",
				event = "CardFocused",
			},
			{
				id = "Review",
				text = "You can pick another card with RETURN, or press NEXT to keep this one. Once you press LOCK IN, there is no way back.",
				spot = { targets = { "ReturnButton" }, dim = true, block = false, interactive = true },
				advance = "next",
			},
			{
				id = "Lock",
				text = "Happy with it? Press <b>LOCK IN</b> to commit your card.",
				spot = { targets = { "LockInButton" }, dim = true, block = true, interactive = true },
				advance = "event",
				event = "LockSent",
			},
			{
				id = "Rule",
				text = "Now choose the rule. Every green card has wheels, so the answer is <b>Has wheels</b>.",
				spot = { targets = { "@GuideOption" }, dim = true, block = true, interactive = true },
				advance = "event",
				event = "RuleSent",
			},
			{
				id = "Reveal",
				text = "Your card was {validResult} ({rarity}); your rule choice was {ruleResult}.",
				spot = { targets = { "BadgeRow" }, dim = true, block = false, interactive = false },
				advance = "next",
			},
			{
				id = "Points",
				text = "Points: {valid} for a correct card, COMMON +0 / UNCOMMON +{uncommon} / RARE +{rare} / LEGENDARY +{legendary}, and +{rule} for the right rule.",
				spot = { targets = { "PointsLabel" }, dim = true, block = false, interactive = false },
				advance = "next",
			},
			{
				id = "Grow",
				text = "A taller pillar means more points. Watch the standings grow!",
				advance = "next",
			},
			{
				id = "Finish",
				text = "Play with friends on a PvP pad, or practice solo on a Bot pad.",
				advance = "next",
				buttonText = "FINISH",
			},
		},
	},
}

return TutorialData
```

TutorialSpotlight | ModuleScript | StarterPlayerScripts/Controllers/TutorialSpotlight.lua
```lua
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
local showing = false
local token = 0
local pointerClock = 0
local pointerBase = Vector2.zero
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
		Advance = source.advance or source.Advance,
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
		frame.Active = false
		setInteractable(frame, false)
	end
	if ring then ring.Visible = false end
	if pointer then pointer.Visible = false; pointer.TextTransparency = 0 end
	if holeSink then holeSink.Visible = false; holeSink.Active = false; setInteractable(holeSink, false) end
	currentHole = nil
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
	clippedCallback = if opts and type(opts.onClipped) == "function" then opts.onClipped else nil
	lastClipCallbackAt = 0
	stepName = if opts and type(opts.stepId) == "string" then opts.stepId else "?"
	stepRunToken = tostring(if opts and opts.stepToken ~= nil then opts.stepToken else token)
	failedPath = if opts and type(opts.targetPath) == "string" then opts.targetPath else "<unresolved>"
	timeoutWarned = false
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
		frame.Active = false
		frame.Visible = true
		setInteractable(frame, false)
	end
	arrangeDim(nil)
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
	markerTarget = nil
	coachRectProvider = nil
	clippedCallback = nil
end

return TutorialSpotlight
```

PER-SCRIPT SUMMARY

- Config: adds Tutorial.LockRuleToGuide and disables the tutorial ring/pointer adornments to keep them out of target hit-testing.
- ClientMain: prevents UIAnimator AutoBind from binding the dedicated ReturnButton and initializes it active.
- RoundUI: Return focus handling, diagnostic logging and recovery; target lookup, option filtering, rule-option scrolling, and guide IDs.
- TutorialController: screen-aware target resolution/auditing, corrected Green/Red panel paths, clipping and scroll recovery, event-only NEXT policy, Review Return-to-Pick route, and a linear TweenService-driven countdown progress fill.
- TutorialData: keeps the guide answer tied to the rule text and updates Review guidance/spotlight.
- TutorialSpotlight: does not block when target resolution is unresolved; scrolls clipped targets and safely unblocks on render/show failures.

NEW CONFIG KEY

Tutorial.LockRuleToGuide = true

EXPECTED HEALTHY DEBUG LINES

The coordinates and full runtime instance names vary by viewport/player, so those fields are runtime values; these are the exact line formats emitted when healthy:

Guess The Rule: [Tutorial] step=Green target=GreenPanel resolved=yes reason=none fullName=<live GreenPanel full name> rect=(<x>,<y>,<w>,<h>) dim=true ring=false pointer=false
Guess The Rule: [Tutorial] step=Review target=ReturnButton resolved=yes reason=none fullName=<live ReturnButton full name> rect=(<x>,<y>,<w>,<h>) dim=true ring=false pointer=false
Guess The Rule: [Return] clicked, state=Focused, handled=true, reason=handled, topmost=<ReturnButton or descendant full name>
Guess The Rule: [CardFocus] ReturnButton handled state=Focused result=Returning
Guess The Rule: [Tutorial] step=Rule target=@GuideOption resolved=yes reason=none fullName=<live guide option full name> rect=(<x>,<y>,<w>,<h>) dim=true ring=false pointer=false
Guess The Rule: [Tutorial] Rule guide id=t_opt1 text=Has wheels RuleText=Has wheels matches=true
