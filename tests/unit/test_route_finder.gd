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
	assert_eq(_letters(RouteFinder.shortest(_grid(["S..G"]), Heading.EAST, false)), "FFF")


func test_a_turn_is_counted() -> void:
	var path: Array[int] = RouteFinder.shortest(_grid(["S#", ".G"]), Heading.EAST, false)
	assert_eq(path.size(), 4, "turn right, forward, turn left, forward")
	assert_eq(_letters(path), "RFLF")


func test_the_start_heading_changes_the_answer() -> void:
	var grid: WorldGrid = _grid(["S.G"])
	assert_eq(RouteFinder.shortest_length(grid, Heading.EAST, false), 2, "already facing the goal")
	assert_eq(RouteFinder.shortest_length(grid, Heading.SOUTH, false), 3, "one turn, then two forwards")
	assert_eq(RouteFinder.shortest_length(grid, Heading.NORTH, false), 3, "one turn the other way")
	assert_eq(RouteFinder.shortest_length(grid, Heading.WEST, false), 4, "two turns, then two forwards")


func test_a_turn_to_face_away_costs_two() -> void:
	# Facing west in a corridor that runs east: two turns, then two forwards.
	assert_eq(RouteFinder.shortest_length(_grid(["S.G"]), Heading.WEST, false), 4)


func test_the_bolt_can_force_a_detour() -> void:
	var grid: WorldGrid = _grid(["S.G", ".*."])
	var direct: int = RouteFinder.shortest_length(grid, Heading.EAST, false)
	var with_bolt: int = RouteFinder.shortest_length(grid, Heading.EAST, true)
	assert_eq(direct, 2)
	assert_gt(with_bolt, direct, "collecting the bolt costs extra commands here")


func test_a_bolt_on_the_route_is_free() -> void:
	var grid: WorldGrid = _grid(["S*.G"])
	assert_eq(RouteFinder.shortest_length(grid, Heading.EAST, true), RouteFinder.shortest_length(grid, Heading.EAST, false))


func test_unreachable_goal_gives_an_empty_answer() -> void:
	assert_true(RouteFinder.shortest(_grid(["S#G"]), Heading.EAST, false).is_empty())
	assert_eq(RouteFinder.shortest_length(_grid(["S#G"]), Heading.EAST, false), -1)


func test_unreachable_bolt_makes_the_bolt_variant_unsolvable() -> void:
	var grid: WorldGrid = _grid(["S.G#*"])
	assert_eq(RouteFinder.shortest_length(grid, Heading.EAST, false), 2)
	assert_eq(RouteFinder.shortest_length(grid, Heading.EAST, true), -1)


func test_walls_stop_forward_moves() -> void:
	# The only way is around the wall; the solver must never walk through it.
	var grid: WorldGrid = _grid(["S#G", "..."])
	var path: Array[int] = RouteFinder.shortest(grid, Heading.EAST, false)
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
		var path: Array[int] = RouteFinder.shortest(grid, heading, need_bolt)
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


# ------------------------------------------------- any-state API (Component 5) --

const _H = preload("res://tests/support/sim_test_helpers.gd")


func _find(rows: Array, position: Vector2i, heading: int, bolt: bool = false, need: bool = false) -> Variant:
	return RouteFinder.find(_grid(rows), position, heading, bolt, need)


func test_find_returns_empty_when_already_on_the_goal() -> void:
	var route: Variant = _find(["S.G"], Vector2i(2, 0), Heading.EAST)
	assert_eq(typeof(route), TYPE_ARRAY)
	assert_true((route as Array).is_empty())


func test_find_from_the_middle_of_a_map() -> void:
	var route: Variant = _find(["S..G"], Vector2i(2, 0), Heading.EAST)
	assert_eq(_letters(route as Array[int]), "F")


func test_find_still_needs_the_bolt_when_it_is_not_held() -> void:
	# The bolt is off the direct line, so standing on the goal without it is NOT done.
	var rows: Array = ["#####", "#S.G#", "#.*.#", "#####"]
	var route: Variant = _find(rows, Vector2i(3, 1), Heading.EAST, false, true)
	assert_eq(typeof(route), TYPE_ARRAY)
	assert_false((route as Array).is_empty(), "Pip must fetch the bolt and come back")


func test_find_is_done_on_the_goal_when_the_bolt_is_held() -> void:
	var rows: Array = ["#####", "#S.G#", "#.*.#", "#####"]
	var route: Variant = _find(rows, Vector2i(3, 1), Heading.EAST, true, true)
	assert_true((route as Array).is_empty())


func test_standing_on_the_bolt_counts_as_holding_it() -> void:
	var rows: Array = ["#S*.G#"]
	var with_flag: Variant = _find(rows, Vector2i(2, 0), Heading.EAST, false, true)
	var without: Variant = _find(rows, Vector2i(2, 0), Heading.EAST, false, false)
	assert_eq(_letters(with_flag as Array[int]), _letters(without as Array[int]))


