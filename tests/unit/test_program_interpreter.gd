extends GutTest
## ProgramInterpreter: dispatch order, Repeat expansion, typed events, pause,
## reset, failure handling and the command cap. The interpreter is driven by
## hand here (step / notify), with no kernel involved.

const P = preload("res://tests/support/program_text.gd")


## Connects every signal to a shared log. The lambdas capture only the log
## array (never the interpreter), so they create no reference cycle.
func _record(interp: ProgramInterpreter) -> Array:
	var log: Array = []
	interp.block_started.connect(func(id: String, parent: String) -> void: log.append(["started", id, parent]))
	interp.block_completed.connect(func(id: String, parent: String) -> void: log.append(["completed", id, parent]))
	interp.command_requested.connect(func(type: int, id: String, parent: String) -> void: log.append(["command", SimCommand.id_of(type), id, parent]))
	interp.simulation_failed.connect(func(outcome: int, id: String) -> void: log.append(["failed", SimOutcome.id_of(outcome), id]))
	interp.program_finished.connect(func() -> void: log.append(["finished"]))
	interp.program_invalid.connect(func(report: ValidationReport) -> void: log.append(["invalid", report.codes()]))
	return log


func _loaded(text: String, rules: ProgramRules = null) -> ProgramInterpreter:
	var interp := ProgramInterpreter.new()
	var program: Program = P.program(text)
	assert_true(interp.load_program(program, rules if rules != null else P.rules()), "'%s' loads" % text)
	return interp


## Steps and completes every command. Returns the requests in dispatch order.
func _run_all(interp: ProgramInterpreter, limit: int = 2000) -> Array[PrimitiveRequest]:
	var out: Array[PrimitiveRequest] = []
	interp.start()
	for _i: int in limit:
		var request: PrimitiveRequest = interp.step()
		if request == null:
			break
		out.append(request)
		interp.notify_command_completed()
	return out


# ------------------------------------------------------------------- loading --

func test_a_valid_program_becomes_ready() -> void:
	var interp := ProgramInterpreter.new()
	assert_eq(interp.get_state(), ProgramInterpreter.State.UNLOADED)
	assert_true(interp.load_program(P.program("FR"), P.rules()))
	assert_eq(interp.get_state(), ProgramInterpreter.State.READY)
	assert_true(interp.get_report().is_valid())


func test_an_invalid_program_is_rejected_and_announced() -> void:
	var interp := ProgramInterpreter.new()
	var log: Array = _record(interp)
	var bad: Program = P.program("1[F]")  # repeat count below the minimum
	assert_false(interp.load_program(bad, P.rules()))
	assert_eq(interp.get_state(), ProgramInterpreter.State.INVALID)
	assert_eq(log, [["invalid", [ProgramIssue.Code.REPEAT_COUNT_OUT_OF_RANGE] as Array[int]]])
	assert_true(interp.get_report().has_code(ProgramIssue.Code.REPEAT_COUNT_OUT_OF_RANGE))
	assert_false(interp.start())
	assert_null(interp.step())
	assert_true(interp.is_over())


func test_loading_validates_against_the_mission_rules_every_time() -> void:
	var interp := ProgramInterpreter.new()
	var only_forward: ProgramRules = P.rules(["forward"] as Array[String])
	assert_false(interp.load_program(P.program("FR"), only_forward))
	assert_true(interp.get_report().has_code(ProgramIssue.Code.BLOCK_NOT_ALLOWED))
	assert_true(interp.load_program(P.program("FF"), only_forward), "a valid program loads after a rejected one")
	assert_eq(interp.get_state(), ProgramInterpreter.State.READY)
	assert_true(interp.get_report().is_valid(), "the stale report is replaced")


func test_null_program_or_rules_are_rejected() -> void:
	var interp := ProgramInterpreter.new()
	assert_false(interp.load_program(null, P.rules()))
	assert_true(interp.get_report().has_code(ProgramIssue.Code.NO_PROGRAM))
	assert_false(interp.load_program(P.program("F"), null))
	assert_true(interp.get_report().has_code(ProgramIssue.Code.NO_RULES))


