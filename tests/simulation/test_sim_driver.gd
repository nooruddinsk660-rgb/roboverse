extends GutTest
## SimDriver: frame-to-tick adaptation, speed, pause and lifecycle behaviour.
## The clock is driven by step_ticks(), so these tests never depend on real time.

const H = preload("res://tests/support/sim_test_helpers.gd")

const STRIP: Array[String] = ["S....G"]


func _driver(rows: Array = STRIP) -> SimDriver:
	var driver := SimDriver.new()
	add_child_autofree(driver)
	driver.configure(H.grid_from(rows), Heading.EAST)
	return driver


func _run_to_end(driver: SimDriver, ticks_per_call: int) -> int:
	var calls: int = 0
	while driver.is_running() and calls < 100000:
		driver.step_ticks(ticks_per_call)
		calls += 1
	return calls


func test_start_requires_configuration() -> void:
	var driver := SimDriver.new()
	add_child_autofree(driver)
	assert_false(driver.start(H.commands("F")))
	assert_false(driver.is_running())


func test_runs_a_program_to_success() -> void:
	var driver: SimDriver = _driver()
	watch_signals(driver)
	assert_true(driver.start(H.commands("FFFFF")))
	assert_true(driver.is_running())
	_run_to_end(driver, 1)
	assert_false(driver.is_running())
	assert_eq(driver.get_kernel().get_outcome(), SimOutcome.Result.SUCCESS)
	assert_eq(driver.get_kernel().get_grid_position(), Vector2i(5, 0))
	assert_eq(driver.get_kernel().get_tick_count(), 150)
	assert_signal_emit_count(driver, "run_finished", 1)
	assert_signal_emitted_with_parameters(driver, "run_finished", [SimOutcome.Result.SUCCESS])


func test_bump_finishes_the_run_with_the_bump_outcome() -> void:
	var driver: SimDriver = _driver(["S#G"])
	watch_signals(driver)
	driver.start(H.commands("FF"))
	_run_to_end(driver, 1)
	assert_eq(driver.get_kernel().get_outcome(), SimOutcome.Result.BUMP)
	assert_eq(driver.get_kernel().get_failing_block_id(), "cmd_0")
	assert_signal_emit_count(driver, "run_finished", 1)


func test_empty_program_concludes_immediately_as_not_at_goal() -> void:
	var driver: SimDriver = _driver()
	driver.start([] as Array[int])
	_run_to_end(driver, 1)
	assert_eq(driver.get_kernel().get_outcome(), SimOutcome.Result.NOT_AT_GOAL)
	assert_eq(driver.get_kernel().get_tick_count(), 0)


func test_double_speed_gives_identical_results_in_half_the_frames() -> void:
	var program: Array[int] = H.commands("FFRFLFFF")
	var slow: SimDriver = _driver(["S.....", ".....G"])
	slow.start(program)
	var slow_frames: int = _run_to_end(slow, SimDriver.SPEED_1X)

	var fast: SimDriver = _driver(["S.....", ".....G"])
	fast.set_speed(SimDriver.SPEED_2X)
	fast.start(program)
	var fast_frames: int = _run_to_end(fast, SimDriver.SPEED_2X)

	assert_eq(H.all_record_dicts(fast.get_kernel()), H.all_record_dicts(slow.get_kernel()))
	assert_eq(fast.get_kernel().get_tick_count(), slow.get_kernel().get_tick_count())
	assert_eq(fast.get_kernel().get_outcome(), slow.get_kernel().get_outcome())
	assert_lt(fast_frames, slow_frames, "2x needs fewer frames")
	assert_almost_eq(float(slow_frames) / float(fast_frames), 2.0, 0.1)


func test_physics_process_advances_by_the_speed_multiplier() -> void:
	var driver: SimDriver = _driver()
	driver.start(H.commands("F"))
	driver._physics_process(1.0 / 60.0)
	assert_eq(driver.get_kernel().get_tick_count(), 1, "1x: one tick per frame")
	driver.set_speed(SimDriver.SPEED_2X)
	driver._physics_process(1.0 / 60.0)
	assert_eq(driver.get_kernel().get_tick_count(), 3, "2x: two more ticks")


