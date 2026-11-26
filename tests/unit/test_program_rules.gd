extends GutTest
## ProgramRules: building validated per-mission rules from mission data.

const MISSION_PATH: String = "res://data/missions/w1_m4_repeat_the_steps.json"


func _good() -> Dictionary:
	return {
		"id": "m_test",
		"allowed_blocks": ["forward", "turn_left"],
		"max_blocks": 6,
		"block_count_policy": "all_nodes",
	}


func _assert_error(mission: Variant, fragment: String, label: String) -> void:
	var result: ProgramRules.Result = ProgramRules.from_mission_dict(mission)
	assert_false(result.is_ok(), "%s should be rejected" % label)
	assert_null(result.rules, label)
	var joined: String = " | ".join(result.errors)
	assert_true(joined.contains(fragment), "%s: expected '%s' in: %s" % [label, fragment, joined])


func test_mission_four_file_produces_the_documented_rules() -> void:
	var mission: Variant = JSON.parse_string(FileAccess.get_file_as_string(MISSION_PATH))
	var result: ProgramRules.Result = ProgramRules.from_mission_dict(mission)
	assert_true(result.is_ok(), ", ".join(result.errors))
	var rules: ProgramRules = result.rules
	assert_eq(rules.mission_id, "w1_m4_repeat_the_steps")
	assert_eq(rules.allowed_blocks, ["forward", "turn_left", "turn_right", "repeat"] as Array[String])
	assert_eq(rules.max_blocks, 8)
	assert_eq(rules.repeat_min, 2)
	assert_eq(rules.repeat_max, 9)
	assert_eq(rules.count_policy, "all_nodes")


func test_minimal_mission_without_repeat_uses_the_language_range() -> void:
	var result: ProgramRules.Result = ProgramRules.from_mission_dict(_good())
	assert_true(result.is_ok(), ", ".join(result.errors))
	assert_eq(result.rules.repeat_min, 2)
	assert_eq(result.rules.repeat_max, 9)
	assert_true(result.rules.allows("forward"))
	assert_true(result.rules.allows("turn_left"))
	assert_false(result.rules.allows("turn_right"))
	assert_false(result.rules.allows("repeat"))
	assert_false(result.rules.allows("jump"))


func test_other_mission_fields_are_ignored() -> void:
	var mission: Dictionary = _good()
	mission["layout"] = ["S.G"]
	mission["story"] = "anything"
	assert_true(ProgramRules.from_mission_dict(mission).is_ok())


func test_repeat_range_can_be_narrowed() -> void:
	var mission: Dictionary = _good()
	mission["repeat"] = {"min": 3, "max": 5, "allow_nesting": false}
	var result: ProgramRules.Result = ProgramRules.from_mission_dict(mission)
	assert_true(result.is_ok())
	assert_eq(result.rules.repeat_min, 3)
	assert_eq(result.rules.repeat_max, 5)


func test_float_numbers_from_json_are_accepted() -> void:
	var mission: Dictionary = _good()
	mission["max_blocks"] = 8.0
	mission["repeat"] = {"min": 2.0, "max": 9.0}
	var result: ProgramRules.Result = ProgramRules.from_mission_dict(mission)
	assert_true(result.is_ok())
	assert_eq(result.rules.max_blocks, 8)


func test_rejects_a_non_object_mission() -> void:
	for bad: Variant in [null, 5, "m", []]:
		_assert_error(bad, "must be an object", str(bad))


func test_rejects_bad_ids() -> void:
	var mission: Dictionary = _good()
	mission.erase("id")
	_assert_error(mission, "'id'", "missing id")
	mission["id"] = ""
	_assert_error(mission, "'id'", "empty id")
	mission["id"] = 7
	_assert_error(mission, "'id'", "numeric id")


func test_rejects_bad_allowed_blocks() -> void:
	var mission: Dictionary = _good()
	mission.erase("allowed_blocks")
	_assert_error(mission, "allowed_blocks", "missing")
	mission["allowed_blocks"] = []
	_assert_error(mission, "allowed_blocks", "empty")
	mission["allowed_blocks"] = "forward"
	_assert_error(mission, "allowed_blocks", "not a list")
	mission["allowed_blocks"] = ["forward", "teleport"]
	_assert_error(mission, "teleport", "unknown block")
	mission["allowed_blocks"] = ["forward", "forward"]
	_assert_error(mission, "twice", "duplicate")
	mission["allowed_blocks"] = ["forward", 5]
	_assert_error(mission, "'5'", "non-text entry")