func test_an_empty_program_is_rejected() -> void:
	var interp := ProgramInterpreter.new()
	var empty := Program.new()
	empty.mission_id = P.MISSION
	assert_false(interp.load_program(empty, P.rules()))
	assert_true(interp.get_report().has_code(ProgramIssue.Code.EMPTY_PROGRAM))


func test_validate_program_matches_the_validator() -> void:
	var interp := ProgramInterpreter.new()
	var report: ValidationReport = interp.validate_program(P.program("1[F]"), P.rules())
	assert_eq(report.codes(), [ProgramIssue.Code.REPEAT_COUNT_OUT_OF_RANGE] as Array[int])
	assert_eq(interp.get_state(), ProgramInterpreter.State.UNLOADED, "validating alone loads nothing")


func test_the_loaded_program_is_a_private_copy() -> void:
	var program: Program = P.program("FF")
	var interp := ProgramInterpreter.new()
	interp.load_program(program, P.rules())
	# Edit the caller's program after loading: the run must not notice.
	program.blocks[0].type = "turn_left"
	program.blocks.append(BlockNode.primitive("sneaky", "forward"))
	var requests: Array[PrimitiveRequest] = _run_all(interp)
	assert_eq(requests.size(), 2)
	assert_eq(requests[0].command_type, SimCommand.Type.FORWARD)
	assert_eq(requests[1].command_type, SimCommand.Type.FORWARD)


func test_loading_a_new_program_clears_the_previous_run() -> void:
	var interp: ProgramInterpreter = _loaded("FRFL")
	interp.start()
	interp.step()
	assert_eq(interp.get_state(), ProgramInterpreter.State.AWAITING_COMPLETION)
	assert_true(interp.load_program(P.program("L"), P.rules()))
	assert_eq(interp.get_state(), ProgramInterpreter.State.READY)
	assert_eq(interp.get_dispatched_count(), 0)
	assert_eq(interp.get_current_block_id(), "")
	assert_false(interp.is_paused())


# ----------------------------------------------------------- dispatch and events --

func test_a_simple_sequence_produces_the_exact_event_log() -> void:
	var interp: ProgramInterpreter = _loaded("FR")
	var log: Array = _record(interp)
	_run_all(interp)
	assert_eq(log, [
		["started", "b1", ""], ["command", "forward", "b1", ""], ["completed", "b1", ""],
		["started", "b2", ""], ["command", "turn_right", "b2", ""], ["completed", "b2", ""],
		["finished"],
	])


func test_repeat_expansion_produces_the_exact_event_log() -> void:
	# b1 = repeat 2, b2 = forward, b3 = turn_right
	var interp: ProgramInterpreter = _loaded("2[FR]")
	var log: Array = _record(interp)
	var requests: Array[PrimitiveRequest] = _run_all(interp)
	assert_eq(requests.size(), 4)
	assert_eq(log, [
		["started", "b1", ""],
		["started", "b2", "b1"], ["command", "forward", "b2", "b1"], ["completed", "b2", "b1"],
		["started", "b3", "b1"], ["command", "turn_right", "b3", "b1"], ["completed", "b3", "b1"],
		["started", "b2", "b1"], ["command", "forward", "b2", "b1"], ["completed", "b2", "b1"],
		["started", "b3", "b1"], ["command", "turn_right", "b3", "b1"], ["completed", "b3", "b1"],
		["completed", "b1", ""],
		["finished"],
	])


func test_requests_carry_command_block_parent_and_sequence() -> void:
	var interp: ProgramInterpreter = _loaded("L2[FR]")
	var requests: Array[PrimitiveRequest] = _run_all(interp)
	var summary: Array = []
	for r: PrimitiveRequest in requests:
		summary.append([r.command_type, r.block_id, r.parent_block_id, r.sequence_index])
	assert_eq(summary, [
		[SimCommand.Type.TURN_LEFT, "b1", "", 0],
		[SimCommand.Type.FORWARD, "b3", "b2", 1],
		[SimCommand.Type.TURN_RIGHT, "b4", "b2", 2],
		[SimCommand.Type.FORWARD, "b3", "b2", 3],
		[SimCommand.Type.TURN_RIGHT, "b4", "b2", 4],
	])


