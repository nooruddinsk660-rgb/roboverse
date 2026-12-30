class_name YardBuilder
extends RefCounted
## Builds a Yard from a WorldGrid. Three merged meshes (floor, walls, table) keep
## the draw-call count low on a phone.


static func build(grid: WorldGrid) -> Yard:
	var yard := Yard.new()
	yard.name = "Yard"
	yard.grid_width = grid.get_width()
	yard.grid_height = grid.get_height()

	var floor_tool := SurfaceTool.new()
	floor_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wall_tool := SurfaceTool.new()
	wall_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half: float = Yard.TILE * 0.5

	for y: int in grid.get_height():
		for x: int in grid.get_width():
			var cx: float = x * Yard.TILE
			var cz: float = y * Yard.TILE
			if grid.is_wall(x, y):
				var lo := Vector3(cx - half + 0.005, -0.14, cz - half + 0.005)
				var hi := Vector3(cx + half - 0.005, Yard.WALL_HEIGHT, cz + half - 0.005)
				var dark: Color = Look.WALL_STEEL.darkened(0.45)
				MeshKit.bevel_box(wall_tool, lo, hi, 0.08, dark, Look.WALL_TOP, Look.WALL_EDGE, Vector2(0.5, 0.5))
			else:
				var lo := Vector3(cx - half + 0.02, -0.14, cz - half + 0.02)
				var hi := Vector3(cx + half - 0.02, 0.0, cz + half - 0.02)
				var shade: float = 0.92 + 0.08 * float((x * 7 + y * 13) % 5) / 4.0
				var top := Color(shade, shade, shade)
				# A different slice of the grain on every tile, so the floor does not repeat.
				var offset := Vector2(float((x * 3 + y * 5) % 4) * 0.25, float((x * 5 + y * 3) % 4) * 0.25)
				MeshKit.bevel_box(floor_tool, lo, hi, 0.03, top.darkened(0.35), top, top.lightened(0.12),
						Vector2(1.0, 1.0), offset)

	yard.floor_mesh = _mesh_instance("Floor", floor_tool, Look.wood_material())
	yard.add_child(yard.floor_mesh)
	yard.wall_mesh = _mesh_instance("Walls", wall_tool, Look.steel_material())
	yard.add_child(yard.wall_mesh)

	# The table the yard stands on.
	var table_tool := SurfaceTool.new()
	table_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var margin: float = 2.4
	var table_lo := Vector3(-half - margin, -0.62, -half - margin)
	var table_hi := Vector3((grid.get_width() - 1) * Yard.TILE + half + margin, -0.15,
			(grid.get_height() - 1) * Yard.TILE + half + margin)
	MeshKit.bevel_box(table_tool, table_lo, table_hi, 0.16, Color(0.55, 0.55, 0.55), Color.WHITE,
			Color(1.0, 0.92, 0.82), Vector2(0.18, 0.18))
	yard.table_mesh = _mesh_instance("Table", table_tool, Look.table_material())
	yard.add_child(yard.table_mesh)

	_add_frame_and_rivets(yard, grid)
	_add_contact_shadows(yard, grid)
	_add_goal(yard, grid.get_goal())
	_add_bolt(yard, grid)
	return yard


## A wooden rail with brass corners round the yard, and rivets on the steel walls.
static func _add_frame_and_rivets(yard: Yard, grid: WorldGrid) -> void:
	var metal := SurfaceTool.new()
	metal.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half: float = Yard.TILE * 0.5
	var x0: float = -half
	var z0: float = -half
	var x1: float = (grid.get_width() - 1) * Yard.TILE + half
	var z1: float = (grid.get_height() - 1) * Yard.TILE + half
	var rail: float = 0.2
	var honey := Color("c9853f")
	for bar: Array in [[x0 - rail, z0 - rail, x1 + rail, z0], [x0 - rail, z1, x1 + rail, z1 + rail],
			[x0 - rail, z0, x0, z1], [x1, z0, x1 + rail, z1]]:
		MeshKit.bevel_box(metal, Vector3(bar[0], -0.15, bar[1]), Vector3(bar[2], 0.09, bar[3]), 0.06,
				honey.darkened(0.45), honey, honey.lightened(0.35))
	var brass: Color = Look.BOLT_GOLD
	for corner: Vector2 in [Vector2(x0 - rail, z0 - rail), Vector2(x1, z0 - rail), Vector2(x0 - rail, z1), Vector2(x1, z1)]:
		MeshKit.bevel_box(metal, Vector3(corner.x - 0.02, -0.02, corner.y - 0.02),
				Vector3(corner.x + rail + 0.02, 0.13, corner.y + rail + 0.02), 0.04,
				brass.darkened(0.45), brass, brass.lightened(0.45))
	for y: int in grid.get_height():
		for x: int in grid.get_width():
			if not grid.is_wall(x, y):
				continue
			for side: float in [-0.29, 0.29]:  # two opposite corners keep the triangle budget
				var at := Vector3(x + side, Yard.WALL_HEIGHT, y + side)
				MeshKit.bevel_box(metal, at + Vector3(-0.05, -0.02, -0.05), at + Vector3(0.05, 0.028, 0.05), 0.0,
						Color("4a5568"), Color("dbe4f0"), Color.WHITE)
	yard.add_child(_mesh_instance("Hardware", metal, Look.vertex_coloured(0.25, 0.35)))


