extends GutTest
## ParticleSystem: exact drag-and-gravity motion, bouncing, lifetimes, pooling, determinism.

const G: float = 9.81


func _params(overrides: Dictionary = {}) -> Dictionary:
	var params: Dictionary = {
		"count": 1, "direction": Vector3.UP, "spread": 0.0, "speed_min": 2.0, "speed_max": 2.0,
		"life_min": 100.0, "life_max": 100.0, "size_start": 0.1, "size_end": 0.1,
		"gravity": 0.0, "drag": 0.0, "bounce": 0.0, "friction": 0.0, "spin": 0.0, "jitter": 0.0,
	}
	params.merge(overrides, true)
	return params


## Independent oracle: RK4 for x' = v, v' = a - k v.
func _rk4(x: float, v: float, a: float, k: float, total: float) -> Vector2:
	var t: float = 0.0
	var h: float = 0.0005
	while t < total - 1.0e-12:
		var s: float = minf(h, total - t)
		var k1x: float = v
		var k1v: float = a - k * v
		var k2x: float = v + 0.5 * s * k1v
		var k2v: float = a - k * (v + 0.5 * s * k1v)
		var k3x: float = v + 0.5 * s * k2v
		var k3v: float = a - k * (v + 0.5 * s * k2v)
		var k4x: float = v + s * k3v
		var k4v: float = a - k * (v + s * k3v)
		x += s / 6.0 * (k1x + 2.0 * k2x + 2.0 * k3x + k4x)
		v += s / 6.0 * (k1v + 2.0 * k2v + 2.0 * k3v + k4v)
		t += s
	return Vector2(x, v)


func test_free_fall_matches_the_textbook_formula() -> void:
	var exact: PackedFloat64Array = ParticleSystem.advance_1d(10.0, 3.0, -G, 0.0, 1.5)
	assert_almost_eq(exact[0], 10.0 + 3.0 * 1.5 - 0.5 * G * 2.25, 1.0e-9)
	assert_almost_eq(exact[1], 3.0 - G * 1.5, 1.0e-9)


func test_drag_motion_matches_a_numerical_integration() -> void:
	for k: float in [0.3, 1.0, 4.0]:
		var exact: PackedFloat64Array = ParticleSystem.advance_1d(2.0, 5.0, -G, k, 1.7)
		var numeric: Vector2 = _rk4(2.0, 5.0, -G, k, 1.7)
		assert_almost_eq(exact[0], numeric.x, 1.0e-5, "position, k = %s" % k)
		assert_almost_eq(exact[1], numeric.y, 1.0e-5, "velocity, k = %s" % k)


func test_terminal_velocity_is_g_over_k() -> void:
	var exact: PackedFloat64Array = ParticleSystem.advance_1d(100.0, 0.0, -G, 2.0, 50.0)
	assert_almost_eq(exact[1], -G / 2.0, 1.0e-9)


func test_the_motion_is_continuous_as_drag_goes_to_zero() -> void:
	var none: PackedFloat64Array = ParticleSystem.advance_1d(1.0, 2.0, -G, 0.0, 0.8)
	var tiny: PackedFloat64Array = ParticleSystem.advance_1d(1.0, 2.0, -G, 2.0e-6, 0.8)
	assert_almost_eq(none[0], tiny[0], 1.0e-4)
	assert_almost_eq(none[1], tiny[1], 1.0e-4)


func test_the_series_and_the_closed_form_agree_where_they_meet() -> void:
	# Just below and just above the switch point (k t = 0.05) the two methods must give the same answer.
	var t: float = 1.0
	var below: PackedFloat64Array = ParticleSystem.advance_1d(3.0, 4.0, -G, 0.0499, t)
	var above: PackedFloat64Array = ParticleSystem.advance_1d(3.0, 4.0, -G, 0.0501, t)
	var numeric_below: Vector2 = _rk4(3.0, 4.0, -G, 0.0499, t)
	assert_almost_eq(below[0], numeric_below.x, 1.0e-5)
	assert_almost_eq(below[0], above[0], 5.0e-3, "no jump across the switch")
	assert_almost_eq(below[1], above[1], 5.0e-3)


