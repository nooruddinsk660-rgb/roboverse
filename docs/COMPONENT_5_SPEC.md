# Component 5 specification: hints and failure feedback

STATUS: **NOT IMPLEMENTED in the repository.** A full implementation (about 700 production lines, about 2,000 test lines, 175 passing tests) was built and then lost in a sandbox reset before it was committed or delivered. Everything needed to rebuild it is preserved here, including the exact child-facing wording. Rebuild it from this document, with the same test properties, before starting on screens.

PRD basis (section 11): context-sensitive hints; first hint a conceptual nudge, second hint highlights a helpful next action; after three failed runs the hint indicator pulses gently; hints never appear automatically as an intrusive popup; hints never consume stars or rewards; failure messages are simple, encouraging, never shaming, never technical, and tell the child (1) what happened, (2) which instruction caused it, (3) what to try differently. Also "invalid placement displays a clear explanation".

## 1. Supporting changes to existing code

### 1.1 `RouteFinder` (promote the test-only solver to production)
Move `tests/support/mission_solver.gd` to `scripts/mission/route_finder.gd` as `class_name RouteFinder` (tests keep working after renaming references). Breadth-first search over (tile, heading, bolt collected), neighbour order forward, turn_left, turn_right (deterministic). API:
- `find(grid, position: Vector2i, heading, bolt_collected: bool, require_bonus: bool) -> Variant`: `Array[int]` of `SimCommand.Type`, `[]` when already done (on the goal, holding the bolt if required), `null` when unreachable, the start is a wall, heading invalid, or grid null/unparsed. Starting ON the bolt tile counts as collected.
- `shortest(grid, start_heading, require_bonus) -> Array[int]` (from the map start; `[]` if none), `shortest_length(...) -> int` (-1 if none).
- `next_command(grid, position, heading) -> int`: first command of the goal-only route, or -1 (already on goal / unreachable).
Properties to test: following `next_command` from any reachable state reaches the goal in exactly the predicted number of steps and never walks into a wall (120 random states); replaying `shortest` on the real `SimKernel` succeeds (150 random maps). This supersedes decision D45 (solver is test tooling).

### 1.2 `Program.display_number(block_id) -> int`
1-based depth-first position as the child sees the blocks top to bottom; a Repeat counts as one instruction and its children follow it; 0 for unknown; first match for duplicate ids; bounded traversal (cycle-safe).

### 1.3 `Translations.format(key, params: Dictionary) -> String` and `static placeholders_in(text) -> PackedStringArray`
Replace every `{name}`; a placeholder with no parameter is left visible so tests can catch it; a missing key gives "".

### 1.4 `MissionScore` extra facts (never affect stars)
`failing_block_id`, `failure_reason` (ActionRecord.BumpReason), `attempted_position`, `last_safe_position`, `last_safe_heading` (where Pip stood before the bumping command), `repeat_pass` and `repeat_total` (pass of the enclosing Repeat when the bump happened; read from `interpreter.get_active_repeat_iteration()/total()` after failure; 0 outside loops), `passed_goal` (some command ended on the goal), `left_goal_block_id` (the block of the LAST command that moved Pip off the goal).

### 1.5 `MissionPlay` refactor
- `evaluate(mission, program)` = `load_run` + `start` + `run_to_end` then `score_run`; refused programs go to `score_rejected`.
- `score_run(mission, program, runner) -> MissionScore`: scores a finished runner. The live game must call this with the runner the child just watched, so on-screen results and headless scoring are the same code. A runner still active gives outcome NONE and 0 stars.
- `score_rejected(mission, program, report) -> MissionScore`: rejected = true, outcome INVALID_PROGRAM.
Test: live tick-by-tick run equals headless `evaluate` field for field.

## 2. Hints

### 2.1 Data
- `HintAction` (RefCounted): `Type {NONE, PALETTE_BLOCK, PROGRAM_BLOCK, RUN_BUTTON}`, `block_type`, `block_id`; helpers `none()`, `palette(type)`, `program_block(id, suggested_type="")`, `run_button()`.
- `Hint`: `Situation {SOLVED, EMPTY_PROGRAM, NOT_RUN_YET, BUMPED, BUMPED_AFTER_GOAL, STOPPED_SHORT, PASSED_GOAL, TOO_MANY_MOVES, TRY_REPEAT}` with ids `solved, empty, not_run, bumped, bumped_after_goal, stopped_short, passed_goal, too_many_moves, try_repeat`; `level` (1 or 2), `situation`, `mission_id`, `action`, `suggested_block_type`; `text_keys()` (candidates, most specific first); `render(translations) -> String` (first existing key, formatted with `suggested` = block display name).
  - Level 1 keys: `hint.<mission>.<situation>.1`, `hint.<situation>.1`.
  - Level 2 keys: with a suggestion: `hint.<mission>.<situation>.2s`, `hint.<situation>.2s`, then `...2` variants; without: `hint.<mission>.<situation>.2`, `hint.<situation>.2`.

