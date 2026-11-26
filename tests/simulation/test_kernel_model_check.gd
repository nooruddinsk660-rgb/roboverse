extends GutTest
## Cross-checks SimKernel against SimOracle: exhaustively for short programs,
## and over seeded random maps and long programs. Everything here is bounded
## and deterministic; the random generator is seeded and used only by the tests.

const H = preload("res://tests/support/sim_test_helpers.gd")
const Oracle = preload("res://tests/support/sim_oracle.gd")

## Corner start: headings West and North bump immediately, East and South explore.
const MAZE_CORNER: Array[String] = [
	"S..#..",
	".#...#",
	"...*..",
	".##.#.",
	"....G.",
	"#.....",
]
## Interior start with walls on several sides.
const MAZE_INTERIOR: Array[String] = [
	".....",
	".#.#.",
	"..S..",
	".#*#.",
	"G....",
]


## Runs `program` through the real kernel and returns the same summary shape as the oracle.
func _kernel_summary(rows: Array, heading: int, program: Array[int]) -> Dictionary:
	var kernel: SimKernel = H.kernel_for(rows, heading)
	var rejected_for_cap: bool = false
	for i: int in program.size():
		var status: int = kernel.begin_command(program[i], "b%d" % i)
		if status == SimKernel.BeginStatus.REFUSED_CAP_EXCEEDED:
			rejected_for_cap = true
			break
		if status != SimKernel.BeginStatus.STARTED and status != SimKernel.BeginStatus.STARTED_BUMP:
			break
		kernel.finish_current_action()
		if kernel.is_run_over():
			break
	if not kernel.is_run_over():
		kernel.conclude_program()
	var pos: Vector2i = kernel.get_grid_position()
	return {
		"x": pos.x,
		"y": pos.y,
		"heading": kernel.get_heading(),
		"ticks": kernel.get_tick_count(),
		"commands": kernel.get_commands_started(),
		"bonus": kernel.is_bonus_collected(),
		"outcome": SimOutcome.id_of(kernel.get_outcome()),
		"_cap": rejected_for_cap,
	}


func _kernel_matches_oracle(rows: Array, heading: int, program: Array[int], label: String) -> bool:
	var expected: Dictionary = Oracle.run(rows, heading, program)
	var actual: Dictionary = _kernel_summary(rows, heading, program)
	for key: String in ["x", "y", "heading", "ticks", "bonus", "outcome"]:
		if expected[key] != actual[key]:
			fail_test("kernel and oracle disagree on '%s' for %s: kernel=%s oracle=%s" % [key, label, str(actual[key]), str(expected[key])])
			return false
	return true


func _program_from_code(code: int, length: int) -> Array[int]:
	var program: Array[int] = []
	var remaining: int = code
	for _i: int in length:
		program.append(remaining % 3)
		remaining /= 3
	return program


func _exhaustive(rows: Array, max_length: int) -> int:
	var checked: int = 0
	for heading: int in Heading.COUNT:
		for length: int in range(0, max_length + 1):
			var total: int = int(pow(3, length))
			for code: int in total:
				var program: Array[int] = _program_from_code(code, length)
				var label: String = "heading %d program %s" % [heading, str(program)]
				if not _kernel_matches_oracle(rows, heading, program, label):
					return checked  # fail_test already recorded the first mismatch
				checked += 1
	return checked


func test_exhaustive_all_programs_up_to_length_six_corner_maze() -> void:
	var checked: int = _exhaustive(MAZE_CORNER, 6)
	# 4 headings x (1 + 3 + 9 + 27 + 81 + 243 + 729) programs.
	assert_eq(checked, 4 * 1093)


func test_exhaustive_all_programs_up_to_length_six_interior_maze() -> void:
	var checked: int = _exhaustive(MAZE_INTERIOR, 6)
	assert_eq(checked, 4 * 1093)


