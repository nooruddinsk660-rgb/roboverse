class_name ProgramBoard
extends Control
## Pip's program as a track of interlocking tiles. A Repeat wraps its blocks in a
## C-shaped frame. Positions come from the pure [method layout]; tiles glide to
## them, so a gap opens smoothly under a dragged block and the rest slide aside.

signal chip_pressed(block_id: String, is_repeat: bool)
signal repeat_changed(block_id: String, delta: int)
signal tile_added(tile: BlockTile, block_id: String)

const ROW: float = 64.0
const SEP: float = 4.0
const INDENT: float = 24.0
const LIP: float = 18.0
const NOTE: float = 28.0
const TAIL: float = 20.0
const ACTIVE_SHIFT: float = 10.0
const BUTTON_W: float = 60.0
const COUNT_W: float = 82.0
const GLIDE: float = 18.0


class Layout extends RefCounted:
	var tiles: Dictionary = {}   # id -> Rect2 of the tile (the header, for a Repeat)
	var info: Dictionary = {}    # id -> {"parent", "index", "outer"} as DropResolver wants
	var bodies: Dictionary = {}  # repeat id -> Rect2 of the inside
	var gap := Rect2()
	var note := Rect2()
	var height: float = 0.0


## `view`: "hidden" (a block being dragged), "gap_parent" + "gap_index" (where the
## gap opens, counted without the hidden block), "note" (Repeat that shows the note).
static func layout(blocks: Array[BlockNode], width: float, view: Dictionary = {}) -> Layout:
	var result := Layout.new()
	var end: float = _stack(result, blocks, "", 0.0, 0.0, width, view)
	result.height = maxf(end - SEP, 0.0)
	return result


static func _stack(result: Layout, blocks: Array[BlockNode], parent: String, x: float, y: float,
		width: float, view: Dictionary) -> float:
	var index: int = 0
	var gap_here: bool = view.get("gap_parent", "") == parent
	var gap_index: int = view.get("gap_index", -1)
	for block: BlockNode in blocks:
		if block.id == view.get("hidden", ""):
			continue
		if gap_here and gap_index == index:
			result.gap = Rect2(x, y, width - x, ROW)
			y += ROW + SEP
		var top: float = y
		var is_repeat: bool = block.is_repeat()
		var tile_width: float = width - x
		if is_repeat:
			tile_width -= 2.0 * BUTTON_W + COUNT_W + 3.0 * SEP
		result.tiles[block.id] = Rect2(x, y, tile_width, ROW)
		y += ROW + SEP
		if is_repeat:
			var body_top: float = y
			var before: float = y
			y = _stack(result, block.body, block.id, x + INDENT, y, width, view)
			if y == before:  # empty inside: keep room to drop into
				y += ROW * 0.75 + SEP
			if view.get("note", "") == block.id:
				result.note = Rect2(x + INDENT, y, width - x - INDENT, NOTE)
				y += NOTE
			result.bodies[block.id] = Rect2(x + INDENT, body_top, width - x - INDENT, y - body_top)
			y += LIP + SEP
		result.info[block.id] = {"parent": parent, "index": index, "outer": Rect2(x, top, width - x, y - SEP - top)}
		index += 1
	if gap_here and gap_index == index:
		result.gap = Rect2(x, y, width - x, ROW)
		y += ROW + SEP
	return y


var reduced_motion: bool = false
var _text_scale: float = 1.0
const TILE_FONT: int = 23
var _blocks: Array[BlockNode] = []
var _names: Callable
var _times_word: String = "times"
var _note_text: String = ""
var _selected: String = ""
var _destination: String = ""
var _tiles: Dictionary = {}
var _extras: Dictionary = {}  # repeat id -> [minus, count label, plus]
var _types: Dictionary = {}
var _counts: Dictionary = {}
var _numbers: Dictionary = {}
var _targets: Dictionary = {}
var _view: Dictionary = {}
var _layout: Layout = Layout.new()
var _active_id: String = ""
var _active_repeat: String = ""
var _pass_text: String = ""
var _note: Label = null
var _time: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func configure(names: Callable, times_word: String, note_text: String) -> void:
	_names = names
	_times_word = times_word
	_note_text = note_text


## The large-text setting grows the words on the program's tiles.
func set_text_scale(factor: float) -> void:
	_text_scale = factor
	for id: String in _tiles:
		(_tiles[id] as BlockTile).add_theme_font_size_override("font_size", roundi(TILE_FONT * factor))


