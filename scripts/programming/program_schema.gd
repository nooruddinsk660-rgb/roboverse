class_name ProgramSchema
extends RefCounted
## Constants and tiny helpers that define the program AST contract (v1).
##
## A program is JSON-compatible data:
##   { "schema_version": 1, "mission": "<id>", "blocks": [ <block>, ... ] }
## and a block is
##   { "id": "<unique>", "t": "forward" | "turn_left" | "turn_right" }
##   { "id": "<unique>", "t": "repeat", "n": 2..9, "body": [ <block>, ... ] }
##
## Block ids are the stable identity of a block. They never come from array
## positions, so reordering, undo and redo keep every id unchanged.

const VERSION: int = 1

const KEY_SCHEMA_VERSION: String = "schema_version"
const KEY_MISSION: String = "mission"
const KEY_BLOCKS: String = "blocks"
const KEY_ID: String = "id"
const KEY_TYPE: String = "t"
const KEY_COUNT: String = "n"
const KEY_BODY: String = "body"

const TYPE_FORWARD: String = "forward"
const TYPE_TURN_LEFT: String = "turn_left"
const TYPE_TURN_RIGHT: String = "turn_right"
const TYPE_REPEAT: String = "repeat"

## Blocks that become exactly one SimCommand. Ids match SimCommand ids.
const PRIMITIVE_TYPES: Array[String] = [TYPE_FORWARD, TYPE_TURN_LEFT, TYPE_TURN_RIGHT]
const ALL_TYPES: Array[String] = [TYPE_FORWARD, TYPE_TURN_LEFT, TYPE_TURN_RIGHT, TYPE_REPEAT]

## Repeat count limits (PRD section 8). Missions may narrow but never widen them.
const REPEAT_MIN: int = 2
const REPEAT_MAX: int = 9

## Deepest block nesting the language allows. Depth 1 = top level, depth 2 =
## inside a Repeat. Nested Repeat is therefore structurally impossible in v1.
const MAX_DEPTH: int = 2
## Absolute ceiling on blocks in one program (every node counts). Missions set
## a stricter `max_blocks`; this bound exists so even a hostile or corrupt
## program cannot make parsing, validation or counting expensive.
const MAX_TREE_NODES: int = 64
## Recursion guard for code that walks a tree that may be corrupt (cycles).
const HARD_DEPTH_LIMIT: int = 8

const MAX_ID_LENGTH: int = 64

## The only block-count policy v1 knows: every block counts, containers and children alike.
const COUNT_POLICY_ALL_NODES: String = "all_nodes"


static func is_primitive_type(block_type: String) -> bool:
	return PRIMITIVE_TYPES.has(block_type)


static func is_known_type(block_type: String) -> bool:
	return ALL_TYPES.has(block_type)


## 1 to 64 characters, each one of A-Z a-z 0-9 _ -
static func is_valid_id(block_id: String) -> bool:
	var length: int = block_id.length()
	if length == 0 or length > MAX_ID_LENGTH:
		return false
	for i: int in length:
		var c: int = block_id.unicode_at(i)
		var ok: bool = (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 95 or c == 45
		if not ok:
			return false
	return true


## Reads a JSON-style number as an int. JSON parsers hand back floats for every
## number, so a float is accepted only when it is finite, within +-1e9 and
## exactly integral. Returns null for anything else (strings, bools, NaN, 2.5 ...).
static func integral(value: Variant) -> Variant:
	match typeof(value):
		TYPE_INT:
			return value
		TYPE_FLOAT:
			var number: float = value
			if is_nan(number) or is_inf(number) or absf(number) > 1.0e9 or number != floorf(number):
				return null
			return int(number)
	return null
