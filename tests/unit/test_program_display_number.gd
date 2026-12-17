extends GutTest
## Program.display_number: the number a child sees for a block, top to bottom.

const PT = preload("res://tests/support/program_text.gd")


func _p(text: String) -> Program:
	return PT.program(text)


func test_a_flat_program_is_numbered_from_one() -> void:
	var program: Program = _p("FLRF")
	assert_eq(program.display_number("b1"), 1)
	assert_eq(program.display_number("b2"), 2)
	assert_eq(program.display_number("b3"), 3)
	assert_eq(program.display_number("b4"), 4)


func test_a_repeat_counts_as_one_and_its_children_follow() -> void:
	# 2[FR]F  ->  b1 repeat, b2 F, b3 R, b4 F
	var program: Program = _p("2[FR]F")
	assert_eq(program.display_number("b1"), 1, "the Repeat itself")
	assert_eq(program.display_number("b2"), 2, "first child")
	assert_eq(program.display_number("b3"), 3, "second child")
	assert_eq(program.display_number("b4"), 4, "the block after the loop")


func test_blocks_before_a_repeat_keep_their_numbers() -> void:
	var program: Program = _p("FF4[FRFL]LR")
	assert_eq(program.display_number("b3"), 3, "the Repeat")
	assert_eq(program.display_number("b4"), 4)
	assert_eq(program.display_number("b7"), 7, "last child")
	assert_eq(program.display_number("b8"), 8, "first block after the loop")
	assert_eq(program.display_number("b9"), 9)


func test_an_unknown_id_gives_zero() -> void:
	assert_eq(_p("FF").display_number("nope"), 0)


func test_an_empty_id_gives_zero() -> void:
	assert_eq(_p("FF").display_number(""), 0)


func test_an_empty_program_gives_zero() -> void:
	assert_eq(Program.new().display_number("b1"), 0)


func test_the_first_match_wins_for_duplicate_ids() -> void:
	var program := Program.new()
	program.blocks.append(BlockNode.primitive("same", "forward"))
	program.blocks.append(BlockNode.primitive("other", "forward"))
	program.blocks.append(BlockNode.primitive("same", "turn_left"))
	assert_eq(program.display_number("same"), 1)


func test_a_cyclic_tree_cannot_hang_the_walk() -> void:
	var loop: BlockNode = BlockNode.repeat("loop", 2)
	loop.body.append(loop)  # corrupt: a Repeat that contains itself
	var program := Program.new()
	program.blocks.append(loop)
	assert_eq(program.display_number("missing"), 0, "terminates and reports unknown")
	assert_eq(program.display_number("loop"), 1)


func test_the_last_instruction_number_equals_the_block_count() -> void:
	for text: String in ["F", "FFF", "3[F]", "2[FR]LR", "FF4[FRFL]LR", "9[F]"]:
		var program: Program = _p(text)
		var count: int = ProgramMetrics.count_blocks(program.blocks)
		assert_eq(program.display_number("b%d" % count), count, text)