func set_program(blocks: Array[BlockNode], selected: String, destination: String) -> void:
	_blocks = blocks
	_selected = selected
	_destination = destination
	_types.clear()
	_counts.clear()
	_numbers.clear()
	_scan(blocks)
	for id: String in _tiles.keys():
		if not _types.has(id) or (_tiles[id] as BlockTile).block_type != _types[id]:
			_drop_tile(id)
	for id: String in _types:
		if not _tiles.has(id):
			_make_tile(id)
		var tile: BlockTile = _tiles[id]
		tile.setup(_types[id], "%d   %s" % [_numbers[id], _names.call(_types[id])])
		tile.set_state(id == _selected and _active_id.is_empty(), id == _active_id)
	_relayout()


func _scan(blocks: Array[BlockNode]) -> void:
	for block: BlockNode in blocks:
		_types[block.id] = block.type
		_counts[block.id] = block.count
		_numbers[block.id] = _numbers.size() + 1
		_scan(block.body)


func _make_tile(id: String) -> void:
	var tile := BlockTile.new()
	tile.block_type = _types[id]
	tile.seed_value = hash(id)
	add_child(tile)
	tile.add_theme_font_size_override("font_size", roundi(TILE_FONT * _text_scale))
	var is_repeat: bool = _types[id] == ProgramSchema.TYPE_REPEAT
	tile.pressed.connect(func() -> void: chip_pressed.emit(id, is_repeat))
	_tiles[id] = tile
	tile_added.emit(tile, id)
	if not is_repeat:
		return
	var minus: Button = _count_button("-", id, -1)
	var count := Label.new()
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	count.add_theme_font_size_override("font_size", 21)
	add_child(count)
	_extras[id] = [minus, count, _count_button("+", id, 1)]


func _count_button(label: String, id: String, delta: int) -> Button:
	var button := Button.new()
	button.text = label
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(BUTTON_W, ROW)
	button.add_theme_font_size_override("font_size", 30)
	GameTheme.apply_button_look(button, GameTheme.REPEAT, GameTheme.BLOCK_INK)
	button.pressed.connect(func() -> void: repeat_changed.emit(id, delta))
	add_child(button)
	return button


func _drop_tile(id: String) -> void:
	var doomed: Array = [_tiles[id]] + _extras.get(id, [])
	for node: Control in doomed:
		remove_child(node)
		node.queue_free()
	_tiles.erase(id)
	_extras.erase(id)
	_targets.erase(id)


func _relayout() -> void:
	var width: float = size.x if size.x > 100.0 else 400.0
	_view["note"] = _destination
	_layout = layout(_blocks, width, _view)
	custom_minimum_size = Vector2(0, _layout.height + TAIL)
	for id: String in _tiles:
		var tile: BlockTile = _tiles[id]
		var hidden: bool = not _layout.tiles.has(id)
		tile.modulate.a = 0.0 if hidden else 1.0
		for extra: Control in _extras.get(id, []):
			extra.visible = not hidden
		if hidden:
			continue
		var rect: Rect2 = _layout.tiles[id]
		if id == _active_id:
			rect.position.x += ACTIVE_SHIFT
		var is_new: bool = not _targets.has(id)
		_targets[id] = rect.position
		tile.size = rect.size
		if is_new or reduced_motion:
			tile.position = rect.position
		_place_extras(id)
	# the blocks inside a dragged Repeat are not in the layout, so they hide with it
	if _note == null:
		_note = Label.new()
		_note.add_theme_font_size_override("font_size", 19)
		_note.add_theme_color_override("font_color", GameTheme.WARN)
		add_child(_note)
	_note.text = _note_text
	_note.visible = _layout.note.size.y > 0.0
	_note.position = _layout.note.position + Vector2(4, 2)
	queue_redraw()


func _place_extras(id: String) -> void:
	if not _extras.has(id):
		return
	var tile: BlockTile = _tiles[id]
	var x: float = tile.position.x + tile.size.x + SEP
	var parts: Array = _extras[id]
	var count: Label = parts[1]
	(parts[0] as Button).position = Vector2(x, tile.position.y)
	(parts[0] as Button).size = Vector2(BUTTON_W, ROW)
	count.position = Vector2(x + BUTTON_W + SEP, tile.position.y)
	count.size = Vector2(COUNT_W, ROW)
	count.text = _pass_text if id == _active_repeat else "%d %s" % [_counts[id], _times_word]
	(parts[2] as Button).position = Vector2(x + BUTTON_W + COUNT_W + 2.0 * SEP, tile.position.y)
	(parts[2] as Button).size = Vector2(BUTTON_W, ROW)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _names.is_valid():
		_relayout()


func _process(delta: float) -> void:
	_time += delta
	var blend: float = 1.0 - exp(-GLIDE * delta)
	var moved: bool = false
	for id: String in _targets:
		var tile: BlockTile = _tiles[id]
		var target: Vector2 = _targets[id]
		if tile.position.distance_squared_to(target) > 0.25:
			tile.position = tile.position.lerp(target, blend)
			moved = true
		elif tile.position != target:
			tile.position = target
			moved = true
		else:
			continue
		_place_extras(id)
	if moved or _layout.gap.size.y > 0.0:
		queue_redraw()


