extends GutTest
## Campaign.from_data: strict loading, every consistency rule, and the queries.

const MF = preload("res://tests/support/mission_fixtures.gd")


## Two small, valid, DIFFERENT missions to build campaigns from.
func _mission_a() -> Dictionary:
	var data: Dictionary = MF.base_dict()
	data["id"] = "m_a"
	return data


func _mission_b() -> Dictionary:
	var data: Dictionary = MF.base_dict()
	data["id"] = "m_b"
	data["layout"] = ["#######", "#S*..G#", "#######"]
	data["max_blocks"] = 8
	data["par_blocks"] = 4
	data["reference"] = [{"id": "r1", "t": "forward"}, {"id": "r2", "t": "forward"}, {"id": "r3", "t": "forward"}, {"id": "r4", "t": "forward"}]
	return data


func _campaign_data() -> Dictionary:
	return {
		"schema_version": 1,
		"worlds": [
			{"id": "w_one", "number": 1, "status": "playable", "missions": [
				{"id": "m_a", "concept": "motors", "guided_tutorial": true},
				{"id": "m_b", "concept": "direction", "package_attached": true},
			]},
			{"id": "w_two", "number": 2, "status": "coming_soon", "missions": []},
		],
	}


func _missions() -> Dictionary:
	return {"m_a": _mission_a(), "m_b": _mission_b()}


func _load(campaign: Variant = null, missions: Dictionary = {}) -> Campaign.LoadResult:
	return Campaign.from_data(campaign if campaign != null else _campaign_data(), missions if not missions.is_empty() else _missions())


func _assert_error(result: Campaign.LoadResult, fragment: String, label: String) -> void:
	assert_false(result.is_ok(), "%s should be rejected" % label)
	assert_null(result.campaign, "%s: a rejected load returns no campaign" % label)
	var joined: String = " | ".join(result.errors)
	assert_true(joined.contains(fragment), "%s: expected '%s' in: %s" % [label, fragment, joined])


# -------------------------------------------------------------------- success --

func test_a_valid_campaign_loads() -> void:
	var result: Campaign.LoadResult = _load()
	assert_true(result.is_ok(), ", ".join(result.errors))
	var campaign: Campaign = result.campaign
	assert_eq(campaign.get_worlds().size(), 2)
	assert_eq(campaign.all_mission_ids(), ["m_a", "m_b"] as Array[String])


func test_world_and_mission_queries() -> void:
	var campaign: Campaign = _load().campaign
	var one: Campaign.World = campaign.get_world(1)
	assert_eq(one.id, "w_one")
	assert_true(one.is_playable())
	assert_eq(one.mission_ids, ["m_a", "m_b"] as Array[String])
	assert_false(campaign.get_world(2).is_playable())
	assert_null(campaign.get_world(3))
	assert_eq(campaign.get_world_mission_ids(1), ["m_a", "m_b"] as Array[String])
	assert_eq(campaign.get_world_mission_ids(2), [] as Array[String], "coming soon holds no missions")
	assert_eq(campaign.get_world_mission_ids(99), [] as Array[String])
	assert_true(campaign.has_mission("m_a"))
	assert_false(campaign.has_mission("nope"))
	assert_eq(campaign.get_mission("m_b").par_blocks, 4)
	assert_null(campaign.get_mission("nope"))


func test_world_mission_ids_are_a_copy() -> void:
	var campaign: Campaign = _load().campaign
	var ids: Array[String] = campaign.get_world_mission_ids(1)
	ids.clear()
	assert_eq(campaign.get_world_mission_ids(1).size(), 2)


func test_play_order_navigation() -> void:
	var campaign: Campaign = _load().campaign
	assert_eq(campaign.get_first_mission_id(), "m_a")
	assert_eq(campaign.next_mission_id("m_a"), "m_b")
	assert_eq(campaign.next_mission_id("m_b"), "", "the end of a world has no next mission")
	assert_eq(campaign.next_mission_id("nope"), "")
	assert_eq(campaign.get_mission_number("m_a"), 1)
	assert_eq(campaign.get_mission_number("m_b"), 2)
	assert_eq(campaign.get_mission_number("nope"), 0)


func test_mission_meta() -> void:
	var campaign: Campaign = _load().campaign
	var a: Campaign.MissionMeta = campaign.get_mission_meta("m_a")
	assert_eq(a.concept, "motors")
	assert_true(a.guided_tutorial)
	assert_false(a.package_attached)
	var b: Campaign.MissionMeta = campaign.get_mission_meta("m_b")
	assert_eq(b.concept, "direction")
	assert_false(b.guided_tutorial)
	assert_true(b.package_attached)
	assert_null(campaign.get_mission_meta("nope"))


