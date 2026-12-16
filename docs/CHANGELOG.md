# Changelog

## Unreleased

### Handoff note
- Component 5 (hints and failure feedback) was implemented and tested, then lost in a sandbox reset before it was committed or delivered. It is NOT in this repository. `docs/COMPONENT_5_SPEC.md` preserves the complete design, behaviour, wording and test properties so it can be rebuilt.
- `docs/NEXT_CHAT_MASTER_PROMPT.md` is the master prompt for continuing in a new chat, including the decision to move to a 3D-rendered presentation (the deterministic simulation is unchanged).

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
