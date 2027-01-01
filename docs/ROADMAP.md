# RoboVerse: roadmap to a 3D Android game

Status date: 2026-12-16 (Phase 0 done: pipeline proven on the phone; first playable 3D build delivered ahead of plan after owner feedback; waiting for the owner's report from the phone). Owner: Noor. This file is the single plan; reports in `docs/reports/` say what each step really delivered.

## 1. Fixed facts the plan is built on

- **Reference device (owner's phone): Moto g45 5G, Android 15.** Published specs: Snapdragon 6s Gen 3, Adreno 619 GPU, 4 or 8 GB RAM, 6.5 inch 720 x 1600 (20:9) LCD at up to 120 Hz. This is a low-to-mid device, so it is treated as the LOW-END reference: if the game is smooth here, it is smooth on most phones children own. RAM size of the owner's unit is not yet known (ask).
- **Simulation is final and protected.** 666 tests (before Component 5), 52 mutants. 3D is a presentation of the same deterministic grid kernel; no 3D physics.
- **Screen target for layouts:** 20:9 first (the reference phone), then 16:9 and 4:3 tablets.
- **Haptics are OFF** (no VIBRATE permission). Defaults D26, D27, D36 stay.

## 2. Principles

1. One component at a time, finished completely: code, tests, mutants, docs, report, zip.
2. Risk first: what could kill the project (3D speed on this phone, no way to see pixels) is tested before anything is polished.
3. Never claim what was not run. Every report separates Implemented / Tested / Verified on device / Not yet verified / Known limitation.
4. If something must be cut, cut effects, never correctness.

## 3. Phases

| Phase | What | Exit evidence | Needs from Noor |
|---|---|---|---|
| **0 Baseline and enablers** | Re-baseline (done: 666/666). Component 5, hints and failure feedback, logic only (done: 872/872, 66 new mutants killed). 3D decisions recorded (done, D55 to D57). GitHub Actions workflow that builds an installable debug APK (done: installed and ran on the Moto g45). First playable 3D build (done, awaiting the owner's report). | Full suite green, mutants caught, APK built by CI | Push repo to GitHub, run the workflow once, install the APK on the Moto g45, report what you see |
| **1 3D feasibility spike** | Tiny 3D tile world and placeholder Pip driven by the real kernel; yaw and camera-framing proofs; renderer decision (Compatibility vs Mobile) from current docs; benchmark scene; 2 or 3 style variants | Headless transform tests, benchmark numbers from the Moto g45 (average FPS, p95 frame time, draw calls) | Pick the visual style; paste benchmark numbers |
| **2 Remaining logic** | Save and progression, garage model, tutorial state machine, Time Lab logic (prediction, black box, investigation, ghost trail, motor mirror), journal, settings and parent gate, app-shell navigation | Each: tests, mutants, report | Nothing, unless a decision is needed |
| **3 Look and Pip** | Style guide and tokens, materials and shaders, lighting, colour-vision-safe palette, Pip with wheel-true motion, five mission yards | Screenshots or APK review | Style review |
| **4 Programming Bench** | One landscape screen: brick-style palette and workspace on `ProgramEditor`, run controls, hints and kind feedback, program-to-world link | Control-by-control tests, 48 dp targets | Play it on the phone |
| **5 Full flow** | Welcome, Home, World Map with camera transitions, Mission Brief, Garage, Mission Complete, Journal, Parent Area, Settings | No dead controls | Play it on the phone |
| **6 Time Lab in 3D** | Black Box scrub, Ghost Trail ribbons, Motor Mirror, Prediction ghost, Investigation lens | Records replay exactly (tests) | Play it |
| **7 Sound, juice, accessibility** | Procedural audio, effects, reduced motion, quality tiers, adaptive render scale, text scaling | Performance numbers again | Play it, report heat and battery |
| **8 Validation and release** | Device tests, child playtests with consent, Play compliance from current official sources, signed AAB, store assets | PRD success targets measured | Parents and children for playtests, Play console, legal choices |

## 4. Why this order

- The APK pipeline comes first because nothing about 3D can be judged without the phone in your hand.
- The 3D spike comes before the remaining logic because it is the only thing that can force a design change (style, budgets, renderer).
- Component 5 comes before both because it is pure logic with a complete spec, it is cheap to verify here, and the Programming Bench in Phase 4 depends on it.

## 5. Performance plan for the reference phone (targets to be MEASURED, not assumed)

- 720 x 1600 is a small framebuffer, so a render scale of 1.0 is affordable; the adaptive lever drops it only under sustained slow frames.
- Cap at 60 FPS even though the screen can do 120 Hz (heat and battery).
- Starting budgets for the Low tier: about 150 draw calls, about 100k visible triangles, at most 3 lights, one small shadow or blob shadows, texture memory about 100 MB. These are hypotheses until the benchmark scene runs on the phone.

## 6. Open items

- RAM size of the Moto g45 unit (4 or 8 GB).
- Whether Noor already has a GitHub repository for the project (his account handle is known; the workflow does not depend on the repository name).
- Visual style choice (Phase 1 checkpoint).

## 7. Reordered on 2026-12-16 after owner feedback

The diagnostic build proved the pipeline but gave nothing to see or play, so a playable 3D slice (all five missions, sound, hints) was pulled forward. What remains from the phases above, in the order that now makes sense:

1. Owner's report from the phone (looks, sound, touch, smoothness).
2. Drag-and-drop block moving (the biggest gap), then saving progress.
3. Speed measurements and tuning on the Moto g45 (Phase 1's benchmark, now on real content).
4. Start screen, world map, mission brief, garage, settings, parent area (Phase 5).
5. Time Lab in 3D (Phase 6), sound and polish (Phase 7), validation and release (Phase 8).

## 8. Progress (2026-12-19)

- **R0 It shows:** fix built; waiting for the owner's recording.
- **R1 It feels great:** built and tested in the sandbox; waiting for the owner's recording (`docs/phases/R1_FEEL/DEVICE_CHECKLIST.md`). Under the device gate (D69) neither step is "done" yet.
- **Next:** R2 drag and drop, after the recording.
