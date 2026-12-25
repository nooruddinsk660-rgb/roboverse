class_name Spring
extends RefCounted
## A damped spring that chases a target, solved EXACTLY (no numerical drift).
##
## The motion is the damped harmonic oscillator
##     x'' + 2 z w x' + w^2 x = w^2 target
## with natural frequency `w` (rad/s) and damping ratio `z`. For the error
## e = x - target the exact solution over any time step `t` is:
##
##   under-damped (z < 1), wd = w sqrt(1 - z^2):
##       e(t) = exp(-z w t) (e0 cos wd t + B sin wd t),   B = (v0 + z w e0) / wd
##       v(t) = exp(-z w t) (v0 cos wd t - ((z w v0 + w^2 e0) / wd) sin wd t)
##   critically damped (z = 1):
##       e(t) = exp(-w t) (e0 + (v0 + w e0) t)
##       v(t) = exp(-w t) (v0 - w (v0 + w e0) t)
##   over-damped (z > 1), r1,2 = -w (z -+ sqrt(z^2 - 1)):
##       e(t) = c1 exp(r1 t) + c2 exp(r2 t),  c1 = (v0 - r2 e0) / (r1 - r2),  c2 = e0 - c1
##       v(t) = c1 r1 exp(r1 t) + c2 r2 exp(r2 t)
##
## Because the step is exact, it is stable for ANY time step (a slow frame on a
## weak phone cannot make it explode) and stepping a then b equals stepping a + b.
## Used only for how things LOOK (camera, body lean, button pops); never for outcomes.

const EPSILON: float = 1.0e-6

var omega: float = 10.0
var zeta: float = 1.0
var value: float = 0.0
var velocity: float = 0.0
var target: float = 0.0


func _init(natural_frequency: float = 10.0, damping_ratio: float = 1.0, start: float = 0.0) -> void:
	omega = maxf(natural_frequency, EPSILON)
	zeta = maxf(damping_ratio, 0.0)
	value = start
	target = start


## A spring tuned by how quickly it settles: after `settle_time` seconds it stays within
## 2 percent of the target, for the given damping ratio. The settling time of a unit-frequency
## spring is found by scanning its exact step response; time scales as 1 / omega.
static func from_settle_time(settle_time: float, damping_ratio: float = 1.0, start: float = 0.0) -> Spring:
	var z: float = maxf(damping_ratio, 0.05)
	return Spring.new(unit_settle_time(z) / maxf(settle_time, 0.01), z, start)


## Time for a spring with omega = 1 released from a unit error to stay within 2 percent for good.
static func unit_settle_time(damping_ratio: float, band: float = 0.02) -> float:
	var last_outside: float = 0.0
	var t: float = 0.0
	var step: float = 0.004
	while t < 400.0:
		var e: float = solve(1.0, 0.0, 1.0, damping_ratio, t)[0]
		if absf(e) > band:
			last_outside = t
		t += step
	return last_outside + step


func snap_to(new_value: float) -> void:
	value = new_value
	target = new_value
	velocity = 0.0


## Advances the spring by `dt` seconds (any size). Returns the new value.
func step(dt: float) -> float:
	if dt <= 0.0:
		return value
	var e0: float = value - target
	var v0: float = velocity
	var result: PackedFloat64Array = solve(e0, v0, omega, zeta, dt)
	value = target + result[0]
	velocity = result[1]
	return value


## The exact error and velocity after `t` seconds, starting from error `e0` and velocity `v0`.
## Returned as [error, velocity] in DOUBLE precision (a Vector2 would round to 32 bits and
## the error would build up over thousands of steps). Pure function, so tests can check it directly.
static func solve(e0: float, v0: float, w: float, z: float, t: float) -> PackedFloat64Array:
	if t <= 0.0:
		return PackedFloat64Array([e0, v0])
	if absf(z - 1.0) < 1.0e-4:
		var decay: float = exp(-w * t)
		var c: float = v0 + w * e0
		return PackedFloat64Array([decay * (e0 + c * t), decay * (v0 - w * c * t)])
	if z < 1.0:
		var wd: float = w * sqrt(1.0 - z * z)
		var env: float = exp(-z * w * t)
		var cosine: float = cos(wd * t)
		var sine: float = sin(wd * t)
		var b: float = (v0 + z * w * e0) / wd
		var e: float = env * (e0 * cosine + b * sine)
		var v: float = env * (v0 * cosine - ((z * w * v0 + w * w * e0) / wd) * sine)
		return PackedFloat64Array([e, v])
	var root: float = sqrt(z * z - 1.0)
	var r1: float = -w * (z - root)
	var r2: float = -w * (z + root)
	var c1: float = (v0 - r2 * e0) / (r1 - r2)
	var c2: float = e0 - c1
	var f1: float = exp(r1 * t)
	var f2: float = exp(r2 * t)
	return PackedFloat64Array([c1 * f1 + c2 * f2, c1 * r1 * f1 + c2 * r2 * f2])


## Peak overshoot of an under-damped spring as a fraction of the step it was given:
## exp(-pi z / sqrt(1 - z^2)). Zero for z >= 1.
static func overshoot_fraction(damping_ratio: float) -> float:
	if damping_ratio >= 1.0:
		return 0.0
	return exp(-PI * damping_ratio / sqrt(1.0 - damping_ratio * damping_ratio))


## Time of the first overshoot peak of an under-damped spring: pi / wd.
static func peak_time(natural_frequency: float, damping_ratio: float) -> float:
	if damping_ratio >= 1.0:
		return INF
	return PI / (natural_frequency * sqrt(1.0 - damping_ratio * damping_ratio))


func is_settled(position_tolerance: float = 0.001, velocity_tolerance: float = 0.001) -> bool:
	return absf(value - target) <= position_tolerance and absf(velocity) <= velocity_tolerance
