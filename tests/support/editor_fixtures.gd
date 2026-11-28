class_name EditorFixtures
extends RefCounted
## Test helpers for ProgramEditor tests.

const P = preload("res://tests/support/program_text.gd")


## An editor for the shared test mission, optionally preloaded from compact
## notation (ids b1, b2, ... as ProgramText assigns them).
static func editor(program_text: String = "", max_blocks: int = 8, allowed: Array[String] = P.ALL_BLOCKS) -> ProgramEditor:
	var rules: ProgramRules = P.rules(allowed, max_blocks)
	var ed := ProgramEditor.new(rules)
	if program_text != "":
		var report: ValidationReport = ed.load_program(P.program(program_text))
		assert(report.is_valid())
	return ed


## Top-level block ids in order.
static func top_ids(ed: ProgramEditor) -> Array[String]:
	var ids: Array[String] = []
	for block: BlockNode in ed.get_program().blocks:
		ids.append(block.id)
	return ids


## Child ids of a Repeat in order.
static func body_ids(ed: ProgramEditor, repeat_id: String) -> Array[String]:
	var ids: Array[String] = []
	var node: BlockNode = ed.get_program().find_block(repeat_id)
	if node != null:
		for child: BlockNode in node.body:
			ids.append(child.id)
	return ids


## The program's structure with ids removed: [type, count, children...] per block.
## Lets a hand-built program be compared with a reference that has other ids.
static func shape(blocks: Array[BlockNode]) -> Array:
	var out: Array = []
	for block: BlockNode in blocks:
		out.append([block.type, block.count, shape(block.body)])
	return out


## Everything the editor exposes that a test may want to compare as one value.
static func state_of(ed: ProgramEditor) -> Dictionary:
	return {
		"program": ed.get_program().to_dict(),
		"selected": ed.get_selected_id(),
		"destination": ed.get_destination_id(),
		"can_undo": ed.can_undo(),
		"can_redo": ed.can_redo(),
	}
