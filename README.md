# RoboVerse: Little Engineers

Children's (ages 8-12) robotics puzzle game for Android. Godot 4.x, GDScript, 2D, offline, no accounts, ads or analytics.
Working title; branding is not locked.

## Status

Implemented and tested: the **deterministic simulation kernel** (M0) and the **programming system core** (M1, component 2): program AST, parser, validator, interpreter and the runner that connects them to the kernel.
**Not started:** the block editor UI (tap-to-add, reorder, undo/redo), missions 1/2/3/5, garage, journal, save system, parent area, Pip's Time Lab features, art and audio.
See `docs/reports/` for exactly what is implemented, tested and verified, and what is not.

## Requirements (pinned)

| Tool | Version |
|---|---|
| Godot | 4.7.2 stable (standard build, not Mono) |
| GUT (test framework) | 9.7.1, vendored in `addons/gut` (MIT, see `addons/gut/LICENSE.md`) |

## Run

1. Open the folder in Godot 4.7.2 (Project Manager -> Import -> `project.godot`).
2. Press Play. The spike scene runs real programs (parser, validator, interpreter, kernel); the first demo is the Mission 4 reference program. Tap/click the left half of the screen for the next demo, the right half to toggle 1x/2x speed.

## Test (headless)

```bash
GODOT=/path/to/Godot_v4.7.2-stable_linux.x86_64 tools/run_tests.sh
```

Exit code is 0 only if every test passes. Run a single file with `-gselect=test_sim_kernel`-style arguments appended.

## Layout

```
scripts/simulation/   pure-GDScript kernel (no scene-tree dependency) + SimDriver, the only scene-tree adapter
scripts/programming/  program AST, parser, validator, rules, metrics, interpreter
scripts/core/         ProgramRunner (interpreter + kernel coordinator)
scenes/spike/         M0 debug scene (placeholder drawing, not product UI)
data/missions/        mission data (Mission 4 reference map, verbatim from the PRD)
tests/                unit/, simulation/, missions/, support/ (fixtures + independent oracle)
docs/                 SIMULATION_SPEC.md, PROGRAMMING_LANGUAGE.md, DECISION_LOG.md, CHANGELOG.md, reports/
```

Android export is **not set up yet** (needs the Android SDK, export templates and a keystore; see the report).
