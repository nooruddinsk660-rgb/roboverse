extends GutTest
## MissionDefinition.from_dict: strict, structural parsing of mission files.

const MF = preload("res://tests/support/mission_fixtures.gd")


func _errors(data: Variant) -> String:
	var result: MissionDefinition.ParseResult = MissionDefinition.from_dict(data)
	assert_false(result.is_ok(), "should be rejected: %s" % str(data))
	assert_null(result.mission, "a rejected parse returns no mission")
	return " | ".join(result.errors)


func _assert_error(data: Variant, fragment: String, label: String) -> void:
	var joined: String = _errors(data)
	assert_true(joined.contains(fragment), "%s: expected '%s' in: %s" % [label, fragment, joined])


func _with(key: String, value: Variant) -> Dictionary:
	var data: Dictionary = MF.base_dict()
	data[key] = value
	return data


# ------------------------------------------------------------------- success --

func test_parses_a_valid_mission() -> void:
	var result: MissionDefinition.ParseResult = MissionDefinition.from_dict(MF.base_dict())
	assert_true(result.is_ok(), ", ".join(result.errors))
	var mission: MissionDefinition = result.mission
	assert_eq(mission.id, "test_mission")
	assert_eq(mission.world, 1)
	assert_eq(mission.start_heading, Heading.EAST)
	assert_eq(mission.grid.get_width(), 6)
	assert_eq(mission.grid.get_height(), 3)
	assert_eq(mission.grid.get_start(), Vector2i(1, 1))
	assert_eq(mission.grid.get_goal(), Vector2i(4, 1))
	assert_eq(mission.grid.get_bonus(), Vector2i(2, 1))
	assert_eq(mission.par_blocks, 3)
	assert_eq(mission.max_blocks(), 6)
	assert_false(mission.allows_repeat())
	assert_true(mission.rules.allows("forward"))
	assert_false(mission.rules.allows("turn_left"))
	assert_eq(mission.bonus_policy, "collect_on_entry")
	assert_eq(mission.reference.blocks.size(), 3)
	assert_eq(mission.reference.mission_id, "test_mission", "the reference is stamped with the mission's id")
	assert_eq(Array(mission.layout_rows()), ["######", "#S*.G#", "######"])


func test_parses_the_real_mission_four_file_with_json_floats() -> void:
	# JSON turns every number into a float; the parser must cope with the real file.
	var data: Dictionary = MF.real_mission_dict("w1_m4_repeat_the_steps")
	var result: MissionDefinition.ParseResult = MissionDefinition.from_dict(data)
	assert_true(result.is_ok(), ", ".join(result.errors))
	var mission: MissionDefinition = result.mission
	assert_eq(mission.id, "w1_m4_repeat_the_steps")
	assert_eq(mission.max_blocks(), 8)
	assert_eq(mission.par_blocks, 5)
	assert_true(mission.allows_repeat())
	assert_eq(mission.rules.repeat_min, 2)
	assert_eq(mission.rules.repeat_max, 9)
	assert_eq(mission.reference.blocks.size(), 1)
	assert_eq(ProgramMetrics.count_blocks(mission.reference.blocks), 5)


func test_a_narrowed_repeat_range_is_carried_into_the_rules() -> void:
	var data: Dictionary = MF.base_dict()
	data["allowed_blocks"] = ["forward", "repeat"]
	data["repeat"] = {"min": 3, "max": 5, "allow_nesting": false}
	data["reference"] = [{"id": "r", "t": "repeat", "n": 3, "body": [{"id": "f", "t": "forward"}]}]
	var mission: MissionDefinition = MF.mission(data)
	assert_not_null(mission)
	assert_true(mission.allows_repeat())
	assert_eq(mission.rules.repeat_min, 3)
	assert_eq(mission.rules.repeat_max, 5)


func test_the_input_is_not_modified_and_not_aliased() -> void:
	var data: Dictionary = MF.base_dict()
	var before: Dictionary = data.duplicate(true)
	var mission: MissionDefinition = MF.mission(data)
	assert_eq(data, before, "parsing never modifies its input")
	(data["layout"] as Array)[1] = "#S*.G#!"
	(data["reference"] as Array).clear()
	assert_eq(Array(mission.layout_rows()), ["######", "#S*.G#", "######"], "later edits to the data do not change the mission")
	assert_eq(mission.reference.blocks.size(), 3)


func test_mission_ids_must_be_valid_identifiers() -> void:
	for good: String in ["a", "w1_m1_wake_up_pip", "mission-2", "x".repeat(64)]:
		var data: Dictionary = MF.base_dict()
		data["id"] = good
		assert_true(MissionDefinition.from_dict(data).is_ok(), good)


# ------------------------------------------------------------------ rejections --

func test_rejects_non_objects() -> void:
	for bad: Variant in [null, 5, "mission", [], true]:
		_assert_error(bad, "must be an object", str(bad))


func test_rejects_unknown_fields() -> void:
	var data: Dictionary = MF.base_dict()
	data["difficulty"] = "hard"
	_assert_error(data, "Unknown mission field 'difficulty'", "extra field")
	data = MF.base_dict()
	data[7] = "seven"
	_assert_error(data, "Unknown mission field", "non-text key")