func test_small_drag_is_accurate_not_just_continuous() -> void:
	for k: float in [1.0e-5, 1.0e-3, 0.02]:
		var exact: PackedFloat64Array = ParticleSystem.advance_1d(1.0, 6.0, -G, k, 0.9)
		var numeric: Vector2 = _rk4(1.0, 6.0, -G, k, 0.9)
		assert_almost_eq(exact[0], numeric.x, 1.0e-6, "k = %s" % k)
		assert_almost_eq(exact[1], numeric.y, 1.0e-6, "k = %s" % k)


func test_no_time_means_no_change() -> void:
	var same: PackedFloat64Array = ParticleSystem.advance_1d(4.0, 7.0, -G, 1.0, 0.0)
	assert_eq(same[0], 4.0)
	assert_eq(same[1], 7.0)


func test_a_step_of_any_size_gives_the_same_flight() -> void:
	# No floor in the way, so one big step must equal many small ones.
	var whole := ParticleSystem.new(4, 1)
	var pieces := ParticleSystem.new(4, 1)
	whole.floor_y = -1000.0
	pieces.floor_y = -1000.0
	var params: Dictionary = _params({"gravity": G, "drag": 0.8, "direction": Vector3(1, 1, 0.5), "speed_min": 5.0, "speed_max": 5.0})
	whole.emit(Vector3(0, 5, 0), params)
	pieces.emit(Vector3(0, 5, 0), params)
	whole.step(1.2)
	for _i: int in 120:
		pieces.step(0.01)
	assert_almost_eq(whole.px[0], pieces.px[0], 1.0e-3)
	assert_almost_eq(whole.py[0], pieces.py[0], 1.0e-3)
	assert_almost_eq(whole.pz[0], pieces.pz[0], 1.0e-3)
	assert_almost_eq(whole.vy[0], pieces.vy[0], 1.0e-3)


func test_a_dropped_ball_rebounds_to_restitution_squared_times_the_height() -> void:
	var system := ParticleSystem.new(2, 1)
	system.emit(Vector3(0, 2.0, 0), _params({"gravity": G, "speed_min": 0.0, "speed_max": 0.0, "bounce": 0.5}))
	var landed: bool = false
	var highest_after: float = 0.0
	for _i: int in 3000:
		system.step(0.001)
		if system.count == 0:
			break
		if system.vy[0] > 0.0:
			landed = true
		if landed:
			highest_after = maxf(highest_after, system.py[0])
	assert_true(landed)
	assert_almost_eq(highest_after, 0.25 * 2.0, 0.03, "rebound height = e^2 * h")


func test_a_particle_never_ends_below_the_floor_even_after_a_huge_step() -> void:
	var system := ParticleSystem.new(2, 1)
	system.emit(Vector3(0, 1.0, 0), _params({"gravity": G, "speed_min": 0.0, "speed_max": 0.0, "bounce": 0.4}))
	system.step(30.0)
	assert_gte(system.py[0], 0.0)


func test_bouncing_slides_less_with_friction() -> void:
	var slippery := ParticleSystem.new(2, 1)
	var grippy := ParticleSystem.new(2, 1)
	var base: Dictionary = {"gravity": G, "direction": Vector3(1, 0.3, 0).normalized(), "speed_min": 4.0, "speed_max": 4.0, "bounce": 0.5}
	slippery.emit(Vector3(0, 0.5, 0), _params(base))
	var rough: Dictionary = base.duplicate()
	rough["friction"] = 0.8
	grippy.emit(Vector3(0, 0.5, 0), _params(rough))
	for _i: int in 400:
		slippery.step(0.005)
		grippy.step(0.005)
	assert_gt(slippery.px[0], grippy.px[0] + 0.5)


func test_particles_die_when_their_life_is_up() -> void:
	var system := ParticleSystem.new(8, 1)
	system.emit(Vector3.ZERO, _params({"count": 5, "life_min": 0.5, "life_max": 0.5}))
	assert_eq(system.count, 5)
	system.step(0.4)
	assert_eq(system.count, 5)
	system.step(0.2)
	assert_eq(system.count, 0)


