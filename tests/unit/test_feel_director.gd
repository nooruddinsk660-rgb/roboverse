extends GutTest
## FeelDirector and ParticleView3D: effects follow what happens in the simulation.

var _campaign: Campaign = null


func before_all() -> void:
	_campaign = Campaign.load_default().campaign


func _mission(number: int) -> MissionDefinition:
	return _campaign.get_mission(_campaign.all_mission_ids()[number - 1])


func _director(number: int = 1) -> FeelDirector:
	var director := FeelDirector.new()
	add_child_autofree(director)
	var mission: MissionDefinition = _mission(number)
	director.on_mission_opened(mission.grid.get_start(), mission.start_heading, mission.grid.get_goal())
	return director


func _runner(number: int) -> ProgramRunner:
	var mission: MissionDefinition = _mission(number)
	var runner := ProgramRunner.new()
	runner.load_run(mission.grid, mission.start_heading, mission.reference, mission.rules)
	runner.start()
	return runner


func _play(director: FeelDirector, runner: ProgramRunner, frames: int) -> void:
	director.bind_kernel(runner.get_kernel())
	for _i: int in frames:
		runner.tick()
		director.step(1.0 / 60.0)


func test_opening_a_mission_starts_the_camera_intro_with_nothing_else_going_on() -> void:
	var director: FeelDirector = _director()
	assert_almost_eq(director.camera_rig.zoom(), CameraRig.INTRO_ZOOM, 1.0e-6)
	assert_eq(director.particles.count, 0)
	assert_eq(director.body.get_pitch(), 0.0)


func test_without_a_simulation_pip_rests_at_the_start_pose() -> void:
	var director: FeelDirector = _director(2)
	director.step(0.1)
	var start: Vector2i = _mission(2).grid.get_start()
	assert_almost_eq(director.get_pose().x, float(start.x), 1.0e-6)
	assert_almost_eq(director.get_pose().z, Heading.angle(_mission(2).start_heading), 1.0e-6)


func test_driving_kicks_up_dust() -> void:
	# Mission 2's first move has no bolt on it, so only dust can appear.
	var director: FeelDirector = _director(2)
	var runner: ProgramRunner = _runner(2)
	watch_signals(director)
	_play(director, runner, 20)
	assert_signal_not_emitted(director, "bolt_collected")
	assert_gt(director.particles.count, 2)


func test_standing_still_makes_no_dust() -> void:
	var director: FeelDirector = _director()
	for _i: int in 90:
		director.step(1.0 / 60.0)
	assert_eq(director.particles.count, 0)


func test_picking_up_the_bolt_sparkles_and_announces_it_once() -> void:
	var director: FeelDirector = _director()
	var runner: ProgramRunner = _runner(1)
	watch_signals(director)
	_play(director, runner, 200)
	assert_signal_emit_count(director, "bolt_collected", 1)


func test_the_bolt_sparkle_is_at_the_bolt_tile() -> void:
	var director: FeelDirector = _director()
	var runner: ProgramRunner = _runner(1)
	var tiles: Array = []
	director.bolt_collected.connect(func(tile: Vector2i) -> void: tiles.append(tile))
	_play(director, runner, 200)
	assert_eq(tiles.size(), 1)
	assert_true(_mission(1).grid.is_bonus(tiles[0].x, tiles[0].y))


func test_a_bump_throws_sparks_shakes_and_knocks_the_body() -> void:
	var director: FeelDirector = _director(2)
	director.on_bump()
	director.step(1.0 / 60.0)
	assert_gt(director.particles.count, 8)
	assert_gt(director.camera_rig.shake.trauma, 0.3)
	assert_lt(director.body.get_pitch(), 0.0)


func test_winning_throws_confetti_in_several_bursts_over_about_a_second() -> void:
	var director: FeelDirector = _director()
	director.on_success()
	director.step(0.01)
	var first: int = director.particles.count
	assert_gt(first, 0)
	for _i: int in 60:
		director.step(1.0 / 60.0)
	assert_gt(director.particles.count, first, "more bursts followed")
	assert_eq(director.camera_rig.zoom_spring.target, CameraRig.PUSH_ZOOM)


func test_confetti_stops_after_the_last_burst() -> void:
	var director: FeelDirector = _director()
	director.on_success()
	for _i: int in 300:
		director.step(1.0 / 60.0)
	assert_eq(director.particles.count, 0, "it all falls and fades")


func test_reset_relaxes_the_camera() -> void:
	var director: FeelDirector = _director()
	director.on_success()
	director.on_reset()
	assert_eq(director.camera_rig.zoom_spring.target, 1.0)


func test_opening_another_mission_clears_the_effects() -> void:
	var director: FeelDirector = _director()
	director.on_success()
	director.step(0.1)
	director.on_mission_opened(Vector2i(1, 1), Heading.EAST, Vector2i(3, 1))
	assert_eq(director.particles.count, 0)


func test_reduced_motion_turns_off_particles_and_camera_movement() -> void:
	var director: FeelDirector = _director()
	director.reduced_motion = true
	director.on_bump()
	director.on_success()
	for _i: int in 30:
		director.step(1.0 / 60.0)
	assert_eq(director.particles.count, 0)
	assert_eq(director.camera_rig.zoom(), 1.0)
	assert_eq(director.camera_rig.offset_ndc(), Vector2.ZERO)


func test_pip_blinks_now_and_then() -> void:
	var director: FeelDirector = _director()
	var shut: int = 0
	var lowest: float = 1.0
	for _i: int in 1200:  # twenty seconds
		director.step(1.0 / 60.0)
		var open: float = director.eye_openness()
		lowest = minf(lowest, open)
		if open < 0.5:
			shut += 1
	assert_lt(lowest, 0.2, "the eye really closes")
	assert_lt(shut, 120, "but only briefly")


func test_a_slow_phone_reduces_the_particle_budget() -> void:
	var director: FeelDirector = _director()
	watch_signals(director)
	for _i: int in 200:
		director.step(0.05)  # 20 frames per second
	assert_eq(director.get_tier(), QualityMonitor.Tier.LOW)
	assert_signal_emitted(director, "tier_changed")
	assert_lt(director.particles.get_active_limit(), director.particles.capacity)


func test_zero_time_does_nothing() -> void:
	var director: FeelDirector = _director()
	director.step(0.0)
	assert_eq(director.particles.count, 0)


func test_the_3d_particle_view_builds_one_mesh_for_all_particles() -> void:
	var view := ParticleView3D.new()
	var camera := Camera3D.new()
	add_child_autofree(camera)
	add_child_autofree(view)
	var system := ParticleSystem.new(30, 1)
	view.bind(system, camera)
	view._process(0.016)
	assert_eq(view.get_surface_count(), 0, "nothing to draw, nothing drawn")
	system.emit(Vector3.ZERO, ParticlePresets.sparkle())
	view._process(0.016)
	assert_eq(view.get_surface_count(), 1, "one draw call")
	assert_eq(view.get_triangle_count(), system.count * 2)


func test_the_3d_particle_view_is_safe_before_binding() -> void:
	var view := ParticleView3D.new()
	add_child_autofree(view)
	view._process(0.016)
	assert_eq(view.get_triangle_count(), 0)
