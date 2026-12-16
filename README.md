# RoboVerse: Little Engineers

Children's (ages 8-12) robotics puzzle game for Android. Godot 4.x, GDScript, 2D, offline, no accounts, ads or analytics.
Working title; branding is not locked.

## Status

Implemented and tested, all without UI: the **simulation kernel**, the **programming system** (AST, parser, validator, interpreter, runner), the **block editor model**, and the **mission system** (five missions with proved reference solutions, scoring, campaign and text).
**Not started:** all screens and UI, hints and failure feedback, save system and progression, garage, journal, parent area, Pip's Time Lab features, art and audio.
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
scripts/programming/  program AST, parser, validator, rules, metrics, interpreter, editor model
scripts/core/         ProgramRunner (interpreter + kernel coordinator)
scripts/mission/      mission data, validator, scoring, campaign, translations
scenes/spike/         M0 debug scene (placeholder drawing, not product UI)
data/missions/        the five missions (Mission 4 is the PRD baseline, verbatim)
data/campaign.json    worlds and mission order; data/translations/ child-facing text
tests/                unit/, simulation/, missions/, support/ (fixtures + independent oracle)
docs/                 NEXT_CHAT_MASTER_PROMPT.md (start here for the next phase), COMPONENT_5_SPEC.md (hints, to be rebuilt), SIMULATION_SPEC.md, PROGRAMMING_LANGUAGE.md, MISSION_AUTHORING_GUIDE.md, TESTING_STRATEGY.md, DECISION_LOG.md, CHANGELOG.md, reports/
```

Android export is **not set up yet** (needs the Android SDK, export templates and a keystore; see the report).