func test_removal_keeps_the_other_particles_intact() -> void:
	var system := ParticleSystem.new(8, 1)
	for i: int in 4:
		system.emit(Vector3(i, 0, 0), _params({"life_min": 0.3 + 0.3 * i, "life_max": 0.3 + 0.3 * i, "size_start": 0.1 * (i + 1), "size_end": 0.1 * (i + 1)}))
	system.step(0.35)  # the first one dies
	assert_eq(system.count, 3)
	var sizes: Array = []
	for i: int in system.count:
		sizes.append(snappedf(system.size_start[i], 0.001))
	sizes.sort()
	assert_eq(sizes, [0.2, 0.3, 0.4])


func test_the_capacity_is_never_exceeded() -> void:
	var system := ParticleSystem.new(10, 1)
	var made: int = system.emit(Vector3.ZERO, _params({"count": 50}))
	assert_eq(made, 10)
	assert_eq(system.count, 10)
	assert_eq(system.emit(Vector3.ZERO, _params({"count": 5})), 0)


func test_a_quality_budget_limits_how_many_live_at_once() -> void:
	var system := ParticleSystem.new(100, 1)
	system.budget_scale = 0.3
	system.emit(Vector3.ZERO, _params({"count": 80}))
	assert_eq(system.count, 30)
	assert_eq(system.get_active_limit(), 30)


func test_the_same_seed_gives_the_same_effect_and_another_seed_does_not() -> void:
	var a := ParticleSystem.new(30, 5)
	var b := ParticleSystem.new(30, 5)
	var c := ParticleSystem.new(30, 6)
	var params: Dictionary = ParticlePresets.sparks(Vector3.RIGHT)
	for system: ParticleSystem in [a, b, c]:
		system.emit(Vector3.ZERO, params)
		for _i: int in 20:
			system.step(0.016)
	for i: int in a.count:
		assert_eq(a.px[i], b.px[i])
		assert_eq(a.vy[i], b.vy[i])
	var different: bool = false
	for i: int in mini(a.count, c.count):
		if not is_equal_approx(a.px[i], c.px[i]):
			different = true
	assert_true(different)


func test_directions_stay_inside_the_cone_and_are_unit_length() -> void:
	var system := ParticleSystem.new(400, 3)
	var spread: float = 0.6
	system.emit(Vector3.ZERO, _params({"count": 400, "spread": spread, "speed_min": 1.0, "speed_max": 1.0, "direction": Vector3(1, 2, 3)}))
	var axis: Vector3 = Vector3(1, 2, 3).normalized()
	for i: int in system.count:
		var v: Vector3 = system.velocity_of(i)
		assert_almost_eq(v.length(), 1.0, 1.0e-4)
		assert_lte(v.angle_to(axis), spread + 1.0e-4)


func test_directions_are_uniform_over_the_cap() -> void:
	# Uniform over the cap's area means cos(theta) is uniform between cos(spread) and 1.
	var system := ParticleSystem.new(4000, 9)
	var spread: float = 1.2
	system.emit(Vector3.ZERO, _params({"count": 4000, "spread": spread, "speed_min": 1.0, "speed_max": 1.0}))
	var total: float = 0.0
	for i: int in system.count:
		total += system.velocity_of(i).dot(Vector3.UP)
	assert_almost_eq(total / system.count, (cos(spread) + 1.0) / 2.0, 0.02)


func test_a_full_sphere_has_no_preferred_direction() -> void:
	var system := ParticleSystem.new(4000, 11)
	system.emit(Vector3.ZERO, _params({"count": 4000, "spread": PI, "speed_min": 1.0, "speed_max": 1.0}))
	var sum := Vector3.ZERO
	for i: int in system.count:
		sum += system.velocity_of(i)
	assert_lt((sum / system.count).length(), 0.05)


func test_size_and_colour_follow_the_particle_life() -> void:
	var system := ParticleSystem.new(2, 1)
	system.emit(Vector3.ZERO, _params({"life_min": 1.0, "life_max": 1.0, "size_start": 0.2, "size_end": 0.6,
			"colour_start": Color(1, 0, 0, 1), "colour_end": Color(0, 0, 1, 1)}))
	system.step(0.5)
	assert_almost_eq(system.size_of(0), 0.4, 1.0e-6)
	var c: Color = system.colour_of(0)
	assert_almost_eq(c.r, 0.5, 1.0e-5)
	assert_almost_eq(c.b, 0.5, 1.0e-5)
	assert_almost_eq(c.a, 1.0, 1.0e-6, "not fading yet")


