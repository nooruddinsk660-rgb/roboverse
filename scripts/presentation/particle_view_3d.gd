class_name ParticleView3D
extends Node3D
## Draws a ParticleSystem as camera-facing quads: ONE mesh, ONE draw call, rebuilt
## each frame from the particle arrays. Unlit, with per-vertex colour and alpha.

var _mesh := ArrayMesh.new()
var _instance := MeshInstance3D.new()
var _system: ParticleSystem = null
var _camera: Camera3D = null
var _vertices := PackedVector3Array()
var _colours := PackedColorArray()


func _init() -> void:
	name = "Particles"
	_instance.name = "Quads"
	_instance.mesh = _mesh
	_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The mesh changes every frame, so tell the engine it can be anywhere in the yard.
	_mesh.custom_aabb = AABB(Vector3(-30, -3, -30), Vector3(80, 12, 80))
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_instance.material_override = material
	add_child(_instance)


func bind(system: ParticleSystem, camera: Camera3D) -> void:
	_system = system
	_camera = camera


func _process(_delta: float) -> void:
	_mesh.clear_surfaces()
	if _system == null or _camera == null or _system.count == 0:
		return
	var basis: Basis = _camera.global_transform.basis if _camera.is_inside_tree() else _camera.transform.basis
	_system.fill_quads(basis.x, basis.y, _vertices, _colours)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_COLOR] = _colours
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


func get_surface_count() -> int:
	return _mesh.get_surface_count()


func get_triangle_count() -> int:
	return _vertices.size() / 3 if get_surface_count() > 0 else 0