func test_rejects_a_bad_schema_version() -> void:
	for bad: Variant in [0, 2, "1", null, 1.5]:
		_assert_error(_with("schema_version", bad), "schema_version", "version %s" % str(bad))
	var missing: Dictionary = MF.base_dict()
	missing.erase("schema_version")
	_assert_error(missing, "schema_version", "missing")


func test_rejects_bad_ids() -> void:
	for bad: Variant in ["", "has space", "a/b", "é", 5, null, [], "x".repeat(65)]:
		_assert_error(_with("id", bad), "'id'", "id %s" % str(bad).left(20))


func test_rejects_bad_world_numbers() -> void:
	for bad: Variant in [0, -1, 1.5, "1", null, true]:
		_assert_error(_with("world", bad), "'world'", "world %s" % str(bad))


func test_layout_problems_are_reported_with_the_layout_prefix() -> void:
	_assert_error(_with("layout", "S.G"), "layout:", "not a list")
	_assert_error(_with("layout", []), "layout:", "empty")
	_assert_error(_with("layout", ["S.G", ".."]), "layout:", "ragged")
	_assert_error(_with("layout", ["S?G"]), "not a valid tile symbol", "bad symbol")
	_assert_error(_with("layout", ["..G"]), "no start tile", "no start")
	_assert_error(_with("layout", ["S.."]), "no goal tile", "no goal")
	_assert_error(_with("layout", ["SSG"]), "2 start tiles", "two starts")
	_assert_error(_with("layout", ["SGG"]), "2 goal tiles", "two goals")
	_assert_error(_with("layout", ["S**G"]), "2 bonus bolts", "two bolts")


func test_rejects_bad_start_headings() -> void:
	for bad: Variant in ["X", "e", "EE", "", 0, null, ["E"]]:
		_assert_error(_with("start_heading", bad), "start_heading", "heading %s" % str(bad))
	for good: String in ["E", "S", "W", "N"]:
		assert_true(MissionDefinition.from_dict(_with("start_heading", good)).is_ok(), good)


func test_block_rule_problems_come_from_the_shared_rules_parser() -> void:
	_assert_error(_with("allowed_blocks", []), "allowed_blocks", "empty")
	_assert_error(_with("allowed_blocks", ["forward", "teleport"]), "teleport", "unknown block")
	_assert_error(_with("max_blocks", 0), "max_blocks", "zero limit")
	_assert_error(_with("max_blocks", 65), "max_blocks", "limit above the absolute bound")
	_assert_error(_with("block_count_policy", "primitives"), "block_count_policy", "other policy")
	_assert_error(_with("repeat", {"min": 2, "max": 9, "allow_nesting": true}), "Nested Repeat", "nesting on")


func test_untrusted_policy_values_never_crash_the_parser() -> void:
	# Mixed-type comparisons can raise in GDScript (D25); none of these may.
	for junk: Variant in [5, 2.5, true, false, null, [], {}, Vector2.ONE]:
		_assert_error(_with("bonus_policy", junk), "bonus_policy", "bonus_policy=%s" % str(junk))
		_assert_error(_with("block_count_policy", junk), "block_count_policy", "block_count_policy=%s" % str(junk))


func test_rejects_other_bonus_policies() -> void:
	_assert_error(_with("bonus_policy", "collect_on_pickup"), "bonus_policy", "unknown policy")
	var missing: Dictionary = MF.base_dict()
	missing.erase("bonus_policy")
	_assert_error(missing, "bonus_policy", "missing")


func test_rejects_bad_par_values() -> void:
	for bad: Variant in [0, -1, 65, 2.5, "3", null, true]:
		_assert_error(_with("par_blocks", bad), "par_blocks", "par %s" % str(bad))


func test_rejects_a_bad_reference() -> void:
	_assert_error(_with("reference", "FFF"), "'reference' must be a list", "text instead of a list")
	_assert_error(_with("reference", null), "'reference' must be a list", "null")
	_assert_error(_with("reference", [{"t": "forward"}]), "reference:", "block without an id")
	_assert_error(_with("reference", [{"id": "a", "t": 5}]), "reference:", "block type as number")
	_assert_error(_with("reference", [{"id": "o", "t": "repeat", "n": 2, "body": [
		{"id": "i", "t": "repeat", "n": 2, "body": [{"id": "x", "t": "forward"}]},
	]}]), "reference:", "nested repeat")


func test_a_reference_can_be_empty_for_the_validator_to_judge() -> void:
	# An empty reference is structurally fine; MissionValidator reports that it is invalid.
	var mission: MissionDefinition = MF.mission(_with("reference", []))
	assert_not_null(mission)
	assert_true(mission.reference.blocks.is_empty())


func test_every_problem_is_reported_together() -> void:
	var result: MissionDefinition.ParseResult = MissionDefinition.from_dict({"id": 5, "extra": 1})
	assert_false(result.is_ok())
	assert_gte(result.errors.size(), 7, "unknown field, schema, id, world, layout, heading, rules, policy, par, reference all reported")


func test_hostile_layout_values_are_rejected_not_crashed_on() -> void:
	for junk: Variant in [null, 5, [5], [null], [[]], [{"a": 1}], "x"]:
		var data: Dictionary = MF.base_dict()
		data["layout"] = junk
		assert_false(MissionDefinition.from_dict(data).is_ok(), "layout %s" % str(junk))
