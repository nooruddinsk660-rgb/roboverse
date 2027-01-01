class_name PipModel
extends Node3D
## Pip, a small blue metal robot with bevelled plates, an orange accent, a glowing
## eye bar and two real, spinning wheels. Built from a few merged meshes plus
## primitives, so it is cheap to draw.
##
## Pip is a pure picture: it is posed from the simulation's animation pose and
## wheel speeds and decides nothing.

const WHEEL_RADIUS: float = 0.16
const WHEEL_SIDE: float = 0.27

## The hull, visor, eye and antenna hang off this pivot, which sits on the wheel axle, so
## pitching and rolling the body tips it over the wheels while the wheels stay on the floor.
const BODY_PIVOT := Vector3(-0.05, 0.16, 0.0)
const ANTENNA_BASE := Vector3(-0.17, 0.47, 0.0)

var _left_wheel: Node3D = null
var _right_wheel: Node3D = null
var _body: Node3D = null
var _antenna: Node3D = null
var _eye: MeshInstance3D = null


## The body colour chosen in the Garage; read when Pip is built.
static var paint: Color = Look.BODY_BLUE


func _init() -> void:
	name = "Pip"
	_body = Node3D.new()
	_body.name = "Body"
	_body.position = BODY_PIVOT
	add_child(_body)
	_build_body()
	_left_wheel = _build_wheel("LeftWheel", -WHEEL_SIDE)
	_right_wheel = _build_wheel("RightWheel", WHEEL_SIDE)
	_build_details()
	_build_shadow()


## World transform for the simulation's animation pose. Tile (x, y) is centred at
## world (x, 0, y); `theta` is radians clockwise on the (north-up) screen, 0 = east.
static func pose_transform(x: float, y: float, theta: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -theta), Vector3(x * Yard.TILE, 0.0, y * Yard.TILE))


func set_pose(x: float, y: float, theta: float) -> void:
	transform = pose_transform(x, y, theta)


## Spins the wheels for rim speeds in tiles per second (x = left, y = right).
func spin_wheels(speeds: Vector2, delta: float) -> void:
	_left_wheel.rotation.z -= (speeds.x / WHEEL_RADIUS) * delta
	_right_wheel.rotation.z -= (speeds.y / WHEEL_RADIUS) * delta


## Tips and squashes the body over its wheels. `pitch` (radians): positive lifts the nose.
## `roll`: positive leans the top toward Pip's right. `body_scale`: squash and stretch.
## `antenna`: (swing about the side axis, swing sideways), radians.
func set_body_motion(pitch: float, roll: float, body_scale: Vector3, antenna: Vector2) -> void:
	_body.rotation = Vector3(roll, 0.0, pitch)
	_body.scale = body_scale
	_antenna.rotation = Vector3(antenna.y, 0.0, antenna.x)


## 1 = eye fully open, 0 = shut (a blink): squashes the glowing eye bar vertically.
func set_eye_open(amount: float) -> void:
	_eye.scale = Vector3(1.0, clampf(amount, 0.05, 1.0), 1.0)


func get_body() -> Node3D:
	return _body


func get_antenna() -> Node3D:
	return _antenna


func get_eye() -> MeshInstance3D:
	return _eye


func get_left_wheel() -> Node3D:
	return _left_wheel


func get_right_wheel() -> Node3D:
	return _right_wheel


func _build_body() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Main hull.
	MeshKit.bevel_box(tool, Vector3(-0.32, 0.13, -0.2), Vector3(0.3, 0.4, 0.2), 0.06,
			paint.darkened(0.35), paint, paint.lightened(0.45))
	# Cream top plate.
	MeshKit.bevel_box(tool, Vector3(-0.2, 0.4, -0.15), Vector3(0.1, 0.47, 0.15), 0.035,
			Look.PLATE_CREAM.darkened(0.2), Look.PLATE_CREAM, Look.PLATE_CREAM.lightened(0.3))
	# Orange side stripes.
	for side: float in [-1.0, 1.0]:
		var z: float = side * 0.2
		MeshKit.bevel_box(tool, Vector3(-0.2, 0.2, minf(z, z + side * 0.015)), Vector3(0.18, 0.28, maxf(z, z + side * 0.015)),
				0.01, Look.ACCENT_ORANGE.darkened(0.2), Look.ACCENT_ORANGE, Look.ACCENT_ORANGE.lightened(0.3))
	# Red nose bumper.
	MeshKit.bevel_box(tool, Vector3(0.3, 0.17, -0.13), Vector3(0.39, 0.27, 0.13), 0.035,
			Look.NOSE_RED.darkened(0.3), Look.NOSE_RED, Look.NOSE_RED.lightened(0.35))
	var hull := MeshInstance3D.new()
	hull.name = "Hull"
	hull.mesh = tool.commit()
	hull.material_override = Look.vertex_coloured(0.45, 0.4)
	hull.position = -BODY_PIVOT
	_body.add_child(hull)

	# Dark visor with a glowing eye bar on the front of the hull.
	var visor := MeshInstance3D.new()
	visor.name = "Visor"
	var visor_mesh := BoxMesh.new()
	visor_mesh.size = Vector3(0.04, 0.12, 0.3)
	visor.mesh = visor_mesh
	visor.material_override = Look.plain(Look.VISOR_DARK, 0.2, 0.3)
	visor.position = Vector3(0.295, 0.32, 0.0) - BODY_PIVOT
	_body.add_child(visor)
	var eye := MeshInstance3D.new()
	eye.name = "Eye"
	var eye_mesh := BoxMesh.new()
	eye_mesh.size = Vector3(0.03, 0.04, 0.22)
	eye.mesh = eye_mesh
	eye.material_override = Look.glow(Look.EYE_GLOW, 1.6)
	eye.position = Vector3(0.315, 0.33, 0.0) - BODY_PIVOT
	_body.add_child(eye)
	_eye = eye


