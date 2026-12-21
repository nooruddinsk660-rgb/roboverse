# Testing Strategy

Run everything: `GODOT=/path/to/godot tools/run_tests.sh` (headless, GUT 9.7.1, exit code 0 only when all pass).

## Layers

| Layer | Where | What it proves |
|---|---|---|
| Unit | `tests/unit/` | each class in isolation: headings, kinematics, grid parsing, program model, parser, rules, validator, interpreter |
| Kernel behaviour | `tests/simulation/test_kernel_*.gd` | motion, collisions, verdicts, cap, pause/resume, reset, bonus, signals, isolation |
| Pipeline integration | `tests/simulation/test_program_runner.gd`, `test_sim_driver.gd` | interpreter + kernel together: Run, Pause, Step, Reset, invalid programs never reach the kernel, lifecycle |
| Mission reference | `tests/missions/test_m4_reference_pipeline.gd` | the real mission file through the real pipeline, with the PRD's exact numbers, plus wrong-program variants |
| Model check | `test_kernel_model_check.gd`, `test_program_model_check.gd`, `test_program_editor_model_check.gd` | the production code agrees with `SimOracle`, an independent naive re-implementation, over exhaustive and seeded random corpora |
| Editor to runner | `tests/missions/test_editor_missions.gd` | programs built by taps, stepper, delete and undo run correctly; failures name block ids the editor knows |
| Mission data | `tests/unit/test_mission_*.gd`, `test_campaign_loading.gd`, `tests/missions/test_campaign_content.gd` | strict parsing, one rejection per validator rule, the PRD's numbers for every mission, Mission 4 pinned to the PRD text, solver-proved design properties, hand-derived wrong-program verdicts, child-facing text limits |
| Scoring model check | `test_mission_score_model_check.gd` | stars from the real pipeline equal an independent calculation over 1,440 random and near-solution programs |
| Feedback and hints | `test_run_facts.gd`, `test_hint_*.gd`, `test_run_feedback.gd`, `test_edit_and_star_feedback.gd` | the facts a run records, hint choice and levels, the pulse, failure sentences, refusal priority, star lines |
| Feedback model check | `tests/simulation/test_feedback_model_check.gd`, `tests/support/plain_replay.gd` | on 500 random runs the failing instruction number, loop pass, goal passes and message kind equal an independent plain replay; every suggested block is a true shortest-route step; a child who only follows level-2 hints solves Missions 1 to 3 from 360+ starting programs and builds exactly the shortest route from nothing |
| Child text | `tests/missions/test_feedback_content.gd` | every case has words; sentences, words and tone follow the language rules; no technical token reaches a child |
| 3D, game and sound | `test_mesh_kit.gd`, `test_yard_builder.gd`, `test_pip_model.gd`, `test_yard_view.gd`, `test_game_session.gd`, `test_game_screen.gd`, `test_sfx.gd` | face direction and winding, draw-call and triangle budgets, Pip's heading and wheel direction, the whole map in view on five screen shapes, the screen driven by button taps (build, run, win, bump, hint, pulse, lock while running), sounds as numbers |
| Picture self-check | `test_render_probe.gd`, `test_flat_yard_view.gd`, `test_device_info.gd`, region tests in `test_yard_view.gd` and `test_game_screen.gd` | a blank picture is told from a real one; the flat fallback follows the simulation; the camera fits the map inside any part of the screen |
| Looked at | `tools/screenshot.gd`, `tools/shot_yard.gd`, `tools/shot_play.gd`, `docs/screenshots/` | real rendered pictures of the screens (software GL, so no speed information) |
| Fuzz / hostile input | `test_program_parser.gd`, `test_program_model_check.gd` | 500 seeded mutated programs, 200,000-block lists, cyclic data: no crash, bounded time, invalid never runs |
| Mutation check | `tools/mutation_check.py` | the tests above fail when real bugs are injected (see below) |

## Principles

- Every important test asserts a specific expected value, not just "did not crash".
- Random tests use fixed seeds (the production code uses no randomness at all) and fixed bounds, so failures reproduce.
- Corpus guards stop vacuous runs: the model checks assert that every verdict, and a variety of rejection reasons, actually occurred.
- GUT fails a test on unexpected engine errors, so a script error inside production code surfaces as a failure (this caught a real bug, D25).
- Exactness is checked in 64-bit floats (`get_animation_x/y/theta`); `Vector3` is 32-bit.

## Mutation check

`tools/mutation_check.py` injects 155 known bugs (66 target hints, route finding, scoring facts and feedback; 24 target the 3D view, the game session, the screen and the sounds) (off-by-one repeat bound, cap at 501, ignored whitelist, duplicate ids accepted, kernel configured before validation, undo forgetting the selection, ids reused after delete, a Repeat movable into a Repeat, ...) one at a time into a throwaway copy and runs the full suite. A mutant counts as killed if any test fails, the run crashes, or it hangs. Always run it on a copy: it edits files in place.

## Not covered yet

UI interaction tests, layout tests at 16:9 / 20:9 / 4:3, on-device lifecycle (real backgrounding), performance on devices, and save/load. These need components that do not exist yet or real hardware.
