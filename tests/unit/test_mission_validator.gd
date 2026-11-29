extends GutTest
## MissionValidator: every way a mission can be an unsound puzzle.

const MF = preload("res://tests/support/mission_fixtures.gd")

const Code = MissionIssue.Code


func _validate(data: Dictionary) -> MissionReport:
	var mission: MissionDefinition = MF.mission(data)
	assert_not_null(mission, "fixture parses: %s" % ", ".join(MissionDefinition.from_dict(data).errors))
	return MissionValidator.validate(mission)


func _assert_code(report: MissionReport, code: int, label: String) -> void:
	assert_true(report.has_code(code), "%s: expected %s but got [%s]" % [label, MissionIssue.id_of(code), ", ".join(report.describe_all())])


func _with(changes: Dictionary) -> Dictionary:
	var data: Dictionary = MF.base_dict()
	for key: String in changes:
		data[key] = changes[key]
	return data


func test_a_sound_mission_has_no_issues() -> void:
	var report: MissionReport = _validate(MF.base_dict())
	assert_true(report.is_valid(), ", ".join(report.describe_all()))
	assert_eq(report.issues.size(), 0)


func test_every_real_mission_is_sound() -> void:
	for id: String in ["w1_m1_wake_up_pip", "w1_m2_turn_at_the_sign", "w1_m3_follow_the_route", "w1_m4_repeat_the_steps", "w1_m5_workshop_delivery"]:
		var report: MissionReport = _validate(MF.real_mission_dict(id))
		assert_true(report.is_valid(), "%s: %s" % [id, ", ".join(report.describe_all())])


# ------------------------------------------------------------------------ map --

func test_no_forward_block_means_pip_can_never_move() -> void:
	var report: MissionReport = _validate(_with({
		"allowed_blocks": ["turn_left"],
		"reference": [{"id": "r", "t": "turn_left"}],
	}))
	_assert_code(report, Code.NO_FORWARD_BLOCK, "only turn_left")


func test_a_mission_needs_a_bonus_bolt() -> void:
	var report: MissionReport = _validate(_with({"layout": ["######", "#S..G#", "######"]}))
	_assert_code(report, Code.NO_BONUS_BOLT, "no bolt on the map")


func test_an_unreachable_bonus_bolt_is_reported() -> void:
	var report: MissionReport = _validate(_with({"layout": ["#######", "#S.G#*#", "#######"]}))
	_assert_code(report, Code.BONUS_UNREACHABLE, "bolt behind a wall")
	assert_false(report.has_code(Code.NO_BONUS_BOLT), "it exists, it just cannot be reached")


func test_an_unreachable_goal_is_reported() -> void:
	var report: MissionReport = _validate(_with({"layout": ["######", "#S*#G#", "######"]}))
	_assert_code(report, Code.GOAL_UNREACHABLE, "goal behind a wall")
	_assert_code(report, Code.REFERENCE_DOES_NOT_REACH_GOAL, "so the reference cannot win either")


func test_a_goal_sealed_in_two_dimensions_is_unreachable() -> void:
	var report: MissionReport = _validate(_with({"layout": [
		"#######",
		"#S.#..#",
		"#*.#.G#",
		"#######",
	]}))
	_assert_code(report, Code.GOAL_UNREACHABLE, "a wall column splits the map")


# ------------------------------------------------------------------------ par --

func test_par_above_the_block_limit_is_reported() -> void:
	var report: MissionReport = _validate(_with({"par_blocks": 7}))
	_assert_code(report, Code.PAR_ABOVE_MAX, "par 7, limit 6")


func test_par_equal_to_the_limit_is_fine() -> void:
	var data: Dictionary = _with({"par_blocks": 6, "max_blocks": 6})
	data["reference"] = [{"id": "a", "t": "forward"}, {"id": "b", "t": "forward"}, {"id": "c", "t": "forward"}]
	assert_true(_validate(data).is_valid())


# ------------------------------------------------------------------ the reference --

func test_a_reference_using_a_block_the_mission_forbids_is_invalid() -> void:
	var report: MissionReport = _validate(_with({"reference": [
		{"id": "a", "t": "forward"}, {"id": "b", "t": "turn_left"}, {"id": "c", "t": "forward"},
	]}))
	_assert_code(report, Code.REFERENCE_INVALID, "turn_left is not allowed here")
	assert_true(report.issues[report.issues.size() - 1].detail.contains("block_not_allowed"), "the reason from the program validator is included")
	assert_false(report.has_code(Code.REFERENCE_DOES_NOT_REACH_GOAL), "an invalid program is never run")


func test_a_reference_over_the_block_limit_is_invalid() -> void:
	var blocks: Array = []
	for i: int in 7:
		blocks.append({"id": "f%d" % i, "t": "forward"})
	var report: MissionReport = _validate(_with({"reference": blocks, "par_blocks": 3}))
	_assert_code(report, Code.REFERENCE_INVALID, "7 blocks, limit 6")


func test_an_empty_reference_is_invalid() -> void:
	_assert_code(_validate(_with({"reference": []})), Code.REFERENCE_INVALID, "no blocks")


