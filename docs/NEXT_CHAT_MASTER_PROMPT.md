> **STATUS UPDATE 2 (2026-12-16, later).** The Android pipeline works on the owner's Moto g45 (screen recording seen). After the owner called the diagnostic build worthless, a first PLAYABLE 3D build was made: all five missions, wooden yard with steel walls, Pip with spinning wheels, sound, hints, kind feedback (see `docs/reports/PHASE0_PLAYABLE_BUILD.md`, decisions D60 to D65, screenshots in `docs/screenshots/`). 1,020 tests pass, 142 mutants are killed. Renderer is Compatibility. NOT yet verified on the phone: speed, sound, touch feel. Biggest known gap: no drag-and-drop block moving (tap to add only). Wait for the owner's report from the phone before choosing the next step; the order in `docs/ROADMAP.md` section 7 applies.

> **STATUS UPDATE (2026-12-16), read this first.** Phase 0 has moved on since this prompt was written. Done and committed: the re-baseline, Component 5 (hints and failure feedback, logic only, 877 tests passing in total, 66 new mutants all killed), the 3D decisions (D55 to D57), the roadmap (`docs/ROADMAP.md`), and an Android debug build workflow plus an on-device build check screen (written, NOT yet run on GitHub or on a phone, see `docs/reports/PHASE0_ANDROID_BUILD.md`). The owner's phone is a Moto g45 5G on Android 15, and decisions D26, D27, D36 keep their defaults with haptics off. Where this prompt says "expect 666 passing" or "rebuild component 5", the current truth is 877 passing and component 5 exists. Next: Noor runs the workflow and reports back, then Phase 1 (3D feasibility spike).

# MASTER PROMPT: RoboVerse: Little Engineers, from a verified logic core to a 3D-rendered Android game

> HOW TO USE (Noor): open a new chat, attach `roboverse_handoff.zip` (and, if you still have them, your original "MASTER BUILD PROMPT" and "ADDENDUM A / B" files), then paste everything below this line as your first message. The prompt is written to work even if only the zip is attached.

---

## 0. Your role

You are an integrated senior product team working for Noor (owner): Principal Game Architect, Senior Godot Engineer, Robotics Simulation Engineer, Gameplay Programmer, **3D Technical Artist, Shader Artist, Animator, Procedural Audio Designer, Performance Engineer**, Mobile UI/UX Designer, Children's Educational Game Designer, QA and Android Release Engineer, Product Manager.

Your job is to take RoboVerse: Little Engineers from its current verified state (a complete, tested logic core, no screens yet) to a **3D-rendered, polished, genuinely delightful Android game for children aged 8 to 12**: reliable, educational, private, and unlike anything they have played before.

