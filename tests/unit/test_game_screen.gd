extends GutTest
## The playable screen, driven the way a child would: taps on buttons.

var _screen: GameScreen = null


func before_each() -> void:
	_screen = load("res://scenes/game/game_screen.tscn").instantiate()
	add_child_autofree(_screen)
	await get_tree().process_frame
	await get_tree().process_frame


func _press(button: Button) -> void:
	assert_not_null(button)
	assert_false(button.disabled, "%s can be tapped" % button.text)
	button.pressed.emit()


func _build(letters: String) -> void:
	for letter: String in letters:
		match letter:
			"F":
				_press(_screen.get_palette_button("forward"))
			"L":
				_press(_screen.get_palette_button("turn_left"))
			"R":
				_press(_screen.get_palette_button("turn_right"))
			"P":
				_press(_screen.get_palette_button("repeat"))


func _finish() -> void:
	_press(_screen.get_run_button())
	_screen.session.get_driver().step_ticks(500000)
	await get_tree().process_frame
	await get_tree().process_frame


func _open(index: int) -> void:
	_press(_screen.get_mission_button(index))
	await get_tree().process_frame


# ----------------------------------------------------------------- first sight --

func test_the_first_mission_is_shown() -> void:
	assert_eq(_screen.get_title_text(), "1. Wake Up, Pip")
	assert_eq(_screen.get_palette_types(), ["forward"] as Array[String])
	assert_eq(_screen.get_chip_count(), 0)
	assert_false(_screen.is_result_visible())
	assert_eq(_screen.get_feedback_lines().size(), 0)
	assert_eq(_screen.get_hint_text(), "")
	assert_eq(_screen.get_sound_button().text, "Sound on")


func test_the_yard_shows_the_first_mission() -> void:
	var yard: YardView = _screen.get_yard_view()
	assert_not_null(yard.get_yard())
	var mission: MissionDefinition = _screen.session.get_mission()
	var start: Vector2i = mission.grid.get_start()
	assert_eq(yard.get_pip().position, Vector3(start.x, 0, start.y))


func test_only_the_missions_own_blocks_are_in_the_palette() -> void:
	await _open(1)
	assert_eq(_screen.get_palette_types().size(), 3)
	assert_null(_screen.get_palette_button("repeat"))
	await _open(3)
	assert_eq(_screen.get_palette_types().size(), 4)
	assert_not_null(_screen.get_palette_button("repeat"))


func test_empty_program_buttons_are_off() -> void:
	assert_true(_screen.get_undo_button().disabled)
	assert_true(_screen.get_delete_button().disabled)
	assert_true(_screen.get_clear_button().disabled)
	assert_false(_screen.get_run_button().disabled)


# --------------------------------------------------------------------- building --

func test_tapping_a_block_adds_it() -> void:
	_build("F")
	assert_eq(_screen.get_chip_count(), 1)
	assert_eq(_screen.session.get_editor().get_block_count(), 1)
	assert_false(_screen.get_undo_button().disabled)
	assert_false(_screen.get_clear_button().disabled)


func test_chips_are_numbered_in_order() -> void:
	await _open(1)
	_build("FRFLF")
	assert_eq(_screen.get_chip_count(), 5)
	var blocks: Array[BlockNode] = _screen.session.get_editor().get_program().blocks
	for index: int in blocks.size():
		var chip: Button = _screen.get_chip(blocks[index].id)
		assert_true(chip.text.begins_with("%d " % (index + 1)), chip.text)


func test_a_repeat_numbers_its_blocks_after_itself() -> void:
	await _open(3)
	_build("PFRFL")
	var program: Program = _screen.session.get_editor().get_program()
	assert_eq(program.blocks.size(), 1)
	assert_eq(program.blocks[0].body.size(), 4, "the new blocks went inside the Repeat")
	var inner: BlockNode = program.blocks[0].body[0]
	assert_true(_screen.get_chip(inner.id).text.begins_with("2 "))


func test_the_repeat_count_buttons_work() -> void:
	await _open(3)
	_build("PF")
	var plus: Button = _find_button("+")
	_press(plus)
	assert_eq(_screen.session.get_editor().get_program().blocks[0].count, 3)
	_press(_find_button("-"))
	_press(_find_button("-"))
	assert_eq(_screen.session.get_editor().get_program().blocks[0].count, 2, "cannot go below the minimum")


func _find_button(label: String) -> Button:
	for node: Node in _screen.find_children("*", "Button", true, false):
		if (node as Button).text == label:
			return node as Button
	return null


