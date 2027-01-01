class_name Progress
extends RefCounted
## What the child has unlocked. Everything follows from the best stars, with
## fixed thresholds: nothing is random and nothing can be lost.

const PAINTS: Array = [
	{"stars": 0, "colour": Color("3d7fe0")}, {"stars": 3, "colour": Color("3fae5a")},
	{"stars": 6, "colour": Color("ee7b2d")}, {"stars": 9, "colour": Color("9257d6")},
	{"stars": 12, "colour": Color("b86a45")}, {"stars": 15, "colour": Color("e0ad28")},
]


static func total_stars(session: GameSession) -> int:
	var total: int = 0
	for id: String in session.get_mission_ids():
		total += session.get_best_stars(id)
	return total


static func completed(session: GameSession, index: int) -> bool:
	return session.get_best_mask(session.get_mission_ids()[index]) > 0


## Mission 1 is open; finishing a mission opens the next one.
static func unlocked(session: GameSession, index: int) -> bool:
	return index == 0 or completed(session, index - 1) or completed(session, index)


## The first open mission not yet finished, or -1 when all are done.
static func next_to_play(session: GameSession) -> int:
	for index: int in session.get_mission_ids().size():
		if unlocked(session, index) and not completed(session, index):
			return index
	return -1


static func paint_unlocked(session: GameSession, index: int) -> bool:
	return index >= 0 and index < PAINTS.size() and total_stars(session) >= PAINTS[index]["stars"]


static func new_paint_between(before: int, after: int) -> bool:
	return PAINTS.any(func(paint: Dictionary) -> bool: return paint["stars"] > before and paint["stars"] <= after)
