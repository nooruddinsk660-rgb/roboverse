extends GutTest
## ProgramParser: structural parsing of untrusted data, and hostile-input safety.

const P = preload("res://tests/support/program_text.gd")


func _parse(raw: Variant) -> ProgramParser.ParseResult:
	return ProgramParser.parse(raw)


func _assert_rejected(raw: Variant, code: int, label: String = "") -> ProgramParser.ParseResult:
	var result: ProgramParser.ParseResult = _parse(raw)
	assert_false(result.is_ok(), "%s should be rejected" % label)
	assert_null(result.program, "%s: a rejected parse returns no program" % label)
	assert_true(result.report.has_code(code),
		"%s: expected %s but got %s" % [label, ProgramIssue.id_of(code), ", ".join(result.report.describe_all())])
	return result


## A valid one-block program dictionary to mutate.
func _base() -> Dictionary:
	return {"schema_version": 1, "mission": "m", "blocks": [{"id": "a", "t": "forward"}]}


# ------------------------------------------------------------------ success --

func test_parses_a_valid_program() -> void:
	var result: ProgramParser.ParseResult = _parse(P.dict("F2[RL]"))
	assert_true(result.is_ok(), ", ".join(result.report.describe_all()))
	var program: Program = result.program
	assert_eq(program.schema_version, 1)
	assert_eq(program.mission_id, "test_mission")
	assert_eq(program.blocks.size(), 2)
	assert_eq(program.blocks[1].type, "repeat")
	assert_eq(program.blocks[1].count, 2)
	assert_eq(program.blocks[1].body.size(), 2)
	assert_eq(program.blocks[1].body[1].id, "b4")


func test_accepts_an_empty_block_list_for_the_validator_to_judge() -> void:
	var raw: Dictionary = _base()
	raw["blocks"] = []
	var result: ProgramParser.ParseResult = _parse(raw)
	assert_true(result.is_ok(), "emptiness is a validation rule, not a structure error")
	assert_eq(result.program.blocks.size(), 0)


func test_float_numbers_from_json_are_accepted() -> void:
	var raw: Dictionary = {"schema_version": 1.0, "mission": "m", "blocks": [
		{"id": "r", "t": "repeat", "n": 4.0, "body": [{"id": "a", "t": "forward"}]},
	]}
	var result: ProgramParser.ParseResult = _parse(raw)
	assert_true(result.is_ok())
	assert_eq(result.program.blocks[0].count, 4)
	assert_typeof(result.program.blocks[0].count, TYPE_INT)


func test_accepts_unknown_types_and_wild_counts_for_the_validator() -> void:
	var raw: Dictionary = _base()
	raw["blocks"] = [
		{"id": "a", "t": "jump"},
		{"id": "b", "t": "repeat", "n": -7, "body": []},
		{"id": "c", "t": "repeat", "n": 4000000, "body": []},
	]
	var result: ProgramParser.ParseResult = _parse(raw)
	assert_true(result.is_ok(), "structurally fine; semantic rules belong to the validator")
	assert_eq(result.program.blocks[0].type, "jump")
	assert_eq(result.program.blocks[1].count, -7)
	assert_eq(result.program.blocks[2].count, 4000000)


func test_repeat_blocks_must_carry_n_and_body() -> void:
	var raw: Dictionary = _base()
	raw["blocks"] = [{"id": "r", "t": "repeat", "body": []}]
	var result: ProgramParser.ParseResult = _assert_rejected(raw, ProgramIssue.Code.MISSING_FIELD, "repeat without n")
	assert_true(result.report.first().detail.contains("'n'"))
	assert_eq(result.report.first().block_id, "r")
	raw["blocks"] = [{"id": "r", "t": "repeat", "n": 3}]
	result = _assert_rejected(raw, ProgramIssue.Code.MISSING_FIELD, "repeat without body")
	assert_true(result.report.first().detail.contains("'body'"))
	raw["blocks"] = [{"id": "r", "t": "repeat"}]
	result = _assert_rejected(raw, ProgramIssue.Code.MISSING_FIELD, "repeat with neither")
	assert_eq(result.report.issues.size(), 2, "both missing fields are reported")


