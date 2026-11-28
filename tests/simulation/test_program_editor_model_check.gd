extends GutTest
## Cross-checks ProgramEditor against EditorOracle with thousands of seeded
## random operations, valid and invalid, including undo, redo and selection.
##
## After EVERY operation the editor must agree with the oracle on: the result
## (ok, changed, reason), the whole program, the selection and destination, and
## undo/redo availability. It must also keep its own invariants: the program is
## valid for the mission (or empty), within the block limit, with unique ids.

const F = preload("res://tests/support/editor_fixtures.gd")
const P = preload("res://tests/support/program_text.gd")
const Oracle = preload("res://tests/support/editor_oracle.gd")

const _TYPES: Array[String] = ["forward", "turn_left", "turn_right", "repeat", "jump"]
const _OPS: int = 60


func _rule_sets() -> Array:
	return [
		["all blocks, limit 8", ProgramRules.create(P.MISSION, P.ALL_BLOCKS, 8)],
		["all blocks, tiny limit 3", ProgramRules.create(P.MISSION, P.ALL_BLOCKS, 3)],
		["no repeat, limit 5", ProgramRules.create(P.MISSION, ["forward", "turn_left", "turn_right"] as Array[String], 5)],
		["narrow repeat 3..5, limit 12", ProgramRules.create(P.MISSION, P.ALL_BLOCKS, 12, 3, 5)],
		["large limit 64", ProgramRules.create(P.MISSION, P.ALL_BLOCKS, 64)],
	]


func _pick(rng: RandomNumberGenerator, ids: Array[String]) -> String:
	if ids.is_empty() or rng.randf() < 0.1:
		return "nope"
	return ids[rng.randi_range(0, ids.size() - 1)]


func _pick_parent(rng: RandomNumberGenerator, oracle: Object) -> String:
	var parents: Array[String] = [""]
	for block: Dictionary in oracle.blocks:
		if block["t"] == "repeat":
			parents.append(block["id"])
	if rng.randf() < 0.1:
		return "nope"
	if rng.randf() < 0.1 and not oracle.all_ids().is_empty():
		return _pick(rng, oracle.all_ids())  # often a primitive or a child: an invalid parent
	return parents[rng.randi_range(0, parents.size() - 1)]


func _pick_index(rng: RandomNumberGenerator) -> int:
	return [-3, -1, -1, 0, 0, 1, 2, 3, 4, 9][rng.randi_range(0, 9)]


func _agrees(result: EditResult, expected: Dictionary, label: String) -> bool:
	if result.ok != expected["ok"] or result.changed != expected["changed"] or EditResult.reason_id(result.reason) != expected["reason"]:
		fail_test("%s: editor said %s/%s/%s but the oracle says %s/%s/%s" % [
			label, str(result.ok), str(result.changed), EditResult.reason_id(result.reason),
			str(expected["ok"]), str(expected["changed"]), expected["reason"]])
		return false
	return true


func _check_state(ed: ProgramEditor, oracle: Object, label: String) -> bool:
	var actual: Array = ed.get_program().to_dict()["blocks"]
	if actual != oracle.blocks:
		fail_test("%s: programs differ.\n  editor: %s\n  oracle: %s" % [label, JSON.stringify(actual), JSON.stringify(oracle.blocks)])
		return false
	if ed.get_selected_id() != oracle.selected or ed.get_destination_id() != oracle.destination:
		fail_test("%s: selection differs: editor (%s, %s) oracle (%s, %s)" % [label, ed.get_selected_id(), ed.get_destination_id(), oracle.selected, oracle.destination])
		return false
	if ed.can_undo() != not oracle.undo_stack.is_empty() or ed.can_redo() != not oracle.redo_stack.is_empty():
		fail_test("%s: history availability differs: editor (%s, %s) oracle (%s, %s)" % [label, str(ed.can_undo()), str(ed.can_redo()), str(not oracle.undo_stack.is_empty()), str(not oracle.redo_stack.is_empty())])
		return false
	return true