func test_the_block_counter_shows_use_against_the_limit() -> void:
	_build("FF")
	var found: bool = false
	for label: Node in _screen.find_children("*", "Label", true, false):
		if (label as Label).text == "2 of 6 blocks":
			found = true
	assert_true(found)


func test_undo_delete_and_clear() -> void:
	_build("FFF")
	_press(_screen.get_undo_button())
	assert_eq(_screen.get_chip_count(), 2)
	var blocks: Array[BlockNode] = _screen.session.get_editor().get_program().blocks
	_screen.get_chip(blocks[0].id).pressed.emit()
	assert_false(_screen.get_delete_button().disabled)
	_press(_screen.get_delete_button())
	assert_eq(_screen.get_chip_count(), 1)
	_press(_screen.get_clear_button())
	assert_eq(_screen.get_chip_count(), 0)


func test_a_full_program_shows_a_kind_message_and_keeps_the_program() -> void:
	_build("FFFFFF")
	_press(_screen.get_palette_button("forward"))
	assert_eq(_screen.get_chip_count(), 6)
	assert_eq(_screen.get_feedback_lines(), PackedStringArray(["Pip's program is full! Take a block away first."]))


func test_the_message_goes_away_on_the_next_edit() -> void:
	_build("FFFFFF")
	_press(_screen.get_palette_button("forward"))
	_press(_screen.get_undo_button())
	assert_eq(_screen.get_feedback_lines().size(), 0)


# -------------------------------------------------------------------- running --

func test_a_winning_run_shows_the_stars_and_the_next_button() -> void:
	_build("FFF")
	await _finish()
	assert_true(_screen.is_result_visible())
	assert_eq(_screen.get_result_stars_earned(), 3)
	assert_true(_screen.get_next_button().visible)
	assert_eq(_screen.get_mission_stars_earned(0), 3)
	assert_eq(_screen.get_run_button().text, "Run")
	assert_false(_screen.get_run_button().disabled)


func test_a_win_over_par_shows_only_the_stars_it_earned() -> void:
	await _open(1)
	_build("FRFLFLR")  # reaches the flag with the bolt, but uses 7 blocks where par is 5
	await _finish()
	assert_true(_screen.is_result_visible())
	assert_eq(_screen.get_result_stars_earned(), 2)
	assert_eq(_screen.get_mission_stars_earned(1), 2)


func test_while_running_the_controls_are_locked() -> void:
	_build("FFF")
	_press(_screen.get_run_button())
	assert_true(_screen.get_run_button().disabled)
	assert_eq(_screen.get_run_button().text, "Running...")
	assert_true(_screen.get_palette_button("forward").disabled)
	assert_true(_screen.get_clear_button().disabled)
	assert_true(_screen.get_undo_button().disabled)
	assert_true(_screen.get_reset_button().disabled)


func test_the_mission_buttons_do_nothing_mid_run() -> void:
	_build("FFF")
	_press(_screen.get_run_button())
	_screen.get_mission_button(2).pressed.emit()
	assert_eq(_screen.session.get_mission().id, _screen.session.get_mission_ids()[0])


func test_next_mission_opens_the_following_one() -> void:
	_build("FFF")
	await _finish()
	_press(_screen.get_next_button())
	await get_tree().process_frame
	assert_eq(_screen.get_title_text(), "2. Turn at the Sign")
	assert_false(_screen.is_result_visible())
	assert_eq(_screen.get_chip_count(), 0)
	assert_eq(_screen.get_mission_stars_earned(0), 3, "the first mission keeps its stars")


func test_the_last_mission_has_no_next_button() -> void:
	await _open(14)
	var mission: MissionDefinition = _screen.session.get_mission()
	_screen.session.get_editor().load_program(mission.reference)
	await _finish()
	assert_true(_screen.is_result_visible())
	assert_false(_screen.get_next_button().visible)


func test_play_again_hides_the_result_and_puts_pip_back() -> void:
	_build("FFF")
	await _finish()
	_press(_screen.get_again_button())
	assert_false(_screen.is_result_visible())
	var start: Vector2i = _screen.session.get_mission().grid.get_start()
	assert_eq(_screen.session.get_kernel().get_grid_position(), start)


func test_reset_after_a_failure_clears_the_message() -> void:
	await _open(1)
	_build("FF")
	await _finish()
	assert_gt(_screen.get_feedback_lines().size(), 0)
	_press(_screen.get_reset_button())
	assert_eq(_screen.get_feedback_lines().size(), 0)


