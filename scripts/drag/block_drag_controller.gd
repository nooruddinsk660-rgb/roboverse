class_name BlockDragController
extends Node
## Drag and drop for blocks. Presses come from the tiles; movement and release
## are read globally so nothing is lost if the layout changes under the finger.
## It only asks the GameSession to edit, so the game's rules stay in one place.

## A block was put into the program by dragging (for the landing bounce).
signal placed(block_id: String)

const EDGE_ZONE: float = 40.0
const EDGE_SPEED: float = 600.0
const REACH: float = 60.0
## The held tile is never wider than this, so it does not hide where it is going.
const GHOST_WIDTH: float = 240.0

var session: GameSession = null
var board: ProgramBoard = null
var scroll: ScrollContainer = null
var layer: Control = null         # full screen, holds the ghost and the bin
var bin_area: Control = null      # the bin covers this
var sfx: SfxPlayer = null
var reduced_motion: bool = false
var bin := BinZone.new()
var gesture := DragGesture.new()

var _kind: String = ""            # "add" (from the palette) or "move"
var _type: String = ""
var _id: String = ""
var _source: BlockTile = null
var _grab := Vector2.ZERO
var _pointer := Vector2.ZERO
var _ghost: DragGhost = null
var _line: DropResolver.Line = null
var _scroll_at: float = 0.0
var _eat_tap: bool = false


func setup(game: GameSession, program_board: ProgramBoard, program_scroll: ScrollContainer,
		drag_layer: Control, controls: Control, sounds: SfxPlayer, bin_text: String) -> void:
	session = game
	board = program_board
	scroll = program_scroll
	layer = drag_layer
	bin_area = controls
	sfx = sounds
	bin.label_text = bin_text
	layer.add_child(bin)


## Makes a tile draggable. `block_id` is empty for a palette tile.
func watch(tile: BlockTile, block_id: String = "") -> void:
	tile.gui_input.connect(_on_tile_input.bind(tile, block_id))


## True while a release belongs to a drag or a scroll, so it must not also tap.
func eats_tap() -> bool:
	return _eat_tap


func is_dragging() -> bool:
	return gesture.is_dragging()


func get_ghost() -> DragGhost:
	return _ghost


static func edge_velocity(y: float, top: float, bottom: float) -> float:
	if y < top + EDGE_ZONE:
		return -EDGE_SPEED * clampf((top + EDGE_ZONE - y) / EDGE_ZONE, 0.0, 1.0)
	if y > bottom - EDGE_ZONE:
		return EDGE_SPEED * clampf((y - (bottom - EDGE_ZONE)) / EDGE_ZONE, 0.0, 1.0)
	return 0.0


## The index the editor wants, from an index counted without the dragged block.
static func editor_index(visual: int, parent: String, from_parent: String, from_index: int) -> int:
	return visual + 1 if parent == from_parent and visual > from_index else visual


func _on_tile_input(event: InputEvent, tile: BlockTile, block_id: String) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT or not button.pressed:
		return
	if gesture.state != DragGesture.State.IDLE:
		return
	_eat_tap = false
	_source = tile
	_id = block_id
	_kind = "add" if block_id.is_empty() else "move"
	_type = tile.block_type
	_pointer = button.global_position
	_grab = button.global_position - tile.global_position
	var can_scroll: bool = _kind == "move" and board.size.y > scroll.size.y + 1.0
	gesture.press(_pointer, can_scroll)


func _input(event: InputEvent) -> void:
	if gesture.state == DragGesture.State.IDLE:
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		_pointer = motion.position
		_act(gesture.move(_pointer))
		return
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT and not button.pressed:
		_pointer = button.position
		if button.canceled:  # the phone took the touch away: never treat that as a drop
			_eat_tap = true
			cancel()
		else:
			_act(gesture.release(_pointer))
		_forget_tap.call_deferred()


func _forget_tap() -> void:
	_eat_tap = false


func _act(event: int) -> void:
	match event:
		DragGesture.Event.DRAG_START:
			_start_drag()
		DragGesture.Event.DROP:
			_drop()
		DragGesture.Event.SCROLL_START:
			_eat_tap = true
			_scroll_at = scroll.scroll_vertical
			_scroll_by(-(gesture.last.y - gesture.start.y))
		DragGesture.Event.SCROLL_MOVE:
			_scroll_by(-gesture.step_delta().y)


func _scroll_by(amount: float) -> void:
	_scroll_at = clampf(_scroll_at + amount, 0.0, maxf(board.get_parent_control().size.y - scroll.size.y, 0.0))
	scroll.scroll_vertical = int(round(_scroll_at))


func _start_drag() -> void:
	_eat_tap = true
	if session.is_running() or not is_instance_valid(_source):
		cancel()
		return
	var editor: ProgramEditor = session.get_editor()
	if _kind == "add" and not editor.can_add(_type, "", ProgramEditor.APPEND).ok:
		session.add_block(_type, "", ProgramEditor.APPEND)  # says kindly why not
		_play("nope")
		gesture.cancel()
		return
	var label: String = _source.text
	var held := Vector2(minf(_source.size.x, GHOST_WIDTH), _source.size.y)
	_grab.x *= held.x / maxf(_source.size.x, 1.0)
	_ghost = DragGhost.new(_type, label, held, _source.seed_value)
	_ghost.reduced_motion = reduced_motion
	layer.add_child(_ghost)
	_scroll_at = scroll.scroll_vertical
	_line = null
	if _kind == "move":
		bin.global_position = bin_area.global_position
		bin.size = bin_area.size
		bin.set_hot(false)
		bin.visible = true
		board.set_drag_view(_id, "", -1)
	_play("pickup")
	_follow(0.0)


