# Programming Language Specification (v1.0)

Source of truth for `scripts/programming/` and `scripts/core/program_runner.gd`. If code and this document disagree, one of them is a defect.

## 1. Blocks

| Block | Type id | Fields | Meaning |
|---|---|---|---|
| Move Forward | `forward` | `id`, `t` | one primitive: move one tile along the heading |
| Turn Left | `turn_left` | `id`, `t` | one primitive: rotate 90 degrees counter-clockwise |
| Turn Right | `turn_right` | `id`, `t` | one primitive: rotate 90 degrees clockwise |
| Repeat N | `repeat` | `id`, `t`, `n`, `body` | run `body` N times, N from 2 to 9 |

Nothing else exists in v1.0. Primitive ids are exactly the `SimCommand` ids.

## 2. Program format (JSON-compatible)

```json
{
  "schema_version": 1,
  "mission": "w1_m4_repeat_the_steps",
  "blocks": [
    { "id": "block_001", "t": "repeat", "n": 4, "body": [
      { "id": "block_002", "t": "forward" },
      { "id": "block_003", "t": "turn_right" },
      { "id": "block_004", "t": "forward" },
      { "id": "block_005", "t": "turn_left" }
    ]}
  ]
}
```

- A `repeat` always has both `n` and `body` (body may be empty). A primitive has neither key, not even as `0` or `[]`.
- Unknown keys anywhere are rejected (strict contract).
- JSON numbers arrive as floats; a number is accepted when it is a finite, whole value within +-1e9.
- **Block ids** are 1 to 64 characters of `A-Z a-z 0-9 _ -`, unique across the whole program, and are the permanent identity of a block. They are never array positions, so reordering, undo and redo keep them. Generating ids is the editor's job; it must never reuse an id within a session (including after delete/undo).

## 3. Limits

| Limit | Value | Where enforced |
|---|---|---|
| Repeat count | 2 to 9 (a mission may narrow it) | validator |
| Nesting depth | 2 (top level + one Repeat body). Nested Repeat is impossible. | parser and validator |
| Blocks per program, absolute | 64 | parser (stops reading), validator, metrics |
| Blocks per program, per mission | `max_blocks` (1 to 64) | validator |
| Primitive commands per run | 500 | interpreter, backstopped by the kernel |

## 4. Counting rule (`all_nodes`)

One definition, in `ProgramMetrics.count_blocks`: every primitive, every Repeat container and every child inside a Repeat counts as one. The editor, validator, scorer and tests must all call it. Mission 4's reference (`Repeat 4 [F, R, F, L]`) is 5 blocks and executes 16 primitives.

`ProgramMetrics.count_primitives` gives the executed count (Repeat unrolled), capped at 501.

## 5. Parsing and validation

`ProgramParser.parse(raw)` turns untrusted data into a typed `Program`, or a `ValidationReport`. Structure only: keys, types, shape per block type, bounded size and depth. It never evaluates anything, stops reading at 64 blocks, and never recurses beyond depth 2, so hostile input (200,000 blocks, self-referencing data) is rejected quickly.

`ProgramValidator.validate(program, rules)` checks, and reports all problems at once with block ids:

| Code | Meaning |
|---|---|
| `no_program`, `no_rules` | missing arguments |
| `not_an_object`, `missing_field`, `wrong_field_type`, `unknown_field` | structure (parser) |
| `unsupported_schema_version` | version is not 1 |
| `mission_mismatch` | program written for a different mission |
| `empty_program` | no blocks |
| `invalid_id`, `duplicate_id` | id format / uniqueness |
| `unknown_block_type`, `block_not_allowed` | not a block / not in this mission's list |
| `repeat_count_out_of_range` | N outside the mission's range |
| `nested_repeat`, `too_deep` | nesting |
| `invalid_container`, `unexpected_count` | body or `n` on a primitive |
| `too_many_blocks`, `tree_too_large` | mission limit / absolute limit |
| `structure_corrupt` | cycle, shared block object, empty slot (editor bugs) |

Codes are stable ids. Child-friendly wording belongs to the UI; `ProgramIssue.describe()` is technical and never shown in gameplay.

`ProgramRules.from_mission_dict` builds the per-mission rules (`id`, `allowed_blocks`, `max_blocks`, `block_count_policy`, optional `repeat {min, max, allow_nesting}`) and rejects bad mission data, including any attempt to enable nesting.

## 6. Interpreter

`ProgramInterpreter` is pure logic: it hands out `PrimitiveRequest`s and reports through signals. It never touches the robot.

- `load_program(program, rules)` validates every time and keeps a private deep copy. Invalid -> state `INVALID` and `program_invalid(report)`.
- `start()`, `step()`, `pause()`, `resume()`, `reset()`, `get_current_block_id()`, `is_finished()`.
- `step()` dispatches exactly one primitive. Repeat containers are entered and expanded internally. The next `step()` waits until `notify_command_completed()` or `report_failure()`.
- Execution is an explicit frame stack: no recursion, no `eval`, every loop bounded.

