class_name InsertionSlot
extends RefCounted
## A place a block could be dropped: inside the Repeat `parent_id` (or at the
## top level when empty), before the child currently at `index`. `index` equal to
## the child count means "at the end". Used to draw insertion indicators.

var parent_id: String = ""
var index: int = 0


static func make(parent: String, slot_index: int) -> InsertionSlot:
	var slot := InsertionSlot.new()
	slot.parent_id = parent
	slot.index = slot_index
	return slot
