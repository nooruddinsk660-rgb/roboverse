# Milestone report: M1, component 2 (programming system core)

Date: 2026-11-26. Labels follow the PRD: Implemented / Tested / Verified on device / Not yet verified / Known limitation.

## Files

Created, production (1,373 lines): `scripts/programming/{program_schema,block_node,program,program_issue,validation_report,program_parser,program_rules,program_validator,program_metrics,primitive_request,program_interpreter}.gd`, `scripts/core/program_runner.gd`.
Modified, production: `scripts/simulation/sim_driver.gd` (now wraps the runner), `scripts/simulation/sim_kernel.gd` (`fail_invalid_program` replaced by `abort_run`), `scenes/spike/m0_spike.gd` (runs real programs).
Created, tests (2,712 lines this milestone): `tests/unit/test_program_{model,parser,rules,validator,interpreter}.gd`, `tests/simulation/test_program_{runner,model_check}.gd`, `tests/missions/test_m4_reference_pipeline.gd`, `tests/support/program_text.gd`; oracle extended; driver and kernel tests updated.
Created, docs/tools: `docs/PROGRAMMING_LANGUAGE.md`, `docs/TESTING_STRATEGY.md`, `tools/mutation_check.py`; decision log D14 to D25, changelog, README updated.
Removed: `tests/missions/test_m4_reference_on_kernel.gd` (superseded by the pipeline test, which uses no test-local expander).

## Implemented and tested

| Capability | Status |
|---|---|
| Typed AST with stable string block ids; documented JSON format | Implemented, Tested (lossless dict and JSON-text round trips) |
| Strict, bounded parser: per-type block shape, unknown keys rejected, 64-block and depth-2 limits | Implemented, Tested (incl. 200,000-block list rejected in under 1 s, self-referencing data) |
| Validator: version, mission identity, empty, ids, known/allowed blocks, Repeat 2 to 9, no nesting, containers, block limit, absolute bound, corrupt structure | Implemented, Tested (21 issue codes, all problems reported with block ids) |
| One `all_nodes` counting rule shared by validator, metrics, tests | Implemented, Tested |
| Per-mission rules built from mission data, hostile values rejected | Implemented, Tested |
| Interpreter: one primitive per step, Repeat expansion, loop counters, pause, reset, 500 cap, no recursion or `eval` | Implemented, Tested (exact event logs pinned) |
| Typed events: block_started / completed, command_requested, simulation_failed, program_finished, program_invalid | Implemented, Tested |
| Runner: Run, Pause, Resume, Step (one primitive then pause), Reset; invalid programs never reach the kernel | Implemented, Tested |
| `SimDriver` over the runner; speed independent; pauses on background, never auto-resumes | Implemented, Tested (notifications called directly) |
| Mission 4 reference through the whole pipeline (SUCCESS, (4,4), east, bolt, 5 nodes, 16 primitives, 480 ticks) and wrong variants | Implemented, Tested, and run in the real scene |

## Tests executed

`tools/run_tests.sh`, Godot 4.7.2 headless, GUT 9.7.1: **380 tests, 380 passed, 0 failed, 7,161 asserts, about 9 s** (single-core sandbox). Exit code 0. Previously 188 tests; 192 added.

Verification methods:
- **Oracle model check.** The pipeline was compared with `SimOracle` (independent AST expansion) over every program of up to 3 items (3,615 programs x 2 headings = 7,230 runs), 200 seeded random valid trees on random maps, and 150 trees checked for primitive counts and dispatch order. Zero disagreements.
- **Fuzz.** 500 seeded mutated or corrupted programs: none crashed, every invalid one was refused without touching the kernel, every still-valid one ran to a verdict within bounds and matched the oracle. Non-vacuity guards confirm parse-rejected, validator-rejected and still-valid mutants all occurred, with 8 or more distinct rejection reasons.
- **Mutation check.** 18 injected bugs (interpreter, validator, parser, runner, rules): 18 killed, 0 survived. One killed mutant (containers not counted) fails assertions and then hangs on the cyclic-tree test. Reproduce with `tools/mutation_check.py` on a throwaway copy.
- Process note: my first mutation run was invalid (an interrupted worker left a bug injected, so every result was contaminated). It was discarded and redone on a verified clean baseline.

Defects found by the tests and fixed:
1. Untrusted mission data such as `"yes" != false` raised a script error in GDScript; values are now type-checked before comparing (D25).
2. A Repeat block with no `body` key was accepted; the parser now enforces the per-type shape (D16). Found by the fuzz test disagreeing with the stricter oracle.
3. From earlier in this milestone: a fuzz-harness bug and test-authoring slips (not product defects).

## Not yet verified

- Android export, APK/AAB, and running on a device (M0 criterion still open).
- The spike scene's drawing has never been rendered or looked at; only its logic output was checked headless.
- `.github/workflows/ci.yml` still never run on GitHub.
- Performance on devices. The only timing is headless suite time.
- Lifecycle on a real phone (backgrounding, calls). Only simulated via `_notification`.

## Known limitations

- There is no block editor yet: no tap-to-add, reorder, Repeat selection, delete, clear, undo/redo, no id generator, no child-facing failure text. Programs can only come from data.
- Missions 1, 2, 3 and 5 are not authored; only Mission 4's data exists.
- Pip's Time Lab features are not built (the data they need exists: records, wheel speeds, isolatable runners).
- Empty program is rejected on purpose (D14); an empty Repeat body is allowed (D15).
- Not padded: 1.4k production lines for this component, 2.7k test lines.

## Next component

The block editor model, still logic-only before any UI: id generation, tap-to-add with an active insertion destination, add / remove / reorder / move into and out of Repeat, Repeat count stepper, delete, clear, snapshot-based undo/redo with a bounded history, block counter and limit feedback, all validated with the same `ProgramValidator` and `ProgramMetrics`.
