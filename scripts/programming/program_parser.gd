class_name ProgramParser
extends RefCounted
## Turns untrusted data (a save file, a mission file, the editor's export) into
## a typed Program, or reports exactly why it cannot.
##
## The parser checks STRUCTURE only: right keys, right types, the right shape
## for each known block type (a Repeat has "n" and "body", a primitive has
## neither), bounded size and depth. It deliberately accepts unknown block types
## and out-of-range counts so the validator can report them against the
## mission's rules. Nothing here evaluates data as code; it only reads fields.
##
## Safety bounds: at most ProgramSchema.MAX_TREE_NODES blocks are ever read
## (parsing stops there), and recursion never exceeds ProgramSchema.MAX_DEPTH,
## so hostile input (huge arrays, self-referencing dictionaries) is rejected
## quickly instead of exhausting time or memory.

const _TOP_KEYS: Array[String] = [
	ProgramSchema.KEY_SCHEMA_VERSION, ProgramSchema.KEY_MISSION, ProgramSchema.KEY_BLOCKS,
]
const _BLOCK_KEYS: Array[String] = [
	ProgramSchema.KEY_ID, ProgramSchema.KEY_TYPE, ProgramSchema.KEY_COUNT, ProgramSchema.KEY_BODY,
]


## Result of [method parse]. `program` is null whenever `report` has issues.
class ParseResult extends RefCounted:
	var program: Program = null
	var report: ValidationReport = ValidationReport.new()

	func is_ok() -> bool:
		return program != null and report.is_valid()


## Counts blocks read so far and remembers when the limit was hit.
class _Budget extends RefCounted:
	var nodes: int = 0
	var exhausted: bool = false


static func parse(raw: Variant) -> ParseResult:
	var result := ParseResult.new()
	var report: ValidationReport = result.report
	if typeof(raw) != TYPE_DICTIONARY:
		report.add(ProgramIssue.Code.NOT_AN_OBJECT, "", "a program must be an object")
		return result
	var data: Dictionary = raw

	for key: Variant in data.keys():
		if typeof(key) != TYPE_STRING or not _TOP_KEYS.has(key):
			report.add(ProgramIssue.Code.UNKNOWN_FIELD, "", "program field '%s'" % str(key))

	var version: int = 0
	if not data.has(ProgramSchema.KEY_SCHEMA_VERSION):
		report.add(ProgramIssue.Code.MISSING_FIELD, "", ProgramSchema.KEY_SCHEMA_VERSION)
	else:
		var parsed_version: Variant = ProgramSchema.integral(data[ProgramSchema.KEY_SCHEMA_VERSION])
		if parsed_version == null:
			report.add(ProgramIssue.Code.WRONG_FIELD_TYPE, "", "%s must be a whole number" % ProgramSchema.KEY_SCHEMA_VERSION)
		elif int(parsed_version) != ProgramSchema.VERSION:
			# The block layout may differ in another version, so stop here.
			report.add(ProgramIssue.Code.UNSUPPORTED_SCHEMA_VERSION, "", "version %d" % int(parsed_version))
			return result
		else:
			version = int(parsed_version)

	var mission_id: String = ""
	if not data.has(ProgramSchema.KEY_MISSION):
		report.add(ProgramIssue.Code.MISSING_FIELD, "", ProgramSchema.KEY_MISSION)
	elif typeof(data[ProgramSchema.KEY_MISSION]) != TYPE_STRING:
		report.add(ProgramIssue.Code.WRONG_FIELD_TYPE, "", "%s must be text" % ProgramSchema.KEY_MISSION)
	else:
		mission_id = data[ProgramSchema.KEY_MISSION]

	var raw_blocks: Array = []
	if not data.has(ProgramSchema.KEY_BLOCKS):
		report.add(ProgramIssue.Code.MISSING_FIELD, "", ProgramSchema.KEY_BLOCKS)
	elif typeof(data[ProgramSchema.KEY_BLOCKS]) != TYPE_ARRAY:
		report.add(ProgramIssue.Code.WRONG_FIELD_TYPE, "", "%s must be a list" % ProgramSchema.KEY_BLOCKS)
	else:
		raw_blocks = data[ProgramSchema.KEY_BLOCKS]

	if not report.is_valid():
		return result

	var program := Program.new()
	program.schema_version = version
	program.mission_id = mission_id
	_parse_blocks(raw_blocks, 1, program.blocks, _Budget.new(), report)
	if report.is_valid():
		result.program = program
	return result


static func _parse_blocks(raw_blocks: Array, depth: int, out: Array[BlockNode], budget: _Budget, report: ValidationReport) -> void:
	for raw_block: Variant in raw_blocks:
		if budget.exhausted:
			return
		budget.nodes += 1
		if budget.nodes > ProgramSchema.MAX_TREE_NODES:
			budget.exhausted = true
			report.add(ProgramIssue.Code.TREE_TOO_LARGE, "", "more than %d blocks" % ProgramSchema.MAX_TREE_NODES)
			return
		var node: BlockNode = _parse_block(raw_block, depth, budget, report)
		if node != null:
			out.append(node)