## Soft darkening on the floor along every wall, baked into one mesh, so walls
## look like they stand on the floor without any real shadows.
static func _add_contact_shadows(yard: Yard, grid: WorldGrid) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half: float = Yard.TILE * 0.5
	var reach: float = 0.24
	var lift: float = 0.004
	var dark := Color(0.12, 0.06, 0.02, 0.42)
	var clear := Color(0.12, 0.06, 0.02, 0.0)
	var quads: int = 0
	for y: int in grid.get_height():
		for x: int in grid.get_width():
			if grid.is_wall(x, y):
				continue
			for side: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var next := Vector2i(x, y) + side
				var inside: bool = next.x >= 0 and next.y >= 0 and next.x < grid.get_width() and next.y < grid.get_height()
				if inside and not grid.is_wall(next.x, next.y):
					continue
				var out := Vector3(side.x, 0, side.y)
				var along := Vector3(side.y, 0, side.x)
				var edge := Vector3(x, lift, y) + out * half
				var points: Array[Vector3] = [edge - along * half, edge + along * half,
						edge + along * half - out * reach, edge - along * half - out * reach]
				var colours: Array[Color] = [dark, dark, clear, clear]
				for index: int in [0, 1, 2, 0, 2, 3]:
					tool.set_normal(Vector3.UP)
					tool.set_color(colours[index])
					tool.add_vertex(points[index])
				quads += 1
	if quads == 0:
		return
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	yard.add_child(_mesh_instance("ContactShadows", tool, material))


static func _mesh_instance(node_name: String, tool: SurfaceTool, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = tool.commit()
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


static func _add_goal(yard: Yard, goal: Vector2i) -> void:
	var marker := Node3D.new()
	marker.name = "Goal"
	marker.position = Yard.tile_to_world(goal)
	yard.add_child(marker)
	yard.goal_marker = marker

	# A glowing green pad on the floor.
	var pad_tool := SurfaceTool.new()
	pad_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshKit.bevel_box(pad_tool, Vector3(-0.36, 0.0, -0.36), Vector3(0.36, 0.05, 0.36), 0.05,
			Look.GOAL_GREEN.darkened(0.3), Look.GOAL_GREEN, Look.GOAL_GREEN.lightened(0.35))
	var pad := MeshInstance3D.new()
	pad.name = "Pad"
	pad.mesh = pad_tool.commit()
	pad.material_override = Look.glow(Color.WHITE, 0.55)
	(pad.material_override as StandardMaterial3D).vertex_color_use_as_albedo = true
	(pad.material_override as StandardMaterial3D).emission_enabled = false
	marker.add_child(pad)

	# Flag pole and pennant.
	var pole := MeshInstance3D.new()
	pole.name = "Pole"
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.025
	pole_mesh.bottom_radius = 0.03
	pole_mesh.height = 0.95
	pole_mesh.radial_segments = 8
	pole.mesh = pole_mesh
	pole.material_override = Look.plain(Color("dfe6ee"), 0.6, 0.35)
	pole.position = Vector3(-0.2, 0.5, -0.2)
	marker.add_child(pole)

	var pennant := MeshInstance3D.new()
	pennant.name = "Pennant"
	var flag_tool := SurfaceTool.new()
	flag_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := Vector3(0.42, -0.13, 0.0)
	var upper := Vector3(0.0, 0.0, 0.0)
	var lower := Vector3(0.0, -0.26, 0.0)
	for index: int in [0, 1, 2]:
		flag_tool.set_normal(Vector3(0, 0, 1))
		flag_tool.add_vertex([upper, tip, lower][index])
	pennant.mesh = flag_tool.commit()
	var flag_material := Look.glow(Look.GOAL_GREEN, 0.5)
	flag_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	pennant.material_override = flag_material
	pennant.position = Vector3(-0.2, 0.92, -0.2)
	marker.add_child(pennant)
	yard.flag_pennant = pennant


static func _add_bolt(yard: Yard, grid: WorldGrid) -> void:
	var bolt_tile: Vector2i = Vector2i(-1, -1)
	for y: int in grid.get_height():
		for x: int in grid.get_width():
			if grid.is_bonus(x, y):
				bolt_tile = Vector2i(x, y)
	if bolt_tile.x < 0:
		return
	var holder := Node3D.new()
	holder.name = "Bolt"
	holder.position = Yard.tile_to_world(bolt_tile) + Vector3(0, 0.3, 0)
	var nut := MeshInstance3D.new()
	nut.name = "Nut"
	var nut_mesh := CylinderMesh.new()
	nut_mesh.top_radius = 0.2
	nut_mesh.bottom_radius = 0.2
	nut_mesh.height = 0.1
	nut_mesh.radial_segments = 6
	nut_mesh.rings = 1
	nut.mesh = nut_mesh
	nut.material_override = Look.plain(Look.BOLT_GOLD, 0.75, 0.3)
	holder.add_child(nut)
	var hole := MeshInstance3D.new()
	hole.name = "Hole"
	var hole_mesh := CylinderMesh.new()
	hole_mesh.top_radius = 0.085
	hole_mesh.bottom_radius = 0.085
	hole_mesh.height = 0.13
	hole_mesh.radial_segments = 8
	hole.mesh = hole_mesh
	hole.material_override = Look.plain(Color("3a2a05"), 0.0, 0.8)
	holder.add_child(hole)
	yard.add_child(holder)
	yard.bolt = holder
