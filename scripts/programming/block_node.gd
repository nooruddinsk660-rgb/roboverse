class_name BlockNode
extends RefCounted
## One block of a program: a primitive command or a Repeat container.
##
## `type` is kept as the raw string from the data so that unknown types can be
## carried to the validator and reported properly instead of being lost at
## parse time. Use the ProgramSchema helpers to classify it.

var id: String = ""
var type: String = ""
## Repeat count. 0 for every non-repeat block.
var count: int = 0
## Child blocks. Only Repeat blocks may have any.
var body: Array[BlockNode] = []


static func primitive(block_id: String, block_type: String) -> BlockNode:
	var node := BlockNode.new()
	node.id = block_id
	node.type = block_type
	return node


static func repeat(block_id: String, repeat_count: int, children: Array[BlockNode] = []) -> BlockNode:
	var node := BlockNode.new()
	node.id = block_id
	node.type = ProgramSchema.TYPE_REPEAT
	node.count = repeat_count
	node.body = children
	return node


func is_repeat() -> bool:
	return type == ProgramSchema.TYPE_REPEAT


func is_primitive() -> bool:
	return ProgramSchema.is_primitive_type(type)


## The SimCommand.Type for a primitive block, or -1 for anything else.
func command_type() -> int:
	return SimCommand.from_id(type)


## Deep copy. Never recurses past ProgramSchema.HARD_DEPTH_LIMIT, so a corrupt
## (cyclic) tree is truncated instead of overflowing the stack.
func duplicate_tree(depth: int = 1) -> BlockNode:
	var copy := BlockNode.new()
	copy.id = id
	copy.type = type
	copy.count = count
	if depth >= ProgramSchema.HARD_DEPTH_LIMIT:
		return copy
	for child: BlockNode in body:
		copy.body.append(child.duplicate_tree(depth + 1))
	return copy


## Structural equality including ids, counts and child order.
func equals(other: BlockNode, depth: int = 1) -> bool:
	if other == null or id != other.id or type != other.type or count != other.count:
		return false
	if body.size() != other.body.size():
		return false
	if depth >= ProgramSchema.HARD_DEPTH_LIMIT:
		return true
	for i: int in body.size():
		if not body[i].equals(other.body[i], depth + 1):
			return false
	return true


## JSON-compatible dictionary. Repeat blocks carry "n" and "body"; primitives
## carry neither unless they were built with stray data (which validation rejects).
func to_dict(depth: int = 1) -> Dictionary:
	var result: Dictionary = {
		ProgramSchema.KEY_ID: id,
		ProgramSchema.KEY_TYPE: type,
	}
	if is_repeat() or count != 0:
		result[ProgramSchema.KEY_COUNT] = count
	if is_repeat() or not body.is_empty():
		var children: Array = []
		if depth < ProgramSchema.HARD_DEPTH_LIMIT:
			for child: BlockNode in body:
				children.append(child.to_dict(depth + 1))
		result[ProgramSchema.KEY_BODY] = children
	return result
