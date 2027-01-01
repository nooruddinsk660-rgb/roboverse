# Phase 0 follow-up: the first playable 3D build

Date: 2026-12-16. Why this exists: the first APK (a diagnostic screen) was rightly called worthless by the owner: no graphics, no sound, nothing to play. This build replaces it as the main screen: all five missions are playable, in 3D, with sound.

## Implemented

| Area | What it does | Where |
|---|---|---|
| 3D yard | Wooden floor tiles, bevelled steel walls, a goal pad with a swaying flag, a spinning gold bolt, all on a wooden table. Three merged meshes (floor, walls, table) so it is cheap to draw | `scripts/presentation/` (`MeshKit`, `YardBuilder`, `Yard`, `Look`) |
| Pip | A blue metal robot with bevelled plates, an orange stripe, a glowing eye bar, an antenna and two real wheels that spin with the simulation's wheel speeds | `PipModel` |
| Camera and life | One tilted camera, fitted to the map for every screen shape; flag sway, bolt spin, bolt pop-and-vanish on pick-up, a wobble when Pip bumps | `YardView` |
| Game screen | Picture on the left; on the right the block palette, Pip's program (numbered blocks, Repeat with nested blocks and a count), kind feedback, hint line, Run, Reset, Speed, Undo, Delete, Clear, Hint. A mission-complete panel with stars and a Next mission button. Five mission buttons with their stars | `scenes/game/game_screen.gd` |
| Play rules | One session object joins editor, run, scoring, feedback and hints; the screen only draws and forwards taps | `scripts/game/` (`GameSession`, `RunReport`, `GameTheme`, `StarIcon`) |
| Sound | Block placed, tap, "not that" blip, bump thud, bolt chime, success jingle, hint ping, and a looping motor hum whose pitch follows Pip's speed. Made by code, mute button on screen | `scripts/audio/` (`Sfx`, `SfxPlayer`) |
| Renderer | Switched to the Compatibility (OpenGL ES 3) renderer for all platforms (D60) | `project.godot` |

Look chosen by the owner: bright toy colours, wood and metal, sharp bevelled edges (D61).

## Tested

`tools/run_tests.sh`, Godot 4.7.2 headless, GUT 9.7.1: **1,020 tests, 1,020 passed** (877 before this build), about 13 s. New tests (154): bevelled meshes (10, face direction, winding, no bottom face), yard building (12, draw calls, triangle budget, goal and bolt on their tiles), Pip (15, heading and wheel direction), camera and following the simulation (14, including "the whole map is in view on 5 screen shapes for every mission"), sounds (19), game session (32), game screen (38, driven by button taps), interface labels (3).

**Mutation check:** 24 new deliberate bugs (Pip turning the wrong way, wheels spinning backwards, faces pointing inward, camera ignoring the margin or the screen shape, editing allowed while running, best stars overwritten, the Next button always shown, and so on). All 24 are killed (142 mutants in total). Two survived at first (a Pip position mix-up hidden by a test where x equalled y, and a motor hum 4x too loud) and each led to a stronger test.

## Looked at (not just tested)

The sandbox can draw with the same OpenGL ES 3 family of renderer the phone uses (software, so no speed information). I rendered the real screens and looked at them: Mission 1 to 5 yards, a Mission 2 bump with the three feedback lines and a hint, a Mission 4 run with a Repeat block mid-staircase, and the completed-mission panel at the phone's wide 20:9 shape. Pictures are in `docs/screenshots/`. This is how the layout, camera framing and the panel position problems were found and fixed.

## Verified on device

**Update 2026-12-19:** the owner's recording of this build on the Moto g45 showed the controls, blocks, feedback and sound working, but the 3D picture blank. See `PHASE0_PICTURE_FIX.md`.

Original note: not this build. The earlier diagnostic APK was installed and ran on the Moto g45 (the owner's screen recording): all five campaign missions scored 3 of 3 stars on the phone, the feedback and hint sentences rendered, and the Pip demo drove Mission 4 to the flag with the bolt collected. That proves the build pipeline, the data packing and the logic on the phone.

## Not yet verified

- **Speed.** Nothing has been measured on the phone: frame rate, heat, battery. The yard is small (a few thousand triangles, about eight draw calls) and shadows are off, but that is a hypothesis until it runs.
- **Sound.** The sounds were checked as numbers (length, loudness, clean start and end, the motor loop joining smoothly). Nobody has listened to them. They may need tuning by ear.
- **How it feels to touch.** Tap sizes are tested (at least 60 units on the 720-unit-high canvas) but not tried on a thumb.
- **The Android build with the new renderer setting.** The workflow has run once with the old setting; the Compatibility renderer is the safer choice for this phone, but it is unproven there. I added the ETC2/ASTC texture setting Android export can require.
- **Whether children understand any of it.**

## Known limitations (honest list)

- **No drag and drop.** Blocks are added with a tap (to the end, or inside the selected Repeat). You can undo, delete the selected block, or clear. You cannot yet drag a block into the middle of a program or reorder blocks. This is the biggest gap for Missions 3 to 5.
- Progress (stars) is kept only while the app is open; nothing is saved to the phone yet.
- Art is built from simple shapes and generated textures. Pip and the yard are a first pass, not final art.
- No world map, welcome screen, garage, settings or parent area yet; the mission buttons across the top stand in for the map.
- Pip's motion and the camera are fixed (no zoom or rotate).
- Hint highlights glow with a brightness pulse; they are not yet arrows or outlines.

## Next

Owner plays it and reports: how it looks and sounds, how the touch feels, how smooth it is. Then (in this order, unless the report says otherwise): drag-and-drop block moving, saving progress, performance measurements and tuning from the phone, the start screen and world map.
