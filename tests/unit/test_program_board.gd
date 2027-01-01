extends GutTest
## ProgramBoard.layout: where every tile, body and gap goes. Pure geometry.

const W: float = 400.0
const ROW: float = ProgramBoard.ROW
const SEP: float = ProgramBoard.SEP


func _f(id: String) -> BlockNode:
	return BlockNode.primitive(id, "forward")


func _repeat(id: String, children: Array) -> BlockNode:
	var typed: Array[BlockNode] = []
	typed.assign(children)
	return BlockNode.repeat(id, 2, typed)


func _lay(blocks: Array, view: Dictionary = {}) -> ProgramBoard.Layout:
	var typed: Array[BlockNode] = []
	typed.assign(blocks)
	return ProgramBoard.layout(typed, W, view)


func test_an_empty_program_has_no_height() -> void:
	var layout: ProgramBoard.Layout = _lay([])
	assert_eq(layout.height, 0.0)
	assert_eq(layout.tiles.size(), 0)


func test_tiles_stack_without_overlapping() -> void:
	var layout: ProgramBoard.Layout = _lay([_f("a"), _f("b"), _f("c")])
	assert_eq(layout.tiles["a"], Rect2(0, 0, W, ROW))
	assert_eq(layout.tiles["b"], Rect2(0, ROW + SEP, W, ROW))
	assert_eq(layout.height, 3 * ROW + 2 * SEP)
	assert_eq(layout.info["c"]["index"], 2)


func test_a_repeat_indents_its_body_and_wraps_it() -> void:
	var layout: ProgramBoard.Layout = _lay([_repeat("r", [_f("a"), _f("b")]), _f("z")])
	var header: Rect2 = layout.tiles["r"]
	var body: Rect2 = layout.bodies["r"]
	var outer: Rect2 = layout.info["r"]["outer"]
	assert_eq((layout.tiles["a"] as Rect2).position.x, ProgramBoard.INDENT)
	assert_lt(header.size.x, W, "room for minus, count and plus")
	assert_true(body.encloses(layout.tiles["a"]) and body.encloses(layout.tiles["b"]))
	assert_true(outer.encloses(body))
	assert_gte((layout.tiles["z"] as Rect2).position.y, outer.end.y, "the next block is below the frame")
	assert_eq(layout.info["a"]["parent"], "r")


func test_an_empty_repeat_keeps_room_to_drop_into() -> void:
	var layout: ProgramBoard.Layout = _lay([_repeat("r", [])])
	assert_gte((layout.bodies["r"] as Rect2).size.y, ROW * 0.75)


func test_a_gap_pushes_later_tiles_down_by_one_row() -> void:
	var blocks: Array = [_f("a"), _f("b")]
	var layout: ProgramBoard.Layout = _lay(blocks, {"gap_parent": "", "gap_index": 1})
	assert_eq(layout.gap, Rect2(0, ROW + SEP, W, ROW))
	assert_eq((layout.tiles["b"] as Rect2).position.y, 2 * (ROW + SEP))


func test_a_gap_can_open_at_the_end_and_inside_a_repeat() -> void:
	assert_eq(_lay([_f("a")], {"gap_parent": "", "gap_index": 1}).gap.position.y, ROW + SEP)
	var inside: ProgramBoard.Layout = _lay([_repeat("r", [_f("a")])], {"gap_parent": "r", "gap_index": 0})
	assert_eq(inside.gap.position, Vector2(ProgramBoard.INDENT, ROW + SEP))
	assert_eq((inside.tiles["a"] as Rect2).position.y, 2 * (ROW + SEP))


func test_a_hidden_block_takes_no_space_and_indices_close_up() -> void:
	var layout: ProgramBoard.Layout = _lay([_f("a"), _f("b"), _f("c")], {"hidden": "b"})
	assert_false(layout.tiles.has("b"))
	assert_eq(layout.info["c"]["index"], 1)
	assert_eq((layout.tiles["c"] as Rect2).position.y, ROW + SEP)


func test_hiding_a_repeat_hides_everything_inside_it() -> void:
	var layout: ProgramBoard.Layout = _lay([_repeat("r", [_f("a")]), _f("z")], {"hidden": "r"})
	assert_eq(layout.tiles.keys(), ["z"])
	assert_eq(layout.bodies.size(), 0)


func test_the_destination_note_gets_its_own_row() -> void:
	var blocks: Array = [_repeat("r", [_f("a")])]
	var plain: ProgramBoard.Layout = _lay(blocks)
	var noted: ProgramBoard.Layout = _lay(blocks, {"note": "r"})
	assert_eq(noted.height - plain.height, ProgramBoard.NOTE)
	assert_eq(noted.note.size.y, ProgramBoard.NOTE)