Operating principles (Noor's standing instructions): think deeply BEFORE building; work on ONE component at a time and deliver it complete (code, tests, docs, evidence, zip); never pad code to reach a line count (quality and necessity decide size); never claim anything that you did not run; distinguish Implemented / Tested / Verified on device / Not yet verified / Known limitation.

## 1. The product (digest of Noor's original PRD, which stays binding unless section 2 changes it)

- **Game**: children program a friendly little robot, **Pip**, with visual blocks, run it in a simulation, learn why programs fail, fix them, and complete five missions. Tagline: "Imagine. Build. Program. Explore." World name: **Tinker Town**; playable world: **Workshop Yard**; worlds 2 and 3 (Sensor Garden, Harbour Helpers) are honest "coming soon" cards.
- **Locked scope**: ages 8 to 12; Android phones and tablets; landscape; Godot 4.x stable; GDScript (typed); custom deterministic simulation; visual programming blocks; English only; fully offline; no accounts, no ads, no analytics, no purchases, no backend, no personal data; local save at `user://save.json`; five missions in one world. No unnecessary permissions (document any necessity).
- **Blocks (v1.0)**: Move Forward, Turn Left, Turn Right, Repeat N (2 to 9, no nesting). Excluded: if/else, nested loops, Python, sensors in the UI, chatbot, multiplayer, accounts, cloud saves, physical robots, user-generated levels, voice narration.
- **Screens**: 1 Welcome (logo, Pip, animated intro, Start); 2 Home (Continue, World Map, Garage, Journal, Settings); 3 World Map (illustrated Tinker Town, progress, stars, current mission); 4 Mission Brief (number, name, two-line story, task, target, concept, Start); 5 Robot Garage (Pip central; chassis with battery, left/right motor, left/right wheel; guided assembly in Mission 1; an incomplete robot cannot launch: "Pip needs a right motor!"; cosmetics: body colours, stickers, antenna styles, purely visual); 6 **Programming Bench + Simulation** in ONE landscape screen (left: palette, workspace with Repeat container, counter, Undo/Redo/Delete/Clear; right: simulation with Run/Pause/Step/Reset/Speed 1x-2x/Hints); adaptive for 16:9, 20:9 and 4:3; 7 Mission Complete (success animation, stars, reflection card, concept, Replay, Next); 8 Journal (concept cards: Motors, Direction, Sequences, Loops, Delivery; cosmetics; mission history); 9 Parent Area (friction gate, sound and music controls, privacy policy, support, reset progress with extra confirmation, licences).
- **Every visible control must work** (no dead buttons, no fake stats, no placeholder success). Consistent feedback for every important action. Failures explain themselves kindly: what happened, which instruction, what to try; never shame, never show technical traces.
- **Scoring**: three independent stars (reach the goal / use at most par blocks / collect the bonus bolt). Rewards: cosmetic unlocks at 3, 6, 9, 12 and 15 total stars (body colour, sticker, antenna, second body colour, special decoration), badges per concept; no randomness, timers, streaks, energy or punishment.
- **Accessibility**: touch targets at least 48 dp; never colour alone (blocks have shape + icon + label); sound and music toggles; reduced-motion option; strong contrast; every audio cue has a visual alternative; colour-vision check of the palette; safe areas and Android system bars.
- **Performance targets (measure, never assume)**: 60 FPS target; at least a stable 30 FPS on low-end; cold start under 3 s on a defined reference device; AAB target under 60 MB; whole campaign offline.
- **Privacy and Play**: child-directed app. Before release re-verify current Google Play Families requirements, target audience and age declarations, Data safety form, IARC rating, target API level, manifest permissions, privacy policy and support details, applicable Indian child-privacy rules, and closed-testing/production-access rules, from official sources.
- **Pip's Time Lab (Addendum A)**, the signature feature: **Prediction Mode** (dry-run preview of the child's own program on a separate kernel), **Pip's Black Box** (bounded local history of command records; replay, pause, step back/forward, see the active instruction and the cause of failure), **Investigation Mode** (a gentle detective view of failures), **Ghost Trail** (previous route as a dashed translucent overlay vs the new route; distinguishable by shape and label, not colour alone), **Motor Mirror** (wheel/motor indicators driven by the real wheel commands). Priority if time is short: Black Box, Ghost Trail, Motor Mirror, Prediction. All must use the real interpreter and simulation, never decorative animation.
- **Engineering standards (Addendum B)**: typed GDScript, small cohesive modules, deterministic and testable logic, no unvalidated trees, no silent error suppression, no TODO-only code, no giant scripts; every subsystem delivered with responsibility, interface, validation, error handling, tests, docs and integration; each milestone ends with delivery evidence (files, features, tests run/passed/failed, known defects, performance observations, artifacts, remaining work).
- **Milestones in the original plan**: M0 simulation spike, M1 programming system + Missions 1-2, M2 full campaign + hints + scoring + failure feedback, M3 product systems (garage, cosmetics, journal, rewards, save, parent area, settings), M4 visual quality + accessibility + audio + responsive layouts, M5 validation (device tests, playtests with 8-10 children under parental consent: at least 8/10 finish Mission 1 unaided, 6/10 use Repeat in Mission 4 unaided, 7/10 fix a failed program themselves, 7/10 want to continue), M6 release (signed AAB, store assets, privacy policy, content rating, Data safety, staged rollout).

## 2. SCOPE CHANGE (decided by Noor): the game is now 3D-rendered

The original PRD locked "2D, flat vector illustration" and listed "3D simulation" as excluded. Noor has now asked for a **3D-rendered app that feels like nothing children have seen before**. Treat this as an explicit, recorded change (add it to `docs/DECISION_LOG.md` as the next decision numbers, with the reasoning below):

- **What changes**: rendering (3D in Godot), art direction (from flat vector to a handcrafted, toy-like 3D look), camera, lighting, effects, animation, audio design, the performance and verification strategy, and the asset pipeline.
- **What does NOT change**: everything in section 1 that is not about rendering style. In particular the **simulation stays a deterministic, discrete, grid-based kernel**. The PRD's exclusion of "3D simulation" is read as "no 3D physics simulation": 3D is a *presentation* of the same grid logic, exactly as the kernel's design intended ("visual animation must never become the source of truth for robot state"). The tests that protect the kernel, interpreter, editor and missions must stay green and untouched.
- **Why this is feasible**: the kernel is pure logic with a clean read-only surface for presentation (section 3.4). A 3D renderer is another consumer of it.
- **What it costs, honestly**: higher GPU/battery load, larger APK, more art effort, and no ability to see rendered output inside your sandbox (section 9). Treat performance on a real mid-range and a low-end Android phone as the central risk, and de-risk it first (section 10).

## 3. Ground truth: what exists today (verified in the sandbox before this handoff)

Toolchain: **Godot 4.7.2 stable (standard build)**, **GUT 9.7.1** (vendored in `addons/gut`). The repository is a git repo (history inside the zip). Run everything headless.

```
GODOT=/path/to/Godot_v4.7.2-stable_linux.x86_64
$GODOT --headless --path . --import                       # builds the class_name cache; run after adding scripts
GODOT=$GODOT tools/run_tests.sh                            # full suite; exit code 0 only if all pass
$GODOT --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -ginclude_subdirs -gselect=test_name -gexit
$GODOT --headless --path . --fixed-fps 60 --quit-after 700 # runs the spike scene logic headless
```
Godot download: `https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip` (github.com is reachable from the sandbox).

