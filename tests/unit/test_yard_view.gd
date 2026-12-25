extends GutTest
## YardView: camera framing on every mission and screen shape, following the
## simulation, the bolt pick-up, and the bump wobble.

const ASPECTS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1600, 720), Vector2i(900, 720), Vector2i(700, 700), Vector2i(1920, 800)]

var _campaign: Campaign = null


func before_all() -> void:
	_campaign = Campaign.load_default().campaign


func _mission(number: int) -> MissionDefinition:
	return _campaign.get_mission(_campaign.all_mission_ids()[number - 1])


func _view_in_viewport(size: Vector2i) -> Array:
	var viewport := SubViewport.new()
	viewport.size = size
	add_child_autofree(viewport)
	var view := YardView.new()
	viewport.add_child(view)
	view.set_view_size(Vector2(size))
	return [viewport, view]


func test_the_whole_map_is_in_view_on_every_mission_and_screen_shape() -> void:
	for number: int in range(1, 6):
		for size: Vector2i in ASPECTS:
			var pair: Array = _view_in_viewport(size)
			var view: YardView = pair[1]
			var mission: MissionDefinition = _mission(number)
			view.show_mission(mission.grid, mission.start_heading)
			var camera: Camera3D = view.get_camera()
			for point: Vector3 in view.get_yard().get_frame_points():
				assert_false(camera.is_position_behind(point), "mission %d %s" % [number, str(size)])
				var screen: Vector2 = camera.unproject_position(point)
				assert_true(screen.x > 0.0 and screen.x < size.x and screen.y > 0.0 and screen.y < size.y,
						"mission %d in %s: %s -> %s" % [number, str(size), str(point), str(screen)])


func test_the_framing_is_tight_not_tiny() -> void:
	# On a wide screen a small map should still fill a good part of the picture.
	for number: int in range(1, 6):
		var pair: Array = _view_in_viewport(Vector2i(1280, 720))
		var view: YardView = pair[1]
		var mission: MissionDefinition = _mission(number)
		view.show_mission(mission.grid, mission.start_heading)
		var camera: Camera3D = view.get_camera()
		var low := Vector2(99999, 99999)
		var high := Vector2(-99999, -99999)
		for point: Vector3 in view.get_yard().get_frame_points():
			var screen: Vector2 = camera.unproject_position(point)
			low = low.min(screen)
			high = high.max(screen)
		var fill: float = maxf((high.x - low.x) / 1280.0, (high.y - low.y) / 720.0)
		assert_gt(fill, 0.8, "mission %d fills most of one dimension (%.2f)" % [number, fill])


func test_fit_distance_grows_for_a_bigger_map_and_a_narrower_screen() -> void:
	var small: Array[Vector3] = [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]
	var big: Array[Vector3] = [Vector3(-3, 0, -3), Vector3(3, 0, -3), Vector3(3, 0, 3), Vector3(-3, 0, 3)]
	var near: float = YardView.fit_distance(small, Vector3.ZERO, 60.0, 30.0, 1.78, 0.05)
	var far: float = YardView.fit_distance(big, Vector3.ZERO, 60.0, 30.0, 1.78, 0.05)
	var narrow: float = YardView.fit_distance(small, Vector3.ZERO, 60.0, 30.0, 0.8, 0.05)
	assert_gt(far, near * 2.5)
	assert_gt(narrow, near)


func test_a_larger_margin_means_a_greater_distance() -> void:
	var points: Array[Vector3] = [Vector3(-2, 0, -2), Vector3(2, 0, 2)]
	var tight: float = YardView.fit_distance(points, Vector3.ZERO, 60.0, 30.0, 1.78, 0.02)
	var loose: float = YardView.fit_distance(points, Vector3.ZERO, 60.0, 30.0, 1.78, 0.2)
	assert_gt(loose, tight)


