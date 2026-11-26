class_name PrimitiveRequest
extends RefCounted
## One primitive command the interpreter asks the simulation to perform.

## A SimCommand.Type value.
var command_type: int = SimCommand.Type.FORWARD
## The program block that asked for it.
var block_id: String = ""
## The enclosing Repeat's id, or empty for a top-level block.
var parent_block_id: String = ""
## 0-based position among the primitives dispatched in this run.
var sequence_index: int = 0