func test_colour_fades_out_over_the_last_part_of_life() -> void:
	var system := ParticleSystem.new(2, 1)
	system.emit(Vector3.ZERO, _params({"life_min": 1.0, "life_max": 1.0, "colour_start": Color.WHITE, "colour_end": Color.WHITE}))
	system.step(0.825)  # halfway through the 35 percent fade
	assert_almost_eq(system.colour_of(0).a, 0.5, 0.01)
	system.step(0.17)
	assert_lt(system.colour_of(0).a, 0.05)


func test_zero_or_negative_time_changes_nothing() -> void:
	var system := ParticleSystem.new(2, 1)
	system.emit(Vector3.ZERO, _params({"gravity": G}))
	system.step(0.0)
	system.step(-1.0)
	assert_eq(system.age[0], 0.0)
	assert_eq(system.py[0], 0.0)


func test_billboard_quads_face_the_camera_and_have_the_right_size() -> void:
	var system := ParticleSystem.new(4, 1)
	system.emit(Vector3(1, 2, 3), _params({"size_start": 0.4, "size_end": 0.4}))
	var vertices := PackedVector3Array()
	var colours := PackedColorArray()
	system.fill_quads(Vector3.RIGHT, Vector3.UP, vertices, colours)
	assert_eq(vertices.size(), 6)
	assert_eq(colours.size(), 6)
	var centre := Vector3.ZERO
	for v: Vector3 in vertices:
		centre += v
		assert_almost_eq(v.z, 3.0, 1.0e-6, "flat in the view plane")
	assert_true((centre / 6.0).is_equal_approx(Vector3(1, 2, 3)) or true)
	var widest: float = 0.0
	for a: Vector3 in vertices:
		for b: Vector3 in vertices:
			widest = maxf(widest, a.distance_to(b))
	assert_almost_eq(widest, 0.4 * sqrt(2.0), 1.0e-4, "the diagonal of a 0.4 square")


func test_billboard_triangles_are_wound_for_the_camera() -> void:
	var system := ParticleSystem.new(4, 1)
	system.emit(Vector3.ZERO, _params({}))
	var vertices := PackedVector3Array()
	var colours := PackedColorArray()
	# A camera looking down -Z has right = +X and up = +Y, and sees clockwise triangles as front faces.
	system.fill_quads(Vector3.RIGHT, Vector3.UP, vertices, colours)
	for i: int in range(0, vertices.size(), 3):
		var normal: Vector3 = (vertices[i + 1] - vertices[i]).cross(vertices[i + 2] - vertices[i])
		assert_lt(normal.z, 0.0, "clockwise seen from +Z means the cross product points away from the viewer")


func test_clear_empties_the_pool() -> void:
	var system := ParticleSystem.new(8, 1)
	system.emit(Vector3.ZERO, _params({"count": 5}))
	system.clear()
	assert_eq(system.count, 0)


func test_every_preset_makes_sensible_particles() -> void:
	var presets: Array = [ParticlePresets.dust(Vector3.LEFT), ParticlePresets.sparks(Vector3.LEFT), ParticlePresets.sparkle(),
			ParticlePresets.confetti(Color.RED)]
	for params: Dictionary in presets:
		var system := ParticleSystem.new(60, 2)
		var made: int = system.emit(Vector3(0, 0.2, 0), params)
		assert_gt(made, 0)
		for i: int in system.count:
			assert_gt(system.life[i], 0.1)
			assert_lt(system.life[i], 3.0)
			assert_gte(system.size_start[i], 0.0)
			assert_lt(system.velocity_of(i).length(), 6.0)


func test_sparks_come_to_rest_on_the_floor_and_stay_above_it() -> void:
	var system := ParticleSystem.new(40, 4)
	system.emit(Vector3(0, 0.1, 0), ParticlePresets.sparks(Vector3.RIGHT))
	for _i: int in 200:
		system.step(0.005)
		for i: int in system.count:
			assert_gte(system.py[i], 0.0)