func test_find_gives_null_for_a_wall_start() -> void:
	assert_null(_find(["S#G"], Vector2i(1, 0), Heading.EAST))


func test_find_gives_null_off_the_map() -> void:
	assert_null(_find(["S.G"], Vector2i(5, 0), Heading.EAST))
	assert_null(_find(["S.G"], Vector2i(-1, 0), Heading.EAST))
	assert_null(_find(["S.G"], Vector2i(0, 3), Heading.EAST))


func test_find_gives_null_for_an_invalid_heading() -> void:
	assert_null(_find(["S.G"], Vector2i(0, 0), 7))
	assert_null(_find(["S.G"], Vector2i(0, 0), -1))


func test_find_gives_null_for_a_missing_or_unparsed_grid() -> void:
	assert_null(RouteFinder.find(null, Vector2i(0, 0), Heading.EAST, false, false))
	assert_null(RouteFinder.find(WorldGrid.new(), Vector2i(0, 0), Heading.EAST, false, false))


func test_find_gives_null_when_the_goal_is_cut_off() -> void:
	assert_null(_find(["S#G"], Vector2i(0, 0), Heading.EAST))


func test_find_gives_null_when_a_required_bolt_does_not_exist() -> void:
	assert_null(_find(["S.G"], Vector2i(0, 0), Heading.EAST, false, true))


func test_a_left_turn_is_preferred_over_a_right_turn_on_a_tie() -> void:
	# Goal due west of Pip, who faces east: two left turns or two right turns tie.
	var route: Variant = _find(["...", "G.S", "..."], Vector2i(2, 1), Heading.EAST)
	assert_eq(_letters(route as Array[int]), "LLFF")


func test_forward_is_preferred_when_it_ties_with_a_turn_route() -> void:
	var route: Variant = _find(["S.G"], Vector2i(0, 0), Heading.EAST)
	assert_eq(_letters(route as Array[int]), "FF")


func test_shortest_is_empty_for_a_missing_grid() -> void:
	assert_true(RouteFinder.shortest(null, Heading.EAST, false).is_empty())
	assert_eq(RouteFinder.shortest_length(null, Heading.EAST, false), -1)


func test_next_command_is_minus_one_on_the_goal_and_when_cut_off() -> void:
	assert_eq(RouteFinder.next_command(_grid(["S.G"]), Vector2i(2, 0), Heading.EAST), -1)
	assert_eq(RouteFinder.next_command(_grid(["S#G"]), Vector2i(0, 0), Heading.EAST), -1)


func test_next_command_is_the_first_step_of_the_route() -> void:
	var grid: WorldGrid = _grid(["S.G"])
	assert_eq(RouteFinder.next_command(grid, Vector2i(0, 0), Heading.EAST), SimCommand.Type.FORWARD)
	assert_eq(RouteFinder.next_command(grid, Vector2i(0, 0), Heading.WEST), SimCommand.Type.TURN_LEFT)


func test_following_next_command_reaches_the_goal_in_the_predicted_steps() -> void:
	# From many random reachable states: obey next_command until the goal, never bump,
	# and use exactly as many steps as find() predicted.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var checked: int = 0
	for _round: int in 400:
		if checked >= 120:
			break
		var rows: Array = _H.random_rows(rng, rng.randi_range(3, 7))
		var grid: WorldGrid = WorldGrid.parse(rows).grid
		var position := Vector2i(rng.randi_range(0, grid.get_width() - 1), rng.randi_range(0, grid.get_height() - 1))
		var heading: int = rng.randi_range(0, 3)
		var route: Variant = RouteFinder.find(grid, position, heading, false, false)
		if typeof(route) != TYPE_ARRAY or (route as Array).is_empty():
			continue
		checked += 1
		var predicted: int = (route as Array).size()
		var x: int = position.x
		var y: int = position.y
		var h: int = heading
		var steps: int = 0
		while not grid.is_goal(x, y) and steps <= predicted:
			var command: int = RouteFinder.next_command(grid, Vector2i(x, y), h)
			assert_ne(command, -1, "a route exists from every state on a route")
			match command:
				SimCommand.Type.FORWARD:
					var step: Vector2i = Heading.delta(h)
					assert_true(grid.is_walkable(x + step.x, y + step.y), "never walks into a wall: %s" % str(rows))
					x += step.x
					y += step.y
				SimCommand.Type.TURN_LEFT:
					h = Heading.turn_left(h)
				SimCommand.Type.TURN_RIGHT:
					h = Heading.turn_right(h)
			steps += 1
		assert_true(grid.is_goal(x, y), "reached the goal: %s" % str(rows))
		assert_eq(steps, predicted, "exactly the predicted number of steps: %s" % str(rows))
	assert_eq(checked, 120, "enough states were checked")