static func _parse_block(raw_block: Variant, depth: int, budget: _Budget, report: ValidationReport) -> BlockNode:
	if typeof(raw_block) != TYPE_DICTIONARY:
		report.add(ProgramIssue.Code.NOT_AN_OBJECT, "", "a block must be an object")
		return null
	var data: Dictionary = raw_block

	var block_id: String = ""
	var id_ok: bool = false
	if not data.has(ProgramSchema.KEY_ID):
		report.add(ProgramIssue.Code.MISSING_FIELD, "", "block field '%s'" % ProgramSchema.KEY_ID)
	elif typeof(data[ProgramSchema.KEY_ID]) != TYPE_STRING:
		report.add(ProgramIssue.Code.WRONG_FIELD_TYPE, "", "block %s must be text" % ProgramSchema.KEY_ID)
	else:
		block_id = data[ProgramSchema.KEY_ID]
		id_ok = true

	for key: Variant in data.keys():
		if typeof(key) != TYPE_STRING or not _BLOCK_KEYS.has(key):
			report.add(ProgramIssue.Code.UNKNOWN_FIELD, block_id, "block field '%s'" % str(key))

	var block_type: String = ""
	var type_ok: bool = false
	if not data.has(ProgramSchema.KEY_TYPE):
		report.add(ProgramIssue.Code.MISSING_FIELD, block_id, "block field '%s'" % ProgramSchema.KEY_TYPE)
	elif typeof(data[ProgramSchema.KEY_TYPE]) != TYPE_STRING:
		report.add(ProgramIssue.Code.WRONG_FIELD_TYPE, block_id, "block %s must be text" % ProgramSchema.KEY_TYPE)
	else:
		block_type = data[ProgramSchema.KEY_TYPE]
		type_ok = true

	var count: int = 0
	var count_ok: bool = true
	if data.has(ProgramSchema.KEY_COUNT):
		var parsed_count: Variant = ProgramSchema.integral(data[ProgramSchema.KEY_COUNT])
		if parsed_count == null:
			count_ok = false
			report.add(ProgramIssue.Code.WRONG_FIELD_TYPE, block_id, "block %s must be a whole number" % ProgramSchema.KEY_COUNT)
		else:
			count = int(parsed_count)

	var raw_body: Array = []
	var body_ok: bool = true
	if data.has(ProgramSchema.KEY_BODY):
		if typeof(data[ProgramSchema.KEY_BODY]) != TYPE_ARRAY:
			body_ok = false
			report.add(ProgramIssue.Code.WRONG_FIELD_TYPE, block_id, "block %s must be a list" % ProgramSchema.KEY_BODY)
		else:
			raw_body = data[ProgramSchema.KEY_BODY]

	# Shape rules for the known block types. A Repeat always carries "n" and
	# "body"; a primitive carries neither. Unknown types are left to the validator.
	var shape_ok: bool = true
	if type_ok and block_type == ProgramSchema.TYPE_REPEAT:
		if not data.has(ProgramSchema.KEY_COUNT):
			shape_ok = false
			report.add(ProgramIssue.Code.MISSING_FIELD, block_id, "repeat blocks need '%s'" % ProgramSchema.KEY_COUNT)
		if not data.has(ProgramSchema.KEY_BODY):
			shape_ok = false
			report.add(ProgramIssue.Code.MISSING_FIELD, block_id, "repeat blocks need '%s'" % ProgramSchema.KEY_BODY)
	elif type_ok and ProgramSchema.is_primitive_type(block_type):
		if data.has(ProgramSchema.KEY_COUNT):
			shape_ok = false
			report.add(ProgramIssue.Code.UNEXPECTED_COUNT, block_id, "only Repeat blocks have '%s'" % ProgramSchema.KEY_COUNT)
		if data.has(ProgramSchema.KEY_BODY):
			shape_ok = false
			report.add(ProgramIssue.Code.INVALID_CONTAINER, block_id, "only Repeat blocks have '%s'" % ProgramSchema.KEY_BODY)

	if not (id_ok and type_ok and count_ok and body_ok and shape_ok):
		return null

	var node := BlockNode.new()
	node.id = block_id
	node.type = block_type
	node.count = count
	if not raw_body.is_empty():
		if depth >= ProgramSchema.MAX_DEPTH:
			report.add(ProgramIssue.Code.TOO_DEEP, block_id, "blocks nest deeper than %d levels" % ProgramSchema.MAX_DEPTH)
		else:
			_parse_blocks(raw_body, depth + 1, node.body, budget, report)
	return node
