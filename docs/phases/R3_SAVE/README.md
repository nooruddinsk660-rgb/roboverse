# R3: it remembers

Status: built and tested in the sandbox. **Not yet verified on a phone.**

Saved: best stars, one program per mission, last mission, sound, reduced motion, large text,
run speed. Not saved: undo history, hint attempts, a run in progress (Pip waits at the start).

| Part | File |
|---|---|
| What is remembered, and checking it | `scripts/save/save_data.gd` |
| Safe reading and writing | `scripts/save/save_store.gd` |
| When to save | `scripts/game/game_session.gd` |
| Settings and the grown-up gate | `scripts/ui/settings_panel.gd` |

Tests: `test_save_store.gd`, `test_persistence.gd`. Process kill: `tools/kill_check.gd`
(`build`, then `kill -9`, then `check`).

Limits: a power cut can still lose the newest write (the file is flushed, not fsynced; the spare
remains). Large text grows reading text, not the palette or control buttons. With large text and a
feedback message on a 1280-wide screen, only about one program block stays in view.

## Phone checklist (record the screen)

1. Finish mission 1, build a few blocks in mission 2.
2. Press Run and, while Pip moves, swipe the app away.
3. Open it: same mission, same blocks, stars kept, Pip at the start.
4. Change sound, motion, text size and speed; close and reopen: all kept.
5. Gear, Start over: a wrong number changes nothing; the right one asks again, then erases.
6. Undo, then Redo.
