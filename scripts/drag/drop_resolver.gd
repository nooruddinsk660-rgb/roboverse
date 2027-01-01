class_name DropResolver
extends RefCounted
## Finds which insertion slot the finger is aiming at.
##
## Each valid slot (from ProgramEditor) becomes a horizontal LINE on screen: above
## the child at that index, below the last child, or in the middle of an empty
## Repeat. The finger picks the line with the lowest score:
##     score = vertical distance
##             + 0.8 x how far the finger is left of the line's start   (indented slots need an indented finger)
##             - 6 for a nested slot whose indentation the finger has reached (ties go inside the Repeat)
## The previous choice is kept unless a new one is better by at least HYSTERESIS,
## so the insertion marker does not flicker between two lines.

const SNAP_DISTANCE: float = 90.0
const SIDE_REACH: float = 60.0
const HYSTERESIS: float = 8.0
const INDENT_PENALTY: float = 0.8
const NEST_BONUS: float = 6.0


class Line extends RefCounted:
	var parent_id: String = ""
	var index: int = 0
	var y: float = 0.0
	var x0: float = 0.0
	var x1: float = 0.0
	var depth: int = 0

	func same_slot(other: Line) -> bool:
		return other != null and other.parent_id == parent_id and other.index == index


## `blocks`: id -> {"parent": String, "index": int, "outer": Rect2 (the whole block incl. its body)}.
## `bodies`: repeat id -> Rect2 of its body area. `list_rect`: the program list on screen.
static func lines(slots: Array[InsertionSlot], blocks: Dictionary, bodies: Dictionary, list_rect: Rect2) -> Array[Line]:
	var result: Array[Line] = []
	for slot: InsertionSlot in slots:
		var children: Array = []
		for id: String in blocks:
			if blocks[id]["parent"] == slot.parent_id:
				children.append(blocks[id])
		children.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["index"] < b["index"])
		var line := Line.new()
		line.parent_id = slot.parent_id
		line.index = slot.index
		line.depth = 0 if slot.parent_id.is_empty() else 1
		var area: Rect2 = list_rect
		if not slot.parent_id.is_empty():
			if not bodies.has(slot.parent_id):
				continue
			area = bodies[slot.parent_id]
		line.x0 = area.position.x
		line.x1 = list_rect.end.x
		if children.is_empty():
			line.y = area.position.y + (4.0 if slot.parent_id.is_empty() else area.size.y * 0.5)
		elif slot.index < children.size():
			line.y = (children[slot.index]["outer"] as Rect2).position.y
		else:
			line.y = (children[children.size() - 1]["outer"] as Rect2).end.y
		result.append(line)
	return result


static func score(point: Vector2, line: Line) -> float:
	var value: float = absf(point.y - line.y)
	value += INDENT_PENALTY * maxf(line.x0 - point.x, 0.0)
	if line.depth > 0 and point.x >= line.x0:
		value -= NEST_BONUS
	return value


## The line the finger is aiming at, or null when it is too far from the list.
static func resolve(point: Vector2, all: Array[Line], list_rect: Rect2, previous: Line = null) -> Line:
	if point.x < list_rect.position.x - SIDE_REACH or point.x > list_rect.end.x + SIDE_REACH:
		return null
	var best: Line = null
	var best_score: float = INF
	var kept: Line = null
	for line: Line in all:
		var s: float = score(point, line)
		if s < best_score:
			best_score = s
			best = line
		if line.same_slot(previous):
			kept = line
	if best == null:
		return null
	if kept != null and score(point, kept) - best_score < HYSTERESIS:
		best = kept
	if absf(point.y - best.y) > SNAP_DISTANCE:
		return null
	return best
