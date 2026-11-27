# Simulation Specification (v1.0)

Source of truth for the behaviour of `scripts/simulation/`. If code and this document disagree, that is a defect in one of them.

## 1. Layers

| Layer | Class | Touches scene tree? |
|---|---|---|
| Constants | `SimConst` | no |
| Headings, commands, outcomes | `Heading`, `SimCommand`, `SimOutcome` | no |
| World | `WorldGrid` (immutable after parse) | no |
| Robot model | `RobotState`, `DiffDrive` | no |
| Kernel | `SimKernel` | no |
| Trace | `ActionRecord` | no |
| Scene adapter | `SimDriver` (wraps `ProgramRunner`; see PROGRAMMING_LANGUAGE.md) | yes (the only one) |

The kernel is `RefCounted` and has no access to time, frames, randomness or nodes.

## 2. Coordinates and headings

X grows east, Y grows south. Headings: E=0, S=1, W=2, N=3, running clockwise on screen.
Right turn = +1 (mod 4), left turn = -1 (mod 4). `theta = heading * PI / 2`, positive clockwise.

Float pose: the centre of tile (i, j) is the float point (i, j). Presentation adds (0.5, 0.5) when mapping to pixels with a top-left tile origin.

## 3. Time

Fixed 60 ticks per second, `dt = 1/60`. One `_physics_process` frame = one tick at 1x, two at 2x. Frame delta is never read. Speed therefore cannot change any result, record or tick count (tested).

## 4. Commands

| Command | Left wheel | Right wheel | Ticks | Effect |
|---|---|---|---|---|
| forward | +2.0 | +2.0 | 30 | move one tile along heading |
| turn_left | -0.3*PI | +0.3*PI | 30 | heading -1 |
| turn_right | +0.3*PI | -0.3*PI | 30 | heading +1 |

Wheel speeds are rim speeds in tiles/second. `v = (vL+vR)/2`, `omega = (vL-vR)/W` with `W = 0.6` tiles, positive omega clockwise.
These give exactly 1 tile and exactly PI/2 per command; `test_diff_drive.gd` asserts the contract and `pre_snap_drift` in every record measures it at run time (about 1e-15).

Repeat is not a primitive. The interpreter (M1) expands it before the kernel sees anything.

## 5. Authority

The discrete pose (`grid_x`, `grid_y`, `heading`) is the only state gameplay reads. It is committed once, at the end of a command. Floats are integrated every tick for animation and the Motor Mirror, then snapped to exact tile centre / quarter-turn angle at every command boundary. Floats never decide occupancy, bumps, bonus, goal or score.

## 6. Collision

At `begin_command(FORWARD)` the kernel checks the target tile: out of bounds -> `OUT_OF_BOUNDS`, wall -> `WALL`.
A blocked forward is accepted (`STARTED_BUMP`), integrates 9 ticks (0.3 tile), then:
the logical position and heading stay on the last safe tile, the float pose snaps back, the record is `BUMPED` with `outcome = BUMP`, and the run enters `FAILED`. Recoil animation is the presentation layer's job and is driven by the record.

## 7. Bonus bolt (`collect_on_entry`)

Collected once, on the command that commits Pip onto the bolt's tile (the entering move's final tick). It is recorded in that command's `bonus_events`. Leaving and re-entering does not collect again. A bump collects nothing. At most one bolt per map.

## 8. Verdicts

`SimOutcome`: NONE (no verdict yet), SUCCESS, BUMP, NOT_AT_GOAL, CAP_EXCEEDED, INVALID_PROGRAM.

- SUCCESS only from `conclude_program()` with Pip standing on the goal. Passing over the goal and leaving is NOT_AT_GOAL.
- BUMP when a blocked forward finishes.
- CAP_EXCEEDED when a command is requested after 500 have started (command 501). 500 are allowed.
- INVALID_PROGRAM when the kernel receives an unknown command type, or `abort_run(INVALID_PROGRAM)` is called while idle.
- CAP_EXCEEDED is also set by `abort_run(CAP_EXCEEDED)` when the interpreter reaches the cap first. `abort_run` accepts only these two verdicts; BUMP, SUCCESS and NOT_AT_GOAL are decided by the kernel alone.
- Once FINISHED or FAILED, the verdict is final: later calls cannot change it.

## 9. Kernel state machine (`RobotState.ExecState`)

```
IDLE --begin_command--> ACTING --last tick--> IDLE
IDLE --conclude_program--> FINISHED
ACTING --last tick of a bump / refused command--> FAILED
IDLE|ACTING --pause--> PAUSED --resume--> (previous state)
any --reset--> IDLE
```
`begin_command` answers with a `BeginStatus`: STARTED, STARTED_BUMP, or a REFUSED_* reason (not configured, busy, paused, run ended, cap exceeded, invalid command). It never throws.
`tick()` returns false when there is nothing to advance; pausing costs no ticks.

## 10. Trace (`ActionRecord`)

One record per accepted command: event_id, block_id, parent_block_id, command_type, start/end position, start/end heading, start/end tick, execution_status, outcome, failure_reason, attempted_position, travelled_tiles, bonus_events, pre_snap_drift. Bounded by the 500-command cap. Local only; no personal data; never transmitted. This is the raw material for Pip's Black Box (Addendum A3), which is not built yet.

## 11. Safe isolation

`WorldGrid` never changes after `parse()`. All per-run facts live in the kernel. Two kernels may share one grid, so Prediction Mode can run a dry kernel without touching the live one (tested in `test_two_kernels_can_share_one_grid_without_interfering`).

## 12. Extension points (reserved by design, no code yet)

Distance/line sensors (v1.1+) will be pure functions of `(WorldGrid, grid position, heading)`, all of which the kernel already exposes read-only. No sensor code, UI or blocks exist in v1.0. See DECISION_LOG D10.
