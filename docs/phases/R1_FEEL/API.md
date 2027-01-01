# R1 class reference

| Class | Purpose | Main calls |
|---|---|---|
| `Spring` | Exact damped spring for one value | `step(dt)`, `snap_to(v)`, `from_settle_time(T, z)`, `solve(e0, v0, w, z, t)`, `overshoot_fraction(z)`, `peak_time(w, z)` |
| `Ease` | Easing curves, Bezier curves, smoothing | `back_out(t)`, `elastic_out(t)`, `bounce_out(t)`, `bezier2/3`, `decay_factor(half_life, dt)` |
| `SmoothNoise` | Deterministic smooth noise | `sample(seed, x)`, `sample2(seed, x)` |
| `Shake` | Trauma-based camera shake | `add(amount)`, `step(dt)`, `offset(max)` |
| `ParticleSystem` | Pooled particles with exact physics | `emit(origin, params)`, `step(dt)`, `fill_quads(right, up, verts, colours)`, `advance_1d(x, v, a, k, t)` |
| `ParticlePresets` | Effect recipes | `dust`, `sparks`, `sparkle`, `confetti`, `screen_confetti` |
| `BodyDynamics` | Pip's lean, squash, antenna | `update(pos, theta, dt)`, `impulse(pitch_v, roll_v)`, `get_pitch/roll/scale/antenna()` |
| `CameraRig` | Intro, push-in, shake, drift | `intro()`, `celebrate()`, `relax()`, `bump(s)`, `zoom()`, `offset_ndc()` |
| `QualityMonitor` | Frame-time based tier | `record(ms)`, `percentile(p)`, `forced_tier`, `shadows_enabled()` |
| `FeelDirector` | Owns and advances all of the above | `on_mission_opened`, `on_run_started`, `on_bump`, `on_success`, `on_reset`, `step(dt)`; signals `bolt_collected`, `tier_changed` |
| `ParticleView3D` | One-draw-call particle mesh | `bind(system, camera)` |
| `ScreenConfetti` | Confetti in front of the UI | `burst(area)`, `stop()` |
| `MusicTheory` | Tuning, triads, scales, Goertzel | `midi_to_frequency`, `triad`, `pentatonic`, `goertzel` |
| `MusicBuilder` | Renders the loop | `build()`, `build_async(host)` |
| `MusicDirector` | Plays, fades, ducks | `start_building()`, `duck(on)`, `set_muted(on)` |

Changed classes: `YardView` (`set_feel`, `apply_camera_effect`, `set_shadows`), `FlatYardView` (`set_feel`, draws particles and camera effects), `PipModel` (`set_body_motion`, `set_eye_open`), `SfxPlayer.play(name, semitones)`.
