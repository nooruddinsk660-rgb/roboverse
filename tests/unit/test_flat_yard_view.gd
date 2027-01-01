extends GutTest
## FlatYardView: the 2D fallback picture. Its layout maths, how it follows the
## simulation, and that it draws every mission.

var _campaign: Campaign = null


func before_all() -> void:
	_campaign = Campaign.load_default().campaign


func _mission(number: int) -> MissionDefinition:
	return _campaign.get_mission(_campaign.all_mission_ids()[number - 1])


func _view(area: Vector2 = Vector2(900, 540)) -> FlatYardView:
	var view := FlatYardView.new()
	view.size = area
	add_child_autofree(view)
	return view


func test_the_layout_fits_the_map_inside_the_area() -> void:
	for area: Vector2 in [Vector2(900, 540), Vector2(500, 500), Vector2(1200, 300), Vector2(300, 900)]:
		for number: int in range(1, 6):
			var grid: WorldGrid = _mission(number).grid
			var fit: Dictionary = FlatYardView.layout(area, grid.get_width(), grid.get_height())
			var tile: float = fit["tile"]
			var origin: Vector2 = fit["origin"]
			assert_gte(origin.x, 0.0, "%s mission %d left" % [str(area), number])
			assert_gte(origin.y, 0.0, "%s mission %d top" % [str(area), number])
			assert_lte(origin.x + grid.get_width() * tile, area.x + 0.01)
			assert_lte(origin.y + grid.get_height() * tile, area.y + 0.01)


func test_the_layout_is_centred_and_leaves_a_margin() -> void:
	var fit: Dictionary = FlatYardView.layout(Vector2(1000, 600), 6, 3)
	var tile: float = fit["tile"]
	var origin: Vector2 = fit["origin"]
	assert_almost_eq(origin.x, 1000.0 - (origin.x + 6.0 * tile), 0.01, "equal space left and right")
	assert_almost_eq(origin.y, 600.0 - (origin.y + 3.0 * tile), 0.01, "equal space above and below")
	assert_lt(6.0 * tile, 1000.0, "a margin remains")


func test_tiles_are_square_and_as_large_as_the_area_allows() -> void:
	var fit: Dictionary = FlatYardView.layout(Vector2(1000, 600), 6, 5)
	assert_almost_eq(float(fit["tile"]), minf(1000.0 / 7.2, 600.0 / 6.2), 0.001)


func test_a_tiny_area_still_gives_a_positive_tile() -> void:
	assert_gte(float(FlatYardView.layout(Vector2(0, 0), 6, 5)["tile"]), 1.0)


func test_tile_centres_follow_pose_coordinates() -> void:
	var origin := Vector2(100, 50)
	assert_eq(FlatYardView.tile_centre(origin, 40.0, 0.0, 0.0), Vector2(120, 70))
	assert_eq(FlatYardView.tile_centre(origin, 40.0, 2.0, 1.0), Vector2(200, 110))
	assert_eq(FlatYardView.tile_centre(origin, 40.0, 1.5, 0.5), Vector2(180, 90))


func test_every_mission_draws_without_trouble() -> void:
	var view: FlatYardView = _view()
	for number: int in range(1, 6):
		var mission: MissionDefinition = _mission(number)
		view.show_mission(mission.grid, mission.start_heading)
		await get_tree().process_frame
		assert_true(view.is_inside_tree())
		assert_gt(float(view.get_layout()["tile"]), 10.0)


func test_drawing_before_any_mission_is_safe() -> void:
	var view: FlatYardView = _view()
	await get_tree().process_frame
	assert_eq(float(view.get_layout()["tile"]), 1.0)


func test_it_follows_the_simulation() -> void:
	var view: FlatYardView = _view()
	var mission: MissionDefinition = _mission(1)
	view.show_mission(mission.grid, mission.start_heading)
	var runner := ProgramRunner.new()
	runner.load_run(mission.grid, mission.start_heading, mission.reference, mission.rules)
	runner.start()
	for _i: int in 45:
		runner.tick()
	view.bind_kernel(runner.get_kernel())
	view._process(0.016)
	assert_almost_eq(view._pose.x, runner.get_kernel().get_animation_x(), 0.0001)
	assert_almost_eq(view._pose.y, runner.get_kernel().get_animation_y(), 0.0001)
	assert_almost_eq(view._pose.z, runner.get_kernel().get_animation_theta(), 0.0001)
	assert_gt(view._pose.x, float(mission.grid.get_start().x), "Pip has moved")


func test_it_starts_at_the_start_tile_facing_the_start_heading() -> void:
	var view: FlatYardView = _view()
	var mission: MissionDefinition = _mission(2)
	view.show_mission(mission.grid, mission.start_heading)
	var start: Vector2i = mission.grid.get_start()
	assert_eq(view._pose, Vector3(start.x, start.y, Heading.angle(mission.start_heading)))


func test_the_wheel_marks_advance_while_driving() -> void:
	var view: FlatYardView = _view()
	var mission: MissionDefinition = _mission(1)
	view.show_mission(mission.grid, mission.start_heading)
	var runner := ProgramRunner.new()
	runner.load_run(mission.grid, mission.start_heading, mission.reference, mission.rules)
	runner.start()
	var guard: int = 0
	while absf(runner.get_kernel().get_wheel_speeds().x) < 0.01 and guard < 200:
		runner.tick()
		guard += 1
	view.bind_kernel(runner.get_kernel())
	view._process(0.05)
	assert_gt(view._wheel_left, 0.0)
	assert_gt(view._wheel_right, 0.0)


func test_the_bolt_vanishes_after_pick_up_and_returns_on_reset() -> void:
	var view: FlatYardView = _view()
	var mission: MissionDefinition = _mission(1)
	view.show_mission(mission.grid, mission.start_heading)
	var runner := ProgramRunner.new()
	runner.load_run(mission.grid, mission.start_heading, mission.reference, mission.rules)
	runner.start()
	view.bind_kernel(runner.get_kernel())
	view._process(0.016)
	assert_true(view._bolt_visible)
	runner.run_to_end()
	for _i: int in 30:
		view._process(0.05)
	assert_false(view._bolt_visible)
	runner.reset()
	view._process(0.016)
	assert_true(view._bolt_visible)


func test_a_bump_knocks_the_body_and_it_settles() -> void:
	var view: FlatYardView = _view()
	var mission: MissionDefinition = _mission(2)
	view.show_mission(mission.grid, mission.start_heading)
	var feel := FeelDirector.new()
	add_child_autofree(feel)
	view.set_feel(feel)
	view.wobble()
	feel.step(0.03)
	assert_ne(feel.body.get_roll(), 0.0)
	for _i: int in 200:
		feel.step(0.02)
	assert_almost_eq(feel.body.get_roll(), 0.0, 0.002)