func test_exactly_one_primitive_is_dispatched_per_step() -> void:
	var interp: ProgramInterpreter = _loaded("FFF")
	interp.start()
	assert_not_null(interp.step())
	assert_eq(interp.get_dispatched_count(), 1)
	assert_null(interp.step(), "the first command must complete before the next is dispatched")
	assert_null(interp.step())
	assert_eq(interp.get_dispatched_count(), 1)
	interp.notify_command_completed()
	assert_not_null(interp.step())
	assert_eq(interp.get_dispatched_count(), 2)


func test_a_repeat_never_becomes_a_primitive() -> void:
	var interp: ProgramInterpreter = _loaded("9[F]")
	for request: PrimitiveRequest in _run_all(interp):
		assert_eq(request.command_type, SimCommand.Type.FORWARD)
	assert_eq(interp.get_dispatched_count(), 9)


func test_event_counts_balance_over_a_successful_run() -> void:
	var interp: ProgramInterpreter = _loaded("F4[FRFL]3[R]")
	var log: Array = _record(interp)
	_run_all(interp)
	var counts: Dictionary = {}
	for entry: Array in log:
		counts[entry[0]] = int(counts.get(entry[0], 0)) + 1
	# Primitives: 1 + 16 + 3 = 20. Repeat containers: 2.
	assert_eq(counts["command"], 20)
	assert_eq(counts["started"], 22)
	assert_eq(counts["completed"], 22)
	assert_eq(counts["finished"], 1)
	assert_false(counts.has("failed"))


func test_finished_is_emitted_once_right_after_the_last_completion() -> void:
	var interp: ProgramInterpreter = _loaded("FF")
	var log: Array = _record(interp)
	interp.start()
	interp.step()
	interp.notify_command_completed()
	assert_false(interp.is_finished())
	interp.step()
	assert_false(interp.is_finished(), "not finished while the last command is in flight")
	interp.notify_command_completed()
	assert_true(interp.is_finished(), "finished the moment the last command completes, not on the next step")
	assert_eq(log.back(), ["finished"])
	assert_null(interp.step())
	assert_null(interp.step())
	assert_eq(log.count(["finished"]), 1)


func test_a_repeat_with_an_empty_body_completes_without_commands() -> void:
	var interp: ProgramInterpreter = _loaded("3[]F")  # b1 = empty repeat, b2 = forward
	var log: Array = _record(interp)
	var requests: Array[PrimitiveRequest] = _run_all(interp)
	assert_eq(requests.size(), 1)
	assert_eq(log, [
		["started", "b1", ""], ["completed", "b1", ""],
		["started", "b2", ""], ["command", "forward", "b2", ""], ["completed", "b2", ""],
		["finished"],
	])


func test_a_program_of_only_an_empty_repeat_finishes_with_no_commands() -> void:
	var interp: ProgramInterpreter = _loaded("3[]")
	var log: Array = _record(interp)
	interp.start()
	assert_null(interp.step())
	assert_true(interp.is_finished())
	assert_eq(interp.get_dispatched_count(), 0)
	assert_eq(log, [["started", "b1", ""], ["completed", "b1", ""], ["finished"]])


func test_two_repeats_in_a_row_each_get_their_own_events() -> void:
	var interp: ProgramInterpreter = _loaded("2[F]2[R]")  # b1 rep, b2 F, b3 rep, b4 R
	var log: Array = _record(interp)
	_run_all(interp)
	var completed_containers: Array = []
	for entry: Array in log:
		if entry[0] == "completed" and (entry[1] == "b1" or entry[1] == "b3"):
			completed_containers.append(entry[1])
	assert_eq(completed_containers, ["b1", "b3"])


