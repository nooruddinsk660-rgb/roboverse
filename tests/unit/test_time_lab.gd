extends GutTest
## Time Lab replays the simulation's records, so it must agree with the game.

var _screen: GameScreen = null
var _phone: SubViewport = null
var _text: Translations = Translations.load_file("res://data/translations/en.json").table


func before_each() -> void:
	_phone = SubViewport.new()
	_phone.size = Vector2i(1280, 720)
	add_child_autofree(_phone)
	_screen = load("res://scenes/game/game_screen.tscn").instantiate()
	_phone.add_child(_screen)
	await _frames(3)


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame


func _run(number: int, types: Array) -> void:
	var session: GameSession = _screen.session
	session.open_mission(session.get_mission_ids()[number - 1])
	for type: String in types:
		session.tap_add(type)
	session.run()
	session.get_driver().step_ticks(500000)
	await _frames(2)


func _lab() -> TimeLab:
	return _screen.get_time_lab()


func _open_lab() -> Replay:
	_screen.get_pip().lab_button.pressed.emit()
	await _frames(2)
	return _lab().view.replay


func test_the_replay_ends_exactly_where_the_game_did_for_every_mission() -> void:
	var session: GameSession = _screen.session
	for id: String in session.get_mission_ids():
		session.open_mission(id)
		session.get_editor().load_program(session.get_mission().reference)
		session.run()
		session.get_driver().step_ticks(500000)
		var replay: Replay = _screen._replay
		var last: Dictionary = replay.pose_at(replay.step_count())
		assert_eq(last["pos"], Vector2(session.get_kernel().get_grid_position()), id)
		assert_eq(Vector2i(replay.trail(replay.step_count())[-1]), session.get_kernel().get_grid_position(), id)
		assert_eq(replay.bolt_taken(replay.step_count()), true, id)
		assert_false(replay.bolt_taken(0.0), id)


func test_there_is_nothing_to_replay_before_a_run_or_after_an_edit() -> void:
	assert_true(_screen.get_pip().lab_button.disabled)
	await _run(2, ["forward"])
	assert_false(_screen.get_pip().lab_button.disabled)
	_screen.session.tap_add("forward")
	assert_true(_screen.get_pip().lab_button.disabled)


func test_it_opens_on_the_step_that_bumped_and_names_the_block() -> void:
	await _run(2, ["forward", "forward", "forward"])
	var replay: Replay = await _open_lab()
	assert_true(_lab().visible)
	assert_eq(_lab().scrub.value, float(replay.bump_step() + 1))
	assert_eq(_lab().note_label.text, _text.text("ui.hit_wall"))
	assert_string_contains(_lab().step_label.text, "%d   Move Forward" % (replay.bump_step() + 1))
	assert_eq(_lab().wheel_bars[0].word(), "stopped", "against the wall")


func test_stepping_back_and_forth_and_the_wheels_mirror_the_motors() -> void:
	await _run(2, ["forward", "turn_right", "turn_left"])
	await _open_lab()
	_lab().scrub.value = 0.0
	assert_eq(_lab().step_label.text, _text.text("ui.step_start"))
	_lab().buttons["next_step"].pressed.emit()
	assert_string_starts_with(_lab().step_label.text, "Step 1 of 3", "a finished step stays on show")
	_lab().scrub.value = 0.5
	assert_eq(_lab().wheel_bars.map(func(b: WheelGauge) -> float: return signf(b.value)), [1.0, 1.0])
	_lab().scrub.value = 1.5  # turning right: left wheel forward, right wheel back
	assert_eq(_lab().wheel_bars.map(func(b: WheelGauge) -> float: return signf(b.value)), [1.0, -1.0])
	_lab().scrub.value = 2.5
	assert_eq(_lab().wheel_bars.map(func(b: WheelGauge) -> float: return signf(b.value)), [-1.0, 1.0])
	_lab().buttons["back_step"].pressed.emit()
	assert_eq(_lab().scrub.value, 2.0)
	_lab().buttons["back_step"].pressed.emit()
	assert_eq(_lab().scrub.value, 1.0)