## The editor's own promises, independent of the oracle.
func _check_invariants(ed: ProgramEditor, rules: ProgramRules, label: String) -> bool:
	var report: ValidationReport = ed.validate()
	var allowed_codes: Array[int] = [ProgramIssue.Code.EMPTY_PROGRAM]
	if not report.is_valid() and report.codes() != allowed_codes:
		fail_test("%s: the editor produced an invalid program: %s" % [label, ", ".join(report.describe_all())])
		return false
	if ed.get_block_count() > rules.max_blocks:
		fail_test("%s: %d blocks exceeds the limit of %d" % [label, ed.get_block_count(), rules.max_blocks])
		return false
	if ed.is_runnable() == ed.is_empty():
		fail_test("%s: runnable must be exactly 'not empty'" % label)
		return false
	var seen: Dictionary = {}
	var program: Program = ed.get_program()
	var stack: Array[BlockNode] = program.blocks.duplicate()
	while not stack.is_empty():
		var node: BlockNode = stack.pop_back()
		if seen.has(node.id):
			fail_test("%s: duplicate id %s" % [label, node.id])
			return false
		seen[node.id] = true
		stack.append_array(node.body)
	if ed.get_selected_id() != "" and not ed.has_block(ed.get_selected_id()):
		fail_test("%s: the selection points at a block that does not exist" % label)
		return false
	if ed.get_destination_id() != "" and ed.get_child_count(ed.get_destination_id()) < 0:
		fail_test("%s: the destination is not an existing Repeat" % label)
		return false
	return true


## One random operation applied to both. Returns false after reporting a failure.
func _step(rng: RandomNumberGenerator, ed: ProgramEditor, oracle: Object, label: String) -> bool:
	var roll: int = rng.randi_range(0, 99)
	var ids: Array[String] = oracle.all_ids()
	if roll < 20:  # tap-add
		var type_id: String = _TYPES[rng.randi_range(0, 4)]
		var expected: Dictionary = oracle.check_add(type_id, oracle.destination, -1)
		var result: EditResult = ed.tap_add(type_id)
		if result.ok:
			expected = oracle.add(type_id, oracle.destination, -1, result.block_id)
		return _agrees(result, expected, label + " tap_add(%s)" % type_id)
	if roll < 32:  # drag-add
		var type_id: String = _TYPES[rng.randi_range(0, 4)]
		var parent: String = _pick_parent(rng, oracle)
		var index: int = _pick_index(rng)
		var expected: Dictionary = oracle.check_add(type_id, parent, index)
		var result: EditResult = ed.add_block(type_id, parent, index)
		if result.ok:
			expected = oracle.add(type_id, parent, index, result.block_id)
		return _agrees(result, expected, label + " add_block(%s,%s,%d)" % [type_id, parent, index])
	if roll < 40:
		var id: String = _pick(rng, ids)
		return _agrees(ed.remove_block(id), oracle.remove(id), label + " remove(%s)" % id)
	if roll < 44:
		return _agrees(ed.delete_selected(), oracle.delete_selected(), label + " delete_selected")
	if roll < 59:
		var id: String = _pick(rng, ids)
		var parent: String = _pick_parent(rng, oracle)
		var index: int = _pick_index(rng)
		return _agrees(ed.move_block(id, parent, index), oracle.move(id, parent, index), label + " move(%s,%s,%d)" % [id, parent, index])
	if roll < 65:
		var id: String = _pick(rng, ids)
		var n: int = rng.randi_range(-1, 11)
		return _agrees(ed.set_repeat_count(id, n), oracle.set_count(id, n), label + " set_count(%s,%d)" % [id, n])
	if roll < 71:
		var id: String = _pick(rng, ids)
		var delta: int = rng.randi_range(-2, 2)
		return _agrees(ed.change_repeat_count(id, delta), oracle.change_count(id, delta), label + " change_count(%s,%d)" % [id, delta])
	if roll < 72:
		return _agrees(ed.clear(), oracle.clear(), label + " clear")
	if roll < 80:
		return _agrees(ed.undo(), oracle.undo(), label + " undo")
	if roll < 86:
		return _agrees(ed.redo(), oracle.redo(), label + " redo")
	if roll < 91:
		var id: String = _pick(rng, ids)
		return _agrees(ed.select_block(id), oracle.select_block(id), label + " select_block(%s)" % id)
	if roll < 96:
		var id: String = _pick(rng, ids)
		return _agrees(ed.select_destination(id), oracle.select_destination(id), label + " select_destination(%s)" % id)
	if roll < 98:
		ed.select_top_level()
		oracle.select_top_level()
		return true
	ed.clear_selection()
	oracle.clear_selection()
	return true


