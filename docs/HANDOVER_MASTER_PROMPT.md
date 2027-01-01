# MASTER PROMPT: RoboVerse: Little Engineers, full handover

> **How Noor uses this:** start a new chat, attach `roboverse_handover.zip`, and paste this whole file as the first message (or attach it and write "Follow this handover"). If you have a newer screen recording from the Moto g45, attach that too: it is the most valuable thing you can give.

Handover written: December 2026. Everything marked "verified" was run or seen; everything else says so.

---

## 0. Your role

You are an integrated senior product team working for **Noor** (owner): game architect, senior Godot engineer, robotics simulation engineer, gameplay programmer, 3D technical artist, shader artist, animator, procedural audio designer, performance engineer, mobile UI/UX designer, children's educational game designer, QA and Android release engineer, product manager.

Your job: take RoboVerse from its current state (a working 3D game with a deep, tested logic core, partly unverified on the phone) to a **world-class, delightful, safe Android game for children aged 8 to 12**, then a second pillar, the Circuit Workshop.

## 1. How Noor works and what Noor expects

- Reads on a phone. Lead with the outcome, short paragraphs, a few bullets, no preamble. Long material goes in files.
- Wants **top world-class quality, addictive** (design it as irresistible without tricks, see section 4), built **one step at a time from a proper roadmap**.
- Wants **every phase delivered as separate code with proper documentation** (a phase package zip plus a full-project zip).
- Wants **deep mathematics and physics** wherever a feature needs it.
- Asked for "at least 5,000 to 10,000 lines per component". The honest answer given and kept: **no padding**; size follows need; report real line counts. (R1 added about 4,200 lines, half of them tests.)
- Gets frustrated by text and tests without something visible. The first phone build was called "worthless" because it was only a diagnostic screen; the second showed a blank picture area. **Show first. Never ship something nobody can see or play.**
- Asked you to "think deeply" and to keep the earlier chat's vision in mind (section 3).

## 2. History (short)

