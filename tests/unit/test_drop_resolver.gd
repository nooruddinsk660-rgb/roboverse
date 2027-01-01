extends GutTest
## DropResolver: which slot the finger is aiming at, including inside Repeats.

# A list 400 wide from y = 100. Top level: block A (100-160), Repeat R (166-380) holding B (230-290) and C (296-356),
# then block D (386-446). The Repeat body is indented 40 and runs from y = 226 to 376.
const LIST := Rect2(1000, 100, 400, 500)


func _blocks() -> Dictionary:
	return {
		"A": {"parent": "", "index": 0, "outer": Rect2(1000, 100, 400, 60)},
		"R": {"parent": "", "index": 1, "outer": Rect2(1000, 166, 400, 214)},
		"D": {"parent": "", "index": 2, "outer": Rect2(1000, 386, 400, 60)},
		"B": {"parent": "R", "index": 0, "outer": Rect2(1040, 230, 360, 60)},
		"C": {"parent": "R", "index": 1, "outer": Rect2(1040, 296, 360, 60)},
	}


func _bodies() -> Dictionary:
	return {"R": Rect2(1040, 226, 360, 150)}


func _slots() -> Array[InsertionSlot]:
	var slots: Array[InsertionSlot] = []
	for i: int in 4:
		slots.append(InsertionSlot.make("", i))
	for i: int in 3:
		slots.append(InsertionSlot.make("R", i))
	return slots


func _lines() -> Array[DropResolver.Line]:
	return DropResolver.lines(_slots(), _blocks(), _bodies(), LIST)


func _at(point: Vector2, previous: DropResolver.Line = null) -> DropResolver.Line:
	return DropResolver.resolve(point, _lines(), LIST, previous)


func _slot(line: DropResolver.Line) -> Array:
	return [] if line == null else [line.parent_id, line.index]


func test_lines_sit_at_the_edges_of_the_blocks() -> void:
	var ys: Dictionary = {}
	for line: DropResolver.Line in _lines():
		ys["%s%d" % [line.parent_id, line.index]] = line.y
	assert_eq(ys["0"], 100.0, "above the first block")
	assert_eq(ys["1"], 166.0, "above the Repeat")
	assert_eq(ys["2"], 386.0)
	assert_eq(ys["3"], 446.0, "below the last block")
	assert_eq(ys["R0"], 230.0)
	assert_eq(ys["R2"], 356.0, "after the last block inside")


func test_above_the_first_block() -> void:
	assert_eq(_slot(_at(Vector2(1100, 95))), ["", 0])


func test_between_the_first_block_and_the_repeat() -> void:
	assert_eq(_slot(_at(Vector2(1100, 163))), ["", 1])


func test_below_the_whole_list() -> void:
	assert_eq(_slot(_at(Vector2(1100, 470))), ["", 3])


func test_an_indented_finger_drops_inside_the_repeat() -> void:
	assert_eq(_slot(_at(Vector2(1120, 232))), ["R", 0])
	assert_eq(_slot(_at(Vector2(1120, 293))), ["R", 1])
	assert_eq(_slot(_at(Vector2(1120, 360))), ["R", 2])


func test_a_finger_at_the_left_edge_drops_outside_the_repeat() -> void:
	# Near the bottom of the Repeat: inside means end of body, the left edge means after the Repeat.
	assert_eq(_slot(_at(Vector2(1005, 374))), ["", 2])
	assert_eq(_slot(_at(Vector2(1100, 362))), ["R", 2])


func test_a_finger_far_above_or_below_has_no_slot() -> void:
	assert_eq(_at(Vector2(1100, -40)), null)
	assert_eq(_at(Vector2(1100, 600)), null)


func test_a_finger_far_to_the_side_has_no_slot() -> void:
	assert_eq(_at(Vector2(600, 200)), null)
	assert_eq(_at(Vector2(1500, 200)), null)
	assert_ne(_at(Vector2(960, 163)), null, "a little to the side still reaches")


func test_the_marker_does_not_flicker_between_two_close_lines() -> void:
	var lines: Array[DropResolver.Line] = _lines()
	var first: DropResolver.Line = DropResolver.resolve(Vector2(1100, 130), lines, LIST)
	assert_eq(_slot(first), ["", 0])
	# A point only just past halfway keeps the previous line.
	assert_eq(_slot(DropResolver.resolve(Vector2(1100, 135), lines, LIST, first)), ["", 0])
	# Clearly closer to the next one: it switches.
	assert_eq(_slot(DropResolver.resolve(Vector2(1100, 155), lines, LIST, first)), ["", 1])


func test_an_empty_repeat_offers_its_middle() -> void:
	var blocks: Dictionary = {"R": {"parent": "", "index": 0, "outer": Rect2(1000, 100, 400, 140)}}
	var bodies: Dictionary = {"R": Rect2(1040, 170, 360, 60)}
	var slots: Array[InsertionSlot] = [InsertionSlot.make("", 0), InsertionSlot.make("", 1), InsertionSlot.make("R", 0)]
	var lines: Array[DropResolver.Line] = DropResolver.lines(slots, blocks, bodies, LIST)
	assert_eq(_slot(DropResolver.resolve(Vector2(1150, 196), lines, LIST)), ["R", 0])


func test_an_empty_program_offers_the_top_of_the_list() -> void:
	var lines: Array[DropResolver.Line] = DropResolver.lines([InsertionSlot.make("", 0)] as Array[InsertionSlot], {}, {}, LIST)
	assert_eq(lines.size(), 1)
	assert_eq(_slot(DropResolver.resolve(Vector2(1100, 140), lines, LIST)), ["", 0])


func test_a_slot_for_a_repeat_with_no_body_on_screen_is_skipped() -> void:
	var lines: Array[DropResolver.Line] = DropResolver.lines([InsertionSlot.make("ghost", 0)] as Array[InsertionSlot], _blocks(), {}, LIST)
	assert_eq(lines.size(), 0)


func test_only_the_offered_slots_can_be_chosen() -> void:
	# Moving block A: the editor offers no slot that would leave it where it is.
	var slots: Array[InsertionSlot] = [InsertionSlot.make("", 2), InsertionSlot.make("", 3)]
	var lines: Array[DropResolver.Line] = DropResolver.lines(slots, _blocks(), _bodies(), LIST)
	assert_eq(DropResolver.resolve(Vector2(1100, 100), lines, LIST), null)
