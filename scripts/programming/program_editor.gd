class_name ProgramEditor
extends RefCounted
## The block editor's logic, with no UI: everything a child can do to a program
## in the Programming Bench, as testable operations.
##
## THE RULES THIS CLASS KEEPS
##   * Edits are ATOMIC. A request is fully checked first; a refused request
##     changes nothing and creates no undo step.
##   * The program is always valid for the mission, except that it may be EMPTY.
##     Operations that would break a rule (too many blocks, a block the mission
##     does not allow, a Repeat inside a Repeat, a count outside 2..9) are
##     refused with a stable EditResult.Reason. A property test checks this.
##   * Undo and redo restore EXACT earlier states (blocks, ids, counts, order,
##     selection) by snapshot. History is bounded (HISTORY_LIMIT).
##   * Block ids are stable and never reused in a session: they come from a
##     counter that only goes up, so deleting, undoing and redoing cannot
##     recycle an id. Moving or reordering a block never changes its id.
##   * The UI never edits the program directly. get_program() returns a COPY.
##
## INTERACTION MODEL (PRD section 8)
##   Tap-to-add is primary: [method tap_add] appends to the ACTIVE DESTINATION,
##   which is the top level unless the child chose a Repeat's slot with
##   [method select_destination]. Dragging uses [method add_block] and
##   [method move_block] with explicit slots; [method can_add], [method can_move]
##   and the get_valid_slots_* functions say where a drop would be valid so the
##   UI can draw insertion indicators and explain invalid drops.
##
## DECISIONS (see DECISION_LOG): a newly added Repeat becomes the active
## destination, and a newly added block becomes the selected block.

## Something about the program changed. `block_id` is the block acted on, or empty.
signal program_changed(kind: int, block_id: String)
## The selected block and/or the active destination changed.
signal selection_changed(selected_id: String, destination_id: String)
## Undo/redo availability may have changed.
signal history_changed(can_undo: bool, can_redo: bool)

enum EditKind { ADD, REMOVE, MOVE, SET_REPEAT_COUNT, CLEAR, UNDO, REDO, LOAD }

## Pass as an index to mean "after the last child".
const APPEND: int = -1
## Most undo steps kept. Older ones are dropped first.
const HISTORY_LIMIT: int = 50
const ID_PREFIX: String = "block_"


class _Snapshot extends RefCounted:
	var program: Program = null
	var selected_id: String = ""
	var destination_id: String = ""


## Where a block currently sits.
class _Location extends RefCounted:
	var siblings: Array[BlockNode] = []
	var index: int = 0
	var parent_id: String = ""


var _rules: ProgramRules
var _program: Program = Program.new()
var _selected_id: String = ""
var _destination_id: String = ""
var _next_number: int = 1
var _undo_stack: Array[_Snapshot] = []
var _redo_stack: Array[_Snapshot] = []


## [param rules] fixes which blocks exist, the block limit and the Repeat range
## for the whole life of this editor; make a new editor per mission.
func _init(rules: ProgramRules) -> void:
	if rules == null:
		push_error("ProgramEditor needs rules; using a closed rule set that allows nothing.")
		rules = ProgramRules.create("", [] as Array[String], ProgramSchema.MAX_TREE_NODES)
	_rules = rules
	_program.mission_id = rules.mission_id


func get_rules() -> ProgramRules:
	return _rules


# ===================================================================== adding ==

## The tap-to-add action: appends a block to the active destination.
func tap_add(block_type: String) -> EditResult:
	return add_block(block_type, _destination_id, APPEND)


## Inserts a new block inside the Repeat [param parent_id] (empty = top level)
## before child [param index]. APPEND (-1) means at the end.
func add_block(block_type: String, parent_id: String = "", index: int = APPEND) -> EditResult:
	var check: EditResult = can_add(block_type, parent_id, index)
	if not check.ok:
		return check
	var before: _Snapshot = _snapshot()
	var node: BlockNode
	var new_id: String = _new_block_id()
	if block_type == ProgramSchema.TYPE_REPEAT:
		node = BlockNode.repeat(new_id, _rules.repeat_min)
	else:
		node = BlockNode.primitive(new_id, block_type)
	var siblings: Array[BlockNode] = _children_of(parent_id)
	siblings.insert(_resolve_index(index, siblings.size()), node)
	_selected_id = node.id
	if node.is_repeat():
		_destination_id = node.id
	_finish_edit(before, EditKind.ADD, node.id)
	return EditResult.success(true, node.id)


