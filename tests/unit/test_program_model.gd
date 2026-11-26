extends GutTest
## ProgramSchema helpers, BlockNode, Program and ProgramMetrics.

const P = preload("res://tests/support/program_text.gd")


# ------------------------------------------------------------ ProgramSchema --

func test_valid_ids() -> void:
	for good: String in ["b1", "block_001", "a-b_C", "X", "reference_forward_1", "0", "a".repeat(64)]:
		assert_true(ProgramSchema.is_valid_id(good), "'%s' should be valid" % good)


func test_invalid_ids() -> void:
	for bad: String in ["", " ", "a b", "a/b", "a.b", "a'b", "a\"b", "é", "block\n", "a\tb", "a".repeat(65), "日本"]:
		assert_false(ProgramSchema.is_valid_id(bad), "'%s' should be invalid" % bad)


func test_type_classification() -> void:
	for t: String in ["forward", "turn_left", "turn_right"]:
		assert_true(ProgramSchema.is_primitive_type(t))
		assert_true(ProgramSchema.is_known_type(t))
	assert_false(ProgramSchema.is_primitive_type("repeat"))
	assert_true(ProgramSchema.is_known_type("repeat"))
	for t: String in ["", "jump", "Forward", "REPEAT", "if", "repeat "]:
		assert_false(ProgramSchema.is_known_type(t), "'%s'" % t)
		assert_false(ProgramSchema.is_primitive_type(t), "'%s'" % t)


func test_primitive_type_ids_match_the_simulation_command_ids() -> void:
	# The AST and the kernel must agree on these strings forever.
	for t: String in ProgramSchema.PRIMITIVE_TYPES:
		assert_ne(SimCommand.from_id(t), -1, "SimCommand knows '%s'" % t)
	assert_eq(ProgramSchema.PRIMITIVE_TYPES.size(), SimCommand.COUNT)


func test_integral_accepts_whole_numbers_only() -> void:
	assert_eq(ProgramSchema.integral(4), 4)
	assert_eq(ProgramSchema.integral(4.0), 4)
	assert_eq(ProgramSchema.integral(-2.0), -2)
	assert_eq(ProgramSchema.integral(0.0), 0)
	assert_eq(ProgramSchema.integral(1.0e9), 1000000000)
	for bad: Variant in [4.5, 0.1, NAN, INF, -INF, 1.0e10, -1.0e10, "4", true, false, null, [], {}, Vector2.ONE]:
		assert_null(ProgramSchema.integral(bad), "should reject %s" % str(bad))


func test_limits_match_the_specification() -> void:
	assert_eq(ProgramSchema.REPEAT_MIN, 2)
	assert_eq(ProgramSchema.REPEAT_MAX, 9)
	assert_eq(ProgramSchema.MAX_DEPTH, 2, "no nested Repeat in v1")
	assert_eq(ProgramSchema.COUNT_POLICY_ALL_NODES, "all_nodes")


# ---------------------------------------------------------------- BlockNode --

func test_factories_and_classification() -> void:
	var move: BlockNode = BlockNode.primitive("a", "forward")
	assert_true(move.is_primitive())
	assert_false(move.is_repeat())
	assert_eq(move.command_type(), SimCommand.Type.FORWARD)
	assert_eq(move.count, 0)
	var loop: BlockNode = BlockNode.repeat("r", 3, [move] as Array[BlockNode])
	assert_true(loop.is_repeat())
	assert_false(loop.is_primitive())
	assert_eq(loop.command_type(), -1, "a Repeat is not a primitive command")
	assert_eq(loop.count, 3)
	assert_eq(loop.body.size(), 1)
	assert_eq(BlockNode.primitive("x", "turn_left").command_type(), SimCommand.Type.TURN_LEFT)
	assert_eq(BlockNode.primitive("x", "turn_right").command_type(), SimCommand.Type.TURN_RIGHT)
	assert_eq(BlockNode.primitive("x", "jump").command_type(), -1)


func test_duplicate_is_deep_and_independent() -> void:
	var original: Program = P.program("2[FR]L")
	var copy: Program = original.duplicate_tree()
	assert_true(original.equals(copy))
	copy.blocks[0].body[0].id = "changed"
	copy.blocks[0].count = 9
	copy.blocks.append(BlockNode.primitive("extra", "forward"))
	assert_eq(original.blocks[0].body[0].id, "b2", "original untouched")
	assert_eq(original.blocks[0].count, 2)
	assert_eq(original.blocks.size(), 2)
	assert_false(original.equals(copy))


