# M2 component 5: hints and failure feedback (logic)

Date: 2026-12-16. Scope: pure logic and text, no screens. Everything here was run headless; nothing was run on a phone.

## Implemented

| Area | Where |
|---|---|
| Route finding from any state (`find`, `next_command`) | `scripts/mission/route_finder.gd` |
| Hint data, advisor and per-mission tracker (ladder, pulse) | `scripts/hints/` |
| Run feedback (facts, then three sentences), edit feedback, star goals | `scripts/feedback/` |
| Single scoring path and extra run facts | `MissionPlay.score_run`, `MissionScore` |
| Instruction numbers a child sees | `Program.display_number` |
| `{placeholder}` text formatting | `Translations.format`, `placeholders_in` |
| 84 child-facing texts, 4 block names | `data/translations/en.json` |

Decisions D46 to D57 are in `docs/DECISION_LOG.md`. The plan is in `docs/ROADMAP.md`.

## Tested

`GODOT=... tools/run_tests.sh`, Godot 4.7.2 headless, GUT 9.7.1: **872 tests, 872 passed, 0 failed, 27,691 asserts, about 14 s** (was 666 before this component).

- 206 new tests: route finding (27), instruction numbers (9), text formatting (13), run facts and scoring path (21), hint tracker (20), hint advisor (47), run feedback (36), edit and star feedback (17), child text rules (21), model checks (5).
- **Independent replay.** `tests/support/plain_replay.gd` replays programs with plain integer code that shares nothing with the game. On 500 seeded random runs the failing instruction number, the loop pass, goal passes, final tile, bolt and message kind all match it.
- **Suggestions are real.** On 150 random cases, every block a hint or message names moves Pip exactly one step closer to the flag, checked by a second, separately written search.
- **Hints solve the early missions.** A child who only does what the level-2 hint highlights solves Missions 1 to 3 (block limit lifted) from every program of up to 4 blocks plus 60 random longer ones per mission, and builds exactly the shortest route from an empty program.
- **Mutation check.** 66 new mutants were injected one at a time; all 66 are killed. Three survived at first and each led to a stronger test (an unfinished run leaking partial facts, a refused run being trusted where a loop could help, a success getting a message).
- **Language rules** are enforced over every child-facing text: at most two sentences per text, 80 characters per sentence, 12 letters per word, no discouraging words, no technical tokens, no unfilled placeholders.
- Existing tests were not weakened. One older language test was changed to check text with placeholders filled in (a raw `{instruction}` counted as a 13-letter word).

## Verified on device

Nothing. This component has no screen.

## Not yet verified

- How the hint button, glow and pulse look and feel: Phase 4, on the Moto g45.
- Whether a child understands the sentences: needs playtests (Phase 8). The wording follows the PRD rules but is unproven with children.
- Missions 4 and 5 level-1 texts exist, but the full hint flow on them is covered by logic tests only, not by the hint-following solver (they need Repeat, which the solver does not build).

## Known limitations

- Hint text is English only; the table is structured for more languages, none exist.
- `TRY_REPEAT` takes priority over route hints whenever a Repeat is available and unused (D50), so a child on Mission 5 who bumps in a flat program is steered to the loop first by design.
- Hint and feedback text for Worlds 2 and 3 does not exist yet (those missions do not exist).

## Next

Phase 0, last item: a GitHub Actions workflow that builds an installable debug APK, so the Moto g45 can run real builds. After that, the 3D feasibility spike (Phase 1). See `docs/ROADMAP.md`.