func test_primitive_blocks_must_not_carry_n_or_body() -> void:
	for type_id: String in ["forward", "turn_left", "turn_right"]:
		var raw: Dictionary = _base()
		raw["blocks"] = [{"id": "a", "t": type_id, "n": 3}]
		_assert_rejected(raw, ProgramIssue.Code.UNEXPECTED_COUNT, "%s with n" % type_id)
		raw["blocks"] = [{"id": "a", "t": type_id, "n": 0}]
		_assert_rejected(raw, ProgramIssue.Code.UNEXPECTED_COUNT, "%s with n=0 (even zero is not allowed)" % type_id)
		raw["blocks"] = [{"id": "a", "t": type_id, "body": []}]
		_assert_rejected(raw, ProgramIssue.Code.INVALID_CONTAINER, "%s with an empty body" % type_id)
		raw["blocks"] = [{"id": "a", "t": type_id, "body": [{"id": "b", "t": "forward"}]}]
		_assert_rejected(raw, ProgramIssue.Code.INVALID_CONTAINER, "%s with children" % type_id)


func test_parse_does_not_modify_its_input() -> void:
	var raw: Dictionary = P.dict("2[FR]L")
	var before: Dictionary = raw.duplicate(true)
	_parse(raw)
	assert_eq(raw, before)


func test_parsed_program_does_not_alias_the_input() -> void:
	var raw: Dictionary = P.dict("2[FR]")
	var program: Program = _parse(raw).program
	(raw["blocks"] as Array)[0]["n"] = 9
	(raw["blocks"] as Array)[0]["body"][0]["id"] = "changed"
	assert_eq(program.blocks[0].count, 2)
	assert_eq(program.blocks[0].body[0].id, "b2")


# ---------------------------------------------------------------- top level --

func test_rejects_non_objects() -> void:
	for raw: Variant in [null, 5, "text", [], true, 1.5, Vector2.ONE, PackedStringArray()]:
		_assert_rejected(raw, ProgramIssue.Code.NOT_AN_OBJECT, str(raw))


func test_rejects_missing_top_level_fields() -> void:
	for key: String in ["schema_version", "mission", "blocks"]:
		var raw: Dictionary = _base()
		raw.erase(key)
		var result: ProgramParser.ParseResult = _assert_rejected(raw, ProgramIssue.Code.MISSING_FIELD, "missing " + key)
		assert_true(result.report.first().detail.contains(key))


func test_rejects_unknown_top_level_fields() -> void:
	var raw: Dictionary = _base()
	raw["extra"] = 1
	var result: ProgramParser.ParseResult = _assert_rejected(raw, ProgramIssue.Code.UNKNOWN_FIELD, "extra field")
	assert_true(result.report.first().detail.contains("extra"))


func test_rejects_non_string_keys() -> void:
	var raw: Dictionary = _base()
	raw[7] = "seven"
	_assert_rejected(raw, ProgramIssue.Code.UNKNOWN_FIELD, "integer key")


func test_rejects_wrong_top_level_types() -> void:
	var raw: Dictionary = _base()
	raw["mission"] = 5
	_assert_rejected(raw, ProgramIssue.Code.WRONG_FIELD_TYPE, "mission as number")
	raw = _base()
	raw["blocks"] = "not a list"
	_assert_rejected(raw, ProgramIssue.Code.WRONG_FIELD_TYPE, "blocks as text")
	raw = _base()
	raw["schema_version"] = "1"
	_assert_rejected(raw, ProgramIssue.Code.WRONG_FIELD_TYPE, "version as text")
	raw = _base()
	raw["schema_version"] = 1.5
	_assert_rejected(raw, ProgramIssue.Code.WRONG_FIELD_TYPE, "fractional version")


func test_rejects_unsupported_schema_versions_without_reading_further() -> void:
	for version: int in [0, 2, 99, -1]:
		var raw: Dictionary = _base()
		raw["schema_version"] = version
		raw["blocks"] = "garbage that would otherwise be reported"
		var result: ProgramParser.ParseResult = _assert_rejected(raw, ProgramIssue.Code.UNSUPPORTED_SCHEMA_VERSION, "version %d" % version)
		assert_eq(result.report.issues.size(), 1, "stops at the version: the block layout may differ")


