# Mission Authoring Guide

How the campaign is stored, how to add or change a mission, and what the game checks for you. Everything here is enforced by code and tests; if this guide and the code disagree, that is a bug.

## 1. Three files per mission, on purpose

| What | Where | Why separate |
|---|---|---|
| **Gameplay** (map, blocks, limits, reference solution) | `data/missions/<mission_id>.json` | pure, deterministic puzzle data; tested against the simulation |
| **Campaign facts** (order, the concept taught, tutorial and package flags) | `data/campaign.json` | one place for ordering and world structure |
| **Child-facing text** (name, story, task, target, concept, reflection) | `data/translations/en.json` | a new language never touches gameplay |

`data/missions/w1_m4_repeat_the_steps.json` is the PRD's Mission 4 baseline and must stay byte-for-byte equal to it; a test compares it with the PRD text. Change it only with a justification in `DECISION_LOG.md` and a full replacement test.

## 2. Gameplay file

```json
{
  "schema_version": 1,
  "id": "w1_m2_turn_at_the_sign",
  "world": 1,
  "layout": ["######", "##.###", "#S.###", "##*G##", "######"],
  "start_heading": "E",
  "allowed_blocks": ["forward", "turn_left", "turn_right"],
  "repeat": { "min": 2, "max": 9, "allow_nesting": false },
  "block_count_policy": "all_nodes",
  "bonus_policy": "collect_on_entry",
  "max_blocks": 8,
  "par_blocks": 5,
  "reference": [ { "id": "reference_forward_1", "t": "forward" } ]
}
```

- Unknown keys are rejected (typos fail loudly). `repeat` is optional and only matters if `repeat` is in `allowed_blocks`; `allow_nesting` must be `false`.
- Map symbols: `#` wall, `.` floor, `S` start (exactly one), `G` goal (exactly one), `*` bonus bolt (at most one in the parser; exactly one required by the validator). Rows must be the same length, at most 32 x 32.
- `start_heading` is `E`, `S`, `W` or `N`. X grows east, Y grows south.
- `max_blocks` is 1 to 64. `par_blocks` is 1 to 64 and must not exceed `max_blocks`. Blocks are counted with the shared `all_nodes` rule (every block, Repeat and children included).
- `reference` is a normal program (see `PROGRAMMING_LANGUAGE.md`) using only the mission's allowed blocks.

## 3. What the mission validator proves

`MissionValidator` never assumes a puzzle is solvable. It checks that:

1. Move Forward is allowed (`no_forward_block`);
2. the map has a bonus bolt (`no_bonus_bolt`) and both the goal and the bolt are reachable (`goal_unreachable`, `bonus_unreachable`);
3. par fits within the block limit (`par_above_max`);
4. the reference is a valid program for the mission's own rules (`reference_invalid`);
5. the reference, **run through the real interpreter and simulation**, ends in SUCCESS (`reference_does_not_reach_goal`), collects the bolt (`reference_misses_bonus`), and fits within par (`reference_over_par`).

`Campaign` then checks the whole set: unique ids, each mission listed in the world it names, one concept per mission, **no two missions with the same map**, and coming-soon worlds holding no missions. Loading is all-or-nothing and reports every problem.

## 4. Scoring (so you can set par and the bolt)

Three independent stars, earned only by a completed mission (the run ends on the goal):
GOAL, PAR (program has at most `par_blocks` blocks), BONUS (the bolt was collected). Stars from different runs combine and are never lost.

## 5. Design principles used for the shipped maps

- **Par is the optimum where loops are not allowed.** For missions 1 to 3, `par_blocks` equals the shortest possible program (the test solver proves it), so the par star rewards an efficient route.
- **Loops are required where they are taught.** For missions 4 and 5 the shortest loop-free program is longer than `max_blocks`, so Repeat is necessary, not optional.
- **The bolt is on the route** in every mission, so three stars never need a detour (and a detour is a teaching opportunity only if you choose it deliberately).
- **Maps must differ in shape**, not just in a symbol: a test compares walkable shapes under every rotation and reflection.
- **Corridors and decoys.** Mission 3 is a single-width corridor with no shortcuts (a self-avoiding route whose tiles touch only their neighbours). Missions 2 and 5 add short dead-end branches so a wrong turn is possible, and the bump explains why.
- Keep the first mission forgiving: its block limit (6) is double par, so a child can overshoot and bump once and learn from it.

## 6. Adding a mission

1. Write `data/missions/<id>.json` following section 2.
2. Add it to `data/campaign.json` under its world, with a `concept` not already used.
3. Add its seven text keys to `data/translations/en.json`: `mission.<id>.name`, `.story_1`, `.story_2`, `.task`, `.target`, `.concept`, `.reflection` (short, finished sentences; limits are enforced by `test_campaign_content.gd`).
4. Add its row to the tables in `tests/missions/test_campaign_content.gd`: par, limits, hand-derived final tile, commands and ticks, and a few wrong programs with the verdicts you expect.
5. Run the tests. If the campaign refuses to load, the message names the mission and the rule.

## 7. Tools

- `scripts/mission/route_finder.gd` (`RouteFinder`): finds the shortest loop-free command sequence by breadth-first search (optionally forcing the bolt), from the map start or from any state. Use it to choose par and to prove a loop is needed. The hint system uses it too.
- `tools/mutation_check.py`: optional, injects known bugs to confirm the tests notice them (run on a copy of the repo).

## 8. Not here yet

Hints (conceptual nudge, highlighted next action, pulsing after three failed runs), child-friendly failure sentences, mission-complete reflection cards in the UI, and the journal. The mission data above is what those will build on.
