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

## M1 (program pipeline)

**D14. An empty program is invalid (`empty_program`).**
Pressing Run with nothing built gives the child "add a block" guidance instead of a meaningless NOT_AT_GOAL result. The kernel still handles a zero-command run correctly (tested), it just never gets one from a program.

**D15. A Repeat with an empty body is valid, counts as one block, and runs zero primitives.**
Editing is incremental, so an empty container is a normal intermediate state. It is harmless to execute (bounded by N <= 9).

**D16. Typed `BlockNode` / `Program` objects in memory; strict JSON-compatible dictionaries as the interchange and save format.**
Typed objects give contracts and safe editing; dictionaries give versioned persistence. The parser is strict: unknown keys are rejected and each known block type has a fixed shape (a Repeat has `n` and `body`, a primitive has neither). This tightening was driven by the fuzz test, which found that a Repeat with no `body` key was silently accepted.

**D17. The interpreter runs a private deep copy of the program.**
Edits made after loading (or by a bug) cannot change a run in progress. The validator runs on every load.

**D18. The 500-command cap is enforced by the interpreter, with the kernel as backstop.**
The interpreter fails the run with CAP_EXCEEDED before dispatching command 501 and the runner mirrors that into the kernel via `abort_run`. `SimKernel.fail_invalid_program` was replaced by the more general `abort_run`, restricted to CAP_EXCEEDED and INVALID_PROGRAM. With the 64-block ceiling the cap is only reachable by programs like eight `Repeat 9 [x7]`; real missions (max 12 blocks) cannot reach it.

**D19. Nested Repeat is impossible at the language level (`MAX_DEPTH = 2`); there is no per-mission nesting switch.**
Mission data that sets `allow_nesting: true` is rejected. The interpreter's frame stack is not recursive, so a future version can lift the limit without rewriting execution.

**D20. Validation reports stable machine codes with block ids; wording for children belongs to the UI.**
`ProgramIssue.describe()` is for logs and tests only.

**D21. Step = one primitive, then pause. Step is refused after a run ends until Reset.**
Stepping while a command is in flight finishes that command and stops. A Repeat steps primitive by primitive.

**D22. `ProgramRunner` (pure) sits between the interpreter and the kernel; `SimDriver` is a thin tick adapter.**
The M0 command-list replay in `SimDriver` was removed. A whole run can execute headless and synchronously, which Prediction Mode will reuse.

**D23. Block id format is validated here; id generation is the editor's responsibility.**
Ids must never be reused within a session, including after delete and undo.

**D24. Events are typed signals, not event objects.**
Matches Godot idiom and the PRD's "UI uses these events". Ordering is pinned by exact-log tests.

**D25. Untrusted values are type-checked before any comparison.**
A hostile-input test found that `"yes" != false` raises a script error in GDScript. Mission and program data are always `typeof`-checked first.

## M1 (block editor model)

**D26. Single selection.**
The PRD says Delete "removes selected blocks"; v1 has one selected block at a time and Delete removes it. Removing several is repeated Delete (each undoable). Multi-select can be added later without changing the data model. *Confirm if you want multi-select in v1.0.*

**D27. A newly added Repeat becomes the active destination; a newly added block becomes the selected block.**
PRD: "tap the Repeat slot to select it as the active insertion destination." Tapping the slot still works at any time; auto-selecting a fresh Repeat just means the blocks a child adds next land inside it, which is almost always the intent (Mission 4 needs exactly that). To add after the loop, select the top level again. *Confirm if you would rather the child always select the slot explicitly.*

**D28. Edits are atomic; refused and no-op edits create no undo step; selection changes are not undoable.**
Undo restores the selection as it was just before the edit being undone.

**D29. Snapshot history, bounded at 50.**
Programs are at most 64 blocks, so whole-program snapshots are cheap and make "redo restores the exact prior state" trivially true.

**D30. Move index = slot in the list before the move; dropping adjacent to itself is a valid no-op.**
Matches how a drag indicator is drawn and avoids the off-by-one that "index after removal" invites. Pinned by a table test.

**D31. Refusal order: type, destination, index, limit, nesting (move: block, destination, nesting, index).**
A full program says "full" for every block, including a Repeat that would also be nested.

**D32. The editor hands out copies of the program, never its internals.**
The UI cannot corrupt editor state; the runner validates and copies again.

**D33. The id counter is session state, derived on load.**
Not persisted: after loading, numbering continues above the highest `block_<digits>` id present, so a saved id can never be reissued.

**D34. The stepper refuses at the ends instead of clamping.**
So the UI can disable the button and say why.

## M2 (mission system)