### 2.2 `HintAdvisor.advise(mission, program, attempt: MissionScore, attempted_program: Program, level) -> Hint` (pure)
Level is clamped to 1..2. Level 1 NEVER carries an action (a nudge highlights nothing): after choosing, `if hint.level < 2: action = none`.
Decision order:
1. Program null or empty -> EMPTY_PROGRAM; `suggested_block_type` = first command of `RouteFinder.find(grid, start, start_heading, false, false)` mapped to a block type the mission allows (fallback "forward" if allowed); action = palette(that).
2. "Fresh" = attempt non-null, not rejected, outcome != NONE, `attempted_program != null` and `program.equals(attempted_program)`. If NOT fresh: if the mission teaches Repeat (`allows_repeat()`), the program has no Repeat block and `count_blocks >= max_blocks - 1` -> TRY_REPEAT; else NOT_RUN_YET with action run_button.
3. Fresh and complete -> SOLVED (no action).
4. Fresh, failed, mission allows Repeat and the program has no Repeat block -> TRY_REPEAT (action palette("repeat"), suggested "repeat"). This overrides the route-specific situations below.
5. BUMP: if `last_safe_position == goal` -> BUMPED_AFTER_GOAL, action program_block(failing_block_id). Else BUMPED: suggestion = allowed block type of `RouteFinder.next_command(grid, last_safe_position, last_safe_heading)` (always a turn, because forward is the blocked move); action program_block(failing_block_id, suggestion).
6. NOT_AT_GOAL: if `passed_goal` and `left_goal_block_id != ""` -> PASSED_GOAL, action program_block(left_goal_block_id). Else STOPPED_SHORT: suggestion = allowed block type of `next_command(grid, final_position, final_heading)`; action palette(suggestion).
7. CAP_EXCEEDED -> TOO_MANY_MOVES, action program_block(id of the Repeat with the highest count, first on ties; else the last block).
8. Any other outcome -> NOT_RUN_YET with run_button.
Never reveals a whole solution: at most one program block and one palette block are highlighted, and the sentence names at most one block.

### 2.3 `HintTracker` (RefCounted, per mission session)
Constants `PULSE_AFTER_FAILED_RUNS = 3`, `MAX_LEVEL = 2`. Signal `changed()`.
- `record_run(score, program)`: ignore null, rejected (a program that never ran cannot fail) and outcome NONE. Otherwise remember the score and a COPY of the program; `level = 0` (a new run is new information); success -> failed counter 0, else +1; emit changed.
- `request_hint(mission, program) -> Hint`: `level = min(level+1, 2)`, total requests +1, failed counter = 0 (asking stops the pulse), returns `HintAdvisor.advise(...)` at that level, emits changed.
- `should_pulse()` = failed runs since last hint >= 3. `get_level()`, `get_failed_runs_since_hint()`, `get_total_requests()`, `get_last_attempt()`, `get_last_program()` (a copy), `reset()`.
- Hints never appear by themselves: the only automatic output is the pulse flag. Nothing in scoring reads hint state (test: a child who used every hint still earns all three stars).

## 3. Failure and success feedback

### 3.1 `FeedbackMessage` data
`Kind {UNKNOWN, SUCCESS, BUMP_WALL, BUMP_EDGE, BUMP_AFTER_GOAL, STOPPED_SHORT, PASSED_GOAL, CAP_EXCEEDED, REJECTED_EMPTY, REJECTED_FULL, REJECTED_BLOCK, REJECTED_REPEAT, REJECTED_NESTED, REJECTED_OTHER}` (ids are the snake_case names). Fields: `instruction`, `block_type`, `repeat_pass`, `repeat_total`, `highlight_block_id`, `suggested_block_type`, `par_missing`, `bonus_missing`, `par`, `repeat_min`, `repeat_max`; `is_success()`, `is_refusal()` (kind >= REJECTED_EMPTY).