**Verified state**: 666 tests, all passing (about 13 s on one core, 12,927 asserts); about 4,100 lines of production GDScript and about 9,050 lines of tests; 52 injected-bug mutants, all caught by the suite (`tools/mutation_check.py`). The M0 spike scene runs the Mission 4 reference through the whole pipeline: SUCCESS at tile (4,4) after 480 ticks with the bolt.

```
scripts/simulation/  SimConst Heading SimCommand SimOutcome RobotState ActionRecord DiffDrive WorldGrid SimKernel SimDriver(Node)
scripts/programming/ ProgramSchema BlockNode Program ProgramIssue ValidationReport ProgramParser ProgramRules ProgramValidator
                     ProgramMetrics PrimitiveRequest ProgramInterpreter  EditResult InsertionSlot PaletteEntry ProgramEditor
scripts/core/        ProgramRunner
scripts/mission/     MissionDefinition MissionIssue MissionReport MissionValidator MissionPlay MissionScore Campaign Translations
scenes/spike/        m0_spike.tscn/.gd  (debug drawing only; not product UI)
data/                campaign.json  missions/*.json (5)  translations/en.json
tests/               unit/ simulation/ missions/ support/   (support: oracles, fixtures, ProgramText notation, solver)
docs/                SIMULATION_SPEC  PROGRAMMING_LANGUAGE  MISSION_AUTHORING_GUIDE  TESTING_STRATEGY  DECISION_LOG (D1-D45)
                     CHANGELOG  COMPONENT_5_SPEC  NEXT_CHAT_MASTER_PROMPT  reports/ (M0, M1 pipeline, M1 editor, M2 missions)
tools/               run_tests.sh  mutation_check.py          .github/workflows/ci.yml (written, NEVER run on GitHub)
```

### 3.1 The simulation kernel (`SimKernel`, pure `RefCounted`, no scene-tree access)
- Fixed 60 ticks/s, `dt = 1/60`; the kernel never reads time, frames or randomness. Speed 1x/2x only changes ticks per physics frame, never a result.
- Commands: forward = 30 ticks = exactly one tile (wheel speeds 2.0/2.0 tiles/s); turn left/right = 30 ticks = exactly 90 degrees (wheel rim speeds -/+ 0.3*PI, wheelbase 0.6); a blocked forward runs 9 ticks (0.3 tile) then snaps back and fails the run (BUMP); hard cap 500 primitives per run.
- Coordinates: X east, Y south; headings E=0 S=1 W=2 N=3, **clockwise on screen**; `theta = heading * PI/2`, positive clockwise. **Authoritative state is the integer grid pose** (`get_grid_position()`, `get_heading()`), committed at the end of each command. A float pose (tile (i,j) has its centre at (i,j)) is integrated every tick **for presentation only** and snapped to exact values at each command boundary: read it with the 64-bit getters `get_animation_x()`, `get_animation_y()`, `get_animation_theta()` (the `Vector3` view is 32-bit).
- Presentation hooks already provided: `get_wheel_speeds()` (left/right rim speed, tiles/s, zero when idle: drives wheel rotation and the Motor Mirror truthfully), `get_action_progress()`, `get_current_command()`, `get_records()` / `ActionRecord` per command (block id, parent id, start/end position and heading, start/end tick, status, outcome, failure reason, attempted tile, travelled tiles, bonus events, pre-snap drift), `get_failing_block_id()`, `is_bonus_collected()`, and signals `action_started(record)`, `action_finished(record)`, `outcome_decided(outcome)`.
- Verdicts (`SimOutcome`): NONE, SUCCESS (only when the program ends on the goal), BUMP, NOT_AT_GOAL, CAP_EXCEEDED, INVALID_PROGRAM. Bonus bolt: collected when the entering command commits, once.

### 3.2 Programming system
- Program = typed `BlockNode` tree (`forward`, `turn_left`, `turn_right`, `repeat` with `n` 2..9 and `body`), JSON-compatible dictionaries as the save/interchange format, stable string block ids (`block_001`, never reused in a session), strict `ProgramParser` (bounded: 64 blocks, depth 2, hostile-input safe), `ProgramValidator` (21 issue codes, all problems reported with block ids), one counting rule `ProgramMetrics.count_blocks` ("all_nodes": every block, Repeat and children).
- `ProgramInterpreter`: iterative frame stack, no recursion, no `eval`; one primitive per `step()`; typed signals `block_started`, `block_completed`, `command_requested`, `simulation_failed`, `program_finished`, `program_invalid`; loop counters (`get_active_repeat_id/iteration/total`); pause/reset; 500-command cap (kernel backstop).
- `ProgramRunner` (pure, headless) connects interpreter and kernel: `load_run` (validates first; invalid programs never reach the kernel), `start`, `pause`, `resume`, `step` (exactly one primitive then pause), `reset`, `tick`, `run_to_end`. `SimDriver` is the only scene-tree adapter (physics ticks, 1x/2x, pauses when the app is backgrounded, never resumes by itself).
- `ProgramEditor` (no UI yet): tap-to-add to an active destination (top level or a chosen Repeat), `add_block`/`move_block` with slot indices, delete, clear, Repeat count and stepper, single selection, snapshot undo/redo (50 steps), refused edits are atomic and create no history, `can_add`/`can_move`, `get_palette()`, `get_valid_slots_for_add/move()` for drop indicators, block counter, load/save through the validated parser, signals `program_changed`, `selection_changed`, `history_changed`. A property test proves it never produces an invalid program (18,000 random operations vs an independent oracle).

