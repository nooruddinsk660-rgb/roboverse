# Milestone report: M2, component 4 (mission system)

Date: 2026-11-27. Labels follow the PRD: Implemented / Tested / Verified on device / Not yet verified / Known limitation.

## Files

Created, production (758 lines): `scripts/mission/{mission_definition,mission_issue,mission_report,mission_validator,mission_play,mission_score,campaign,translations}.gd`.
Created, data (256 lines): `data/missions/w1_m1_wake_up_pip.json`, `w1_m2_turn_at_the_sign.json`, `w1_m3_follow_the_route.json`, `w1_m5_workshop_delivery.json`, `data/campaign.json`, `data/translations/en.json`. `w1_m4_repeat_the_steps.json` is unchanged.
Created, tests (2,030 lines): `tests/unit/test_{mission_definition,mission_validator,mission_score,mission_solver,campaign_loading,translations}.gd`, `tests/missions/test_campaign_content.gd`, `tests/simulation/test_mission_score_model_check.gd`, `tests/support/{mission_solver,mission_fixtures}.gd`.
Docs and tools: `docs/MISSION_AUTHORING_GUIDE.md` (new), `docs/{DECISION_LOG,CHANGELOG,TESTING_STRATEGY}.md`, `README.md`, `tools/mutation_check.py` (18 mutants added).
No code from earlier components changed.

## Implemented and tested

| Capability | Status |
|---|---|
| Strict mission parser (unknown keys, wrong types, bad maps, bad reference all reported; hostile value types never crash it) | Implemented, Tested |
| Mission validator: forward allowed, bonus bolt present, goal and bolt reachable, par within limit, reference valid, **reference run through the real interpreter and simulation** ends in SUCCESS, collects the bolt, fits par | Implemented, Tested (every issue code triggered by a crafted broken mission) |
| Scoring: three independent star bits, earned only by a completed mission, union across replays so stars are never lost | Implemented, Tested (all 64 mask pairs checked exhaustively) |
| Campaign: 3 worlds, 5 playable missions in PRD order, 2 honest coming-soon worlds, all-or-nothing loading, navigation queries | Implemented, Tested |
| Mission 1 (Wake Up, Pip), 2 (Turn at the Sign), 3 (Follow the Route), 5 (Workshop Delivery): original maps, reference solutions, limits as in the PRD | Implemented, Tested (each reference: 3 stars, exact final tile, heading, commands and ticks match hand calculation) |
| Mission 4 untouched and pinned to the PRD baseline text | Tested |
| Design properties proved by an independent BFS solver: par is the true optimum in M1 to M3 (3, 5, 9); loops are required in M4 and M5 (shortest flat 15 and 13 against limits of 8 and 12); the bolt is on the route in all five; no two maps share a shape under any rotation or reflection | Tested |
| Child-facing text for all missions and worlds in a translation table: all seven fields present, length limits, finished sentences, no placeholders, PRD example sentence used for Mission 1 | Implemented, Tested |

## Tests executed

`GODOT=... tools/run_tests.sh`, Godot 4.7.2 headless, GUT 9.7.1: **666 tests, 666 passed, 0 failed, 12,927 asserts, about 13 s**. Previously 510; 156 added.

- **Independent scoring check.** `MissionPlay` stars compared with an independent calculation (the oracle's run of the raw program, a plain recursive block count, the star rules applied by hand) over 1,440 programs: 240 on each of the five real missions plus a crafted side-bolt mission, half random valid programs and half mutated reference solutions. Zero disagreements, and every star combination (0, 1, 3, 5, 7 stars-masks) occurred.
- **Wrong programs by hand.** For each mission, programs that stop short, overshoot, take the decoy, turn the wrong way or use loops badly were worked out on paper first (verdict, failing tile) and then confirmed by the real pipeline.
- **Mutation check.** 18 injected bugs (par boundary, stars without completion, replay merging by AND, bonus star never awarded, start heading ignored, validator checks removed, identical maps allowed, next mission off by one, ...): **18 killed, 0 survived**.
- Defects found: one product bug. `Campaign` raised a script error on non-boolean tutorial flags (`value == true` on a string); fixed, regression-tested, and a project-wide audit of untrusted-value comparisons found no others (D44). Test-authoring slips of mine (a route that overshot the goal, a muddled detour test, an arbitrary "at least 4 map sizes" rule replaced by a real rotation-aware check) were corrected, not weakened.

## Not yet verified

- None of the maps or texts has been played or read by a child or a teacher. The designs are proved solvable and tested for intent, but whether they are fun, clear and the right difficulty is unknown until playtesting (PRD milestone M5).
- Reading level is only checked mechanically (length, finished sentences, word length).
- Android export, on-device behaviour and the earlier open items (CI never run on GitHub, no on-device timing).
- No UI exists, so the mission brief, the world map and the completion screen do not exist yet.

## Known limitations and open choices

- Star permanence (D36) is my reading of "store the best result"; please confirm.
- Hints, failure sentences, the journal and mission-complete cards are not built (D43).
- The "sign" in Mission 2 is a decoy dead-end branch in the data; the sign artwork belongs to the art milestone.
- Mission 5's package is a flag in `campaign.json` only (no gameplay effect, as specified).
- Not padded: 758 production lines for this component.

## Next component

The **hint and failure-feedback system** (the rest of M2): conceptual nudge then highlighted next action, the pulse after three failed runs, hints that cost nothing, and mapping every kernel/validator/editor outcome to a short kind sentence that names the offending block. Then M3: save system and progression (unlocks, cosmetics thresholds).
