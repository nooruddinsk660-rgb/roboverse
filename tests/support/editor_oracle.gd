class_name EditorOracle
extends RefCounted
## An independent, deliberately plain re-implementation of ProgramEditor's
## documented behaviour, used to cross-check it.
##
## It shares no code with the editor: the program is nested Arrays and
## Dictionaries ({"id","t"} and {"id","t","n","body"}), results are strings, and
## history is a pair of stacks of deep copies. If the editor and the oracle ever
## disagree, one of them is wrong and the test prints the exact operation.
##
## Block ids are the one thing the oracle cannot invent (they come from the
## editor's counter), so add() is told the id the editor issued; id behaviour is
## checked separately.

const HISTORY_LIMIT: int = 50

var allowed: Array[String] = []
var max_blocks: int = 8
var repeat_min: int = 2
var repeat_max: int = 9

var blocks: Array = []
var selected: String = ""
var destination: String = ""
var undo_stack: Array = []
var redo_stack: Array = []


func _init(p_allowed: Array[String], p_max_blocks: int, p_repeat_min: int, p_repeat_max: int) -> void:
	allowed = p_allowed
	max_blocks = p_max_blocks
	repeat_min = p_repeat_min
	repeat_max = p_repeat_max


# Result of an operation: {ok, changed, reason}, reason being the stable id string.
func _res(ok: bool, changed: bool, reason: String = "none") -> Dictionary:
	return {"ok": ok, "changed": changed, "reason": reason}


func count() -> int:
	var total: int = 0
	for block: Dictionary in blocks:
		total += 1
		if block["t"] == "repeat":
			total += (block["body"] as Array).size()
	return total


## [list, index, parent_id] for a block, or [] when unknown.
func _where(id: String) -> Array:
	for i: int in blocks.size():
		if blocks[i]["id"] == id:
			return [blocks, i, ""]
		if blocks[i]["t"] == "repeat":
			var body: Array = blocks[i]["body"]
			for j: int in body.size():
				if body[j]["id"] == id:
					return [body, j, blocks[i]["id"]]
	return []


func _top_repeat(id: String) -> Dictionary:
	for block: Dictionary in blocks:
		if block["id"] == id and block["t"] == "repeat":
			return block
	return {}


func _valid_parent(parent: String) -> bool:
	return parent == "" or not _top_repeat(parent).is_empty()


func _children(parent: String) -> Array:
	return blocks if parent == "" else _top_repeat(parent)["body"]


func _slot(index: int, size: int) -> int:
	if index == -1:
		return size
	return index if index >= 0 and index <= size else -1


func _save() -> Dictionary:
	return {"blocks": blocks.duplicate(true), "selected": selected, "destination": destination}


func _push_history(state: Dictionary) -> void:
	undo_stack.append(state)
	if undo_stack.size() > HISTORY_LIMIT:
		undo_stack.pop_front()
	redo_stack.clear()


func _fix_selection() -> void:
	if selected != "" and _where(selected).is_empty():
		selected = ""
	if destination != "" and _top_repeat(destination).is_empty():
		destination = ""


# ----------------------------------------------------------------------- edits --

func check_add(type_id: String, parent: String, index: int) -> Dictionary:
	if not allowed.has(type_id):
		return _res(false, false, "type_not_allowed")
	if not _valid_parent(parent):
		return _res(false, false, "bad_destination")
	if _slot(index, _children(parent).size()) < 0:
		return _res(false, false, "bad_index")
	if count() >= max_blocks:
		return _res(false, false, "limit_reached")
	if type_id == "repeat" and parent != "":
		return _res(false, false, "nested_repeat")
	return _res(true, true)


## `new_id` is the id the editor issued for this block (only used when the add is valid).
func add(type_id: String, parent: String, index: int, new_id: String) -> Dictionary:
	var check: Dictionary = check_add(type_id, parent, index)
	if not check["ok"]:
		return check
	var before: Dictionary = _save()
	var node: Dictionary = {"id": new_id, "t": type_id}
	if type_id == "repeat":
		node["n"] = repeat_min
		node["body"] = []
	var list: Array = _children(parent)
	list.insert(_slot(index, list.size()), node)
	selected = new_id
	if type_id == "repeat":
		destination = new_id
	_push_history(before)
	return _res(true, true)