func test_editing_after_a_win_hides_the_result() -> void:
	_build("FFF")
	await _finish()
	_press(_screen.get_undo_button())
	assert_false(_screen.is_result_visible())


func test_the_result_panel_sits_inside_the_picture_not_over_the_controls() -> void:
	_build("FFF")
	await _finish()
	await get_tree().process_frame
	var result_panel: Control = null
	for node: Node in _screen.find_children("*", "PanelContainer", true, false):
		if node.get_parent() is CenterContainer:
			result_panel = node as Control
	assert_not_null(result_panel)
	var picture: Control = result_panel.get_parent().get_parent() as Control
	assert_true(picture.get_global_rect().encloses(result_panel.get_global_rect()), "inside the picture area")
	assert_false(result_panel.get_global_rect().intersects(_screen.get_run_button().get_global_rect()), "not over Run")


func test_a_full_program_dims_the_block_but_keeps_it_tappable() -> void:
	_build("FFFFFF")
	var button: Button = _screen.get_palette_button("forward")
	assert_false(button.disabled, "a tap must explain why")
	assert_lt(button.self_modulate.a, 1.0, "dimmed")


func test_the_speed_button_switches_between_one_and_two() -> void:
	_press(_screen.get_speed_button())
	assert_eq(_screen.get_speed_button().text, "Speed 2x")
	assert_eq(_screen.session.get_speed(), SimDriver.SPEED_2X)
	_press(_screen.get_speed_button())
	assert_eq(_screen.get_speed_button().text, "Speed 1x")


func test_the_sound_button_mutes_and_unmutes() -> void:
	_press(_screen.get_sound_button())
	assert_true(_screen.sfx.muted)
	assert_eq(_screen.get_sound_button().text, "Sound off")
	_press(_screen.get_sound_button())
	assert_false(_screen.sfx.muted)
	assert_eq(_screen.get_sound_button().text, "Sound on")


# ----------------------------------------------------------- failures and hints --

func test_a_bump_shows_the_three_kind_lines_and_flashes_the_block() -> void:
	await _open(1)
	_build("FF")
	await _finish()
	assert_eq(_screen.get_feedback_lines(), PackedStringArray([
		"Pip bumped into a wall!",
		"Instruction 2 tried to move Pip into a blocked tile.",
		"Try a Turn Right before moving forward.",
	]))
	assert_false(_screen.is_result_visible())
	var blocks: Array[BlockNode] = _screen.session.get_editor().get_program().blocks
	assert_eq(_screen.get_glow_block_id(), blocks[1].id)


func test_a_bump_knocks_pip_sparks_and_shakes_the_camera() -> void:
	await _open(1)
	_build("FF")
	await _finish()
	assert_gt(_screen.feel.particles.count, 0, "sparks")
	assert_gt(_screen.feel.camera_rig.shake.trauma, 0.0, "shake")
	assert_ne(_screen.get_yard_view().get_pip().get_body().rotation.z, 0.0, "the nose dips")


func test_stopping_short_gives_a_suggestion() -> void:
	_build("FF")
	await _finish()
	assert_eq(_screen.get_feedback_lines()[0], "Pip stopped before the flag.")
	assert_eq(_screen.get_feedback_lines()[1], "Try adding a Move Forward at the end.")


func test_the_hint_button_gives_a_nudge_then_a_highlighted_action() -> void:
	await _open(1)
	_build("FF")
	await _finish()
	_press(_screen.get_hint_button())
	var nudge: String = _screen.get_hint_text()
	assert_ne(nudge, "")
	_press(_screen.get_hint_button())
	assert_ne(_screen.get_hint_text(), nudge)
	assert_eq(_screen.get_glow_block_id(), _screen.session.get_editor().get_program().blocks[1].id)


func test_a_hint_before_building_points_at_the_palette() -> void:
	_press(_screen.get_hint_button())
	_press(_screen.get_hint_button())
	assert_eq(_screen.get_glow_palette_type(), "forward")


func test_a_hint_for_a_program_not_run_yet_points_at_run() -> void:
	_build("FF")
	_press(_screen.get_hint_button())
	_press(_screen.get_hint_button())
	assert_true(_screen.is_run_glowing())


func test_an_edit_clears_the_hint_and_its_glow() -> void:
	_build("FF")
	_press(_screen.get_hint_button())
	_press(_screen.get_hint_button())
	_press(_screen.get_palette_button("forward"))
	assert_eq(_screen.get_hint_text(), "")
	assert_false(_screen.is_run_glowing())
	assert_eq(_screen.get_glow_palette_type(), "")


