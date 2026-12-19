class_name Yard
extends Node3D
## The built 3D world for one mission: wooden floor, metal walls, the table
## they stand on, the goal flag and the bolt. A plain container the YardView
## fills; it knows no rules.

## Tile size in world units: tile (x, y) is centred at world (x, 0, y).
const TILE: float = 1.0
const WALL_HEIGHT: float = 0.42

var goal_marker: Node3D = null
var flag_pennant: Node3D = null
var bolt: Node3D = null
var floor_mesh: MeshInstance3D = null
var wall_mesh: MeshInstance3D = null
var table_mesh: MeshInstance3D = null
var grid_width: int = 0
var grid_height: int = 0


## World position of the middle of a tile's floor.
static func tile_to_world(tile: Vector2i) -> Vector3:
	return Vector3(tile.x * TILE, 0.0, tile.y * TILE)


func get_centre() -> Vector3:
	return Vector3((grid_width - 1) * 0.5 * TILE, 0.0, (grid_height - 1) * 0.5 * TILE)


## Every point the camera must keep in view (the map's corners, floor and wall top).
func get_frame_points() -> Array[Vector3]:
	var points: Array[Vector3] = []
	var x0: float = -0.5 * TILE
	var x1: float = (grid_width - 0.5) * TILE
	var z0: float = -0.5 * TILE
	var z1: float = (grid_height - 0.5) * TILE
	for y: float in [0.0, WALL_HEIGHT]:
		for x: float in [x0, x1]:
			for z: float in [z0, z1]:
				points.append(Vector3(x, y, z))
	return points
