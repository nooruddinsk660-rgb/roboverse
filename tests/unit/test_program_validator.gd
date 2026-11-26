extends GutTest
## ProgramValidator, ValidationReport and ProgramIssue.

const P = preload("res://tests/support/program_text.gd")

const Code = ProgramIssue.Code


func _check(program_text: String, rules: ProgramRules = null) -> ValidationReport:
	var program: Program = P.program(program_text)
	assert_not_null(program, "fixture '%s' parses" % program_text)
	return ProgramValidator.validate(program, rules if rules != null else P.rules())


func _assert_valid(program_text: String, rules: ProgramRules = null) -> void:
	var report: ValidationReport = _check(program_text, rules)
	assert_true(report.is_valid(), "'%s' should be valid but: %s" % [program_text, ", ".join(report.describe_all())])


func _assert_code(report: ValidationReport, code: int, label: String) -> void:
	assert_true(report.has_code(code), "%s: expected %s but got [%s]" % [label, ProgramIssue.id_of(code), ", ".join(report.describe_all())])


## A typed program built by hand, for shapes the parser would refuse (nesting, cycles, ...).
func _manual(blocks: Array[BlockNode], mission: String = P.MISSION) -> Program:
	var program := Program.new()
	program.mission_id = mission
	program.blocks = blocks
	return program


func _validate_manual(blocks: Array[BlockNode], rules: ProgramRules = null) -> ValidationReport:
	return ProgramValidator.validate(_manual(blocks), rules if rules != null else P.rules())


# -------------------------------------------------------------- valid programs --

func test_accepts_valid_programs() -> void:
	for text: String in ["F", "L", "R", "FRFL", "4[FRFL]", "2[F]3[F]", "F2[RL]F", "9[F]", "2[F]", "3[]F"]:
		_assert_valid(text)


func test_repeat_count_boundaries() -> void:
	_assert_valid("2[F]")
	_assert_valid("9[F]")
	for bad_count: int in [0, 1, 10, 11, 100, 2000000000, -1, -9]:
		var blocks: Array[BlockNode] = [BlockNode.repeat("r", bad_count, [BlockNode.primitive("a", "forward")] as Array[BlockNode])]
		var report: ValidationReport = _validate_manual(blocks)
		_assert_code(report, Code.REPEAT_COUNT_OUT_OF_RANGE, "n=%d" % bad_count)
		assert_eq(report.first().block_id, "r")


func test_mission_can_narrow_the_repeat_range() -> void:
	var rules: ProgramRules = ProgramRules.create(P.MISSION, P.ALL_BLOCKS, 12, 3, 5)
	_assert_valid("3[F]", rules)
	_assert_valid("5[F]", rules)
	_assert_code(_check("2[F]", rules), Code.REPEAT_COUNT_OUT_OF_RANGE, "n=2 below 3")
	_assert_code(_check("6[F]", rules), Code.REPEAT_COUNT_OUT_OF_RANGE, "n=6 above 5")


# --------------------------------------------------------------- program level --

func test_rejects_missing_program_or_rules() -> void:
	assert_true(ProgramValidator.validate(null, P.rules()).has_code(Code.NO_PROGRAM))
	assert_true(ProgramValidator.validate(P.program("F"), null).has_code(Code.NO_RULES))


func test_rejects_an_empty_program() -> void:
	var report: ValidationReport = _validate_manual([] as Array[BlockNode])
	_assert_code(report, Code.EMPTY_PROGRAM, "no blocks")
	assert_eq(report.issues.size(), 1)


func test_rejects_unsupported_schema_version() -> void:
	var program: Program = P.program("F")
	program.schema_version = 2
	_assert_code(ProgramValidator.validate(program, P.rules()), Code.UNSUPPORTED_SCHEMA_VERSION, "version 2")


func test_rejects_a_program_written_for_another_mission() -> void:
	var program: Program = P.program("F", "some_other_mission")
	var report: ValidationReport = ProgramValidator.validate(program, P.rules())
	_assert_code(report, Code.MISSION_MISMATCH, "wrong mission")
	assert_true(report.first().detail.contains("some_other_mission"))


# ------------------------------------------------------------------------ ids --