func test_halfway_through_a_move_pip_is_halfway() -> void:
	await _run(1, ["forward"])
	var replay: Replay = await _open_lab()
	var start := Vector2(replay.grid.get_start())
	assert_almost_eq((replay.pose_at(0.5)["pos"] as Vector2).distance_to(start), 0.5, 0.001)


func test_play_moves_through_the_run_and_stops_at_the_end() -> void:
	await _run(1, ["forward", "forward"])
	await _open_lab()
	_lab().scrub.value = 0.0
	_lab().buttons["play"].pressed.emit()
	_lab()._process(0.5)
	assert_almost_eq(_lab().scrub.value, 0.8, 0.01)
	_lab()._process(10.0)
	assert_eq(_lab().scrub.value, 2.0)
	assert_false(_lab().playing)


func _tap_square(square: Vector2i) -> void:
	var view: TopView = _lab().view
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = view.global_position + view.corner(Vector2(square)) + Vector2.ONE * view.cell_size() * 0.5
	press.global_position = press.position
	_phone.push_input(press, true)
	await _frames(2)


func _guess(square: Vector2i) -> void:
	_screen.get_pip().guess_button.pressed.emit()
	await _frames(3)
	await _tap_square(square)


func test_a_guess_is_picked_by_tapping_a_square_and_answered_after_the_run() -> void:
	var session: GameSession = _screen.session
	session.open_mission(session.get_mission_ids()[0])
	session.tap_add("forward")
	var start: Vector2i = session.get_mission().grid.get_start()
	await _guess(start + Vector2i(1, 0))
	assert_false(_lab().visible, "picking closes the board")
	assert_eq(_screen.get_pip().line.text, _text.text("pip.guess_set"))
	session.run()
	session.get_driver().step_ticks(500000)
	assert_eq(_screen.get_pip().line.text, _text.text("pip.guess_right"))


func test_a_different_ending_is_said_kindly() -> void:
	_screen.session.open_mission(_screen.session.get_mission_ids()[0])
	_screen.session.tap_add("forward")
	await _guess(_screen.session.get_mission().grid.get_start())
	_screen.session.run()
	_screen.session.get_driver().step_ticks(500000)
	assert_eq(_screen.get_pip().line.text, _text.text("pip.guess_other"))


func test_a_wall_cannot_be_guessed() -> void:
	_screen.session.open_mission(_screen.session.get_mission_ids()[0])
	_screen.get_pip().guess_button.pressed.emit()
	await _frames(3)
	await _tap_square(Vector2i.ZERO)
	assert_true(_screen.session.get_mission().grid.is_wall(0, 0))
	assert_true(_lab().visible, "still waiting for a square")


func test_back_closes_time_lab_and_it_fits_the_screen() -> void:
	await _run(15, ["forward"])
	await _open_lab()
	var needed: Vector2 = _lab().get_child(1).get_combined_minimum_size()
	assert_true(needed.x <= 1280.0 and needed.y <= 720.0, str(needed))
	for button: Button in _lab().buttons.values():
		assert_gte(button.custom_minimum_size.y, 60.0)
	assert_true(_screen.close_overlay())
	assert_false(_lab().visible)
	var whole: Vector2 = _screen.get_combined_minimum_size()
	assert_true(whole.x <= 1280.0 and whole.y <= 720.0, str(whole))


func test_a_bump_is_shown_reaching_for_the_wall() -> void:
	await _run(2, ["forward", "forward", "forward"])
	var replay: Replay = await _open_lab()
	var bumped: ActionRecord = replay.records[replay.bump_step()]
	var reach: Vector2 = replay.pose_at(replay.bump_step() + 1.0)["pos"]
	assert_almost_eq(reach.distance_to(Vector2(bumped.start_position)), Replay.BUMP_REACH, 0.001)
	assert_false(replay.pose_at(replay.bump_step() + 0.2)["bumped"], "not yet")
