extends GutTest
## MeshKit: bevelled boxes have outward normals, Godot's winding, and no bottom face.


func _build(low: Vector3, high: Vector3, bevel: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshKit.bevel_box(tool, low, high, bevel, Color.GRAY, Color.WHITE, Color.WHITE)
	return tool.commit()


func _arrays(mesh: ArrayMesh) -> Array:
	return mesh.surface_get_arrays(0)


func test_a_beveled_box_has_five_sides_plus_four_slants() -> void:
	# 4 walls + 4 slants + 1 top = 9 quads = 18 triangles = 54 vertices.
	var vertices: PackedVector3Array = _arrays(_build(Vector3(0, 0, 0), Vector3(1, 1, 1), 0.1))[Mesh.ARRAY_VERTEX]
	assert_eq(vertices.size(), 54)


func test_a_box_without_a_bevel_has_five_quads() -> void:
	var vertices: PackedVector3Array = _arrays(_build(Vector3(0, 0, 0), Vector3(1, 1, 1), 0.0))[Mesh.ARRAY_VERTEX]
	assert_eq(vertices.size(), 30)


func test_every_normal_points_away_from_the_inside() -> void:
	var low := Vector3(-0.5, 0.0, -0.4)
	var high := Vector3(0.5, 0.8, 0.4)
	var centre: Vector3 = (low + high) * 0.5
	var arrays: Array = _arrays(_build(low, high, 0.1))
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i: int in vertices.size():
		assert_gt(normals[i].dot(vertices[i] - centre), 0.0, "vertex %d is on the outside" % i)
		assert_almost_eq(normals[i].length(), 1.0, 0.001)


func test_every_triangle_is_wound_clockwise_seen_from_outside() -> void:
	# Godot draws clockwise triangles; the geometric normal of such a triangle points inwards.
	var arrays: Array = _arrays(_build(Vector3(0, 0, 0), Vector3(1, 0.7, 1), 0.12))
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i: int in range(0, vertices.size(), 3):
		var geometric: Vector3 = (vertices[i + 1] - vertices[i]).cross(vertices[i + 2] - vertices[i])
		assert_lt(geometric.dot(normals[i]), 0.0, "triangle %d faces outwards" % (i / 3))


func test_no_face_points_down() -> void:
	var normals: PackedVector3Array = _arrays(_build(Vector3(0, 0, 0), Vector3(1, 1, 1), 0.1))[Mesh.ARRAY_NORMAL]
	for normal: Vector3 in normals:
		assert_gt(normal.y, -0.01, "the bottom is never drawn")


func test_the_top_face_points_up_and_is_inset_by_the_bevel() -> void:
	var arrays: Array = _arrays(_build(Vector3(0, 0, 0), Vector3(1, 1, 1), 0.1))
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var count: int = 0
	var low_x: float = 99.0
	var high_x: float = -99.0
	for i: int in vertices.size():
		if normals[i].y > 0.99:
			count += 1
			low_x = minf(low_x, vertices[i].x)
			high_x = maxf(high_x, vertices[i].x)
	assert_eq(count, 6, "one quad on top")
	assert_almost_eq(low_x, 0.1, 0.001)
	assert_almost_eq(high_x, 0.9, 0.001)


func test_slanted_faces_lean_outwards_and_up() -> void:
	var arrays: Array = _arrays(_build(Vector3(0, 0, 0), Vector3(1, 1, 1), 0.1))
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var slants: int = 0
	for normal: Vector3 in normals:
		if normal.y > 0.2 and normal.y < 0.95:
			slants += 1
	assert_eq(slants, 24, "four slanted faces of six vertices")


func test_a_huge_bevel_is_limited_so_the_shape_stays_valid() -> void:
	var vertices: PackedVector3Array = _arrays(_build(Vector3(0, 0, 0), Vector3(0.2, 0.2, 0.2), 5.0))[Mesh.ARRAY_VERTEX]
	for point: Vector3 in vertices:
		assert_true(point.x >= -0.001 and point.x <= 0.201 and point.y >= -0.001 and point.y <= 0.201, str(point))


func test_vertices_stay_inside_the_box() -> void:
	var low := Vector3(-1, 0, -2)
	var high := Vector3(2, 3, 1)
	for point: Vector3 in _arrays(_build(low, high, 0.2))[Mesh.ARRAY_VERTEX]:
		assert_true(point.x >= low.x - 0.001 and point.x <= high.x + 0.001, str(point))
		assert_true(point.y >= low.y - 0.001 and point.y <= high.y + 0.001, str(point))
		assert_true(point.z >= low.z - 0.001 and point.z <= high.z + 0.001, str(point))


func test_quad_flips_itself_to_face_outwards() -> void:
	# The same quad given in either order must end up with the same outward normal.
	var inside := Vector3(0, -1, 0)
	var points: Array[Vector3] = [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 1), Vector3(0, 0, 1)]
	var reversed: Array[Vector3] = [points[3], points[2], points[1], points[0]]
	var colours: Array[Color] = [Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]
	var uvs: Array[Vector2] = [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
	for order: Array[Vector3] in [points, reversed]:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		MeshKit.quad(tool, order, colours, uvs, inside)
		var normals: PackedVector3Array = tool.commit().surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
		for normal: Vector3 in normals:
			assert_gt(normal.y, 0.99)
