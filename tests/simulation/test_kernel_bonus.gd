extends GutTest
## SimKernel: bonus bolt collection (policy "collect_on_entry").

const H = preload("res://tests/support/sim_test_helpers.gd")

## Bolt on the second tile of a straight corridor.
const CORRIDOR: Array[String] = ["S*.G"]


func test_bolt_is_collected_the_moment_pip_enters_its_tile() -> void:
	var kernel: SimKernel = H.kernel_for(CORRIDOR, Heading.EAST)
	kernel.begin_command(SimCommand.Type.FORWARD, "enter")
	for _i: int in 29:
		kernel.tick()
	assert_false(kernel.is_bonus_collected(), "still on the way: tick 29 of 30")
	kernel.tick()
	assert_true(kernel.is_bonus_collected(), "collected on the tick Pip arrives")
	assert_eq(kernel.get_grid_position(), Vector2i(1, 0))


func test_collecting_is_recorded_on_the_command_that_caused_it() -> void:
	var kernel: SimKernel = H.kernel_for(CORRIDOR, Heading.EAST)
	H.run_all(kernel, H.commands("FF"))
	assert_eq(kernel.get_record(0).bonus_events, [Vector2i(1, 0)] as Array[Vector2i])
	assert_true(kernel.get_record(1).bonus_events.is_empty(), "no second collection")


func test_collection_does_not_end_the_run_or_change_the_verdict_rules() -> void:
	var kernel: SimKernel = H.kernel_for(CORRIDOR, Heading.EAST)
	H.run_all(kernel, H.commands("F"))
	assert_true(kernel.is_bonus_collected())
	assert_eq(kernel.get_exec_state(), RobotState.ExecState.IDLE, "collecting a bolt is not a verdict")
	assert_eq(kernel.conclude_program(), SimOutcome.Result.NOT_AT_GOAL, "bolt alone is not success")


func test_full_run_collects_bolt_and_succeeds() -> void:
	var kernel: SimKernel = H.kernel_for(CORRIDOR, Heading.EAST)
	H.run_all(kernel, H.commands("FFF"))
	assert_eq(kernel.conclude_program(), SimOutcome.Result.SUCCESS)
	assert_true(kernel.is_bonus_collected())


func test_skipping_the_bolt_leaves_it_uncollected() -> void:
	# Bolt sits off the direct route.
	var kernel: SimKernel = H.kernel_for([
		"S..G",
		".*..",
	], Heading.EAST)
	H.run_all(kernel, H.commands("FFF"))
	assert_eq(kernel.conclude_program(), SimOutcome.Result.SUCCESS)
	assert_false(kernel.is_bonus_collected(), "success without the bolt earns no bolt")


func test_revisiting_the_bolt_tile_collects_only_once() -> void:
	var kernel: SimKernel = H.kernel_for(CORRIDOR, Heading.EAST)
	H.run_all(kernel, H.commands("FRRFRRF"))  # in, turn around, out, turn around, in again
	assert_eq(kernel.get_grid_position(), Vector2i(1, 0))
	var total: int = 0
	for rec: ActionRecord in kernel.get_records():
		total += rec.bonus_events.size()
	assert_eq(total, 1, "exactly one collection event across the whole run")
	assert_true(kernel.is_bonus_collected())


func test_collection_survives_leaving_the_tile() -> void:
	var kernel: SimKernel = H.kernel_for(CORRIDOR, Heading.EAST)
	H.run_all(kernel, H.commands("FFF"))
	assert_true(kernel.is_bonus_collected(), "still collected after moving on")


func test_a_bump_collects_nothing() -> void:
	var kernel: SimKernel = H.kernel_for(["S#*G"], Heading.EAST)
	H.run_all(kernel, H.commands("F"))
	assert_false(kernel.is_bonus_collected())
	assert_true(kernel.get_record(0).bonus_events.is_empty())


func test_bolt_only_counts_when_entered_not_when_turning_in_place() -> void:
	var kernel: SimKernel = H.kernel_for(CORRIDOR, Heading.EAST)
	H.run_all(kernel, H.commands("RRRR"))
	assert_false(kernel.is_bonus_collected())


func test_map_without_a_bolt_never_reports_one() -> void:
	var kernel: SimKernel = H.kernel_for(["S.G"], Heading.EAST)
	H.run_all(kernel, H.commands("FF"))
	assert_false(kernel.is_bonus_collected())
	for rec: ActionRecord in kernel.get_records():
		assert_true(rec.bonus_events.is_empty())


func test_reset_makes_the_bolt_collectable_again() -> void:
	var kernel: SimKernel = H.kernel_for(CORRIDOR, Heading.EAST)
	H.run_all(kernel, H.commands("F"))
	assert_true(kernel.is_bonus_collected())
	kernel.reset()
	assert_false(kernel.is_bonus_collected())
	H.run_all(kernel, H.commands("F"))
	assert_true(kernel.is_bonus_collected())


## 5x5 room with the start tile at `start`, a bolt in the centre and the goal in the far corner.
func _room_with_bolt(start: Vector2i) -> Array:
	var rows: Array = []
	for y: int in 5:
		var line: String = ""
		for x: int in 5:
			var here := Vector2i(x, y)
			if here == start:
				line += "S"
			elif here == Vector2i(2, 2):
				line += "*"
			elif here == Vector2i(4, 4):
				line += "G"
			else:
				line += "."
		rows.append(line)
	return rows


func test_bolt_is_collected_when_approached_from_every_side() -> void:
	var approaches: Array = [
		[Vector2i(2, 0), Heading.SOUTH],
		[Vector2i(0, 2), Heading.EAST],
		[Vector2i(4, 2), Heading.WEST],
		[Vector2i(2, 4), Heading.NORTH],
	]
	for approach: Array in approaches:
		var start: Vector2i = approach[0]
		var kernel: SimKernel = H.kernel_for(_room_with_bolt(start), approach[1])
		assert_not_null(kernel)
		H.run_all(kernel, H.commands("FF"))
		assert_eq(kernel.get_grid_position(), Vector2i(2, 2), "arrived from %s" % str(start))
		assert_true(kernel.is_bonus_collected(), "approach from %s" % str(start))
