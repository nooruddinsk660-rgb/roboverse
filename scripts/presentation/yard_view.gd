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

var _yard: Yard = null
var _pip: PipModel = null
var _camera: Camera3D = null
var _kernel: SimKernel = null
var _view_size: Vector2 = Vector2(1280, 720)
var _time: float = 0.0
var _wobble: float = 0.0
var _bolt_was_there: bool = true
var _bolt_pop: float = 0.0


func _init() -> void:
	name = "YardView"
	_camera = Camera3D.new()
	_camera.name = "Camera"
	_camera.fov = FOV_DEG
	_camera.near = 0.5
	_camera.far = 80.0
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


func set_view_size(size: Vector2) -> void:
	_view_size = size
	refit()


func get_pip() -> PipModel:
	return _pip


func get_yard() -> Yard:
	return _yard


func get_camera() -> Camera3D:
	return _camera


## A short sideways wobble, used when Pip bumps.
func wobble() -> void:
	_wobble = 1.0


## Moves the camera so the whole map is visible with a margin.
func refit() -> void:
	if _yard == null:
		return
	var aspect: float = maxf(_view_size.x, 1.0) / maxf(_view_size.y, 1.0)
	var centre: Vector3 = _yard.get_centre()
	var distance: float = fit_distance(_yard.get_frame_points(), centre, PITCH_DEG, FOV_DEG, aspect, FIT_MARGIN)
	var pitch: float = deg_to_rad(PITCH_DEG)
	var offset := Vector3(0.0, sin(pitch), cos(pitch)) * distance
	_camera.look_at_from_position(centre + offset, centre, Vector3.UP)


## The smallest camera distance (looking at `centre` from the south, tilted by
## `pitch_deg`) at which every point lands inside the screen with `margin` to
## spare. Pure maths, so tests can check it without drawing anything.
static func fit_distance(points: Array[Vector3], centre: Vector3, pitch_deg: float, fov_deg: float,
		aspect: float, margin: float) -> float:
	var low: float = 1.0
	var high: float = 400.0
	for _i: int in 40:
		var middle: float = (low + high) * 0.5
		if _all_inside(points, centre, pitch_deg, fov_deg, aspect, margin, middle):
			high = middle
		else:
			low = middle
	return high


static func _all_inside(points: Array[Vector3], centre: Vector3, pitch_deg: float, fov_deg: float,
		aspect: float, margin: float, distance: float) -> bool:
	var pitch: float = deg_to_rad(pitch_deg)
	var position: Vector3 = centre + Vector3(0.0, sin(pitch), cos(pitch)) * distance
	var basis: Basis = Basis.looking_at(centre - position, Vector3.UP)
	var inverse: Basis = basis.transposed()
	var tan_half: float = tan(deg_to_rad(fov_deg) * 0.5)
	for point: Vector3 in points:
		var local: Vector3 = inverse * (point - position)
		var depth: float = -local.z
		if depth <= 0.1:
			return false
		var ndc_x: float = local.x / (depth * tan_half * aspect)
		var ndc_y: float = local.y / (depth * tan_half)
		if absf(ndc_x) > 1.0 - margin or absf(ndc_y) > 1.0 - margin:
			return false
	return true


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
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Look.BACKDROP
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("9db8d8")
	sky_material.sky_horizon_color = Color("f4e4cc")
	sky_material.ground_horizon_color = Color("f4e4cc")
	sky_material.ground_bottom_color = Color("6b5a4a")
	var sky := Sky.new()
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.62
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.name = "Environment"
	world.environment = environment
	add_child(world)


func _add_lights() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation = Vector3(deg_to_rad(-52.0), deg_to_rad(-32.0), 0.0)
	sun.light_color = Color("fff1d6")
	sun.light_energy = 0.95
	sun.shadow_enabled = false
	add_child(sun)
