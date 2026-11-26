# Changelog

## Unreleased

### Added (M0, component 1: simulation kernel)
- Pure-GDScript deterministic simulation kernel: `SimKernel`, `WorldGrid`, `RobotState`, `Heading`, `SimCommand`, `SimOutcome`, `ActionRecord`, `DiffDrive`, `SimConst`.
- `SimDriver`: the single scene-tree adapter (fixed-step ticking, 1x/2x speed, pause on background, never auto-resumes).
- M0 spike scene (`scenes/spike/m0_spike.tscn`), placeholder drawing only.
- Mission 4 reference map and program (`data/missions/w1_m4_repeat_the_steps.json`), verbatim from the PRD.
- 171+ GUT tests including an independent oracle, exhaustive checks of every program up to length 6, and seeded random stress runs.
- Headless test script (`tools/run_tests.sh`) and an unverified CI workflow draft.

### Fixed during development
- `SimKernel.pause()` succeeded on a kernel that had never been set up; now refused. (Found by `test_methods_before_setup_are_safe_no_ops`.)
