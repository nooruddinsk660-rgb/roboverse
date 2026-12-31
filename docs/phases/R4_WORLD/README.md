# R4: a world, not a screen

Status: built and tested in the sandbox. **Not yet verified on a phone** (nor are R2 and R3).

Welcome, Home, Map, Mission brief, Bench, Mission complete (on the bench), Garage, Journal,
Settings, Grown-ups. Router: `scripts/app/app.gd`; pages: `scripts/app/pages.gd`.

Differences from the roadmap: the map is flat (D89); Pip's "waking up" is a short eye-opening,
the fuller character work is R5; no support address yet (D91).

Screenshots: `tools/shot_app.gd -- <folder>`. Tests: `tests/unit/test_app.gd`.

## Phone checklist (record the screen, with sound)

1. Open the app, tap to wake Pip, Play, Start, add a block: time it (target under 60 s).
2. The mission picture shows. If blank or flat, open "i" and record it.
3. Finish mission 1: Next mission leads to mission 2's brief; the Map opens mission 2.
4. Press the phone's Back button on every screen: never stuck; on Home it leaves the app.
5. Garage: green paint is open at 3 stars; choose it and see Pip green in the yard.
6. Journal shows a card for each finished mission.
7. Grown-ups: wrong answer goes back; right answer opens privacy, support and licences.
8. Swipe the app away mid-run and reopen: progress and paint are kept.