# --------------------------------------------------------------- loop counters --

func test_loop_counters_track_the_active_repeat() -> void:
	var interp: ProgramInterpreter = _loaded("F3[RL]")  # b1 F, b2 repeat 3, b3 R, b4 L
	interp.start()
	assert_eq(interp.get_active_repeat_id(), "")
	assert_eq(interp.get_active_repeat_iteration(), 0)
	assert_eq(interp.get_active_repeat_total(), 0)

	interp.step()  # b1, top level
	assert_eq(interp.get_active_repeat_id(), "")
	interp.notify_command_completed()

	var seen: Array = []
	while true:
		var request: PrimitiveRequest = interp.step()
		if request == null:
			break
		seen.append([request.block_id, interp.get_active_repeat_id(), interp.get_active_repeat_iteration(), interp.get_active_repeat_total()])
		interp.notify_command_completed()
	assert_eq(seen, [
		["b3", "b2", 1, 3], ["b4", "b2", 1, 3],
		["b3", "b2", 2, 3], ["b4", "b2", 2, 3],
		["b3", "b2", 3, 3], ["b4", "b2", 3, 3],
	])
	assert_eq(interp.get_active_repeat_id(), "", "no active repeat once everything is done")
	assert_eq(interp.get_active_repeat_iteration(), 0)


func test_current_block_queries_follow_the_command_in_flight() -> void:
	var interp: ProgramInterpreter = _loaded("F2[R]")  # b1 F, b2 repeat, b3 R
	assert_eq(interp.get_current_block_id(), "")
	interp.start()
	interp.step()
	assert_eq(interp.get_current_block_id(), "b1")
	assert_eq(interp.get_current_parent_id(), "")
	interp.notify_command_completed()
	assert_eq(interp.get_current_block_id(), "", "nothing in flight between commands")
	interp.step()
	assert_eq(interp.get_current_block_id(), "b3")
	assert_eq(interp.get_current_parent_id(), "b2")


# ------------------------------------------------------------------ run control --

func test_start_is_only_valid_from_ready() -> void:
	var interp := ProgramInterpreter.new()
	assert_false(interp.start(), "nothing loaded")
	interp.load_program(P.program("F"), P.rules())
	assert_true(interp.start())
	assert_false(interp.start(), "already running")
	assert_eq(interp.get_state(), ProgramInterpreter.State.RUNNING)


func test_step_does_nothing_before_start() -> void:
	var interp: ProgramInterpreter = _loaded("F")
	assert_null(interp.step())
	assert_eq(interp.get_dispatched_count(), 0)
	assert_null(ProgramInterpreter.new().step())


func test_pause_blocks_dispatch_and_resume_restores_it() -> void:
	var interp: ProgramInterpreter = _loaded("FF")
	interp.start()
	assert_true(interp.pause())
	assert_true(interp.is_paused())
	assert_null(interp.step(), "no dispatch while paused")
	assert_eq(interp.get_dispatched_count(), 0)
	assert_true(interp.resume())
	assert_not_null(interp.step())


func test_pause_while_a_command_is_in_flight() -> void:
	var interp: ProgramInterpreter = _loaded("FF")
	interp.start()
	interp.step()
	assert_true(interp.pause())
	assert_true(interp.notify_command_completed(), "the in-flight command can still finish while paused")
	assert_null(interp.step(), "but the next one waits for resume")
	interp.resume()
	assert_not_null(interp.step())


func test_pause_and_resume_misuse() -> void:
	var interp: ProgramInterpreter = _loaded("F")
	assert_false(interp.pause(), "not started")
	assert_false(interp.resume(), "not paused")
	interp.start()
	assert_true(interp.pause())
	assert_false(interp.pause(), "already paused")
	assert_true(interp.resume())
	assert_false(interp.resume())
	_run_all(interp)  # restarts nothing; the program is over
	assert_false(interp.pause(), "a finished run cannot be paused")


