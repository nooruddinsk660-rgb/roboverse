extends GutTest
## RenderProbe: telling a real 3D picture from an empty box, from a screenshot.

const BACKDROP := Color(0.105882, 0.133333, 0.188235)


func _image(width: int, height: int, colour: Color) -> Image:
	var image := Image.create(width, height, false, Image.FORMAT_RGB8)
	image.fill(colour)
	return image


func _fill_rect(image: Image, rect: Rect2i, colour: Color) -> void:
	image.fill_rect(rect, colour)


func test_a_plain_background_shows_no_scene() -> void:
	var fraction: float = RenderProbe.visible_fraction(_image(200, 100, BACKDROP), Rect2(10, 10, 180, 80), Vector2(200, 100), BACKDROP)
	assert_eq(fraction, 0.0)
	assert_false(RenderProbe.is_healthy(fraction))


func test_a_full_picture_shows_all_scene() -> void:
	var fraction: float = RenderProbe.visible_fraction(_image(200, 100, Color("7a4a2b")), Rect2(10, 10, 180, 80), Vector2(200, 100), BACKDROP)
	assert_eq(fraction, 1.0)
	assert_true(RenderProbe.is_healthy(fraction))


func test_half_a_picture_is_about_half() -> void:
	var image: Image = _image(200, 100, BACKDROP)
	_fill_rect(image, Rect2i(0, 0, 100, 100), Color("e9b878"))
	var fraction: float = RenderProbe.visible_fraction(image, Rect2(0, 0, 200, 100), Vector2(200, 100), BACKDROP)
	assert_almost_eq(fraction, 0.5, 0.05)


func test_only_the_picture_region_counts() -> void:
	# The right half (the controls) is bright, but the picture area on the left is empty.
	var image: Image = _image(200, 100, BACKDROP)
	_fill_rect(image, Rect2i(100, 0, 100, 100), Color.WHITE)
	var fraction: float = RenderProbe.visible_fraction(image, Rect2(0, 0, 90, 100), Vector2(200, 100), BACKDROP)
	assert_eq(fraction, 0.0)


func test_a_denser_screen_is_sampled_in_the_right_place() -> void:
	# The image is twice the size of the canvas (a high-density phone screen).
	var image: Image = _image(400, 200, BACKDROP)
	_fill_rect(image, Rect2i(0, 0, 200, 200), Color("e9b878"))  # the left half of the canvas
	var left: float = RenderProbe.visible_fraction(image, Rect2(0, 0, 100, 100), Vector2(200, 100), BACKDROP)
	var right: float = RenderProbe.visible_fraction(image, Rect2(100, 0, 100, 100), Vector2(200, 100), BACKDROP)
	assert_eq(left, 1.0)
	assert_eq(right, 0.0)


func test_a_slightly_different_colour_still_counts_as_empty() -> void:
	var nearly: Color = BACKDROP + Color(0.01, 0.01, 0.01, 0.0)
	assert_eq(RenderProbe.visible_fraction(_image(100, 100, nearly), Rect2(0, 0, 100, 100), Vector2(100, 100), BACKDROP), 0.0)


func test_a_clearly_different_colour_counts_in_any_channel() -> void:
	for colour: Color in [BACKDROP + Color(0.2, 0, 0, 0), BACKDROP + Color(0, 0.2, 0, 0), BACKDROP + Color(0, 0, 0.2, 0)]:
		assert_eq(RenderProbe.visible_fraction(_image(100, 100, colour), Rect2(0, 0, 100, 100), Vector2(100, 100), BACKDROP), 1.0)


func test_no_image_means_no_judgement() -> void:
	assert_eq(RenderProbe.visible_fraction(null, Rect2(0, 0, 10, 10), Vector2(10, 10), BACKDROP), -1.0)
	assert_eq(RenderProbe.visible_fraction(Image.new(), Rect2(0, 0, 10, 10), Vector2(10, 10), BACKDROP), -1.0)


func test_a_missing_canvas_or_tiny_region_means_no_judgement() -> void:
	var image: Image = _image(100, 100, BACKDROP)
	assert_eq(RenderProbe.visible_fraction(image, Rect2(0, 0, 50, 50), Vector2.ZERO, BACKDROP), -1.0)
	assert_eq(RenderProbe.visible_fraction(image, Rect2(0, 0, 2, 2), Vector2(100, 100), BACKDROP), -1.0)


func test_a_region_partly_off_the_screen_is_safe() -> void:
	var fraction: float = RenderProbe.visible_fraction(_image(100, 100, Color.WHITE), Rect2(-50, -50, 400, 400), Vector2(100, 100), BACKDROP)
	assert_eq(fraction, 1.0)


func test_the_health_threshold() -> void:
	assert_false(RenderProbe.is_healthy(0.09))
	assert_true(RenderProbe.is_healthy(0.10))
	assert_true(RenderProbe.is_healthy(0.8))
	assert_false(RenderProbe.is_healthy(-1.0))
	assert_true(RenderProbe.is_healthy(0.3, 0.25))
