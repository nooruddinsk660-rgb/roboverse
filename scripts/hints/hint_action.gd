class_name HintAction
extends RefCounted
## What a level-2 hint asks the screen to highlight. Pure data: the UI decides
## how a highlight looks. A hint never highlights more than one palette block and
## one program block, so it can never reveal a whole solution.

enum Type { NONE, PALETTE_BLOCK, PROGRAM_BLOCK, RUN_BUTTON }

var type: int = Type.NONE
## PALETTE_BLOCK: the block type to glow in the palette. PROGRAM_BLOCK: the
## block type that would help at that spot (may be empty).
var block_type: String = ""
## PROGRAM_BLOCK: the block in the workspace to glow.
var block_id: String = ""


static func none() -> HintAction:
	return HintAction.new()


## Glow this block type in the palette. An empty type means nothing to glow.
static func palette(suggested_type: String) -> HintAction:
	var action := HintAction.new()
	if suggested_type.is_empty():
		return action
	action.type = Type.PALETTE_BLOCK
	action.block_type = suggested_type
	return action


## Glow this block in the workspace; `suggested_type` is the block that would
## help there (for example the turn to put in front of it).
static func program_block(target_block_id: String, suggested_type: String = "") -> HintAction:
	var action := HintAction.new()
	if target_block_id.is_empty():
		return action
	action.type = Type.PROGRAM_BLOCK
	action.block_id = target_block_id
	action.block_type = suggested_type
	return action


static func run_button() -> HintAction:
	var action := HintAction.new()
	action.type = Type.RUN_BUTTON
	return action


func is_none() -> bool:
	return type == Type.NONE
