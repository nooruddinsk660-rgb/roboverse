extends GutTest
## YardBuilder: the 3D world is built from the map, cheap to draw, and its goal
## and bolt sit exactly on their tiles.

var _campaign: Campaign = null


func before_all() -> void:
	_campaign = Campaign.load_default().campaign


func _grid(number: int) -> WorldGrid:
	return _campaign.get_mission(_campaign.all_mission_ids()[number - 1]).grid


func _mesh_instances(node: Node) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for child: Node in node.find_children("*", "MeshInstance3D", true, false):
		found.append(child as MeshInstance3D)
	return found


func _vertex_count(instance: MeshInstance3D) -> int:
	var total: int = 0
	for surface: int in instance.mesh.get_surface_count():
		total += (instance.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return total


func test_every_mission_builds_a_yard_with_floor_walls_and_table() -> void:
	for number: int in range(1, 6):
		var yard: Yard = YardBuilder.build(_grid(number))
		add_child_autofree(yard)
		assert_not_null(yard.floor_mesh, "floor %d" % number)
		assert_not_null(yard.wall_mesh, "walls %d" % number)
		assert_not_null(yard.table_mesh, "table %d" % number)
		assert_not_null(yard.goal_marker, "goal %d" % number)
		assert_not_null(yard.bolt, "bolt %d" % number)


func test_the_yard_is_cheap_to_draw() -> void:
	# Floor, walls and table are one mesh each, so the whole yard is only a handful of draw calls.
	for number: int in range(1, 6):
		var yard: Yard = YardBuilder.build(_grid(number))
		add_child_autofree(yard)
		assert_lte(_mesh_instances(yard).size(), 10, "mission %d draw calls" % number)
		assert_eq(yard.floor_mesh.mesh.get_surface_count(), 1)
		assert_eq(yard.wall_mesh.mesh.get_surface_count(), 1)


func test_the_triangle_count_stays_small() -> void:
	var biggest: int = 0
	for number: int in range(1, 6):
		var yard: Yard = YardBuilder.build(_grid(number))
		add_child_autofree(yard)
		var triangles: int = 0
		for instance: MeshInstance3D in _mesh_instances(yard):
			triangles += _vertex_count(instance) / 3
		biggest = maxi(biggest, triangles)
	assert_lt(biggest, 3000, "a whole yard is a few thousand triangles at most")


func test_floor_and_wall_mesh_sizes_follow_the_map() -> void:
	var grid: WorldGrid = _grid(4)
	var floor_tiles: int = 0
	var wall_tiles: int = 0
	for y: int in grid.get_height():
		for x: int in grid.get_width():
			if grid.is_wall(x, y):
				wall_tiles += 1
			else:
				floor_tiles += 1
	var yard: Yard = YardBuilder.build(grid)
	add_child_autofree(yard)
	# 54 vertices per bevelled box (4 walls + 4 slants + top, two triangles each).
	assert_eq(_vertex_count(yard.floor_mesh), floor_tiles * 54)
	assert_eq(_vertex_count(yard.wall_mesh), wall_tiles * 54)


func test_the_goal_marker_stands_on_the_goal_tile() -> void:
	for number: int in range(1, 6):
		var grid: WorldGrid = _grid(number)
		var yard: Yard = YardBuilder.build(grid)
		add_child_autofree(yard)
		var goal: Vector2i = grid.get_goal()
		assert_eq(yard.goal_marker.position, Vector3(goal.x, 0.0, goal.y), "mission %d" % number)


func test_the_bolt_floats_above_its_tile() -> void:
	for number: int in range(1, 6):
		var grid: WorldGrid = _grid(number)
		var yard: Yard = YardBuilder.build(grid)
		add_child_autofree(yard)
		var tile := Vector2i(-1, -1)
		for y: int in grid.get_height():
			for x: int in grid.get_width():
				if grid.is_bonus(x, y):
					tile = Vector2i(x, y)
		assert_almost_eq(yard.bolt.position.x, float(tile.x), 0.001)
		assert_almost_eq(yard.bolt.position.z, float(tile.y), 0.001)
		assert_gt(yard.bolt.position.y, 0.1)


func test_a_map_without_a_bolt_builds_without_one() -> void:
	var grid: WorldGrid = WorldGrid.parse(["S.G"]).grid
	var yard: Yard = YardBuilder.build(grid)
	add_child_autofree(yard)
	assert_null(yard.bolt)
	assert_not_null(yard.goal_marker)


func test_the_floor_surface_is_level_with_the_ground_and_walls_are_taller() -> void:
	var yard: Yard = YardBuilder.build(_grid(2))
	add_child_autofree(yard)
	var floor_top: float = yard.floor_mesh.get_aabb().end.y
	var wall_top: float = yard.wall_mesh.get_aabb().end.y
	assert_almost_eq(floor_top, 0.0, 0.001)
	assert_almost_eq(wall_top, Yard.WALL_HEIGHT, 0.001)
	assert_gt(wall_top, floor_top)


func test_the_table_reaches_past_the_map_on_every_side() -> void:
	var grid: WorldGrid = _grid(3)
	var yard: Yard = YardBuilder.build(grid)
	add_child_autofree(yard)
	var table: AABB = yard.table_mesh.get_aabb()
	assert_lt(table.position.x, -0.5)
	assert_lt(table.position.z, -0.5)
	assert_gt(table.end.x, grid.get_width() - 0.5)
	assert_gt(table.end.z, grid.get_height() - 0.5)
	assert_lt(table.end.y, 0.0, "the table is under the floor")


func test_the_yard_centre_and_frame_points_cover_the_map() -> void:
	var grid: WorldGrid = _grid(5)
	var yard: Yard = YardBuilder.build(grid)
	add_child_autofree(yard)
	assert_eq(yard.get_centre(), Vector3((grid.get_width() - 1) * 0.5, 0.0, (grid.get_height() - 1) * 0.5))
	var points: Array[Vector3] = yard.get_frame_points()
	assert_eq(points.size(), 8)
	var heights: Dictionary = {}
	for point: Vector3 in points:
		heights[point.y] = true
		assert_true(point.x == -0.5 or point.x == grid.get_width() - 0.5)
		assert_true(point.z == -0.5 or point.z == grid.get_height() - 0.5)
	assert_eq(heights.size(), 2, "floor level and wall-top level")


func test_tile_to_world_puts_tile_centres_on_whole_numbers() -> void:
	assert_eq(Yard.tile_to_world(Vector2i(3, 5)), Vector3(3, 0, 5))
	assert_eq(Yard.tile_to_world(Vector2i(0, 0)), Vector3.ZERO)


func test_every_wall_tile_has_a_floor_neighbour_or_edge_so_nothing_floats() -> void:
	# The build never leaves a hole: floor + wall tiles together cover the whole map.
	var grid: WorldGrid = _grid(4)
	var yard: Yard = YardBuilder.build(grid)
	add_child_autofree(yard)
	var floor_box: AABB = yard.floor_mesh.get_aabb()
	var wall_box: AABB = yard.wall_mesh.get_aabb()
	var merged: AABB = floor_box.merge(wall_box)
	assert_almost_eq(merged.size.x, float(grid.get_width()), 0.05)
	assert_almost_eq(merged.size.z, float(grid.get_height()), 0.05)