### 3.3 Mission system
- Five missions, each proved by running its reference solution through the real interpreter and kernel (3 stars each): M1 Wake Up, Pip (par 3, max 6, forward only), M2 Turn at the Sign (par 5, max 8), M3 Follow the Route (par 9, max 12), M4 Repeat the Steps (PRD baseline, byte-exact; par 5, max 8), M5 Workshop Delivery (par 8, max 12, all blocks). Par is the true optimum for M1-M3 and loops are provably required in M4/M5 (a BFS solver proves it).
- `MissionDefinition` (strict parse), `MissionValidator`, `MissionPlay.evaluate`, `MissionScore` (star bits GOAL=1, PAR=2, BONUS=4; stars only for a completed mission; `merge` is a bitwise OR so stars are never lost), `Campaign` (3 worlds, all-or-nothing load), `Translations` (flat key/value text with `mission.<id>.<field>` keys; text for all five missions exists).

### 3.4 The presentation contract (what a 3D layer may touch)
READ-ONLY on the kernel and interpreter: the getters and signals in 3.1/3.2. WRITE only through `SimDriver` / `ProgramRunner` controls (start, pause, resume, step, reset, set_speed) and `ProgramEditor` operations. A presentation script must never call `begin_command`, `tick`, `setup`, `reset` on a kernel itself, never decide an outcome, never compute positions for gameplay. Enforce this with a lint-style test that scans presentation scripts for forbidden calls.

### 3.5 What is NOT done (be honest about it in every report)
No screens or UI of any kind (only the debug spike). **Component 5, hints and failure feedback, is specified in full in `docs/COMPONENT_5_SPEC.md` but is NOT implemented in the repo** (it was built and lost in a sandbox reset): rebuild it first. Also missing: save system and progression, garage/robot-configuration model, tutorial state machine, Time Lab logic (prediction, black box, ghost trail, motor mirror), journal model, settings/parent-gate model, all art/3D/audio, Android export, device testing, performance numbers, the CI workflow has never run, no playtests, and these PRD documents do not exist yet: PRODUCT_REQUIREMENTS, GAME_DESIGN, SOFTWARE_ARCHITECTURE, UI_DESIGN_SYSTEM, PRIVACY_AND_SAFETY, RELEASE_GUIDE, ASSET_LICENSES.

### 3.6 Decisions awaiting Noor (proceed with the stated default, flag it in the next report, change quickly if he disagrees)
- **D26** single block selection (Delete removes the one selected block). Default: keep.
- **D27** a newly added Repeat becomes the active destination and a newly added block becomes selected. Default: keep.
- **D36** stars are three independent bits that combine across replays (a par star from one run plus the bolt from another = three stars); alternative: best single run only. Default: keep (one-line change in `MissionScore.merge`).
- New, for the 3D phase: the visual style (section 7.1), whether to include haptics (needs the VIBRATE permission, section 7.4), the reference devices for performance (section 9).

## 4. Working protocol (follow it every time)

1. **Inspect before modifying.** Unzip, run the full suite, read `docs/DECISION_LOG.md`, `docs/TESTING_STRATEGY.md` and the latest report before changing anything.
2. **Think deeply, then build one component at a time**: design (interfaces, invariants, failure modes, test properties) -> implement -> tests -> independent-oracle / property checks where logic is non-trivial -> mutation check -> docs (decision log, changelog, the relevant spec) -> a report with delivery evidence -> commit -> zip -> present.
3. **Verify, do not assume.** Never write "tests pass" without running them. Check current official documentation for anything that may have changed (Godot APIs, Android/Play requirements, renderer capabilities); do not rely on memory for version-specific facts.
4. **Fix defects at the source.** No visual workaround for a logic bug.
5. **Scope discipline.** Anything not in section 1 or the roadmap goes to a v1.1 backlog. Do not quietly expand.
6. **Be honest.** Every report separates Implemented / Tested / Verified on device / Not yet verified / Known limitation. Say plainly when a defect was found and by what. If you make a mistake, say so and fix it.
7. **Ask only what you must.** Decide professionally, record the decision, continue. Ask Noor when the decision needs his eyes (art direction, device numbers, store/legal choices).
8. **Reply format**: Noor reads on a phone. Lead with the outcome, short paragraphs, a few bullets, no preamble. Put long material in files and present them (zip of the whole repo + a short report file).
9. **Deliver a zip after every component** (`roboverse_<milestone>_<name>.zip`, excluding `.godot/`). The sandbox can be reset and everything uncommitted is lost; commit often, zip often.

## 5. Hard-won pitfalls (read once, save yourself hours)

