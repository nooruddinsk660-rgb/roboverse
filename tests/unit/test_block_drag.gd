extends GutTest
## Drag and drop on the real screen, driven by mouse events (touch is emulated
## as mouse on the phone). Nothing is called on the controller directly.

var _screen: GameScreen = null
var _phone: SubViewport = null


## The screen gets its own phone-sized viewport: GUT's window covers the main one.
func before_each() -> void:
	_phone = SubViewport.new()
	_phone.size = Vector2i(1280, 720)
	_phone.handle_input_locally = true
	add_child_autofree(_phone)
	_screen = load("res://scenes/game/game_screen.tscn").instantiate()
	_phone.add_child(_screen)
	await _frames(3)


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame


func _open(number: int, types: Array = []) -> void:
	_screen.session.open_mission(_screen.session.get_mission_ids()[number - 1])
	for type: String in types:
		_screen.session.tap_add(type)
	await _frames(2)
	_screen.get_board().snap()


func _event_button(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.pressed = down
	event.position = at
	event.global_position = at
	_phone.push_input(event, true)


func _event_move(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = at
	event.global_position = at
	_phone.push_input(event, true)


## Press, travel sideways first (that always means "drag"), then go to the target.
func _drag(from: Vector2, to: Vector2, release: bool = true) -> void:
	_event_button(from, true)
	_event_move(from + Vector2(-30, 0))
	await _frames(1)
	for step: int in 4:
		_event_move((from + Vector2(-30, 0)).lerp(to, (step + 1) / 4.0))
		await _frames(1)
	if release:
		_event_button(to, false)
		await _frames(2)
		_screen.get_board().snap()


func _program() -> Array[BlockNode]:
	return _screen.session.get_editor().get_program().blocks


func _types(blocks: Array[BlockNode]) -> Array:
	return blocks.map(func(block: BlockNode) -> String: return block.type)


func _centre(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


func _tile(block: BlockNode) -> BlockTile:
	return _screen.get_board().get_tile(block.id)


## Where to put the finger to drop just above / below a tile.
func _above(block: BlockNode) -> Vector2:
	return _tile(block).get_global_rect().position + Vector2(120, 26)


func _below(block: BlockNode) -> Vector2:
	var rect: Rect2 = _tile(block).get_global_rect()
	return Vector2(rect.position.x + 120, rect.end.y + 34)


func test_dragging_from_the_palette_adds_a_block_once() -> void:
	await _open(2)
	var target: Vector2 = _screen.get_program_scroll().get_global_rect().position + Vector2(150, 50)
	await _drag(_centre(_screen.get_palette_button("forward")), target)
	assert_eq(_types(_program()), ["forward"], "one block, not a second one from the tap")


func test_a_plain_tap_still_adds() -> void:
	await _open(2)
	var at: Vector2 = _centre(_screen.get_palette_button("turn_left"))
	_event_button(at, true)
	await _frames(1)
	_event_button(at, false)
	await _frames(2)
	assert_eq(_types(_program()), ["turn_left"])


func test_dropping_between_two_blocks_inserts_there() -> void:
	await _open(2, ["forward", "forward"])
	await _drag(_centre(_screen.get_palette_button("turn_left")), _above(_program()[1]))
	assert_eq(_types(_program()), ["forward", "turn_left", "forward"])


func test_reordering_moves_a_block_up_and_down() -> void:
	await _open(2, ["forward", "turn_left", "turn_right"])
	await _drag(_centre(_tile(_program()[2])), _above(_program()[0]))
	assert_eq(_types(_program()), ["turn_right", "forward", "turn_left"])
	await _drag(_centre(_tile(_program()[0])), _below(_program()[2]))
	assert_eq(_types(_program()), ["forward", "turn_left", "turn_right"])


func test_letting_go_where_it_was_changes_nothing() -> void:
	await _open(2, ["forward", "turn_left"])
	var before: int = _screen.session.get_editor().get_block_count()
	var undo_off: bool = _screen.get_undo_button().disabled
	await _drag(_centre(_tile(_program()[1])), _centre(_tile(_program()[1])) + Vector2(0, 6))
	assert_eq(_types(_program()), ["forward", "turn_left"])
	assert_eq(_screen.session.get_editor().get_block_count(), before)
	assert_eq(_screen.get_undo_button().disabled, undo_off)


func test_dragging_to_the_bin_removes_and_undo_brings_it_back() -> void:
	await _open(2, ["forward", "turn_left"])
	await _drag(_centre(_tile(_program()[0])), _centre(_screen.get_run_button()))
	assert_eq(_types(_program()), ["turn_left"])
	_screen.session.undo()
	assert_eq(_types(_program()), ["forward", "turn_left"])


func test_dropping_far_away_cancels() -> void:
	await _open(2, ["forward"])
	await _drag(_centre(_screen.get_palette_button("turn_left")), Vector2(200, 400))
	assert_eq(_types(_program()), ["forward"])
	await _drag(_centre(_tile(_program()[0])), Vector2(200, 400))
	assert_eq(_types(_program()), ["forward"])
	assert_almost_eq(_tile(_program()[0]).modulate.a, 1.0, 0.001, "the tile is shown again")


func test_a_block_can_be_dragged_into_a_repeat() -> void:
	await _open(4, ["repeat"])
	_screen.session.select_top_level()
	await _frames(1)
	var header: Rect2 = _tile(_program()[0]).get_global_rect()
	await _drag(_centre(_screen.get_palette_button("forward")),
			Vector2(header.position.x + 100, header.end.y + 50))
	assert_eq(_program().size(), 1)
	assert_eq(_types(_program()[0].body), ["forward"])


func test_the_gap_opens_under_the_finger_while_dragging() -> void:
	await _open(2, ["forward", "forward"])
	await _drag(_centre(_screen.get_palette_button("turn_left")), _above(_program()[1]), false)
	assert_gt(_screen.get_board().get_gap_rect().size.y, 0.0)
	assert_eq(_screen.get_board().get_gap_rect().position.y, ProgramBoard.ROW + ProgramBoard.SEP)
	_screen.get_drag().cancel()
	assert_eq(_screen.get_board().get_gap_rect().size.y, 0.0)
	assert_null(_screen.get_drag().get_ghost())


func test_holding_still_picks_a_block_up() -> void:
	await _open(2, ["forward"])
	_event_button(_centre(_tile(_program()[0])), true)
	for _i: int in 400:
		await _frames(1)
		if _screen.get_drag().is_dragging():
			break
		await get_tree().create_timer(0.02).timeout
	assert_true(_screen.get_drag().is_dragging())
	_event_button(_centre(_tile(_program()[0])), false)


func test_a_full_program_cannot_be_dragged_into_and_says_why() -> void:
	await _open(1, ["forward", "forward", "forward", "forward", "forward", "forward"])
	await _drag(_centre(_screen.get_palette_button("forward")), _above(_program()[0]))
	assert_eq(_program().size(), 6)
	assert_gt(_screen.get_feedback_lines().size(), 0)
	assert_null(_screen.get_drag().get_ghost())


func test_nothing_can_be_dragged_while_pip_is_running() -> void:
	await _open(2, ["forward", "turn_left"])
	_screen.session.run()
	await _frames(1)
	await _drag(_centre(_tile(_program()[0])), _centre(_screen.get_run_button()))
	assert_eq(_types(_program()), ["forward", "turn_left"])
	assert_null(_screen.get_drag().get_ghost())


func test_the_cursor_follows_the_running_block_and_repeat_pass() -> void:
	await _open(4, ["repeat", "forward", "turn_left"])
	var repeat: BlockNode = _program()[0]
	_screen.session.run()
	var driver: SimDriver = _screen.session.get_driver()
	driver.set_physics_process(false)
	var seen: Array[String] = []
	var passes: Array[String] = []
	for _i: int in 200:
		driver.step_ticks(1)
		if not _screen.session.is_running():
			break
		_screen._update_cursor()
		var id: String = _screen.get_board().get_active_id()
		if not id.is_empty() and (seen.is_empty() or seen.back() != id):
			seen.append(id)
		var text: String = _screen.get_board().get_count_text(repeat.id)
		if passes.is_empty() or passes.back() != text:
			passes.append(text)
		if not seen.is_empty():
			assert_false(id.is_empty(), "never flickers off between blocks")
	assert_eq(seen.slice(0, 2), [repeat.body[0].id, repeat.body[1].id])
	assert_has(passes, "1 of 2")
	_screen.session.reset_run()
	await _frames(1)
	assert_eq(_screen.get_board().get_active_id(), "")
	assert_eq(_screen.get_board().get_count_text(repeat.id), "2 times")


func test_edge_scrolling_speed_grows_toward_the_edge() -> void:
	assert_eq(BlockDragController.edge_velocity(200.0, 100.0, 400.0), 0.0)
	assert_eq(BlockDragController.edge_velocity(120.0, 100.0, 400.0), -BlockDragController.EDGE_SPEED * 0.5)
	assert_eq(BlockDragController.edge_velocity(400.0, 100.0, 400.0), BlockDragController.EDGE_SPEED)
	assert_eq(BlockDragController.edge_velocity(50.0, 100.0, 400.0), -BlockDragController.EDGE_SPEED)


func test_indices_skip_the_dragged_block() -> void:
	assert_eq(BlockDragController.editor_index(0, "", "", 1), 0)
	assert_eq(BlockDragController.editor_index(1, "", "", 1), 1, "back where it was")
	assert_eq(BlockDragController.editor_index(2, "", "", 1), 3)
	assert_eq(BlockDragController.editor_index(2, "r", "", 1), 2)


func test_a_long_program_scrolls_on_a_vertical_pull_instead_of_dragging() -> void:
	await _open(3, ["forward", "forward", "forward", "forward", "forward", "forward", "forward", "forward", "forward"])
	await _frames(2)
	var from: Vector2 = _centre(_tile(_program()[2]))
	_event_button(from, true)
	_event_move(from + Vector2(0, -60))
	await _frames(1)
	assert_false(_screen.get_drag().is_dragging())
	assert_gt(_screen.get_program_scroll().scroll_vertical, 0)
	_event_button(from + Vector2(0, -60), false)
	await _frames(2)
	assert_eq(_program().size(), 9)


func _ghost_is_gone() -> void:
	assert_null(_screen.get_drag().get_ghost())
	assert_false(_screen.get_drag().bin.visible)


func test_pressing_run_mid_drag_puts_the_block_back() -> void:
	await _open(2, ["forward", "turn_left"])
	await _drag(_centre(_tile(_program()[0])), _centre(_screen.get_run_button()), false)
	assert_true(_screen.get_drag().bin.visible)
	_screen.session.run()
	_ghost_is_gone()
	_event_button(_centre(_screen.get_run_button()), false)
	await _frames(1)
	assert_eq(_types(_program()), ["forward", "turn_left"])


func test_changing_mission_mid_drag_drops_the_block() -> void:
	await _open(2, ["forward"])
	await _drag(_centre(_tile(_program()[0])), _centre(_screen.get_run_button()), false)
	_screen.session.open_mission(_screen.session.get_mission_ids()[0])
	_ghost_is_gone()


func test_a_cancelled_touch_never_edits() -> void:
	await _open(2, ["forward", "turn_left"])
	var bin: Vector2 = _centre(_screen.get_run_button())
	await _drag(_centre(_tile(_program()[0])), bin, false)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = false
	event.canceled = true
	event.position = bin
	event.global_position = bin
	_phone.push_input(event, true)
	await _frames(1)
	assert_eq(_types(_program()), ["forward", "turn_left"])
	_ghost_is_gone()


func test_a_palette_block_released_over_the_controls_is_not_added() -> void:
	await _open(2, ["forward"])
	await _drag(_centre(_screen.get_palette_button("turn_left")), _centre(_screen.get_run_button()))
	assert_eq(_types(_program()), ["forward"])


func test_the_held_tile_is_narrow_enough_to_see_past() -> void:
	await _open(2, ["forward"])
	await _drag(_centre(_tile(_program()[0])), _centre(_screen.get_run_button()), false)
	assert_lte(_screen.get_drag().get_ghost().size.x, BlockDragController.GHOST_WIDTH)
	assert_lt(_screen.get_drag().get_ghost().modulate.a, 1.0, "see-through over the bin")
	_screen.get_drag().cancel()


func test_a_missed_drop_below_the_program_goes_to_the_end() -> void:
	await _open(2, ["forward"])
	var view: Rect2 = _screen.get_program_scroll().get_global_rect()
	await _drag(_centre(_screen.get_palette_button("turn_right")), Vector2(view.position.x + 150, view.end.y - 8))
	assert_eq(_types(_program()), ["forward", "turn_right"])


func test_dragging_a_palette_block_back_onto_itself_adds_nothing() -> void:
	await _open(2)
	var home: Vector2 = _centre(_screen.get_palette_button("forward"))
	await _drag(home, home)
	assert_eq(_program().size(), 0, "the release must not count as a tap")


func test_the_block_that_bumped_is_scrolled_into_view() -> void:
	await _open(2, ["forward", "forward", "forward", "forward", "forward", "forward"])
	var scroll: ScrollContainer = _screen.get_program_scroll()
	scroll.scroll_vertical = 1000
	_screen.session.run()
	_screen.session.get_driver().step_ticks(500000)
	await _frames(8)
	var culprit: String = _screen.get_glow_block_id()
	assert_ne(culprit, "", "the run bumps and names a block")
	var tile: BlockTile = _screen.get_board().get_tile(culprit)
	assert_true(scroll.get_global_rect().grow(2.0).encloses(tile.get_global_rect()),
			"%s inside %s" % [tile.get_global_rect(), scroll.get_global_rect()])