func test_rejects_invalid_ids() -> void:
	for bad_id: String in ["", "has space", "a/b", "é", "x".repeat(65)]:
		var report: ValidationReport = _validate_manual([BlockNode.primitive(bad_id, "forward")] as Array[BlockNode])
		_assert_code(report, Code.INVALID_ID, "id '%s'" % bad_id.left(12))


func test_rejects_duplicate_ids_anywhere_in_the_tree() -> void:
	var top_level: ValidationReport = _validate_manual([
		BlockNode.primitive("same", "forward"), BlockNode.primitive("same", "turn_left"),
	] as Array[BlockNode])
	_assert_code(top_level, Code.DUPLICATE_ID, "two top-level blocks")
	assert_eq(top_level.first().block_id, "same")

	var child_and_parent: ValidationReport = _validate_manual([
		BlockNode.repeat("same", 2, [BlockNode.primitive("a", "forward")] as Array[BlockNode]),
		BlockNode.primitive("same", "forward"),
	] as Array[BlockNode])
	_assert_code(child_and_parent, Code.DUPLICATE_ID, "repeat and a later block")

	var inside: ValidationReport = _validate_manual([
		BlockNode.primitive("x", "forward"),
		BlockNode.repeat("r", 2, [BlockNode.primitive("x", "forward")] as Array[BlockNode]),
	] as Array[BlockNode])
	_assert_code(inside, Code.DUPLICATE_ID, "top-level block and a child")

	var in_two_loops: ValidationReport = _validate_manual([
		BlockNode.repeat("r1", 2, [BlockNode.primitive("x", "forward")] as Array[BlockNode]),
		BlockNode.repeat("r2", 2, [BlockNode.primitive("x", "forward")] as Array[BlockNode]),
	] as Array[BlockNode])
	_assert_code(in_two_loops, Code.DUPLICATE_ID, "same child id in two loops")


func test_distinct_ids_are_fine_even_when_blocks_look_identical() -> void:
	_assert_valid("FFFF")
	_assert_valid("2[FF]2[FF]")


# --------------------------------------------------------------------- types --

func test_rejects_unknown_block_types() -> void:
	var report: ValidationReport = _validate_manual([BlockNode.primitive("a", "jump")] as Array[BlockNode])
	_assert_code(report, Code.UNKNOWN_BLOCK_TYPE, "jump")
	assert_false(report.has_code(Code.BLOCK_NOT_ALLOWED), "an unknown type is reported once, as unknown")
	_assert_code(_validate_manual([BlockNode.primitive("a", "")] as Array[BlockNode]), Code.UNKNOWN_BLOCK_TYPE, "empty type")
	_assert_code(_validate_manual([BlockNode.primitive("a", "Forward")] as Array[BlockNode]), Code.UNKNOWN_BLOCK_TYPE, "wrong case")


func test_rejects_blocks_the_mission_does_not_allow() -> void:
	var only_forward: ProgramRules = P.rules(["forward"] as Array[String])
	var report: ValidationReport = _check("FR", only_forward)
	_assert_code(report, Code.BLOCK_NOT_ALLOWED, "turn_right not allowed")
	assert_eq(report.first().block_id, "b2")
	assert_eq(report.issues.size(), 1, "only the offending block is reported")

	var no_loops: ProgramRules = P.rules(["forward", "turn_left", "turn_right"] as Array[String])
	var loop_report: ValidationReport = _check("2[F]", no_loops)
	_assert_code(loop_report, Code.BLOCK_NOT_ALLOWED, "repeat not allowed")
	assert_eq(loop_report.first().block_id, "b1")


func test_every_disallowed_block_is_listed() -> void:
	var only_forward: ProgramRules = P.rules(["forward"] as Array[String])
	var report: ValidationReport = _check("LRL", only_forward)
	assert_eq(report.codes(), [Code.BLOCK_NOT_ALLOWED, Code.BLOCK_NOT_ALLOWED, Code.BLOCK_NOT_ALLOWED] as Array[int])


# ----------------------------------------------------------- nesting and shape --