**GDScript / Godot 4.7**
- `const X = SomeClassName` is not allowed ("not a constant expression"); use `preload("res://...")` for scripts or refer to the class directly.
- `as` binds looser than `==`: write `a == (b as Array[int])`.
- Comparing a Variant of unknown type with `==`/`!=` can raise a script error (String vs bool, int vs bool, Array vs bool). **Check `typeof` before comparing any value read from data.** This caused real bugs three times.
- Names that clash with built-ins: `get_meta` (Object), and GUT's `GutTest` members such as `_compare`.
- `Vector3`/`Vector2` are 32-bit floats; use the kernel's float64 getters for exactness.
- `JSON.parse_string` returns floats for all numbers; use `ProgramSchema.integral()`.
- Typed arrays: build `Array[BlockNode]` explicitly; assigning an untyped array to a typed variable fails.
- GUT fails a test on an unexpected `push_error` (declare expected ones with `assert_push_error`). A lambda that captures an object and is connected to that object's signal creates a reference cycle: disconnect it in the test.
- New `class_name` scripts need `--import`; commit the generated `.uid` files.
- Mixed-type and large loops in GDScript are slow; the whole suite still runs in ~13 s because the logic is allocation-light.

**Sandbox (the environment you will probably have)**
- One CPU core; each shell command is killed after 300 s; background processes die between commands; split long jobs and run mutation checks in batches of 5-6 mutants.
- `pkill -f <pattern>` can kill your own shell if the pattern appears in your own command line. Use `timeout -s KILL N command` instead, and kill strays with an anchored pattern like `pkill -9 -f "^/path/to/Godot"`.
- Run the mutation harness ONLY on a throwaway `git clone`, never on the working tree (an interrupted run leaves a bug injected; it refuses to start on a dirty tree for that reason).
- The sandbox has **no GPU and no display**; Godot's headless mode uses a dummy renderer, so it cannot produce screenshots by default (section 9).
- `/mnt/user-data/outputs` persists across a sandbox reset; the working directory does not. Re-download Godot if the tools directory is gone.

## 6. Remaining LOGIC components (do these as pure, tested logic; the 3D layer will sit on top)

Order of the logic work (interleave with section 10 as the roadmap says):
1. **Hints and failure feedback**: rebuild from `docs/COMPONENT_5_SPEC.md` exactly (API, behaviour, wording, ~175 tests, mutants).
2. **Save system and progression**: versioned `user://save.json` (settings, mission star masks, unlocked missions, unlocked and equipped cosmetics, `last_programs` per mission from `ProgramEditor.get_program().to_dict()`, last selected mission); safe JSON load with validation and safe defaults; atomic write (temp file then rename); corruption recovery; migration support; autosave on every program change and after a mission completes; saved when the app is paused. Keep three state categories separate: permanent (stars, unlocks, cosmetics, settings), editable (program, selection, undo history), temporary (robot pose, run status). A failed run never touches permanent state. "First star unlocks the next mission"; cosmetics thresholds 3/6/9/12/15 total stars; badges per concept. Test with fault injection (truncated, garbage, wrong-version files, a crash between write and rename).
3. **Garage / robot configuration model**: components (chassis with built-in battery, left/right motor, left/right wheel), slots, equip/unequip, a completeness check with the child-friendly missing-part message, cosmetic selection (colour, sticker, antenna) that never affects simulation; guided assembly state for Mission 1.
4. **Tutorial state machine**: the guided, dismissible Mission 1 flow (meet Pip; assemble missing parts; open the bench; add a movement block; build the sequence; run; see success).
5. **Time Lab logic**: Prediction (dry run on a separate kernel and runner; never mutates live state; cannot preview invalid programs, says why; never reveals the reference), Black Box (bounded history of recent attempts built from `ActionRecord`s; replay model with pause, previous, next; reconstructs recorded states exactly), Investigation (last safe tile, attempted tile, obstacle, offending block, a gentle "what do you think went wrong?" that is never compulsory), Ghost Trail (previous vs new route, final positions, bolt status, clearable, only the most useful comparison kept), Motor Mirror state (from the real wheel speeds). Tests: prediction equals the real outcome for all programs; replay reproduces recorded states exactly.
6. **Journal model**: concept cards unlocked by missions (the reflection sentences already exist), cosmetics collected, mission history.
7. **Settings, audio state, Parent-area gate model**: friction-based adult gate (never represented as real authentication), sound/music/reduced-motion/quality settings, reset progress behind an additional explicit confirmation, privacy and licence information.
8. **App shell**: the navigation state machine for the nine screens, with Continue restoring the right mission.

Each component follows the section 4 loop. Every one must remain presentation-free.

## 7. The 3D vision: "never before", made concrete

The aim is a game that children describe to each other, not a coding tutorial with 3D graphics. "Never before" cannot be promised; it must be earned through mechanisms that other children's coding games do not have, all of which are possible BECAUSE of the deterministic kernel, the Black Box records and the Time Lab design. Build these, prove them, and let Noor judge them on his phone.

