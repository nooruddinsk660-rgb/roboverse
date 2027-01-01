# R1 testing

Run: `tools/run_tests.sh` (1,265 tests, all passing, about 26 s).

| Area | Tests | How it is checked |
|---|---|---|
| Spring | 17 | against a fourth-order Runge-Kutta integrator and textbook overshoot and energy formulas |
| Easing | 14 | endpoints, monotonicity, finite-difference tangents, frame-rate independence |
| Noise and shake | 15 | bounds, continuity, zero slope at joins, determinism, trauma maths |
| Particles | 27 | numerical integration, restitution height, cone statistics, billboard geometry |
| Body dynamics | 22 | expected tilt for given accelerations and turns, angle wrap, volume, frame-rate independence |
| Camera rig | 11 | intro overshoot formula, safety bounds, reduced motion |
| Quality monitor | 14 | synthetic frame traces: hitches, slowness, recovery, hysteresis |
| Music | 32 | exact tuning, Goertzel spectrum per bar, seamless loop, loudness, determinism, volume |
| Effects director, particle view | 17 | driven by the real simulation |
| Confetti | 7 | cannons, flight, cleanup |
| Screen and view integration | new cases in `test_game_screen.gd`, `test_yard_view.gd` | taps, pops, star timing, quality switch, shadow fallback, worst-case camera containment |

**Mutation check:** 36 deliberate bugs were injected into this phase's code. All are caught; four survived at first and led to stronger tests (smooth noise joins, the major/minor third of each chord, dust versus bolt sparkle, the noise curve). 191 mutants across the project.

**Looked at (sandbox rendering):** bump sparks, driving dust with bolt sparkle, and the winning screen with front confetti, at the phone's 20:9 shape.
