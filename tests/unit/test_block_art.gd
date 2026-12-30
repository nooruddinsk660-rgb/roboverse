extends GutTest
## The tile shape and icons: an arrow must point the way it says.


func _tip(block_type: String) -> Vector2:
	var head: PackedVector2Array = BlockArt.icon(block_type)["heads"][0]
	return head[0]


func test_arrows_point_the_way_they_say() -> void:
	assert_lt(_tip("forward").y, -0.8, "up")
	assert_lt(_tip("turn_left").x, -0.8, "left")
	assert_gt(_tip("turn_right").x, 0.8, "right")


func test_left_and_right_are_mirror_images() -> void:
	var left: PackedVector2Array = BlockArt.icon("turn_left")["strokes"][0]
	var right: PackedVector2Array = BlockArt.icon("turn_right")["strokes"][0]
	assert_eq(left.size(), right.size())
	for i: int in left.size():
		assert_almost_eq(left[i].x, -right[i].x, 0.0001)
		assert_almost_eq(left[i].y, right[i].y, 0.0001)


func test_every_block_has_an_icon_inside_its_square() -> void:
	for block_type: String in ["forward", "turn_left", "turn_right", "repeat"]:
		var shape: Dictionary = BlockArt.icon(block_type)
		assert_gt(shape["strokes"].size(), 0, block_type)
		for line: PackedVector2Array in shape["strokes"] + shape["heads"]:
			for point: Vector2 in line:
				assert_true(absf(point.x) <= 1.2 and absf(point.y) <= 1.2, "%s %s" % [block_type, point])


func test_the_tile_outline_is_one_clean_shape_that_interlocks() -> void:
	var points: PackedVector2Array = BlockArt.tile_points(Vector2(300, 64))
	assert_gt(Geometry2D.triangulate_polygon(points).size(), 0, "it can be filled")
	var lowest: float = 0.0
	for point: Vector2 in points:
		lowest = maxf(lowest, point.y)
	assert_eq(lowest, 64.0 + BlockArt.NOTCH_D, "the tab fits the notch below")