## Checks whether add_block would succeed, without changing anything.
func can_add(block_type: String, parent_id: String = "", index: int = APPEND) -> EditResult:
	if not _rules.allows(block_type):
		return EditResult.refused(EditResult.Reason.TYPE_NOT_ALLOWED)
	if not _is_valid_parent(parent_id):
		return EditResult.refused(EditResult.Reason.BAD_DESTINATION)
	if _resolve_index(index, _children_of(parent_id).size()) < 0:
		return EditResult.refused(EditResult.Reason.BAD_INDEX)
	if get_block_count() >= _rules.max_blocks:
		return EditResult.refused(EditResult.Reason.LIMIT_REACHED)
	if block_type == ProgramSchema.TYPE_REPEAT and parent_id != "":
		return EditResult.refused(EditResult.Reason.NESTED_REPEAT)
	return EditResult.success(true)


# ==================================================================== removing ==

## Removes a block. Removing a Repeat removes everything inside it.
func remove_block(block_id: String) -> EditResult:
	var location: _Location = _locate(block_id)
	if location == null:
		return EditResult.refused(EditResult.Reason.UNKNOWN_BLOCK, block_id)
	var before: _Snapshot = _snapshot()
	location.siblings.remove_at(location.index)
	if _selected_id != "" and _locate(_selected_id) == null:
		_selected_id = ""
	if _destination_id != "" and _find_repeat(_destination_id) == null:
		_destination_id = ""
	_finish_edit(before, EditKind.REMOVE, block_id)
	return EditResult.success(true, block_id)


## The Delete button: removes the selected block.
func delete_selected() -> EditResult:
	if _selected_id == "":
		return EditResult.refused(EditResult.Reason.NOTHING_SELECTED)
	return remove_block(_selected_id)


## Removes every block (the UI asks the child to confirm first). Undoable.
func clear() -> EditResult:
	if _program.blocks.is_empty():
		return EditResult.success(false)
	var before: _Snapshot = _snapshot()
	_program.blocks.clear()
	_selected_id = ""
	_destination_id = ""
	_finish_edit(before, EditKind.CLEAR, "")
	return EditResult.success(true)


# ===================================================================== moving ==

## Moves a block to inside Repeat [param parent_id] (empty = top level) before the
## child that is at [param index] RIGHT NOW (so the index is a slot in the list as
## the child sees it before the move). Covers reordering, moving into a Repeat and
## moving out of one.
func move_block(block_id: String, parent_id: String, index: int = APPEND) -> EditResult:
	var check: EditResult = can_move(block_id, parent_id, index)
	if not check.ok or not check.changed:
		return check
	var before: _Snapshot = _snapshot()
	var location: _Location = _locate(block_id)
	var node: BlockNode = location.siblings[location.index]
	var target: Array[BlockNode] = _children_of(parent_id)
	var slot: int = _resolve_index(index, target.size())
	location.siblings.remove_at(location.index)
	if location.parent_id == parent_id and slot > location.index:
		slot -= 1  # everything after the removed block shifted left by one
	target.insert(slot, node)
	_selected_id = node.id
	_finish_edit(before, EditKind.MOVE, node.id)
	return EditResult.success(true, node.id)


## Checks whether move_block would succeed. `changed` is false when the drop
## would leave the block exactly where it is.
func can_move(block_id: String, parent_id: String, index: int = APPEND) -> EditResult:
	var location: _Location = _locate(block_id)
	if location == null:
		return EditResult.refused(EditResult.Reason.UNKNOWN_BLOCK, block_id)
	if not _is_valid_parent(parent_id):
		return EditResult.refused(EditResult.Reason.BAD_DESTINATION, block_id)
	var node: BlockNode = location.siblings[location.index]
	if node.is_repeat() and parent_id != "":
		return EditResult.refused(EditResult.Reason.NESTED_REPEAT, block_id)
	var slot: int = _resolve_index(index, _children_of(parent_id).size())
	if slot < 0:
		return EditResult.refused(EditResult.Reason.BAD_INDEX, block_id)
	if location.parent_id == parent_id and (slot == location.index or slot == location.index + 1):
		return EditResult.success(false, block_id)
	return EditResult.success(true, block_id)


# ================================================================ repeat count ==