func test_the_first_mission_skips_worlds_that_are_coming_soon() -> void:
	var data: Dictionary = _campaign_data()
	var worlds: Array = data["worlds"]
	worlds.reverse()  # the coming-soon world now comes first
	var campaign: Campaign = Campaign.from_data(data, _missions()).campaign
	assert_eq(campaign.get_first_mission_id(), "m_a")


func test_a_campaign_with_only_coming_soon_worlds_has_no_first_mission() -> void:
	var data: Dictionary = {"schema_version": 1, "worlds": [{"id": "w", "number": 1, "status": "coming_soon", "missions": []}]}
	var result: Campaign.LoadResult = Campaign.from_data(data, {})
	assert_true(result.is_ok(), ", ".join(result.errors))
	assert_eq(result.campaign.get_first_mission_id(), "")


# ----------------------------------------------------------------- structure errors --

func test_rejects_a_non_object_campaign() -> void:
	for bad: Variant in [null, 5, "x", []]:
		_assert_error(Campaign.from_data(bad, _missions()), "not an object", str(bad))


func test_rejects_unknown_campaign_fields_and_bad_versions() -> void:
	var data: Dictionary = _campaign_data()
	data["extra"] = true
	_assert_error(_load(data), "unknown field 'extra'", "extra field")
	data = _campaign_data()
	data["schema_version"] = 2
	_assert_error(_load(data), "schema_version", "version 2")
	data = _campaign_data()
	data.erase("schema_version")
	_assert_error(_load(data), "schema_version", "missing version")


func test_rejects_missing_or_empty_worlds() -> void:
	var data: Dictionary = _campaign_data()
	data["worlds"] = []
	_assert_error(_load(data), "'worlds' must be a non-empty list", "empty")
	data["worlds"] = "x"
	_assert_error(_load(data), "'worlds' must be a non-empty list", "not a list")


func test_rejects_malformed_worlds() -> void:
	var data: Dictionary = _campaign_data()
	data["worlds"] = [5]
	_assert_error(_load(data), "every world must be an object", "world as number")
	data = _campaign_data()
	data["worlds"][0]["colour"] = "red"
	_assert_error(_load(data), "unknown world field 'colour'", "extra world field")
	data = _campaign_data()
	data["worlds"][0]["id"] = "bad id"
	_assert_error(_load(data), "valid 'id'", "bad world id")
	data = _campaign_data()
	data["worlds"][1]["id"] = "w_one"
	_assert_error(_load(data), "used twice", "duplicate world id")
	data = _campaign_data()
	data["worlds"][1]["number"] = 1
	_assert_error(_load(data), "world number 1 is used twice", "duplicate world number")
	data = _campaign_data()
	data["worlds"][0]["number"] = 0
	_assert_error(_load(data), "'number'", "world number 0")


func test_rejects_bad_world_status() -> void:
	for bad: Variant in ["finished", "", 5, null]:
		var data: Dictionary = _campaign_data()
		data["worlds"][0]["status"] = bad
		_assert_error(_load(data), "status must be", "status %s" % str(bad))


func test_coming_soon_worlds_must_not_hold_missions_and_playable_worlds_must() -> void:
	var data: Dictionary = _campaign_data()
	data["worlds"][1]["missions"] = [{"id": "m_a", "concept": "loops"}]
	_assert_error(_load(data), "coming-soon world", "a coming-soon world with missions")
	data = _campaign_data()
	data["worlds"][0]["missions"] = []
	_assert_error(_load(data), "needs at least one mission", "an empty playable world")
	data = _campaign_data()
	data["worlds"][1].erase("missions")
	_assert_error(_load(data), "needs a 'missions' list", "missing missions list")


func test_rejects_malformed_mission_entries() -> void:
	var data: Dictionary = _campaign_data()
	data["worlds"][0]["missions"][0] = 5
	_assert_error(_load(data), "must be an object", "entry as number")
	data = _campaign_data()
	data["worlds"][0]["missions"][0]["difficulty"] = 3
	_assert_error(_load(data), "unknown mission entry field 'difficulty'", "extra entry field")
	data = _campaign_data()
	data["worlds"][0]["missions"][0]["id"] = ""
	_assert_error(_load(data), "valid 'id'", "empty mission id")
	data = _campaign_data()
	data["worlds"][0]["missions"][1]["id"] = "m_a"
	_assert_error(_load(data), "listed twice", "the same mission twice")


func test_concepts_are_validated_and_unique() -> void:
	var data: Dictionary = _campaign_data()
	data["worlds"][0]["missions"][0]["concept"] = "magic"
	_assert_error(_load(data), "needs a 'concept'", "unknown concept")
	data = _campaign_data()
	data["worlds"][0]["missions"][0].erase("concept")
	_assert_error(_load(data), "needs a 'concept'", "missing concept")
	data = _campaign_data()
	data["worlds"][0]["missions"][1]["concept"] = "motors"
	_assert_error(_load(data), "concept 'motors' is taught by both", "the same concept twice")


