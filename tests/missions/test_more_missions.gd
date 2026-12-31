extends GutTest
## Missions 6 to 15: proved in the real engine, plus the design rules.

const MF = preload("res://tests/support/mission_fixtures.gd")
const CONTENT = preload("res://tests/missions/test_campaign_content.gd")

var _session: GameSession = null


func before_each() -> void:
	_session = GameSession.create_default()
	add_child_autofree(_session)


func _mission(id: String) -> MissionDefinition:
	return _session.get_campaign().get_mission(id)


func test_the_campaign_is_the_five_prd_missions_then_ten_more() -> void:
	var all: Array = []
	all.append_array(CONTENT.ORDER)
	all.append_array(CONTENT.LATER)
	assert_eq(Array(_session.get_mission_ids()), all)


func test_every_reference_wins_three_stars_at_par_in_the_engine() -> void:
	for id: String in CONTENT.LATER:
		_session.open_mission(id)
		var mission: MissionDefinition = _mission(id)
		assert_true(_session.get_editor().load_program(mission.reference).is_valid(), id)
		assert_eq(ProgramMetrics.count_blocks(mission.reference.blocks), mission.par_blocks, id)
		_session.run()
		_session.get_driver().step_ticks(500000)
		assert_eq(_session.get_best_stars(id), 3, id)


func test_loops_are_needed_where_loops_are_offered() -> void:
	for id: String in CONTENT.LATER:
		var mission: MissionDefinition = _mission(id)
		var flat: int = RouteFinder.shortest_length(mission.grid, mission.start_heading, true)
		if mission.allows_repeat():
			assert_gt(flat, mission.max_blocks(), "%s cannot be written without a loop" % id)
		else:
			assert_eq(flat, mission.par_blocks, "%s: par is the true shortest" % id)


func test_the_bolt_is_never_a_detour() -> void:
	for id: String in CONTENT.LATER:
		var mission: MissionDefinition = _mission(id)
		assert_eq(RouteFinder.shortest_length(mission.grid, mission.start_heading, true),
				RouteFinder.shortest_length(mission.grid, mission.start_heading, false), id)


func test_all_fifteen_maps_are_different() -> void:
	var seen: Dictionary = {}
	for id: String in _session.get_mission_ids():
		var key: String = "\n".join(_mission(id).layout_rows())
		assert_false(seen.has(key), "%s repeats %s" % [id, seen.get(key, "")])
		seen[key] = id


func test_the_words_fit_a_child() -> void:
	var text: Translations = _session.get_text()
	var limits: Dictionary = {"name": 28, "story_1": 60, "story_2": 60, "task": 60, "target": 40,
			"concept": 20, "reflection": 70}
	for id: String in CONTENT.LATER:
		for field: String in limits:
			var words: String = text.mission_text(id, field)
			assert_ne(words, "", "%s.%s" % [id, field])
			assert_lte(words.length(), limits[field], "%s.%s: %s" % [id, field, words])


func test_the_map_turns_between_three_yards() -> void:
	var app: App = load("res://scenes/app/app.tscn").instantiate()
	app.save_path = App.NO_SAVE
	add_child_autofree(app)
	await get_tree().process_frame
	app.go("map")
	await get_tree().process_frame
	var map: Pages.Map = app.page as Pages.Map
	assert_eq(map.view.pads.size(), 5)
	assert_true(map.buttons["previous_yard"].disabled)
	map.buttons["next_yard"].pressed.emit()
	map.buttons["next_yard"].pressed.emit()
	map.buttons["next_yard"].pressed.emit()
	assert_eq(map.yard, 2, "stops at the last yard")
	assert_true(map.view.pads[0].disabled, "mission 11 is still locked")