## Sets a Repeat's count. Refused outside the mission's range (2 to 9 by default).
func set_repeat_count(block_id: String, count: int) -> EditResult:
	var location: _Location = _locate(block_id)
	if location == null:
		return EditResult.refused(EditResult.Reason.UNKNOWN_BLOCK, block_id)
	var node: BlockNode = location.siblings[location.index]
	if not node.is_repeat():
		return EditResult.refused(EditResult.Reason.NOT_A_REPEAT, block_id)
	if count < _rules.repeat_min or count > _rules.repeat_max:
		return EditResult.refused(EditResult.Reason.COUNT_OUT_OF_RANGE, block_id)
	if count == node.count:
		return EditResult.success(false, block_id)
	var before: _Snapshot = _snapshot()
	node.count = count
	_finish_edit(before, EditKind.SET_REPEAT_COUNT, block_id)
	return EditResult.success(true, block_id)


## The stepper buttons: +1 / -1. Refused (COUNT_OUT_OF_RANGE) at either end.
func change_repeat_count(block_id: String, delta: int) -> EditResult:
	var location: _Location = _locate(block_id)
	if location == null:
		return EditResult.refused(EditResult.Reason.UNKNOWN_BLOCK, block_id)
	var node: BlockNode = location.siblings[location.index]
	if not node.is_repeat():
		return EditResult.refused(EditResult.Reason.NOT_A_REPEAT, block_id)
	return set_repeat_count(block_id, node.count + delta)


# ====================================================================== history ==

func can_undo() -> bool:
	return not _undo_stack.is_empty()


func can_redo() -> bool:
	return not _redo_stack.is_empty()


func undo() -> EditResult:
	if _undo_stack.is_empty():
		return EditResult.refused(EditResult.Reason.NOTHING_TO_UNDO)
	var previous: _Snapshot = _undo_stack.pop_back()
	var current: _Snapshot = _snapshot()
	_redo_stack.append(current)
	_restore(previous, EditKind.UNDO)
	return EditResult.success(true)


func redo() -> EditResult:
	if _redo_stack.is_empty():
		return EditResult.refused(EditResult.Reason.NOTHING_TO_REDO)
	var next: _Snapshot = _redo_stack.pop_back()
	var current: _Snapshot = _snapshot()
	_undo_stack.append(current)
	_restore(next, EditKind.REDO)
	return EditResult.success(true)


# ==================================================================== selection ==

## Selects a block (for Delete and the selected-block highlight).
func select_block(block_id: String) -> EditResult:
	if _locate(block_id) == null:
		return EditResult.refused(EditResult.Reason.UNKNOWN_BLOCK, block_id)
	var before_selected: String = _selected_id
	_selected_id = block_id
	_emit_selection_if_changed(before_selected, _destination_id)
	return EditResult.success(before_selected != block_id, block_id)


func clear_selection() -> void:
	var before_selected: String = _selected_id
	_selected_id = ""
	_emit_selection_if_changed(before_selected, _destination_id)


## Makes the Repeat's slot the active destination: later taps add INTO it.
func select_destination(repeat_id: String) -> EditResult:
	if _locate(repeat_id) == null:
		return EditResult.refused(EditResult.Reason.UNKNOWN_BLOCK, repeat_id)
	if _find_repeat(repeat_id) == null:
		return EditResult.refused(EditResult.Reason.NOT_A_REPEAT, repeat_id)
	var before_destination: String = _destination_id
	_destination_id = repeat_id
	_emit_selection_if_changed(_selected_id, before_destination)
	return EditResult.success(before_destination != repeat_id, repeat_id)


## Makes the top level the active destination again.
func select_top_level() -> void:
	var before_destination: String = _destination_id
	_destination_id = ""
	_emit_selection_if_changed(_selected_id, before_destination)


## Id of the selected block, or empty.
func get_selected_id() -> String:
	return _selected_id


## Id of the Repeat that new blocks go into, or empty for the top level.
func get_destination_id() -> String:
	return _destination_id


# ======================================================================= queries ==

## A COPY of the program. Editing it cannot affect the editor. Hand it to
## ProgramRunner.load_run (which validates again) or to the save system.
func get_program() -> Program:
	return _program.duplicate_tree()


func get_mission_id() -> String:
	return _rules.mission_id


## Blocks used, under the shared all_nodes rule.
func get_block_count() -> int:
	return ProgramMetrics.count_blocks(_program.blocks)


func get_block_limit() -> int:
	return _rules.max_blocks


