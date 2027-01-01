extends SceneTree
## Plays the game screen like a child would and saves a PNG. Needs a display.
##   godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility \
##         -s tools/shot_play.gd -- <mission number> <letters> <ticks> <out.png> [width] [height] [hint level] [3d|flat|info] [freeze seconds]
## <letters>: F = Move Forward, L = Turn Left, R = Turn Right; "-" for none.
## <ticks>: simulation ticks to run before the picture (-1 = run to the end).
## [hint level]: ask for this many hints after the run (0 = none).

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var number: int = int(args[0]) if args.size() > 0 else 1
	var letters: String = args[1] if args.size() > 1 else "-"
	var ticks: int = int(args[2]) if args.size() > 2 else 0
	var out_path: String = args[3] if args.size() > 3 else "/tmp/play.png"
	var width: int = int(args[4]) if args.size() > 4 else 1280
	var height: int = int(args[5]) if args.size() > 5 else 720
	var hints: int = int(args[6]) if args.size() > 6 else 0
	var mode: String = args[7] if args.size() > 7 else "3d"
	var freeze: float = float(args[8]) if args.size() > 8 else -1.0
	DisplayServer.window_set_size(Vector2i(width, height))
	root.size = Vector2i(width, height)
	await process_frame
	var screen: GameScreen = load("res://scenes/game/game_screen.tscn").instantiate()
	screen.save_path = GameScreen.NO_SAVE
	root.add_child(screen)
	for _i: int in 4:
		await process_frame
	var session: GameSession = screen.session
	screen.probe_enabled = false
	if mode == "flat":
		screen.use_flat_view("screenshot test")
	if mode == "info":
		screen.get_info_button().pressed.emit()
	session.open_mission(session.get_mission_ids()[number - 1])
	for letter: String in letters:
		match letter:
			"F":
				session.tap_add("forward")
			"L":
				session.tap_add("turn_left")
			"R":
				session.tap_add("turn_right")
			"P":
				session.tap_add("repeat")
	for _i: int in 3:
		await process_frame
	if letters != "-":
		session.run()
		if ticks < 0:
			session.get_driver().step_ticks(200000)
		else:
			session.get_driver().step_ticks(ticks)
	for _i: int in hints:
		session.request_hint()
	if freeze >= 0.0:
		# Freeze the effects: stop the screen's own clock and advance them by hand, so a
		# slow software renderer cannot age the particles away before the picture is taken.
		screen.set_process(false)
		for _i: int in 12:
			screen.feel.step(freeze / 12.0)
			screen.get_confetti()._process(freeze / 12.0)
		screen.get_confetti().set_process(false)
	for _i: int in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png(out_path)
	print("saved ", out_path, " ", image.get_width(), "x", image.get_height())
	quit()
