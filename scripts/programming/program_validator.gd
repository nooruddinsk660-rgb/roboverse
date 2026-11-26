class_name ProgramValidator
extends RefCounted
## Decides whether a typed Program may run under a mission's rules.
##
## This is the gate in front of the simulation: the interpreter re-runs it on
## every load, and nothing that fails it ever reaches the kernel.
##
## Checks (spec section 8): schema version, mission identity, non-empty,
## unique stable ids, known commands, mission-allowed commands, Repeat range,
## no nested Repeat, valid child containers, mission block limit (via the
## shared ProgramMetrics.count_blocks rule) and the absolute tree-size bound.
## Every problem found is reported, not just the first.
##
## The walk is bounded and cycle-safe, so it terminates on any input, including
## trees an editor bug has corrupted.


## Mutable state of one validation walk.
class _Walk extends RefCounted:
	var seen_ids: Dictionary = {}
	var visited: Dictionary = {}
	var nodes: int = 0
	var aborted: bool = false


static func validate(program: Program, rules: ProgramRules) -> ValidationReport:
	var report := ValidationReport.new()
	if program == null:
		report.add(ProgramIssue.Code.NO_PROGRAM)
		return report
	if rules == null:
		report.add(ProgramIssue.Code.NO_RULES)
		return report

	if program.schema_version != ProgramSchema.VERSION:
		report.add(ProgramIssue.Code.UNSUPPORTED_SCHEMA_VERSION, "", "version %d" % program.schema_version)
	if program.mission_id != rules.mission_id:
		report.add(ProgramIssue.Code.MISSION_MISMATCH, "", "program is for '%s' but this mission is '%s'" % [program.mission_id, rules.mission_id])

	if program.blocks.is_empty():
		report.add(ProgramIssue.Code.EMPTY_PROGRAM)
		return report

	var walk := _Walk.new()
	_walk_blocks(program.blocks, 1, false, rules, walk, report)
	if not walk.aborted:
		var total: int = ProgramMetrics.count_blocks(program.blocks)
		if total > rules.max_blocks:
			report.add(ProgramIssue.Code.TOO_MANY_BLOCKS, "", "%d blocks but this mission allows %d" % [total, rules.max_blocks])
	return report


static func _walk_blocks(nodes: Array[BlockNode], depth: int, parent_is_repeat: bool,
		rules: ProgramRules, walk: _Walk, report: ValidationReport) -> void:
	for node: BlockNode in nodes:
		if walk.aborted:
			return
		if node == null:
			report.add(ProgramIssue.Code.STRUCTURE_CORRUPT, "", "a block slot is empty")
			continue
		walk.nodes += 1
		if walk.nodes > ProgramSchema.MAX_TREE_NODES:
			walk.aborted = true
			report.add(ProgramIssue.Code.TREE_TOO_LARGE, "", "more than %d blocks" % ProgramSchema.MAX_TREE_NODES)
			return
		var instance: int = node.get_instance_id()
		if walk.visited.has(instance):
			report.add(ProgramIssue.Code.STRUCTURE_CORRUPT, node.id, "the same block object appears more than once")
			continue
		walk.visited[instance] = true
		_check_node(node, depth, parent_is_repeat, rules, walk, report)


static func _check_node(node: BlockNode, depth: int, parent_is_repeat: bool,
		rules: ProgramRules, walk: _Walk, report: ValidationReport) -> void:
	if not ProgramSchema.is_valid_id(node.id):
		report.add(ProgramIssue.Code.INVALID_ID, node.id, "ids are 1 to %d characters of A-Z a-z 0-9 _ -" % ProgramSchema.MAX_ID_LENGTH)
	elif walk.seen_ids.has(node.id):
		report.add(ProgramIssue.Code.DUPLICATE_ID, node.id, "this id is used by more than one block")
	else:
		walk.seen_ids[node.id] = true

	if not ProgramSchema.is_known_type(node.type):
		report.add(ProgramIssue.Code.UNKNOWN_BLOCK_TYPE, node.id, "type '%s'" % node.type)
		return
	if not rules.allows(node.type):
		report.add(ProgramIssue.Code.BLOCK_NOT_ALLOWED, node.id, "'%s' is not available in this mission" % node.type)

	if node.is_repeat():
		if parent_is_repeat:
			report.add(ProgramIssue.Code.NESTED_REPEAT, node.id, "a Repeat cannot go inside another Repeat")
		if node.count < rules.repeat_min or node.count > rules.repeat_max:
			report.add(ProgramIssue.Code.REPEAT_COUNT_OUT_OF_RANGE, node.id,
				"n=%d but this mission allows %d to %d" % [node.count, rules.repeat_min, rules.repeat_max])
		if depth >= ProgramSchema.MAX_DEPTH:
			if not node.body.is_empty():
				report.add(ProgramIssue.Code.TOO_DEEP, node.id, "blocks nest deeper than %d levels" % ProgramSchema.MAX_DEPTH)
		else:
			_walk_blocks(node.body, depth + 1, true, rules, walk, report)
	else:
		if node.count != 0:
			report.add(ProgramIssue.Code.UNEXPECTED_COUNT, node.id, "only Repeat blocks have a count")
		if not node.body.is_empty():
			report.add(ProgramIssue.Code.INVALID_CONTAINER, node.id, "only Repeat blocks can contain other blocks")