func test_reset_replays_the_identical_event_log() -> void:
	var interp: ProgramInterpreter = _loaded("2[FR]L")
	var log: Array = _record(interp)
	_run_all(interp)
	var first_run: Array = log.duplicate()
	log.clear()
	interp.reset()
	assert_eq(interp.get_state(), ProgramInterpreter.State.READY)
	_run_all(interp)
	assert_eq(log, first_run)


func test_reset_from_the_middle_of_a_run_clears_everything() -> void:
	var interp: ProgramInterpreter = _loaded("3[FR]")
	interp.start()
	interp.step()
	interp.notify_command_completed()
	interp.step()
	interp.pause()
	interp.reset()
	assert_eq(interp.get_state(), ProgramInterpreter.State.READY)
	assert_eq(interp.get_dispatched_count(), 0)
	assert_eq(interp.get_completed_count(), 0)
	assert_eq(interp.get_current_block_id(), "")
	assert_eq(interp.get_active_repeat_id(), "")
	assert_false(interp.is_paused())
	assert_null(interp.step(), "READY until started again")


func test_reset_without_a_program_is_a_no_op() -> void:
	var interp := ProgramInterpreter.new()
	interp.reset()
	assert_eq(interp.get_state(), ProgramInterpreter.State.UNLOADED)
	interp.load_program(P.program("1[F]"), P.rules())  # rejected
	interp.reset()
	assert_eq(interp.get_state(), ProgramInterpreter.State.INVALID, "an invalid program stays invalid")


# -------------------------------------------------------------------- results --

func test_notify_without_a_command_in_flight_does_nothing() -> void:
	var interp: ProgramInterpreter = _loaded("F")
	var log: Array = _record(interp)
	assert_false(interp.notify_command_completed(), "not started")
	interp.start()
	assert_false(interp.notify_command_completed(), "nothing dispatched yet")
	assert_eq(log, [])
	interp.step()
	assert_true(interp.notify_command_completed())
	assert_false(interp.notify_command_completed(), "already completed")
	assert_eq(interp.get_completed_count(), 1)


func test_a_failure_stops_the_run_and_names_the_block() -> void:
	var interp: ProgramInterpreter = _loaded("FFF")
	var log: Array = _record(interp)
	interp.start()
	interp.step()
	interp.notify_command_completed()
	interp.step()  # b2 is in flight
	assert_true(interp.report_failure(SimOutcome.Result.BUMP, "b2"))
	assert_eq(interp.get_state(), ProgramInterpreter.State.FAILED)
	assert_true(interp.has_failed())
	assert_true(interp.is_over())
	assert_false(interp.is_finished())
	assert_eq(interp.get_failure_outcome(), SimOutcome.Result.BUMP)
	assert_eq(interp.get_failing_block_id(), "b2")
	assert_eq(interp.get_current_block_id(), "", "nothing is in flight after a failure")
	assert_null(interp.step(), "no more commands after a failure")
	assert_eq(log.back(), ["failed", "bump", "b2"])
	assert_false(log.has(["completed", "b2", ""]), "the failing block never completes")
	assert_false(log.has(["finished"]), "a failed run is not a finished program")


func test_only_failure_verdicts_are_accepted() -> void:
	for verdict: int in [SimOutcome.Result.NONE, SimOutcome.Result.SUCCESS, SimOutcome.Result.NOT_AT_GOAL, 99, -1]:
		var interp: ProgramInterpreter = _loaded("F")
		interp.start()
		interp.step()
		assert_false(interp.report_failure(verdict, "b1"), "verdict %d" % verdict)
		assert_eq(interp.get_state(), ProgramInterpreter.State.AWAITING_COMPLETION, "state unchanged by verdict %d" % verdict)
	for verdict: int in [SimOutcome.Result.BUMP, SimOutcome.Result.CAP_EXCEEDED, SimOutcome.Result.INVALID_PROGRAM]:
		var interp: ProgramInterpreter = _loaded("F")
		interp.start()
		interp.step()
		assert_true(interp.report_failure(verdict, "b1"), "verdict %d" % verdict)


