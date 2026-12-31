extends GutTest
## Pip's feelings and lines, and where they show up.

var _app: App = null
var _phone: SubViewport = null
var _text: Translations = Translations.load_file("res://data/translations/en.json").table


func before_each() -> void:
	_phone = SubViewport.new()
	_phone.size = Vector2i(1280, 720)
	add_child_autofree(_phone)
	_app = load("res://scenes/app/app.tscn").instantiate()
	_app.save_path = App.NO_SAVE
	_phone.add_child(_app)
	await _frames(2)


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame


func _bench(index: int = 0) -> GameScreen:
	_app.go("bench", index)
	await _frames(3)
	return _app.page as GameScreen


func _said(screen: GameScreen) -> String:
	return screen.get_pip().line.text


func _run(screen: GameScreen, types: Array) -> void:
	screen.session.clear_program()
	for type: String in types:
		screen.session.tap_add(type)
	screen.session.run()
	screen.session.get_driver().step_ticks(500000)
	await _frames(2)


func test_every_line_exists_is_short_and_takes_turns() -> void:
	var brain := PipBrain.new()
	for event: String in PipBrain.MOODS:
		for mission: int in [1, 2, 3, 4, 5]:
			for turn: int in 5:
				var key: String = brain.say(event, mission)["key"]
				assert_true(_text.has(key), key)
				assert_lte(_text.text(key).length(), 48, key)
	var fresh := PipBrain.new()
	assert_eq(fresh.say("tap")["key"], "pip.tap_1")
	assert_eq(fresh.say("tap")["key"], "pip.tap_2")


func test_one_nudge_after_a_long_pause() -> void:
	var brain := PipBrain.new()
	assert_false(brain.advance(PipBrain.IDLE_AFTER - 1.0))
	assert_true(brain.advance(2.0))
	assert_false(brain.advance(500.0), "never nags")
	brain.stirred()
	assert_true(brain.advance(PipBrain.IDLE_AFTER))


func test_pip_greets_each_mission_with_its_own_story() -> void:
	for index: int in [0, 2]:
		var screen: GameScreen = await _bench(index)
		assert_eq(_said(screen), _text.text("pip.hello_%d" % (index + 1)))


func test_pip_reacts_to_a_first_block_a_run_short_and_a_bump() -> void:
	var screen: GameScreen = await _bench(1)
	screen.session.tap_add("forward")
	assert_eq(_said(screen), _text.text("pip.first_block"))
	await _run(screen, ["forward"])
	assert_eq(screen.get_pip().portrait.mood, "oops")
	await _run(screen, ["forward", "forward", "forward", "forward", "forward"])
	assert_eq(_said(screen), _text.text("pip.bump_1"))


func test_pip_helps_with_a_hint_and_answers_a_tap() -> void:
	var screen: GameScreen = await _bench(0)
	screen.get_hint_button().pressed.emit()
	assert_eq(screen.get_pip().portrait.mood, "think")
	screen.get_pip().button.pressed.emit()
	assert_eq(_said(screen), _text.text("pip.tap_1"))


func test_winning_is_proud_and_pip_speaks_on_the_result() -> void:
	var screen: GameScreen = await _bench(0)
	await _run(screen, ["forward", "forward", "forward"])
	assert_false(screen.get_pip().visible, "the result panel has the room")
	assert_eq(screen.get_result_text(), _text.text("pip.done_1"))
	screen.get_again_button().pressed.emit()
	await _frames(2)
	assert_true(screen.get_pip().visible)
	screen.session.run()
	screen.session.get_driver().step_ticks(500000)
	await _frames(2)
	assert_eq(screen.get_result_text(), _app.session.get_last_report().lines.what, "a replay is not a first delivery")
	assert_eq(_said(screen), _text.text("pip.proud_1"))


func test_the_last_mission_ends_in_the_finale() -> void:
	var screen: GameScreen = await _bench(4)
	var mission: MissionDefinition = _app.session.get_mission()
	_app.session.get_editor().load_program(mission.reference)
	_app.session.run()
	_app.session.get_driver().step_ticks(500000)
	await _frames(2)
	assert_eq(screen.get_next_button().text, "Celebrate!")
	screen.get_next_button().pressed.emit()
	await _frames(3)
	assert_eq(_app.page_name, "finale")
	assert_eq((_app.page as Pages.Finale).portrait.mood, "proud")
	assert_true(_app.back())
	assert_eq(_app.page_name, "home")


func test_tapping_pip_at_home_gets_an_answer() -> void:
	_app.go("home")
	await _frames(2)
	(_app.page as Page).buttons["pip"].pressed.emit()
	var words: Array = _app.page.find_children("*", "Label", true, false).map(func(n: Node) -> String: return (n as Label).text)
	assert_has(words, _text.text("pip.tap_1"))


func test_the_bench_still_fits_with_pip_and_large_text_keeps_room() -> void:
	_app.session.set_setting("large_text", true)
	var screen: GameScreen = await _bench(1)
	await _run(screen, ["forward", "forward", "forward", "forward", "forward"])
	await _frames(4)
	var minimum: Vector2 = screen.get_combined_minimum_size()
	assert_true(minimum.x <= 1280.0 and minimum.y <= 720.0, str(minimum))
	assert_eq((screen.get_palette_button("forward") as BlockTile).text, "", "icons only while the message shows")
	assert_gte(screen.get_program_scroll().size.y, 2.0 * ProgramBoard.ROW, "two blocks stay in view")
	screen.session.reset_run()
	assert_eq((screen.get_palette_button("forward") as BlockTile).text, "Move Forward")
