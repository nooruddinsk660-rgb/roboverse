extends GutTest
## ScreenConfetti: the celebration drawn in front of the interface.

const DT: float = 1.0 / 60.0


func _layer() -> ScreenConfetti:
	var layer := ScreenConfetti.new()
	layer.size = Vector2(1600, 720)
	add_child_autofree(layer)
	return layer


func _run(layer: ScreenConfetti, seconds: float) -> void:
	var t: float = 0.0
	while t < seconds:
		layer._process(DT)
		t += DT


func test_it_is_quiet_until_asked() -> void:
	var layer: ScreenConfetti = _layer()
	_run(layer, 0.5)
	assert_false(layer.is_busy())
	assert_eq(layer.system.count, 0)


func test_it_never_takes_taps() -> void:
	assert_eq(_layer().mouse_filter, Control.MOUSE_FILTER_IGNORE)


func test_a_burst_fires_several_volleys_from_both_bottom_corners() -> void:
	var layer: ScreenConfetti = _layer()
	layer.burst(Rect2(12, 170, 930, 540))
	layer._process(DT)
	var first: int = layer.system.count
	assert_eq(first, 12, "two cannons of six")
	var left: int = 0
	var right: int = 0
	for i: int in layer.system.count:
		if layer.system.px[i] < 450:
			left += 1
		else:
			right += 1
	assert_eq(left, 6)
	assert_eq(right, 6)
	_run(layer, 0.7)
	assert_gt(layer.system.count, first)


func test_the_confetti_flies_up_and_inward_then_falls() -> void:
	var layer: ScreenConfetti = _layer()
	layer.burst(Rect2(12, 170, 930, 540))
	layer._process(DT)
	var start_height: float = layer.system.py[0]
	var highest: float = start_height
	for _i: int in 40:
		layer._process(DT)
		highest = maxf(highest, layer.system.py[0])
	assert_gt(highest - start_height, 150.0, "it climbs a good way")
	for _i: int in 60:
		layer._process(DT)
	assert_true(layer.system.count == 0 or layer.system.vy[0] < 0.0, "and comes back down")


func test_it_finishes_by_itself() -> void:
	var layer: ScreenConfetti = _layer()
	layer.burst(Rect2(12, 170, 930, 540))
	_run(layer, 4.0)
	assert_false(layer.is_busy())


func test_stop_clears_it_at_once() -> void:
	var layer: ScreenConfetti = _layer()
	layer.burst(Rect2(12, 170, 930, 540))
	layer._process(DT)
	layer.stop()
	assert_false(layer.is_busy())
	assert_eq(layer.system.count, 0)


func test_drawing_it_is_safe() -> void:
	var layer: ScreenConfetti = _layer()
	layer.burst(Rect2(0, 0, 500, 500))
	layer._process(DT)
	layer.queue_redraw()
	await get_tree().process_frame
	assert_true(layer.is_inside_tree())
