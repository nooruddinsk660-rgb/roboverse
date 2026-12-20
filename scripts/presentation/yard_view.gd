class_name YardView
extends Node3D
## The 3D picture of a mission: the yard, Pip, a tilted camera, lights, and a
## little life (a swaying flag, a spinning bolt, a bump wobble).
##
## It READS the simulation (pose, wheel speeds, bolt collected) and never changes
## it. Outcomes come from the kernel, not from anything seen here.

const PITCH_DEG: float = 64.0
const FOV_DEG: float = 30.0
const FIT_MARGIN: float = 0.06
const NEAR: float = 0.5

var _yard: Yard = null
var _pip: PipModel = null
var _camera: Camera3D = null
var _kernel: SimKernel = null
var _screen_size: Vector2 = Vector2(1280, 720)
var _region: Rect2 = Rect2(Vector2.ZERO, Vector2(1280, 720))
var _time: float = 0.0
var _wobble: float = 0.0
var _bolt_was_there: bool = true
var _bolt_pop: float = 0.0


func _init() -> void:
	name = "YardView"
	_camera = Camera3D.new()
	_camera.name = "Camera"
	_camera.fov = FOV_DEG
	_camera.near = NEAR
	_camera.far = 80.0
	# A frustum camera lets the picture sit in just part of the screen (beside the
	# controls) while the 3D is drawn straight into the main window. Drawing into a
	# separate sub-window is what failed on the first phone.
	_camera.projection = Camera3D.PROJECTION_FRUSTUM
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_camera.size = 2.0 * NEAR * tan(deg_to_rad(FOV_DEG) * 0.5)
	_camera.current = true
	add_child(_camera)
	_add_environment()
	_add_lights()
	_pip = PipModel.new()
	add_child(_pip)


## Shows a mission's map. Safe to call again for another mission.
func show_mission(grid: WorldGrid, start_heading: int) -> void:
	if _yard != null:
		remove_child(_yard)
		_yard.queue_free()
	_yard = YardBuilder.build(grid)
	add_child(_yard)
	_bolt_was_there = _yard.bolt != null
	_bolt_pop = 0.0
	var start: Vector2i = grid.get_start()
	_pip.set_pose(start.x, start.y, Heading.angle(start_heading))
	refit()


## Follows this kernel from now on (its animation pose is read every frame).
func bind_kernel(kernel: SimKernel) -> void:
	_kernel = kernel


## The picture fills the whole view.
func set_view_size(size: Vector2) -> void:
	set_screen_region(size, Rect2(Vector2.ZERO, size))


## The window is `screen_size` (canvas units) and the picture must sit inside
## `region` (also canvas units), for example the area left of the control panel.
func set_screen_region(screen_size: Vector2, region: Rect2) -> void:
	_screen_size = screen_size
	_region = region
	refit()


func get_region() -> Rect2:
	return _region


func get_pip() -> PipModel:
	return _pip


func get_yard() -> Yard:
	return _yard


func get_camera() -> Camera3D:
	return _camera


## A short sideways wobble, used when Pip bumps.
func wobble() -> void:
	_wobble = 1.0


## Moves the camera so the whole map is visible inside the picture region, with a margin.
func refit() -> void:
	if _yard == null or _screen_size.x < 1.0 or _screen_size.y < 1.0:
		return
	var centre: Vector3 = _yard.get_centre()
	var fit: Dictionary = fit_region(_yard.get_frame_points(), centre, PITCH_DEG, FOV_DEG, _screen_size, _region, FIT_MARGIN)
	var pitch: float = deg_to_rad(PITCH_DEG)
	var offset := Vector3(0.0, sin(pitch), cos(pitch)) * float(fit["distance"])
	_camera.look_at_from_position(centre + offset, centre, Vector3.UP)
	var shift: Vector2 = fit["shift"]
	_camera.frustum_offset = shift * NEAR


