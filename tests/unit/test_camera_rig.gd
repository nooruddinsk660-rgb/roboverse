extends GutTest
## CameraRig: intro settle, push-in, shake, breathing, reduced motion.

const DT: float = 1.0 / 60.0


func _run(rig: CameraRig, seconds: float) -> void:
	var t: float = 0.0
	while t < seconds:
		rig.step(DT)
		t += DT


func test_a_new_rig_changes_nothing() -> void:
	var rig := CameraRig.new()
	assert_eq(rig.zoom(), 1.0)
	assert_eq(rig.offset_ndc(), Vector2.ZERO)


func test_the_intro_starts_far_and_settles_at_one() -> void:
	var rig := CameraRig.new()
	rig.intro()
	assert_almost_eq(rig.zoom(), CameraRig.INTRO_ZOOM, 1.0e-9)
	_run(rig, 2.0)
	assert_almost_eq(rig.zoom(), 1.0, 0.002)


func test_the_intro_barely_overshoots_past_one() -> void:
	# The spring is under-damped (zeta 0.72): the dip below 1 follows the textbook overshoot formula.
	var rig := CameraRig.new()
	rig.intro()
	var lowest: float = 9.0
	for _i: int in 300:
		rig.step(DT)
		lowest = minf(lowest, rig.zoom())
	var expected_dip: float = (CameraRig.INTRO_ZOOM - 1.0) * Spring.overshoot_fraction(0.72)
	assert_almost_eq(1.0 - lowest, expected_dip, 0.0015)
	assert_lt(expected_dip, 0.01)


func test_the_intro_never_zooms_in_closer_than_the_fitted_view_by_more_than_a_hair() -> void:
	var rig := CameraRig.new()
	rig.intro()
	for _i: int in 300:
		rig.step(DT)
		assert_gt(rig.zoom(), 0.99)


func test_winning_pushes_in_a_little_and_relaxing_returns() -> void:
	var rig := CameraRig.new()
	rig.celebrate()
	_run(rig, 2.0)
	assert_almost_eq(rig.zoom(), CameraRig.PUSH_ZOOM, 0.002)
	rig.relax()
	_run(rig, 2.0)
	assert_almost_eq(rig.zoom(), 1.0, 0.002)


func test_the_push_in_never_goes_past_the_safe_limit() -> void:
	var rig := CameraRig.new()
	rig.intro()
	_run(rig, 1.0)
	rig.celebrate()
	var lowest: float = 9.0
	for _i: int in 300:
		rig.step(DT)
		lowest = minf(lowest, rig.zoom())
	assert_gt(lowest, 0.97, "stays within the margin the fitted view leaves around the map")


func test_a_bump_shakes_and_then_settles_to_just_breathing() -> void:
	var rig := CameraRig.new()
	rig.bump(1.0)
	var biggest: float = 0.0
	for _i: int in 60:
		rig.step(DT)
		biggest = maxf(biggest, rig.offset_ndc().length())
	assert_gt(biggest, 0.008, "a visible shake")
	_run(rig, 3.0)
	assert_lte(rig.offset_ndc().length(), CameraRig.BREATH_NDC + 1.0e-9)


func test_the_offset_never_exceeds_the_stated_worst_case() -> void:
	var rig := CameraRig.new()
	rig.bump(1.0)
	var worst: float = 0.0
	for _i: int in 600:
		rig.step(DT)
		if _i % 60 == 0:
			rig.bump(1.0)
		var o: Vector2 = rig.offset_ndc()
		worst = maxf(worst, maxf(absf(o.x), absf(o.y)))
	assert_lte(worst, CameraRig.worst_case_offset_ndc() + 1.0e-9)


func test_breathing_is_slow_small_and_periodic() -> void:
	var rig := CameraRig.new()
	var samples: Array[float] = []
	for _i: int in int(4.0 / DT) + 1:
		rig.step(DT)
		samples.append(rig.offset_ndc().y)
	var peak: float = 0.0
	for v: float in samples:
		peak = maxf(peak, absf(v))
	assert_almost_eq(peak, CameraRig.BREATH_NDC, 0.0003)
	assert_almost_eq(samples[0], samples[samples.size() - 1], 0.0004, "one period is 4 seconds")


func test_reduced_motion_switches_everything_off() -> void:
	var rig := CameraRig.new()
	rig.reduced_motion = true
	rig.intro()
	rig.celebrate()
	rig.bump(1.0)
	_run(rig, 1.0)
	assert_eq(rig.zoom(), 1.0)
	assert_eq(rig.offset_ndc(), Vector2.ZERO)


func test_reset_returns_to_rest() -> void:
	var rig := CameraRig.new()
	rig.intro()
	rig.bump(1.0)
	rig.reset()
	assert_eq(rig.zoom(), 1.0)
	assert_eq(rig.offset_ndc(), Vector2.ZERO)