# ------------------------------------------------------------------- blocks --

func test_rejects_malformed_blocks() -> void:
	for bad_block: Variant in [null, 5, "forward", [], true]:
		var raw: Dictionary = _base()
		raw["blocks"] = [bad_block]
		_assert_rejected(raw, ProgramIssue.Code.NOT_AN_OBJECT, "block " + str(bad_block))


func test_rejects_missing_block_fields_and_attaches_the_block_id() -> void:
	var raw: Dictionary = _base()
	raw["blocks"] = [{"t": "forward"}]
	var result: ProgramParser.ParseResult = _assert_rejected(raw, ProgramIssue.Code.MISSING_FIELD, "no id")
	assert_true(result.report.first().detail.contains("id"))
	raw["blocks"] = [{"id": "lonely"}]
	result = _assert_rejected(raw, ProgramIssue.Code.MISSING_FIELD, "no t")
	assert_eq(result.report.first().block_id, "lonely")


func test_rejects_wrong_block_field_types() -> void:
	var cases: Array = [
		[{"id": 5, "t": "forward"}, "id as number"],
		[{"id": "a", "t": 5}, "t as number"],
		[{"id": "a", "t": "repeat", "n": "4", "body": []}, "n as text"],
		[{"id": "a", "t": "repeat", "n": 4.5, "body": []}, "n fractional"],
		[{"id": "a", "t": "repeat", "n": true, "body": []}, "n as bool"],
		[{"id": "a", "t": "repeat", "n": NAN, "body": []}, "n NaN"],
		[{"id": "a", "t": "repeat", "n": INF, "body": []}, "n infinite"],
		[{"id": "a", "t": "repeat", "n": 1.0e12, "body": []}, "n absurdly large"],
		[{"id": "a", "t": "repeat", "n": 2, "body": "oops"}, "body as text"],
		[{"id": "a", "t": "repeat", "n": 2, "body": {}}, "body as object"],
		[{"id": "a", "t": null}, "t null"],
	]
	for c: Array in cases:
		var raw: Dictionary = _base()
		raw["blocks"] = [c[0]]
		_assert_rejected(raw, ProgramIssue.Code.WRONG_FIELD_TYPE, c[1])


func test_rejects_unknown_block_fields() -> void:
	var raw: Dictionary = _base()
	raw["blocks"] = [{"id": "a", "t": "forward", "speed": 9}]
	var result: ProgramParser.ParseResult = _assert_rejected(raw, ProgramIssue.Code.UNKNOWN_FIELD, "extra block field")
	assert_eq(result.report.first().block_id, "a")
	assert_true(result.report.first().detail.contains("speed"))


func test_reports_every_problem_in_one_pass() -> void:
	var raw: Dictionary = _base()
	raw["blocks"] = [
		{"id": 1, "t": "forward"},
		{"id": "b", "t": 2},
		{"id": "c", "t": "forward", "colour": "red"},
		7,
	]
	var result: ProgramParser.ParseResult = _parse(raw)
	assert_false(result.is_ok())
	assert_gte(result.report.issues.size(), 4)


func test_rejects_bad_blocks_nested_in_a_repeat() -> void:
	var raw: Dictionary = _base()
	raw["blocks"] = [{"id": "r", "t": "repeat", "n": 2, "body": [{"id": "x"}]}]
	var result: ProgramParser.ParseResult = _assert_rejected(raw, ProgramIssue.Code.MISSING_FIELD, "bad child")
	assert_null(result.program)


# ------------------------------------------------------- hostile-input safety --

func test_stops_reading_at_the_block_limit() -> void:
	var raw: Dictionary = _base()
	var blocks: Array = []
	for i: int in ProgramSchema.MAX_TREE_NODES + 1:
		blocks.append({"id": "b%d" % i, "t": "forward"})
	raw["blocks"] = blocks
	var result: ProgramParser.ParseResult = _assert_rejected(raw, ProgramIssue.Code.TREE_TOO_LARGE, "65 blocks")
	assert_eq(result.report.issues.size(), 1)