func test_report_failure_without_a_command_in_flight_does_nothing() -> void:
	var interp: ProgramInterpreter = _loaded("F")
	var log: Array = _record(interp)
	assert_false(interp.report_failure(SimOutcome.Result.BUMP, "b1"))
	interp.start()
	assert_false(interp.report_failure(SimOutcome.Result.BUMP, "b1"))
	assert_eq(log, [])
	assert_eq(interp.get_state(), ProgramInterpreter.State.RUNNING)


func test_a_failed_run_can_be_reset_and_run_again() -> void:
	var interp: ProgramInterpreter = _loaded("FF")
	interp.start()
	interp.step()
	interp.report_failure(SimOutcome.Result.BUMP, "b1")
	interp.reset()
	assert_eq(interp.get_failure_outcome(), SimOutcome.Result.NONE)
	assert_eq(interp.get_failing_block_id(), "")
	assert_eq(_run_all(interp).size(), 2)
	assert_true(interp.is_finished())


# ------------------------------------------------------------------ command cap --

func test_the_command_cap_stops_the_run_at_exactly_500() -> void:
	# 8 repeats of 9 x 7 turns = 504 primitives in exactly 64 blocks.
	var rules: ProgramRules = P.rules(P.ALL_BLOCKS, 64)
	var interp: ProgramInterpreter = _loaded("9[RRRRRRR]".repeat(8), rules)
	var log: Array = _record(interp)
	var requests: Array[PrimitiveRequest] = _run_all(interp)
	assert_eq(requests.size(), SimConst.MAX_PRIMITIVE_COMMANDS)
	assert_eq(interp.get_dispatched_count(), 500)
	assert_eq(interp.get_state(), ProgramInterpreter.State.FAILED)
	assert_eq(interp.get_failure_outcome(), SimOutcome.Result.CAP_EXCEEDED)
	assert_false(interp.is_finished())
	var failures: Array = []
	for entry: Array in log:
		if entry[0] == "failed":
			failures.append(entry)
	assert_eq(failures.size(), 1, "reported once")
	assert_eq(failures[0][1], "cap_exceeded")
	assert_eq(interp.get_failing_block_id(), failures[0][2], "names the block that would have been command 501")
	assert_false(log.has(["finished"]))


func test_a_program_just_under_the_cap_completes() -> void:
	# 7 repeats of 9 x 7 = 441, plus one 9 x 6 = 54, plus one more block = 496 primitives in 64 blocks.
	var text: String = "9[RRRRRRR]".repeat(7) + "9[RRRRRR]" + "R"
	var interp: ProgramInterpreter = _loaded(text, P.rules(P.ALL_BLOCKS, 64))
	var requests: Array[PrimitiveRequest] = _run_all(interp)
	assert_eq(requests.size(), 496)
	assert_true(interp.is_finished())
	assert_false(interp.has_failed())


# ------------------------------------------------------------------ determinism --

func test_two_interpreters_produce_identical_logs() -> void:
	var a: ProgramInterpreter = _loaded("F2[RFL]3[F]")
	var b: ProgramInterpreter = _loaded("F2[RFL]3[F]")
	var log_a: Array = _record(a)
	var log_b: Array = _record(b)
	_run_all(a)
	_run_all(b)
	assert_eq(log_a, log_b)
	assert_gt(log_a.size(), 10)


func test_block_ids_are_stable_across_reordering() -> void:
	# The same blocks in a different order keep their ids, and ids (not positions) appear in events.
	var program: Program = P.program("FRL")
	program.blocks.reverse()  # now L, R, F with ids b3, b2, b1
	var interp := ProgramInterpreter.new()
	interp.load_program(program, P.rules())
	var requests: Array[PrimitiveRequest] = _run_all(interp)
	var ids: Array = []
	for r: PrimitiveRequest in requests:
		ids.append(r.block_id)
	assert_eq(ids, ["b3", "b2", "b1"])