func test_showing_another_mission_replaces_the_yard() -> void:
	var pair: Array = _view_in_viewport(Vector2i(1280, 720))
	var view: YardView = pair[1]
	view.show_mission(_mission(1).grid, _mission(1).start_heading)
	var first: Yard = view.get_yard()
	view.show_mission(_mission(2).grid, _mission(2).start_heading)
	await get_tree().process_frame
	assert_ne(view.get_yard(), first)
	var yards: int = 0
	for child: Node in view.get_children():
		if child is Yard:
			yards += 1
	assert_eq(yards, 1, "exactly one yard is attached")


func test_pip_starts_on_the_start_tile_facing_the_start_heading() -> void:
	for number: int in range(1, 6):
		var pair: Array = _view_in_viewport(Vector2i(1280, 720))
		var view: YardView = pair[1]
		var mission: MissionDefinition = _mission(number)
		view.show_mission(mission.grid, mission.start_heading)
		var start: Vector2i = mission.grid.get_start()
		assert_eq(view.get_pip().position, Vector3(start.x, 0, start.y), "mission %d" % number)
		var nose: Vector3 = view.get_pip().transform.basis * Vector3.RIGHT
		var step: Vector2i = Heading.delta(mission.start_heading)
		assert_almost_eq(nose.x, float(step.x), 0.001)
		assert_almost_eq(nose.z, float(step.y), 0.001)


func _run(mission: MissionDefinition, ticks: int) -> ProgramRunner:
	var runner := ProgramRunner.new()
	runner.load_run(mission.grid, mission.start_heading, mission.reference, mission.rules)
	runner.start()
	for _i: int in ticks:
		runner.tick()
	return runner


func test_pip_follows_the_kernel_pose() -> void:
	var pair: Array = _view_in_viewport(Vector2i(1280, 720))
	var view: YardView = pair[1]
	var mission: MissionDefinition = _mission(1)
	view.show_mission(mission.grid, mission.start_heading)
	var runner: ProgramRunner = _run(mission, 45)
	view.bind_kernel(runner.get_kernel())
	view._process(0.016)
	var kernel: SimKernel = runner.get_kernel()
	var expected: Transform3D = PipModel.pose_transform(kernel.get_animation_x(), kernel.get_animation_y(), kernel.get_animation_theta())
	assert_true(view.get_pip().transform.origin.is_equal_approx(expected.origin))
	assert_true(view.get_pip().transform.basis.is_equal_approx(expected.basis))
	assert_gt(view.get_pip().position.distance_to(Vector3(mission.grid.get_start().x, 0, mission.grid.get_start().y)), 0.05, "Pip has moved")


func test_the_wheels_spin_while_driving() -> void:
	var pair: Array = _view_in_viewport(Vector2i(1280, 720))
	var view: YardView = pair[1]
	var mission: MissionDefinition = _mission(1)
	view.show_mission(mission.grid, mission.start_heading)
	var runner: ProgramRunner = _run(mission, 0)
	var guard: int = 0
	while absf(runner.get_kernel().get_wheel_speeds().x) < 0.01 and guard < 200:
		runner.tick()
		guard += 1
	assert_gt(absf(runner.get_kernel().get_wheel_speeds().x), 0.0, "the sim is moving the wheels")
	view.bind_kernel(runner.get_kernel())
	view._process(0.05)
	assert_lt(view.get_pip().get_left_wheel().rotation.z, 0.0)


func test_a_kernel_with_no_map_leaves_pip_at_the_start() -> void:
	var pair: Array = _view_in_viewport(Vector2i(1280, 720))
	var view: YardView = pair[1]
	var mission: MissionDefinition = _mission(3)
	view.show_mission(mission.grid, mission.start_heading)
	view.bind_kernel(SimKernel.new())
	view._process(0.016)
	var start: Vector2i = mission.grid.get_start()
	assert_eq(view.get_pip().position, Vector3(start.x, 0, start.y))


