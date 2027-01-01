class_name BodyDynamics
extends RefCounted
## How Pip's body leans, squashes and wobbles because of how it moves. It is a
## cosmetic layer: it watches Pip's pose and turns accelerations into small body
## motions, so a stop feels like a stop and a turn feels like a turn.
##
## From the pose each frame (position x, z and heading theta, clockwise on the map):
##   forward speed        s   = velocity . (cos theta, sin theta)
##   yaw rate             w   = wrap(theta - previous theta) / dt   (shortest way round)
##   longitudinal accel.  a_l = d s / dt                            (speeding up is positive)
##   lateral accel.       a_c = s w                                 (the centripetal acceleration)
## Both are low-pass filtered (so pose noise cannot make the body twitch), then drive springs:
##   pitch  target = + k_pitch * a_l   (accelerating tips the nose UP, braking dips it DOWN)
##   roll   target = - k_roll  * a_c   (a clockwise turn leans the body to the OUTSIDE, the left)
##   stretch      = 1 + k_stretch * a_l, kept volume-preserving: sx * sy * sz = 1
##   antenna      = a loosely damped spring that lags behind the body (it swings the opposite way)
## The pose theta uses the same convention as the simulation; see PipModel.pose_transform.

const MAX_PITCH: float = 0.14
const MAX_ROLL: float = 0.12
const MAX_STRETCH: float = 0.09
const TELEPORT_DISTANCE: float = 1.6

var k_pitch: float = 0.075
var k_roll: float = 0.09
var k_stretch: float = 0.05
## How quickly the measured speeds are smoothed (half-life in seconds).
var smoothing_half_life: float = 0.045

var pitch := Spring.new(20.0, 0.5, 0.0)
var roll := Spring.new(18.0, 0.55, 0.0)
var antenna_back := Spring.new(14.0, 0.16, 0.0)
var antenna_side := Spring.new(13.0, 0.18, 0.0)

var _has_previous: bool = false
var _previous_position := Vector2.ZERO
var _previous_theta: float = 0.0
var _speed: float = 0.0
var _yaw_rate: float = 0.0
var _accel_long: float = 0.0
var _accel_lat: float = 0.0
var _previous_speed: float = 0.0
var _stretch: float = 0.0


func reset() -> void:
	_has_previous = false
	_speed = 0.0
	_yaw_rate = 0.0
	_accel_long = 0.0
	_accel_lat = 0.0
	_previous_speed = 0.0
	_stretch = 0.0
	pitch.snap_to(0.0)
	roll.snap_to(0.0)
	antenna_back.snap_to(0.0)
	antenna_side.snap_to(0.0)


## The shortest signed angle from `from_angle` to `to_angle`, in (-pi, pi].
static func angle_difference(from_angle: float, to_angle: float) -> float:
	var d: float = fposmod(to_angle - from_angle + PI, TAU) - PI
	return PI if d <= -PI else d


## Feeds one frame: Pip's map position (x, z in tiles), heading theta, and the frame time.
func update(position: Vector2, theta: float, dt: float) -> void:
	if dt <= 0.0:
		return
	if not _has_previous or position.distance_to(_previous_position) > TELEPORT_DISTANCE:
		# First frame, or Pip was put back at the start: nothing to derive a motion from.
		_previous_position = position
		_previous_theta = theta
		_has_previous = true
		_speed = 0.0
		_yaw_rate = 0.0
		_previous_speed = 0.0
		_accel_long = 0.0
		_accel_lat = 0.0
		_drive_springs(dt)
		return
	var forward := Vector2(cos(theta), sin(theta))
	var raw_speed: float = ((position - _previous_position) / dt).dot(forward)
	var raw_yaw: float = angle_difference(_previous_theta, theta) / dt
	var blend: float = Ease.decay_factor(smoothing_half_life, dt)
	var new_speed: float = lerpf(_speed, raw_speed, blend)
	_yaw_rate = lerpf(_yaw_rate, raw_yaw, blend)
	var raw_accel: float = (new_speed - _speed) / dt
	_accel_long = lerpf(_accel_long, raw_accel, Ease.decay_factor(smoothing_half_life * 1.6, dt))
	_speed = new_speed
	_accel_lat = _speed * _yaw_rate
	_previous_position = position
	_previous_theta = theta
	_drive_springs(dt)


## A sudden knock: gives the body springs a push (radians per second). Positive pitch tips the nose up.
func impulse(pitch_velocity: float, roll_velocity: float) -> void:
	pitch.velocity += pitch_velocity
	roll.velocity += roll_velocity


func get_pitch() -> float:
	return clampf(pitch.value, -MAX_PITCH * 1.6, MAX_PITCH * 1.6)


func get_roll() -> float:
	return clampf(roll.value, -MAX_ROLL * 1.6, MAX_ROLL * 1.6)


## Volume-preserving squash and stretch: x is along the heading, y up, z across.
func get_scale() -> Vector3:
	var sx: float = 1.0 + _stretch
	var other: float = 1.0 / sqrt(sx)
	return Vector3(sx, other, other)


## Antenna lean as (backwards swing about the side axis, sideways swing), radians.
func get_antenna() -> Vector2:
	return Vector2(antenna_back.value, antenna_side.value)


func get_speed() -> float:
	return _speed


func get_yaw_rate() -> float:
	return _yaw_rate


func get_longitudinal_acceleration() -> float:
	return _accel_long


func get_lateral_acceleration() -> float:
	return _accel_lat


func _drive_springs(dt: float) -> void:
	pitch.target = clampf(k_pitch * _accel_long, -MAX_PITCH, MAX_PITCH)
	roll.target = clampf(-k_roll * _accel_lat, -MAX_ROLL, MAX_ROLL)
	_stretch = clampf(k_stretch * _accel_long, -MAX_STRETCH, MAX_STRETCH)
	antenna_back.target = clampf(-0.5 * k_pitch * _accel_long * 4.0, -0.6, 0.6)
	antenna_side.target = clampf(0.5 * k_roll * _accel_lat * 4.0, -0.6, 0.6)
	pitch.step(dt)
	roll.step(dt)
	antenna_back.step(dt)
	antenna_side.step(dt)
