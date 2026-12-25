class_name Shake
extends RefCounted
## Camera shake driven by "trauma" (after Squirrel Eiserloh's GDC talk): a value in
## 0..1 that jumps up on an impact and drains away linearly. The visible shake
## strength is trauma squared, so small bumps are gentle and big ones are strong
## but both fade out smoothly:
##     offset = max_offset * trauma^2 * noise(time * frequency)
## Noise is smooth (see SmoothNoise), so it shakes rather than jitters.

var trauma: float = 0.0
## How fast trauma drains, in trauma units per second.
var decay_per_second: float = 1.6
## Noise speed (shakes per second).
var frequency: float = 22.0
var seed_value: int = 1
var _time: float = 0.0


func _init(shake_seed: int = 1) -> void:
	seed_value = shake_seed


## Adds trauma (clamped to 1).
func add(amount: float) -> void:
	trauma = clampf(trauma + maxf(amount, 0.0), 0.0, 1.0)


func step(dt: float) -> void:
	if dt <= 0.0:
		return
	_time += dt
	trauma = maxf(trauma - decay_per_second * dt, 0.0)


func strength() -> float:
	return trauma * trauma


## The current offset for a `max_offset` (per axis). Axes use different noise seeds.
func offset(max_offset: Vector2) -> Vector2:
	var s: float = strength()
	if s <= 0.0:
		return Vector2.ZERO
	var x: float = SmoothNoise.sample2(seed_value, _time * frequency)
	var y: float = SmoothNoise.sample2(seed_value + 7919, _time * frequency)
	return Vector2(x * max_offset.x, y * max_offset.y) * s


func reset() -> void:
	trauma = 0.0
	_time = 0.0
