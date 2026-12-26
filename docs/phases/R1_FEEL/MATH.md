# R1 mathematics and physics

Every formula here has a test that checks it against an independent method.

## 1. Damped spring (`Spring`)

Error `e = x - target` obeys `e'' + 2 z w e' + w^2 e = 0` (natural frequency `w`, damping ratio `z`).

The characteristic roots are `r = w(-z ± sqrt(z^2 - 1))`, giving three cases, each solved exactly:

- **Under-damped** (`z < 1`, `wd = w sqrt(1 - z^2)`): `e(t) = e^(-z w t) (e0 cos wd t + B sin wd t)` with `B = (v0 + z w e0)/wd`; differentiating, `v(t) = e^(-z w t)(v0 cos wd t - ((z w v0 + w^2 e0)/wd) sin wd t)`.
- **Critical** (`z = 1`): `e(t) = e^(-wt)(e0 + (v0 + w e0) t)`, `v(t) = e^(-wt)(v0 - w(v0 + w e0) t)`.
- **Over-damped** (`z > 1`): `e(t) = c1 e^(r1 t) + c2 e^(r2 t)` with `c1 = (v0 - r2 e0)/(r1 - r2)`, `c2 = e0 - c1`.

Consequences used by the tests: exact steps compose (`step(a); step(b)` equals `step(a+b)`), any step size is stable, peak overshoot is `exp(-pi z / sqrt(1 - z^2))` at time `pi / wd`, and with `z = 0` the energy `v^2/2 + w^2 e^2/2` is conserved.

**Settle time.** `from_settle_time(T, z)` scans the unit-frequency step response for the last time the error leaves a 2 percent band (for critical damping this is the root of `(1+x)e^(-x) = 0.02`, x = 5.83) and sets `w = that / T`.

A first version returned results in a `Vector2`, which is 32-bit and drifted over thousands of steps; the solver returns 64-bit values.

## 2. Particles (`ParticleSystem`)

Constant gravity `a` plus linear drag `k`: `v' = a - k v`. With terminal velocity `v∞ = a/k`:

```
v(t) = v∞ + (v0 - v∞) e^(-kt)
x(t) = x0 + v∞ t + (v0 - v∞)(1 - e^(-kt))/k
```

For small `k t` the terms nearly cancel (v∞ is huge) and lose precision, so below `k t = 0.05` a Taylor series is used:

```
v = v0 + a t - k(v0 t + a t^2/2) + k^2(v0 t^2/2 + a t^3/6) - k^3(v0 t^3/6 + a t^4/24)
x = x0 + v0 t + a t^2/2 - k(v0 t^2/2 + a t^3/6) + k^2(v0 t^3/6 + a t^4/24) - k^3(v0 t^4/24 + a t^5/120)
```

**Floor:** clamp to the floor, `vy -> -e vy` (restitution), sideways velocity `× (1 - friction)`. A dropped ball rebounds to `e^2 h` (tested).

**Directions** are uniform over a spherical cap: `cos(theta)` uniform in `[cos(spread), 1]`, azimuth uniform. The mean of `cos(theta)` is `(1 + cos spread)/2` (tested).

## 3. Body dynamics (`BodyDynamics`)

From Pip's pose each frame:

```
s   = velocity . (cos θ, sin θ)        forward speed
ω   = wrap(θ - θprev) / dt             yaw rate (shortest way round)
a_l = ds/dt                            longitudinal acceleration
a_c = s ω                              centripetal acceleration
```

Speeds are low-pass filtered with a half-life (`lerp` factor `1 - 0.5^(dt/h)`, which is frame-rate independent). Springs are then driven with `pitch = +k_p a_l` (nose up when speeding up) and `roll = -k_r a_c` (lean to the outside of a turn). Squash and stretch keeps volume: `sx = 1 + k_s a_l`, `sy = sz = 1/sqrt(sx)` so `sx sy sz = 1`. Jumps of more than 1.6 tiles (a reset) restart the measurement so the body does not lurch.

## 4. Camera and shake

Shake uses "trauma": `offset = max × trauma² × noise(t × f)`, with trauma draining linearly. The noise blends random lattice values with Perlin's quintic `u = 6f^5 - 15f^4 + 10f^3`, whose first derivative is zero at both ends, so the curve has no corners.

**Keeping the map visible.** The camera fit leaves a 6 percent margin. The strongest push-in (0.975) scales the map by 2.6 percent and the largest shake plus drift is 2.4 percent of the picture's half-width, so the map stays inside. A test applies these extremes on every mission and projects all corners with the engine's own projection.

## 5. Quality monitor

Frame times go into a ring of 90. The measure is the 95th percentile (nearest rank), because rare hitches should not count but a stutter every half second should. Down when `p95 > 24 ms` for 1.2 s; up when `p95 < 17.5 ms` for 8 s; at least 5 s between changes; first 2 s ignored.

## 6. Music

Equal temperament: `f(n) = 440 × 2^((n - 69)/12)`. At 90 BPM and 22050 Hz one beat is exactly 14,700 samples, so the four-bar loop is exactly 235,200. Notes are added into a circular buffer (`index mod length`), so a ringing tail wraps to the start and the loop has no seam. Tests find notes with the **Goertzel algorithm**, which measures one frequency at a time: `s[n] = x[n] + 2cos(ω) s[n-1] - s[n-2]`, amplitude `= 2 sqrt(s1² + s2² - 2cos(ω) s1 s2)/N`.

Volume moves by a critically damped spring in amplitude, converted with `dB = 20 log10(amplitude)`.