### 3.2 `RunFeedback`
- `describe(mission, program, score) -> FeedbackMessage`: rejected -> kind from the report with priority EMPTY_PROGRAM > (TOO_MANY_BLOCKS, TREE_TOO_LARGE) > (BLOCK_NOT_ALLOWED, UNKNOWN_BLOCK_TYPE) > REPEAT_COUNT_OUT_OF_RANGE > (NESTED_REPEAT, TOO_DEEP) > anything else = REJECTED_OTHER (also for a null report). SUCCESS records `par_missing` and `bonus_missing`. BUMP: name the instruction (`program.display_number(failing_block_id)`, block type, loop pass); `last_safe_position == goal` -> BUMP_AFTER_GOAL; else BUMP_EDGE if the reason is OUT_OF_BOUNDS else BUMP_WALL, with the suggested turn from `next_command` at the last safe state. NOT_AT_GOAL -> PASSED_GOAL (instruction = display number of `left_goal_block_id`) or STOPPED_SHORT (suggestion from the final state). CAP -> CAP_EXCEEDED. Anything else -> UNKNOWN. A null program is tolerated (instruction stays 0).
- `render(message, translations) -> Lines {what, which, try_this}`: keys `feedback.<kind>.what`; `.which` when instruction > 0 (`.which_loop` when repeat_pass > 0 and repeat_total > 0); try: SUCCESS uses `.try_par` when par is missing, else `.try_bonus` when the bolt is missing, else ""; other kinds use `.try_suggest` when a suggestion exists and the key exists, else `.try`. Parameters: instruction, block (display name), pass, total, suggested (display name), par, min, max.

### 3.3 `EditFeedback.render(result: EditResult, rules, translations) -> String`
"" for a successful or null result; otherwise `edit.<reason id>` with `{min}`, `{max}`, `{limit}` from the rules. Every `EditResult.Reason` except NONE needs a sentence.

### 3.4 `StarSummary.lines(score, mission, translations) -> Array[Dictionary]`
Three entries `{bit, earned, text}` for GOAL, PAR, BONUS (`star.goal`, `star.par` with `{par}`, `star.bonus`); `earned` from `score.earned_mask()`; null score = nothing earned.

## 4. Child-facing text (add to data/translations/en.json)
Language rules enforced by tests: every sentence <= 80 characters, finished (ends with . ! or ?), words <= 12 letters once placeholders are filled, only these placeholders: instruction, block, pass, total, suggested, par, min, max, limit; no technical tokens (no underscores, no block ids, no "null"/"none"); none of the words wrong, fail, failed, failure, error, bad, stupid, dumb, incorrect, invalid, illegal, mistake, fault, silly, obviously.

