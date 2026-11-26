# Milestone report: M0, component 1 (simulation kernel)

Date: 2026-11-26. Status labels follow the PRD: Implemented / Tested / Verified on device / Not yet verified / Known limitation.

## Files

Created (production, 1,453 lines): `scripts/simulation/{sim_const,heading,sim_command,sim_outcome,robot_state,action_record,diff_drive,world_grid,sim_kernel,sim_driver}.gd`, `scenes/spike/m0_spike.{tscn,gd}`, `data/missions/w1_m4_repeat_the_steps.json`.
Created (tests, 2,368 lines): 9 test files under `tests/{unit,simulation,missions}`, plus `tests/support/{sim_test_helpers,sim_oracle}.gd`.
Created (project/docs): `project.godot`, `.gutconfig.json`, `.gitignore`, `README.md`, `tools/run_tests.sh`, `.github/workflows/ci.yml`, `docs/{SIMULATION_SPEC,DECISION_LOG,CHANGELOG}.md`, vendored `addons/gut` 9.7.1.
Modified: none (new repository).

## Implemented and tested

| Capability | Status |
|---|---|
| Differential-drive kinematics, 1 tile / exactly 90 degrees per command | Implemented, Tested (every heading; drift ~1e-15 recorded per command) |
| Grid parsing and validation (symbols, shape, duplicates, limits, BFS reachability) | Implemented, Tested |
| Forward, left, right on all four headings; 4x right / 4x left identity | Implemented, Tested |
| Collision: wall and all four map edges, 9-tick bump, last-safe-tile rule | Implemented, Tested |
| Verdicts: SUCCESS / BUMP / NOT_AT_GOAL / CAP_EXCEEDED / INVALID_PROGRAM | Implemented, Tested |
| 500-command cap (500 allowed, 501st fails) | Implemented, Tested |
| Pause / resume equal to an uninterrupted run; reset; chunked clocks (1x/2x/3x/7x identical) | Implemented, Tested |
| Bonus bolt collect-on-entry, once, tick-exact | Implemented, Tested |
| Per-command `ActionRecord` trace (Black Box foundation) | Implemented, Tested (Black Box UI/replay NOT built) |
| `SimDriver`: tick adaptation, speed, pause on background, no auto-resume | Implemented, Tested by calling `_notification` directly |
| Mission 4 reference: SUCCESS, (4,4), facing E, bolt at (2,2), 5 AST nodes, 16 primitives, 480 ticks | Implemented, Tested against the real JSON, and run in the real scene |

## Tests executed

Command: `tools/run_tests.sh` with Godot 4.7.2 headless, GUT 9.7.1. Run on the working tree and on a fresh `git clone`.
Result: 188 tests, 188 passed, 0 failed, 3,631 asserts, about 3 s. Exit code 0; confirmed exit code 1 when the kernel is deliberately broken.

Method highlights:
- `SimOracle` is an independent naive re-implementation of the discrete rules. The kernel was compared with it on all 8,744 programs of length 0 to 6 (4 headings x 1,093 programs x 2 mazes) and on 120 seeded random maps with programs up to 650 commands. Zero disagreements.
- Mutation check: three deliberate kernel bugs were injected. Two were caught (5 and 36 failing tests). The third (dropping the "not a bump" guard on bonus collection) was NOT caught because it is an equivalent mutant: after a bump Pip stands on a tile it already entered, and a bolt cannot share the start tile, so the guard cannot change behaviour. It is kept as defence in depth.
- Defects found by the tests and fixed: `pause()` succeeded on an unconfigured kernel. Two test-authoring errors (a wrong expected event index; a float32 comparison) were corrected without weakening the assertions.

## Not yet verified

- Android export: no export preset, SDK, export templates or keystore were available. No APK/AAB produced.
- Running on an Android device: not done. M0 acceptance item "runs on an actual Android device" is OPEN.
- The spike scene was executed headless (Mission 4 reference printed SUCCESS at (4,4) after 480 ticks, bolt collected) but its drawing was never rendered or looked at.
- `.github/workflows/ci.yml`: written, never run on GitHub.
- Performance on devices: not measured. Only headless test timing exists.

## Known limitations / scope notes

- No interpreter, program validator, editor, Repeat, undo/redo, missions 1/2/3/5, scoring, save system, garage, journal, parent area, art or audio yet. Those are later components.
- Missions 1, 2, 3 and 5 are not authored.
- Pip's Time Lab features (Prediction, Black Box UI, Ghost Trail, Motor Mirror) are not built; the kernel exposes what they need (records, wheel speeds, isolatable kernels).
- Line count: this component is about 1.4k production lines and 2.4k test lines. It was not padded (Addendum B1); each later component will be as large as its real logic requires.

## Next component

M1: program AST, validator, interpreter (Repeat expansion, events, 500 cap, pause/step), then the Mission 4 reference run through the real interpreter instead of the test-local expander.
