extends GutTest
## BodyDynamics: lean, squash and antenna wobble derived from how Pip moves.

const DT: float = 1.0 / 60.0


## Drives a body along a path described by speed(t) and yaw_rate(t), integrating position from the heading.
func _drive(body: BodyDynamics, seconds: float, speed_of: Callable, yaw_of: Callable, dt: float = DT, start_theta: float = 0.0) -> void:
	var position := Vector2.ZERO
	var theta: float = start_theta
	var t: float = 0.0
	body.update(position, theta, dt)
	while t < seconds:
		var s: float = speed_of.call(t)
		position += Vector2(cos(theta), sin(theta)) * s * dt
		theta += float(yaw_of.call(t)) * dt
		body.update(position, theta, dt)
		t += dt


func test_angle_difference_takes_the_short_way_round() -> void:
	assert_almost_eq(BodyDynamics.angle_difference(3.1, -3.1), TAU - 6.2, 1.0e-9)
	assert_almost_eq(BodyDynamics.angle_difference(-3.1, 3.1), -(TAU - 6.2), 1.0e-9)
	assert_almost_eq(BodyDynamics.angle_difference(1.0, 1.0), 0.0, 1.0e-12)
	assert_almost_eq(BodyDynamics.angle_difference(0.0, PI / 2.0), PI / 2.0, 1.0e-9)
	assert_almost_eq(absf(BodyDynamics.angle_difference(0.0, PI)), PI, 1.0e-9)


func test_angle_difference_stays_within_pi() -> void:
	for i: int in 400:
		var a: float = -10.0 + i * 0.05
		var b: float = 7.0 - i * 0.031
		var d: float = BodyDynamics.angle_difference(a, b)
		assert_true(d > -PI - 1.0e-9 and d <= PI + 1.0e-9)
		assert_almost_eq(fposmod(a + d, TAU), fposmod(b, TAU), 1.0e-6)


func test_a_body_at_rest_stays_level() -> void:
	var body := BodyDynamics.new()
	for _i: int in 120:
		body.update(Vector2(3, 2), 0.5, DT)
	assert_almost_eq(body.get_pitch(), 0.0, 1.0e-9)
	assert_almost_eq(body.get_roll(), 0.0, 1.0e-9)
	assert_eq(body.get_scale(), Vector3.ONE)


func test_cruising_at_a_steady_speed_stays_level() -> void:
	var body := BodyDynamics.new()
	_drive(body, 3.0, func(_t: float) -> float: return 2.0, func(_t: float) -> float: return 0.0)
	assert_almost_eq(body.get_speed(), 2.0, 0.05)
	assert_almost_eq(body.get_pitch(), 0.0, 0.004)
	assert_almost_eq(body.get_roll(), 0.0, 0.004)


func test_speeding_up_tips_the_nose_up_by_the_expected_amount() -> void:
	var body := BodyDynamics.new()
	var accel: float = 1.5
	_drive(body, 1.6, func(t: float) -> float: return accel * t, func(_t: float) -> float: return 0.0)
	assert_almost_eq(body.get_longitudinal_acceleration(), accel, 0.12)
	assert_almost_eq(body.get_pitch(), body.k_pitch * accel, body.k_pitch * accel * 0.1)
	assert_gt(body.get_pitch(), 0.0)


func test_braking_dips_the_nose_down() -> void:
	var body := BodyDynamics.new()
	_drive(body, 1.4, func(t: float) -> float: return maxf(3.0 - 2.0 * t, 0.0), func(_t: float) -> float: return 0.0)
	# Braking at -2 for the first 1.5 s: after 1.4 s it is still braking.
	assert_lt(body.get_pitch(), -0.05)


func test_a_clockwise_turn_leans_the_body_to_the_outside() -> void:
	var body := BodyDynamics.new()
	_drive(body, 3.0, func(_t: float) -> float: return 1.0, func(_t: float) -> float: return 1.0)
	assert_almost_eq(body.get_lateral_acceleration(), 1.0, 0.08, "centripetal acceleration = speed x yaw rate")
	assert_almost_eq(body.get_roll(), -body.k_roll * 1.0, body.k_roll * 0.1)


func test_a_counterclockwise_turn_leans_the_other_way() -> void:
	var body := BodyDynamics.new()
	_drive(body, 3.0, func(_t: float) -> float: return 1.0, func(_t: float) -> float: return -1.0)
	assert_gt(body.get_roll(), 0.05)


func test_lean_grows_with_speed_and_tightness_of_the_turn() -> void:
	var gentle := BodyDynamics.new()
	var sharp := BodyDynamics.new()
	_drive(gentle, 3.0, func(_t: float) -> float: return 0.6, func(_t: float) -> float: return 0.6)
	_drive(sharp, 3.0, func(_t: float) -> float: return 1.4, func(_t: float) -> float: return 1.4)
	assert_gt(absf(sharp.get_roll()), absf(gentle.get_roll()) * 2.0)


func test_spinning_in_place_does_not_lean() -> void:
	# Turning on the spot has yaw rate but no forward speed: centripetal acceleration is zero.
	var body := BodyDynamics.new()
	_drive(body, 2.0, func(_t: float) -> float: return 0.0, func(_t: float) -> float: return 2.0)
	assert_almost_eq(body.get_roll(), 0.0, 0.01)
	assert_almost_eq(body.get_yaw_rate(), 2.0, 0.1)