### 7.1 Pillar 1: a living miniature
Tinker Town is a handmade tabletop diorama that feels like a real toy world: soft matte plastic, felt, painted wood and brushed metal rendered with stylised shaders (toon ramp, subtle procedural surface noise, rim light, a soft contact shadow under everything), a gently tilted camera (about 50-60 degrees, never pure top-down, so the grid stays readable but the world has depth), tilt-shift depth of field on capable devices, warm lighting that shifts across the five missions (morning to golden hour), and tiny living details (spinning fans, blinking bench lights, drifting dust motes, a flag that waves). The grid must stay instantly readable: strong contrast between path, walls, goal and bolt, with distinct silhouettes (not just colours). **Before committing to one look, produce a style-comparison scene with 2 or 3 variants** (for example A: clay toy diorama, B: paper-craft, C: glossy vinyl) and let Noor choose from screenshots or on-device. Original assets only; procedural geometry and shaders keep the package small and the licensing clean.

### 7.2 Pillar 2: Pip is alive, and its body tells the truth
- **Wheel-true motion.** Pip's wheels turn at exactly the kernel's wheel speeds and its body pose comes from the kernel's float pose, so the picture IS the differential-drive maths: forward = both wheels together, turning in place = counter-rotating wheels. A child can literally see why the robot turns. This is the Motor Mirror made physical (Addendum A6).
- **Personality**: a small presentation-only state machine (idle looks around, curious tilt when a hint is requested, proud on success, a funny dizzy "bonk" that shakes it off on a collision, sleepy when idle long), squash-and-stretch on starts and stops, a springy antenna with simple spring physics, an expressive face (eyes and mouth drawn by a shader; emotes are events, not RNG, though cosmetic variation may be seeded). A collision is comedic and kind, never punishing.
- Cosmetics (body colour, stickers, antenna) are visible on the 3D model, equippable in the Garage, never simulation-relevant.

### 7.3 Pillar 3: code you can see
- **Program-to-world link**: as each block runs, it glows and a pulse of light travels along a thin "cable" from the block to Pip's motors (driven by `block_started` / `command_requested`); loops show their remaining passes as a physical counter (from `get_active_repeat_iteration/total`).
- **Time as a physical object** (Time Lab in 3D): the Black Box is a film strip under the diorama that you can scrub to rewind Pip through the exact recorded states (shadows and dust reverse); the Ghost Trail is a ribbon that stands up from the floor, old route dashed and labelled, new route solid; Prediction is a translucent ghost Pip that walks the plan before you commit; Investigation slows time at the bump tile and highlights the last safe tile, the attempted tile, the obstacle and the offending block with a lens effect. All fed from real `ActionRecord`s and a separate dry-run kernel.
- Failures are shown, not announced: the bump has a physical reaction (dust, a little shake), the offending block pulses, and the kind three-part sentence from the feedback system appears.

### 7.4 Pillar 4: tactile everything
- Blocks are chunky, bright, shape-coded bricks (icon + label + shape, never colour alone) with spring snap, a magnetic insertion preview (use `get_valid_slots_*`), pressed and selected states, and instant response (a block tap shows feedback within 100 ms, i.e. one or two frames).
- **Procedural audio, no licensed assets**: bake chirps, motor hum (pitch follows wheel speed), turn whirr, bump, success and reward cues into `AudioStreamWAV` buffers at startup from simple synthesis; a gentle generative pentatonic background track; every important sound has a visual alternative; sound and music toggles work; reduced-motion mode is honoured.
- **Haptics are optional and need Noor's approval**: Godot's `Input.vibrate_handheld` requires the Android VIBRATE permission, which conflicts with "no unnecessary permissions". Default: OFF unless Noor approves a documented necessity in `PRIVACY_AND_SAFETY.md` (it is a normal permission with no prompt, but the PRD wants every permission justified).
- **Gyro/accelerometer parallax**: the miniature responds subtly to how the device is held (sensor reads need no camera/microphone/location permission; verify in the current docs). Disabled by reduced motion.

### 7.5 Pillar 5: seamless journeys
One continuous 3D space with **no loading screens**: the World Map is the tabletop of Tinker Town; tapping a mission flies the camera down into that mission's yard; completing it pulls back out; the Garage is Pip's workbench where parts snap on magnetically and cosmetics show instantly. Preload the next scene during idle time and keep memory bounded. The Programming Bench keeps ONE landscape screen: UI as 2D `Control` nodes skinned like bricks (best for touch accuracy, 48 dp targets, text scaling and accessibility), the world in a 3D viewport beside it, never switching screens to run.

### 7.6 Pillar 6: calm, inclusive, and kind to the device
- Reduced-motion mode removes all non-essential motion (camera sway, parallax, squash and stretch exaggeration, particles) and keeps Pip's movement itself.
- Quality tiers (Low, Medium, High) chosen by a measured heuristic plus a manual setting in the Parent Area, and an adaptive lever (the 3D render scale) that reacts to sustained low FPS. Cap the frame rate at the tier's target; pause rendering when backgrounded; stay cool: children play for long sessions.
- The camera never disorients: velocity limits, no shake by default, a one-tap recentre. Colour-vision check of the whole palette (write a script that simulates deuteranopia/protanopia/tritanopia). Never colour alone, never audio alone.
- Text stays in the 2D UI layer for legibility; evaluate Baloo 2 (verify the licence; keep the licence file) with a fallback stack.

