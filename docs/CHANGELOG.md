# Changelog

## Free Yard (awaiting phone check)

- Draw your own yard, then code Pip through it. It is saved between launches.

## R6: Time Lab (awaiting phone check)

- Replay a run step by step with Pip's trail, wheel gauges and the block that ran.
- Guess where Pip will stop before pressing Run.

## R7: fifteen missions (awaiting phone check)

- Ten new missions with their own stories and Pip lines, in two new yards on the map.

## R5: Pip comes alive (awaiting phone check)

- Pip has a face, moods, chirps and lines; tap Pip to hear it answer.
- A story through World 1 and a finale after the last delivery.
- Fixed: large text plus a feedback message left only one program block in view.
- Fixed: leaving the mission screen could raise an error from a delayed layout update.

## R4: screens around the missions (awaiting phone check)

- Welcome, Home, Map with locks, mission briefs, Garage paints, Journal, Grown-ups area.
- Android Back button works on every screen.

## R3: saving (awaiting phone check)

- Stars, a program per mission, last mission and settings survive closing or killing the game.
- Damaged files fall back to a spare copy.
- Settings panel, large text, grown-up gated "Start over", Redo button.
- Fixed: speed 2x was silently dropped on a new mission while the button still showed it.

## R2: drag and drop and a new look (awaiting phone check)

- Drag blocks from the palette, reorder, move into and out of a Repeat, drag to a bin.
- Execution cursor and Repeat pass counter.
- Interlocking painted tiles with icons, wood-and-steel panels, Fredoka font.
- Yard: wooden rail, brass corners, rivets, soft contact shadows.

## Unreleased

### Added (M2, component 5: hints and failure feedback; logic only)
- `RouteFinder` (promoted from the test-only solver): shortest routes from any state, `next_command` for hints.
- `HintAdvisor`, `Hint`, `HintAction`, `HintTracker`: two-level hints (text nudge, then one highlighted action), the three-failed-runs pulse, hints that never cost stars.
- `RunFeedback`, `FeedbackMessage`, `EditFeedback`, `StarSummary`: what happened, which instruction did it, what to try; kind sentences for refused edits; the three star goals.
- `MissionPlay.score_run` is the single scoring path for live and headless runs; `MissionScore` records the failing block, last safe tile, loop pass and goal passes.
- `Program.display_number`, `Translations.format` and `Translations.placeholders_in`.
- 84 child-facing texts in `data/translations/en.json` (hints, feedback, edit refusals, star goals, block names).
- `docs/ROADMAP.md`, decisions D46 to D57, `docs/reports/M2_HINTS_AND_FEEDBACK.md`.
- 206 more tests and 66 more mutants (118 in total).

### Added (R1: it feels great, 2026-12-19)
- Dust, sparks, sparkles, confetti; Pip's lean, squash, antenna and blink; camera intro, shake and push-in; popping blocks and stars; generated music with ducking; quality tiers and a reduced-motion switch. Documentation in `docs/phases/R1_FEEL/`.
- 1,265 tests, 191 mutants. Not yet seen on the phone.

### Fixed (2026-12-19, after the owner's second recording)
- The 3D picture was blank on the Moto g45 while the controls and sound worked. The 3D now draws straight into the main window (no sub-window, no anti-aliasing, no sky), a self-check switches to a flat 2D picture if the 3D is blank, and an info button shows the phone's graphics state (`RenderProbe`, `FlatYardView`, `DeviceInfo`; decisions D66 to D69).
- 1,071 tests, 155 mutants (all killed). Not yet seen working on the phone: see `docs/reports/PHASE0_PICTURE_FIX.md`.

### Added (first playable 3D build)
- All five missions playable in 3D: wooden yard, steel walls, goal flag, spinning bolt, Pip with spinning wheels (`scripts/presentation/`).
- Game screen with palette, numbered program with Repeat, Run/Reset/Speed/Undo/Delete/Clear/Hint, kind feedback, mission-complete panel with stars (`scenes/game/`, `scripts/game/`).
- Generated sounds and a motor hum with a mute button (`scripts/audio/`).
- 154 more tests (1,020 in total), 24 more mutants (142 in total), screenshots in `docs/screenshots/`, decisions D60 to D65, `docs/reports/PHASE0_PLAYABLE_BUILD.md`.

### Changed
- Main scene is now the game screen (the build check screen stays in the project). Renderer is Compatibility on all platforms.