func test_equals_detects_every_kind_of_difference() -> void:
	var base: Program = P.program("2[FR]L")
	var cases: Dictionary = {}
	var different_id: Program = base.duplicate_tree()
	different_id.blocks[1].id = "other"
	cases["id"] = different_id
	var different_type: Program = base.duplicate_tree()
	different_type.blocks[1].type = "turn_right"
	cases["type"] = different_type
	var different_count: Program = base.duplicate_tree()
	different_count.blocks[0].count = 3
	cases["count"] = different_count
	var different_order: Program = base.duplicate_tree()
	different_order.blocks.reverse()
	cases["order"] = different_order
	var different_body: Program = base.duplicate_tree()
	different_body.blocks[0].body.remove_at(0)
	cases["body size"] = different_body
	var different_mission: Program = base.duplicate_tree()
	different_mission.mission_id = "elsewhere"
	cases["mission"] = different_mission
	var different_version: Program = base.duplicate_tree()
	different_version.schema_version = 2
	cases["version"] = different_version
	var shorter: Program = base.duplicate_tree()
	shorter.blocks.pop_back()
	cases["length"] = shorter
	for name: String in cases:
		assert_false(base.equals(cases[name]), "differs by %s" % name)
	assert_true(base.equals(base.duplicate_tree()))
	assert_false(base.equals(null))


func test_to_dict_shapes() -> void:
	var move: Dictionary = BlockNode.primitive("a", "forward").to_dict()
	assert_eq(move, {"id": "a", "t": "forward"}, "a primitive carries only id and t")
	var empty_loop: Dictionary = BlockNode.repeat("r", 3).to_dict()
	assert_eq(empty_loop, {"id": "r", "t": "repeat", "n": 3, "body": []})
	var loop: Dictionary = BlockNode.repeat("r", 2, [BlockNode.primitive("a", "turn_left")] as Array[BlockNode]).to_dict()
	assert_eq(loop, {"id": "r", "t": "repeat", "n": 2, "body": [{"id": "a", "t": "turn_left"}]})


func test_corrupt_cyclic_tree_does_not_hang_copy_equals_or_export() -> void:
	var loop: BlockNode = BlockNode.repeat("r", 2)
	loop.body.append(loop)  # a block that contains itself
	var copy: BlockNode = loop.duplicate_tree()
	assert_not_null(copy, "duplicate_tree terminates")
	assert_true(loop.equals(loop), "equals terminates")
	var as_dict: Dictionary = loop.to_dict()
	assert_eq(as_dict["id"], "r", "to_dict terminates")
	loop.body.clear()  # break the cycle so the objects can be freed


# ------------------------------------------------------------------ Program --

func test_to_dict_matches_the_documented_format() -> void:
	var program: Program = P.program("F2[RL]")
	assert_eq(program.to_dict(), {
		"schema_version": 1,
		"mission": "test_mission",
		"blocks": [
			{"id": "b1", "t": "forward"},
			{"id": "b2", "t": "repeat", "n": 2, "body": [
				{"id": "b3", "t": "turn_right"},
				{"id": "b4", "t": "turn_left"},
			]},
		],
	})


func test_dict_round_trip_is_lossless() -> void:
	for text: String in ["F", "FRFL", "4[FRFL]", "F2[RL]L", "2[F]3[R]"]:
		var program: Program = P.program(text)
		var again: ProgramParser.ParseResult = ProgramParser.parse(program.to_dict())
		assert_true(again.is_ok(), text)
		assert_true(program.equals(again.program), "round trip of '%s'" % text)


func test_json_text_round_trip_is_lossless() -> void:
	# JSON turns every number into a float on the way back; the parser must cope.
	var program: Program = P.program("2[FRFL]3[F]")
	var text: String = JSON.stringify(program.to_dict())
	var again: ProgramParser.ParseResult = ProgramParser.parse(JSON.parse_string(text))
	assert_true(again.is_ok(), ", ".join(again.report.describe_all()))
	assert_true(program.equals(again.program))


func test_find_block() -> void:
	var program: Program = P.program("F2[RL]")
	assert_eq(program.find_block("b1").type, "forward")
	assert_eq(program.find_block("b2").type, "repeat")
	assert_eq(program.find_block("b4").type, "turn_left", "found inside a Repeat")
	assert_null(program.find_block("nope"))
	assert_null(program.find_block(""))


