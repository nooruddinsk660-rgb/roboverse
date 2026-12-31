extends GutTest
## The whole app: every screen is reachable, none is a dead end, and locks,
## unlocks, the journal, the garage and the grown-ups area behave.

const PATH: String = "user://test_app.json"

var _app: App = null
var _phone: SubViewport = null


func before_each() -> void:
	_wipe()
	PipModel.paint = Look.BODY_BLUE
	_phone = SubViewport.new()
	_phone.size = Vector2i(1280, 720)
	add_child_autofree(_phone)
	await _launch()


func after_all() -> void:
	_wipe()
	PipModel.paint = Look.BODY_BLUE


func _wipe() -> void:
	for suffix: String in ["", ".tmp", ".bak", ".damaged"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(PATH + suffix)


func _launch() -> void:
	if _app != null and is_instance_valid(_app):
		_app.free()
	_app = load("res://scenes/app/app.tscn").instantiate()
	_app.save_path = PATH
	_phone.add_child(_app)
	await _frames(2)


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame


func _press(id: String) -> void:
	(_app.page as Page).buttons[id].pressed.emit()
	await _frames(2)


func _bench() -> GameScreen:
	return _app.page as GameScreen


func _solve(number: int) -> void:
	var mission: MissionDefinition = _app.session.get_campaign().get_mission(_app.session.get_mission_ids()[number - 1])
	_app.session.get_editor().load_program(mission.reference)
	_app.session.run()
	_app.session.get_driver().step_ticks(500000)
	await _frames(2)


func _to_bench(index: int = 0) -> void:
	_app.go("bench", index)
	await _frames(3)


func test_a_new_player_places_a_block_in_four_taps() -> void:
	await _press("wake")
	_app.page.set_process(false)
	await get_tree().create_timer(1.2).timeout
	assert_eq(_app.page_name, "home")
	await _press("play")
	assert_eq(_app.page_name, "brief")
	await _press("start")
	assert_eq(_app.page_name, "bench")
	_bench().get_palette_button("forward").pressed.emit()
	assert_eq(_app.session.get_editor().get_block_count(), 1)


func test_no_page_is_a_dead_end() -> void:
	for where: String in ["map", "garage", "journal", "parent", "brief", "bench"]:
		_app.go(where, 0)
		await _frames(2)
		for _i: int in 3:
			if _app.page_name == "home":
				break
			assert_true(_app.back(), where)
			await _frames(2)
		assert_eq(_app.page_name, "home", where)
	assert_false(_app.back(), "back on Home leaves the app")


func test_every_page_fits_a_small_landscape_screen() -> void:
	for large: bool in [false, true]:
		_app.session.set_setting("large_text", large)
		for where: String in ["welcome", "home", "map", "brief", "garage", "journal", "parent"]:
			_app.go(where, 4)
			await _frames(3)
			var needed: Vector2 = Vector2.ZERO
			for child: Node in _app.page.get_children():
				if child is Control:
					needed = needed.max((child as Control).get_combined_minimum_size())
			assert_true(needed.x <= 1280.0 and needed.y <= 720.0, "%s %s %s" % [where, large, needed])
			for button: Node in _app.page.find_children("*", "Button", true, false):
				assert_gte((button as Button).custom_minimum_size.y, 60.0, where)


func test_missions_open_one_after_another() -> void:
	_app.go("map")
	await _frames(2)
	var pads: Array[Button] = (_app.page as Pages.Map).view.pads
	assert_false(pads[0].disabled)
	assert_true(pads[1].disabled)
	await _to_bench(0)
	await _solve(1)
	_app.go("map")
	await _frames(2)
	pads = (_app.page as Pages.Map).view.pads
	assert_false(pads[1].disabled)
	assert_true(pads[2].disabled)


func test_next_mission_leads_to_its_brief_and_map_is_always_there() -> void:
	await _to_bench(0)
	assert_false(_bench().get_mission_button(0).get_parent().visible)
	await _solve(1)
	_bench().get_next_button().pressed.emit()
	await _frames(3)
	assert_eq(_app.page_name, "brief")
	assert_eq((_app.page as Pages.Brief).index, 1)
	await _press("start")
	assert_eq(_app.session.get_mission_number(), 2)
	_bench().get_map_button().pressed.emit()
	await _frames(3)
	assert_eq(_app.page_name, "map")


func test_back_closes_the_settings_before_leaving_the_bench() -> void:
	await _to_bench(0)
	_bench().get_gear_button().pressed.emit()
	assert_false(_bench().get_settings_panel().buttons["start_over"].visible, "that lives with grown-ups")
	assert_true(_app.back())
	assert_eq(_app.page_name, "bench")
	_app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(2)
	assert_eq(_app.page_name, "map")


func test_the_journal_fills_as_missions_are_finished() -> void:
	_app.go("journal")
	await _frames(2)
	assert_string_contains((_app.page as Pages.Journal).cards[0], "Finish mission 1")
	await _to_bench(0)
	await _solve(1)
	_app.go("journal")
	await _frames(2)
	var cards: Array[String] = (_app.page as Pages.Journal).cards
	assert_eq(cards[0], _app.session.get_text().text("mission.w1_m1_wake_up_pip.reflection"))
	assert_string_contains(cards[1], "Finish mission 2")


func test_paints_unlock_with_stars_and_are_remembered() -> void:
	_app.go("garage")
	await _frames(2)
	assert_true((_app.page as Page).buttons["paint1"].disabled)
	assert_false(_app.session.set_paint(1), "not by any other door either")
	await _to_bench(0)
	await _solve(1)
	_app.go("garage")
	await _frames(2)
	assert_false((_app.page as Page).buttons["paint1"].disabled)
	assert_true((_app.page as Page).buttons["paint2"].disabled)
	await _press("paint1")
	await _launch()
	assert_eq(_app.session.get_paint(), 1)
	assert_eq(PipModel.paint, Progress.PAINTS[1]["colour"], "Pip is built in that colour")


func test_thresholds() -> void:
	assert_true(Progress.new_paint_between(0, 3))
	assert_false(Progress.new_paint_between(3, 5))
	assert_true(Progress.new_paint_between(5, 6))
	assert_false(Progress.new_paint_between(6, 6))


func test_grown_ups_area_needs_the_answer() -> void:
	_app.go("parent")
	await _frames(2)
	assert_false((_app.page as Page).buttons["start_over"].is_visible_in_tree())
	await _press("digit1")
	await _press("ok")
	assert_eq(_app.page_name, "home", "a wrong answer just goes back")


func test_grown_ups_can_read_and_start_over() -> void:
	await _to_bench(0)
	await _solve(1)
	_app.go("parent")
	await _frames(2)
	await _press("digit5")
	await _press("digit6")
	await _press("ok")
	await _press("licences")
	assert_string_contains(Pages.Parent.licences(), "Godot Engine")
	assert_string_contains(Pages.Parent.licences(), "SIL Open Font License")
	assert_true(_app.back(), "back closes the text first")
	assert_eq(_app.page_name, "parent")
	await _press("start_over")
	await _press("erase")
	assert_eq(_app.page_name, "home")
	assert_eq(Progress.total_stars(_app.session), 0)


func test_every_page_fills_the_screen() -> void:
	for where: String in ["welcome", "home", "map", "brief", "garage", "journal", "parent"]:
		_app.go(where, 0)
		await _frames(3)
		assert_eq(_app.page.size, Vector2(1280, 720), where)