func is_at_limit() -> bool:
	return get_block_count() >= _rules.max_blocks


func is_empty() -> bool:
	return _program.blocks.is_empty()


func has_block(block_id: String) -> bool:
	return _locate(block_id) != null


## The Repeat containing the block, or empty for a top-level block. Check
## has_block first: an unknown id also returns empty.
func get_parent_id(block_id: String) -> String:
	var location: _Location = _locate(block_id)
	return location.parent_id if location != null else ""


## Position among its siblings, or -1 for an unknown block.
func get_index_in_parent(block_id: String) -> int:
	var location: _Location = _locate(block_id)
	return location.index if location != null else -1


## Children of a Repeat, or -1 if the id is not a Repeat.
func get_child_count(repeat_id: String) -> int:
	var repeat_node: BlockNode = _find_repeat(repeat_id)
	return repeat_node.body.size() if repeat_node != null else -1


## One entry per block the mission allows, in the mission's order, saying
## whether tapping it would work right now (into the active destination).
func get_palette() -> Array[PaletteEntry]:
	var entries: Array[PaletteEntry] = []
	for block_type: String in _rules.allowed_blocks:
		var check: EditResult = can_add(block_type, _destination_id, APPEND)
		var entry := PaletteEntry.new()
		entry.type = block_type
		entry.enabled = check.ok
		entry.reason = check.reason
		entries.append(entry)
	return entries


## Every slot where a NEW block of this type could be dropped.
func get_valid_slots_for_add(block_type: String) -> Array[InsertionSlot]:
	var slots: Array[InsertionSlot] = []
	for parent_id: String in _parent_ids():
		var size: int = _children_of(parent_id).size()
		for slot_index: int in range(0, size + 1):
			if can_add(block_type, parent_id, slot_index).ok:
				slots.append(InsertionSlot.make(parent_id, slot_index))
	return slots


## Every slot where this block could be dropped and would actually move
## (slots that leave it where it is are left out).
func get_valid_slots_for_move(block_id: String) -> Array[InsertionSlot]:
	var slots: Array[InsertionSlot] = []
	if _locate(block_id) == null:
		return slots
	for parent_id: String in _parent_ids():
		var size: int = _children_of(parent_id).size()
		for slot_index: int in range(0, size + 1):
			var check: EditResult = can_move(block_id, parent_id, slot_index)
			if check.ok and check.changed:
				slots.append(InsertionSlot.make(parent_id, slot_index))
	return slots


## Full validation against the mission. An empty program reports EMPTY_PROGRAM.
func validate() -> ValidationReport:
	return ProgramValidator.validate(_program, _rules)


## True when Run would be accepted (valid and not empty).
func is_runnable() -> bool:
	return validate().is_valid()


# ================================================================== load / save ==

## Replaces the program (for example from the saved autosave). An EMPTY program
## is a valid thing to load. Anything the validator rejects (wrong mission,
## over the limit, a block the mission does not allow, ...) is refused: the
## current program stays and the returned report says why. History and
## selection are cleared on success.
func load_program(program: Program) -> ValidationReport:
	var report: ValidationReport = ProgramValidator.validate(program, _rules)
	var only_empty: bool = report.codes() == ([ProgramIssue.Code.EMPTY_PROGRAM] as Array[int])
	if not report.is_valid() and not only_empty:
		return report
	_program = program.duplicate_tree()
	_selected_id = ""
	_destination_id = ""
	_undo_stack.clear()
	_redo_stack.clear()
	_next_number = _first_free_number_above_existing_ids()
	program_changed.emit(EditKind.LOAD, "")
	selection_changed.emit(_selected_id, _destination_id)
	history_changed.emit(false, false)
	return ValidationReport.new()


## Parses untrusted data (a save file) and loads it. Returns the parse report
## or the validation report if it was refused; an empty report means loaded.
func load_from_dict(raw: Variant) -> ValidationReport:
	var parsed: ProgramParser.ParseResult = ProgramParser.parse(raw)
	if not parsed.is_ok():
		return parsed.report
	return load_program(parsed.program)


# ==================================================================== internals ==

func _snapshot() -> _Snapshot:
	var snapshot := _Snapshot.new()
	snapshot.program = _program.duplicate_tree()
	snapshot.selected_id = _selected_id
	snapshot.destination_id = _destination_id
	return snapshot