func test_exhaustive_covers_every_verdict_and_bonus_state() -> void:
	# Guard against a vacuous model check: the corpus must actually exercise
	# every outcome the kernel can produce from programs without a cap hit.
	var seen: Dictionary = {}
	for heading: int in Heading.COUNT:
		for length: int in range(0, 7):
			for code: int in int(pow(3, length)):
				var summary: Dictionary = Oracle.run(MAZE_INTERIOR, heading, _program_from_code(code, length))
				seen["%s|%s" % [summary["outcome"], summary["bonus"]]] = true
	for expected_key: String in ["bump|false", "bump|true", "not_at_goal|false", "not_at_goal|true", "success|false", "success|true"]:
		assert_true(seen.has(expected_key), "corpus reaches '%s'" % expected_key)


# -------------------------------------------------------- seeded random --

func _random_rows(rng: RandomNumberGenerator, size: int) -> Array:
	var grid: Array = []
	for y: int in size:
		var line: Array[String] = []
		for x: int in size:
			line.append("#" if rng.randf() < 0.22 else ".")
		grid.append(line)
	var start := Vector2i(rng.randi_range(0, size - 1), rng.randi_range(0, size - 1))
	var goal := start
	while goal == start:
		goal = Vector2i(rng.randi_range(0, size - 1), rng.randi_range(0, size - 1))
	var bolt := start
	while bolt == start or bolt == goal:
		bolt = Vector2i(rng.randi_range(0, size - 1), rng.randi_range(0, size - 1))
	grid[start.y][start.x] = "S"
	grid[goal.y][goal.x] = "G"
	grid[bolt.y][bolt.x] = "*"
	var rows: Array = []
	for y: int in size:
		rows.append("".join(grid[y]))
	return rows


func _random_program(rng: RandomNumberGenerator, length: int) -> Array[int]:
	var program: Array[int] = []
	for _i: int in length:
		program.append(rng.randi_range(0, 2))
	return program


func test_seeded_random_maps_and_long_programs_match_the_oracle() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261125
	var runs: int = 0
	for _round: int in 120:
		var rows: Array = _random_rows(rng, rng.randi_range(3, 9))
		var heading: int = rng.randi_range(0, 3)
		var program: Array[int] = _random_program(rng, rng.randi_range(0, 650))
		if not _kernel_matches_oracle(rows, heading, program, "seed round %d heading %d length %d layout %s" % [_round, heading, program.size(), str(rows)]):
			return
		runs += 1
	assert_eq(runs, 120)


func test_seeded_random_runs_keep_every_invariant() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for round_index: int in 60:
		var rows: Array = _random_rows(rng, rng.randi_range(3, 8))
		var heading: int = rng.randi_range(0, 3)
		var kernel: SimKernel = H.kernel_for(rows, heading)
		var grid: WorldGrid = kernel.get_grid()
		var program: Array[int] = _random_program(rng, rng.randi_range(1, 600))
		H.run_all(kernel, program)
		var label: String = "round %d" % round_index

		assert_lte(kernel.get_record_count(), SimConst.MAX_PRIMITIVE_COMMANDS, label)
		assert_true(Heading.is_valid(kernel.get_heading()), label)
		var pos: Vector2i = kernel.get_grid_position()
		assert_true(grid.is_walkable(pos.x, pos.y), "Pip always stands on a walkable tile: %s" % label)
		assert_eq(kernel.get_animation_x(), float(pos.x), "float pose is snapped at rest: %s" % label)
		assert_eq(kernel.get_animation_y(), float(pos.y), label)
		assert_eq(kernel.get_animation_theta(), Heading.angle(kernel.get_heading()), label)

		var expected_ticks: int = 0
		for i: int in kernel.get_record_count():
			var rec: ActionRecord = kernel.get_record(i)
			expected_ticks += 9 if rec.was_blocked() else 30
			assert_true(grid.is_walkable(rec.end_position.x, rec.end_position.y), label)
			assert_lt(rec.pre_snap_drift, 1e-9, "%s record %d" % [label, i])
			if i > 0:
				assert_eq(rec.start_position, kernel.get_record(i - 1).end_position, label)
			if rec.was_blocked():
				assert_eq(i, kernel.get_record_count() - 1, "a bump is always the last record: %s" % label)
				assert_eq(rec.end_position, rec.start_position, label)
		assert_eq(kernel.get_tick_count(), expected_ticks, "tick total equals the sum of command durations: %s" % label)