## Where each legal drop would be, measured on the list WITHOUT the gap.
func _lines(list_rect: Rect2) -> Array[DropResolver.Line]:
	var editor: ProgramEditor = session.get_editor()
	var hidden: String = _id if _kind == "move" else ""
	var still: ProgramBoard.Layout = board.still_layout(hidden)
	var at: Vector2 = board.global_position
	var blocks: Dictionary = {}
	for id: String in still.info:
		var info: Dictionary = still.info[id]
		var outer: Rect2 = info["outer"]
		blocks[id] = {"parent": info["parent"], "index": info["index"], "outer": Rect2(outer.position + at, outer.size)}
	var bodies: Dictionary = {}
	for id: String in still.bodies:
		var body: Rect2 = still.bodies[id]
		bodies[id] = Rect2(body.position + at, body.size)
	var slots: Array[InsertionSlot] = []
	if _kind == "add":
		slots = editor.get_valid_slots_for_add(_type)
	else:
		var from: Dictionary = board.still_layout("").info[_id]
		var parents: Array = [""] + still.bodies.keys()
		for parent: String in parents:
			var count: int = 0
			for id: String in still.info:
				if still.info[id]["parent"] == parent:
					count += 1
			for visual: int in count + 1:
				var real: int = editor_index(visual, parent, from["parent"], from["index"])
				if editor.can_move(_id, parent, real).ok:
					slots.append(InsertionSlot.make(parent, visual))
	return DropResolver.lines(slots, blocks, bodies, list_rect)


func _follow(delta: float) -> void:
	if _ghost == null:
		return
	var over_bin: bool = _kind == "move" and bin.get_global_rect().has_point(_pointer)
	bin.set_hot(over_bin)
	# over the bin the tile rides higher, so the crate and its words stay readable
	_ghost.place(_pointer - _grab + Vector2(0, -72 if over_bin else -10), delta)
	_ghost.set_small(over_bin)
	var line: DropResolver.Line = null
	var view: Rect2 = scroll.get_global_rect()
	if not over_bin and view.grow_individual(REACH, REACH * 0.5, REACH, REACH * 0.5).has_point(_pointer):
		var list_rect := Rect2(board.global_position, Vector2(board.size.x, maxf(board.size.y, view.size.y)))
		var lines: Array[DropResolver.Line] = _lines(list_rect)
		# aim half a row above the finger, so the gap opens right under it
		line = DropResolver.resolve(_pointer - Vector2(0, ProgramBoard.ROW * 0.5), lines, list_rect, _line)
		if line == null:  # empty space in the list means "at the end"
			for other: DropResolver.Line in lines:
				if other.parent_id.is_empty() and (line == null or other.index > line.index):
					line = other
	var changed: bool = (line == null) != (_line == null) or (line != null and not line.same_slot(_line))
	_line = line
	if changed and line != null:
		_play("tick")
	board.set_drag_view(_id if _kind == "move" else "",
			line.parent_id if line != null else "", line.index if line != null else -1)


func _drop() -> void:
	if _ghost == null:
		return
	_follow(0.0)
	var over_bin: bool = bin.hot
	var line: DropResolver.Line = _line
	var from_at: Vector2 = _ghost.global_position
	var real: int = 0
	if _kind == "move" and line != null:
		var from: Dictionary = board.still_layout("").info[_id]
		real = editor_index(line.index, line.parent_id, from["parent"], from["index"])
	_end_drag()
	var result: EditResult = null
	if over_bin:
		result = session.remove_block(_id)
		_play("trash")
		return
	if line != null:
		if _kind == "add":
			result = session.add_block(_type, line.parent_id, line.index)
		else:
			result = session.move_block(_id, line.parent_id, real)
	if result != null and result.ok and result.changed:
		board.seed_position(result.block_id, from_at)
		placed.emit(result.block_id)
		_play("drop")
	elif _kind == "move":
		board.seed_position(_id, from_at)  # glides back home


func _end_drag() -> void:
	if _ghost != null:
		layer.remove_child(_ghost)
		_ghost.queue_free()
		_ghost = null
	bin.visible = false
	bin.set_hot(false)
	_line = null
	board.clear_drag_view()


## Drops whatever is held without changing the program.
func cancel() -> void:
	gesture.cancel()
	_end_drag()


func _process(delta: float) -> void:
	if gesture.state == DragGesture.State.PRESSED:
		_act(gesture.tick(delta))
	if not gesture.is_dragging() or _ghost == null:
		return
	var view: Rect2 = scroll.get_global_rect()
	if _pointer.x > view.position.x - REACH and _pointer.x < view.end.x + REACH \
			and _pointer.y > view.position.y - EDGE_ZONE and _pointer.y < view.end.y + EDGE_ZONE:
		var speed: float = edge_velocity(_pointer.y, view.position.y, view.end.y)
		if speed != 0.0:
			_scroll_by(speed * delta)
	_follow(delta)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if gesture.state != DragGesture.State.IDLE and board != null:
			cancel()


func _play(sound: String) -> void:
	if sfx != null:
		sfx.play(sound)