func test_the_bolt_vanishes_after_pip_collects_it() -> void:
	var pair: Array = _view_in_viewport(Vector2i(1280, 720))
	var view: YardView = pair[1]
	var mission: MissionDefinition = _mission(1)
	view.show_mission(mission.grid, mission.start_heading)
	var runner: ProgramRunner = _run(mission, 0)
	view.bind_kernel(runner.get_kernel())
	view._process(0.016)
	assert_true(view.get_yard().bolt.visible, "still there before the run")
	runner.run_to_end()
	assert_true(runner.get_kernel().is_bonus_collected())
	for _i: int in 30:
		view._process(0.05)
	assert_false(view.get_yard().bolt.visible, "picked up")


func test_the_bolt_comes_back_when_the_run_is_reset() -> void:
	var pair: Array = _view_in_viewport(Vector2i(1280, 720))
	var view: YardView = pair[1]
	var mission: MissionDefinition = _mission(1)
	view.show_mission(mission.grid, mission.start_heading)
	var runner: ProgramRunner = _run(mission, 0)
	view.bind_kernel(runner.get_kernel())
	runner.run_to_end()
	for _i: int in 30:
		view._process(0.05)
	runner.reset()
	view._process(0.016)
	assert_true(view.get_yard().bolt.visible)
	assert_eq(view.get_yard().bolt.scale, Vector3.ONE)


func test_a_bump_knocks_the_body_then_it_settles() -> void:
	var pair: Array = _view_in_viewport(Vector2i(1280, 720))
	var view: YardView = pair[1]
	var mission: MissionDefinition = _mission(2)
	view.show_mission(mission.grid, mission.start_heading)
	var feel := FeelDirector.new()
	add_child_autofree(feel)
	view.set_feel(feel)
	view.wobble()
	feel.step(0.03)
	view._process(0.03)
	assert_lt(view.get_pip().get_body().rotation.z, 0.0, "the nose dips")
	assert_ne(view.get_pip().get_body().rotation.x, 0.0, "and it rolls")
	for _i: int in 200:
		feel.step(0.02)
		view._process(0.02)
	assert_almost_eq(view.get_pip().get_body().rotation.z, 0.0, 0.003, "back to level")


func test_the_flag_sways_and_the_bolt_spins() -> void:
	var pair: Array = _view_in_viewport(Vector2i(1280, 720))
	var view: YardView = pair[1]
	var mission: MissionDefinition = _mission(1)
	view.show_mission(mission.grid, mission.start_heading)
	view._process(0.3)
	var flag_a: float = view.get_yard().flag_pennant.rotation.y
	var spin_a: float = view.get_yard().bolt.rotation.y
	view._process(0.3)
	assert_ne(view.get_yard().flag_pennant.rotation.y, flag_a)
	assert_ne(view.get_yard().bolt.rotation.y, spin_a)


func test_the_view_has_a_camera_light_and_environment() -> void:
	var pair: Array = _view_in_viewport(Vector2i(1280, 720))
	var view: YardView = pair[1]
	assert_not_null(view.get_camera())
	assert_not_null(view.find_child("Sun", true, false))
	assert_not_null(view.find_child("Environment", true, false))
	assert_false((view.find_child("Sun", true, false) as DirectionalLight3D).shadow_enabled, "no real shadows on a phone yet")


# ------------------------------------------- picture inside part of the screen ----

const REGIONS: Array[Rect2] = [
	Rect2(12, 160, 930, 540),   # the real layout: left of the controls, below the title
	Rect2(0, 0, 640, 720),      # the left half
	Rect2(640, 100, 640, 400),  # the right half
	Rect2(100, 100, 300, 300),  # a small square
]


func _region_view(screen: Vector2i, region: Rect2) -> YardView:
	var viewport := SubViewport.new()
	viewport.size = screen
	add_child_autofree(viewport)
	var view := YardView.new()
	viewport.add_child(view)
	view.set_screen_region(Vector2(screen), region)
	return view


