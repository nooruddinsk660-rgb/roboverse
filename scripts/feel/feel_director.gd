class_name FeelDirector
extends Node
## The conductor of "game feel". It owns the effect state (particles, camera motion,
## Pip's body dynamics, the quality monitor), listens to what is happening in the game, and
## advances everything each frame. The 3D view and the flat view only DRAW what it holds.
##
## It watches the simulation but never changes it: nothing here can alter a result.

signal bolt_collected(tile: Vector2i)
signal tier_changed(tier: int)

const DUST_RATE: float = 22.0  # puffs per second at full speed, over both wheels
const BLINK_CLOSE: float = 0.16
const CONFETTI_TIMES: Array[float] = [0.0, 0.18, 0.36, 0.54, 0.72, 0.9]

var particles := ParticleSystem.new(160, 7)
var camera_rig := CameraRig.new()
var body := BodyDynamics.new()
var quality := QualityMonitor.new(QualityMonitor.Tier.MID, QualityMonitor.Tier.MID)

var reduced_motion: bool = false:
	set(value):
		reduced_motion = value
		camera_rig.reduced_motion = value
		if value:
			particles.clear()

var _kernel: SimKernel = null
var _start := Vector3.ZERO  # x, y, theta of the start pose
var _pose := Vector3.ZERO
var _goal := Vector2i.ZERO
var _time: float = 0.0
var _dust_carry: float = 0.0
var _confetti_clock: float = -1.0
var _confetti_next: int = 0
var _was_collected: bool = false
var _blink_in: float = 3.0
var _blink_age: float = -1.0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 2026


func bind_kernel(kernel: SimKernel) -> void:
	_kernel = kernel


## A mission has been opened: start fresh, with the camera easing in.
func on_mission_opened(start: Vector2i, start_heading: int, goal: Vector2i) -> void:
	_start = Vector3(start.x, start.y, Heading.angle(start_heading))
	_pose = _start
	_goal = goal
	_confetti_clock = -1.0
	_was_collected = false
	particles.clear()
	body.reset()
	camera_rig.reset()
	camera_rig.intro()


func on_run_started() -> void:
	body.reset()
	_was_collected = false
	camera_rig.relax()
	_confetti_clock = -1.0


func on_reset() -> void:
	body.reset()
	_was_collected = false
	camera_rig.relax()
	_confetti_clock = -1.0


## Pip bumped into something: sparks, a shake, and a knock to the body.
func on_bump() -> void:
	var forward := Vector3(cos(_pose.z), 0.0, sin(_pose.z))
	var nose: Vector3 = Vector3(_pose.x, 0.22, _pose.y) + forward * 0.42
	if not reduced_motion:
		particles.emit(nose, ParticlePresets.sparks(-forward))
	camera_rig.bump(0.5)
	body.impulse(-1.7, 0.8)


## The mission was won: confetti over the goal and a gentle push-in.
func on_success() -> void:
	camera_rig.celebrate()
	if not reduced_motion:
		_confetti_clock = 0.0
		_confetti_next = 0


func eye_openness() -> float:
	if _blink_age < 0.0:
		return 1.0
	return 1.0 - 0.95 * sin(PI * clampf(_blink_age / BLINK_CLOSE, 0.0, 1.0))


func get_pose() -> Vector3:
	return _pose


func get_tier() -> int:
	return quality.tier


## Advances everything by `delta` seconds. `kernel` is the live simulation (or null).
func step(delta: float) -> void:
	if delta <= 0.0:
		return
	_time += delta
	if quality.record(delta * 1000.0):
		particles.budget_scale = quality.particle_scale()
		tier_changed.emit(quality.tier)
	var wheels := Vector2.ZERO
	var live: bool = _kernel != null and _kernel.get_grid() != null
	if live:
		_pose = Vector3(_kernel.get_animation_x(), _kernel.get_animation_y(), _kernel.get_animation_theta())
		wheels = _kernel.get_wheel_speeds()
		var collected: bool = _kernel.is_bonus_collected()
		if collected and not _was_collected:
			_on_bolt(_kernel.get_grid())
		_was_collected = collected
	else:
		_pose = _start
	body.update(Vector2(_pose.x, _pose.y), _pose.z, delta)
	camera_rig.step(delta)
	_emit_dust(wheels, delta)
	_run_confetti(delta)
	particles.step(delta)
	_update_blink(delta)


# --------------------------------------------------------------------- internals --

func _on_bolt(grid: WorldGrid) -> void:
	var tile := Vector2i(-1, -1)
	for y: int in grid.get_height():
		for x: int in grid.get_width():
			if grid.is_bonus(x, y):
				tile = Vector2i(x, y)
	if tile.x >= 0 and not reduced_motion:
		particles.emit(Vector3(tile.x, 0.3, tile.y), ParticlePresets.sparkle())
	bolt_collected.emit(tile)


func _emit_dust(wheels: Vector2, delta: float) -> void:
	if reduced_motion:
		return
	var speed: float = maxf(absf(wheels.x), absf(wheels.y))
	if speed < 0.35:
		_dust_carry = 0.0
		return
	_dust_carry += DUST_RATE * minf(speed / 1.5, 1.0) * delta
	var forward := Vector3(cos(_pose.z), 0.0, sin(_pose.z))
	var side := Vector3(-forward.z, 0.0, forward.x)
	var back: Vector3 = -forward * signf(wheels.x + wheels.y if absf(wheels.x + wheels.y) > 0.01 else 1.0)
	while _dust_carry >= 1.0:
		_dust_carry -= 1.0
		for wheel_side: float in [-1.0, 1.0]:
			var origin := Vector3(_pose.x, 0.04, _pose.y) - forward * 0.2 + side * wheel_side * 0.27
			particles.emit(origin, ParticlePresets.dust(back))


func _run_confetti(delta: float) -> void:
	if _confetti_clock < 0.0:
		return
	_confetti_clock += delta
	while _confetti_next < CONFETTI_TIMES.size() and _confetti_clock >= CONFETTI_TIMES[_confetti_next]:
		var colour: Color = ParticlePresets.CONFETTI_COLOURS[_confetti_next % ParticlePresets.CONFETTI_COLOURS.size()]
		particles.emit(Vector3(_goal.x, 0.35, _goal.y), ParticlePresets.confetti(colour))
		_confetti_next += 1
	if _confetti_next >= CONFETTI_TIMES.size():
		_confetti_clock = -1.0


func _update_blink(delta: float) -> void:
	if _blink_age >= 0.0:
		_blink_age += delta
		if _blink_age >= BLINK_CLOSE:
			_blink_age = -1.0
			_blink_in = _rng.randf_range(2.2, 5.0)
		return
	_blink_in -= delta
	if _blink_in <= 0.0:
		_blink_age = 0.0
