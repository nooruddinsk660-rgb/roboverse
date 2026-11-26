# RoboVerse: Little Engineers

Children's (ages 8-12) robotics puzzle game for Android. Godot 4.x, GDScript, 2D, offline, no accounts, ads or analytics.
Working title; branding is not locked.

## Status

Milestone M0, component 1: the **deterministic simulation kernel** is implemented and tested.
Everything else (interpreter, editor UI, missions, garage, journal, save system, art, audio) is **not started**.
See `docs/reports/M0_SIMULATION_KERNEL.md` for exactly what is implemented, tested and verified, and what is not.

## Requirements (pinned)

| Tool | Version |
|---|---|
| Godot | 4.7.2 stable (standard build, not Mono) |
| GUT (test framework) | 9.7.1, vendored in `addons/gut` (MIT, see `addons/gut/LICENSE.md`) |

## Run

1. Open the folder in Godot 4.7.2 (Project Manager -> Import -> `project.godot`).
2. Press Play. The M0 spike scene runs Pip through the Mission 4 reference route. Tap/click the left half of the screen for the next demo, the right half to toggle 1x/2x speed.

## Test (headless)

```bash
GODOT=/path/to/Godot_v4.7.2-stable_linux.x86_64 tools/run_tests.sh
```

Exit code is 0 only if every test passes. Run a single file with `-gselect=test_sim_kernel`-style arguments appended.

## Layout

```
scripts/simulation/   pure-GDScript kernel (no scene-tree dependency) + SimDriver, the only scene-tree adapter
scenes/spike/         M0 debug scene (placeholder drawing, not product UI)
data/missions/        mission data (Mission 4 reference map, verbatim from the PRD)
tests/                unit/, simulation/, missions/, support/ (fixtures + independent oracle)
docs/                 SIMULATION_SPEC.md, DECISION_LOG.md, CHANGELOG.md, reports/
```

Android export is **not set up yet** (needs the Android SDK, export templates and a keystore; see the report).