func test_the_map_fits_inside_the_picture_region_on_every_mission() -> void:
	for number: int in range(1, 6):
		for region: Rect2 in REGIONS:
			var view: YardView = _region_view(Vector2i(1280, 720), region)
			var mission: MissionDefinition = _mission(number)
			view.show_mission(mission.grid, mission.start_heading)
			var camera: Camera3D = view.get_camera()
			for point: Vector3 in view.get_yard().get_frame_points():
				var screen: Vector2 = camera.unproject_position(point)
				assert_true(region.grow(1.0).has_point(screen), "mission %d region %s: %s" % [number, str(region), str(screen)])


func test_the_map_is_centred_in_the_picture_region() -> void:
	for number: int in range(1, 6):
		for region: Rect2 in REGIONS:
			var view: YardView = _region_view(Vector2i(1280, 720), region)
			var mission: MissionDefinition = _mission(number)
			view.show_mission(mission.grid, mission.start_heading)
			var low := Vector2(INF, INF)
			var high := Vector2(-INF, -INF)
			for point: Vector3 in view.get_yard().get_frame_points():
				var screen: Vector2 = view.get_camera().unproject_position(point)
				low = low.min(screen)
				high = high.max(screen)
			var centre: Vector2 = (low + high) * 0.5
			assert_lt(absf(centre.x - region.get_center().x), region.size.x * 0.07, "mission %d x in %s" % [number, str(region)])
			assert_lt(absf(centre.y - region.get_center().y), region.size.y * 0.07, "mission %d y in %s" % [number, str(region)])


func test_the_map_fills_most_of_the_region() -> void:
	for number: int in range(1, 6):
		var region: Rect2 = REGIONS[0]
		var view: YardView = _region_view(Vector2i(1280, 720), region)
		var mission: MissionDefinition = _mission(number)
		view.show_mission(mission.grid, mission.start_heading)
		var low := Vector2(INF, INF)
		var high := Vector2(-INF, -INF)
		for point: Vector3 in view.get_yard().get_frame_points():
			var screen: Vector2 = view.get_camera().unproject_position(point)
			low = low.min(screen)
			high = high.max(screen)
		var fill: float = maxf((high.x - low.x) / region.size.x, (high.y - low.y) / region.size.y)
		assert_gt(fill, 0.8, "mission %d fills the region (%.2f)" % [number, fill])


func test_a_full_screen_region_gives_the_same_distance_as_the_screen_fit() -> void:
	var points: Array[Vector3] = [Vector3(-2, 0, -2), Vector3(3, 0.4, 2)]
	var screen := Vector2(1600, 720)
	var region: Dictionary = YardView.fit_region(points, Vector3.ZERO, 64.0, 30.0, screen, Rect2(Vector2.ZERO, screen), 0.06)
	assert_almost_eq(float(region["distance"]), YardView.fit_distance(points, Vector3.ZERO, 64.0, 30.0, screen.x / screen.y, 0.06), 0.001)


func test_a_smaller_region_needs_a_greater_distance() -> void:
	var points: Array[Vector3] = [Vector3(-2, 0, -2), Vector3(3, 0.4, 2)]
	var screen := Vector2(1280, 720)
	var big: float = YardView.fit_region(points, Vector3.ZERO, 64.0, 30.0, screen, Rect2(0, 0, 1280, 720), 0.06)["distance"]
	var small: float = YardView.fit_region(points, Vector3.ZERO, 64.0, 30.0, screen, Rect2(0, 0, 640, 360), 0.06)["distance"]
	assert_gt(small, big * 1.5)


func test_the_camera_uses_a_frustum_so_the_picture_can_sit_beside_the_controls() -> void:
	var view: YardView = _region_view(Vector2i(1280, 720), REGIONS[0])
	view.show_mission(_mission(1).grid, _mission(1).start_heading)
	assert_eq(view.get_camera().projection, Camera3D.PROJECTION_FRUSTUM)
	assert_ne(view.get_camera().frustum_offset, Vector2.ZERO, "off-centre region means an off-centre view")