func test_flags_must_be_booleans() -> void:
	for flag: String in ["guided_tutorial", "package_attached"]:
		for bad: Variant in ["yes", 1, null, []]:
			var data: Dictionary = _campaign_data()
			data["worlds"][0]["missions"][0][flag] = bad
			_assert_error(_load(data), "must be true or false", "%s=%s" % [flag, str(bad)])


# ------------------------------------------------------------ mission file problems --

func test_a_missing_mission_file_is_reported() -> void:
	var missions: Dictionary = _missions()
	missions.erase("m_b")
	_assert_error(Campaign.from_data(_campaign_data(), missions), "'m_b' is missing", "no file for m_b")


func test_a_malformed_mission_is_reported_with_its_id() -> void:
	var missions: Dictionary = _missions()
	missions["m_b"]["layout"] = ["S.G", ".."]
	var result: Campaign.LoadResult = Campaign.from_data(_campaign_data(), missions)
	_assert_error(result, "mission m_b: layout:", "ragged layout")


func test_a_mission_file_that_is_not_an_object_is_reported() -> void:
	var missions: Dictionary = _missions()
	missions["m_a"] = "not json"
	_assert_error(Campaign.from_data(_campaign_data(), missions), "mission m_a: A mission must be an object", "text instead of a mission")


func test_a_mission_file_whose_id_differs_is_reported() -> void:
	var missions: Dictionary = _missions()
	missions["m_b"]["id"] = "something_else"
	_assert_error(Campaign.from_data(_campaign_data(), missions), "the file says its id is 'something_else'", "id mismatch")


func test_a_mission_in_the_wrong_world_is_reported() -> void:
	var missions: Dictionary = _missions()
	missions["m_b"]["world"] = 2
	_assert_error(Campaign.from_data(_campaign_data(), missions), "it says world 2 but is listed in world 1", "world mismatch")


func test_an_unsound_mission_fails_the_whole_campaign() -> void:
	var missions: Dictionary = _missions()
	missions["m_b"]["layout"] = ["######", "#S*#G#", "######"]  # the goal is walled off
	var result: Campaign.LoadResult = Campaign.from_data(_campaign_data(), missions)
	_assert_error(result, "mission m_b: goal_unreachable", "unreachable goal")
	_assert_error(result, "reference_does_not_reach_goal", "and its reference cannot win")


func test_a_mission_whose_reference_is_wrong_fails_the_campaign() -> void:
	var missions: Dictionary = _missions()
	missions["m_a"]["reference"] = [{"id": "a", "t": "forward"}]
	_assert_error(Campaign.from_data(_campaign_data(), missions), "reference_does_not_reach_goal", "reference stops short")


func test_two_missions_may_not_share_a_map() -> void:
	var missions: Dictionary = _missions()
	missions["m_b"] = _mission_a()
	missions["m_b"]["id"] = "m_b"
	_assert_error(Campaign.from_data(_campaign_data(), missions), "identical to the map of 'm_a'", "same map twice")


func test_every_problem_is_reported_in_one_pass() -> void:
	var data: Dictionary = _campaign_data()
	data["worlds"][0]["missions"][0]["concept"] = "magic"
	data["worlds"][1]["missions"] = [{"id": "m_a", "concept": "loops"}]
	var missions: Dictionary = _missions()
	missions["m_b"]["par_blocks"] = 99
	var result: Campaign.LoadResult = Campaign.from_data(data, missions)
	assert_false(result.is_ok())
	assert_gte(result.errors.size(), 3, "the concept, the coming-soon world and the bad mission are all listed")


func test_a_rejected_load_never_returns_a_partial_campaign() -> void:
	var missions: Dictionary = _missions()
	missions.erase("m_b")
	var result: Campaign.LoadResult = Campaign.from_data(_campaign_data(), missions)
	assert_null(result.campaign)
	assert_false(result.is_ok())


func test_loading_does_not_modify_its_input() -> void:
	var data: Dictionary = _campaign_data()
	var missions: Dictionary = _missions()
	var data_before: Dictionary = data.duplicate(true)
	var missions_before: Dictionary = missions.duplicate(true)
	Campaign.from_data(data, missions)
	assert_eq(data, data_before)
	assert_eq(missions, missions_before)


func test_load_default_with_a_missing_file_fails_cleanly() -> void:
	# The real loader on a path that does not exist: from_data with null stands in for a missing file.
	_assert_error(Campaign.from_data(null, {}), "not an object", "no campaign file")