func test_find_block_returns_the_first_of_duplicate_ids_in_program_order() -> void:
	var program: Program = Program.new()
	program.blocks.append(BlockNode.repeat("r", 2, [BlockNode.primitive("dup", "forward")] as Array[BlockNode]))
	program.blocks.append(BlockNode.primitive("dup", "turn_left"))
	assert_eq(program.find_block("dup").type, "forward")


func test_find_block_terminates_on_a_cyclic_tree() -> void:
	var loop: BlockNode = BlockNode.repeat("r", 2)
	loop.body.append(loop)
	var program := Program.new()
	program.blocks.append(loop)
	assert_null(program.find_block("missing"))
	loop.body.clear()


# ------------------------------------------------------------ ProgramMetrics --

func test_count_blocks_counts_every_node() -> void:
	assert_eq(ProgramMetrics.count_blocks(P.program("FRFL").blocks), 4)
	assert_eq(ProgramMetrics.count_blocks(P.program("4[FRFL]").blocks), 5, "repeat + 4 children (Mission 4 reference)")
	assert_eq(ProgramMetrics.count_blocks(P.program("F2[RL]3[F]").blocks), 1 + 3 + 2)
	assert_eq(ProgramMetrics.count_blocks(P.program("3[]").blocks), 1, "an empty Repeat still counts")
	assert_eq(ProgramMetrics.count_blocks([] as Array[BlockNode]), 0)


func test_count_blocks_is_capped_not_unbounded() -> void:
	var blocks: Array[BlockNode] = []
	for i: int in 500:
		blocks.append(BlockNode.primitive("b%d" % i, "forward"))
	assert_eq(ProgramMetrics.count_blocks(blocks), ProgramSchema.MAX_TREE_NODES + 1)


func test_count_blocks_terminates_on_a_cyclic_tree() -> void:
	var loop: BlockNode = BlockNode.repeat("r", 2)
	loop.body.append(loop)
	var blocks: Array[BlockNode] = [loop]
	assert_gt(ProgramMetrics.count_blocks(blocks), ProgramSchema.MAX_TREE_NODES)
	loop.body.clear()


func test_count_primitives_expands_repeats() -> void:
	assert_eq(ProgramMetrics.count_primitives(P.program("FFF").blocks), 3)
	assert_eq(ProgramMetrics.count_primitives(P.program("4[FRFL]").blocks), 16)
	assert_eq(ProgramMetrics.count_primitives(P.program("2[F]3[F]").blocks), 5)
	assert_eq(ProgramMetrics.count_primitives(P.program("F2[RL]").blocks), 5)
	assert_eq(ProgramMetrics.count_primitives(P.program("5[]").blocks), 0)
	assert_eq(ProgramMetrics.count_primitives([] as Array[BlockNode]), 0)


func test_count_primitives_is_capped_just_above_the_command_limit() -> void:
	var rules: ProgramRules = P.rules(P.ALL_BLOCKS, 64)
	var text: String = "9[RRRRRRR]".repeat(8)  # 504 primitives in 64 blocks
	var program: Program = P.program(text)
	assert_true(ProgramValidator.validate(program, rules).is_valid())
	assert_eq(ProgramMetrics.count_primitives(program.blocks), SimConst.MAX_PRIMITIVE_COMMANDS + 1)


func test_count_primitives_survives_absurd_counts() -> void:
	var loop: BlockNode = BlockNode.repeat("r", 2000000000, [BlockNode.primitive("a", "forward")] as Array[BlockNode])
	var blocks: Array[BlockNode] = [loop]
	assert_eq(ProgramMetrics.count_primitives(blocks), SimConst.MAX_PRIMITIVE_COMMANDS + 1)


func test_count_primitives_ignores_unknown_blocks() -> void:
	var blocks: Array[BlockNode] = [BlockNode.primitive("a", "jump"), BlockNode.primitive("b", "forward")]
	assert_eq(ProgramMetrics.count_primitives(blocks), 1)


func test_max_depth() -> void:
	assert_eq(ProgramMetrics.max_depth([] as Array[BlockNode]), 0)
	assert_eq(ProgramMetrics.max_depth(P.program("FRF").blocks), 1)
	assert_eq(ProgramMetrics.max_depth(P.program("F2[RL]").blocks), 2)
	assert_eq(ProgramMetrics.max_depth(P.program("3[]").blocks), 1, "an empty body adds no level")
