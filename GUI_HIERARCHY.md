# Guess The Rule — expected Studio GUI hierarchy

Place this under `StarterGui`. Names and instance classes are important; the controllers search by these names (usually recursively).

```text
StarterGui
└─ GuessTheRuleGui [ScreenGui]
   ├─ PadHUD [Frame]
   │  ├─ PadCountLabel [TextLabel]
   │  ├─ PadStatusLabel [TextLabel]
   │  ├─ LeavePadButton [TextButton]
   │  └─ CancelButton [TextButton, optional if this is your HUD cancel control]
   │
   ├─ BotSetup [Frame]
   │  ├─ BotCountLabel [TextLabel]
   │  ├─ BotSummaryLabel [TextLabel]
   │  ├─ BotCountMinus [TextButton]
   │  ├─ BotCountPlus [TextButton]
   │  ├─ StartButton [TextButton]
   │  └─ CancelButton [TextButton, if cancel is only shown in setup]
   │
   ├─ MatchHUD [Frame]
   │  ├─ MatchTitle [TextLabel, optional]
   │  ├─ TotalScoreLabel [TextLabel, optional]
   │  ├─ RoundScreen [Frame]
   │  │  ├─ RoundLabel [TextLabel]
   │  │  ├─ PhaseLabel [TextLabel]
   │  │  ├─ TimerLabel [TextLabel]
   │  │  ├─ PracticeBanner [TextLabel or Frame]
   │  │  ├─ PickStatusLabel [TextLabel]
   │  │  ├─ PickProgressLabel [TextLabel]
   │  │  ├─ SelectedCardName [TextLabel]
   │  │  ├─ ExamplesPanel [Frame]
   │  │  │  ├─ GreenPanel [Frame]
   │  │  │  └─ RedPanel [Frame]
   │  │  ├─ GridPanel [Frame]
   │  │  │  └─ Container [Frame or ScrollingFrame]
   │  │  │     └─ UIGridLayout [direct child; configure for 6 columns]
   │  │  ├─ FocusLayer [Frame; direct child; no UI layouts/UIPadding]
   │  │  │  ├─ FocusHint [TextLabel or Frame containing a TextLabel]
   │  │  │  └─ ReturnButton [TextButton/ImageButton]
   │  │  └─ LockInButton [TextButton]
   │  ├─ RulePanel [Frame]
   │  │  ├─ YourCardSlot [Frame]
   │  │  ├─ NoCardPointsNote [TextLabel]
   │  │  └─ RuleOptionsContainer [Frame or ScrollingFrame]
   │  │     └─ UIListLayout [optional]
   │  └─ ScoreList [Frame or ScrollingFrame]
   │     └─ UIGridLayout [direct child; SortOrder is set by code]
   │
   ├─ RevealScreen [Frame, inside MatchHUD is recommended]
   │  ├─ RevealTitle [TextLabel]
   │  ├─ RevealCardName [TextLabel]
   │  ├─ RevealCardIcon [TextLabel]
   │  ├─ RuleReveal [TextLabel]
   │  ├─ ValidBadge [TextLabel or Frame]
   │  ├─ RarityBadge [TextLabel or Frame]
   │  ├─ RuleBadge [TextLabel or Frame]
   │  ├─ PointsLabel [TextLabel]
   │  ├─ ResultsList [Frame or ScrollingFrame]
   │  │  └─ UIGridLayout [direct child; SortOrder is set by code]
   │  └─ SkipPracticeButton [TextButton]
   │
   ├─ PodiumScreen [Frame]
   │  ├─ PodiumTitle [TextLabel]
   │  ├─ PodiumCountdown [TextLabel]
   │  ├─ Place1 [Frame]
   │  │  ├─ RankLabel [TextLabel]
   │  │  ├─ NameLabel [TextLabel]
   │  │  └─ ScoreLabel [TextLabel]
   │  ├─ Place2 [Frame] (same three labels as Place1)
   │  ├─ Place3 [Frame] (same three labels as Place1)
   │  ├─ FullStandings [Frame or ScrollingFrame]
   │  │  └─ UIListLayout [optional]
   │  ├─ ConfettiContainer [Frame]
   │  ├─ PlayAgainButton [TextButton]
   │  ├─ LeaveButton [TextButton]
   │  └─ PlayAgainCaption [TextLabel]
   │
   └─ Templates [Folder]
      ├─ CardTemplate [TextButton or Frame; Visible=false]
      │  ├─ IconLabel [TextLabel]
      │  ├─ NameLabel [TextLabel]
      │  ├─ CardButton [TextButton, only if CardTemplate is a Frame]
      │  ├─ UIScale [optional; used for card entrance animation]
      │  └─ UIStroke [optional]
      ├─ RuleOptionTemplate [TextButton or Frame; Visible=false]
      ├─ ResultRowTemplate [Frame; Visible=false]
      │  ├─ NameLabel [TextLabel]
      │  ├─ CardLabel [TextLabel]
      │  ├─ ValidBadge [TextLabel or Frame]
      │  ├─ RarityBadge [TextLabel or Frame]
      │  ├─ RuleBadge [TextLabel or Frame]
      │  └─ PointsLabel [TextLabel]
      ├─ ScoreRowTemplate [Frame; Visible=false]
      │  ├─ RankLabel [TextLabel]
      │  ├─ NameLabel [TextLabel]
      │  └─ ScoreLabel [TextLabel]
      ├─ FullStandingRowTemplate [Frame; Visible=false]
      │  ├─ RankLabel [TextLabel]
      │  ├─ NameLabel [TextLabel]
      │  └─ ScoreLabel [TextLabel]
      └─ ConfettiParticleTemplate [Frame or ImageLabel; Visible=false]
```

## The current RoundUI warning

`RoundUI` now looks for these card-grid names: `CardGrid`, `CardGridFrame`, `CardsGrid`, `GridContainer`, `GridFrame`, `CardContainer`, `CardsContainer`, or `Grid`. If none match, it also searches inside `RoundScreen` for a `UIGridLayout` and uses that layout's parent as the card container, skipping layouts inside `GreenPanel` and `RedPanel`. The container must be a `Frame`, `ScrollingFrame`, or another `GuiObject`, and should have a `UIGridLayout` as a direct child. The code sets its maximum cells to six for the 30-card grid.

So a valid minimal path is:

```text
GuessTheRuleGui
└─ MatchHUD
   └─ RoundScreen
      └─ CardGrid [Frame or ScrollingFrame]
         └─ UIGridLayout
```

If your current GUI already has a different-named grid, keep it—the layout-based fallback should find it. If it still warns, paste the Explorer paths/types for `MatchHUD`, `RoundScreen`, the card container, and its `UIGridLayout` so the actual mismatch can be pinpointed.

## Asset approval warnings

The three IDs in the log (`149162327`, `161777997`, `161205001`) do not appear in the repository's scripts or content modules. Those warnings are coming from asset IDs stored in Studio instance properties (most likely an `Image`/`ImageId` or `SoundId` property). Roblox is rejecting them for this experience/requester. Replace those properties with assets owned by this experience/group or assets whose creator has granted this experience permission. The card content in the repository uses emoji text; it does not require image assets for card faces.
