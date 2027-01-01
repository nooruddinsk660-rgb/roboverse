extends GutTest
## The child's own yard: building rules, the proof it can be won, saving, and
## playing it without touching campaign progress.

const PATH: String = "user://test_yard.json"

var _app: App = null
var _phone: SubViewport = null
var _text: Translations = Translations.load_file("res://data/translations/en.json").table


func before_each() -> void:
	_wipe()
	_phone = SubViewport.new()
	_phone.size = Vector2i(1280, 720)
	add_child_autofree(_phone)
	await _launch()


func after_all() -> void:
	_wipe()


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


func _go(where: String) -> void:
	_app.go(where)
	await _frames(3)


func _page() -> YardPage:
	return _app.page as YardPage


func test_the_blank_yard_can_be_won_at_once() -> void:
	var mission: MissionDefinition = FreeYard.new().build()
	assert_not_null(mission)
	assert_eq(mission.par_blocks, 6)
	assert_eq(mission.grid.get_width(), 7)


func test_there_is_always_one_pip_one_flag_and_one_bolt() -> void:
	var yard := FreeYard.new()
	assert_false(yard.paint(yard.start, "crate"), "no crate on Pip")
	assert_false(yard.paint(yard.goal, "bolt"))
	assert_false(yard.paint(Vector2i(9, 9), "crate"))
	assert_true(yard.paint(Vector2i(1, 0), "crate"))
	assert_true(yard.paint(Vector2i(1, 0), "flag"), "the flag clears the crate")
	assert_false(yard.walls.has(Vector2i(1, 0)))
	var all: String = "".join(yard.rows())
	for mark: String in ["S", "G", "*"]:
		assert_eq(all.count(mark), 1, mark)


func test_tapping_pip_turns_it_through_all_four_ways() -> void:
	var yard := FreeYard.new()
	var seen: Array = [yard.heading]
	for _i: int in 3:
		yard.paint(yard.start, "pip")
		seen.append(yard.heading)
	yard.paint(yard.start, "pip")
	assert_eq(yard.heading, seen[0])
	assert_eq(seen.size(), 4)
	for facing: int in seen:
		yard.heading = facing
		assert_not_null(yard.build(), "heading %d" % facing)


func test_a_walled_off_flag_cannot_be_played() -> void:
	var yard := FreeYard.new()
	for y: int in FreeYard.HEIGHT:
		yard.paint(Vector2i(5, y), "crate")
	assert_null(yard.build())


func test_a_saved_yard_round_trips_and_rubbish_gives_a_blank_one() -> void:
	var yard := FreeYard.new()
	yard.paint(Vector2i(2, 0), "crate")
	yard.paint(yard.start, "pip")
	var back: FreeYard = FreeYard.from_dict(JSON.parse_string(JSON.stringify(yard.to_dict())))
	assert_eq(back.rows(), yard.rows())
	assert_eq(back.heading, yard.heading)
	for bad: Variant in [null, 5, {}, {"rows": ["x"], "heading": 0}, {"rows": Array(yard.rows()), "heading": 9},
			{"rows": ["SS.....", "...G...", "...*...", ".......", "......."], "heading": 0}]:
		assert_eq(FreeYard.from_dict(bad).rows(), FreeYard.new().rows(), str(bad))


func test_tapping_squares_builds_the_yard_and_it_is_remembered() -> void:
	await _go("yard")
	var view: TopView = _page().view
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = view.global_position + view.corner(Vector2(2, 0)) + Vector2.ONE * view.cell_size() * 0.5
	press.global_position = press.position
	_phone.push_input(press, true)
	await _frames(2)
	assert_eq(_page().yard.rows()[0], "..#....")
	await _launch()
	await _go("yard")
	assert_eq(_page().yard.rows()[0], "..#....")


func test_a_blocked_yard_says_so_and_stays_on_the_builder() -> void:
	await _go("yard")
	for y: int in FreeYard.HEIGHT:
		_page()._place(Vector2i(5, y))
	_page().buttons["play"].pressed.emit()
	await _frames(3)
	assert_eq(_app.page_name, "yard")
	assert_eq(_page().status.text, _text.text("ui.yard_blocked"))


func test_playing_your_yard_gives_no_campaign_stars_and_leads_back() -> void:
	_app.session.open_mission(_app.session.get_mission_ids()[2])
	await _go("yard")
	_page().buttons["play"].pressed.emit()
	await _frames(4)
	var bench: GameScreen = _app.page as GameScreen
	assert_eq(bench.get_title_text(), "Free Yard")
	assert_eq(bench.get_pip().line.text, _text.text("pip.hello_0"))
	_app.session.get_editor().load_program(_app.session.get_mission().reference)
	_app.session.run()
	_app.session.get_driver().step_ticks(500000)
	await _frames(2)
	assert_eq(bench.get_result_text(), _text.text("pip.done_0"))
	assert_false(bench.get_next_button().visible)
	assert_eq(Progress.total_stars(_app.session), 0)
	assert_eq(_app.session.get_last_mission_id(), _app.session.get_mission_ids()[2], "the campaign place is kept")
	assert_true(_app.back())
	await _frames(2)
	assert_eq(_app.page_name, "yard")
	assert_true(_app.back())
	await _frames(2)
	assert_eq(_app.page_name, "home")
	await _launch()
	assert_eq(_app.session.get_best_mask(FreeYard.ID), 0, "yard stars are never written down")


func test_start_over_removes_the_yard_too() -> void:
	_app.session.set_yard({"rows": ["x"]})
	_app.session.reset_progress()
	assert_eq(_app.session.get_yard(), {})


func test_the_builder_fits_the_screen_with_large_text() -> void:
	_app.session.set_setting("large_text", true)
	await _go("yard")
	var needed: Vector2 = _page().get_child(1).get_combined_minimum_size()
	assert_true(needed.x <= 1280.0 and needed.y <= 720.0, str(needed))
