extends GutTest
## HintTracker: the per-mission hint ladder and the gentle pulse.

const MF = preload("res://tests/support/mission_fixtures.gd")

var _m2: MissionDefinition = null
var _m4: MissionDefinition = null
var _tracker: HintTracker = null


func before_all() -> void:
	_m2 = MF.mission(MF.real_mission_dict("w1_m2_turn_at_the_sign"))
	_m4 = MF.mission(MF.real_mission_dict("w1_m4_repeat_the_steps"))


func before_each() -> void:
	_tracker = HintTracker.new()


func _fail_once() -> void:
	var program: Program = MF.program_for(_m2, "FF")  # bumps
	_tracker.record_run(MissionPlay.evaluate(_m2, program), program)


func _win_once() -> void:
	_tracker.record_run(MissionPlay.evaluate(_m2, _m2.reference), _m2.reference)


func _ask() -> Hint:
	return _tracker.request_hint(_m2, MF.program_for(_m2, "FF"))


func test_a_new_tracker_has_nothing_to_show() -> void:
	assert_eq(_tracker.get_level(), 0)
	assert_eq(_tracker.get_failed_runs_since_hint(), 0)
	assert_eq(_tracker.get_total_requests(), 0)
	assert_false(_tracker.should_pulse())
	assert_null(_tracker.get_last_attempt())
	assert_null(_tracker.get_last_program())


func test_the_pulse_starts_at_exactly_three_failed_runs() -> void:
	_fail_once()
	_fail_once()
	assert_false(_tracker.should_pulse(), "two is not enough")
	_fail_once()
	assert_true(_tracker.should_pulse(), "three is")
	assert_eq(HintTracker.PULSE_AFTER_FAILED_RUNS, 3)


func test_asking_for_a_hint_stops_the_pulse() -> void:
	for _i: int in 3:
		_fail_once()
	assert_true(_tracker.should_pulse())
	_ask()
	assert_false(_tracker.should_pulse())
	assert_eq(_tracker.get_failed_runs_since_hint(), 0)


func test_three_more_failed_runs_start_the_pulse_again() -> void:
	for _i: int in 3:
		_fail_once()
	_ask()
	_fail_once()
	_fail_once()
	assert_false(_tracker.should_pulse(), "two more is not enough")
	_fail_once()
	assert_true(_tracker.should_pulse())


func test_a_successful_run_clears_the_pulse() -> void:
	for _i: int in 3:
		_fail_once()
	_win_once()
	assert_false(_tracker.should_pulse())
	assert_eq(_tracker.get_failed_runs_since_hint(), 0)


func test_a_refused_program_is_not_a_failed_run() -> void:
	var program: Program = Program.new()
	program.mission_id = _m2.id
	for _i: int in 5:
		_tracker.record_run(MissionPlay.evaluate(_m2, program), program)
	assert_eq(_tracker.get_failed_runs_since_hint(), 0)
	assert_false(_tracker.should_pulse())
	assert_null(_tracker.get_last_attempt(), "a program that never ran is not remembered")


func test_a_run_without_a_verdict_is_ignored() -> void:
	var program: Program = MF.program_for(_m2, "FF")
	_tracker.record_run(MissionScore.new(), program)  # outcome NONE
	assert_eq(_tracker.get_failed_runs_since_hint(), 0)
	assert_null(_tracker.get_last_attempt())


func test_missing_arguments_are_ignored() -> void:
	_tracker.record_run(null, MF.program_for(_m2, "FF"))
	_tracker.record_run(MissionPlay.evaluate(_m2, _m2.reference), null)
	assert_eq(_tracker.get_failed_runs_since_hint(), 0)
	assert_null(_tracker.get_last_attempt())


func test_each_request_is_one_level_stronger_up_to_two() -> void:
	_fail_once()
	assert_eq(_ask().level, 1)
	assert_eq(_ask().level, 2)
	assert_eq(_ask().level, 2, "the ladder stops at the top")
	assert_eq(_tracker.get_level(), 2)
	assert_eq(HintTracker.MAX_LEVEL, 2)


func test_requests_are_counted() -> void:
	_fail_once()
	_ask()
	_ask()
	_ask()
	assert_eq(_tracker.get_total_requests(), 3)


func test_a_new_run_restarts_the_ladder_at_the_nudge() -> void:
	_fail_once()
	_ask()
	assert_eq(_ask().level, 2)
	_fail_once()
	assert_eq(_tracker.get_level(), 0, "a new run is new information")
	assert_eq(_ask().level, 1)


func test_the_hint_describes_the_last_run() -> void:
	_fail_once()
	var hint: Hint = _ask()
	assert_eq(hint.situation, Hint.Situation.BUMPED)


func test_a_request_before_any_run_asks_the_child_to_run() -> void:
	var hint: Hint = _tracker.request_hint(_m2, MF.program_for(_m2, "FF"))
	assert_eq(hint.situation, Hint.Situation.NOT_RUN_YET)


func test_the_recorded_program_is_a_copy() -> void:
	var program: Program = MF.program_for(_m2, "FF")
	_tracker.record_run(MissionPlay.evaluate(_m2, program), program)
	program.blocks.clear()  # the child keeps editing
	assert_eq(_tracker.get_last_program().blocks.size(), 2)
	var copy: Program = _tracker.get_last_program()
	copy.blocks.clear()
	assert_eq(_tracker.get_last_program().blocks.size(), 2, "the copy handed out is independent too")


func test_editing_after_a_run_makes_the_hint_ask_for_a_run() -> void:
	_fail_once()
	var hint: Hint = _tracker.request_hint(_m2, MF.program_for(_m2, "FFF"))
	assert_eq(hint.situation, Hint.Situation.NOT_RUN_YET)


func test_nothing_is_ever_shown_automatically() -> void:
	for _i: int in 10:
		_fail_once()
	assert_eq(_tracker.get_total_requests(), 0, "only the child's own taps count as hint requests")
	assert_eq(_tracker.get_level(), 0)
	assert_true(_tracker.should_pulse(), "the pulse flag is the only automatic output")


func test_signals_fire_on_every_change() -> void:
	watch_signals(_tracker)
	_fail_once()
	assert_signal_emit_count(_tracker, "changed", 1)
	_ask()
	assert_signal_emit_count(_tracker, "changed", 2)
	_tracker.reset()
	assert_signal_emit_count(_tracker, "changed", 3)


func test_ignored_runs_do_not_fire_the_signal() -> void:
	watch_signals(_tracker)
	_tracker.record_run(MissionScore.new(), MF.program_for(_m2, "FF"))
	_tracker.record_run(null, null)
	assert_signal_not_emitted(_tracker, "changed")


func test_reset_forgets_everything() -> void:
	for _i: int in 4:
		_fail_once()
	_ask()
	_tracker.reset()
	assert_eq(_tracker.get_level(), 0)
	assert_eq(_tracker.get_failed_runs_since_hint(), 0)
	assert_eq(_tracker.get_total_requests(), 0)
	assert_null(_tracker.get_last_attempt())
	assert_null(_tracker.get_last_program())


func test_hints_never_cost_stars() -> void:
	# A child who asked for every hint, many times, still earns all three stars.
	for _i: int in 6:
		_fail_once()
		_ask()
		_ask()
	var winning: MissionScore = MissionPlay.evaluate(_m4, _m4.reference)
	assert_eq(winning.stars(), 3)
	_tracker.record_run(winning, _m4.reference)
	assert_eq(winning.stars(), 3, "recording a run never changes its score")
	assert_eq(MissionScore.merge(0, winning.earned_mask()), MissionScore.ALL_STARS)