Signals (all carry the block id and the enclosing Repeat's id where relevant):

| Signal | When |
|---|---|
| `block_started(block_id, parent_block_id)` | a primitive is dispatched, or a Repeat is entered |
| `command_requested(command_type, block_id, parent_block_id)` | right after a primitive's `block_started` |
| `block_completed(block_id, parent_block_id)` | a primitive's command finished, or a Repeat's last iteration ended |
| `simulation_failed(outcome, block_id)` | BUMP, CAP_EXCEEDED or INVALID_PROGRAM; the block never completes |
| `program_finished()` | every block completed; exactly once, right after the last completion |
| `program_invalid(report)` | rejected at load, or found corrupt while running |

Loop counters: `get_active_repeat_id()`, `get_active_repeat_iteration()` (1-based), `get_active_repeat_total()`.

Event order for `Repeat 2 [F, R]` is pinned by `test_repeat_expansion_produces_the_exact_event_log`.

## 7. Runner and driver

`ProgramRunner` (pure, headless-capable) owns an interpreter and a kernel and connects them:
interpreter `step()` -> kernel `begin_command` / `tick` -> on completion `notify_command_completed()`, on bump `report_failure()`, on program end `kernel.conclude_program()`.

- `load_run(grid, heading, program, rules)`: validates first; an invalid program never reaches the kernel.
- `start()` (Run), `pause()`, `resume()`, `step()` (exactly one primitive, then pause; refused after a run ends until `reset()`), `reset()` (robot to start, program kept), `run_to_end(max_ticks)` (bounded, synchronous).
- `SimDriver` is the only scene-tree adapter: one tick per physics frame at 1x, two at 2x, pause on background, never auto-resume.

## 8. Editor model (`ProgramEditor`)

The logic of the Programming Bench, with no UI. The UI calls these methods and listens to three signals; it never edits the program itself (`get_program()` returns a copy).

**Guarantees**
- **Atomic edits.** A request is fully checked first. A refused request changes nothing and creates no undo step; so does an edit that changes nothing (dropping a block back where it is, setting the same count, clearing an empty program).
- **Always valid, or empty.** Every operation that would break a rule is refused with a stable `EditResult.Reason`; a property test (18,000 random operations) checks the program never leaves "valid for the mission, or empty".
- **Exact undo/redo.** Whole-program snapshots restore blocks, ids, counts, order, selection and destination. History is bounded (`HISTORY_LIMIT = 50`). Selection changes themselves are not history entries.
- **Stable ids.** `block_001`, `block_002`, ... from a counter that only goes up: an id is never reused in a session, even after delete, undo or redo. Moving or reordering never changes an id. After loading a program the counter continues above any `block_<digits>` id already present.

**Operations**

| Operation | Notes |
|---|---|
| `tap_add(type)` | appends to the **active destination** (top level, or the Repeat whose slot was selected) |
| `add_block(type, parent_id, index)` / `can_add(...)` | drag-add to an explicit slot; `can_*` never change anything |
| `remove_block(id)`, `delete_selected()` | removing a Repeat removes its children |
| `move_block(id, parent_id, index)` / `can_move(...)` | reorder, move into or out of a Repeat |
| `set_repeat_count(id, n)`, `change_repeat_count(id, +/-1)` | refused outside the mission's range (no clamping, so the UI can disable the stepper) |
| `clear()` | the UI asks for confirmation first; undoable |
| `undo()`, `redo()`, `can_undo()`, `can_redo()` | |
| `select_block`, `clear_selection`, `select_destination`, `select_top_level` | single selection |
| `load_program`, `load_from_dict` | an empty program may be loaded; anything the validator rejects is refused and the current program stays |

**Slot index.** `index` is a slot in the child list as it is *before* the move: `0` is the front, `n` (or `APPEND = -1`) the end, and slot `i` means "just before the block now at `i`". Dropping a block at slot `i` or `i+1` when it sits at index `i` is a valid no-op.

**Refusal order** (first failing rule wins): type not allowed, bad destination, bad index, limit reached, nested repeat. Move: unknown block, bad destination, nested repeat, bad index.

**UI helpers.** `get_palette()` (each allowed block and whether tapping it works now, with the reason if not), `get_valid_slots_for_add(type)` and `get_valid_slots_for_move(id)` (where to draw insertion indicators), `get_block_count()` / `get_block_limit()` / `is_at_limit()` (block counter), `get_child_count`, `get_parent_id`, `get_index_in_parent`, `validate()` / `is_runnable()`.

**Signals:** `program_changed(kind, block_id)` (ADD, REMOVE, MOVE, SET_REPEAT_COUNT, CLEAR, UNDO, REDO, LOAD), `selection_changed(selected_id, destination_id)`, `history_changed(can_undo, can_redo)`.

**Reasons** (`EditResult.Reason`): `type_not_allowed`, `limit_reached`, `nested_repeat`, `unknown_block`, `bad_destination`, `bad_index`, `count_out_of_range`, `not_a_repeat`, `nothing_selected`, `nothing_to_undo`, `nothing_to_redo`. The UI turns these into short kind sentences; the model holds no child-facing text.

## 9. What is not here yet

The Programming Bench UI itself (palette, workspace, drag and long-press handling, animations, the confirmation dialog for Clear, child-friendly wording for every refusal reason and every `ProgramIssue`), the save system that persists `get_program().to_dict()` as `last_programs`, and the hint system.