func test_the_scene_avoids_the_features_that_blanked_the_first_phone() -> void:
	var view: YardView = _region_view(Vector2i(1280, 720), REGIONS[0])
	var world: WorldEnvironment = view.find_child("Environment", true, false)
	var environment: Environment = world.environment
	assert_null(environment.sky, "no sky")
	assert_eq(environment.reflected_light_source, Environment.REFLECTION_SOURCE_DISABLED)
	assert_eq(environment.ambient_light_source, Environment.AMBIENT_SOURCE_COLOR)
	assert_eq(environment.background_mode, Environment.BG_COLOR)


func test_refit_with_no_yard_or_no_screen_is_safe() -> void:
	var view := YardView.new()
	add_child_autofree(view)
	view.refit()
	view.set_screen_region(Vector2.ZERO, Rect2())
	assert_not_null(view.get_camera())


# ------------------------------------------------------------- effects safety ----

func test_the_worst_camera_effects_still_keep_the_whole_map_in_the_picture() -> void:
	# The strongest push-in with the largest shake and drift in every direction, on every mission.
	var region := Rect2(12, 160, 930, 540)
	var extreme: float = CameraRig.worst_case_offset_ndc()
	for number: int in range(1, 6):
		var view: YardView = _region_view(Vector2i(1600, 720), region)
		var mission: MissionDefinition = _mission(number)
		view.show_mission(mission.grid, mission.start_heading)
		for x: float in [-extreme, extreme]:
			for y: float in [-extreme, extreme]:
				view.apply_camera_effect(0.97, Vector2(x, y))
				for point: Vector3 in view.get_yard().get_frame_points():
					var screen: Vector2 = view.get_camera().unproject_position(point)
					assert_true(region.has_point(screen), "mission %d offset (%s, %s): %s" % [number, x, y, str(screen)])


func test_camera_effects_change_zoom_and_offset_and_can_be_undone() -> void:
	var view: YardView = _region_view(Vector2i(1280, 720), REGIONS[0])
	view.show_mission(_mission(1).grid, _mission(1).start_heading)
	var size: float = view.get_camera().size
	var offset: Vector2 = view.get_camera().frustum_offset
	view.apply_camera_effect(1.1, Vector2(0.01, 0.0))
	assert_almost_eq(view.get_camera().size, size * 1.1, 1.0e-5)
	assert_ne(view.get_camera().frustum_offset, offset)
	view.apply_camera_effect(1.0, Vector2.ZERO)
	assert_almost_eq(view.get_camera().size, size, 1.0e-6)
	assert_true(view.get_camera().frustum_offset.is_equal_approx(offset))


func test_shadows_can_be_switched_on_and_off() -> void:
	var view: YardView = _region_view(Vector2i(1280, 720), REGIONS[0])
	view.show_mission(_mission(1).grid, _mission(1).start_heading)
	assert_false(view.get_sun().shadow_enabled)
	view.set_shadows(true)
	assert_true(view.get_sun().shadow_enabled)
	assert_eq(view.get_yard().wall_mesh.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	assert_false((view.get_pip().find_child("BlobShadow", true, false) as Node3D).visible, "real shadow replaces the blob")
	view.set_shadows(false)
	assert_false(view.get_sun().shadow_enabled)
	assert_true((view.get_pip().find_child("BlobShadow", true, false) as Node3D).visible)


func test_the_view_takes_pips_body_pose_from_the_effects() -> void:
	var view: YardView = _region_view(Vector2i(1280, 720), REGIONS[0])
	view.show_mission(_mission(1).grid, _mission(1).start_heading)
	var feel := FeelDirector.new()
	add_child_autofree(feel)
	view.set_feel(feel)
	feel.body.pitch.value = 0.1
	feel.body.roll.value = -0.05
	view._process(0.016)
	assert_almost_eq(view.get_pip().get_body().rotation.z, 0.1, 1.0e-5)
	assert_almost_eq(view.get_pip().get_body().rotation.x, -0.05, 1.0e-5)