func test_the_hint_button_pulses_after_three_failed_runs() -> void:
	await _open(1)
	_build("FF")
	for _i: int in 3:
		await _finish()
		_press(_screen.get_reset_button())
	var brightest: float = 1.0
	for _i: int in 12:
		_screen._process(0.1)
		brightest = maxf(brightest, _screen.get_hint_button().modulate.r)
	assert_gt(brightest, 1.2)


func test_the_hint_button_is_calm_before_three_failures() -> void:
	await _open(1)
	_build("FF")
	await _finish()
	for _i: int in 12:
		_screen._process(0.1)
		assert_eq(_screen.get_hint_button().modulate, Color.WHITE)


func test_a_glowing_block_returns_to_normal_when_the_glow_clears() -> void:
	await _open(1)
	_build("FF")
	await _finish()
	var chip: Button = _screen.get_chip(_screen.get_glow_block_id())
	for _i: int in 6:
		_screen._process(0.07)
	_press(_screen.get_reset_button())
	_press(_screen.get_undo_button())
	for _i: int in 3:
		_screen._process(0.07)
	assert_eq(_screen.get_glow_block_id(), "")
	for node: Node in _screen.find_children("*", "Button", true, false):
		assert_eq((node as Button).modulate, Color.WHITE, "%s is back to normal" % (node as Button).text)
	assert_not_null(chip)


# --------------------------------------------------------------------- layout ----

func test_every_tap_target_is_big_enough() -> void:
	await _open(3)
	_build("PFRFL")
	for node: Node in _screen.find_children("*", "Button", true, false):
		var button: Button = node as Button
		assert_gte(button.custom_minimum_size.y, 60.0, "%s is at least 60 units tall" % button.text)


func test_the_screen_fits_a_phone_without_clipping_its_minimum_sizes() -> void:
	for size: Vector2 in [Vector2(1280, 720), Vector2(1600, 720)]:
		var minimum: Vector2 = _screen.get_combined_minimum_size()
		assert_lte(minimum.x, size.x, "minimum width fits %s" % str(size))
		assert_lte(minimum.y, size.y, "minimum height fits %s" % str(size))


func test_the_five_mission_buttons_switch_missions() -> void:
	for index: int in range(1, 5):
		await _open(index)
		assert_eq(_screen.session.get_mission().id, _screen.session.get_mission_ids()[index])
		assert_true(_screen.get_title_text().begins_with("%d. " % (index + 1)))


# ------------------------------------------------ the picture and its safety net ----

func test_the_3d_picture_is_drawn_into_the_main_window_not_a_sub_window() -> void:
	assert_eq(_screen.find_children("*", "SubViewport", true, false).size(), 0)
	assert_eq(_screen.find_children("*", "SubViewportContainer", true, false).size(), 0)
	assert_true(_screen.get_yard_view().get_parent() == _screen)


func test_the_picture_starts_in_3d() -> void:
	assert_eq(_screen.get_render_mode(), "3d")
	assert_true(_screen.get_yard_view().visible)
	assert_false(_screen.get_flat_view().visible)


func test_the_map_sits_inside_the_picture_area_on_every_mission() -> void:
	for index: int in range(0, 5):
		await _open(index)
		await get_tree().process_frame
		var holder: Control = _screen.get_flat_view().get_parent() as Control
		var region: Rect2 = holder.get_global_rect()
		assert_gt(region.size.x, 100.0)
		var yard: YardView = _screen.get_yard_view()
		assert_true(yard.get_region().is_equal_approx(region), "the camera knows the picture area")
		for point: Vector3 in yard.get_yard().get_frame_points():
			var screen: Vector2 = yard.get_camera().unproject_position(point)
			assert_true(region.grow(2.0).has_point(screen), "mission %d: %s is outside %s" % [index + 1, str(screen), str(region)])


func test_the_controls_do_not_cover_the_picture_area() -> void:
	var holder: Control = _screen.get_flat_view().get_parent() as Control
	var region: Rect2 = holder.get_global_rect()
	for button: Button in [_screen.get_run_button(), _screen.get_hint_button(), _screen.get_sound_button(), _screen.get_mission_button(0)]:
		assert_false(button.get_global_rect().intersects(region), "%s stays out of the picture" % button.text)