**D35. Gameplay, campaign facts and text are three separate data sets; Mission 4's file is pinned to the PRD.**
`data/missions/` (puzzle data), `data/campaign.json` (order, concept, tutorial/package flags), `data/translations/en.json` (child text). A test compares the Mission 4 file with the PRD baseline text, so the reference map cannot drift. Keeping text out of gameplay files also matches the PRD's `data/translations/` folder.

**D36. Stars are three independent bits, earned only by a completed mission, and combine across runs. (Please confirm.)**
GOAL needs the run to end on the goal; PAR and BONUS are only counted for a completed mission (a failed run earns nothing, even if the bolt was collected or the program was short). The PRD says "replaying must never decrease previously earned stars" and "store the best result"; I read that as each star being permanent, so a par star earned on one try and the bolt on another give three stars. The alternative (keep only the best single run) would make that child stay on two. `MissionScore.merge` is a plain bitwise OR, so switching is a one-line change.

**D37. The four new maps and their reference solutions.**
M1 a short enclosed corridor (3 forwards; a 4th bumps). M2 a small stair with a decoy dead end at the sign (forward, right, forward, left, forward). M3 a single-width zig-zag corridor with no shortcuts (9 commands, left and right turns). M5 an 11 x 6 maze with two dead-end branches whose shortest loop-free solution is 13 commands against a limit of 12, so Repeat is required; its reference is `Repeat 4 [F], Right, Repeat 3 [F], Left, Repeat 4 [F]` (8 blocks). All are proved by running the references through the real pipeline; the solver proves par is optimal for M1 to M3.

**D38. Mission 5 allows all four blocks.**
The PRD lists no blocks for it. It teaches "integrated movement, planning, debugging, efficient programming", which needs turns and Repeat.

**D39. The bonus bolt is on the route in every mission.**
Three stars never require a detour. A detour-for-the-bolt mission can be authored later; the scorer and validator already support a bolt off the route.

**D40. The reference may be shorter than par, never longer.**
A shorter reference only means a loose par. The shipped missions all sit exactly at par.

**D41. Every mission teaches exactly one of five concepts (motors, direction, sequence, loops, delivery).**
They match the journal cards; the campaign loader enforces one concept per mission.

**D42. Campaign loading is all-or-nothing and reports every problem.**
No partial campaign is ever returned. The mission validator (including the real run of each reference) executes at load time; it costs milliseconds.

**D43. Hints and failure sentences are not in this component.**
Their text and structure belong to the hint component (a conceptual nudge, a highlighted next action, a pulse after three failed runs), so authoring them now would risk rework.

**D44. Untrusted-value comparisons audited after a third occurrence.**
`data.get("flag") == true` raised on non-bool data (the same class as D25). Fixed in `Campaign`, and every production comparison involving values read from data was reviewed; each is now guarded by a `typeof` check or compares an already-typed field.

**D45. The solver is test tooling, not shipped.**
`MissionSolver` answers authoring questions (optimal length, is a loop required); the game never needs it, so it lives in `tests/support/`.

## Component 5: hints and failure feedback (2026-12-16)

**D46. Level 1 hints are text only.**
A conceptual nudge never highlights anything. Only level 2 may carry an action, and an action points at one program block and/or one palette block, so a hint can never hand over a whole solution.

**D47. A new run restarts the hint ladder.**
After every finished run the next request is level 1 again. A run is new information, so the earlier, stronger hint no longer describes the situation.

**D48. Asking for a hint stops the pulse.**
The pulse starts after three failed runs the child did not ask about; asking resets that count, so three MORE failed runs are needed. The pulse flag is the only thing the hint system does by itself.

**D49. A refused program is not a failed run.**
Programs the mission refuses (empty, too long, a block it does not allow) never ran, so they do not count toward the pulse and are not remembered as the "last attempt". They get their own kind sentence instead.

**D50. TRY_REPEAT overrides the route-specific hints.**
When a mission allows Repeat, the program has none, and the run failed, the hint is the loop nudge, because the loop is the concept the mission teaches. The route hints (bumped, stopped short, ...) appear once a Repeat is in the program.

**D51. `RouteFinder` is production code (supersedes D45).**
Hints need "what should Pip do next from HERE", so the breadth-first search moved from `tests/support/mission_solver.gd` to `scripts/mission/route_finder.gd` and gained an any-state query (`find`, `next_command`). It still shares no code with the interpreter or the kernel, and tests prove its routes succeed on the real kernel.

**D52. `MissionPlay.score_run` is the single scoring path.**
The live game scores the runner the child just watched; headless evaluation scores a runner it drove itself. Both call `score_run`, so on-screen results and test results cannot drift apart. A runner that is missing, not loaded or still running gives outcome NONE, no stars and no facts.

