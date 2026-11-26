extends GutTest
## Heading arithmetic: exhaustive over the four headings.


func test_constants_match_spec() -> void:
	assert_eq(Heading.EAST, 0)
	assert_eq(Heading.SOUTH, 1)
	assert_eq(Heading.WEST, 2)
	assert_eq(Heading.NORTH, 3)


func test_turn_right_table() -> void:
	assert_eq(Heading.turn_right(Heading.EAST), Heading.SOUTH)
	assert_eq(Heading.turn_right(Heading.SOUTH), Heading.WEST)
	assert_eq(Heading.turn_right(Heading.WEST), Heading.NORTH)
	assert_eq(Heading.turn_right(Heading.NORTH), Heading.EAST)


func test_turn_left_table() -> void:
	assert_eq(Heading.turn_left(Heading.EAST), Heading.NORTH)
	assert_eq(Heading.turn_left(Heading.NORTH), Heading.WEST)
	assert_eq(Heading.turn_left(Heading.WEST), Heading.SOUTH)
	assert_eq(Heading.turn_left(Heading.SOUTH), Heading.EAST)


func test_four_right_turns_return_to_start_from_every_heading() -> void:
	for start: int in Heading.COUNT:
		var h: int = start
		for _i: int in 4:
			h = Heading.turn_right(h)
		assert_eq(h, start, "4 right turns from %d" % start)


func test_four_left_turns_return_to_start_from_every_heading() -> void:
	for start: int in Heading.COUNT:
		var h: int = start
		for _i: int in 4:
			h = Heading.turn_left(h)
		assert_eq(h, start, "4 left turns from %d" % start)


func test_left_undoes_right_from_every_heading() -> void:
	for start: int in Heading.COUNT:
		assert_eq(Heading.turn_left(Heading.turn_right(start)), start)
		assert_eq(Heading.turn_right(Heading.turn_left(start)), start)


func test_two_turns_in_either_direction_reach_the_opposite_heading() -> void:
	for start: int in Heading.COUNT:
		var via_right: int = Heading.turn_right(Heading.turn_right(start))
		var via_left: int = Heading.turn_left(Heading.turn_left(start))
		assert_eq(via_right, via_left)
		assert_eq(via_right, posmod(start + 2, 4))


func test_deltas_follow_screen_convention() -> void:
	assert_eq(Heading.delta(Heading.EAST), Vector2i(1, 0), "east: x grows")
	assert_eq(Heading.delta(Heading.SOUTH), Vector2i(0, 1), "south: y grows")
	assert_eq(Heading.delta(Heading.WEST), Vector2i(-1, 0))
	assert_eq(Heading.delta(Heading.NORTH), Vector2i(0, -1), "north: y shrinks")


func test_angles_are_quarter_turns_clockwise() -> void:
	assert_eq(Heading.angle(Heading.EAST), 0.0)
	assert_almost_eq(Heading.angle(Heading.SOUTH), PI / 2.0, 1e-12)
	assert_almost_eq(Heading.angle(Heading.WEST), PI, 1e-12)
	assert_almost_eq(Heading.angle(Heading.NORTH), 3.0 * PI / 2.0, 1e-12)


func test_angle_agrees_with_delta_for_every_heading() -> void:
	# cos/sin of the angle must point the same way as the integer step.
	for h: int in Heading.COUNT:
		var step: Vector2i = Heading.delta(h)
		assert_almost_eq(cos(Heading.angle(h)), float(step.x), 1e-12, "cos for %d" % h)
		assert_almost_eq(sin(Heading.angle(h)), float(step.y), 1e-12, "sin for %d" % h)


func test_normalize_wraps_negative_and_large_values() -> void:
	assert_eq(Heading.normalize(-1), 3)
	assert_eq(Heading.normalize(-4), 0)
	assert_eq(Heading.normalize(4), 0)
	assert_eq(Heading.normalize(7), 3)
	assert_eq(Heading.normalize(-5), 3)


func test_is_valid_bounds() -> void:
	assert_false(Heading.is_valid(-1))
	assert_true(Heading.is_valid(0))
	assert_true(Heading.is_valid(3))
	assert_false(Heading.is_valid(4))


func test_from_angle_snaps_to_nearest_quarter_turn() -> void:
	for h: int in Heading.COUNT:
		assert_eq(Heading.from_angle(Heading.angle(h)), h)
		assert_eq(Heading.from_angle(Heading.angle(h) + 0.01), h, "slightly over")
		assert_eq(Heading.from_angle(Heading.angle(h) - 0.01), h, "slightly under")
		assert_eq(Heading.from_angle(Heading.angle(h) + 2.0 * PI), h, "full turn")
		assert_eq(Heading.from_angle(Heading.angle(h) - 2.0 * PI), h, "negative full turn")


func test_letters_round_trip_and_reject_garbage() -> void:
	for h: int in Heading.COUNT:
		assert_eq(Heading.from_letter(Heading.to_letter(h)), h)
	assert_eq(Heading.to_letter(0), "E")
	assert_eq(Heading.to_letter(1), "S")
	assert_eq(Heading.to_letter(2), "W")
	assert_eq(Heading.to_letter(3), "N")
	assert_eq(Heading.to_letter(9), "")
	assert_eq(Heading.from_letter("e"), -1, "letters are case-sensitive")
	assert_eq(Heading.from_letter(""), -1)
	assert_eq(Heading.from_letter("EE"), -1)
	assert_eq(Heading.from_letter("X"), -1)


func test_names() -> void:
	assert_eq(Heading.to_name(Heading.EAST), "east")
	assert_eq(Heading.to_name(Heading.NORTH), "north")
	assert_eq(Heading.to_name(-1), "")
