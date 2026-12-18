- [x] Card focus works even when ExamplesPanel is absent; required/optional references resolved once in Init; missing items warn once with the parent's child list.
- [ ] Exactly one countdown owner per label; Skip Practice mid-reveal produces a clean Round 1 intro countdown.
- [ ] Labels always restore to their Base* design colors after any animation; nothing turns black.
- [ ] Focused card fits inside FocusLayer, is opaque, no ghost card, no scrollbar; Return always restores the full grid and destroys the clone; failsafe timers prevent stuck states.
- [ ] Grid cards hover/press (clones included); disabled during Intro/Focused/Locked.
- [ ] All client modules receive events via UIController.Listen and send via UIController.Send; no direct OnClientEvent/FireServer remains. Tutorial join prompt resolves to exactly one outcome (skip, start, or silent cancel); controls are always restored. ArenaService ignores Arena_0.

Tutorial runs fully client-side in a private clone of Arena_0; no remote traffic; exit is idempotent and leaves no instances, tweens, connections or frozen controls; two players can run it at the same time; real MatchStarted aborts it cleanly.

After Return every card is selectable and hoverable (also after spamming); one UIScale per card; hover disabled during Intro/Focused/Locked; every sound is read through SoundController and empty ids are silent.
