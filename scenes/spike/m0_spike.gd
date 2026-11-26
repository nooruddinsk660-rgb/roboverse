extends Node2D
## M0 ENGINEERING SPIKE. Proves the simulation kernel drives Pip correctly on a
## grid in a real Godot scene. Placeholder debug drawing only: this is not the
## product UI and is replaced by the real simulation scene in later milestones.
##
## Controls (tap or click):
##   left half of the screen  -> start the next demo
##   right half of the screen -> toggle 1x / 2x speed
##
## Every position drawn here is read from SimKernel; nothing in this file
## decides where Pip is.

const MISSION_PATH: String = "res://data/missions/w1_m4_repeat_the_steps.json"
const MARGIN: float = 48.0

# {title, commands, layout (null = Mission 4 map)}
var _demos: Array[Dictionary] = []
var _demo_index: int = -1
var _driver: SimDriver
var _title: String = ""
var _mission_rows: Array = []
var _last_message: String = ""


func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MISSION_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("M0 spike: could not read %s" % MISSION_PATH)
		return
	_mission_rows = (parsed as Dictionary)["layout"]
	_demos = [
		{
			"title": "Mission 4 reference: 4 x (forward, right, forward, left)",
			"commands": _commands("FRFLFRFLFRFLFRFL"),
			"rows": _mission_rows,
		},
		{
			"title": "Bump demo: second forward hits a wall",
			"commands": _commands("FF"),
			"rows": _mission_rows,
		},
		{
			"title": "Turn demo: 4 right turns then 4 left turns",
			"commands": _commands("RRRRLLLL"),
			"rows": _mission_rows,
		},
	]
	_driver = SimDriver.new()
	add_child(_driver)
	_driver.run_finished.connect(_on_run_finished)
	_start_next_demo()


func _commands(text: String) -> Array[int]:
	var out: Array[int] = []
	for i: int in text.length():
		out.append(SimCommand.from_id({"F": "forward", "L": "turn_left", "R": "turn_right"}[text[i]]))
	return out


func _start_next_demo() -> void:
	_demo_index = (_demo_index + 1) % _demos.size()
	var demo: Dictionary = _demos[_demo_index]
	var result: WorldGrid.ParseResult = WorldGrid.parse(demo["rows"])
	if not result.is_ok():
		push_error("M0 spike: demo map invalid: %s" % ", ".join(result.errors))
		return
	_title = demo["title"]
	_last_message = ""
	_driver.configure(result.grid, Heading.EAST)
	_driver.start(demo["commands"])


func _on_run_finished(outcome: int) -> void:
	var kernel: SimKernel = _driver.get_kernel()
	_last_message = "%s at tile %s after %d ticks%s" % [
		SimOutcome.id_of(outcome).to_upper(),
		str(kernel.get_grid_position()),
		kernel.get_tick_count(),
		", bolt collected" if kernel.is_bonus_collected() else "",
	]
	print("M0 demo '%s' finished: %s" % [_title, _last_message])


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton or event is InputEventScreenTouch):
		return
	if event is InputEventMouseButton and not (event as InputEventMouseButton).pressed:
		return
	if event is InputEventScreenTouch and not (event as InputEventScreenTouch).pressed:
		return
	var x: float = (event as InputEventMouse).position.x if event is InputEventMouse else (event as InputEventScreenTouch).position.x
	if x < get_viewport_rect().size.x * 0.5:
		_start_next_demo()
	else:
		_driver.set_speed(SimDriver.SPEED_2X if _driver.get_speed() == SimDriver.SPEED_1X else SimDriver.SPEED_1X)


func _physics_process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if _driver == null or _driver.get_kernel().get_grid() == null:
		return
	var kernel: SimKernel = _driver.get_kernel()
	var grid: WorldGrid = kernel.get_grid()
	var view: Vector2 = get_viewport_rect().size
	var tile: float = minf((view.x - MARGIN * 2.0) / grid.get_width(), (view.y - MARGIN * 3.0) / grid.get_height())
	var origin := Vector2((view.x - tile * grid.get_width()) * 0.5, MARGIN * 1.6)

	for y: int in grid.get_height():
		for x: int in grid.get_width():
			var rect := Rect2(origin + Vector2(x, y) * tile, Vector2(tile, tile))
			var colour := Color("3b4252") if grid.is_wall(x, y) else Color("e5e9f0")
			draw_rect(rect, colour)
			draw_rect(rect, Color("2e3440"), false, 2.0)
			if grid.is_goal(x, y):
				draw_rect(rect.grow(-tile * 0.2), Color("a3be8c"))
			if grid.is_bonus(x, y) and not kernel.is_bonus_collected():
				draw_circle(rect.get_center(), tile * 0.18, Color("ebcb8b"))

	# Pip: tile (i, j) has its centre at float pose (i, j), so add 0.5 for pixels.
	var centre: Vector2 = origin + (Vector2(kernel.get_animation_x(), kernel.get_animation_y()) + Vector2(0.5, 0.5)) * tile
	draw_set_transform(centre, kernel.get_animation_theta(), Vector2.ONE)
	draw_rect(Rect2(Vector2(-tile * 0.32, -tile * 0.25), Vector2(tile * 0.64, tile * 0.5)), Color("5e81ac"))
	draw_rect(Rect2(Vector2(-tile * 0.22, -tile * 0.36), Vector2(tile * 0.44, tile * 0.1)), Color("2e3440"))  # left wheel
	draw_rect(Rect2(Vector2(-tile * 0.22, tile * 0.26), Vector2(tile * 0.44, tile * 0.1)), Color("2e3440"))   # right wheel
	draw_colored_polygon(PackedVector2Array([
		Vector2(tile * 0.32, -tile * 0.12), Vector2(tile * 0.46, 0.0), Vector2(tile * 0.32, tile * 0.12),
	]), Color("bf616a"))  # nose points along the heading
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var font: Font = ThemeDB.fallback_font
	var wheels: Vector2 = kernel.get_wheel_speeds()
	draw_string(font, Vector2(MARGIN, 30.0), _title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
	var status: String = "tick %d | command %d/%d | speed %dx | wheels L %.2f R %.2f" % [
		kernel.get_tick_count(), _driver.get_command_cursor(), _driver.get_command_count(),
		_driver.get_speed(), wheels.x, wheels.y,
	]
	draw_string(font, Vector2(MARGIN, view.y - MARGIN * 0.9), status, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("d8dee9"))
	draw_string(font, Vector2(MARGIN, view.y - MARGIN * 0.35), _last_message if _last_message != "" else "running...", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("ebcb8b"))
