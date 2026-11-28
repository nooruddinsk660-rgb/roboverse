# Milestone report: M1, component 3 (block editor model)

Date: 2026-11-27. Labels follow the PRD: Implemented / Tested / Verified on device / Not yet verified / Known limitation.

## Files

Created, production (670 lines): `scripts/programming/{program_editor,edit_result,insertion_slot,palette_entry}.gd`.
Created, tests (2,084 lines): `tests/unit/test_program_editor_{basics,moves,history}.gd`, `tests/simulation/test_program_editor_model_check.gd`, `tests/missions/test_editor_missions.gd`, `tests/support/{editor_fixtures,editor_oracle}.gd`.
Modified: `tools/mutation_check.py` (16 editor mutants added), `docs/{PROGRAMMING_LANGUAGE,DECISION_LOG,CHANGELOG,TESTING_STRATEGY}.md`, `README.md`.
No production code from earlier components was changed.

## Implemented and tested

| Capability (PRD section 8) | Status |
|---|---|
| Tap-to-add to an active destination (top level or a chosen Repeat) | Implemented, Tested |
| Add / move with explicit slots, reorder, into and out of Repeat, within Repeat | Implemented, Tested (index semantics pinned by a table; `can_*` agree with the real operations over 168 combinations) |
| Remove (Repeat removes its children), Delete selected, Clear | Implemented, Tested |
| Repeat count 2 to 9, stepper that refuses at the ends | Implemented, Tested (mission-narrowed ranges too) |
| Undo / redo of add, remove, reorder, count change, move in/out, clear: exact restoration incl. ids, selection, destination | Implemented, Tested (every edit kind round-trips; 60-step chains both directions) |
| Bounded history (50), redo discarded by a new edit, refused and no-op edits leave no step | Implemented, Tested |
| Block limit and block counter (shared `all_nodes` rule), palette state with reasons, valid insertion slots for drag indicators | Implemented, Tested |
| Stable block ids, never reused in a session, survive reorder, delete, undo, redo, save and load | Implemented, Tested |
| Validated load / save through the parser; empty program loadable, other missions and over-limit programs refused | Implemented, Tested |
| Program is always valid or empty, whatever the operations | Implemented, Tested (property check below) |
| Programs built by taps run correctly: Mission 4 reference rebuilt by taps equals the reference and succeeds; Mission 1 flow; failures name block ids the editor knows | Implemented, Tested |

## Tests executed

`GODOT=... tools/run_tests.sh`, Godot 4.7.2 headless, GUT 9.7.1: **510 tests, 510 passed, 0 failed, 9,074 asserts, about 9 s**; the same on a fresh `git clone`. Previously 380; 130 added.

Verification methods:
- **Independent oracle.** `EditorOracle` re-implements every operation on plain nested Arrays and Dictionaries. 300 seeded random sequences of 60 operations (18,000 operations: valid and invalid adds, drags, moves, counts, deletes, clears, undo, redo, selection) over 5 rule sets (limit 8, limit 3, no Repeat, narrowed Repeat range, limit 64). After every operation the editor agreed with the oracle on the result (ok, changed, reason), the whole program, the selection and destination, and undo/redo availability. Zero disagreements. A guard test confirms the random corpus actually reached every refusal reason.
- **Invariants after every operation:** the validator reports nothing but "empty", the block count is within the limit, ids are unique, the selection and destination exist, and "runnable" equals "not empty".
- **Mutation check.** 16 editor-specific bugs injected one at a time (undo forgetting the selection, history bound too generous, redo kept after a new edit, limit off by one, same-list move not adjusted, a Repeat movable into a Repeat, deleted ids reused, load keeping history, `get_program` exposing internals, ...): **16 killed, 0 survived**. The 18 earlier mutants cover code that did not change and were not re-run this time.
- Thin spot noted: "palette ignores the destination" is caught by a single test. Worth another palette test when the UI exists.

Defects: the first compile of the editor failed on an operator-precedence mistake of mine (`==` against a cast), fixed immediately. The oracle and property checks found no product defects. Several test-authoring errors of mine (selection set inside the edit being undone, a wrong block id, an off-by-one in an expected id) were corrected without weakening assertions; the tests were right to fail, and the editor was right.

## Not yet verified

- Anything on a device or with a UI: there is no Programming Bench yet, so drag, long-press, animations, insertion indicators, pressed states and the 48 dp touch targets are all untested.
- Android export and the earlier open items (CI never run on GitHub, no on-device timing).
- Child-facing wording for each `EditResult.Reason`; the model deliberately holds none.

## Known limitations and open choices

- Single selection only (D26) and a newly added Repeat becomes the active destination (D27): both are interpretations of the PRD and flagged for your confirmation.
- Selection and destination changes are not undoable (D28).
- Id counter is session state, derived on load (D33).
- Not padded: 670 production lines for this component, 2,084 test lines.

## Next component

Either the **save system** (versioned `user://save.json`, atomic write, corruption recovery, migration, autosave of `last_programs` from this editor, stars and unlocks) or the **mission system** (loader and validator for all five missions, scoring, authored maps for missions 1, 2, 3, 5). Both are logic-only and unblock the UI; the mission system also needs your confirmation on map design.
