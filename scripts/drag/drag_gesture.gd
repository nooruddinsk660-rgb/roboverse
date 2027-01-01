class_name DragGesture
extends RefCounted
## Tells a TAP from a DRAG from a SCROLL, from raw press / move / release events.
## Pure logic (no nodes), so every case is tested exactly.
##
## Rules (the usual mobile conventions):
##   - small movement (within SLOP) and a quick release        -> TAP
##   - holding still for LONG_PRESS seconds                    -> DRAG starts
##   - moving past SLOP sideways (or anywhere, in a list that cannot scroll) -> DRAG starts
##   - moving past SLOP mostly up or down inside a scrolling list -> SCROLL, never a drag

enum State { IDLE, PRESSED, DRAGGING, SCROLLING }
enum Event { NONE, TAP, DRAG_START, DRAG_MOVE, DROP, SCROLL_START, SCROLL_MOVE, SCROLL_END, CANCEL }

## Movement, in canvas units, below which a touch still counts as not moving (about 2 mm).
const SLOP: float = 14.0
const LONG_PRESS: float = 0.3

var state: int = State.IDLE
var start := Vector2.ZERO
var last := Vector2.ZERO
var held: float = 0.0
var scrollable: bool = false
var _step := Vector2.ZERO


func press(at: Vector2, inside_scrolling_list: bool) -> void:
	if state != State.IDLE:
		return  # a second finger does not restart the gesture
	state = State.PRESSED
	start = at
	last = at
	held = 0.0
	_step = Vector2.ZERO
	scrollable = inside_scrolling_list


func move(at: Vector2) -> int:
	if state == State.IDLE:
		return Event.NONE
	_step = at - last
	last = at
	match state:
		State.PRESSED:
			var total: Vector2 = at - start
			if total.length() <= SLOP:
				return Event.NONE
			if scrollable and absf(total.y) > absf(total.x):
				state = State.SCROLLING
				return Event.SCROLL_START
			state = State.DRAGGING
			return Event.DRAG_START
		State.DRAGGING:
			return Event.DRAG_MOVE
		State.SCROLLING:
			return Event.SCROLL_MOVE
	return Event.NONE


## Call every frame while a finger is down: a long press starts a drag.
func tick(delta: float) -> int:
	if state != State.PRESSED:
		return Event.NONE
	held += delta
	if held >= LONG_PRESS:
		state = State.DRAGGING
		return Event.DRAG_START
	return Event.NONE


func release(at: Vector2) -> int:
	_step = at - last
	last = at
	var was: int = state
	state = State.IDLE
	match was:
		State.PRESSED:
			return Event.TAP
		State.DRAGGING:
			return Event.DROP
		State.SCROLLING:
			return Event.SCROLL_END
	return Event.NONE


func cancel() -> int:
	if state == State.IDLE:
		return Event.NONE
	state = State.IDLE
	return Event.CANCEL


func is_dragging() -> bool:
	return state == State.DRAGGING


## The movement since the previous event (used to scroll).
func step_delta() -> Vector2:
	return _step