func test_a_reference_that_stops_short_does_not_reach_the_goal() -> void:
	var report: MissionReport = _validate(_with({"reference": [{"id": "a", "t": "forward"}, {"id": "b", "t": "forward"}]}))
	_assert_code(report, Code.REFERENCE_DOES_NOT_REACH_GOAL, "two forwards of three")
	var issue: MissionIssue = report.issues[0]
	assert_true(issue.detail.contains("not_at_goal"), issue.detail)


func test_a_reference_that_bumps_does_not_reach_the_goal() -> void:
	var blocks: Array = []
	for i: int in 4:
		blocks.append({"id": "f%d" % i, "t": "forward"})
	var report: MissionReport = _validate(_with({"reference": blocks, "par_blocks": 4}))
	_assert_code(report, Code.REFERENCE_DOES_NOT_REACH_GOAL, "four forwards hit the wall")
	assert_true(report.issues[0].detail.contains("bump"), report.issues[0].detail)


func test_a_reference_that_skips_the_bolt_is_reported() -> void:
	# The bolt sits off the route: the goal is reachable, the reference just ignores the bolt.
	var report: MissionReport = _validate(_with({
		"layout": ["#####", "#S.G#", "#.*.#", "#####"],
		"reference": [{"id": "a", "t": "forward"}, {"id": "b", "t": "forward"}],
		"par_blocks": 2,
	}))
	_assert_code(report, Code.REFERENCE_MISSES_BONUS, "three stars would be impossible")
	assert_false(report.has_code(Code.REFERENCE_DOES_NOT_REACH_GOAL))


func test_a_reference_over_par_is_reported() -> void:
	var report: MissionReport = _validate(_with({"par_blocks": 2}))
	_assert_code(report, Code.REFERENCE_OVER_PAR, "3 blocks, par 2")
	assert_true(report.issues[0].detail.contains("3") and report.issues[0].detail.contains("2"))


func test_a_reference_under_par_is_allowed() -> void:
	# Par is a target the reference must not exceed; a shorter reference is only a loose par.
	var data: Dictionary = _with({"par_blocks": 5})
	assert_true(_validate(data).is_valid())


func test_the_reference_is_run_with_the_missions_start_heading() -> void:
	# Start facing south in a vertical corridor: two forwards win. If the heading were ignored it would fail.
	var report: MissionReport = _validate(_with({
		"layout": ["###", "#S#", "#*#", "#G#", "###"],
		"start_heading": "S",
		"reference": [{"id": "a", "t": "forward"}, {"id": "b", "t": "forward"}],
		"par_blocks": 2,
	}))
	assert_true(report.is_valid(), ", ".join(report.describe_all()))


# ------------------------------------------------------------------- reporting --

func test_several_problems_are_reported_together() -> void:
	var report: MissionReport = _validate(_with({
		"layout": ["#####", "#S.G#", "#####"],  # no bolt
		"par_blocks": 9,                          # above the limit
		"allowed_blocks": ["turn_left"],          # no forward
		"reference": [{"id": "a", "t": "turn_left"}],
	}))
	_assert_code(report, Code.NO_FORWARD_BLOCK, "together")
	_assert_code(report, Code.NO_BONUS_BOLT, "together")
	_assert_code(report, Code.PAR_ABOVE_MAX, "together")


func test_validation_is_deterministic_and_does_not_change_the_mission() -> void:
	var mission: MissionDefinition = MF.mission(_with({"par_blocks": 2}))
	var rows_before: PackedStringArray = mission.layout_rows()
	var first: PackedStringArray = MissionValidator.validate(mission).describe_all()
	var second: PackedStringArray = MissionValidator.validate(mission).describe_all()
	assert_eq(first, second)
	assert_eq(mission.layout_rows(), rows_before)
	assert_true(mission.reference.equals(mission.reference.duplicate_tree()))


func test_every_issue_code_has_a_unique_stable_id() -> void:
	var seen: Dictionary = {}
	for value: int in MissionIssue.Code.values():
		var id: String = MissionIssue.id_of(value)
		assert_ne(id, "", "code %d has an id" % value)
		assert_false(seen.has(id), id)
		seen[id] = true
	assert_eq(MissionIssue.id_of(-1), "")
	assert_eq(MissionIssue.id_of(999), "")


func test_report_helpers() -> void:
	var report := MissionReport.new()
	assert_true(report.is_valid())
	report.add(Code.NO_BONUS_BOLT, "detail")
	report.add(Code.PAR_ABOVE_MAX)
	assert_false(report.is_valid())
	assert_true(report.has_code(Code.NO_BONUS_BOLT))
	assert_false(report.has_code(Code.GOAL_UNREACHABLE))
	assert_eq(report.codes(), [Code.NO_BONUS_BOLT, Code.PAR_ABOVE_MAX] as Array[int])
	assert_eq(report.describe_all()[0], "no_bonus_bolt: detail")
	assert_eq(report.describe_all()[1], "par_above_max")
