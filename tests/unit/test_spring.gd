extends GutTest
## Spring: the exact damped-oscillator solution, checked against an independent
## numerical integrator (fourth-order Runge-Kutta) and against textbook formulas.


## Independent oracle: integrates e'' = -2 z w e' - w^2 e with RK4 in tiny steps.
func _rk4(e0: float, v0: float, w: float, z: float, total: float, step: float = 0.0002) -> Vector2:
	var e: float = e0
	var v: float = v0
	var t: float = 0.0
	while t < total - 1.0e-12:
		var h: float = minf(step, total - t)
		var k1e: float = v
		var k1v: float = -2.0 * z * w * v - w * w * e
		var k2e: float = v + 0.5 * h * k1v
		var k2v: float = -2.0 * z * w * (v + 0.5 * h * k1v) - w * w * (e + 0.5 * h * k1e)
		var k3e: float = v + 0.5 * h * k2v
		var k3v: float = -2.0 * z * w * (v + 0.5 * h * k2v) - w * w * (e + 0.5 * h * k2e)
		var k4e: float = v + h * k3v
		var k4v: float = -2.0 * z * w * (v + h * k3v) - w * w * (e + h * k3e)
		e += h / 6.0 * (k1e + 2.0 * k2e + 2.0 * k3e + k4e)
		v += h / 6.0 * (k1v + 2.0 * k2v + 2.0 * k3v + k4v)
		t += h
	return Vector2(e, v)


func test_the_exact_solution_matches_rk4_in_all_three_regimes() -> void:
	var cases: Array = [
		[1.0, 0.0, 12.0, 0.2, 0.6], [1.0, 3.0, 12.0, 0.5, 1.0], [-2.0, 5.0, 8.0, 0.05, 0.9],
		[1.0, 0.0, 10.0, 1.0, 0.7], [0.5, -4.0, 6.0, 1.0, 1.2],
		[1.0, 0.0, 10.0, 2.5, 0.8], [-1.5, 2.0, 7.0, 1.7, 1.5],
	]
	for entry: Array in cases:
		var exact: PackedFloat64Array = Spring.solve(entry[0], entry[1], entry[2], entry[3], entry[4])
		var numeric: Vector2 = _rk4(entry[0], entry[1], entry[2], entry[3], entry[4])
		assert_almost_eq(exact[0], numeric.x, 1.0e-5, "error for %s" % str(entry))
		assert_almost_eq(exact[1], numeric.y, 1.0e-4, "velocity for %s" % str(entry))


func test_a_zero_time_step_changes_nothing() -> void:
	var spring := Spring.new(10.0, 0.5, 0.0)
	spring.target = 1.0
	spring.step(0.0)
	assert_eq(spring.value, 0.0)
	assert_eq(spring.velocity, 0.0)
	spring.step(-1.0)
	assert_eq(spring.value, 0.0, "negative time is ignored")


func test_stepping_in_pieces_equals_one_big_step() -> void:
	for z: float in [0.3, 1.0, 2.0]:
		var whole := Spring.new(9.0, z, 0.0)
		whole.target = 2.0
		whole.velocity = 1.5
		var pieces := Spring.new(9.0, z, 0.0)
		pieces.target = 2.0
		pieces.velocity = 1.5
		whole.step(0.5)
		for _i: int in 50:
			pieces.step(0.01)
		assert_almost_eq(whole.value, pieces.value, 1.0e-9, "value, z=%s" % z)
		assert_almost_eq(whole.velocity, pieces.velocity, 1.0e-9, "velocity, z=%s" % z)


func test_a_critically_damped_spring_never_overshoots() -> void:
	var spring := Spring.new(14.0, 1.0, 0.0)
	spring.target = 1.0
	var highest: float = 0.0
	for _i: int in 400:
		spring.step(0.005)
		highest = maxf(highest, spring.value)
	assert_lte(highest, 1.0 + 1.0e-9)
	assert_almost_eq(spring.value, 1.0, 1.0e-4)


func test_an_underdamped_overshoot_matches_the_textbook_formula() -> void:
	for z: float in [0.1, 0.3, 0.5, 0.7]:
		var spring := Spring.new(20.0, z, 0.0)
		spring.target = 1.0
		var peak: float = 0.0
		for _i: int in 4000:
			spring.step(0.0005)
			peak = maxf(peak, spring.value)
		assert_almost_eq(peak - 1.0, Spring.overshoot_fraction(z), 0.002, "z = %s" % z)


func test_the_overshoot_peak_happens_at_pi_over_wd() -> void:
	var w: float = 18.0
	var z: float = 0.4
	var expected: float = Spring.peak_time(w, z)
	var spring := Spring.new(w, z, 0.0)
	spring.target = 1.0
	var best_time: float = 0.0
	var best: float = -1.0
	var t: float = 0.0
	for _i: int in 2000:
		spring.step(0.0005)
		t += 0.0005
		if spring.value > best:
			best = spring.value
			best_time = t
	assert_almost_eq(best_time, expected, 0.002)


