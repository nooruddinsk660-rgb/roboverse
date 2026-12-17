class_name Program
extends RefCounted
## A whole program: schema version, the mission it was written for, and its blocks.
##
## This is plain data. It does not validate itself; ProgramValidator does, and
## the interpreter refuses to load anything the validator rejects.

var schema_version: int = ProgramSchema.VERSION
var mission_id: String = ""
var blocks: Array[BlockNode] = []


## JSON-compatible dictionary in the documented v1 format.
func to_dict() -> Dictionary:
	var block_dicts: Array = []
	for block: BlockNode in blocks:
		block_dicts.append(block.to_dict())
	return {
		ProgramSchema.KEY_SCHEMA_VERSION: schema_version,
		ProgramSchema.KEY_MISSION: mission_id,
		ProgramSchema.KEY_BLOCKS: block_dicts,
	}


## Independent deep copy: editing the copy never affects the original.
func duplicate_tree() -> Program:
	var copy := Program.new()
	copy.schema_version = schema_version
	copy.mission_id = mission_id
	for block: BlockNode in blocks:
		copy.blocks.append(block.duplicate_tree())
	return copy


## Exact structural equality, ids included. This is what "undo restores the
## exact prior state" is measured against.
func equals(other: Program) -> bool:
	if other == null or schema_version != other.schema_version or mission_id != other.mission_id:
		return false
	if blocks.size() != other.blocks.size():
		return false
	for i: int in blocks.size():
		if not blocks[i].equals(other.blocks[i]):
			return false
	return true


## First block (depth-first, program order) with this id, or null.
func find_block(block_id: String) -> BlockNode:
	var stack: Array[BlockNode] = []
	for i: int in range(blocks.size() - 1, -1, -1):
		stack.append(blocks[i])
	var visited: int = 0
	while not stack.is_empty() and visited <= ProgramSchema.MAX_TREE_NODES:
		var node: BlockNode = stack.pop_back()
		visited += 1
		if node.id == block_id:
			return node
		for i: int in range(node.body.size() - 1, -1, -1):
			stack.append(node.body[i])
	return null


## The number a child sees for this block, counting top to bottom: 1 for the
## first block, and so on. A Repeat counts as ONE instruction and the blocks inside
## it follow it, so "instruction 2" is whatever sits second in reading order.
## Returns 0 for an unknown (or empty) id. When ids repeat, the first match wins.
## The walk is bounded, so a corrupt tree cannot make it loop.
func display_number(block_id: String) -> int:
	if block_id.is_empty():
		return 0
	var stack: Array[BlockNode] = []
	for i: int in range(blocks.size() - 1, -1, -1):
		stack.append(blocks[i])
	var visited: int = 0
	while not stack.is_empty() and visited < ProgramSchema.MAX_TREE_NODES:
		var node: BlockNode = stack.pop_back()
		visited += 1
		if node.id == block_id:
			return visited
		for i: int in range(node.body.size() - 1, -1, -1):
			stack.append(node.body[i])
	return 0
