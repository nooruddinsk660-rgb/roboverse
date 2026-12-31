extends SceneTree
## Screenshots of the app's pages, with the first two missions finished.
##   godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility \
##         -s tools/shot_app.gd -- <out_folder>


func _initialize() -> void:
	var folder: String = OS.get_cmdline_user_args()[0]
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.size = Vector2i(1280, 720)
	await process_frame
	var app: App = load("res://scenes/app/app.tscn").instantiate()
	app.save_path = App.NO_SAVE
	root.add_child(app)
	await _shot(folder, "welcome", 70)
	for number: int in 2:
		var id: String = app.session.get_mission_ids()[number]
		app.session.open_mission(id)
		app.session.get_editor().load_program(app.session.get_campaign().get_mission(id).reference)
		app.session.run()
		app.session.get_driver().step_ticks(500000)
	for where: String in ["home", "map", "brief", "garage", "journal", "parent"]:
		app.go(where, 2)
		await _shot(folder, where, 30)
	app.go("bench", 0)
	await _shot(folder, "bench", 60)
	app.session.get_editor().load_program(app.session.get_campaign().get_mission(app.session.get_mission_ids()[0]).reference)
	app.session.run()
	app.session.get_driver().step_ticks(500000)
	await _shot(folder, "complete", 150)
	quit()


func _shot(folder: String, name: String, frames: int) -> void:
	for _i: int in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [folder, name])
	print("saved ", name)