## Records an edit that has just been applied. `before` is the state to return to on undo.
func _finish_edit(before: _Snapshot, kind: int, block_id: String) -> void:
	_undo_stack.append(before)
	if _undo_stack.size() > HISTORY_LIMIT:
		_undo_stack.pop_front()
	_redo_stack.clear()
	program_changed.emit(kind, block_id)
	_emit_selection_if_changed(before.selected_id, before.destination_id)
	history_changed.emit(can_undo(), can_redo())


## Makes [param state] current. The snapshot is no longer held by any stack, so
## using its program directly cannot alias anything.
func _restore(state: _Snapshot, kind: int) -> void:
	var before_selected: String = _selected_id
	var before_destination: String = _destination_id
	_program = state.program
	_selected_id = state.selected_id if _locate(state.selected_id) != null else ""
	_destination_id = state.destination_id if _find_repeat(state.destination_id) != null else ""
	program_changed.emit(kind, "")
	_emit_selection_if_changed(before_selected, before_destination)
	history_changed.emit(can_undo(), can_redo())


func _emit_selection_if_changed(old_selected: String, old_destination: String) -> void:
	if old_selected != _selected_id or old_destination != _destination_id:
		selection_changed.emit(_selected_id, _destination_id)


## Where a block is, or null. Programs are at most two levels deep (top level
## and one Repeat body), so two loops cover everything.
func _locate(block_id: String) -> _Location:
	if block_id == "":
		return null
	for i: int in _program.blocks.size():
		var block: BlockNode = _program.blocks[i]
		if block.id == block_id:
			return _make_location(_program.blocks, i, "")
		if block.is_repeat():
			for j: int in block.body.size():
				if block.body[j].id == block_id:
					return _make_location(block.body, j, block.id)
	return null


func _make_location(siblings: Array[BlockNode], index: int, parent_id: String) -> _Location:
	var location := _Location.new()
	location.siblings = siblings
	location.index = index
	location.parent_id = parent_id
	return location


## A top-level Repeat with this id, or null.
func _find_repeat(block_id: String) -> BlockNode:
	if block_id == "":
		return null
	for block: BlockNode in _program.blocks:
		if block.id == block_id and block.is_repeat():
			return block
	return null


## The top level (empty id) or an existing Repeat.
func _is_valid_parent(parent_id: String) -> bool:
	return parent_id == "" or _find_repeat(parent_id) != null


## The child list of a VALID parent. Callers check _is_valid_parent first.
func _children_of(parent_id: String) -> Array[BlockNode]:
	if parent_id == "":
		return _program.blocks
	var repeat_node: BlockNode = _find_repeat(parent_id)
	if repeat_node == null:
		push_error("ProgramEditor: no such Repeat '%s'." % parent_id)
		return [] as Array[BlockNode]
	return repeat_node.body


## The top level followed by every Repeat, in program order.
func _parent_ids() -> Array[String]:
	var ids: Array[String] = [""]
	for block: BlockNode in _program.blocks:
		if block.is_repeat():
			ids.append(block.id)
	return ids


## Turns an index (APPEND or 0..size) into a slot 0..size, or -1 if invalid.
func _resolve_index(index: int, size: int) -> int:
	if index == APPEND:
		return size
	if index >= 0 and index <= size:
		return index
	return -1


## An id nobody has used in this session. The counter only goes up.
func _new_block_id() -> String:
	for _attempt: int in 10000:
		var candidate: String = "%s%03d" % [ID_PREFIX, _next_number]
		_next_number += 1
		if _locate(candidate) == null:
			return candidate
	push_error("ProgramEditor: could not find a free block id.")
	return "%sfallback_%d" % [ID_PREFIX, Time.get_ticks_usec()]


## After loading, start numbering above any "block_<digits>" id already present.
func _first_free_number_above_existing_ids() -> int:
	var highest: int = 0
	var stack: Array[BlockNode] = _program.blocks.duplicate()
	var visited: int = 0
	while not stack.is_empty() and visited <= ProgramSchema.MAX_TREE_NODES:
		var node: BlockNode = stack.pop_back()
		visited += 1
		if node.id.begins_with(ID_PREFIX):
			var suffix: String = node.id.substr(ID_PREFIX.length())
			if suffix.length() > 0 and suffix.length() <= 9 and suffix.is_valid_int():
				highest = maxi(highest, suffix.to_int())
		stack.append_array(node.body)
	return highest + 1
