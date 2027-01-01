class_name Replay
extends RefCounted
## A finished run, played back from the simulation's own records, so it can
## never disagree with the game. Time runs from 0 to step_count(): the whole
## part is the step, the fraction is how far through it Pip is.

const BUMP_REACH: float = 0.3

var grid: WorldGrid = null
var records: Array[ActionRecord] = []
var _start: Vector2i = Vector2i.ZERO
var _heading: int = Heading.EAST


func _init(world: WorldGrid, run_records: Array[ActionRecord], start_heading: int) -> void:
	grid = world
	records = run_records
	_start = world.get_start()
	_heading = start_heading


func step_count() -> int:
	return records.size()


## The record being shown at `time`, or -1 before the first step.
func index_at(time: float) -> int:
	if time <= 0.0 or records.is_empty():
		return -1
	return clampi(ceili(time) - 1, 0, records.size() - 1)


## {"pos": tiles, "angle": radians, "wheels": left/right speed, "bumped": bool}
func pose_at(time: float) -> Dictionary:
	var index: int = index_at(time)
	if index < 0:
		return {"pos": Vector2(_start), "angle": Heading.angle(_heading), "wheels": Vector2.ZERO, "bumped": false}
	var record: ActionRecord = records[index]
	var part: float = clampf(time - index, 0.0, 1.0)
	var from := Vector2(record.start_position)
	var pos: Vector2 = from.lerp(Vector2(record.end_position), part)
	if record.was_blocked():  # reaches a little way toward the wall, then stops
		pos = from.lerp(Vector2(record.attempted_position), BUMP_REACH * minf(part * 2.0, 1.0))
	var turned: float = angle_difference(Heading.angle(record.start_heading), Heading.angle(record.end_heading))
	var wheels := Vector2(SimCommand.left_wheel_speed(record.command_type),
			SimCommand.right_wheel_speed(record.command_type))
	if part >= 1.0 and record.was_blocked():
		wheels = Vector2.ZERO
	return {"pos": pos, "angle": Heading.angle(record.start_heading) + turned * part, "wheels": wheels,
			"bumped": record.was_blocked() and part >= 0.5}


## The squares Pip has been on up to `time`, in order.
func trail(time: float) -> PackedVector2Array:
	var points := PackedVector2Array([Vector2(_start)])
	for i: int in index_at(time) + 1:
		var record: ActionRecord = records[i]
		var done: bool = i < index_at(time) or time >= i + 1.0
		var at: Vector2 = Vector2(record.end_position) if done else pose_at(time)["pos"]
		if at != points[points.size() - 1]:
			points.append(at)
	return points


func bolt_taken(time: float) -> bool:
	for i: int in records.size():
		if time >= i + 1.0 and not records[i].bonus_events.is_empty():
			return true
	return false


## The first step that hit something, or -1.
func bump_step() -> int:
	for i: int in records.size():
		if records[i].was_blocked():
			return i
	return -1


func end_square() -> Vector2i:
	return _start if records.is_empty() else records[records.size() - 1].end_position
