class_name Ease
extends RefCounted
## Easing curves and curve helpers for UI and effects. Every curve maps 0..1 to
## 0..1 (some overshoot on the way) with f(0) = 0 and f(1) = 1. Pure functions.
##
## Back-out overshoot: with constant s, f(t) = 1 + (s + 1)(t - 1)^3 + s (t - 1)^2,
## whose peak is about 1.1 for the classic s = 1.70158.

const BACK_S: float = 1.70158


static func clamp01(t: float) -> float:
	return clampf(t, 0.0, 1.0)


static func linear(t: float) -> float:
	return clamp01(t)


static func smoothstep(t: float) -> float:
	var x: float = clamp01(t)
	return x * x * (3.0 - 2.0 * x)


## Ken Perlin's smoother step: zero first AND second derivative at both ends.
static func smootherstep(t: float) -> float:
	var x: float = clamp01(t)
	return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)


static func quad_out(t: float) -> float:
	var x: float = clamp01(t)
	return 1.0 - (1.0 - x) * (1.0 - x)


static func cubic_out(t: float) -> float:
	var x: float = 1.0 - clamp01(t)
	return 1.0 - x * x * x


static func cubic_in(t: float) -> float:
	var x: float = clamp01(t)
	return x * x * x


static func cubic_in_out(t: float) -> float:
	var x: float = clamp01(t)
	if x < 0.5:
		return 4.0 * x * x * x
	var y: float = -2.0 * x + 2.0
	return 1.0 - y * y * y * 0.5


static func expo_out(t: float) -> float:
	var x: float = clamp01(t)
	return 1.0 if x >= 1.0 else 1.0 - pow(2.0, -10.0 * x)


static func back_out(t: float, overshoot: float = BACK_S) -> float:
	var x: float = clamp01(t) - 1.0
	return 1.0 + (overshoot + 1.0) * x * x * x + overshoot * x * x


static func elastic_out(t: float) -> float:
	var x: float = clamp01(t)
	if x <= 0.0 or x >= 1.0:
		return x
	var c: float = TAU / 3.0
	return pow(2.0, -10.0 * x) * sin((x * 10.0 - 0.75) * c) + 1.0


static func bounce_out(t: float) -> float:
	var x: float = clamp01(t)
	var n: float = 7.5625
	var d: float = 2.75
	if x < 1.0 / d:
		return n * x * x
	if x < 2.0 / d:
		x -= 1.5 / d
		return n * x * x + 0.75
	if x < 2.5 / d:
		x -= 2.25 / d
		return n * x * x + 0.9375
	x -= 2.625 / d
	return n * x * x + 0.984375


## Quadratic Bezier point at t for control points a, b (control), c.
static func bezier2(a: Vector2, b: Vector2, c: Vector2, t: float) -> Vector2:
	var u: float = 1.0 - t
	return a * (u * u) + b * (2.0 * u * t) + c * (t * t)


## Derivative (tangent) of the quadratic Bezier at t.
static func bezier2_tangent(a: Vector2, b: Vector2, c: Vector2, t: float) -> Vector2:
	return (b - a) * (2.0 * (1.0 - t)) + (c - b) * (2.0 * t)


## Cubic Bezier point at t.
static func bezier3(a: Vector2, b: Vector2, c: Vector2, d: Vector2, t: float) -> Vector2:
	var u: float = 1.0 - t
	return a * (u * u * u) + b * (3.0 * u * u * t) + c * (3.0 * u * t * t) + d * (t * t * t)


## Frame-rate independent smoothing factor: the fraction to move toward a target
## in `dt` seconds so that the remaining error halves every `half_life` seconds.
## Using `lerp(a, b, decay_factor(h, dt))` gives the same result however many frames dt is split into.
static func decay_factor(half_life: float, dt: float) -> float:
	if half_life <= 0.0:
		return 1.0
	return 1.0 - pow(0.5, dt / half_life)
