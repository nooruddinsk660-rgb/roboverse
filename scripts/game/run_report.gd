class_name RunReport
extends RefCounted
## Everything the screen needs to show after a run (or after a refused Run tap),
## already worked out by the game's own classes. Plain data.

var score: MissionScore = null
var message: FeedbackMessage = null
var lines: RunFeedback.Lines = null
## Three entries {bit, earned, text}: reach the flag, par, bolt.
var star_lines: Array[Dictionary] = []
## True when the program was refused and never ran.
var refused: bool = false
## The block the screen should flash (the bump or the block that left the flag).
var highlight_block_id: String = ""
## A block type that would help, or empty.
var suggested_block_type: String = ""


func is_success() -> bool:
	return score != null and score.is_complete()


func stars() -> int:
	return score.stars() if score != null else 0