## Puts every tile where it belongs at once (tests and reduced motion).
func snap() -> void:
	for id: String in _targets:
		(_tiles[id] as BlockTile).position = _targets[id]
		_place_extras(id)
	queue_redraw()


func _draw() -> void:
	for id: String in _extras:
		if _layout.info.has(id):
			_draw_wrapper(id)
	if _layout.gap.size.y > 0.0:
		_draw_gap(_layout.gap)


## The C-shaped frame that holds a Repeat's blocks; it follows the header tile.
func _draw_wrapper(id: String) -> void:
	var tile: BlockTile = _tiles[id]
	var outer: Rect2 = _layout.info[id]["outer"]
	var shift: Vector2 = tile.position - (_layout.tiles[id] as Rect2).position
	var x: float = outer.position.x + shift.x
	var top: float = tile.position.y + ROW - 6.0
	var bottom: float = outer.end.y + shift.y
	var right: float = outer.end.x
	var colour: Color = GameTheme.REPEAT.darkened(0.12)
	var shape := PackedVector2Array([
		Vector2(x, top), Vector2(x + INDENT - 6, top), Vector2(x + INDENT - 6, bottom - LIP - 6),
		Vector2(x + INDENT, bottom - LIP), Vector2(right, bottom - LIP), Vector2(right, bottom - 6),
		Vector2(right - 6, bottom), Vector2(x + 6, bottom), Vector2(x, bottom - 6)])
	draw_colored_polygon(BlockArt.shifted(shape, Vector2(0, BlockArt.DEPTH)), colour.darkened(0.45))
	draw_colored_polygon(shape, colour)
	draw_polyline(PackedVector2Array([shape[2], shape[3], shape[4]]), colour.lightened(0.45), 2.0, true)
	draw_line(Vector2(x + 2, top), Vector2(x + 2, bottom - 6), colour.lightened(0.4), 2.0, true)


func _draw_gap(rect: Rect2) -> void:
	var pulse: float = 0.5 + 0.5 * sin(_time * 8.0)
	var shape: PackedVector2Array = BlockArt.shifted(BlockArt.tile_points(rect.size), rect.position)
	draw_colored_polygon(shape, Color(1.0, 0.93, 0.6, 0.14 + 0.08 * pulse))
	shape.append(shape[0])
	for i: int in shape.size() - 1:
		draw_dashed_line(shape[i], shape[i + 1], Color(1.0, 0.9, 0.5, 0.75 + 0.25 * pulse), 3.0, 10.0, true, true)


# --------------------------------------------------------------- for dragging --

func set_drag_view(hidden_id: String, gap_parent: String, gap_index: int) -> void:
	if _view.get("hidden", "") == hidden_id and _view.get("gap_parent", "") == gap_parent \
			and _view.get("gap_index", -1) == gap_index:
		return
	_view = {"hidden": hidden_id, "gap_parent": gap_parent, "gap_index": gap_index}
	_relayout()


func clear_drag_view() -> void:
	_view = {}
	_relayout()


## The layout with no gap (and without the dragged block): what a finger aims at.
func still_layout(hidden_id: String) -> Layout:
	return layout(_blocks, size.x if size.x > 100.0 else 400.0, {"hidden": hidden_id, "note": _destination})


## Makes a tile start from where the finger let go, then glide home.
func seed_position(id: String, global_at: Vector2) -> void:
	if _tiles.has(id) and not reduced_motion:
		(_tiles[id] as BlockTile).position = global_at - global_position
		_place_extras(id)


## The execution cursor: the running block slides out and glows, and its Repeat
## shows which pass it is on. Empty strings switch it off.
func set_active(block_id: String, repeat_id: String = "", pass_text: String = "") -> bool:
	if block_id == _active_id and repeat_id == _active_repeat and pass_text == _pass_text:
		return false
	_active_id = block_id
	_active_repeat = repeat_id
	_pass_text = pass_text
	for id: String in _tiles:
		(_tiles[id] as BlockTile).set_state(id == _selected and _active_id.is_empty(), id == _active_id)
	_relayout()
	return true


func get_tile(id: String) -> BlockTile:
	return _tiles.get(id, null)


func get_tile_ids() -> Array:
	return _tiles.keys()


func get_gap_rect() -> Rect2:
	return _layout.gap


func get_active_id() -> String:
	return _active_id


func get_count_text(repeat_id: String) -> String:
	return (_extras[repeat_id][1] as Label).text if _extras.has(repeat_id) else ""