func _build_wheel(wheel_name: String, z: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = wheel_name
	pivot.position = Vector3(-0.05, WHEEL_RADIUS, z)
	var tyre := MeshInstance3D.new()
	tyre.name = "Tyre"
	var tyre_mesh := CylinderMesh.new()
	tyre_mesh.top_radius = WHEEL_RADIUS
	tyre_mesh.bottom_radius = WHEEL_RADIUS
	tyre_mesh.height = 0.1
	tyre_mesh.radial_segments = 14
	tyre_mesh.rings = 1
	tyre.mesh = tyre_mesh
	tyre.material_override = Look.plain(Look.WHEEL_DARK, 0.1, 0.7)
	tyre.rotation.x = deg_to_rad(90.0)
	pivot.add_child(tyre)
	# An orange hub with a spoke, so the spin can be seen.
	var hub := MeshInstance3D.new()
	hub.name = "Hub"
	var hub_mesh := CylinderMesh.new()
	hub_mesh.top_radius = 0.085
	hub_mesh.bottom_radius = 0.085
	hub_mesh.height = 0.115
	hub_mesh.radial_segments = 10
	hub_mesh.rings = 1
	hub.mesh = hub_mesh
	hub.material_override = Look.plain(Look.ACCENT_ORANGE, 0.3, 0.45)
	hub.rotation.x = deg_to_rad(90.0)
	pivot.add_child(hub)
	var spoke := MeshInstance3D.new()
	spoke.name = "Spoke"
	var spoke_mesh := BoxMesh.new()
	spoke_mesh.size = Vector3(0.24, 0.03, 0.12)
	spoke.mesh = spoke_mesh
	spoke.material_override = Look.plain(Look.PLATE_CREAM, 0.2, 0.5)
	spoke.position = Vector3(0, 0, signf(z) * 0.0)
	pivot.add_child(spoke)
	add_child(pivot)
	return pivot


func _build_details() -> void:
	var caster := MeshInstance3D.new()
	caster.name = "Caster"
	var caster_mesh := SphereMesh.new()
	caster_mesh.radius = 0.065
	caster_mesh.height = 0.13
	caster_mesh.radial_segments = 8
	caster_mesh.rings = 4
	caster.mesh = caster_mesh
	caster.material_override = Look.plain(Look.WHEEL_DARK, 0.5, 0.4)
	caster.position = Vector3(-0.27, 0.065, 0.0)
	add_child(caster)

	_antenna = Node3D.new()
	_antenna.name = "AntennaPivot"
	_antenna.position = ANTENNA_BASE - BODY_PIVOT
	_body.add_child(_antenna)
	var antenna := MeshInstance3D.new()
	antenna.name = "Antenna"
	var antenna_mesh := CylinderMesh.new()
	antenna_mesh.top_radius = 0.012
	antenna_mesh.bottom_radius = 0.016
	antenna_mesh.height = 0.2
	antenna_mesh.radial_segments = 6
	antenna.mesh = antenna_mesh
	antenna.material_override = Look.plain(Color("c8d2dc"), 0.6, 0.35)
	antenna.position = Vector3(0.0, 0.1, 0.0)
	_antenna.add_child(antenna)
	var bulb := MeshInstance3D.new()
	bulb.name = "Bulb"
	var bulb_mesh := SphereMesh.new()
	bulb_mesh.radius = 0.04
	bulb_mesh.height = 0.08
	bulb_mesh.radial_segments = 8
	bulb_mesh.rings = 4
	bulb.mesh = bulb_mesh
	bulb.material_override = Look.glow(Look.NOSE_RED, 1.2)
	bulb.position = Vector3(0.0, 0.21, 0.0)
	_antenna.add_child(bulb)


## A soft round blob under Pip, in place of a real shadow (much cheaper on a phone).
func _build_shadow() -> void:
	var blob := MeshInstance3D.new()
	blob.name = "BlobShadow"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.95, 0.75)
	blob.mesh = quad
	blob.rotation.x = deg_to_rad(-90.0)
	blob.position = Vector3(0, 0.012, 0)
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0, 0, 0, 0.5))
	gradient.set_color(1, Color(0, 0, 0, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 64
	texture.height = 64
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	blob.material_override = material
	add_child(blob)