## Camera placement for a picture that must fit inside `region` of a window of
## `screen_size` (both in the same units). Returns {distance, shift}: how far back
## the camera sits (looking at `centre` from the south, tilted by `pitch_deg`), and
## the sideways/vertical shift of the view (in tangent units) that centres the map
## in the region. Pure maths, so tests can check it without drawing anything.
static func fit_region(points: Array[Vector3], centre: Vector3, pitch_deg: float, fov_deg: float,
		screen_size: Vector2, region: Rect2, margin: float) -> Dictionary:
	var aspect: float = screen_size.x / maxf(screen_size.y, 1.0)
	var tan_half: float = tan(deg_to_rad(fov_deg) * 0.5)
	# The region as a box in normalised screen coordinates (-1..1, y up), then shrunk by the margin.
	var left: float = 2.0 * region.position.x / screen_size.x - 1.0
	var right: float = 2.0 * region.end.x / screen_size.x - 1.0
	var top: float = 1.0 - 2.0 * region.position.y / screen_size.y
	var bottom: float = 1.0 - 2.0 * region.end.y / screen_size.y
	var box_w: float = (right - left) * (1.0 - 2.0 * margin)
	var box_h: float = (top - bottom) * (1.0 - 2.0 * margin)
	var centre_x: float = (left + right) * 0.5
	var centre_y: float = (top + bottom) * 0.5

	var low: float = 1.0
	var high: float = 400.0
	for _i: int in 40:
		var middle: float = (low + high) * 0.5
		var extent: Rect2 = _tangent_extent(points, centre, pitch_deg, middle)
		if extent.size.x / (tan_half * aspect) <= box_w and extent.size.y / tan_half <= box_h:
			high = middle
		else:
			low = middle
	var extent: Rect2 = _tangent_extent(points, centre, pitch_deg, high)
	var middle_point: Vector2 = extent.get_center()
	var shift := Vector2(middle_point.x - centre_x * tan_half * aspect, middle_point.y - centre_y * tan_half)
	return {"distance": high, "shift": shift}


## The bounding box of the points in tangent space (x/depth, y/depth) as seen from a
## camera `distance` away. Points behind the camera give an enormous box.
static func _tangent_extent(points: Array[Vector3], centre: Vector3, pitch_deg: float, distance: float) -> Rect2:
	var pitch: float = deg_to_rad(pitch_deg)
	var position: Vector3 = centre + Vector3(0.0, sin(pitch), cos(pitch)) * distance
	var inverse: Basis = Basis.looking_at(centre - position, Vector3.UP).transposed()
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for point: Vector3 in points:
		var local: Vector3 = inverse * (point - position)
		var depth: float = -local.z
		if depth <= 0.1:
			return Rect2(Vector2.ZERO, Vector2(1.0e9, 1.0e9))
		var tangent := Vector2(local.x / depth, local.y / depth)
		low = low.min(tangent)
		high = high.max(tangent)
	return Rect2(low, high - low)


## The smallest camera distance for a picture that fills a whole screen of the given shape.
static func fit_distance(points: Array[Vector3], centre: Vector3, pitch_deg: float, fov_deg: float,
		aspect: float, margin: float) -> float:
	var screen := Vector2(aspect * 1000.0, 1000.0)
	return fit_region(points, centre, pitch_deg, fov_deg, screen, Rect2(Vector2.ZERO, screen), margin)["distance"]


func _process(delta: float) -> void:
	_time += delta
	if _kernel != null and _kernel.get_grid() != null:
		_pip.set_pose(_kernel.get_animation_x(), _kernel.get_animation_y(), _kernel.get_animation_theta())
		_pip.spin_wheels(_kernel.get_wheel_speeds(), delta)
		_update_bolt(delta)
	if _wobble > 0.0:
		_wobble = maxf(_wobble - delta * 3.0, 0.0)
		_pip.rotation.z = sin(_time * 50.0) * 0.07 * _wobble
	elif absf(_pip.rotation.z) > 0.0:
		_pip.rotation.z = 0.0
	if _yard != null:
		if _yard.flag_pennant != null:
			_yard.flag_pennant.rotation.y = sin(_time * 3.2) * 0.22
		if _yard.bolt != null:
			_yard.bolt.rotation.y = _time * 2.0
			_yard.bolt.position.y = 0.3 + sin(_time * 2.4) * 0.04


func _update_bolt(delta: float) -> void:
	if _yard == null or _yard.bolt == null:
		return
	var collected: bool = _kernel.is_bonus_collected()
	if collected and _yard.bolt.visible:
		_bolt_pop += delta * 5.0
		_yard.bolt.scale = Vector3.ONE * maxf(1.0 + _bolt_pop * 0.6 - _bolt_pop * _bolt_pop * 1.4, 0.0)
		if _bolt_pop >= 1.0:
			_yard.bolt.visible = false
	elif not collected:
		_yard.bolt.visible = true
		_yard.bolt.scale = Vector3.ONE
		_bolt_pop = 0.0


func _add_environment() -> void:
	# Deliberately plain: a flat background and flat ambient light. A sky with
	# reflections is lovely but needs extra graphics features, and the first phone
	# test showed an empty picture. Simple things first; richer lighting later,
	# switched on only where the self-check proves it works.
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Look.BACKDROP
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("dfe8f5")
	environment.ambient_light_energy = 0.8
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	var world := WorldEnvironment.new()
	world.name = "Environment"
	world.environment = environment
	add_child(world)


func _add_lights() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation = Vector3(deg_to_rad(-52.0), deg_to_rad(-32.0), 0.0)
	sun.light_color = Color("fff1d6")
	sun.light_energy = 1.0
	sun.shadow_enabled = false
	add_child(sun)