func test_exactly_the_block_limit_is_accepted() -> void:
	var raw: Dictionary = _base()
	var blocks: Array = []
	for i: int in ProgramSchema.MAX_TREE_NODES:
		blocks.append({"id": "b%d" % i, "t": "forward"})
	raw["blocks"] = blocks
	var result: ProgramParser.ParseResult = _parse(raw)
	assert_true(result.is_ok())
	assert_eq(result.program.blocks.size(), 64)


func test_a_huge_block_list_is_rejected_quickly() -> void:
	var raw: Dictionary = _base()
	var blocks: Array = []
	for i: int in 200000:
		blocks.append({"id": "b", "t": "forward"})
	raw["blocks"] = blocks
	var started: int = Time.get_ticks_msec()
	var result: ProgramParser.ParseResult = _assert_rejected(raw, ProgramIssue.Code.TREE_TOO_LARGE, "200000 blocks")
	var elapsed: int = Time.get_ticks_msec() - started
	assert_lt(elapsed, 1000, "parsing stopped at the limit instead of reading everything (%d ms)" % elapsed)
	assert_eq(result.report.issues.size(), 1)


func test_nodes_inside_repeat_bodies_count_toward_the_limit() -> void:
	var raw: Dictionary = _base()
	var body: Array = []
	for i: int in 70:
		body.append({"id": "c%d" % i, "t": "forward"})
	raw["blocks"] = [{"id": "r", "t": "repeat", "n": 2, "body": body}]
	_assert_rejected(raw, ProgramIssue.Code.TREE_TOO_LARGE, "oversized body")


func test_nesting_beyond_the_language_depth_is_rejected() -> void:
	var raw: Dictionary = _base()
	raw["blocks"] = [{"id": "outer", "t": "repeat", "n": 2, "body": [
		{"id": "inner", "t": "repeat", "n": 2, "body": [{"id": "leaf", "t": "forward"}]},
	]}]
	var result: ProgramParser.ParseResult = _assert_rejected(raw, ProgramIssue.Code.TOO_DEEP, "repeat in repeat")
	assert_eq(result.report.first().block_id, "inner")


func test_extremely_deep_nesting_terminates_cleanly() -> void:
	var node: Dictionary = {"id": "leaf", "t": "forward"}
	for i: int in 500:
		node = {"id": "n%d" % i, "t": "repeat", "n": 2, "body": [node]}
	var raw: Dictionary = _base()
	raw["blocks"] = [node]
	_assert_rejected(raw, ProgramIssue.Code.TOO_DEEP, "500 levels")


func test_a_self_referencing_dictionary_terminates() -> void:
	var loop: Dictionary = {"id": "loop", "t": "repeat", "n": 2}
	loop["body"] = [loop]
	var raw: Dictionary = _base()
	raw["blocks"] = [loop]
	_assert_rejected(raw, ProgramIssue.Code.TOO_DEEP, "cyclic data")
	loop.erase("body")  # break the cycle so the memory can be released


func test_a_list_that_contains_itself_terminates() -> void:
	var blocks: Array = []
	blocks.append(blocks)
	var raw: Dictionary = _base()
	raw["blocks"] = blocks
	_assert_rejected(raw, ProgramIssue.Code.NOT_AN_OBJECT, "self-containing list")
	blocks.clear()


func test_very_long_strings_are_accepted_structurally() -> void:
	# Length limits on ids are a validator rule; the parser just must not choke.
	var raw: Dictionary = _base()
	raw["blocks"] = [{"id": "x".repeat(100000), "t": "forward"}]
	var result: ProgramParser.ParseResult = _parse(raw)
	assert_true(result.is_ok())
	assert_false(ProgramSchema.is_valid_id(result.program.blocks[0].id))


func test_text_that_looks_like_code_is_just_text() -> void:
	var raw: Dictionary = _base()
	raw["mission"] = "OS.crash()"
	raw["blocks"] = [{"id": "a", "t": "forward; OS.kill(0)"}]
	var result: ProgramParser.ParseResult = _parse(raw)
	assert_true(result.is_ok(), "nothing is ever evaluated")
	assert_eq(result.program.blocks[0].type, "forward; OS.kill(0)")
	assert_false(ProgramSchema.is_known_type(result.program.blocks[0].type), "and the validator will reject it")