```json
{
  "block.forward": "Move Forward", "block.turn_left": "Turn Left", "block.turn_right": "Turn Right", "block.repeat": "Repeat",
  "star.goal": "Reach the flag!", "star.par": "Use {par} blocks or fewer.", "star.bonus": "Pick up the bolt!",

  "feedback.unknown.what": "Let's try that again!",
  "feedback.unknown.try": "Press Run to see what Pip does.",
  "feedback.success.what": "Pip made it!",
  "feedback.success.try_par": "Try again with {par} blocks or fewer for another star!",
  "feedback.success.try_bonus": "Try to pick up the bolt for another star!",
  "feedback.bump_wall.what": "Pip bumped into a wall!",
  "feedback.bump_wall.which": "Instruction {instruction} tried to move Pip into a blocked tile.",
  "feedback.bump_wall.which_loop": "Instruction {instruction} bumped Pip into a wall on loop {pass} of {total}.",
  "feedback.bump_wall.try": "Try changing the route before moving forward.",
  "feedback.bump_wall.try_suggest": "Try a {suggested} before moving forward.",
  "feedback.bump_edge.what": "Pip bumped into the edge of the map!",
  "feedback.bump_edge.which": "Instruction {instruction} tried to move Pip off the map.",
  "feedback.bump_edge.which_loop": "Instruction {instruction} moved Pip off the map on loop {pass} of {total}.",
  "feedback.bump_edge.try": "Try changing the route before moving forward.",
  "feedback.bump_edge.try_suggest": "Try a {suggested} before moving forward.",
  "feedback.bump_after_goal.what": "Pip reached the flag, then kept going!",
  "feedback.bump_after_goal.which": "Instruction {instruction} moved Pip into a wall.",
  "feedback.bump_after_goal.which_loop": "Instruction {instruction} moved Pip into a wall on loop {pass} of {total}.",
  "feedback.bump_after_goal.try": "Take that block away so Pip stops on the flag.",
  "feedback.stopped_short.what": "Pip stopped before the flag.",
  "feedback.stopped_short.try": "Look at where Pip stopped, then add blocks to reach the flag.",
  "feedback.stopped_short.try_suggest": "Try adding a {suggested} at the end.",
  "feedback.passed_goal.what": "Pip passed the flag but didn't stop there!",
  "feedback.passed_goal.which": "Instruction {instruction} moved Pip away from the flag.",
  "feedback.passed_goal.try": "Try stopping Pip right on the flag.",
  "feedback.cap_exceeded.what": "Pip got tired after too many moves!",
  "feedback.cap_exceeded.try": "Try a shorter program.",
  "feedback.rejected_empty.what": "Pip needs some blocks first!",
  "feedback.rejected_empty.try": "Tap a block to add it.",
  "feedback.rejected_full.what": "Pip's program is full!",
  "feedback.rejected_full.try": "Take a block away to make room.",
  "feedback.rejected_block.what": "Pip doesn't know that block yet!",
  "feedback.rejected_block.try": "Use the blocks in the palette for this mission.",
  "feedback.rejected_repeat.what": "That Repeat number doesn't work here.",
  "feedback.rejected_repeat.try": "Pick a number from {min} to {max}.",
  "feedback.rejected_nested.what": "A Repeat can't go inside another Repeat yet!",
  "feedback.rejected_nested.try": "Put the blocks next to each other instead.",
  "feedback.rejected_other.what": "Pip can't read this program yet.",
  "feedback.rejected_other.try": "Try clearing it and building it again.",

  "edit.type_not_allowed": "That block isn't ready for this mission yet.",
  "edit.limit_reached": "Pip's program is full! Take a block away first.",
  "edit.nested_repeat": "A Repeat can't go inside another Repeat yet.",
  "edit.unknown_block": "Pip can't find that block.",
  "edit.bad_destination": "That spot doesn't work. Try another place.",
  "edit.bad_index": "That spot doesn't work. Try another place.",
  "edit.count_out_of_range": "Repeat can be any number from {min} to {max}.",
  "edit.not_a_repeat": "Only a Repeat block can do that.",
  "edit.nothing_selected": "Tap a block first, then press Delete.",
  "edit.nothing_to_undo": "There's nothing to undo yet.",
  "edit.nothing_to_redo": "There's nothing to redo yet.",

  "hint.solved.1": "You did it! Try for all three stars.",
  "hint.solved.2": "Look at the stars to see what is left to earn.",
  "hint.empty.1": "Pip moves when it follows your blocks. Add one to begin!",
  "hint.empty.2": "Tap the glowing block to add it.",
  "hint.empty.2s": "Try the {suggested} block first. It's glowing!",
  "hint.not_run.1": "Try running your program and watch what Pip does.",
  "hint.not_run.2": "Press the glowing Run button.",
  "hint.bumped.1": "Pip ran into something. Which way was Pip facing?",
  "hint.bumped.2": "The glowing block ran Pip into a wall. What could you do instead?",
  "hint.bumped.2s": "The glowing block ran Pip into a wall. Try a {suggested} before it!",
  "hint.bumped_after_goal.1": "Pip was already at the flag. Do you need all your blocks?",
  "hint.bumped_after_goal.2": "Take away the glowing block so Pip stops on the flag.",
  "hint.stopped_short.1": "Pip is on its way! Look at where it stopped.",
  "hint.stopped_short.2": "Pip needs more steps. Try the glowing block next.",
  "hint.stopped_short.2s": "Try adding a {suggested} next. It's glowing!",
  "hint.passed_goal.1": "Pip went past the flag. Where should Pip stop?",
  "hint.passed_goal.2": "The glowing block moved Pip away from the flag.",
  "hint.too_many_moves.1": "Pip did too many moves. Is there a shorter way?",
  "hint.too_many_moves.2": "Look at the glowing block. Could a smaller number work?",
  "hint.try_repeat.1": "Do some steps happen again and again? Repeat can do them for you!",
  "hint.try_repeat.2": "Try the glowing Repeat block!",
  "hint.try_repeat.2s": "Try the {suggested} block. It's glowing!",

  "hint.w1_m1_wake_up_pip.stopped_short.1": "Each Move Forward block moves Pip one tile. Count the tiles to the flag.",
  "hint.w1_m2_turn_at_the_sign.bumped.1": "Left and right depend on which way Pip is facing. Which way is that?",
  "hint.w1_m2_turn_at_the_sign.stopped_short.1": "Pip is on the path. Which way should it turn next?",
  "hint.w1_m3_follow_the_route.bumped.1": "Trace the path with your finger. Then add blocks in the same order.",
  "hint.w1_m3_follow_the_route.stopped_short.1": "Follow the path all the way to the flag. Pip needs more steps.",
  "hint.w1_m4_repeat_the_steps.try_repeat.1": "Look at the stairs. The same steps happen again and again!",
  "hint.w1_m5_workshop_delivery.try_repeat.1": "Long walls mean long walks. Repeat can save lots of blocks!",
  "hint.w1_m5_workshop_delivery.bumped.1": "Plan the whole trip first. Where does Pip need to turn?",
  "hint.w1_m5_workshop_delivery.stopped_short.1": "Pip is close! Look at where it stopped and plan the rest."
}
```
Completeness rules (tested): every FeedbackMessage kind has `.what`; every kind but SUCCESS has `.try`; SUCCESS has `.try_par` and `.try_bonus`; bump kinds and PASSED_GOAL have `.which`, bump kinds also `.which_loop`; BUMP_WALL, BUMP_EDGE and STOPPED_SHORT have `.try_suggest` containing `{suggested}`; every hint situation has `.1` and `.2`; EMPTY, BUMPED, STOPPED_SHORT and TRY_REPEAT also `.2s` containing `{suggested}`; every edit reason has a sentence; mission-specific hint keys name real missions and situations.