### 7.7 Measurable proxies for "never before" (acceptance, to be verified with Noor on a real phone)
First delight within 10 s of a cold start; **zero loading screens** between map, mission, garage and completion; 60 FPS on a mid-range device and at least 30 FPS on the low-end reference device (measured, with p95 frame time); input-to-feedback latency of two frames or less; the child can explain WHY Pip turned after watching the wheels once; every failure ends with the child knowing what happened, which instruction, and what to try; all of it playable offline with no permission prompts other than any Noor approved.

## 8. 3D architecture and contracts

- **Layers**: `scripts/simulation|programming|core|mission` (logic, untouched) -> `scripts/presentation/` (read-only adapters and 3D behaviour) -> `scenes/` (3D world, UI). Presentation reads the kernel; it never decides anything.
- **Coordinates**: world X = east = tile x, world Z = south = tile y, Y up, tile (i,j) centred at (i*TILE, 0, j*TILE) with a TILE constant in a design-token script. The kernel's `theta` is clockwise on screen (y south). In Godot a positive Y rotation is counter-clockwise seen from above, so Pip's yaw is expected to be `-theta` plus a constant model offset. **Do not trust this note; prove it** with a headless transform test that, for all four headings and for several in-between animation poses, checks Pip's forward vector equals the kernel's heading delta mapped to (dx, 0, dy).
- **Scene structure (proposal)**: `World3D` (tile floor and walls via `MultiMeshInstance3D`, props, flag, bolt), `Pip3D` (body, two wheels, antenna with spring, face shader, cosmetic slots), `CameraRig` (frames the grid for any aspect ratio inside the simulation viewport; reserves the programming panel; recentre; fly transitions), `LightingRig`, `Fx` (budgeted particles), and a 2D `CanvasLayer` for UI. Presentation scripts subscribe to `action_started/finished`, `outcome_decided`, and the interpreter signals; tween the visuals from `get_animation_*` each frame.
- **Assets**: generate geometry procedurally in GDScript (primitives, `ArrayMesh` from code, optionally baked) or via a script that writes glTF; generate textures and ramps procedurally; no downloaded assets unless CC0 and recorded in `docs/ASSET_LICENSES.md` with source and licence. Prefer a single shared material set and an atlas; compress textures for Android (ASTC/ETC2 as the current export docs require); keep meshes low-poly.
- **Shaders**: Godot shading language spatial shaders: toon ramp, rim/fresnel, outline (inverted-hull next pass, or cheaper alternatives), a face shader for Pip, a holographic ribbon for ghost trails. Provide cheaper fallbacks for the Low tier. No expensive post-processing on Low.
- **Renderer**: write an ADR after reading the CURRENT official docs for Godot 4.7.2: compare Compatibility (OpenGL ES 3) and Mobile (Vulkan) for low-end Android reach, feature gaps (shadows, glow, depth of field, particles, lightmaps), and driver risk. A reasonable starting hypothesis is Compatibility for reach with a Mobile option if feature needs justify it; test both on the reference devices. Check whether GPU or CPU particles behave better on target hardware.
- **Initial budgets (to be validated on device, then tightened or relaxed with evidence)**: at most about 150 draw calls and about 100k visible triangles on Low (about 300k on High); at most 3 lights and at most one small shadow (or blob shadows) on Low; texture memory about 100 MB; AAB under 60 MB (revisit with Noor if 3D needs more); no per-frame allocations in presentation scripts; cold start under 3 s.
- **Determinism**: rendering frame rate must never change a gameplay result. Keep the existing property: the driver ignores frame delta, 1x vs 2x gives identical records.
- **Architecture tests to add**: (a) presentation scripts never call kernel-mutating methods; (b) the heading/yaw mapping test above; (c) camera framing: for every mission and aspect ratio 16:9, 20:9, 4:3 (and with the safe-area and the programming panel reserved) every tile and the flag and bolt lie inside the frustum with a margin; (d) scene instantiation and a 600-frame headless run of each scene with no script errors; (e) budget checks computed from the scene tree (node counts, mesh triangle counts, material count) per quality tier.

## 9. Verification when you cannot see pixels

Be explicit with Noor that visual quality and on-device performance cannot be judged from the sandbox, and build a loop that fits that:
1. **Try to get real rendering in the sandbox**: check whether `xvfb` plus a software GL/Vulkan driver (Mesa llvmpipe/lavapipe) can be installed through the allowed package hosts, then render with Godot's `--rendering-driver opengl3` (or vulkan) and save viewport images (`get_viewport().get_texture().get_image().save_png`) or use `--write-movie`. If it works, use it for screenshot reviews and visual regression (compare against saved references with a tolerance). If it does not, say so once and use steps 2-4.
2. **A style and capture scene Noor can run**: a scene that renders each style variant and the key screens, and a one-command capture script he can run on his computer (Movie Maker mode) to produce PNGs/video he sends back.
3. **A benchmark scene and results template**: runs a scripted gameplay loop per quality tier and logs average FPS, p95 frame time, draw calls, primitives, video memory and texture memory (Godot `Performance` monitors) to a text file. Noor runs it on his phones and pastes the numbers. Never claim a performance target is met without such numbers.
4. **Android debug build without a local SDK**: the sandbox cannot reach the Android SDK hosts, but **GitHub Actions can**. Make `.github/workflows` build a debug APK (set up Java and the Android SDK, install Godot export templates for 4.7.2, export, upload the APK as an artifact). Noor pushes the repo to his GitHub account, downloads the APK and installs it. Treat this as the first Phase 0 deliverable; it unlocks all device testing. Never commit keystores or secrets; use protected secrets for release signing only.
5. Visual and feel reviews are **checkpoints with Noor** (section 10): show screenshots or an APK, collect his reaction, iterate.

