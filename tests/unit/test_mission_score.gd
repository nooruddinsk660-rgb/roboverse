extends GutTest
## MissionScore and MissionPlay: running programs on missions and earning stars.

const MF = preload("res://tests/support/mission_fixtures.gd")

const GOAL: int = MissionScore.STAR_GOAL
const PAR: int = MissionScore.STAR_PAR
const BONUS: int = MissionScore.STAR_BONUS

var _m4: MissionDefinition = null


func before_all() -> void:
	_m4 = MF.mission(MF.real_mission_dict("w1_m4_repeat_the_steps"))
	assert_not_null(_m4)


func _play(text: String, target: MissionDefinition = null) -> MissionScore:
	var mission: MissionDefinition = target if target != null else _m4
	return MissionPlay.evaluate(mission, MF.program_for(mission, text))


## A mission whose bolt is OFF the route, so the goal can be reached without it.
func _side_bolt_mission() -> MissionDefinition:
	var data: Dictionary = MF.base_dict()
	data["layout"] = ["#####", "#S.G#", "#.*.#", "#####"]
	data["allowed_blocks"] = ["forward", "turn_left", "turn_right"]
	data["max_blocks"] = 8
	data["par_blocks"] = 2
	data["reference"] = [  # F F reaches the goal; the bolt needs a detour
		{"id": "a", "t": "forward"}, {"id": "b", "t": "forward"},
	]
	return MF.mission(data)


# ------------------------------------------------------------------- the stars --

func test_the_reference_earns_all_three_stars() -> void:
	var score: MissionScore = MissionPlay.evaluate(_m4, _m4.reference)
	assert_true(score.is_complete())
	assert_eq(score.earned_mask(), GOAL | PAR | BONUS)
	assert_eq(score.stars(), 3)
	assert_false(score.rejected)


func test_the_run_facts_are_recorded() -> void:
	var score: MissionScore = MissionPlay.evaluate(_m4, _m4.reference)
	assert_eq(score.outcome, SimOutcome.Result.SUCCESS)
	assert_eq(score.block_count, 5)
	assert_eq(score.par, 5)
	assert_true(score.is_within_par())
	assert_true(score.bonus_collected)
	assert_eq(score.primitive_count, 16)
	assert_eq(score.ticks, 480)
	assert_eq(score.final_position, Vector2i(4, 4))
	assert_eq(score.final_heading, Heading.EAST)


func test_goal_and_bolt_but_over_par_earns_two_separate_stars() -> void:
	# The reference plus a harmless left and right turn: 7 blocks, still within the limit of 8.
	var score: MissionScore = _play("4[FRFL]LR")
	assert_true(score.is_complete())
	assert_eq(score.block_count, 7)
	assert_false(score.is_within_par())
	assert_true(score.bonus_collected)
	assert_eq(score.earned_mask(), GOAL | BONUS, "the par star is missing; the other two are independent of it")
	assert_eq(score.stars(), 2)


func test_goal_and_par_without_the_bolt() -> void:
	var mission: MissionDefinition = _side_bolt_mission()
	var score: MissionScore = _play("FF", mission)
	assert_true(score.is_complete())
	assert_false(score.bonus_collected)
	assert_true(score.is_within_par())
	assert_eq(score.earned_mask(), GOAL | PAR)
	assert_eq(score.stars(), 2)


func test_goal_alone_earns_one_star() -> void:
	var mission: MissionDefinition = _side_bolt_mission()
	# F (2,1), R faces south, L faces east again, F (3,1) = goal. Four blocks (par is 2), no bolt.
	var score: MissionScore = _play("FRLF", mission)
	assert_eq(score.outcome, SimOutcome.Result.SUCCESS)
	assert_false(score.bonus_collected)
	assert_false(score.is_within_par())
	assert_eq(score.earned_mask(), GOAL)
	assert_eq(score.stars(), 1)


func test_a_detour_to_the_bolt_earns_it_and_par_depends_on_the_block_count() -> void:
	# S(1,1): F (2,1), R faces S, F (2,2) = the bolt, L faces E, F (3,2), L faces N, F (3,1) = goal.
	var mission: MissionDefinition = _side_bolt_mission()
	mission.par_blocks = 7
	var within: MissionScore = _play("FRFLFLF", mission)
	assert_eq(within.block_count, 7)
	assert_eq(within.earned_mask(), GOAL | PAR | BONUS, "seven blocks against a par of seven: all three")
	mission.par_blocks = 6
	var over: MissionScore = _play("FRFLFLF", mission)
	assert_eq(over.earned_mask(), GOAL | BONUS, "the same program against a par of six loses only the par star")


