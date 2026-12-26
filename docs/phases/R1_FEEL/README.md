# Phase R1: It feels great

Date: 2026-12-19. Builds on the playable build and the picture fix (R0).

**Status: built and tested in the sandbox. NOT yet seen on the Moto g45.** R0 (the picture fix) is also still unverified on the phone; its self-check and flat fallback stay in place under everything here.

## What a child gets

| Moment | What happens |
|---|---|
| A mission opens | The camera starts a little farther back and settles in |
| A block is added | The new block pops |
| Pip drives | Dust behind the wheels; the body tips back when speeding up, dips when braking, leans out of turns, squashes and stretches; the antenna wobbles |
| Pip waits | It blinks now and then; the camera drifts very gently |
| The bolt is collected | Gold sparkles |
| Pip bumps | Sparks that bounce, a camera shake, a knock to the body |
| A mission is won | Confetti from the yard and from two cannons in front of the results, a slight camera push-in, and the stars pop in one at a time, each a step higher in pitch |
| All the time | A calm four-bar music loop that quietens while Pip runs |

Two switches are in the info panel ("i"): **Quality** (Auto / Low / Mid / High) and **Motion** (Full / Reduced). Reduced motion turns off particles, shake, camera motion and confetti.

## How the code is laid out

```
scripts/feel/            pure maths and state (no drawing): spring, ease, smooth_noise, shake,
                         particle_system, particle_presets, body_dynamics, camera_rig,
                         quality_monitor, feel_director
scripts/presentation/    drawing: particle_view_3d, screen_confetti (+ changes to yard_view,
                         flat_yard_view, pip_model)
scripts/audio/           music_theory, music_builder, music_director (+ a "star" sound)
scenes/game/             wiring: game_screen
```

The rule that keeps this safe: **feel code watches the simulation and never changes it.** Nothing here can alter a result, a star or a hint.

Further reading: `MATH.md` (derivations), `API.md` (classes), `TESTING.md` (what is proven), `DEVICE_CHECKLIST.md` (what to check on the phone).

## Applying this phase

1. Unzip the phase package over the project folder (the one with `project.godot`).
2. Open once in Godot 4.7.2, or run `godot --headless --path . --import`.
3. `tools/run_tests.sh` should report 1,265 passing.
4. Push to GitHub, run the **android-debug-apk** workflow, uninstall the old app, install the new one.

## Size

About 2,000 lines of game code and 2,100 lines of tests. The size follows what the features need; nothing is padded.

## Not done in this phase

- Drag and drop (R2), saving (R3), menus and world map (R4), Pip's personality (R5).
- Real shadows are only on the High quality setting and have never run on the phone; if they blank the picture the game switches them off again.
- Music and effects have not been heard or seen on the device.
