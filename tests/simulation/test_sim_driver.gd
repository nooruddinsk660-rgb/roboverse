extends GutTest
## SimDriver: frame-to-tick adaptation, speed, pause and lifecycle behaviour.
## The clock is driven by step_ticks(), so these tests never depend on real time.

const H = preload("res://tests/support/sim_test_helpers.gd")
const P = preload("res://tests/support/program_text.gd")

const STRIP: Array[String] = ["S....G"]


## A driver loaded with `program_text` on `rows`, facing east.
func _driver(program_text: String, rows: Array = STRIP) -> SimDriver:
	var driver := SimDriver.new()
	add_child_autofree(driver)
	var loaded: bool = driver.load_run(H.grid_from(rows), Heading.EAST, P.program(program_text), P.rules())
	assert_true(loaded, "fixture program '%s' loads" % program_text)
	return driver


func _run_to_end(driver: SimDriver, ticks_per_call: int) -> int:
	var calls: int = 0
	while driver.is_running() and calls < 100000:
		driver.step_ticks(ticks_per_call)
		calls += 1
	return calls


func test_start_requires_a_loaded_program() -> void:
	var driver := SimDriver.new()
	add_child_autofree(driver)
	assert_false(driver.start())
	assert_false(driver.is_running())


func test_an_invalid_program_is_refused_and_never_starts() -> void:
	var driver := SimDriver.new()
	add_child_autofree(driver)
	var bad: Program = P.program("1[F]")  # repeat count 1 is below the minimum of 2
	assert_false(driver.load_run(H.grid_from(STRIP), Heading.EAST, bad, P.rules()))
	assert_false(driver.start())
	assert_eq(driver.get_kernel().get_record_count(), 0)


func test_runs_a_program_to_success() -> void:
	var driver: SimDriver = _driver("FFFFF")
	watch_signals(driver)
	assert_true(driver.start())
	assert_true(driver.is_running())
	_run_to_end(driver, 1)
	assert_false(driver.is_running())
	assert_eq(driver.get_kernel().get_outcome(), SimOutcome.Result.SUCCESS)
	assert_eq(driver.get_kernel().get_grid_position(), Vector2i(5, 0))
	assert_eq(driver.get_kernel().get_tick_count(), 150)
	assert_signal_emit_count(driver, "run_finished", 1)
	assert_signal_emitted_with_parameters(driver, "run_finished", [SimOutcome.Result.SUCCESS])


func test_bump_finishes_the_run_with_the_bump_outcome() -> void:
	var driver: SimDriver = _driver("FF", ["S#G"])
	watch_signals(driver)
	driver.start()
	_run_to_end(driver, 1)
	assert_eq(driver.get_kernel().get_outcome(), SimOutcome.Result.BUMP)
	assert_eq(driver.get_kernel().get_failing_block_id(), "b1", "the first block asked Pip to walk into the wall")
	assert_signal_emit_count(driver, "run_finished", 1)


func test_double_speed_gives_identical_results_in_half_the_frames() -> void:
	var rows: Array = ["S.....", ".....G"]
	var slow: SimDriver = _driver("FFRFLFFF", rows)
	slow.start()
	var slow_frames: int = _run_to_end(slow, SimDriver.SPEED_1X)

	var fast: SimDriver = _driver("FFRFLFFF", rows)
	fast.set_speed(SimDriver.SPEED_2X)
	fast.start()
	var fast_frames: int = _run_to_end(fast, SimDriver.SPEED_2X)

	assert_eq(H.all_record_dicts(fast.get_kernel()), H.all_record_dicts(slow.get_kernel()))
	assert_eq(fast.get_kernel().get_tick_count(), slow.get_kernel().get_tick_count())
	assert_eq(fast.get_kernel().get_outcome(), slow.get_kernel().get_outcome())
	assert_lt(fast_frames, slow_frames, "2x needs fewer frames")
	assert_almost_eq(float(slow_frames) / float(fast_frames), 2.0, 0.1)


func test_physics_process_advances_by_the_speed_multiplier() -> void:
	var driver: SimDriver = _driver("F")
	driver.start()
	driver._physics_process(1.0 / 60.0)
	assert_eq(driver.get_kernel().get_tick_count(), 1, "1x: one tick per frame")
	driver.set_speed(SimDriver.SPEED_2X)
	driver._physics_process(1.0 / 60.0)
	assert_eq(driver.get_kernel().get_tick_count(), 3, "2x: two more ticks")