func test_collecting_the_bolt_but_not_finishing_earns_nothing() -> void:
	var mission: MissionDefinition = _side_bolt_mission()
	var score: MissionScore = _play("FRFL", mission)  # ends on the bolt tile (2,2), not the goal
	assert_eq(score.outcome, SimOutcome.Result.NOT_AT_GOAL)
	assert_true(score.bonus_collected, "the bolt was picked up on the way")
	assert_eq(score.earned_mask(), 0, "a run that is not complete earns no stars")


# ------------------------------------------------- failed runs earn no stars at all --

func test_a_run_that_stops_short_earns_nothing_even_with_the_bolt_and_par() -> void:
	var score: MissionScore = _play("3[FRFL]")
	assert_eq(score.outcome, SimOutcome.Result.NOT_AT_GOAL)
	assert_true(score.bonus_collected, "the bolt was collected on the way")
	assert_true(score.is_within_par(), "and the program is short")
	assert_false(score.is_complete())
	assert_eq(score.earned_mask(), 0)
	assert_eq(score.stars(), 0)


func test_a_bump_earns_nothing() -> void:
	var score: MissionScore = _play("5[FRFL]")
	assert_eq(score.outcome, SimOutcome.Result.BUMP)
	assert_eq(score.stars(), 0)
	assert_true(score.bonus_collected, "the facts are still recorded")


func test_walking_into_the_first_wall_earns_nothing() -> void:
	var score: MissionScore = _play("FFF")
	assert_eq(score.outcome, SimOutcome.Result.BUMP)
	assert_eq(score.earned_mask(), 0)
	assert_eq(score.final_position, Vector2i(1, 0))


func test_an_unfinished_score_earns_nothing() -> void:
	var score := MissionScore.new()
	score.par = 5
	score.block_count = 1
	score.bonus_collected = true
	assert_eq(score.outcome, SimOutcome.Result.NONE)
	assert_eq(score.earned_mask(), 0)
	assert_eq(score.stars(), 0)
	score.outcome = SimOutcome.Result.CAP_EXCEEDED
	assert_eq(score.earned_mask(), 0)
	score.outcome = SimOutcome.Result.SUCCESS
	assert_eq(score.earned_mask(), GOAL | PAR | BONUS)


func test_every_verdict_but_success_earns_nothing() -> void:
	for verdict: int in [SimOutcome.Result.NONE, SimOutcome.Result.BUMP, SimOutcome.Result.NOT_AT_GOAL,
			SimOutcome.Result.CAP_EXCEEDED, SimOutcome.Result.INVALID_PROGRAM]:
		var score := MissionScore.new()
		score.par = 9
		score.block_count = 1
		score.bonus_collected = true
		score.outcome = verdict
		assert_eq(score.earned_mask(), 0, SimOutcome.id_of(verdict))


# ---------------------------------------------------------------- rejected programs --

func test_an_invalid_program_is_rejected_not_run() -> void:
	var program: Program = MF.program_for(_m4, "10[F]")  # Repeat 10 is above the maximum of 9
	var score: MissionScore = MissionPlay.evaluate(_m4, program)
	assert_true(score.rejected)
	assert_eq(score.outcome, SimOutcome.Result.INVALID_PROGRAM)
	assert_eq(score.stars(), 0)
	assert_true(score.report.has_code(ProgramIssue.Code.REPEAT_COUNT_OUT_OF_RANGE))
	assert_eq(score.block_count, 2, "the size is still reported")
	assert_eq(score.ticks, 0)
	assert_eq(score.primitive_count, 0)


func test_a_program_for_the_wrong_mission_is_rejected() -> void:
	var program: Program = MF.program_for(_m4, "FF")
	program.mission_id = "some_other_mission"
	var score: MissionScore = MissionPlay.evaluate(_m4, program)
	assert_true(score.rejected)
	assert_true(score.report.has_code(ProgramIssue.Code.MISSION_MISMATCH))


func test_a_null_program_is_rejected() -> void:
	var score: MissionScore = MissionPlay.evaluate(_m4, null)
	assert_true(score.rejected)
	assert_eq(score.block_count, 0)
	assert_eq(score.stars(), 0)


func test_an_empty_program_is_rejected() -> void:
	var empty := Program.new()
	empty.mission_id = _m4.id
	var score: MissionScore = MissionPlay.evaluate(_m4, empty)
	assert_true(score.rejected)
	assert_true(score.report.has_code(ProgramIssue.Code.EMPTY_PROGRAM))


func test_too_many_blocks_is_rejected() -> void:
	var score: MissionScore = _play("FFFFFFFFF")  # 9 blocks, the limit is 8
	assert_true(score.rejected)
	assert_true(score.report.has_code(ProgramIssue.Code.TOO_MANY_BLOCKS))


