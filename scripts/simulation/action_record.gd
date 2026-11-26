class_name ActionRecord
extends RefCounted
## Structured record of one primitive command, produced by SimKernel.
##
## This is the raw material for Pip's Black Box (Addendum A3): replay,
## investigation and ghost trails are all reconstructed from these records,
## never from animation state. It holds only what is needed to rebuild and
## understand gameplay; it contains no personal data and is never transmitted.
##
## A run can hold at most SimConst.MAX_PRIMITIVE_COMMANDS records, so a full
## trace is naturally bounded.

enum Status { COMPLETED, BUMPED }
enum BumpReason { NONE, WALL, OUT_OF_BOUNDS }

## Sequence number within the run, starting at 0.
var event_id: int = 0
## Id of the program block that requested this command. Empty when the command
## did not come from a program block (for example a hard-coded spike sequence).
var block_id: String = ""
## Id of the enclosing Repeat block, or empty for a top-level block.
var parent_block_id: String = ""
var command_type: int = SimCommand.Type.FORWARD

var start_position: Vector2i = SimConst.NO_TILE
var end_position: Vector2i = SimConst.NO_TILE
var start_heading: int = Heading.EAST
var end_heading: int = Heading.EAST
## Value of the kernel tick counter when the command began and when it ended.
var start_tick: int = 0
var end_tick: int = 0

var execution_status: int = Status.COMPLETED
## Verdict produced by THIS command: BUMP for a blocked move, otherwise NONE.
## The final SUCCESS / NOT_AT_GOAL verdict belongs to the run, not to a command.
var outcome: int = SimOutcome.Result.NONE
var failure_reason: int = BumpReason.NONE
## For a Forward command: the tile it tried to enter. NO_TILE for turns.
var attempted_position: Vector2i = SimConst.NO_TILE
## Distance Pip actually travelled before stopping, in tiles. 1.0 for a
## completed Forward, about 0.3 for a bump, 0.0 for a turn.
var travelled_tiles: float = 0.0
## Positions of bonus bolts collected by this command (empty or one entry).
var bonus_events: Array[Vector2i] = []
## Gap between the integrated float pose and the discrete pose just before the
## snap. Should be ~1e-15; kept so tests can prove the snap hides no real error.
var pre_snap_drift: float = 0.0


func was_blocked() -> bool:
	return execution_status == Status.BUMPED


## Plain-data copy for tests, comparisons and later serialisation.
func to_dict() -> Dictionary:
	var bonus: Array = []
	for tile: Vector2i in bonus_events:
		bonus.append([tile.x, tile.y])
	return {
		"event_id": event_id,
		"block_id": block_id,
		"parent_block_id": parent_block_id,
		"command_type": command_type,
		"start_position": [start_position.x, start_position.y],
		"end_position": [end_position.x, end_position.y],
		"start_heading": start_heading,
		"end_heading": end_heading,
		"start_tick": start_tick,
		"end_tick": end_tick,
		"execution_status": execution_status,
		"outcome": outcome,
		"failure_reason": failure_reason,
		"attempted_position": [attempted_position.x, attempted_position.y],
		"travelled_tiles": travelled_tiles,
		"bonus_events": bonus,
		"pre_snap_drift": pre_snap_drift,
	}
