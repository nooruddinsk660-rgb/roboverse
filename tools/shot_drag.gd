extends SceneTree
## Saves a picture taken in the middle of a drag, driven by real input events.
##   godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility \
##         -s tools/shot_drag.gd -- <add|move|bin|run> <out.png>


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var what: String = args[0]
	DisplayServer.window_set_size(Vector2i(1600, 720))
	root.size = Vector2i(1600, 720)
	await process_frame
	var screen: GameScreen = load("res://scenes/game/game_screen.tscn").instantiate()
	screen.save_path = GameScreen.NO_SAVE
	root.add_child(screen)
	await _frames(4)
	screen.probe_enabled = false
	var session: GameSession = screen.session
	session.open_mission(session.get_mission_ids()[3])
	for type: String in ["repeat", "forward", "turn_left", "forward"]:
		session.tap_add(type)
	await _frames(8)
	var board: ProgramBoard = screen.get_board()
	var inner: Array[BlockNode] = session.get_editor().get_program().blocks[0].body
	var turn: BlockTile = board.get_tile(inner[1].id)
	if what == "run":
		session.run()
		session.get_driver().set_physics_process(false)
		session.get_driver().step_ticks(40)
	else:
		var source: BlockTile = screen.get_palette_button("turn_right") if what == "add" else turn
		var from: Vector2 = source.get_global_rect().get_center()
		var to: Vector2 = turn.get_global_rect().get_center() + Vector2(60, 0)
		if what == "bin":
			to = screen.get_run_button().get_global_rect().get_center() + Vector2(80, 30)
		elif what == "move":
			to = board.get_tile(inner[0].id).get_global_rect().get_center() + Vector2(50, -6)
		_button(from, true)
		for step: int in 12:
			_move(from.lerp(to, (step + 1) / 12.0))
			await process_frame
	await _frames(30)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[1])
	print("saved ", args[1])
	quit()


func _frames(count: int) -> void:
	for _i: int in count:
		await process_frame


func _button(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = at
	event.global_position = at
	root.push_input(event, true)


func _move(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = at
	event.global_position = at
	root.push_input(event, true)