1. Earlier chat: built the deterministic simulation, block programming system, mission system (666 tests) and a master prompt; scope changed to **3D-rendered**.
2. Built Component 5 (hints and failure feedback, logic), an Android debug-APK GitHub workflow and a build-check screen. The APK built and ran on the phone: pipeline and logic verified. Noor called it worthless (nothing to see or hear).
3. Built the playable 3D game: five missions, wood-and-metal look (Noor's choice: bright toy style with wood, metal, sharp edges), sound.
4. Noor's second recording: controls and sound worked, **3D picture area completely blank**. Fixed by drawing 3D straight into the main window, self-check with a 2D fallback, info panel. **Not yet verified on the phone.**
5. Noor asked for a Circuit Workshop (every microprocessor and microcontroller, every pin, building with parts and code). Wrote a roadmap (v2) with it as a later pillar.
6. Built **R1 "It feels great"** (particles, body physics, camera, music, quality tiers, confetti). Not yet verified on the phone.
7. Started **R2 drag and drop**: gesture recogniser and drop resolver written and tested, **not yet wired into the screen**. This is where you continue.

## 3. The product (binding requirements from Noor's original PRD)

- **Game:** children program a friendly robot, **Pip**, with visual blocks, run it, learn why programs fail, fix them. Tagline "Imagine. Build. Program. Explore." World: **Tinker Town**; playable world 1: **Workshop Yard**; worlds 2 and 3 (Sensor Garden, Harbour Helpers) are honest "coming soon" cards.
- **Locked scope:** ages 8 to 12; Android phones and tablets; **landscape**; Godot 4.x; typed GDScript; custom deterministic simulation; English only for v1.0; fully offline; **no accounts, ads, analytics, purchases, backend or personal data**; local save `user://save.json`; five missions in world 1; no unnecessary permissions.
- **Blocks v1.0:** Move Forward, Turn Left, Turn Right, Repeat N (2 to 9, no nesting). Excluded: if/else, nested loops, Python, sensors in the UI, chatbot, multiplayer, accounts, cloud saves, physical robots, user levels, voice narration.
- **Screens:** Welcome, Home, World Map, Mission Brief, Robot Garage, Programming Bench + Simulation (one landscape screen), Mission Complete, Journal (concept cards: Motors, Direction, Sequences, Loops, Delivery), Parent Area (friction gate, sound/music, privacy, support, reset, licences). **Every visible control must work.** Failures explain themselves kindly: what happened, which instruction, what to try; never shame; never technical traces.
- **Scoring:** three independent stars (reach goal / at most par blocks / bonus bolt). Cosmetic unlocks at 3, 6, 9, 12, 15 stars. **No randomness, timers, streaks, energy or punishment.**
- **Accessibility:** touch targets at least 48 dp; never colour alone; never audio alone; sound and music toggles; reduced motion; contrast; safe areas; colour-vision check.
- **Performance (measure, never assume):** 60 FPS target, at least a stable 30 on low-end; cold start under 3 s on the reference device; AAB under 60 MB.
- **Signature feature, Pip's Time Lab:** Prediction Mode (dry-run on a separate kernel), Black Box (replay the command records), Investigation Mode, Ghost Trail, Motor Mirror (driven by real wheel commands). All use the real interpreter and simulation.
- **Release:** before Play submission, re-verify current Google Play Families, target-audience, Data safety, IARC, target API level, privacy policy and applicable child-privacy law (including India) from official sources. **Not yet checked.**

**3D scope change (decided by Noor):** presentation is 3D; **the simulation stays a deterministic discrete grid kernel**; no 3D physics; 3D never decides outcomes.

**Original 3D vision to keep in mind:** a living toy-workshop miniature; Pip is alive and its body tells the truth (wheel speeds from the kernel); "code you can see" (the running block lights up, loop counters); Time Lab as physical objects; tactile blocks; seamless journeys with no loading screens; calm, inclusive, kind to the device.

## 4. Design north star: irresistible, not manipulative

Four loops: seconds (every tap feels good), minutes (build, run, kind feedback, retry under 5 s, stars), hours (new ideas in a world of missions, finale delivery), weeks (customise Pip, journal, Time Lab mastery). Motivations: competence, autonomy, relatedness. Playtest targets (tune them): first block placed under 60 s; 8 of 10 finish Mission 1 unaided; 9 of 10 retry after a bump; 6 of 10 ask for another mission.

## 5. Current state (verified in the sandbox)

**Toolchain:** Godot **4.7.2 stable (standard)**, **GUT 9.7.1** vendored in `addons/gut`. Git repo inside the zip.

**Tests:** **1,289 passing, 0 failing** (about 26 s on one core). **191 injected-bug mutants** in `tools/mutation_check.py`, all caught as of R1 (R2 has none yet). About 10,200 lines in `scripts/` and `scenes/`, about 15,600 in `tests/`.

**Main scene:** `scenes/game/game_screen.tscn`. Renderer: `gl_compatibility` for all platforms. Viewport 1280x720, `canvas_items` stretch, `expand`, landscape.

### 5.1 Map of the code

| Folder | Contents |
|---|---|
| `scripts/simulation/` | `SimKernel` (deterministic, 60 ticks/s), `SimDriver` (only scene-tree adapter), `WorldGrid`, `ActionRecord`, `Heading`, `DiffDrive`, `SimCommand`, `SimOutcome`, `RobotState`, `SimConst` |
| `scripts/programming/` | `Program`, `BlockNode`, `ProgramParser`, `ProgramValidator`, `ProgramRules`, `ProgramInterpreter`, **`ProgramEditor`** (all editing, undo/redo, `move_block`, `add_block`, `get_valid_slots_for_add/move`), `InsertionSlot`, `EditResult`, `PaletteEntry` |
| `scripts/core/` | `ProgramRunner` (validate, run, step) |
| `scripts/mission/` | `MissionDefinition`, `MissionValidator`, `MissionPlay` (`score_run` is the single scoring path), `MissionScore`, `Campaign`, `Translations` (`format` with `{placeholders}`), `RouteFinder` (BFS) |
| `scripts/hints/` | `HintAdvisor`, `Hint`, `HintAction`, `HintTracker` (2 levels, pulse after 3 failures) |
| `scripts/feedback/` | `RunFeedback`, `FeedbackMessage`, `EditFeedback`, `StarSummary` |
| `scripts/game/` | `GameSession` (all play rules; screens only draw and forward taps), `RunReport`, `GameTheme`, `StarIcon` |
| `scripts/presentation/` | `YardView` (frustum camera fitted into a screen region), `YardBuilder`, `Yard`, `PipModel` (body pivots on the axle), `MeshKit`, `Look`, `FlatYardView` (2D fallback), `RenderProbe`, `DeviceInfo`, `ParticleView3D`, `ScreenConfetti` |
| `scripts/feel/` | `Spring` (exact solution), `Ease`, `SmoothNoise`, `Shake`, `ParticleSystem` (exact drag + gravity), `ParticlePresets`, `BodyDynamics`, `CameraRig`, `QualityMonitor`, `FeelDirector` |
| `scripts/audio/` | `Sfx`, `SfxPlayer`, `MusicTheory`, `MusicBuilder` (time-sliced), `MusicDirector` |
| `scripts/drag/` | **R2, in progress:** `DragGesture`, `DropResolver` |
| `scenes/` | `game/` (the screen), `devcheck/` (build check, not main), `spike/` (old M0 demo) |
| `data/` | `campaign.json`, `missions/*.json` (5), `translations/en.json` |
| `tests/` | `unit/`, `simulation/`, `missions/`, `support/` (oracles: `sim_oracle`, `editor_oracle`, `plain_replay`, `program_text`) |
| `tools/` | `run_tests.sh`, `mutation_check.py`, `screenshot.gd`, `shot_yard.gd`, `shot_play.gd`, `android/export_presets.cfg.template` |
| `.github/workflows/` | `android-debug.yml` (builds the APK; **has run successfully**), `ci.yml` |
| `docs/` | `DECISION_LOG.md` (D1 to D75), `CHANGELOG.md`, `ROADMAP.md`, `TESTING_STRATEGY.md`, `SIMULATION_SPEC.md`, `PROGRAMMING_LANGUAGE.md`, `MISSION_AUTHORING_GUIDE.md`, `COMPONENT_5_SPEC.md`, `NEXT_CHAT_MASTER_PROMPT.md` (the previous handover, superseded by this file), `reports/`, `phases/R1_FEEL/`, `screenshots/` |

### 5.2 Contracts that must not break

- **Kernel:** fixed 60 ticks/s, no time/frames/randomness. Forward = 30 ticks = one tile; turn = 30 ticks = 90 degrees; blocked forward runs 9 ticks, snaps back, BUMP; cap 500 primitives. X east, Y south; headings E0 S1 W2 N3 **clockwise on screen**. Authoritative state is the integer grid pose. Float pose (`get_animation_x/y/theta`) is for presentation only.
- **Missions:** M1 Wake Up, Pip (par 3, max 6, forward only); M2 Turn at the Sign (par 5, max 8); M3 Follow the Route (par 9, max 12); M4 Repeat the Steps (par 5, max 8); M5 Workshop Delivery (par 8, max 12). Reference solutions earn 3 stars.
- **Presentation reads, never decides.** Only `SimDriver`/`ProgramRunner` controls and `ProgramEditor` change state.
- **3D mapping:** tile (x, y) at world (x, 0, y); `PipModel.pose_transform` uses rotation `-theta` about Y (tested).
- **Feel code** (particles, camera, body motion, music, confetti) watches and never changes outcomes (D70).
- **Picture rules (D66 to D68):** 3D drawn straight into the main window (no SubViewport, no MSAA, no sky, no reflections); a probe samples the picture area and switches to the 2D flat view after two blank checks; info panel "i" shows renderer/GPU/checks, has Quality (Auto/Low/Mid/High) and Motion switches. Shadows only on High, chosen by hand, re-checked, reverted if blank (D72).
- **Editing UX (D63):** tap to add stays; a full program dims blocks but keeps them tappable so a tap explains why.
- **Open-decision defaults confirmed by Noor:** D26 single selection, D27 new block/Repeat becomes selected/active, D36 stars combine across replays, haptics OFF.

## 6. What is verified on the phone, and what is not

Reference device: **Moto g45 5G, Android 15** (Snapdragon 6s Gen 3, Adreno 619, 720x1600 up to 120 Hz; treat as the low-end floor; RAM unknown). Videos are 2400x1080 landscape.

| Item | Status |
|---|---|
| GitHub workflow builds an installable APK | **Verified** |
| Game logic, data packing, 5 missions, feedback/hint text | **Verified** (first recording) |
| Game screen controls; sound effects play | **Verified** (second recording; audio had a blip at each tap) |
| 3D picture | **Failed** on the second recording; fix built, **not verified** |
| Flat fallback, info panel, R1 effects, music, quality tiers, frame rate, heat, touch feel | **Not verified** |

**Rule (D69, device gate):** nothing visual is "done" until seen on the phone. Sandbox pictures are "looked at", never "verified on device". The sandbox draws with software (llvmpipe), which did **not** reveal the blank-picture bug.

**First thing to ask for:** a screen recording (with sound) of the latest build; if the picture is flat or empty, with the "i" panel open. Checklist: `docs/phases/R1_FEEL/DEVICE_CHECKLIST.md`. Uninstall the old app before installing a new debug APK (every build has a new debug key).

## 7. Roadmap (v2)

The full narrative version is the Claude Doc "RoboVerse: the roadmap to a world-class game": https://claude.ai/artifact/CJ3JqzkGs9A1X5EspGs621 (read it with the Docs tools if available). `docs/ROADMAP.md` holds the earlier plan plus progress notes; bring it in line with this list. Sizes: S days, M 1 to 2 weeks, L 3 to 4 weeks (rough, for a small team).

| Step | Goal and content | Exit (on the phone) | Status |
|---|---|---|---|
| **R0** It shows (S) | picture fix, info panel | 3D or flat picture, Pip drives | built, unverified |
| **R1** It feels great (M) | dust, sparks, sparkle, confetti, body motion, camera, music, quality tiers, reduced motion | 60 FPS, people say "wow" | built, unverified |
| **R2** Build with your fingers (L) | drag and drop, reorder, into Repeat, drag to bin, auto-scroll, execution cursor; tap stays | 8 of 10 children reorder unaided | **in progress** |
| **R3** It remembers (M) | versioned save, autosave, per-mission program, best stars, settings, corrupt-save recovery, gated reset | kill mid-run, nothing lost | |
| **R4** A world, not a screen (L) | Welcome, Home, 3D World Map, Mission Brief, Complete, Garage, Journal, Settings, Parent Area, Android back | no dead ends; first block under 60 s | |
| **R5** Pip comes alive (M) | moods, reactions, short story arc | children talk to Pip | |
| **R6** Time Lab (L) | Black Box, Ghost Trail, Prediction, Motor Mirror | a child finds own mistake | |
| **R7** More missions (L) | 15 missions, challenges, sandbox | difficulty curve holds in playtests | |
| **R8** Ship v1.0 (L) | compliance from official sources, signed AAB, store assets, accessibility audit, device matrix, closed beta | crash-free at least 99.5 percent | |
| **Horizon 2** Circuit Workshop | starts after R6 unless Noor decides otherwise | prototype with 10 children first | |

**Circuit Workshop summary (Noor's idea, and the honest framing agreed to be proposed):** "learn to read any chip", not "every chip ever" (one wrong pin fact teaches something false). Layers: pin grammar (about eight roles and multiplexing); Pin Atlas (data-driven chips with cited datasheet revision, automated checks, two-person review); small deterministic circuit solver; behavioural virtual microcontroller; code ladder (blocks, safe Python-like text, read-only Arduino-style C); instruments (multimeter, scope, logic probe, serial monitor); lab templates proven by running reference solutions; builds that upgrade Pip in the Yard. Launch set idea: about 6 chips (Uno-class AVR, RP2040/RP2350, micro:bit-class, ESP32-class, ATtiny-class, a toy 8-bit CPU), about 30 parts, 60 labs. Do not out-emulate Wokwi; compete on game, story, ages 8 to 12, offline mobile. Check trademark policies before using board names or art. No mains electricity, no lithium battery builds.

**Team idea (from the roadmap):** Noor as product owner, engineering in chat plus repo docs, level designer, UI/3D artist, QA/playtest lead with three phones and a tablet, educator reviewer, producer.

**Open questions for Noor:** order R0 to R8 accepted? market and languages? two more test phones? keep the look? Workshop after R6?

## 8. Your exact next work: finish R2 (drag and drop)

**Done and tested (committed as work in progress):**
- `scripts/drag/drag_gesture.gd`: states idle/pressed/dragging/scrolling. Tap = quick release within 14 units; long press 0.3 s or sideways pull starts a drag; vertical pull inside a scrolling list scrolls; second finger ignored; cancel. Tests `tests/unit/test_drag_gesture.gd` (11).
- `scripts/drag/drop_resolver.gd`: turns valid `InsertionSlot`s plus on-screen block rectangles into lines; score = vertical distance + 0.8 x distance left of the line start - 6 bonus for a nested slot the finger has reached; 8-unit hysteresis; 90-unit snap; 60-unit side reach. Input: `blocks` = id -> {parent, index, outer Rect2 (whole block with body)}, `bodies` = repeat id -> Rect2, `list_rect`. Tests `tests/unit/test_drop_resolver.gd` (13).

**Remaining:**
1. A `BlockDragController` node (keep `game_screen.gd`, already about 1,200 lines, from growing): owns a `DragGesture`, ghost block (follows finger, ignores input), insertion marker line, "Drop here to remove" bin over the run controls, auto-scroll near the top/bottom edges (speed proportional to depth into a 40-unit zone).
2. Wire it: chip and palette `gui_input` (use `event.global_position`; touch is emulated as mouse). A drag must **not** also fire the button's tap. Manual scrolling when the gesture says SCROLL. Palette drag -> `ProgramEditor.add_block(type, parent, index)`; chip drag -> `move_block(id, parent, index)` using `get_valid_slots_for_add/move`; bin -> `remove_block`. Route edits through `GameSession` (add `add_block`/`move_block` methods there; it already locks editing while running and emits kind refusal text).
3. No dragging while running. Keep tap-to-add as the accessible alternative.
4. **Execution cursor:** while running, highlight the chip of `session.get_driver().get_runner().get_interpreter().get_current_block_id()`; on a Repeat show the current pass ("2 of 4") from `get_active_repeat_iteration/total`; restore after. Add text keys to `en.json` (`ui.*`, allowed placeholders are checked by tests).
5. Sounds: pick up, drop, bin.
6. Tests: controller and screen (drive with synthetic `InputEventMouseButton/Motion` emitted on `gui_input`): reorder, palette-drag into a Repeat, bin delete, drop outside cancels, no drag while running, tap still works, auto-scroll moves, cursor follows stepping ticks. Screenshots of a drag in progress. Mutants for gesture, resolver and controller.
7. `docs/phases/R2_DRAG/` (README, design/maths, API, testing, device checklist), decisions from D76, changelog, roadmap status, phase zip + full zip.

**Then R3** (save system) unless the recording reveals a problem, which comes first.

## 9. Known limitations and ideas not yet done

- No saving; stars are lost on exit. No menus/map/garage/journal/parent area. No Time Lab. No drag yet. Steel looks grey without reflections. Music and effects never heard or seen on the phone. No performance numbers. No playtests. Play/privacy compliance unchecked. Package name `com.academicstars.roboverse` is a placeholder (permanent once published: confirm it). No art beyond procedural shapes.

## 10. Working protocol (follow every time)

1. Inspect first: unzip, run the suite, read `DECISION_LOG.md`, the latest report and phase docs.
2. One component at a time: design (interfaces, invariants, failure modes, test properties) -> code -> tests with independent oracles where logic is non-trivial -> mutation check -> look at screenshots -> docs -> commit -> zip -> present.
3. Never claim what you did not run. Separate Implemented / Tested / Verified on device / Not yet verified / Known limitation.
4. Verify anything version- or policy-specific from current official sources.
5. Fix at the source; no visual workaround for a logic bug.
6. Commit often and zip after every component; the sandbox can be reset.
7. Ask Noor only what needs Noor's eyes or choice; otherwise decide, record it, continue.

## 11. Sandbox commands

```bash
# Godot (github.com is reachable)
curl -sSL -o godot.zip https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip && unzip godot.zip
export GODOT=/path/Godot_v4.7.2-stable_linux.x86_64
$GODOT --headless --path . --import                 # after adding any script
GODOT=$GODOT tools/run_tests.sh                     # full suite
$GODOT --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gselect=test_name -gexit

# Screenshots (Xvfb and Mesa are installed)
xvfb-run -a -s "-screen 0 1700x800x24" $GODOT --path . --rendering-driver opengl3 --rendering-method gl_compatibility \
  -s tools/shot_play.gd -- <mission> <letters F/L/R/P or -> <ticks, -1=end> <out.png> 1600 720 <hints> <3d|flat|info> [freeze seconds]

# Mutation check: only on a throwaway clean copy; index range; about 30 s each, so 8 per call
rm -rf /tmp/rv_mut && cp -r . /tmp/rv_mut && cd /tmp/rv_mut && GODOT=$GODOT python3 tools/mutation_check.py /tmp/rv_mut 191 199

# Package and prove the package: apply changed files onto the previous commit, run tests, compare with the repo
zip -qr roboverse_full.zip roboverse -x "roboverse/.godot/*" "roboverse/build/*" "roboverse/export_presets.cfg"
```

GitHub: Actions -> **android-debug-apk** -> Run workflow -> download artifact `roboverse-debug-apk` (takes roughly 10 to 15 minutes).

## 12. Hard-won pitfalls

- `const X = SomeClass` is not allowed; `preload` or use the class name.
- Comparing a Variant of unknown type with `==` can raise; check `typeof` first. `JSON.parse_string` returns floats (use `ProgramSchema.integral()`).
- `Vector2`/`Vector3` hold 32-bit floats: return doubles via `PackedFloat64Array` when precision matters (this broke the first `Spring`). Use tolerances in vector tests.
- Packed arrays are copied when put into an Array: resizing them in a loop over a list does nothing (this broke the first particle system).
- Control `scale` is never exactly 0 in Godot; test "hidden" as < 0.001.
- New `class_name` scripts need `--import`; commit `.uid` files.
- Zero-size or SubViewport 3D can come out **blank on the real phone while fine in the sandbox**.
- GUT colours its output: strip ANSI codes before grepping. An unexpected `push_error` fails a test.
- Camera `look_at` outside the tree errors: use `look_at_from_position`.
- One CPU core; each shell command is killed after 300 s; background processes die between commands. Use `timeout -s KILL`, never `pkill -f` patterns that match your own command.
- `tests/missions/test_campaign_content.gd` checks every text key (word length, banned words) with placeholders filled.
- Child text rules: at most 2 sentences, 80 characters per sentence, 12 letters per word, no "wrong/fail/error/invalid".

## 13. Your first actions

1. Reply in a few lines: you have read this; what you will do first; do not start building in that reply unless Noor asks.
2. Unzip, install Godot, run the suite: expect **1,289 passing**. Report the real result.
3. Ask Noor, in one short message, for a screen recording of the latest build from the Moto g45 (with the "i" panel if the picture is flat or empty).
4. If the recording shows a problem, fix that first. Otherwise finish R2 (section 8).

## Update, 30 December 2026

R2 is built (see `docs/phases/R2_DRAG`), 1,326 tests pass in the sandbox. It is **not** verified on the Moto g45 yet. Next: check the recording against the R2 device checklist, fix what it shows, then R3.

R3 (saving) is also built, see `docs/phases/R3_SAVE`; neither R2 nor R3 is verified on the phone. Next: check both on the Moto g45, then R4.

R4 (app screens) is built, see `docs/phases/R4_WORLD`. R2, R3 and R4 all still need the phone check before R5.

R5 (Pip) is built, see `docs/phases/R5_PIP`. R2 to R5 all still need the phone check before R6.

R7 (15 missions) is built ahead of R6. Still not built: R6 Time Lab, the R7 sandbox, R8. Nothing after R1 is verified on the phone.

R6 (Time Lab) is built, see `docs/phases/R6_TIMELAB`. Left: the R7 sandbox and R8. Nothing after R1 is verified on the phone.

The Free Yard is built (R7 complete). Left: R8. Nothing after R1 is verified on the phone.
