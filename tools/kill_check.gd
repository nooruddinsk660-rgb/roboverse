extends SceneTree
## Proves a killed game loses nothing. `build` adds blocks, starts a run and then
## waits to be killed; `check` starts again and prints what came back.
##   godot --headless --path . -s tools/kill_check.gd -- build|check


func _initialize() -> void:
	var screen: GameScreen = load("res://scenes/game/game_screen.tscn").instantiate()
	screen.save_path = "user://kill_check.json"
	root.add_child(screen)
	await process_frame
	var session: GameSession = screen.session
	if OS.get_cmdline_user_args()[0] == "build":
		session.open_mission(session.get_mission_ids()[1])
		for type: String in ["forward", "turn_left", "forward"]:
			session.tap_add(type)
		session.run()
		print("READY running=", session.is_running())
		return
	print("BACK mission=", session.get_mission_number(), " blocks=",
			session.get_editor().get_program().blocks.map(func(b: BlockNode) -> String: return b.type))
	DirAccess.remove_absolute("user://kill_check.json")
	DirAccess.remove_absolute("user://kill_check.json.bak")
	quit()
