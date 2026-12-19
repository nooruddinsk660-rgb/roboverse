extends GutTest
## PipModel: how Pip is placed and turned from the simulation pose, how the
## wheels spin, and that the model is small and sits on the floor.

var _pip: PipModel = null


func before_each() -> void:
	_pip = PipModel.new()
	add_child_autofree(_pip)


func test_pose_puts_pip_on_the_tile_centre() -> void:
	var transform: Transform3D = PipModel.pose_transform(3.0, 5.0, 0.0)
	assert_eq(transform.origin, Vector3(3, 0, 5))


func test_pose_follows_fractional_positions() -> void:
	assert_eq(PipModel.pose_transform(1.5, 2.25, 0.0).origin, Vector3(1.5, 0, 2.25))


func test_pip_faces_the_way_the_simulation_heading_points() -> void:
	# The nose points along local +X; after the pose it must point where the heading says.
	for heading: int in [Heading.EAST, Heading.SOUTH, Heading.WEST, Heading.NORTH]:
		var transform: Transform3D = PipModel.pose_transform(0.0, 0.0, Heading.angle(heading))
		var nose: Vector3 = transform.basis * Vector3.RIGHT
		var step: Vector2i = Heading.delta(heading)
		assert_almost_eq(nose.x, float(step.x), 0.001, "heading %s x" % Heading.to_name(heading))
		assert_almost_eq(nose.z, float(step.y), 0.001, "heading %s z" % Heading.to_name(heading))
		assert_almost_eq(nose.y, 0.0, 0.001)


func test_turning_clockwise_on_screen_turns_east_toward_south() -> void:
	var halfway: Vector3 = PipModel.pose_transform(0, 0, PI * 0.25).basis * Vector3.RIGHT
	assert_gt(halfway.x, 0.0)
	assert_gt(halfway.z, 0.0, "a quarter turn clockwise from east leans toward south (screen down)")


func test_pip_stays_upright() -> void:
	var transform: Transform3D = PipModel.pose_transform(2, 2, 1.0)
	assert_almost_eq((transform.basis * Vector3.UP).y, 1.0, 0.001)


func test_set_pose_moves_the_node() -> void:
	_pip.set_pose(4.0, 1.0, PI * 0.5)
	assert_eq(_pip.position, Vector3(4, 0, 1))
	assert_almost_eq((_pip.transform.basis * Vector3.RIGHT).z, 1.0, 0.001)


func test_driving_forward_spins_both_wheels_the_rolling_way() -> void:
	_pip.spin_wheels(Vector2(1.0, 1.0), 0.1)
	assert_lt(_pip.get_left_wheel().rotation.z, 0.0)
	assert_lt(_pip.get_right_wheel().rotation.z, 0.0)
	assert_almost_eq(_pip.get_left_wheel().rotation.z, _pip.get_right_wheel().rotation.z, 0.0001)


func test_wheel_spin_matches_the_distance_travelled() -> void:
	# One tile of rim travel turns a wheel of radius r by 1 / r radians.
	_pip.spin_wheels(Vector2(2.0, 2.0), 0.5)
	assert_almost_eq(absf(_pip.get_left_wheel().rotation.z), 1.0 / PipModel.WHEEL_RADIUS, 0.001)


func test_turning_in_place_spins_the_wheels_opposite_ways() -> void:
	_pip.spin_wheels(Vector2(-0.5, 0.5), 0.1)
	assert_gt(_pip.get_left_wheel().rotation.z, 0.0)
	assert_lt(_pip.get_right_wheel().rotation.z, 0.0)


func test_standing_still_does_not_spin_the_wheels() -> void:
	_pip.spin_wheels(Vector2.ZERO, 1.0)
	assert_eq(_pip.get_left_wheel().rotation.z, 0.0)
	assert_eq(_pip.get_right_wheel().rotation.z, 0.0)


func test_the_wheels_touch_the_floor() -> void:
	assert_almost_eq(_pip.get_left_wheel().position.y, PipModel.WHEEL_RADIUS, 0.001)
	assert_almost_eq(_pip.get_right_wheel().position.y, PipModel.WHEEL_RADIUS, 0.001)
	assert_almost_eq(_pip.get_left_wheel().position.z, -PipModel.WHEEL_SIDE, 0.001)
	assert_almost_eq(_pip.get_right_wheel().position.z, PipModel.WHEEL_SIDE, 0.001)


func test_pip_has_all_its_parts() -> void:
	for part: String in ["Hull", "Visor", "Eye", "LeftWheel", "RightWheel", "Caster", "Antenna", "Bulb", "BlobShadow"]:
		assert_not_null(_pip.find_child(part, true, false), part)


func test_pip_fits_inside_one_tile() -> void:
	var hull: MeshInstance3D = _pip.find_child("Hull", true, false)
	var box: AABB = hull.get_aabb()
	assert_gt(box.position.x, -0.5)
	assert_lt(box.end.x, 0.5)
	assert_gt(box.position.z, -0.5)
	assert_lt(box.end.z, 0.5)
	assert_lt(box.end.y, 0.6, "low enough to be seen over the walls from above")


func test_pip_is_cheap_to_draw() -> void:
	var count: int = _pip.find_children("*", "MeshInstance3D", true, false).size()
	assert_lte(count, 16, "a handful of meshes")


func test_the_blob_shadow_lies_flat_just_above_the_floor() -> void:
	var blob: MeshInstance3D = _pip.find_child("BlobShadow", true, false)
	assert_gt(blob.position.y, 0.0)
	assert_lt(blob.position.y, 0.05)
	assert_almost_eq((blob.transform.basis * Vector3.BACK).y, 1.0, 0.01, "the quad faces up")