func test_the_frame_delta_is_ignored() -> void:
	# A slow frame must not change how many ticks run: logic is tick-based, not time-based.
	var driver: SimDriver = _driver()
	driver.start(H.commands("F"))
	driver._physics_process(5.0)
	assert_eq(driver.get_kernel().get_tick_count(), 1)


func test_set_speed_rejects_other_values() -> void:
	var driver: SimDriver = _driver()
	assert_true(driver.set_speed(SimDriver.SPEED_2X))
	assert_false(driver.set_speed(3))
	assert_false(driver.set_speed(0))
	assert_false(driver.set_speed(-1))
	assert_eq(driver.get_speed(), SimDriver.SPEED_2X, "rejected values change nothing")


func test_pause_freezes_and_resume_continues_exactly() -> void:
	var driver: SimDriver = _driver()
	driver.start(H.commands("FF"))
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
	var driver: SimDriver = _driver()
	assert_false(driver.pause())
	assert_false(driver.resume())


func test_backgrounding_pauses_and_never_auto_resumes() -> void:
	var driver: SimDriver = _driver()
	driver.start(H.commands("FFFF"))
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
	var driver: SimDriver = _driver()
	driver.start(H.commands("FF"))
	driver.step_ticks(5)
	driver._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_true(driver.is_paused())


func test_backgrounding_an_idle_driver_is_harmless() -> void:
	var driver: SimDriver = _driver()
	driver._notification(NOTIFICATION_APPLICATION_PAUSED)
	assert_false(driver.is_paused())
	assert_false(driver.is_running())


func test_reset_returns_pip_to_start_and_stops() -> void:
	var driver: SimDriver = _driver()
	driver.start(H.commands("FFF"))
	driver.step_ticks(70)
	driver.reset()
	assert_false(driver.is_running())
	assert_eq(driver.get_kernel().get_grid_position(), Vector2i(0, 0))
	assert_eq(driver.get_kernel().get_tick_count(), 0)
	driver.step_ticks(100)
	assert_eq(driver.get_kernel().get_tick_count(), 0, "a reset driver stays still")


func test_restart_after_a_finished_run_starts_clean() -> void:
	var driver: SimDriver = _driver()
	driver.start(H.commands("FFFFF"))
	_run_to_end(driver, 1)
	driver.start(H.commands("FF"))
	assert_eq(driver.get_kernel().get_grid_position(), Vector2i(0, 0))
	assert_eq(driver.get_kernel().get_outcome(), SimOutcome.Result.NONE)
	_run_to_end(driver, 1)
	assert_eq(driver.get_kernel().get_grid_position(), Vector2i(2, 0))
	assert_eq(driver.get_kernel().get_outcome(), SimOutcome.Result.NOT_AT_GOAL)


func test_start_copies_the_command_list() -> void:
	var driver: SimDriver = _driver()
	var program: Array[int] = H.commands("FF")
	driver.start(program)
	program.clear()
	_run_to_end(driver, 1)
	assert_eq(driver.get_kernel().get_grid_position(), Vector2i(2, 0), "later edits to the caller's list are ignored")


func test_command_cap_ends_the_run_with_cap_exceeded() -> void:
	var driver: SimDriver = _driver()
	var program: Array[int] = []
	for _i: int in SimConst.MAX_PRIMITIVE_COMMANDS + 5:
		program.append(SimCommand.Type.TURN_RIGHT)
	driver.start(program)
	_run_to_end(driver, 2)
	assert_eq(driver.get_kernel().get_outcome(), SimOutcome.Result.CAP_EXCEEDED)
	assert_eq(driver.get_kernel().get_record_count(), SimConst.MAX_PRIMITIVE_COMMANDS)
