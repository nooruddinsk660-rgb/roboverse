extends GutTest
## Ease: curve endpoints, shape, and the helper maths.

const ALL: Array[String] = ["linear", "smoothstep", "smootherstep", "quad_out", "cubic_out", "cubic_in", "cubic_in_out",
		"expo_out", "back_out", "elastic_out", "bounce_out"]


func _f(name: String, t: float) -> float:
	return Callable(Ease, name).call(t)


func test_every_curve_starts_at_zero_and_ends_at_one() -> void:
	for name: String in ALL:
		assert_almost_eq(_f(name, 0.0), 0.0, 1.0e-6, name)
		assert_almost_eq(_f(name, 1.0), 1.0, 1.0e-6, name)


func test_input_outside_zero_to_one_is_clamped() -> void:
	for name: String in ALL:
		assert_almost_eq(_f(name, -3.0), _f(name, 0.0), 1.0e-9, name)
		assert_almost_eq(_f(name, 7.0), _f(name, 1.0), 1.0e-9, name)


func test_monotonic_curves_never_go_backwards() -> void:
	for name: String in ["linear", "smoothstep", "smootherstep", "quad_out", "cubic_out", "cubic_in", "cubic_in_out", "expo_out"]:
		var previous: float = -1.0
		for i: int in 201:
			var value: float = _f(name, i / 200.0)
			assert_gte(value, previous - 1.0e-9, "%s at %d" % [name, i])
			previous = value


func test_back_out_overshoots_by_about_ten_percent_then_returns() -> void:
	var peak: float = 0.0
	for i: int in 1001:
		peak = maxf(peak, Ease.back_out(i / 1000.0))
	assert_almost_eq(peak, 1.1, 0.01)
	assert_gt(peak, 1.0)


func test_a_larger_back_constant_overshoots_more() -> void:
	assert_gt(Ease.back_out(0.5, 3.0), Ease.back_out(0.5, 1.0))


func test_elastic_out_wobbles_around_one_and_settles() -> void:
	var crossed_above: bool = false
	var crossed_below: bool = false
	for i: int in range(100, 900):
		var v: float = Ease.elastic_out(i / 1000.0)
		if v > 1.0:
			crossed_above = true
		if v < 1.0:
			crossed_below = true
	assert_true(crossed_above and crossed_below)
	assert_lt(absf(Ease.elastic_out(0.99) - 1.0), 0.01)


func test_bounce_out_stays_in_range_and_touches_one_several_times() -> void:
	var touches: int = 0
	var previous: float = 0.0
	var rising: bool = true
	for i: int in 1001:
		var v: float = Ease.bounce_out(i / 1000.0)
		assert_true(v >= -1.0e-9 and v <= 1.0 + 1.0e-9)
		if rising and v < previous - 1.0e-6:
			touches += 1
			rising = false
		elif v > previous + 1.0e-6:
			rising = true
		previous = v
	assert_gte(touches, 2, "it bounces more than once on the way")


func test_smootherstep_is_flatter_at_the_ends_than_smoothstep() -> void:
	assert_lt(Ease.smootherstep(0.05), Ease.smoothstep(0.05))
	assert_gt(Ease.smootherstep(0.95), Ease.smoothstep(0.95))
	assert_almost_eq(Ease.smoothstep(0.5), 0.5, 1.0e-9)
	assert_almost_eq(Ease.smootherstep(0.5), 0.5, 1.0e-9)


func test_cubic_in_out_is_symmetric() -> void:
	for i: int in 11:
		var t: float = i / 10.0
		assert_almost_eq(Ease.cubic_in_out(t) + Ease.cubic_in_out(1.0 - t), 1.0, 1.0e-9)


func test_quadratic_bezier_endpoints_and_midpoint() -> void:
	var a := Vector2(0, 0)
	var b := Vector2(5, 10)
	var c := Vector2(10, 0)
	assert_eq(Ease.bezier2(a, b, c, 0.0), a)
	assert_eq(Ease.bezier2(a, b, c, 1.0), c)
	assert_eq(Ease.bezier2(a, b, c, 0.5), Vector2(5, 5))


func test_bezier_tangent_matches_a_finite_difference() -> void:
	var a := Vector2(0, 0)
	var b := Vector2(3, 8)
	var c := Vector2(9, 1)
	for t: float in [0.1, 0.4, 0.8]:
		var h: float = 0.01  # a quadratic is differentiated exactly by a central difference
		var numeric: Vector2 = (Ease.bezier2(a, b, c, t + h) - Ease.bezier2(a, b, c, t - h)) / (2.0 * h)
		var exact: Vector2 = Ease.bezier2_tangent(a, b, c, t)
		assert_almost_eq(exact.x, numeric.x, 1.0e-3)
		assert_almost_eq(exact.y, numeric.y, 1.0e-3)


func test_cubic_bezier_endpoints() -> void:
	var a := Vector2(0, 0)
	var d := Vector2(10, 5)
	assert_eq(Ease.bezier3(a, Vector2(2, 9), Vector2(7, -3), d, 0.0), a)
	assert_eq(Ease.bezier3(a, Vector2(2, 9), Vector2(7, -3), d, 1.0), d)


func test_the_decay_factor_halves_the_error_every_half_life() -> void:
	assert_almost_eq(Ease.decay_factor(0.2, 0.2), 0.5, 1.0e-9)
	assert_almost_eq(Ease.decay_factor(0.2, 0.4), 0.75, 1.0e-9)
	assert_eq(Ease.decay_factor(0.0, 0.1), 1.0)


func test_decay_smoothing_does_not_depend_on_the_frame_rate() -> void:
	# Move 0 -> 1 for one second at 60 FPS, at 24 FPS and in one go: same answer.
	var results: Array[float] = []
	for frames: int in [60, 24, 1]:
		var value: float = 0.0
		for _i: int in frames:
			value = lerpf(value, 1.0, Ease.decay_factor(0.25, 1.0 / frames))
		results.append(value)
	assert_almost_eq(results[0], results[1], 1.0e-9)
	assert_almost_eq(results[0], results[2], 1.0e-9)
