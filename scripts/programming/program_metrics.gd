class_name ProgramMetrics
extends RefCounted
## Counting rules shared by the editor, the validator, the scorer and the tests.
##
## There is exactly ONE definition of "how many blocks is this program": the
## "all_nodes" policy. Every primitive block, every Repeat container and every
## child inside a Repeat counts as one. Do not re-implement it elsewhere.
##
## All functions are safe on corrupt trees (cycles, runaway depth): they stop at
## fixed bounds instead of looping.


## Blocks counted under "all_nodes". Stops counting once it exceeds
## ProgramSchema.MAX_TREE_NODES, so the result is at most MAX_TREE_NODES + 1.
static func count_blocks(blocks: Array[BlockNode]) -> int:
	var stack: Array[BlockNode] = blocks.duplicate()
	var total: int = 0
	while not stack.is_empty():
		var node: BlockNode = stack.pop_back()
		if node == null:
			continue
		total += 1
		if total > ProgramSchema.MAX_TREE_NODES:
			return total
		stack.append_array(node.body)
	return total


## How many primitive commands the program would execute (Repeat expanded).
## Capped at SimConst.MAX_PRIMITIVE_COMMANDS + 1 so huge products cannot overflow.
static func count_primitives(blocks: Array[BlockNode], depth: int = 1) -> int:
	var limit: int = SimConst.MAX_PRIMITIVE_COMMANDS + 1
	var total: int = 0
	for node: BlockNode in blocks:
		if node == null:
			continue
		if node.is_primitive():
			total += 1
		elif node.is_repeat() and depth < ProgramSchema.HARD_DEPTH_LIMIT:
			total += clampi(node.count, 0, limit) * count_primitives(node.body, depth + 1)
		if total >= limit:
			return limit
	return total


## Deepest nesting level: 0 for no blocks, 1 for a flat program, 2 with a Repeat body.
static func max_depth(blocks: Array[BlockNode], depth: int = 1) -> int:
	if blocks.is_empty():
		return depth - 1
	if depth >= ProgramSchema.HARD_DEPTH_LIMIT:
		return depth
	var deepest: int = depth
	for node: BlockNode in blocks:
		if node != null and not node.body.is_empty():
			deepest = maxi(deepest, max_depth(node.body, depth + 1))
	return deepest
