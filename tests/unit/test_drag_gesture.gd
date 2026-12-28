extends GutTest
## DragGesture: tap, long-press drag, sideways drag, and scroll are told apart.

const E := DragGesture.Event
const S := DragGesture.State


func _gesture(scrollable: bool = true) -> DragGesture:
	var gesture := DragGesture.new()
	gesture.press(Vector2(100, 100), scrollable)
	return gesture


func test_a_quick_touch_is_a_tap() -> void:
	var gesture: DragGesture = _gesture()
	assert_eq(gesture.tick(0.05), E.NONE)
	assert_eq(gesture.release(Vector2(102, 101)), E.TAP)
	assert_eq(gesture.state, S.IDLE)


func test_a_wobbly_finger_within_the_slop_is_still_a_tap() -> void:
	var gesture: DragGesture = _gesture()
	assert_eq(gesture.move(Vector2(108, 106)), E.NONE)
	assert_eq(gesture.move(Vector2(95, 93)), E.NONE)
	assert_eq(gesture.release(Vector2(100, 100)), E.TAP)


func test_holding_still_starts_a_drag() -> void:
	var gesture: DragGesture = _gesture()
	var events: Array = []
	for _i: int in 20:
		events.append(gesture.tick(0.02))
	assert_has(events, E.DRAG_START)
	assert_true(gesture.is_dragging())
	assert_eq(events.count(E.DRAG_START), 1, "starts once")


func test_the_long_press_takes_the_stated_time() -> void:
	var gesture: DragGesture = _gesture()
	assert_eq(gesture.tick(DragGesture.LONG_PRESS - 0.01), E.NONE)
	assert_eq(gesture.tick(0.02), E.DRAG_START)


func test_pulling_sideways_starts_a_drag_at_once() -> void:
	var gesture: DragGesture = _gesture()
	assert_eq(gesture.move(Vector2(130, 104)), E.DRAG_START)
	assert_eq(gesture.move(Vector2(160, 200)), E.DRAG_MOVE)
	assert_eq(gesture.release(Vector2(160, 205)), E.DROP)


func test_moving_up_or_down_in_a_scrolling_list_scrolls_instead() -> void:
	var gesture: DragGesture = _gesture(true)
	assert_eq(gesture.move(Vector2(103, 140)), E.SCROLL_START)
	assert_eq(gesture.move(Vector2(103, 180)), E.SCROLL_MOVE)
	assert_almost_eq(gesture.step_delta().y, 40.0, 1.0e-6)
	assert_eq(gesture.tick(1.0), E.NONE, "a scroll never turns into a long press")
	assert_eq(gesture.release(Vector2(103, 180)), E.SCROLL_END)


func test_outside_a_scrolling_list_any_direction_drags() -> void:
	var gesture: DragGesture = _gesture(false)
	assert_eq(gesture.move(Vector2(100, 160)), E.DRAG_START)


func test_a_second_finger_does_not_restart_the_gesture() -> void:
	var gesture: DragGesture = _gesture()
	gesture.press(Vector2(500, 500), false)
	assert_eq(gesture.start, Vector2(100, 100))
	assert_true(gesture.scrollable)


func test_cancel_ends_any_gesture() -> void:
	var gesture: DragGesture = _gesture()
	gesture.move(Vector2(200, 100))
	assert_eq(gesture.cancel(), E.CANCEL)
	assert_eq(gesture.cancel(), E.NONE)
	assert_eq(gesture.release(Vector2.ZERO), E.NONE)


func test_events_without_a_press_do_nothing() -> void:
	var gesture := DragGesture.new()
	assert_eq(gesture.move(Vector2(10, 10)), E.NONE)
	assert_eq(gesture.tick(1.0), E.NONE)
	assert_eq(gesture.release(Vector2.ZERO), E.NONE)


func test_a_drag_keeps_moving_even_back_to_the_start() -> void:
	var gesture: DragGesture = _gesture()
	gesture.move(Vector2(200, 100))
	assert_eq(gesture.move(Vector2(100, 100)), E.DRAG_MOVE)
	assert_eq(gesture.release(Vector2(100, 100)), E.DROP, "it was a drag, so never a tap")
