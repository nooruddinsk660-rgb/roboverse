extends GutTest
## Close the game (or kill it) and open it again: nothing is lost.

const PATH: String = "user://test_persist.json"

var _screen: GameScreen = null


func before_each() -> void:
	_wipe()
	await _launch()


func after_all() -> void:
	_wipe()


func _wipe() -> void:
	for suffix: String in ["", ".tmp", ".bak", ".damaged"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(PATH + suffix)


## Starting again frees the old screen at once, with no chance to tidy up.
func _launch() -> void:
	if _screen != null and is_instance_valid(_screen):
		remove_child(_screen)
		_screen.free()
	_screen = load("res://scenes/game/game_screen.tscn").instantiate()
	_screen.save_path = PATH
	add_child(_screen)
	await get_tree().process_frame
	await get_tree().process_frame


func after_each() -> void:
	if is_instance_valid(_screen):
		remove_child(_screen)
		_screen.free()
	_screen = null


func _session() -> GameSession:
	return _screen.session


func _open(number: int) -> void:
	_session().open_mission(_session().get_mission_ids()[number - 1])


func _add(types: Array) -> void:
	for type: String in types:
		_session().tap_add(type)


func _types() -> Array:
	return _session().get_editor().get_program().blocks.map(func(b: BlockNode) -> String: return b.type)


func _panel(id: String) -> Button:
	return _screen.get_settings_panel().buttons[id]


func _solve_first() -> void:
	_add(["forward", "forward", "forward"])
	_session().run()
	_session().get_driver().step_ticks(500000)


func test_program_stars_and_place_survive_a_restart() -> void:
	_solve_first()
	_open(2)
	_add(["forward", "turn_left"])
	await _launch()
	assert_eq(_session().get_mission_number(), 2, "back where the child was")
	assert_eq(_types(), ["forward", "turn_left"])
	assert_eq(_screen.get_chip_count(), 2, "and it is on screen")
	assert_eq(_screen.get_mission_stars_earned(0), 3)


func test_every_mission_keeps_its_own_program() -> void:
	_add(["forward"])
	_open(2)
	_add(["turn_right", "turn_right"])
	_open(1)
	assert_eq(_types(), ["forward"])
	_open(2)
	assert_eq(_types(), ["turn_right", "turn_right"])


func test_deleting_everything_is_remembered_too() -> void:
	_add(["forward"])
	_session().clear_program()
	await _launch()
	assert_eq(_types(), [])


func test_killed_in_the_middle_of_a_run() -> void:
	_add(["forward", "forward"])
	_session().run()
	_session().get_driver().step_ticks(10)
	await _launch()
	assert_eq(_types(), ["forward", "forward"])
	assert_false(_session().is_running(), "Pip waits at the start")


func test_new_blocks_after_a_restart_get_new_ids() -> void:
	_add(["forward", "forward"])
	await _launch()
	_add(["forward"])
	var ids: Array = _session().get_editor().get_program().blocks.map(func(b: BlockNode) -> String: return b.id)
	assert_eq(ids.size(), 3)
	assert_eq(ids.filter(func(id: String) -> bool: return ids.count(id) > 1), [])


func test_a_saved_program_that_breaks_the_rules_is_ignored() -> void:
	var first: String = _session().get_mission_ids()[0]
	var blocks: Array = []
	for i: int in 7:  # mission 1 allows 6
		blocks.append({"id": "block_%d" % (i + 1), "type": "forward"})
	remove_child(_screen)
	_screen.free()
	_screen = null
	var data := SaveData.new()
	data.programs = {first: {"schema_version": 1, "mission_id": first, "blocks": blocks}}
	data.last_mission = "no_such_mission"
	SaveStore.new(PATH).write(data)
	await _launch()
	assert_eq(_session().get_mission_number(), 1)
	assert_eq(_types(), [])


func test_sound_motion_text_and_speed_are_remembered() -> void:
	_screen.get_sound_button().pressed.emit()
	_screen.get_motion_button().pressed.emit()
	_panel("large_text").pressed.emit()
	_screen.get_speed_button().pressed.emit()
	await _launch()
	assert_true(_screen.sfx.muted)
	assert_true(_screen.feel.reduced_motion)
	assert_true(_session().get_setting("large_text"))
	assert_eq(_screen.get_speed_button().text, "Speed 2x")
	assert_eq(_session().get_speed(), SimDriver.SPEED_2X)


func test_speed_two_stays_on_in_the_next_mission() -> void:
	_screen.get_speed_button().pressed.emit()
	_open(2)
	assert_eq(_session().get_speed(), SimDriver.SPEED_2X)
	assert_eq(_screen.get_speed_button().text, "Speed 2x")


func _title_size() -> int:
	for node: Node in _screen.find_children("*", "Label", true, false):
		if (node as Label).text == _screen.get_title_text():
			return (node as Label).get_theme_font_size("font_size")
	return 0


func test_large_text_grows_words_and_still_fits() -> void:
	await get_tree().process_frame
	_open(4)
	_add(["repeat", "forward", "turn_left"])
	assert_eq(_title_size(), 28)
	_panel("large_text").pressed.emit()
	await get_tree().process_frame
	assert_eq(_title_size(), 34)
	var tile: BlockTile = _screen.get_board().get_tile(_session().get_editor().get_program().blocks[0].id)
	assert_eq(tile.get_theme_font_size("font_size"), 28)
	var minimum: Vector2 = _screen.get_combined_minimum_size()
	assert_true(minimum.x <= 1280.0 and minimum.y <= 720.0, str(minimum))


func _start_over(answer: String) -> void:
	_screen.get_gear_button().pressed.emit()
	_panel("start_over").pressed.emit()
	for digit: String in answer:
		_panel("digit" + digit).pressed.emit()
	_panel("ok").pressed.emit()


func test_a_wrong_answer_erases_nothing() -> void:
	_solve_first()
	_start_over("55")
	assert_false(_screen.get_settings_panel().visible)
	assert_eq(_screen.get_mission_stars_earned(0), 3)
	assert_eq(_types().size(), 3)


func test_the_right_answer_still_asks_before_erasing() -> void:
	_solve_first()
	_start_over("56")
	assert_eq(_types().size(), 3, "nothing yet")
	_panel("keep").pressed.emit()
	assert_eq(_types().size(), 3)


func test_start_over_erases_progress_and_keeps_settings() -> void:
	_screen.get_sound_button().pressed.emit()
	_solve_first()
	_open(3)
	_start_over("56")
	_panel("erase").pressed.emit()
	assert_eq(_session().get_mission_number(), 1)
	assert_eq(_types(), [])
	assert_eq(_screen.get_mission_stars_earned(0), 0)
	assert_true(_screen.sfx.muted)
	await _launch()
	assert_eq(_screen.get_mission_stars_earned(0), 0, "gone from the file as well")
	assert_eq(_types(), [])


func test_the_question_changes_without_chance() -> void:
	_start_over("56")
	_panel("keep").pressed.emit()
	_start_over("56")
	assert_false(_screen.get_settings_panel().visible, "56 is not the second answer")
	_start_over("48")
	assert_true(_screen.get_settings_panel().visible)


func test_redo_brings_back_what_undo_took() -> void:
	assert_true(_screen.get_redo_button().disabled)
	_add(["forward", "forward"])
	_screen.get_undo_button().pressed.emit()
	assert_false(_screen.get_redo_button().disabled)
	_screen.get_redo_button().pressed.emit()
	assert_eq(_types(), ["forward", "forward"])


func test_the_info_panel_says_how_the_save_loaded() -> void:
	assert_string_contains("\n".join(_screen.get_info_lines()), "Save: new")
	_add(["forward"])
	await _launch()
	assert_string_contains("\n".join(_screen.get_info_lines()), "Save: loaded")