**D53. Failure messages avoid discouraging vocabulary, by test.**
Child-facing sentences are at most two per text, 80 characters per sentence, 12 letters per word, and never use words such as "wrong", "fail", "error" or "invalid". Placeholders are filled by the game; a missing value stays visible so tests catch it. Hints never cost stars (nothing in scoring reads hint state).

**D54. Run feedback is facts first, words second.**
`RunFeedback.describe` produces a plain `FeedbackMessage` (kind, instruction number, highlight id, suggested block) from the score; `RunFeedback.render` turns it into three lines using the text table. Tests check the facts against an independent plain replay and the words against the language rules.

## 3D direction and phone target (2026-12-16)

**D55. The game is presented in 3D; the simulation is unchanged.**
The deterministic grid kernel, interpreter, missions, scoring and hints stay exactly as they are. 3D is a presentation layer that reads the kernel's records; it never decides outcomes and uses no 3D physics.

**D56. Reference device: Moto g45 5G, Android 15.**
Published specs: Snapdragon 6s Gen 3, Adreno 619, 4 or 8 GB RAM, 720 x 1600 at up to 120 Hz. It is treated as the LOW-END reference. Frame rate is capped at 60 FPS. Performance budgets are hypotheses until a benchmark scene runs on the phone.

**D57. Open decisions D26, D27 and D36 keep their defaults; haptics stay off.**
Single block selection (D26), a newly added block or Repeat becomes active and selected (D27), and stars combine across replays (D36) are confirmed by the owner. The app requests no VIBRATE permission.

**D58. The first build shows a build check screen, not a game screen.**
`scenes/devcheck/device_check.tscn` is the main scene until the real start screen exists. It proves on the phone itself that data files were packed into the build and that the real logic (campaign, scoring, feedback, hints) runs there. The earlier Pip demo stays one tap away.

**D59. Debug builds use a throwaway key made on every run; the preset template is committed, the preset is not.**
`tools/android/export_presets.cfg.template` holds no secrets and is copied to the git-ignored `export_presets.cfg` by the workflow (keeps D13). Because each build has a new debug key, the old app must be uninstalled before installing a new build. Release signing uses protected secrets later and is never committed.

## First playable 3D build (2026-12-16)

**D60. The game uses the Compatibility (OpenGL ES 3) renderer on every platform.**
It is the lowest-risk choice for a low-end phone (Adreno 619) and the family the sandbox can also draw with, so screens can be checked by eye before they are sent. Revisit after the first speed measurements on the phone.

