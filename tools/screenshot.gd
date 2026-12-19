extends SceneTree
## Renders a scene for a few frames and saves a PNG, so a screen can be checked by eye.
## Usage (needs a display, e.g. xvfb-run):
##   godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility \
##         -s tools/screenshot.gd -- res://scenes/x.tscn out.png [frames] [width] [height]

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var scene_path: String = args[0] if args.size() > 0 else "res://scenes/devcheck/device_check.tscn"
	var out_path: String = args[1] if args.size() > 1 else "/tmp/shot.png"
	var frames: int = int(args[2]) if args.size() > 2 else 10
	var width: int = int(args[3]) if args.size() > 3 else 1280
	var height: int = int(args[4]) if args.size() > 4 else 720
	DisplayServer.window_set_size(Vector2i(width, height))
	root.size = Vector2i(width, height)
	await process_frame
	await process_frame
	var packed: PackedScene = load(scene_path)
	var instance: Node = packed.instantiate()
	root.add_child(instance)
	for _i: int in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var error: int = image.save_png(out_path)
	print("saved %s (%dx%d) error=%d" % [out_path, image.get_width(), image.get_height(), error])
	quit()
