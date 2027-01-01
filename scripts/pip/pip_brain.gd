class_name PipBrain
extends RefCounted
## What Pip feels and says when something happens. Lines take turns in a fixed
## order (no randomness). Pure: no nodes, no clock of its own.

const IDLE_AFTER: float = 25.0
## Events with several lines, and how many.
const TURNS: Dictionary = {"run": 2, "bump": 2, "short": 2, "proud": 2, "hint": 2, "idle": 2, "tap": 4}
const MOODS: Dictionary = {"hello": "curious", "first_block": "curious", "run": "idle", "bump": "oops",
		"short": "oops", "done": "proud", "proud": "proud", "hint": "think", "idle": "curious", "tap": "proud",
		"guess_set": "curious", "guess_right": "proud", "guess_other": "think"}
## Only the quiet moments chirp; runs, bumps and wins already have their sounds.
const SOUNDS: Dictionary = {"hello": "pip_hello", "first_block": "pip_curious", "hint": "pip_think",
		"idle": "pip_curious", "tap": "pip_hello"}

var _used: Dictionary = {}
var _quiet: float = 0.0
var _nudged: bool = false


## `event` is a key of MOODS; `mission` picks the story line for hello and done.
func say(event: String, mission: int = 1) -> Dictionary:
	var key: String = "pip.%s" % event
	if event == "hello" or event == "done":
		key = "pip.%s_%d" % [event, mission]
	elif TURNS.has(event):
		var turn: int = _used.get(event, 0)
		_used[event] = turn + 1
		key = "pip.%s_%d" % [event, turn % int(TURNS[event]) + 1]
	return {"mood": MOODS[event], "key": key, "sound": SOUNDS.get(event, "")}


## True once after a long pause, and not again until the child does something.
func advance(delta: float) -> bool:
	_quiet += delta
	if _nudged or _quiet < IDLE_AFTER:
		return false
	_nudged = true
	return true


func stirred() -> void:
	_quiet = 0.0
	_nudged = false