## 5. Expected behaviour on the real missions (hand-derived; use as test oracles)
- Mission 2 `FF`: BUMP_WALL at instruction 2; "Pip bumped into a wall!" / "Instruction 2 tried to move Pip into a blocked tile." / "Try a Turn Right before moving forward." Hint 2: glow block 2 and the palette Turn Right.
- A map where no useful turn exists (goal walled off) gives the PRD's own sentence "Try changing the route before moving forward."
- Mission 1 `FFFF`: BUMP_AFTER_GOAL at instruction 4. Mission 1 `FF`: STOPPED_SHORT, "Try adding a Move Forward at the end." Mission 2 `FRF`: STOPPED_SHORT, suggestion Turn Left.
- Mission 5 `5[F]`: instruction 2 (Repeat is 1), "Instruction 2 bumped Pip into a wall on loop 5 of 5."
- Mission 4 `4[FRFL]LR` (7 blocks): SUCCESS with the par star missing: "Try again with 5 blocks or fewer for another star!"
- Mission 4 flat `FFF`: hint situation TRY_REPEAT, palette Repeat glows.
- A one-row map `#S*G..#` with `FFF`: PASSED_GOAL, instruction 3 moved Pip away from the flag.

## 6. Test properties to build (about 175 tests)
Unit: RouteFinder (any-state API, 120-state consistency), display_number, format/placeholders, extra run facts (wall vs edge, loop pass, after-goal, last departure, live equals headless), tracker (pulse at exactly 3, asking stops it, success clears it, refused runs ignored, level resets on a new run, nothing auto-shown, signals, copies), advisor (every situation, staleness, suggestions only from allowed blocks, level 1 never highlights, clamping, mission wording override with generic fallback), feedback (exact PRD sentences, instruction numbers, loop wording, every ProgramIssue code maps to a refusal with text, priority of refusals, empty translation table gives empty strings), edit feedback (every reason, range from rules), star lines.
Content hygiene (the language rules in section 4, the completeness rules, everything rendered for a bank of real programs on all five missions is clean).
Model checks: (1) 500 random and near-solution programs on the five missions: feedback kind agrees with an independent plain replay, highlighted ids exist, instruction equals display number, every sentence clean; (2) a HINT-FOLLOWING CHILD: starting from every program of up to 4 blocks (over the blocks the mission allows) and 60 longer random ones, a child who only does what the level-2 hint highlights (append the glowing palette block; remove the glowing program block) always solves Missions 1 to 3 (limit lifted), quickly (fewer than 40 hint steps), and from an empty program builds exactly the shortest solution (3, 5 and 9 blocks).
Mutants to add to `tools/mutation_check.py`: pulse threshold off by one; asking for a hint does not stop the pulse; refused programs counted as failed runs; level not reset on a new run; stale attempt trusted; level 1 highlights; bump-after-goal not detected; passed goal ignored; instruction number off by one; wall and edge swapped; RouteFinder without left turns; `passed_goal` never set; `display_number` off by one; `Translations.format` not replacing; star summary never earned.

## 7. Decisions made for this component (log them as D46 onward)
Level 1 is text-only (no highlight). A new run restarts the hint ladder at the nudge. Asking for a hint stops the pulse; three more failed runs restart it. Refused programs are not failed runs. TRY_REPEAT only in missions that allow Repeat when no Repeat is used, and overrides route-specific situations after a failed run. RouteFinder is promoted to production (supersedes D45). `MissionPlay.score_run` is the single scoring path for live and headless runs. No discouraging vocabulary anywhere in child-facing text.
