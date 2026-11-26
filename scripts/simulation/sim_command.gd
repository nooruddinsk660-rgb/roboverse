class_name SimCommand
extends RefCounted
## The primitive commands the simulation kernel understands, and the wheel
## speeds that define each one.
##
## Repeat is NOT a primitive: the interpreter expands it into primitives before
## the kernel ever sees it. The kernel only knows these three.

enum Type { FORWARD, TURN_LEFT, TURN_RIGHT }

const COUNT: int = 3

## Stable string ids. These are the same strings used in the program AST ("t")
## and in mission data, so they must never be renamed.
const _IDS: Array[String] = ["forward", "turn_left", "turn_right"]


static func is_valid(command_type: int) -> bool:
	return command_type >= 0 and command_type < COUNT


## "forward", "turn_left" or "turn_right". Empty string for an invalid type.
static func id_of(command_type: int) -> String:
	if not is_valid(command_type):
		return ""
	return _IDS[command_type]


## Inverse of id_of. Returns -1 for an unknown id.
static func from_id(command_id: String) -> int:
	return _IDS.find(command_id)


## Left wheel rim speed in tiles per second. Positive drives the wheel forward.
static func left_wheel_speed(command_type: int) -> float:
	match command_type:
		Type.FORWARD:
			return SimConst.FORWARD_WHEEL_SPEED
		Type.TURN_LEFT:
			return -SimConst.TURN_WHEEL_SPEED
		Type.TURN_RIGHT:
			return SimConst.TURN_WHEEL_SPEED
	return 0.0


## Right wheel rim speed in tiles per second. Positive drives the wheel forward.
static func right_wheel_speed(command_type: int) -> float:
	match command_type:
		Type.FORWARD:
			return SimConst.FORWARD_WHEEL_SPEED
		Type.TURN_LEFT:
			return SimConst.TURN_WHEEL_SPEED
		Type.TURN_RIGHT:
			return -SimConst.TURN_WHEEL_SPEED
	return 0.0


## Duration of a successful command in ticks.
static func duration_ticks(command_type: int) -> int:
	if not is_valid(command_type):
		return 0
	return SimConst.ACTION_TICKS