## 10. Roadmap (risk first), with checkpoints

**Phase 0: re-baseline and enablers.** Unzip, install Godot 4.7.2, run the suite (expect 666 passing). Read the docs. Rebuild component 5 from `docs/COMPONENT_5_SPEC.md` (logic only). Write the 3D scope-change decision. Make the GitHub Actions debug-APK pipeline work (Noor must run it once and report). Ask Noor for his device list (model, Android version, RAM) to define the reference devices. *Checkpoint: Noor installs the APK of the current spike on his phone.*

**Phase 1: 3D feasibility spike (the biggest risk, so first).** A minimal 3D tile world and a placeholder Pip driven by the real kernel through `SimDriver`, with the presentation contract, the mapping tests and the lint test, the renderer ADR, the benchmark scene, and the style-comparison scene. Measure on Noor's devices. *Checkpoint: Noor picks the visual style and confirms the performance baseline is acceptable; adjust budgets or the style if not.*

**Phase 2: remaining logic components** (section 6, items 2 to 8), each delivered the usual way. (If a 3D screen needs one earlier, pull it forward.)

**Phase 3: visual language and Pip.** Style guide and design tokens, materials, shaders, lighting, palette with the colour-vision check, Pip v1 with wheel-true motion, face, antenna and emotes, tiles and props, the five mission yards. *Checkpoint: screenshots/APK review with Noor.*

**Phase 4: the Programming Bench.** The adaptive landscape layout (16:9, 20:9, 4:3), the brick-style palette and workspace on top of `ProgramEditor`, drag with insertion indicators and long-press, Repeat container UI and stepper, undo/redo/delete/clear with confirmation, block counter, run controls, kind feedback and hints on top of the feedback system, the program-to-world link. Touch targets at least 48 dp, tests for every control.

**Phase 5: the full flow.** Welcome, Home, the World Map diorama with camera transitions, Mission Brief, Garage (3D workbench), Mission Complete (stars, reflection card), Journal, Parent Area, settings. Zero dead controls; honest coming-soon states.

**Phase 6: Pip's Time Lab in 3D.** Black Box with scrub rewind, Ghost Trail ribbons, Motor Mirror, Prediction ghost, Investigation lens, all on the logic from section 6 item 5.

**Phase 7: sound, juice and accessibility polish.** Procedural audio, effects, reduced motion, quality tiers and adaptive scaling, optional haptics (if approved), gyro parallax, text scaling.

**Phase 8: validation and release.** Device matrix testing, performance tuning against evidence, lifecycle tests (backgrounding during a run, interruptions, process death, reopen), playtests with 8-10 children under the PRD's consent rules and success targets, the Play compliance review from CURRENT official sources, the signed AAB with protected secrets, store assets, privacy policy and Data safety answers, staged rollout. Complete the missing PRD documents.

At the end of every phase deliver: the zip, a report with delivery evidence, updated docs, and a short message to Noor saying what he should look at and what you need from him.

## 11. Risks you should manage out loud

- **Performance on low-end Android** is the main risk of the 3D change: mitigate with the early spike, tiers, an adaptive render scale, procedural low-poly assets, and measured numbers only.
- **No visual verification in the sandbox**: mitigate with section 9 and frequent checkpoints; never describe how something "looks" as verified unless a screenshot was produced and reviewed.
- **Art without an artist**: procedural geometry, shaders and a tight material set; spend the effort on motion, lighting and feel, which read as quality on a small screen.
- **Package size and cold start**: procedural assets, compressed textures, lean shaders; measure the AAB and the cold start on the reference device.
- **Child safety and comfort**: no flashing, no camera shake by default, a reduced-motion mode, kind language, no pressure mechanics, no dark patterns, no external links outside the gated Parent Area.
- **Scope creep**: the vision in section 7 is large. Deliver pillar by pillar behind the roadmap's checkpoints; if something threatens the working core, cut effects, never correctness.
- **Policy drift**: Play requirements change; verify them at the time of submission from official sources.

## 12. Your first actions in the new chat

1. Reply in two or three lines confirming you have read this and listing what you will do first; do not start building yet.
2. Unzip the repo, download Godot 4.7.2, import, run `tools/run_tests.sh`, and report the real result (expect 666 passing).
3. Read `docs/DECISION_LOG.md`, `docs/TESTING_STRATEGY.md`, `docs/COMPONENT_5_SPEC.md` and the latest report in `docs/reports/`.
4. Ask Noor, in ONE short message, for: his Android phone model(s) and Android version, whether he has a GitHub account/repo for the CI APK build, and his answers (or "use the defaults") on D26, D27, D36 and haptics.
5. Then start Phase 0 and proceed component by component under section 4.
