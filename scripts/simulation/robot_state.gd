class_name RobotState
extends RefCounted
## Everything the simulation knows about the robot at one instant.
##
## Two layers, deliberately kept apart:
##   * AUTHORITATIVE: grid_x, grid_y, heading. Integers. All gameplay decisions
##     (collisions, goal, bonus, scoring) read only these.
##   * ANIMATION-ONLY: pos_x, pos_y, theta and the wheel speeds. Floats produced
##     by the differential-drive integration. They exist so the presentation
##     layer can draw smooth motion and the Motor Mirror can show real wheel
##     commands. No gameplay decision may ever read them.
##
## Float pose convention: tile (i, j) has its CENTRE at (i, j), so tile (i, j)
## covers [i - 0.5, i + 0.5) x [j - 0.5, j + 0.5). Presentation adds its own
## +0.5 offset when mapping to pixels if it wants the tile corner at the origin.

enum ExecState { IDLE, ACTING, PAUSED, FINISHED, FAILED }

# Authoritative discrete pose.
var grid_x: int = 0
var grid_y: int = 0
var heading: int = Heading.EAST

# Animation-only continuous pose (float64 in GDScript).
var pos_x: float = 0.0
var pos_y: float = 0.0
var theta: float = 0.0

# Wheel rim speeds in tiles per second; 0.0 whenever the robot is not acting.
var left_wheel_speed: float = 0.0
var right_wheel_speed: float = 0.0

var exec_state: int = ExecState.IDLE


## Places the robot on a tile with a heading and snaps the float pose to match.
func place(x: int, y: int, new_heading: int) -> void:
	grid_x = x
	grid_y = y
	heading = Heading.normalize(new_heading)
	snap_to_grid()


## Discards all accumulated floating-point error: the float pose becomes the
## exact tile centre and the exact quarter-turn angle, and the wheels stop.
func snap_to_grid() -> void:
	pos_x = float(grid_x)
	pos_y = float(grid_y)
	theta = Heading.angle(heading)
	left_wheel_speed = 0.0
	right_wheel_speed = 0.0


func grid_position() -> Vector2i:
	return Vector2i(grid_x, grid_y)


## Independent copy. Mutating the copy never affects the original.
func duplicate_state() -> RobotState:
	var copy := RobotState.new()
	copy.grid_x = grid_x
	copy.grid_y = grid_y
	copy.heading = heading
	copy.pos_x = pos_x
	copy.pos_y = pos_y
	copy.theta = theta
	copy.left_wheel_speed = left_wheel_speed
	copy.right_wheel_speed = right_wheel_speed
	copy.exec_state = exec_state
	return copy


## Compares only the authoritative discrete pose. Floats are deliberately
## excluded: two runs are "the same" when their discrete states agree.
func pose_equals(other: RobotState) -> bool:
	return other != null \
		and grid_x == other.grid_x \
		and grid_y == other.grid_y \
		and heading == other.heading


func to_dict() -> Dictionary:
	return {
		"grid_x": grid_x,
		"grid_y": grid_y,
		"heading": heading,
		"pos_x": pos_x,
		"pos_y": pos_y,
		"theta": theta,
		"left_wheel_speed": left_wheel_speed,
		"right_wheel_speed": right_wheel_speed,
		"exec_state": exec_state,
	}
