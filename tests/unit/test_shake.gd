extends GutTest
## SmoothNoise and Shake: deterministic, smooth, bounded, and trauma-driven.


func test_the_noise_is_deterministic() -> void:
	for x: float in [0.0, 0.37, 5.5, 123.456]:
		assert_eq(SmoothNoise.sample(7, x), SmoothNoise.sample(7, x))
		assert_eq(SmoothNoise.sample2(7, x), SmoothNoise.sample2(7, x))


func test_different_seeds_give_different_curves() -> void:
	var differences: int = 0
	for i: int in 50:
		if not is_equal_approx(SmoothNoise.sample(1, i * 0.7), SmoothNoise.sample(2, i * 0.7)):
			differences += 1
	assert_gt(differences, 40)


func test_the_noise_stays_in_range() -> void:
	for i: int in 5000:
		var x: float = i * 0.173
		assert_true(absf(SmoothNoise.sample(3, x)) <= 1.0 + 1.0e-9)
		assert_true(absf(SmoothNoise.sample2(3, x)) <= 1.0 + 1.0e-9)
		assert_true(absf(SmoothNoise.lattice(3, i)) <= 1.0 + 1.0e-9)


func test_the_noise_is_continuous() -> void:
	for i: int in 2000:
		var x: float = i * 0.0937
		assert_lt(absf(SmoothNoise.sample(5, x + 0.001) - SmoothNoise.sample(5, x)), 0.02, "at %s" % x)


func test_the_noise_has_zero_slope_at_every_whole_number() -> void:
	# The quintic blend has zero derivative at both ends, so the curve has no corners where cells join.
	var h: float = 1.0e-4
	for i: int in range(1, 40):
		var right: float = (SmoothNoise.sample(9, i + h) - SmoothNoise.sample(9, float(i))) / h
		var left: float = (SmoothNoise.sample(9, float(i)) - SmoothNoise.sample(9, i - h)) / h
		assert_lt(absf(right), 0.001, "right of %d" % i)
		assert_lt(absf(left), 0.001, "left of %d" % i)


func test_the_noise_hits_the_lattice_values_at_whole_numbers() -> void:
	for i: int in 20:
		assert_almost_eq(SmoothNoise.sample(9, float(i)), SmoothNoise.lattice(9, i), 1.0e-9)


func test_the_noise_averages_to_about_zero_and_uses_the_range() -> void:
	var total: float = 0.0
	var low: float = 1.0
	var high: float = -1.0
	var count: int = 20000
	for i: int in count:
		var v: float = SmoothNoise.sample(11, i * 0.05)
		total += v
		low = minf(low, v)
		high = maxf(high, v)
	assert_lt(absf(total / count), 0.05)
	assert_lt(low, -0.8)
	assert_gt(high, 0.8)


func test_shake_does_nothing_without_trauma() -> void:
	var shake := Shake.new(1)
	shake.step(0.5)
	assert_eq(shake.offset(Vector2(10, 10)), Vector2.ZERO)
	assert_eq(shake.strength(), 0.0)


func test_trauma_is_clamped_and_never_negative() -> void:
	var shake := Shake.new(1)
	shake.add(0.8)
	shake.add(0.8)
	assert_eq(shake.trauma, 1.0)
	shake.add(-5.0)
	assert_eq(shake.trauma, 1.0, "negative additions are ignored")


func test_trauma_drains_linearly_to_zero() -> void:
	var shake := Shake.new(1)
	shake.decay_per_second = 2.0
	shake.add(1.0)
	shake.step(0.25)
	assert_almost_eq(shake.trauma, 0.5, 1.0e-9)
	shake.step(10.0)
	assert_eq(shake.trauma, 0.0)


func test_shake_strength_is_trauma_squared() -> void:
	var shake := Shake.new(1)
	shake.add(0.5)
	assert_almost_eq(shake.strength(), 0.25, 1.0e-9)


func test_the_offset_never_exceeds_the_maximum() -> void:
	var shake := Shake.new(4)
	shake.add(1.0)
	shake.decay_per_second = 0.0
	var biggest := Vector2.ZERO
	for _i: int in 3000:
		shake.step(0.01)
		var o: Vector2 = shake.offset(Vector2(3.0, 2.0))
		biggest = biggest.max(o.abs())
	assert_lte(biggest.x, 3.0 + 1.0e-9)
	assert_lte(biggest.y, 2.0 + 1.0e-9)
	assert_gt(biggest.x, 1.5, "it really shakes")


func test_a_gentle_bump_shakes_far_less_than_a_hard_one() -> void:
	var soft := Shake.new(4)
	var hard := Shake.new(4)
	soft.decay_per_second = 0.0
	hard.decay_per_second = 0.0
	soft.add(0.3)
	hard.add(0.9)
	var soft_max: float = 0.0
	var hard_max: float = 0.0
	for _i: int in 600:
		soft.step(0.01)
		hard.step(0.01)
		soft_max = maxf(soft_max, soft.offset(Vector2.ONE).length())
		hard_max = maxf(hard_max, hard.offset(Vector2.ONE).length())
	assert_gt(hard_max, soft_max * 4.0)


func test_the_shake_is_smooth_not_jittery() -> void:
	var shake := Shake.new(2)
	shake.add(1.0)
	shake.decay_per_second = 0.0
	var previous: Vector2 = shake.offset(Vector2.ONE)
	for _i: int in 500:
		shake.step(0.002)
		var current: Vector2 = shake.offset(Vector2.ONE)
		# Slope bound of the noise: quintic max slope 1.875 x lattice step <= 2, two layers, 22 per second.
		assert_lt((current - previous).length(), 0.35)
		previous = current


func test_reset_clears_the_shake() -> void:
	var shake := Shake.new(1)
	shake.add(1.0)
	shake.step(0.1)
	shake.reset()
	assert_eq(shake.trauma, 0.0)
	assert_eq(shake.offset(Vector2.ONE), Vector2.ZERO)