func test_random_operation_sequences_match_the_oracle_and_keep_every_invariant() -> void:
	var total_ops: int = 0
	var outcomes: Dictionary = {}
	for rule_entry: Array in _rule_sets():
		var rules: ProgramRules = rule_entry[1]
		for sequence: int in 60:
			var rng := RandomNumberGenerator.new()
			rng.seed = 700000 + sequence * 31 + (rule_entry[0] as String).length()
			var ed := ProgramEditor.new(rules)
			var oracle: Object = Oracle.new(rules.allowed_blocks, rules.max_blocks, rules.repeat_min, rules.repeat_max)
			for op_index: int in _OPS:
				var label: String = "[%s, sequence %d, op %d]" % [rule_entry[0], sequence, op_index]
				if not _step(rng, ed, oracle, label):
					return
				if not _check_state(ed, oracle, label):
					return
				if not _check_invariants(ed, rules, label):
					return
				total_ops += 1
			outcomes["max_count"] = maxi(int(outcomes.get("max_count", 0)), ed.get_block_count())
			outcomes["had_repeat"] = bool(outcomes.get("had_repeat", false)) or oracle.blocks.any(func(b: Dictionary) -> bool: return b["t"] == "repeat")
	assert_eq(total_ops, 5 * 60 * _OPS)
	assert_true(outcomes["had_repeat"], "the corpus builds Repeats")
	assert_gte(outcomes["max_count"], 3, "the corpus builds real programs, not just empty ones")


func test_the_random_corpus_exercises_every_outcome() -> void:
	# Guard against a vacuous model check: count what the random operations actually did.
	var rng := RandomNumberGenerator.new()
	rng.seed = 123456
	var seen: Dictionary = {}
	for rule_entry: Array in _rule_sets():
		var rules: ProgramRules = rule_entry[1]
		for sequence: int in 30:
			var ed := ProgramEditor.new(rules)
			var oracle: Object = Oracle.new(rules.allowed_blocks, rules.max_blocks, rules.repeat_min, rules.repeat_max)
			for _op: int in _OPS:
				var type_id: String = _TYPES[rng.randi_range(0, 4)]
				var parent: String = _pick_parent(rng, oracle)
				var index: int = _pick_index(rng)
				var result: EditResult = ed.add_block(type_id, parent, index)
				if result.ok:
					oracle.add(type_id, parent, index, result.block_id)
					seen["add ok"] = true
				else:
					seen["add " + EditResult.reason_id(result.reason)] = true
				var id: String = _pick(rng, oracle.all_ids())
				var moved: EditResult = ed.move_block(id, _pick_parent(rng, oracle), _pick_index(rng))
				oracle.blocks = ed.get_program().to_dict()["blocks"]  # keep the oracle in step; move itself is checked above
				oracle.undo_stack.clear()
				oracle.redo_stack.clear()
				if moved.ok:
					seen["move changed=%s" % str(moved.changed)] = true
				else:
					seen["move " + EditResult.reason_id(moved.reason)] = true
	for expected: String in ["add ok", "add type_not_allowed", "add limit_reached", "add nested_repeat", "add bad_destination", "add bad_index",
			"move changed=true", "move changed=false", "move nested_repeat", "move bad_destination", "move bad_index", "move unknown_block"]:
		assert_true(seen.has(expected), "the random operations reached '%s' (saw: %s)" % [expected, str(seen.keys())])
