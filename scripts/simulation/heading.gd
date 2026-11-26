class_name Heading
extends RefCounted
## Discrete compass headings and the quarter-turn arithmetic around them.
##
## Screen coordinates: X grows east, Y grows south. Headings run clockwise as
## seen on screen, so a right turn is +1 and a left turn is -1 (mod 4).
## Angle theta = heading * PI / 2, positive clockwise.

const EAST: int = 0
const SOUTH: int = 1
const WEST: int = 2
const NORTH: int = 3
const COUNT: int = 4

const _DELTAS: Array[Vector2i] = [
	Vector2i(1, 0),   # EAST
	Vector2i(0, 1),   # SOUTH
	Vector2i(-1, 0),  # WEST
	Vector2i(0, -1),  # NORTH
]
const _LETTERS: Array[String] = ["E", "S", "W", "N"]
const _NAMES: Array[String] = ["east", "south", "west", "north"]


static func is_valid(heading: int) -> bool:
	return heading >= 0 and heading < COUNT


## Wraps any integer into 0..3.
static func normalize(heading: int) -> int:
	return posmod(heading, COUNT)


static func turn_right(heading: int) -> int:
	return posmod(heading + 1, COUNT)


static func turn_left(heading: int) -> int:
	return posmod(heading - 1, COUNT)


## Unit step in tile coordinates for one Forward command.
static func delta(heading: int) -> Vector2i:
	return _DELTAS[normalize(heading)]


## Angle in radians, in [0, 3*PI/2], positive clockwise on screen.
static func angle(heading: int) -> float:
	return normalize(heading) * PI / 2.0


## Nearest discrete heading for an arbitrary angle in radians.
static func from_angle(theta: float) -> int:
	return posmod(roundi(theta / (PI / 2.0)), COUNT)


## "E", "S", "W" or "N". Empty string for an invalid heading.
static func to_letter(heading: int) -> String:
	if not is_valid(heading):
		return ""
	return _LETTERS[heading]


## Inverse of to_letter. Returns -1 for anything that is not exactly E, S, W or N.
static func from_letter(letter: String) -> int:
	return _LETTERS.find(letter)


## "east", "south", "west" or "north". Empty string for an invalid heading.
static func to_name(heading: int) -> String:
	if not is_valid(heading):
		return ""
	return _NAMES[heading]