func test_rejects_nested_repeat() -> void:
	var inner: BlockNode = BlockNode.repeat("inner", 2)  # empty body keeps depth legal
	var report: ValidationReport = _validate_manual([BlockNode.repeat("outer", 2, [inner] as Array[BlockNode])] as Array[BlockNode])
	_assert_code(report, Code.NESTED_REPEAT, "repeat inside repeat")
	assert_eq(report.issues_for_block("inner").size(), 1)
	assert_eq(report.issues_for_block("outer").size(), 0)


func test_rejects_nesting_deeper_than_the_language_allows() -> void:
	var leaf: BlockNode = BlockNode.primitive("leaf", "forward")
	var inner: BlockNode = BlockNode.repeat("inner", 2, [leaf] as Array[BlockNode])
	var outer: BlockNode = BlockNode.repeat("outer", 2, [inner] as Array[BlockNode])
	var report: ValidationReport = _validate_manual([outer] as Array[BlockNode])
	_assert_code(report, Code.NESTED_REPEAT, "the inner repeat")
	_assert_code(report, Code.TOO_DEEP, "its body is a third level")
	assert_eq(report.issues_for_block("leaf").size(), 0, "validation does not descend past the depth limit")


func test_rejects_children_on_a_primitive() -> void:
	var move: BlockNode = BlockNode.primitive("a", "forward")
	move.body.append(BlockNode.primitive("hidden", "forward"))
	var report: ValidationReport = _validate_manual([move] as Array[BlockNode])
	_assert_code(report, Code.INVALID_CONTAINER, "forward with a body")
	assert_eq(report.issues_for_block("hidden").size(), 0, "the hidden child is not trusted or counted")


func test_rejects_a_count_on_a_primitive() -> void:
	var move: BlockNode = BlockNode.primitive("a", "turn_left")
	move.count = 3
	_assert_code(_validate_manual([move] as Array[BlockNode]), Code.UNEXPECTED_COUNT, "turn_left with n")


# ---------------------------------------------------------------- block limits --

func test_block_limit_uses_the_all_nodes_rule() -> void:
	var limit_five: ProgramRules = P.rules(P.ALL_BLOCKS, 5)
	_assert_valid("4[FRFL]", limit_five)
	var limit_four: ProgramRules = P.rules(P.ALL_BLOCKS, 4)
	var report: ValidationReport = _check("4[FRFL]", limit_four)
	_assert_code(report, Code.TOO_MANY_BLOCKS, "5 nodes against a limit of 4")
	assert_true(report.first().detail.contains("5"), "the message names the real count")


func test_block_limit_boundaries() -> void:
	var rules: ProgramRules = P.rules(P.ALL_BLOCKS, 12)
	_assert_valid("FFFFFFFFFFFF", rules)
	_assert_code(_check("FFFFFFFFFFFFF", rules), Code.TOO_MANY_BLOCKS, "13 blocks")


func test_an_unrolled_loop_costs_more_than_the_loop() -> void:
	# 16 flat blocks versus 5 nodes: the whole point of teaching Repeat.
	var mission_four: ProgramRules = P.rules(P.ALL_BLOCKS, 8)
	_assert_valid("4[FRFL]", mission_four)
	_assert_code(_check("FRFLFRFLFRFLFRFL", mission_four), Code.TOO_MANY_BLOCKS, "16 flat blocks")


func test_the_absolute_tree_size_bound_stops_validation_early() -> void:
	var blocks: Array[BlockNode] = []
	for i: int in 65:
		blocks.append(BlockNode.primitive("b%d" % i, "forward"))
	var report: ValidationReport = _validate_manual(blocks, P.rules(P.ALL_BLOCKS, 64))
	_assert_code(report, Code.TREE_TOO_LARGE, "65 blocks")
	assert_false(report.has_code(Code.TOO_MANY_BLOCKS), "reported once, as the structural bound")


func test_exactly_sixty_four_blocks_is_allowed_by_a_matching_mission() -> void:
	var blocks: Array[BlockNode] = []
	for i: int in 64:
		blocks.append(BlockNode.primitive("b%d" % i, "forward"))
	assert_true(_validate_manual(blocks, P.rules(P.ALL_BLOCKS, 64)).is_valid())


# ------------------------------------------------------------- corrupt structure --

