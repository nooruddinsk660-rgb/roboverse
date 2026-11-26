# Decision Log

Format: ID, decision, reason, consequence.

**D1. Godot 4.7.2 stable, GUT 9.7.1, both pinned.**
Latest stable releases found on GitHub on 2026-11-26 (Godot via the releases API; GUT 9.7.x targets Godot 4.7). Standard (non-Mono) build because the project is GDScript-only.
Consequence: CI and docs name these exact versions. Android export tooling versions are NOT yet verified.

**D2. `SimOutcome.Result.NONE` added to the five PRD outcomes.**
The PRD lists SUCCESS, BUMP, NOT_AT_GOAL, CAP_EXCEEDED, INVALID_PROGRAM. A run in progress needs a "no verdict yet" value so nothing can mistake in-progress for a result.

**D3. Float pose places tile (i, j)'s centre at (i, j).**
Keeps the integration and the snap trivially exact. Presentation adds 0.5.

**D4. Bonus bolt is collected when the entering command commits (its last tick).**
PRD: "collected immediately when Pip enters its tile". Entry is defined as the discrete commit so collection can never disagree with the authoritative position. It is recorded on that command and tested to fire on tick 30, not tick 29.

**D5. A bump runs 9 ticks of real motion, then snaps back. Recoil animation belongs to presentation.**
The kernel stays authoritative and tick-exact; the visual retreat is derived from the `BUMPED` record.

**D6. Pause lives in the kernel as an `ExecState`, not only in the driver.**
Makes "pause freezes simulation and execution; resume continues from the exact state" a kernel guarantee, covered by equivalence tests against an uninterrupted run.

**D7. The 500-command cap is enforced in the kernel as well as (later) in the interpreter.**
Defence in depth: even a bug in the interpreter cannot run more than 500 primitives.

**D8. `WorldGrid` is immutable; run state lives in `SimKernel`.**
A failed run can never corrupt a map, and dry runs can share a grid.

**D9. Kernel exposes 64-bit animation getters beside the 32-bit `Vector3` view.**
`Vector3` is float32 in standard builds; the first test run exposed 1e-7 errors. Exactness checks and the Motor Mirror use the float64 getters.

**D10. Sensor "extension interface" reserved as a design constraint, not as code.**
PRD asks to "reserve an extension interface" while Addendum B forbids empty abstractions and dead code. Resolved by documenting that sensors will be pure functions over state the kernel already exposes. Revisit if you want a concrete stub class anyway.

**D11. Mission 4 data stored verbatim from the PRD.**
`data/missions/w1_m4_repeat_the_steps.json` is unmodified; the test suite pins its numbers (5 AST nodes, 16 primitives, 480 ticks, bolt at (2,2), finish (4,4) facing east).

**D12. Code volume is not inflated.**
Addendum B1 forbids padding. Component sizes are whatever correctness required; this is stated openly in the milestone report.

**D13. `export_presets.cfg` and keystores are git-ignored.**
They can contain signing paths and secrets. Release signing is set up in a later milestone.
