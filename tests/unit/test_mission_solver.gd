extends GutTest
## The test-support solver itself: it must be right before it can judge missions.

func _grid(rows: Array) -> WorldGrid:
	return WorldGrid.parse(rows).grid


func _letters(commands: Array[int]) -> String:
	var out: String = ""
	for c: int in commands:
		out += ["F", "L", "R"][c]
	return out


func test_straight_corridor() -> void:
	assert_eq(_letters(MissionSolver.shortest(_grid(["S..G"]), Heading.EAST, false)), "FFF")


func test_a_turn_is_counted() -> void:
	var path: Array[int] = MissionSolver.shortest(_grid(["S#", ".G"]), Heading.EAST, false)
	assert_eq(path.size(), 4, "turn right, forward, turn left, forward")
	assert_eq(_letters(path), "RFLF")


func test_the_start_heading_changes_the_answer() -> void:
	var grid: WorldGrid = _grid(["S.G"])
	assert_eq(MissionSolver.shortest_length(grid, Heading.EAST, false), 2, "already facing the goal")
	assert_eq(MissionSolver.shortest_length(grid, Heading.SOUTH, false), 3, "one turn, then two forwards")
	assert_eq(MissionSolver.shortest_length(grid, Heading.NORTH, false), 3, "one turn the other way")
	assert_eq(MissionSolver.shortest_length(grid, Heading.WEST, false), 4, "two turns, then two forwards")


func test_a_turn_to_face_away_costs_two() -> void:
	# Facing west in a corridor that runs east: two turns, then two forwards.
	assert_eq(MissionSolver.shortest_length(_grid(["S.G"]), Heading.WEST, false), 4)


func test_the_bolt_can_force_a_detour() -> void:
	var grid: WorldGrid = _grid(["S.G", ".*."])
	var direct: int = MissionSolver.shortest_length(grid, Heading.EAST, false)
	var with_bolt: int = MissionSolver.shortest_length(grid, Heading.EAST, true)
	assert_eq(direct, 2)
	assert_gt(with_bolt, direct, "collecting the bolt costs extra commands here")


func test_a_bolt_on_the_route_is_free() -> void:
	var grid: WorldGrid = _grid(["S*.G"])
	assert_eq(MissionSolver.shortest_length(grid, Heading.EAST, true), MissionSolver.shortest_length(grid, Heading.EAST, false))


func test_unreachable_goal_gives_an_empty_answer() -> void:
	assert_true(MissionSolver.shortest(_grid(["S#G"]), Heading.EAST, false).is_empty())
	assert_eq(MissionSolver.shortest_length(_grid(["S#G"]), Heading.EAST, false), -1)


func test_unreachable_bolt_makes_the_bolt_variant_unsolvable() -> void:
	var grid: WorldGrid = _grid(["S.G#*"])
	assert_eq(MissionSolver.shortest_length(grid, Heading.EAST, false), 2)
	assert_eq(MissionSolver.shortest_length(grid, Heading.EAST, true), -1)


func test_walls_stop_forward_moves() -> void:
	# The only way is around the wall; the solver must never walk through it.
	var grid: WorldGrid = _grid(["S#G", "..."])
	var path: Array[int] = MissionSolver.shortest(grid, Heading.EAST, false)
	assert_false(path.is_empty())
	# Replay it with the real kernel: it must end on the goal.
	var kernel := SimKernel.new()
	kernel.setup(grid, Heading.EAST)
	for command: int in path:
		assert_eq(kernel.begin_command(command, "s"), SimKernel.BeginStatus.STARTED)
		kernel.finish_current_action()
	assert_eq(kernel.conclude_program(), SimOutcome.Result.SUCCESS)


func test_solutions_replay_correctly_on_random_maps() -> void:
	# Cross-check the solver against the real kernel: every solution it returns must actually work.
	const H = preload("res://tests/support/sim_test_helpers.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 818
	var solved: int = 0
	for _round: int in 150:
		var rows: Array = H.random_rows(rng, rng.randi_range(3, 7))
		var grid: WorldGrid = WorldGrid.parse(rows).grid
		var heading: int = rng.randi_range(0, 3)
		var need_bolt: bool = rng.randf() < 0.5
		var path: Array[int] = MissionSolver.shortest(grid, heading, need_bolt)
		if path.is_empty():
			continue
		solved += 1
		var kernel := SimKernel.new()
		kernel.setup(grid, heading)
		for command: int in path:
			kernel.begin_command(command, "s")
			kernel.finish_current_action()
			assert_false(kernel.is_run_over(), "the solver never walks into a wall: %s" % str(rows))
		assert_eq(kernel.conclude_program(), SimOutcome.Result.SUCCESS, str(rows))
		if need_bolt:
			assert_true(kernel.is_bonus_collected(), "required bolt was collected: %s" % str(rows))
	assert_gt(solved, 40, "enough solvable maps were generated")