func test_a_block_that_contains_itself_is_reported_not_followed() -> void:
	var loop: BlockNode = BlockNode.repeat("loop", 2)
	loop.body.append(loop)
	var report: ValidationReport = _validate_manual([loop] as Array[BlockNode])
	_assert_code(report, Code.STRUCTURE_CORRUPT, "cycle")
	loop.body.clear()


func test_the_same_block_object_used_twice_is_corrupt() -> void:
	var shared: BlockNode = BlockNode.primitive("shared", "forward")
	var report: ValidationReport = _validate_manual([shared, shared] as Array[BlockNode])
	_assert_code(report, Code.STRUCTURE_CORRUPT, "aliased block")


func test_an_empty_slot_in_the_block_list_is_corrupt() -> void:
	var blocks: Array[BlockNode] = [BlockNode.primitive("a", "forward"), null]
	_assert_code(_validate_manual(blocks), Code.STRUCTURE_CORRUPT, "null block")


# ------------------------------------------------------------------- reporting --

func test_all_problems_are_reported_together_with_block_ids() -> void:
	var bad_loop: BlockNode = BlockNode.repeat("loop", 50, [BlockNode.primitive("a", "jump")] as Array[BlockNode])
	var report: ValidationReport = _validate_manual([
		BlockNode.primitive("x", "forward"),
		BlockNode.primitive("x", "turn_left"),
		bad_loop,
	] as Array[BlockNode])
	_assert_code(report, Code.DUPLICATE_ID, "second x")
	_assert_code(report, Code.REPEAT_COUNT_OUT_OF_RANGE, "n=50")
	_assert_code(report, Code.UNKNOWN_BLOCK_TYPE, "jump")
	assert_eq(report.issues_for_block("loop").size(), 1)
	assert_eq(report.issues_for_block("a").size(), 1)


func test_report_is_capped() -> void:
	var blocks: Array[BlockNode] = []
	for i: int in 50:
		blocks.append(BlockNode.primitive("b%d" % i, "jump"))
	var report: ValidationReport = _validate_manual(blocks)
	assert_eq(report.issues.size(), ValidationReport.MAX_ISSUES)


func test_report_helpers() -> void:
	var report := ValidationReport.new()
	assert_true(report.is_valid())
	assert_null(report.first())
	assert_eq(report.codes(), [] as Array[int])
	report.add(Code.INVALID_ID, "blk", "detail text")
	report.add(Code.DUPLICATE_ID, "other")
	assert_false(report.is_valid())
	assert_eq(report.first().code, Code.INVALID_ID)
	assert_eq(report.codes(), [Code.INVALID_ID, Code.DUPLICATE_ID] as Array[int])
	assert_true(report.has_code(Code.DUPLICATE_ID))
	assert_false(report.has_code(Code.EMPTY_PROGRAM))
	assert_eq(report.issues_for_block("blk").size(), 1)
	assert_eq(report.issues_for_block("nobody").size(), 0)
	var lines: PackedStringArray = report.describe_all()
	assert_eq(lines.size(), 2)
	assert_true(lines[0].contains("invalid_id") and lines[0].contains("blk") and lines[0].contains("detail text"))


func test_every_issue_code_has_a_unique_stable_id() -> void:
	var seen: Dictionary = {}
	for value: int in ProgramIssue.Code.values():
		var id: String = ProgramIssue.id_of(value)
		assert_ne(id, "", "code %d has an id" % value)
		assert_false(seen.has(id), "id '%s' is unique" % id)
		seen[id] = true
	assert_eq(ProgramIssue.id_of(-1), "")
	assert_eq(ProgramIssue.id_of(999), "")


func test_validation_never_modifies_the_program() -> void:
	var program: Program = P.program("2[FR]L")
	var before: Program = program.duplicate_tree()
	ProgramValidator.validate(program, P.rules(["forward"] as Array[String], 2))
	assert_true(program.equals(before))


func test_validation_is_deterministic() -> void:
	var rules: ProgramRules = P.rules(["forward"] as Array[String], 3)
	var a: ValidationReport = _check("2[FRL]RL", rules)
	var b: ValidationReport = _check("2[FRL]RL", rules)
	assert_eq(a.describe_all(), b.describe_all())