func remove(id: String) -> Dictionary:
	var where: Array = _where(id)
	if where.is_empty():
		return _res(false, false, "unknown_block")
	var before: Dictionary = _save()
	(where[0] as Array).remove_at(where[1])
	_fix_selection()
	_push_history(before)
	return _res(true, true)


func delete_selected() -> Dictionary:
	if selected == "":
		return _res(false, false, "nothing_selected")
	return remove(selected)


func clear() -> Dictionary:
	if blocks.is_empty():
		return _res(true, false)
	var before: Dictionary = _save()
	blocks.clear()
	selected = ""
	destination = ""
	_push_history(before)
	return _res(true, true)


func check_move(id: String, parent: String, index: int) -> Dictionary:
	var where: Array = _where(id)
	if where.is_empty():
		return _res(false, false, "unknown_block")
	if not _valid_parent(parent):
		return _res(false, false, "bad_destination")
	var node: Dictionary = (where[0] as Array)[where[1]]
	if node["t"] == "repeat" and parent != "":
		return _res(false, false, "nested_repeat")
	var slot: int = _slot(index, _children(parent).size())
	if slot < 0:
		return _res(false, false, "bad_index")
	if where[2] == parent and (slot == where[1] or slot == where[1] + 1):
		return _res(true, false)
	return _res(true, true)


func move(id: String, parent: String, index: int) -> Dictionary:
	var check: Dictionary = check_move(id, parent, index)
	if not check["ok"] or not check["changed"]:
		return check
	var before: Dictionary = _save()
	var where: Array = _where(id)
	var node: Dictionary = (where[0] as Array)[where[1]]
	var target: Array = _children(parent)
	var slot: int = _slot(index, target.size())
	(where[0] as Array).remove_at(where[1])
	if where[2] == parent and slot > where[1]:
		slot -= 1
	target.insert(slot, node)
	selected = id
	_push_history(before)
	return _res(true, true)


func set_count(id: String, n: int) -> Dictionary:
	var where: Array = _where(id)
	if where.is_empty():
		return _res(false, false, "unknown_block")
	var node: Dictionary = (where[0] as Array)[where[1]]
	if node["t"] != "repeat":
		return _res(false, false, "not_a_repeat")
	if n < repeat_min or n > repeat_max:
		return _res(false, false, "count_out_of_range")
	if n == node["n"]:
		return _res(true, false)
	var before: Dictionary = _save()
	node["n"] = n
	_push_history(before)
	return _res(true, true)


func change_count(id: String, delta: int) -> Dictionary:
	var where: Array = _where(id)
	if where.is_empty():
		return _res(false, false, "unknown_block")
	var node: Dictionary = (where[0] as Array)[where[1]]
	if node["t"] != "repeat":
		return _res(false, false, "not_a_repeat")
	return set_count(id, int(node["n"]) + delta)


# --------------------------------------------------------------------- history --

func _restore(state: Dictionary) -> void:
	blocks = state["blocks"]
	selected = state["selected"]
	destination = state["destination"]
	_fix_selection()


func undo() -> Dictionary:
	if undo_stack.is_empty():
		return _res(false, false, "nothing_to_undo")
	var previous: Dictionary = undo_stack.pop_back()
	redo_stack.append(_save())
	_restore(previous)
	return _res(true, true)


func redo() -> Dictionary:
	if redo_stack.is_empty():
		return _res(false, false, "nothing_to_redo")
	var next: Dictionary = redo_stack.pop_back()
	undo_stack.append(_save())
	_restore(next)
	return _res(true, true)


# ------------------------------------------------------------------- selection --

func select_block(id: String) -> Dictionary:
	if _where(id).is_empty():
		return _res(false, false, "unknown_block")
	var was: String = selected
	selected = id
	return _res(true, was != id)


func select_destination(id: String) -> Dictionary:
	if _where(id).is_empty():
		return _res(false, false, "unknown_block")
	if _top_repeat(id).is_empty():
		return _res(false, false, "not_a_repeat")
	var was: String = destination
	destination = id
	return _res(true, was != id)


func select_top_level() -> void:
	destination = ""


func clear_selection() -> void:
	selected = ""


## Every block id currently in the program, children included.
func all_ids() -> Array[String]:
	var ids: Array[String] = []
	for block: Dictionary in blocks:
		ids.append(block["id"])
		if block["t"] == "repeat":
			for child: Dictionary in block["body"]:
				ids.append(child["id"])
	return ids