**D61. The look: bright toy colours, wood and metal, sharp bevelled edges (owner's choice).**
Everything is built from bevelled boxes and a few primitives, with vertex colours for depth (darker near the ground) and two generated textures (wood planks, brushed steel). No real shadows yet: a soft blob under Pip stands in (cheaper on a phone).

**D62. One tilted camera, fitted to the map.**
A fixed 64 degree view from the south, with the distance computed for each map and screen shape so the whole map is always visible with a margin. Tests check this on five screen shapes for every mission, using the engine's own projection.

**D63. Tap to add; dim, do not disable, when a block cannot be added.**
Blocks are added with a tap; drag and drop comes later. When the program is full the block is dimmed but still tappable, so the tap can explain why (a greyed, dead button tells a child nothing). Only a running program locks the controls. Every tap target is at least 60 units tall on the 720-unit canvas.

**D64. All sounds are made by code and are tested as numbers.**
Short, quiet, warm blips; a motor hum that loops without a click and whose pitch follows Pip's wheel speed; a mute button. They still need listening to on the phone.

**D65. The playable slice came first, ahead of the 3D spike and the Programming Bench phases.**
The owner's feedback on the diagnostic build made visible, playable progress the priority. `GameSession` holds all play rules so the screen stays thin and every rule is tested without drawing anything.

## The blank picture on the first phone (2026-12-19)

**D66. The 3D yard is drawn straight into the main window, with no sub-window, no anti-aliasing setting and no sky.**
The owner's recording showed the new game screen working (buttons, sound) but the 3D picture area completely empty on the Moto g45. The sandbox, which draws in software, had shown it fine. The cause is not confirmed; the three likeliest suspects (the sub-window with anti-aliasing, the sky with reflections, the container around the sub-window) were removed together. A frustum camera lets the picture sit in just the area beside the controls.

**D67. The game checks its own picture and never stays blank.**
A short while after start it samples the picture area of the screen. If it sees only the plain background twice, it switches to a flat 2D picture of the same yard that needs no 3D support. A healthy picture ends the checks; a screen that cannot be read changes nothing. Threshold: at least 10 percent of sample points must differ from the background.

**D68. An info button shows what the phone is doing.**
It lists the renderer, graphics chip, window and screen size, the picture checks and the camera. A screenshot of it lets the cause be found without a cable or a log.

**D69. Device gate: nothing visual is "done" until it is seen working on the phone.**
Pictures drawn in the sandbox count as "looked at", not "verified on device". Every release step ends with the owner's screen recording from the Moto g45, and reports keep the two lists apart.

## R1: it feels great (2026-12-19)

**D70. Feel code watches the simulation and never changes it.** Particles, camera, body motion, music and confetti read the kernel; no result, star or hint depends on them.

**D71. Effects use exact solutions where they exist.** Springs and particle flight are solved in closed form (with a series for tiny drag), so a slow frame cannot make anything explode or drift.

**D72. Quality follows the 95th-percentile frame time, with hysteresis.** Automatic choice never goes above Mid; shadows (High) are chosen by hand and are switched off again if the picture check sees a blank screen.

**D73. All music is generated on the device in small chunks.** No audio files; a few seconds of work spread over frames so start-up never freezes.

**D74. A celebration must be seen.** Confetti is also drawn in front of the results panel.

**D75. Reduced motion is a first-class switch.** It removes particles, shake, camera motion and confetti.

**D76. The program is drawn by its own board, not by containers.** Layout is a pure function; tiles glide to it, so gaps can open under a finger and tests can check the geometry.

**D77. A finger aims at the layout without the gap, half a row above itself.** The targets never move because of the gap, so the marker cannot flicker.

**D78. A held tile is at most 240 wide and shrinks over the bin,** so it never hides where it is going.

**D79. A vertical pull on a long program scrolls; holding still or pulling sideways picks up.** A cancelled touch never edits.

**D80. The execution cursor shows movement, a rim and a pointer, not colour alone,** and holds through the one tick between two commands.

**D81. Interface surfaces are painted from maths into nine-patch textures; no shaders.** One bundled font (Fredoka 600, SIL OFL, licence shipped in the app).

**D82. Yard detail stays inside the draw budget:** one hardware mesh and one baked contact-shadow mesh (10 draws, under 3,000 triangles).

**D83. One JSON save at `user://save.json`, written as tmp, spare, then rename.** Loading tries the file, the tmp, then the spare. A save from a newer version is never overwritten.

**D84. Nothing in a save file is trusted.** Each entry is checked alone; programs go through the normal parser and mission rules.

**D85. Save at once on every edit, star, setting and mission change.** No autosave timer and nothing to lose on a kill.

**D86. No migration code yet: version 1 is the first.** Version 2 must add a step from 1 and a test with a real version 1 file.

**D87. "Start over" sits behind a multiplication question in a fixed rotation and a second confirm.** It is friction, not security. It keeps settings.

**D88. An app shell owns the session, save and sound; the mission screen is one page inside it.** Pages are rebuilt on each visit, so they never show stale progress.

**D89. The world map is drawn flat, not in 3D, until the 3D picture is verified on the phone.** A blank map would be a dead end.

**D90. Mission N+1 opens when N is finished. Paints open at 3, 6, 9, 12 and 15 stars.** Fixed, never random, never lost except by a grown-up's "Start over".

**D91. The grown-ups area holds sound, privacy, support, licences and start over.** Support names no address because none has been decided.

**D92. Pip lives in a corner under the picture: a drawn face and a speech bubble.** It does not depend on the 3D picture.

**D93. Pip's lines take turns in a fixed order, and a long pause gets one gentle nudge only.** No randomness, no nagging.

**D94. A first win gets the story line; a replay does not.** Mission 5 leads to a finale page.

**D95. With large text and a message showing, the palette shrinks to one row of icons.**

**D96. Fifteen missions, one world, shown as three yards of five.** The PRD's first five are unchanged.

**D97. Several missions may practise one concept.** The journal holds one card per idea.

**D98. New maps are generated from a drawn path and proved first** (`tools/make_missions.py`): shortest program, loop really needed, bolt never a detour. The engine then replays each reference.

**D99. Time Lab replays the kernel's action records on a flat top view.** It cannot disagree with the game and does not depend on the 3D picture.

**D100. A guess is never scored.** Pip says whether it matched. A changed program clears the guess and the recording.

**D101. A child's yard is built into an ordinary mission and must pass the same proof** (bolt and flag reachable, reference wins in the engine) before it can be played.

**D102. The Free Yard earns no stars and does not move the campaign place.** It is open from the start.