func test_the_frame_delta_is_ignored() -> void:
	# A slow frame must not change how many ticks run: logic is tick-based, not time-based.
	var driver: SimDriver = _driver("F")
	driver.start()
	driver._physics_process(5.0)
	assert_eq(driver.get_kernel().get_tick_count(), 1)


func test_set_speed_rejects_other_values() -> void:
	var driver: SimDriver = _driver("F")
	assert_true(driver.set_speed(SimDriver.SPEED_2X))
	assert_false(driver.set_speed(3))
	assert_false(driver.set_speed(0))
	assert_false(driver.set_speed(-1))
	assert_eq(driver.get_speed(), SimDriver.SPEED_2X, "rejected values change nothing")


func test_pause_freezes_and_resume_continues_exactly() -> void:
	var driver: SimDriver = _driver("FF")
	driver.start()
	driver.step_ticks(20)
	assert_true(driver.pause())
	assert_true(driver.is_paused())
	driver.step_ticks(500)
	assert_eq(driver.get_kernel().get_tick_count(), 20, "paused: no ticks")
	assert_true(driver.resume())
	_run_to_end(driver, 1)
	assert_eq(driver.get_kernel().get_tick_count(), 60)
	assert_eq(driver.get_kernel().get_grid_position(), Vector2i(2, 0))


func test_pause_and_resume_do_nothing_when_no_run_is_active() -> void:
	var driver: SimDriver = _driver("F")
	assert_false(driver.pause())
	assert_false(driver.resume())


func test_backgrounding_pauses_and_never_auto_resumes() -> void:
	var driver: SimDriver = _driver("FFFF")
	driver.start()
	driver.step_ticks(40)
	driver._notification(NOTIFICATION_APPLICATION_PAUSED)
	assert_true(driver.is_paused(), "pauses when the app is backgrounded")
	var ticks_at_pause: int = driver.get_kernel().get_tick_count()
	driver._notification(NOTIFICATION_APPLICATION_RESUMED)
	driver._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	driver.step_ticks(100)
	assert_true(driver.is_paused(), "returning to the app does not restart the robot")
	assert_eq(driver.get_kernel().get_tick_count(), ticks_at_pause)


func test_focus_loss_pauses_too() -> void:
	var driver: SimDriver = _driver("FF")
	driver.start()
	driver.step_ticks(5)
	driver._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_true(driver.is_paused())


func test_backgrounding_an_idle_driver_is_harmless() -> void:
	var driver: SimDriver = _driver("F")
	driver._notification(NOTIFICATION_APPLICATION_PAUSED)
	assert_false(driver.is_paused())
	assert_false(driver.is_running())


func test_reset_returns_pip_to_start_and_stops() -> void:
	var driver: SimDriver = _driver("FFF")
	driver.start()
	driver.step_ticks(70)
	driver.reset()
	assert_false(driver.is_running())
	assert_eq(driver.get_kernel().get_grid_position(), Vector2i(0, 0))
	assert_eq(driver.get_kernel().get_tick_count(), 0)
	driver.step_ticks(100)
	assert_eq(driver.get_kernel().get_tick_count(), 0, "a reset driver stays still")


func test_restart_after_a_finished_run_starts_clean() -> void:
	var driver: SimDriver = _driver("FFFFF")
	driver.start()
	_run_to_end(driver, 1)
	driver.start()
	assert_eq(driver.get_kernel().get_grid_position(), Vector2i(0, 0))
	assert_eq(driver.get_kernel().get_outcome(), SimOutcome.Result.NONE)
	_run_to_end(driver, 1)
	assert_eq(driver.get_kernel().get_outcome(), SimOutcome.Result.SUCCESS)


func test_step_runs_one_command_then_pauses() -> void:
	var driver: SimDriver = _driver("FFF")
	assert_true(driver.step())
	driver.step_ticks(200)  # far more than one command needs; the step must stop itself
	assert_true(driver.is_paused())
	assert_eq(driver.get_kernel().get_grid_position(), Vector2i(1, 0), "exactly one tile")
	assert_eq(driver.get_kernel().get_tick_count(), 30)


func test_repeat_runs_through_the_driver() -> void:
	var driver: SimDriver = _driver("3[F]", ["S...G"])
	driver.start()
	_run_to_end(driver, 1)
	assert_eq(driver.get_kernel().get_grid_position(), Vector2i(3, 0))
	assert_eq(driver.get_kernel().get_outcome(), SimOutcome.Result.NOT_AT_GOAL)
	assert_eq(driver.get_kernel().get_tick_count(), 90)
