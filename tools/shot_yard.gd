extends SceneTree
## Renders the 3D yard for one mission (optionally after running its reference
## program for some ticks) and saves a PNG. Needs a display (xvfb-run).
##   godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility \
##         -s tools/shot_yard.gd -- <mission number> <out.png> [width] [height] [ticks]

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var number: int = int(args[0]) if args.size() > 0 else 1
	var out_path: String = args[1] if args.size() > 1 else "/tmp/yard.png"
	var width: int = int(args[2]) if args.size() > 2 else 1280
	var height: int = int(args[3]) if args.size() > 3 else 720
	var ticks: int = int(args[4]) if args.size() > 4 else 0
	root.size = Vector2i(width, height)
	var loaded: Campaign.LoadResult = Campaign.load_default()
	var campaign: Campaign = loaded.campaign
	var mission: MissionDefinition = campaign.get_mission(campaign.all_mission_ids()[number - 1])
	var view := YardView.new()
	root.add_child(view)
	view.set_view_size(Vector2(width, height))
	view.show_mission(mission.grid, mission.start_heading)
	if ticks > 0:
		var runner := ProgramRunner.new()
		runner.load_run(mission.grid, mission.start_heading, mission.reference, mission.rules)
		runner.start()
		for _i: int in ticks:
			runner.tick()
		view.bind_kernel(runner.get_kernel())
	for _i: int in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png(out_path)
	print("saved ", out_path)
	quit()