func test_rejects_bad_block_limits() -> void:
	for bad: Variant in [null, 0, -3, 65, 2.5, "8", true]:
		var mission: Dictionary = _good()
		mission["max_blocks"] = bad
		_assert_error(mission, "max_blocks", "max_blocks=%s" % str(bad))
	var no_limit: Dictionary = _good()
	no_limit.erase("max_blocks")
	_assert_error(no_limit, "max_blocks", "missing")


func test_accepts_the_block_limit_boundaries() -> void:
	for ok: int in [1, 64]:
		var mission: Dictionary = _good()
		mission["max_blocks"] = ok
		assert_true(ProgramRules.from_mission_dict(mission).is_ok(), "max_blocks=%d" % ok)


func test_rejects_other_count_policies() -> void:
	var mission: Dictionary = _good()
	mission["block_count_policy"] = "primitives_only"
	_assert_error(mission, "block_count_policy", "other policy")
	mission.erase("block_count_policy")
	_assert_error(mission, "block_count_policy", "missing policy")


func test_untrusted_values_of_any_type_are_rejected_without_script_errors() -> void:
	# Comparing mixed types can raise in GDScript; none of these may crash the parser.
	for junk: Variant in [5, 2.5, true, false, null, [], {}, Vector2.ONE]:
		var mission: Dictionary = _good()
		mission["block_count_policy"] = junk
		_assert_error(mission, "block_count_policy", "policy=%s" % str(junk))
	for junk: Variant in [5, "yes", [], {}, null, 1.0]:
		var mission: Dictionary = _good()
		mission["repeat"] = {"min": 2, "max": 9, "allow_nesting": junk}
		_assert_error(mission, "Nested Repeat", "allow_nesting=%s" % str(junk))


func test_rejects_bad_repeat_configuration() -> void:
	var cases: Array = [
		[{"min": 1, "max": 5}, "min below the language minimum"],
		[{"min": 2, "max": 10}, "max above the language maximum"],
		[{"min": 6, "max": 3}, "min above max"],
		[{"min": "2", "max": 5}, "text min"],
		[{"max": 5}, "missing min"],
		[{"min": 2}, "missing max"],
		[{}, "empty config"],
	]
	for c: Array in cases:
		var mission: Dictionary = _good()
		mission["repeat"] = c[0]
		_assert_error(mission, "'repeat'", c[1])
	var not_object: Dictionary = _good()
	not_object["repeat"] = 5
	_assert_error(not_object, "'repeat' must be an object", "repeat as number")


func test_nested_repeat_cannot_be_enabled() -> void:
	var mission: Dictionary = _good()
	mission["repeat"] = {"min": 2, "max": 9, "allow_nesting": true}
	_assert_error(mission, "Nested Repeat", "allow_nesting true")
	mission["repeat"] = {"min": 2, "max": 9, "allow_nesting": "yes"}
	_assert_error(mission, "Nested Repeat", "allow_nesting truthy text")
	mission["repeat"] = {"min": 2, "max": 9, "allow_nesting": false}
	assert_true(ProgramRules.from_mission_dict(mission).is_ok())


func test_every_problem_is_reported_together() -> void:
	var result: ProgramRules.Result = ProgramRules.from_mission_dict({"max_blocks": 0})
	assert_false(result.is_ok())
	assert_gte(result.errors.size(), 4, "id, allowed_blocks, max_blocks and policy all reported")


func test_create_copies_the_allowed_list() -> void:
	var allowed: Array[String] = ["forward"]
	var rules: ProgramRules = ProgramRules.create("m", allowed, 5)
	allowed.append("turn_left")
	assert_false(rules.allows("turn_left"), "later edits to the caller's list do not leak in")
	assert_eq(rules.max_blocks, 5)
	assert_eq(rules.mission_id, "m")