### Added (Phase 0: Android build)
- `.github/workflows/android-debug.yml` (builds a debug APK on GitHub), `tools/android/export_presets.cfg.template`, and a build check screen (`scenes/devcheck/`) as the main scene; 5 more tests (877 in total). Not yet run on GitHub or on a phone. See `docs/reports/PHASE0_ANDROID_BUILD.md`.

### Changed
- `tests/support/mission_solver.gd` moved to `scripts/mission/route_finder.gd` (`RouteFinder`); `tests/unit/test_mission_solver.gd` is now `test_route_finder.gd`.
- The long-word language test now checks text with placeholders filled in.

### Handoff note
- `docs/NEXT_CHAT_MASTER_PROMPT.md` is the master prompt for continuing in a new chat, including the decision to move to a 3D-rendered presentation (the deterministic simulation is unchanged). Its Phase 0 item "rebuild component 5" is now done.

### Added (M2, component 4: mission system)
- Mission data model and loader (`MissionDefinition`), mission validator that proves every reference solution through the real interpreter and simulation (`MissionValidator`, `MissionPlay`), and scoring with three independent star bits (`MissionScore`).
- `Campaign`: worlds, missions in order, strict all-or-nothing loading, navigation queries; `Translations` text table.
- Original maps and reference solutions for Missions 1, 2, 3 and 5 (Mission 4 unchanged); `data/campaign.json`; English text for all five missions and three worlds; Sensor Garden and Harbour Helpers as honest coming-soon worlds.
- `docs/MISSION_AUTHORING_GUIDE.md`; test-only `MissionSolver` (BFS) proving par optimality and that loops are required in Missions 4 and 5.
- 18 more mutants in `tools/mutation_check.py` (52 in total).

### Fixed
- `Campaign` raised a script error on non-boolean tutorial flags (found by a hostile-input test).

### Added (M1, component 3: block editor model)
- `ProgramEditor`: tap-to-add with an active destination, drag-add and move with explicit slots, delete, clear, Repeat count and stepper, single selection, bounded snapshot undo/redo, stable never-reused block ids, load/save through the validated parser.
- UI helper queries: palette state, valid insertion slots, block counter, `can_add` / `can_move` checks.
- `EditResult`, `InsertionSlot`, `PaletteEntry` value types.
- Independent `EditorOracle` and a 18,000-operation random model check; 16 more mutants in `tools/mutation_check.py` (34 total).

### Added (M1, component 2: programming system core)
- Program AST: `ProgramSchema`, `BlockNode`, `Program`, with stable string block ids and a documented JSON format.
- `ProgramParser` (strict, bounded, hostile-input safe), `ProgramValidator` (21 issue codes, all problems reported with block ids), `ProgramRules` (per-mission rules built from mission data), `ProgramMetrics` (the single `all_nodes` counting rule).
- `ProgramInterpreter`: iterative, no `eval`, typed events, loop counters, pause/reset, 500-command cap.
- `ProgramRunner`: connects interpreter and kernel; Run, Pause, Resume, Step, Reset; invalid programs never reach the kernel.
- `SimKernel.abort_run` (replaces `fail_invalid_program`).
- Mission 4 reference now runs through the real pipeline.
- Test support: `ProgramText` compact notation, AST expansion in the independent oracle.

### Changed
- `SimDriver` now wraps `ProgramRunner` (the M0 command-list replay is gone); the spike scene runs real programs.
- Parser enforces per-type block shape (found by fuzzing).

### Fixed
- Mixed-type comparison on untrusted mission data raised a script error (`ProgramRules`).

### Added (M0, component 1: simulation kernel)
- Pure-GDScript deterministic simulation kernel: `SimKernel`, `WorldGrid`, `RobotState`, `Heading`, `SimCommand`, `SimOutcome`, `ActionRecord`, `DiffDrive`, `SimConst`.
- `SimDriver`: the single scene-tree adapter (fixed-step ticking, 1x/2x speed, pause on background, never auto-resumes).
- M0 spike scene (`scenes/spike/m0_spike.tscn`), placeholder drawing only.
- Mission 4 reference map and program (`data/missions/w1_m4_repeat_the_steps.json`), verbatim from the PRD.
- 171+ GUT tests including an independent oracle, exhaustive checks of every program up to length 6, and seeded random stress runs.
- Headless test script (`tools/run_tests.sh`) and an unverified CI workflow draft.

### Fixed during development
- `SimKernel.pause()` succeeded on a kernel that had never been set up; now refused. (Found by `test_methods_before_setup_are_safe_no_ops`.)
