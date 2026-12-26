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
	CountdownPop = {
		Enabled = true,
		FromSeconds = 5,
		Scale = 1.5,
		GrowTime = 0.15,
		SettleTime = 0.25,
		GrowEasing = "Quad",
		SettleEasing = "Back",
		UrgentColor = true,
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
		Ring = true,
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
	Countdown = false,
	PillarFx = false,
	Round = false,
}

Config.Countdown = {
	FromSeconds = 5,
	GoOnZero = true,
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
	GrowEasing = "Quart", -- Easing style used by scored pillar growth.
	GrowDirection = "Out", -- Easing direction used by scored pillar growth.
	GrowMinFraction = 0.6, -- Minimum fraction of GrowTime for a positive gain.
	HighlightDuration = 2,
	WinnerColor = Color3.fromRGB(255, 215, 0),
	LeftNameTagColor = Color3.fromRGB(145, 145, 145),
}

Config.PillarFx = {
	Enabled = true,
	-- empty = Roblox default sparkle texture; digits-only or rbxassetid:// strings accepted.
	ParticleTexture = "",
	GrowDust = {
		Enabled = true,
		Rate = 40,
		Color = Color3.fromRGB(190, 180, 165),
		Size = 1.4,
		Lifetime = { 0.5, 1.0 },
		Speed = { 2, 5 },
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, 12, 0),
		Transparency = { 0.1, 1 },
		LightEmission = 0,
		EndSize = 0,
	},
	GrowSparks = {
		Enabled = true,
		Rate = 25,
		Color = Color3.fromRGB(255, 214, 64),
		Size = 0.5,
		Lifetime = { 0.4, 0.8 },
		Speed = { 5, 9 },
		SpreadAngle = Vector2.new(35, 35),
		Acceleration = Vector3.new(0, -10, 0),
		Transparency = { 0, 0.15 },
		LightEmission = 0.4,
		EndSize = 0,
		RotSpeed = { -90, 90 },
	},
	GrowSide = { -- Side-face dust emitter settings.
		Enabled = true, -- Enable dust on the four visible side faces while growing.
		Rate = 12, -- Particles emitted per side face per second.
		Color = Color3.fromRGB(190, 180, 165), -- Match the configured grow dust color.
		Size = 1.0, -- Starting size of each side dust particle.
		Lifetime = { 0.4, 0.8 }, -- Side dust particle lifetime range in seconds.
		Speed = { 1, 3 }, -- Side dust particle speed range.
		Acceleration = Vector3.new(0, 6, 0), -- Upward acceleration for side dust.
		Transparency = { 0.2, 1 }, -- Side dust fades out over its lifetime.
	},
	Bounce = {
		Enabled = true,
		Height = 1.2,
		Time = 0.5,
		RiseEasing = Enum.EasingStyle.Quad,
		SettleEasing = Enum.EasingStyle.Quad,
		SquashStretch = { -- Width multipliers for bounce squash and stretch.
			Enabled = true, -- Enable width changes during the three bounce phases.
			StretchWidth = 1.04, -- X/Z width multiplier while the pillar rises.
			SquashWidth = 0.96, -- X/Z width multiplier while the pillar settles.
		},
	},
	Landing = {
		Enabled = true,
		DustCount = 16,
		TopBurst = { -- Landing sparkle burst settings.
			Enabled = true, -- Emit a gold spark burst from the top face on landing.
			Count = 14, -- Number of landing sparks emitted from the top face.
		},
	},
	Crown = {
		Enabled = true,
		Anchor = "Head", -- Preferred crown attachment anchor.
		SizeStuds = 2.6, -- Crown is sized in studs when this value is greater than zero.
		HeadTopOffset = 0.05, -- Extra vertical offset above the head top.
		FallbackRootHeight = 2.7, -- Crown offset above HumanoidRootPart when Head is unavailable.
		FallbackAbovePillarTop = 5.6, -- Crown offset above the pillar top when no character anchor exists.
		AlwaysOnTop = true, -- Keep the leader crown visible through occlusion.
		PopOutTime = 0.15, -- Duration of the crown removal animation.
		Burst = { -- Crown creation sparkle settings.
			Enabled = true, -- Emit sparkle particles only when a crown is created.
			Count = 12, -- Number of gold sparkle particles in the creation burst.
		},
		Text = "👑",
		-- empty = emoji text crown.
		ImageId = "",
		Size = 48, -- Legacy pixel size, used only when SizeStuds is not greater than zero.
		ExtraOffset = 1.5,
		MaxDistance = 250,
		TextColor = Color3.fromRGB(255, 214, 64),
		TextStrokeColor = Color3.fromRGB(40, 30, 10),
		TextStrokeTransparency = 0.15,
		Font = Enum.Font.GothamBlack,
		PopTime = 0.25,
		PopEasing = Enum.EasingStyle.Back,
	},
	Confetti = {
		Enabled = true,
		Count = 70,
		Duration = 3,
		Rate = 0,
		Colors = {
			Color3.fromRGB(255, 214, 64),
			Color3.fromRGB(255, 95, 95),
			Color3.fromRGB(95, 200, 255),
			Color3.fromRGB(120, 230, 140),
			Color3.fromRGB(200, 130, 255),
		},
		Acceleration = Vector3.new(0, -45, 0),
		Drag = 3,
		Speed = { 12, 20 },
		Size = 0.45,
		SpreadAngle = Vector2.new(180, 180),
		Lifetime = { 1.5, 2.5 },
		Rotation = { 0, 360 },
		RotSpeed = { -180, 180 },
		Transparency = { 0, 0.1 },
		LightEmission = 0,
		EndSize = 0,
	},
	-- paste your own IDs; empty = silent
	Sounds = { -- Optional positional pillar effect sounds.
		RollOffMaxDistance = 120, -- Maximum positional range for pillar effect sounds.
		GrowLoop = {
			Id = "", -- Paste your own IDs; empty = silent.
			Volume = 0.5, -- Playback volume for the looping grow sound.
		},
		Land = {
			Id = "", -- Paste your own IDs; empty = silent.
			Volume = 0.8, -- Playback volume for the landing sound.
		},
		Crown = {
			Id = "", -- Paste your own IDs; empty = silent.
			Volume = 0.7, -- Playback volume for the crown creation sound.
		},
	},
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
	Count5 = { Id = "", Volume = 1, Speed = 1, SpeedJitter = 0, Cooldown = 0 },
	Count4 = { Id = "", Volume = 1, Speed = 1, SpeedJitter = 0, Cooldown = 0 },
	Count3 = { Id = "", Volume = 1, Speed = 1, SpeedJitter = 0, Cooldown = 0 },
	Count2 = { Id = "", Volume = 1, Speed = 1, SpeedJitter = 0, Cooldown = 0 },
	Count1 = { Id = "", Volume = 1, Speed = 1, SpeedJitter = 0, Cooldown = 0 },
	CountGo = { Id = "", Volume = 1, Speed = 1, SpeedJitter = 0, Cooldown = 0 },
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

Config.Music = {
	Enabled = true,
	Volume = 0.4,
	GapBetween = 0.5,
	LoadTimeout = 8,
	Debug = false,
	-- Tracks accept numeric IDs, digits-only strings, or full rbxassetid:// IDs.
	Tracks = {},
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