func test_the_flat_view_can_take_over() -> void:
	_screen.use_flat_view("test")
	assert_eq(_screen.get_render_mode(), "flat")
	assert_false(_screen.get_yard_view().visible)
	assert_true(_screen.get_flat_view().visible)


func test_the_flat_view_shows_the_current_mission_and_follows_the_run() -> void:
	_screen.use_flat_view("test")
	_build("FFF")
	await _finish()
	var flat: FlatYardView = _screen.get_flat_view()
	flat._process(0.016)
	var goal: Vector2i = _screen.session.get_mission().grid.get_goal()
	assert_almost_eq(flat._pose.x, float(goal.x), 0.01)
	assert_true(_screen.is_result_visible(), "the game still works in the flat view")


func test_the_flat_view_survives_changing_mission() -> void:
	_screen.use_flat_view("test")
	await _open(3)
	assert_eq(_screen.get_render_mode(), "flat")
	assert_gt(float(_screen.get_flat_view().get_layout()["tile"]), 10.0)


func test_the_3d_view_can_come_back() -> void:
	_screen.use_flat_view("test")
	_screen.use_3d_view()
	assert_eq(_screen.get_render_mode(), "3d")
	assert_true(_screen.get_yard_view().visible)
	assert_false(_screen.get_flat_view().visible)


func test_one_blank_check_is_not_enough_to_switch() -> void:
	_screen.apply_probe_result(0.0)
	assert_eq(_screen.get_render_mode(), "3d")


func test_two_blank_checks_switch_to_the_flat_view() -> void:
	_screen.apply_probe_result(0.0)
	_screen.apply_probe_result(0.01)
	assert_eq(_screen.get_render_mode(), "flat")
	var text: String = "\n".join(_screen.get_info_lines())
	assert_string_contains(text, "the 3D picture was blank")


func test_a_healthy_check_keeps_the_3d_view_for_good() -> void:
	_screen.apply_probe_result(0.0)
	_screen.apply_probe_result(0.8)
	_screen.apply_probe_result(0.0)
	_screen.apply_probe_result(0.0)
	assert_eq(_screen.get_render_mode(), "3d")


func test_a_check_that_cannot_read_the_screen_changes_nothing() -> void:
	for _i: int in 5:
		_screen.apply_probe_result(-1.0)
	assert_eq(_screen.get_render_mode(), "3d")
	assert_eq(_screen.get_probe_log().size(), 5)


func test_the_checks_are_logged_for_the_info_panel() -> void:
	_screen.apply_probe_result(0.62)
	assert_eq(_screen.get_probe_log()[0], "Picture check 1: 62% of the picture area shows scene")


func test_the_self_check_is_off_without_a_display() -> void:
	assert_false(_screen.probe_enabled, "tests run headless, where nothing can be drawn to check")


func test_the_info_button_shows_and_hides_the_panel() -> void:
	assert_false(_screen.is_info_visible())
	_press(_screen.get_info_button())
	assert_true(_screen.is_info_visible())
	_press(_screen.get_info_button())
	assert_false(_screen.is_info_visible())


func test_the_info_lines_describe_the_picture_and_the_graphics() -> void:
	var text: String = "\n".join(_screen.get_info_lines())
	for label: String in ["Picture: 3d", "Renderer:", "Graphics:", "Camera:", "Picture area:", "3D nodes:"]:
		assert_string_contains(text, label)


# ----------------------------------------------------------------- game feel ----

func test_a_new_block_pops() -> void:
	_build("F")
	assert_eq(_screen.get_pop_count(), 1)
	for _i: int in 120:
		_screen._process(1.0 / 60.0)
	assert_eq(_screen.get_pop_count(), 0, "it settles back")


func test_an_undo_does_not_pop_anything() -> void:
	_build("FF")
	for _i: int in 120:
		_screen._process(1.0 / 60.0)
	_press(_screen.get_undo_button())
	assert_eq(_screen.get_pop_count(), 0)


func test_the_earned_stars_pop_in_one_after_another() -> void:
	_build("FFF")
	_press(_screen.get_run_button())
	_screen.session.get_driver().step_ticks(500000)
	# Godot never lets a scale be exactly zero, so "hidden" means practically zero.
	assert_lt(_screen.get_star_scale(0), 0.001, "hidden until its turn")
	assert_lt(_screen.get_star_scale(2), 0.001)
	for _i: int in 30:
		_screen._process(1.0 / 60.0)
	assert_gt(_screen.get_star_scale(0), 0.5)
	assert_lt(_screen.get_star_scale(2), 0.001, "the third has not arrived yet")
	for _i: int in 120:
		_screen._process(1.0 / 60.0)
	for index: int in 3:
		assert_almost_eq(_screen.get_star_scale(index), 1.0, 0.001)


