# R6: Time Lab

Status: built and tested in the sandbox. **Not verified on a phone.** The roadmap's exit (a child
finds their own mistake with Time Lab, filmed) has not been tried.

Black Box: scrub, step, play. Ghost Trail: dashed path with arrows. Prediction: "Guess", tap a
square, Run. Motor Mirror: one gauge per wheel (direction only, not speed).
Code: `scripts/timelab/`. Tests: `tests/unit/test_time_lab.gd`.

## Phone checklist

1. Before any run, Time Lab is greyed. Run into a wall: it opens on the step that bumped.
2. Drag the yellow handle with a finger; try < Play >.
3. Watch the wheel gauges during a turn.
4. Guess, tap a square, Run: Pip answers.
5. The Back button closes Time Lab.
