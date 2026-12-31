extends GutTest
## The build check screen: the same report the phone shows, read headless.

const CheckScene = preload("res://scenes/devcheck/device_check.gd")


func test_the_report_says_everything_passed() -> void:
	var lines: Array[String] = CheckScene.build_report()
	assert_eq(lines[0], "RoboVerse build check")
	assert_eq(lines.back(), "All checks passed")


func test_the_report_lists_every_mission_with_three_stars() -> void:
	var lines: Array[String] = CheckScene.build_report()
	assert_true(lines.has("Campaign: 15 missions loaded"))
	var missions: int = 0
	for line: String in lines:
		if line.begins_with("Mission "):
			missions += 1
			assert_string_contains(line, "3 of 3 stars")
	assert_eq(missions, 15)


func test_the_report_shows_the_sample_feedback_and_both_hints() -> void:
	var text: String = "\n".join(CheckScene.build_report())
	assert_string_contains(text, "Pip bumped into a wall!")
	assert_string_contains(text, "Instruction 2 tried to move Pip into a blocked tile.")
	assert_string_contains(text, "Try a Turn Right before moving forward.")
	assert_string_contains(text, "Hint 1: ")
	assert_string_contains(text, "Hint 2: The glowing block ran Pip into a wall. Try a Turn Right before it!")


func test_the_screen_shows_the_report() -> void:
	var screen: Control = load("res://scenes/devcheck/device_check.tscn").instantiate()
	add_child_autofree(screen)
	await get_tree().process_frame
	assert_string_contains(screen.get_report_text(), "All checks passed")


func test_the_screen_has_a_large_touch_button_to_the_demo() -> void:
	var screen: Control = load("res://scenes/devcheck/device_check.tscn").instantiate()
	add_child_autofree(screen)
	await get_tree().process_frame
	var buttons: Array[Node] = screen.find_children("*", "Button", true, false)
	assert_eq(buttons.size(), 1)
	assert_gte((buttons[0] as Button).custom_minimum_size.y, 96.0, "a comfortable tap target")
	assert_true(ResourceLoader.exists("res://scenes/spike/m0_spike.tscn"), "the demo the button opens exists")