func test_an_overdamped_spring_creeps_in_without_overshoot() -> void:
	var spring := Spring.new(10.0, 3.0, 0.0)
	spring.target = 1.0
	var previous: float = 0.0
	for _i: int in 600:
		spring.step(0.005)
		assert_gte(spring.value, previous - 1.0e-12, "never goes backwards")
		assert_lte(spring.value, 1.0 + 1.0e-12)
		previous = spring.value
	assert_gt(spring.value, 0.99)


func test_a_huge_time_step_is_stable_and_lands_on_the_target() -> void:
	for z: float in [0.2, 1.0, 4.0]:
		var spring := Spring.new(12.0, z, 0.0)
		spring.target = 5.0
		spring.step(100.0)
		assert_almost_eq(spring.value, 5.0, 1.0e-9, "z = %s" % z)
		assert_almost_eq(spring.velocity, 0.0, 1.0e-9)


func test_an_undamped_spring_keeps_its_energy() -> void:
	# z = 0: pure oscillation. Energy 0.5 v^2 + 0.5 w^2 e^2 is conserved.
	var spring := Spring.new(8.0, 0.0, 1.0)
	spring.target = 0.0
	var start: float = 0.5 * spring.velocity * spring.velocity + 0.5 * 64.0 * spring.value * spring.value
	for _i: int in 1000:
		spring.step(0.013)
	var energy: float = 0.5 * spring.velocity * spring.velocity + 0.5 * 64.0 * spring.value * spring.value
	assert_almost_eq(energy, start, start * 1.0e-9)


func test_a_damped_spring_loses_energy_monotonically() -> void:
	var spring := Spring.new(10.0, 0.3, 1.0)
	spring.target = 0.0
	var previous: float = INF
	for _i: int in 300:
		spring.step(0.01)
		var energy: float = 0.5 * spring.velocity * spring.velocity + 50.0 * spring.value * spring.value
		assert_lt(energy, previous + 1.0e-12)
		previous = energy


func test_the_target_can_move_while_the_spring_keeps_its_velocity() -> void:
	var spring := Spring.new(10.0, 0.6, 0.0)
	spring.target = 1.0
	for _i: int in 20:
		spring.step(0.01)
	var velocity_before: float = spring.velocity
	spring.target = -1.0
	assert_eq(spring.velocity, velocity_before, "moving the target does not teleport anything")
	spring.step(1.0)
	assert_lt(spring.value, 0.5)


func test_snap_to_stops_everything_there() -> void:
	var spring := Spring.new(10.0, 0.5, 0.0)
	spring.target = 3.0
	spring.step(0.1)
	spring.snap_to(7.0)
	assert_eq(spring.value, 7.0)
	assert_eq(spring.target, 7.0)
	assert_eq(spring.velocity, 0.0)
	assert_true(spring.is_settled())


func test_from_settle_time_stays_within_two_percent_after_the_settle_time() -> void:
	for z: float in [0.4, 0.6, 1.0, 1.5, 3.0]:
		var spring: Spring = Spring.from_settle_time(0.5, z, 0.0)
		spring.target = 1.0
		var t: float = 0.0
		var worst_after: float = 0.0
		while t < 3.0:
			spring.step(0.002)
			t += 0.002
			if t >= 0.5:
				worst_after = maxf(worst_after, absf(spring.value - 1.0))
		assert_lte(worst_after, 0.0215, "z = %s" % z)


func test_the_settle_time_is_not_wildly_pessimistic() -> void:
	# A spring tuned for 0.5 s must not already be settled at a third of that.
	for z: float in [0.6, 1.0, 2.0]:
		var spring: Spring = Spring.from_settle_time(0.5, z, 0.0)
		spring.target = 1.0
		spring.step(0.17)
		assert_gt(absf(spring.value - 1.0), 0.02, "z = %s" % z)


func test_the_unit_settle_time_of_a_critical_spring_matches_the_equation() -> void:
	# (1 + x) exp(-x) = 0.02 has its root at x = 5.83.
	assert_almost_eq(Spring.unit_settle_time(1.0), 5.83, 0.03)


func test_inputs_are_made_safe() -> void:
	var spring := Spring.new(-5.0, -2.0, 0.0)
	assert_gt(spring.omega, 0.0)
	assert_gte(spring.zeta, 0.0)
	spring.target = 1.0
	spring.step(0.1)
	assert_false(is_nan(spring.value))


func test_overshoot_helpers_at_the_edges() -> void:
	assert_eq(Spring.overshoot_fraction(1.0), 0.0)
	assert_eq(Spring.overshoot_fraction(2.0), 0.0)
	assert_almost_eq(Spring.overshoot_fraction(0.0), 1.0, 1.0e-9, "no damping: overshoots a full step again")
	assert_eq(Spring.peak_time(10.0, 1.5), INF)
