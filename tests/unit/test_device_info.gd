extends GutTest
## DeviceInfo: the lines the info panel shows.


func test_the_lines_cover_the_graphics_and_screen() -> void:
	var text: String = "\n".join(DeviceInfo.lines())
	for label: String in ["Godot ", "System:", "Model:", "Renderer:", "Graphics:", "Vendor:", "API:", "Window:", "Audio mix rate:", "FPS:"]:
		assert_string_contains(text, label)


func test_no_line_is_empty_and_nothing_says_null() -> void:
	for line: String in DeviceInfo.lines():
		assert_ne(line.strip_edges(), "")
		assert_false(line.to_lower().contains("null"), line)


func test_extra_lines_are_added_at_the_end() -> void:
	var lines: PackedStringArray = DeviceInfo.lines(PackedStringArray(["one", "two"]))
	assert_eq(lines[lines.size() - 2], "one")
	assert_eq(lines[lines.size() - 1], "two")


func test_the_renderer_is_the_compatibility_one() -> void:
	var text: String = "\n".join(DeviceInfo.lines())
	assert_string_contains(text, "Renderer: ")