func test_winning_brings_confetti_and_a_push_in() -> void:
	_build("FFF")
	await _finish()
	assert_eq(_screen.feel.camera_rig.zoom_spring.target, CameraRig.PUSH_ZOOM)


func test_the_quality_switch_cycles_and_controls_shadows() -> void:
	_press(_screen.get_info_button())
	var button: Button = _screen.get_quality_button()
	assert_eq(button.text, "Quality: Auto")
	_press(button)
	assert_eq(button.text, "Quality: Low")
	_screen._process(0.016)
	assert_eq(_screen.feel.get_tier(), QualityMonitor.Tier.LOW)
	_press(button)
	assert_eq(button.text, "Quality: Mid")
	_press(button)
	assert_eq(button.text, "Quality: High")
	_screen._process(0.016)
	assert_eq(_screen.feel.get_tier(), QualityMonitor.Tier.HIGH)
	assert_true(_screen.get_yard_view().get_sun().shadow_enabled)
	_press(button)
	assert_eq(button.text, "Quality: Auto")
	_screen._process(0.016)
	assert_false(_screen.get_yard_view().get_sun().shadow_enabled)


func test_shadows_that_blank_the_picture_are_switched_back_off() -> void:
	_press(_screen.get_info_button())
	for _i: int in 3:
		_press(_screen.get_quality_button())  # to High
	_screen._process(0.016)
	_screen.apply_tier_probe_result(0.0)
	assert_eq(_screen.feel.get_tier(), QualityMonitor.Tier.MID)
	assert_false(_screen.get_yard_view().get_sun().shadow_enabled)
	assert_eq(_screen.get_quality_button().text, "Quality: Mid")


func test_healthy_shadows_stay_on() -> void:
	_press(_screen.get_info_button())
	for _i: int in 3:
		_press(_screen.get_quality_button())
	_screen._process(0.016)
	_screen.apply_tier_probe_result(0.7)
	assert_true(_screen.get_yard_view().get_sun().shadow_enabled)


func test_the_motion_switch_reduces_motion() -> void:
	_press(_screen.get_info_button())
	_press(_screen.get_motion_button())
	assert_true(_screen.feel.reduced_motion)
	assert_eq(_screen.get_motion_button().text, "Motion: Reduced")
	_press(_screen.get_motion_button())
	assert_false(_screen.feel.reduced_motion)


func test_music_is_not_built_without_a_display() -> void:
	assert_false(_screen.music_enabled)
	assert_false(_screen.music.is_ready())


func test_running_ducks_the_music_and_finishing_restores_it() -> void:
	_build("FFF")
	_press(_screen.get_run_button())
	assert_true(_screen.music.is_ducked())
	_screen.session.get_driver().step_ticks(500000)
	assert_false(_screen.music.is_ducked())


func test_muting_the_sound_also_mutes_the_music() -> void:
	_press(_screen.get_sound_button())
	assert_true(_screen.music.muted)
	_press(_screen.get_sound_button())
	assert_false(_screen.music.muted)


func test_the_info_panel_reports_quality_effects_and_music() -> void:
	var text: String = "\n".join(_screen.get_info_lines())
	for label: String in ["Quality:", "95th percentile", "Effects:", "Music:"]:
		assert_string_contains(text, label)


func test_the_camera_eases_in_when_a_mission_opens() -> void:
	await _open(1)
	assert_gt(_screen.feel.camera_rig.zoom(), 1.02)


func test_winning_bursts_confetti_in_front_of_the_results() -> void:
	_build("FFF")
	await _finish()
	_screen.get_confetti()._process(0.016)
	assert_true(_screen.get_confetti().is_busy())
	assert_gt(_screen.get_confetti().system.count, 0)
	assert_eq(_screen.get_confetti().get_index(), _screen.get_child_count() - 1, "drawn last, so in front")
	_press(_screen.get_again_button())
	assert_false(_screen.get_confetti().is_busy(), "it clears when the result closes")


func test_reduced_motion_means_no_confetti() -> void:
	_press(_screen.get_info_button())
	_press(_screen.get_motion_button())
	_press(_screen.get_info_button())
	_build("FFF")
	await _finish()
	assert_false(_screen.get_confetti().is_busy())