func test_a_continuous_turn_through_the_wrap_point_has_a_steady_yaw_rate() -> void:
	var body := BodyDynamics.new()
	var theta: float = 3.0
	body.update(Vector2.ZERO, theta, DT)
	var worst: float = 0.0
	for i: int in 180:
		theta = BodyDynamics.angle_difference(0.0, theta + 1.0 * DT)  # wrapped into (-pi, pi]
		body.update(Vector2.ZERO, theta, DT)
		if i > 30:
			worst = maxf(worst, absf(body.get_yaw_rate() - 1.0))
	assert_lt(worst, 0.05, "no spike when the angle jumps from +pi to -pi")


func test_the_tilt_and_stretch_are_limited() -> void:
	var body := BodyDynamics.new()
	_drive(body, 1.0, func(t: float) -> float: return 80.0 * t, func(_t: float) -> float: return 0.0)
	assert_lte(body.get_pitch(), BodyDynamics.MAX_PITCH * 1.6 + 1.0e-9)
	assert_lte(absf(body.get_scale().x - 1.0), BodyDynamics.MAX_STRETCH + 1.0e-6)


func test_squash_and_stretch_preserve_volume() -> void:
	for stretch: float in [-0.09, -0.03, 0.0, 0.04, 0.09]:
		var body := BodyDynamics.new()
		body._stretch = stretch
		var s: Vector3 = body.get_scale()
		assert_almost_eq(s.x * s.y * s.z, 1.0, 1.0e-6)  # Vector3 holds 32-bit floats


func test_speeding_up_stretches_and_braking_squashes() -> void:
	var fast := BodyDynamics.new()
	_drive(fast, 1.5, func(t: float) -> float: return 1.5 * t, func(_t: float) -> float: return 0.0)
	assert_gt(fast.get_scale().x, 1.0)
	var slow := BodyDynamics.new()
	_drive(slow, 1.3, func(t: float) -> float: return maxf(3.0 - 2.0 * t, 0.0), func(_t: float) -> float: return 0.0)
	assert_lt(slow.get_scale().x, 1.0)


func test_a_teleport_does_not_make_the_body_lurch() -> void:
	var body := BodyDynamics.new()
	for _i: int in 60:
		body.update(Vector2(1, 1), 0.0, DT)
	body.update(Vector2(9, 5), 1.5, DT)
	assert_almost_eq(body.get_speed(), 0.0, 1.0e-9)
	assert_almost_eq(body.get_pitch(), 0.0, 1.0e-6)
	assert_almost_eq(body.get_roll(), 0.0, 1.0e-6)


func test_the_body_motion_does_not_depend_much_on_the_frame_rate() -> void:
	var a := BodyDynamics.new()
	var b := BodyDynamics.new()
	_drive(a, 1.5, func(t: float) -> float: return 1.2 * t, func(_t: float) -> float: return 0.0, 1.0 / 60.0)
	_drive(b, 1.5, func(t: float) -> float: return 1.2 * t, func(_t: float) -> float: return 0.0, 1.0 / 30.0)
	assert_almost_eq(a.get_pitch(), b.get_pitch(), 0.012)


func test_the_antenna_swings_backwards_when_speeding_up_and_forwards_when_braking() -> void:
	var up := BodyDynamics.new()
	_drive(up, 1.5, func(t: float) -> float: return 1.5 * t, func(_t: float) -> float: return 0.0)
	assert_lt(up.get_antenna().x, -0.01)
	var down := BodyDynamics.new()
	_drive(down, 1.3, func(t: float) -> float: return maxf(3.0 - 2.0 * t, 0.0), func(_t: float) -> float: return 0.0)
	assert_gt(down.get_antenna().x, 0.01)


func test_the_antenna_overshoots_because_it_is_loosely_damped() -> void:
	var body := BodyDynamics.new()
	body.antenna_back.target = -0.2
	var low: float = 0.0
	for _i: int in 200:
		body.antenna_back.step(0.01)
		low = minf(low, body.antenna_back.value)
	assert_lt(low, -0.2 * 1.3, "swings well past its target before settling")


func test_an_impulse_kicks_the_springs_and_then_dies_away() -> void:
	var body := BodyDynamics.new()
	body.impulse(-1.2, 0.8)
	body.update(Vector2.ZERO, 0.0, DT)
	body.update(Vector2.ZERO, 0.0, DT)
	assert_lt(body.get_pitch(), -0.005, "nose dips")
	assert_gt(body.get_roll(), 0.005)
	for _i: int in 180:
		body.update(Vector2.ZERO, 0.0, DT)
	assert_almost_eq(body.get_pitch(), 0.0, 0.001)
	assert_almost_eq(body.get_roll(), 0.0, 0.001)


func test_reset_clears_everything() -> void:
	var body := BodyDynamics.new()
	_drive(body, 1.0, func(t: float) -> float: return 2.0 * t, func(_t: float) -> float: return 1.0)
	body.reset()
	assert_eq(body.get_pitch(), 0.0)
	assert_eq(body.get_roll(), 0.0)
	assert_eq(body.get_antenna(), Vector2.ZERO)
	assert_eq(body.get_speed(), 0.0)


func test_odd_inputs_never_produce_nan() -> void:
	var body := BodyDynamics.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for _i: int in 600:
		var dt: float = rng.randf_range(0.000001, 1.0)
		body.update(Vector2(rng.randf_range(-20, 20), rng.randf_range(-20, 20)), rng.randf_range(-20, 20), dt)
		assert_false(is_nan(body.get_pitch()) or is_nan(body.get_roll()) or is_nan(body.get_scale().x))
		assert_true(absf(body.get_pitch()) < 1.0 and absf(body.get_roll()) < 1.0)


func test_zero_time_is_ignored() -> void:
	var body := BodyDynamics.new()
	body.update(Vector2.ZERO, 0.0, 0.0)
	body.update(Vector2(5, 5), 1.0, -1.0)
	assert_eq(body.get_speed(), 0.0)