# --------------------------------------------------------------- play properties --

func test_play_uses_the_missions_start_heading() -> void:
	var data: Dictionary = MF.base_dict()
	data["layout"] = ["###", "#S#", "#*#", "#G#", "###"]
	data["start_heading"] = "S"
	data["par_blocks"] = 2
	data["reference"] = [{"id": "a", "t": "forward"}, {"id": "b", "t": "forward"}]
	var mission: MissionDefinition = MF.mission(data)
	var score: MissionScore = MissionPlay.evaluate(mission, mission.reference)
	assert_eq(score.stars(), 3, "facing south, two forwards reach the goal; facing east they would bump")
	assert_eq(score.final_heading, Heading.SOUTH)


func test_play_is_deterministic() -> void:
	var a: MissionScore = _play("4[FRFL]LR")
	var b: MissionScore = _play("4[FRFL]LR")
	for field: String in ["outcome", "block_count", "par", "bonus_collected", "primitive_count", "ticks", "final_position", "final_heading", "rejected"]:
		assert_eq(a.get(field), b.get(field), field)


func test_play_changes_neither_the_program_nor_the_mission() -> void:
	var program: Program = MF.program_for(_m4, "4[FRFL]")
	var before: Program = program.duplicate_tree()
	var rows: PackedStringArray = _m4.layout_rows()
	MissionPlay.evaluate(_m4, program)
	assert_true(program.equals(before))
	assert_eq(_m4.layout_rows(), rows)
	assert_true(_m4.reference.equals(_m4.reference.duplicate_tree()))


func test_par_zero_never_counts_as_within_par() -> void:
	var score := MissionScore.new()
	score.block_count = 0
	score.par = 0
	assert_false(score.is_within_par())


func test_par_boundary_is_inclusive() -> void:
	var score := MissionScore.new()
	score.par = 5
	score.block_count = 5
	assert_true(score.is_within_par())
	score.block_count = 6
	assert_false(score.is_within_par())
	score.block_count = 4
	assert_true(score.is_within_par())


# ----------------------------------------------------------------- star bit logic --

func test_star_count_matches_the_number_of_set_bits() -> void:
	for mask: int in 8:
		var expected: int = (mask & 1) + ((mask >> 1) & 1) + ((mask >> 2) & 1)
		assert_eq(MissionScore.star_count(mask), expected, "mask %d" % mask)


func test_star_count_ignores_bits_that_are_not_stars() -> void:
	assert_eq(MissionScore.star_count(255), 3)
	assert_eq(MissionScore.star_count(8), 0)
	assert_eq(MissionScore.star_count(-1), 3, "negative masks cannot invent stars")


func test_merging_stars_over_every_pair_of_masks() -> void:
	for old_mask: int in 8:
		for new_mask: int in 8:
			var merged: int = MissionScore.merge(old_mask, new_mask)
			assert_eq(merged, old_mask | new_mask, "%d + %d" % [old_mask, new_mask])
			assert_eq(merged & old_mask, old_mask, "no previously earned star is ever lost (%d + %d)" % [old_mask, new_mask])
			assert_eq(merged & new_mask, new_mask)
			assert_gte(MissionScore.star_count(merged), MissionScore.star_count(old_mask))
			assert_eq(MissionScore.merge(new_mask, old_mask), merged, "order does not matter")
		assert_eq(MissionScore.merge(old_mask, old_mask), old_mask, "merging a run with itself changes nothing")


func test_a_worse_replay_never_reduces_the_stars() -> void:
	var best: int = MissionScore.merge(0, GOAL | PAR | BONUS)
	best = MissionScore.merge(best, 0)  # a failed replay
	assert_eq(MissionScore.star_count(best), 3)
	best = MissionScore.merge(best, GOAL)
	assert_eq(MissionScore.star_count(best), 3)


func test_stars_from_different_runs_combine() -> void:
	# One run within par but missing the bolt, another with the bolt but over par: the child keeps all three.
	var first: int = GOAL | PAR
	var second: int = GOAL | BONUS
	assert_eq(MissionScore.merge(first, second), GOAL | PAR | BONUS)


func test_merge_ignores_bits_that_are_not_stars() -> void:
	assert_eq(MissionScore.merge(0, 255), 7)
	assert_eq(MissionScore.merge(8, 16), 0)
	assert_eq(MissionScore.merge(-1, 0), 7)


func test_a_random_replay_history_never_loses_stars() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var best: int = 0
	var stars_so_far: int = 0
	for _i: int in 500:
		best = MissionScore.merge(best, rng.randi_range(0, 7))
		var now: int = MissionScore.star_count(best)
		assert_gte(now, stars_so_far)
		stars_so_far = now
	assert_eq(stars_so_far, 3)
