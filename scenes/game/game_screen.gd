class_name GameScreen
extends Control
## The playable screen: the 3D yard on the left, and on the right the block
## palette, Pip's program, kind feedback, hints and the run controls.
##
## This file only DRAWS and forwards taps to the GameSession (which holds the
## rules). Layout is for landscape phones; every tap target is at least 60 units
## tall on the 720-unit-high canvas (about 8 mm on a 6.5 inch phone).

const MARGIN: int = 12
const TARGET: float = 64.0

var session: GameSession = null
var sfx: SfxPlayer = null

var _yard: YardView = null
var _flat: FlatYardView = null
var _diag_panel: PanelContainer = null
var _diag_label: Label = null
var _info_button: Button = null
var _title_label: Label = null
var _task_label: Label = null
var _mission_buttons: Array[Button] = []
var _mission_stars: Array[HBoxContainer] = []
var _palette_row: GridContainer = null
var _palette_buttons: Dictionary = {}
var _board: ProgramBoard = null
var _scroll: ScrollContainer = null
var _controls_box: VBoxContainer = null
var _drag: BlockDragController = null
var _show_glow_in: int = -1
## Where progress is kept. Empty means "the normal file" on a device and "nowhere"
## without a display (tests); NO_SAVE switches saving off (screenshot tools).
var save_path: String = ""
## Set by the app shell: the bench is then one page among several.
signal leave_requested(where: String)
var in_app: bool = false
var start_mission: String = ""
var yard_mission: MissionDefinition = null  # set instead, for the Free Yard
var _map_button: Button = null
var _result_map_button: Button = null
var _stars_before: int = 0
var brain := PipBrain.new()
var _lab: TimeLab = null
var _replay: Replay = null
var _guess: Vector2i = TopView.NONE
var _pip: PipCorner = null
var _was_new: bool = false
var _said_first: bool = false
const NO_SAVE: String = "none"
var _redo_button: Button = null
var _gear_button: GearButton = null
var _settings: SettingsPanel = null
var _sized: Array = []  # [control, normal font size] for text the large setting grows
const LARGE_TEXT: float = 1.2
var _count_label: Label = null
var _empty_label: Label = null
var _feedback_panel: PanelContainer = null
var _what_label: Label = null
var _which_label: Label = null
var _try_label: Label = null
var _hint_label: Label = null
var _run_button: Button = null
var _reset_button: Button = null
var _speed_button: Button = null
var _undo_button: Button = null
var _delete_button: Button = null
var _clear_button: Button = null
var _hint_button: Button = null
var _sound_button: Button = null
var _result_panel: PanelContainer = null
var _overlay_layer: CenterContainer = null
var _view_holder: Control = null
var _result_title: Label = null
var _result_what: Label = null
var _result_stars: HBoxContainer = null
var _result_lines: VBoxContainer = null
var _next_button: Button = null
var _again_button: Button = null
var _margin_box: MarginContainer = null

var _chips: Dictionary = {}
var _number: int = 0
var _time: float = 0.0
## Effects: particles, camera motion, Pip's body motion, frame-rate quality tiers.
var feel: FeelDirector = null
var music: MusicDirector = null
## Music takes a second or two of work to build; switched off where there is no display (tests).
var music_enabled: bool = true
var _pop_block_id: String = ""
var _pops: Dictionary = {}
var _star_clock: float = -1.0
var _star_target: int = 0
var _stars_sounded: int = 0
var _tier_probe_in: int = -1
var _quality_button: Button = null
var _motion_button: Button = null
var _confetti: ScreenConfetti = null
var _glow_block_id: String = ""
var _glow_palette_type: String = ""
var _glow_run: bool = false
var _glowing: Array[Control] = []

## "3d" (the real picture) or "flat" (the 2D fallback). The game switches to "flat"
## by itself if it sees an empty 3D picture; see [method _run_probe].
var render_mode: String = "3d"
## Switched off in tests that run without a display.
var probe_enabled: bool = true
var _probe_frames: int = 0
var _probe_busy: bool = false
var _probe_blank: int = 0
var _probe_healthy: bool = false
var _probe_log: PackedStringArray = PackedStringArray()
var _flat_reason: String = ""


func _ready() -> void:
	theme = GameTheme.build()
	probe_enabled = DisplayServer.get_name() != "headless"
	music_enabled = DisplayServer.get_name() != "headless"
	if session == null:
		session = GameSession.create_default()
	if session == null:
		return
	if session.get_parent() == null:
		add_child(session)
	if save_path.is_empty() and DisplayServer.get_name() != "headless":
		save_path = SaveStore.DEFAULT_PATH
	if not save_path.is_empty() and save_path != NO_SAVE:
		session.attach_store(SaveStore.new(save_path))
	if sfx == null:
		sfx = SfxPlayer.new()
		add_child(sfx)
	feel = FeelDirector.new()
	add_child(feel)
	feel.bolt_collected.connect(_on_bolt_collected)
	feel.tier_changed.connect(_on_tier_changed)
	if music == null:
		music = MusicDirector.new()
		add_child(music)
	else:
		music_enabled = false  # the app already built it
	_build_ui()
	_yard.set_feel(feel)
	_flat.set_feel(feel)
	_build_drag()
	_confetti = ScreenConfetti.new()
	_confetti.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_confetti)  # added last, so it is drawn in front of everything
	session.mission_opened.connect(_on_mission_opened)
	session.program_edited.connect(_on_program_edited)
	session.edit_refused.connect(_on_edit_refused)
	session.run_started.connect(_on_run_started)
	session.run_finished.connect(_on_run_finished)
	session.run_reset.connect(_on_run_reset)
	session.hint_given.connect(_on_hint_given)
	get_viewport().size_changed.connect(_apply_safe_margins)
	get_viewport().size_changed.connect(_update_region_later)
	_apply_safe_margins()
	_settings = SettingsPanel.new(session.get_text())
	_settings.toggled.connect(_on_setting_toggled)
	_settings.reset_confirmed.connect(_on_reset_progress)
	add_child(_settings)
	move_child(_settings, _confetti.get_index())  # the confetti stays in front of everything
	_lab = TimeLab.new(session.get_text())
	_lab.guessed.connect(_on_guessed)
	add_child(_lab)
	move_child(_lab, _settings.get_index())
	_apply_settings()
	if in_app:
		_fit_into_app()
	if yard_mission != null:
		session.open_free_yard(yard_mission)
		_map_button.text = _t("ui.edit_yard")
		_result_map_button.text = _t("ui.edit_yard")
	else:
		session.open_mission(start_mission if not start_mission.is_empty() else session.get_last_mission_id())
	if music_enabled:
		music.start_building.call_deferred()


# ----------------------------------------------------------------------- build --

func _t(key: String) -> String:
	return session.get_text().text(key)


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	# The 3D yard is drawn straight into the main window, behind the controls (a
	# separate sub-window for it is what came out blank on the first phone). The
	# area where the picture shows is left transparent, so the 3D is visible there.
	_yard = YardView.new()
	add_child(_yard)

	_margin_box = MarginContainer.new()
	_margin_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_margin_box)

	var main := HBoxContainer.new()
	main.add_theme_constant_override("separation", MARGIN)
	_margin_box.add_child(main)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.55
	left.add_theme_constant_override("separation", 8)
	main.add_child(left)
	var header := PanelContainer.new()
	header.add_theme_stylebox_override("panel", GameTheme.box(Look.BACKDROP, Look.BACKDROP, 0, 0))
	left.add_child(header)
	var header_box := VBoxContainer.new()
	header_box.add_theme_constant_override("separation", 8)
	header.add_child(header_box)
	_build_top_bar(header_box)
	_build_view(left, header_box)

	var side := PanelContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.size_flags_stretch_ratio = 1.0
	side.custom_minimum_size = Vector2(440, 0)
	main.add_child(side)
	_build_side(side)
	_build_result_overlay()


## Inside the app the mission numbers give way to a Map button.
func _fit_into_app() -> void:
	var bar: Control = null
	for i: int in session.get_mission_ids().size():
		var holder: Control = get_mission_button(i).get_parent()
		holder.visible = false
		bar = holder.get_parent()
	_map_button = _control_button(_t("ui.map"), func() -> void: leave_requested.emit(_way_back()), 120)
	bar.add_child(_map_button)
	bar.move_child(_map_button, 0)
	_result_map_button = _control_button(_t("ui.map"), func() -> void: leave_requested.emit(_way_back()), 130)
	_next_button.get_parent().add_child(_result_map_button)
	_next_button.custom_minimum_size.x = 210
	_again_button.custom_minimum_size.x = 180
	_settings.show_start_over(false)


func _way_back() -> String:
	return "yard" if yard_mission != null else "map"


## Closes whatever lies over the bench. True when there was something to close.
func close_overlay() -> bool:
	if _settings.visible:
		_settings.close()
		return true
	if _lab.visible:
		_lab.close()
		return true
	return false


func get_map_button() -> Button:
	return _map_button


func _build_drag() -> void:
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(layer)
	_drag = BlockDragController.new()
	add_child(_drag)
	_drag.setup(session, _board, _scroll, layer, _controls_box, sfx, _t("ui.drop_remove"))
	_drag.placed.connect(_on_block_placed)
	_board.tile_added.connect(_drag.watch)


func _build_top_bar(parent: Control) -> void:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	parent.add_child(bar)
	var ids: Array[String] = session.get_mission_ids()
	for index: int in ids.size():
		var holder := VBoxContainer.new()
		holder.add_theme_constant_override("separation", 0)
		var button := Button.new()
		button.text = str(index + 1)
		button.custom_minimum_size = Vector2(TARGET, 60)
		button.pressed.connect(_on_mission_button.bind(ids[index]))
		holder.add_child(button)
		var stars := HBoxContainer.new()
		stars.alignment = BoxContainer.ALIGNMENT_CENTER
		stars.add_theme_constant_override("separation", 1)
		for _s: int in 3:
			stars.add_child(StarIcon.new(14.0, false))
		holder.add_child(stars)
		bar.add_child(holder)
		_mission_buttons.append(button)
		_mission_stars.append(stars)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(spacer)
	_info_button = Button.new()
	_info_button.text = "i"
	_info_button.custom_minimum_size = Vector2(64, 60)
	_info_button.pressed.connect(_on_info_pressed)
	bar.add_child(_info_button)
	_sound_button = Button.new()
	_sound_button.custom_minimum_size = Vector2(150, 60)
	_sound_button.pressed.connect(_on_sound_pressed)
	bar.add_child(_sound_button)
	_gear_button = GearButton.new()
	_gear_button.custom_minimum_size = Vector2(68, 60)
	_gear_button.pressed.connect(_on_gear_pressed)
	bar.add_child(_gear_button)
	_update_sound_button()


func _build_view(parent: Control, header: Control) -> void:
	# Mission name and task sit ABOVE the picture, so they never hide part of the yard.
	var title_panel := PanelContainer.new()
	title_panel.add_theme_stylebox_override("panel", UiSkin.bench())
	header.add_child(title_panel)
	var title_box := HBoxContainer.new()
	title_box.add_theme_constant_override("separation", 14)
	title_panel.add_child(title_box)
	_title_label = Label.new()
	_grows(_title_label, 28)
	title_box.add_child(_title_label)
	_task_label = Label.new()
	_grows(_task_label, 21)
	_task_label.add_theme_color_override("font_color", GameTheme.INK_DIM)
	_task_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_task_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_task_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_box.add_child(_task_label)

	# The picture area: transparent (the 3D shows through) unless the flat fallback is on.
	var holder := Control.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(holder)
	_view_holder = holder
	_flat = FlatYardView.new()
	_flat.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flat.visible = false
	holder.add_child(_flat)
	holder.resized.connect(_update_region)
	_pip = PipCorner.new(PipModel.paint)
	_pip.tapped.connect(func() -> void: _say("tap"))
	_grows(_pip.line, 22)
	parent.add_child(_pip)
	_pip.add_tools(_t("ui.guess"), _t("ui.time_lab"))
	_pip.guess_button.pressed.connect(_on_guess_pressed)
	_pip.lab_button.pressed.connect(_on_lab_pressed)

	_diag_panel = PanelContainer.new()
	_diag_panel.visible = false
	_diag_panel.position = Vector2(8, 8)
	_diag_panel.add_theme_stylebox_override("panel", GameTheme.box(Color(0.05, 0.07, 0.1, 0.93), GameTheme.PANEL_EDGE))
	var diag_box := VBoxContainer.new()
	_diag_panel.add_child(diag_box)
	var switches := HBoxContainer.new()
	switches.add_theme_constant_override("separation", 8)
	diag_box.add_child(switches)
	_quality_button = _control_button("Quality: Auto", _on_quality_pressed, 190)
	switches.add_child(_quality_button)
	_motion_button = _control_button("Motion: Full", _on_motion_pressed, 190)
	switches.add_child(_motion_button)
	_diag_label = Label.new()
	_diag_label.add_theme_font_size_override("font_size", 17)
	diag_box.add_child(_diag_label)
	holder.add_child(_diag_panel)


func _build_side(side: PanelContainer) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	side.add_child(column)

	_palette_row = GridContainer.new()
	_palette_row.columns = 2
	_palette_row.add_theme_constant_override("h_separation", 8)
	_palette_row.add_theme_constant_override("v_separation", 10)
	column.add_child(_palette_row)

	var header := HBoxContainer.new()
	column.add_child(header)
	var program_label: Label = _small_label(_t("ui.program"))
	program_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(program_label)
	_count_label = _small_label("")
	header.add_child(_count_label)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	var scroll_box := VBoxContainer.new()
	scroll_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(scroll_box)
	_board = ProgramBoard.new()
	_board.configure(session.block_name, _t("ui.times"), _t("ui.add_inside"))
	_board.chip_pressed.connect(_on_chip_pressed)
	_board.repeat_changed.connect(_on_repeat_changed)
	scroll_box.add_child(_board)
	_empty_label = Label.new()
	_empty_label.text = _t("ui.empty_program")
	_empty_label.add_theme_color_override("font_color", GameTheme.INK_DIM)
	_empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scroll_box.add_child(_empty_label)
	scroll_box.move_child(_empty_label, 0)

	_feedback_panel = PanelContainer.new()
	_feedback_panel.visible = false
	column.add_child(_feedback_panel)
	var feedback_box := VBoxContainer.new()
	feedback_box.add_theme_constant_override("separation", 2)
	_feedback_panel.add_child(feedback_box)
	_what_label = _wrapped_label(26)
	_grows(_what_label, 26)
	feedback_box.add_child(_what_label)
	_which_label = _wrapped_label(21)
	_grows(_which_label, 21)
	feedback_box.add_child(_which_label)
	_try_label = _wrapped_label(21)
	_grows(_try_label, 21)
	_try_label.add_theme_color_override("font_color", GameTheme.WARN)
	feedback_box.add_child(_try_label)
	_hint_label = _wrapped_label(21)
	_grows(_hint_label, 21)
	_hint_label.add_theme_color_override("font_color", Color("8cf6ff"))
	_hint_label.visible = false
	column.add_child(_hint_label)

	_controls_box = VBoxContainer.new()
	_controls_box.add_theme_constant_override("separation", 10)
	column.add_child(_controls_box)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	_controls_box.add_child(top_row)
	_run_button = Button.new()
	_run_button.text = _t("ui.run")
	_run_button.custom_minimum_size = Vector2(0, 76)
	_run_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_run_button.add_theme_font_size_override("font_size", 32)
	GameTheme.apply_button_look(_run_button, GameTheme.GOOD, GameTheme.BLOCK_INK)
	_run_button.pressed.connect(_on_run_pressed)
	top_row.add_child(_run_button)
	_reset_button = _control_button(_t("ui.reset"), _on_reset_pressed, 130)
	top_row.add_child(_reset_button)
	_speed_button = _control_button(_t("ui.speed_1"), _on_speed_pressed, 150)
	top_row.add_child(_speed_button)

	var bottom_row := HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 8)
	_controls_box.add_child(bottom_row)
	_undo_button = _control_button(_t("ui.undo"), _on_undo_pressed, 0)
	_undo_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_row.add_child(_undo_button)
	_redo_button = _control_button(_t("ui.redo"), _on_redo_pressed, 0)
	_redo_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_row.add_child(_redo_button)
	_delete_button = _control_button(_t("ui.delete"), _on_delete_pressed, 0)
	_delete_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_row.add_child(_delete_button)
	_clear_button = _control_button(_t("ui.clear"), _on_clear_pressed, 0)
	_clear_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_row.add_child(_clear_button)
	_hint_button = _control_button(_t("ui.hint"), _on_hint_pressed, 0)
	_hint_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	GameTheme.apply_button_look(_hint_button, Color("2a6f9e"))
	bottom_row.add_child(_hint_button)
	bottom_row.add_theme_constant_override("separation", 6)
	for button: Button in [_undo_button, _redo_button, _delete_button, _clear_button, _hint_button]:
		button.add_theme_font_size_override("font_size", 21)


func _build_result_overlay() -> void:
	_overlay_layer = CenterContainer.new()
	_overlay_layer.visible = false
	_overlay_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view_holder.add_child(_overlay_layer)
	_result_panel = PanelContainer.new()
	_result_panel.add_theme_stylebox_override("panel", UiSkin.bench())
	_overlay_layer.add_child(_result_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.custom_minimum_size = Vector2(520, 0)
	_result_panel.add_child(box)
	_result_title = Label.new()
	_result_title.text = _t("ui.complete")
	_result_title.add_theme_font_size_override("font_size", 40)
	_result_title.add_theme_color_override("font_color", GameTheme.WARN)
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_result_title)
	_result_what = _wrapped_label(26)
	_result_what.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_result_what)
	_result_stars = HBoxContainer.new()
	_result_stars.alignment = BoxContainer.ALIGNMENT_CENTER
	_result_stars.add_theme_constant_override("separation", 10)
	for _s: int in 3:
		_result_stars.add_child(StarIcon.new(64.0, false))
	box.add_child(_result_stars)
	_result_lines = VBoxContainer.new()
	_result_lines.add_theme_constant_override("separation", 4)
	box.add_child(_result_lines)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	box.add_child(buttons)
	_again_button = _control_button(_t("ui.again"), _on_again_pressed, 200)
	buttons.add_child(_again_button)
	_next_button = _control_button(_t("ui.next"), _on_next_pressed, 240)
	GameTheme.apply_button_look(_next_button, GameTheme.GOOD, GameTheme.BLOCK_INK)
	buttons.add_child(_next_button)


func _small_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", GameTheme.INK_DIM)
	return label


func _wrapped_label(size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _control_button(text: String, handler: Callable, min_width: float) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(min_width, 60)
	button.add_theme_font_size_override("font_size", 24)
	button.pressed.connect(handler)
	return button


# --------------------------------------------------------------------- mission --

func _on_mission_button(mission_id: String) -> void:
	if session.is_running():
		return
	sfx.play("tap")
	session.open_mission(mission_id)


func _on_mission_opened(_mission_id: String) -> void:
	_forget_run()
	var group: int = (session.get_mission_number() - 1) / 5  # the bar shows five numbers at a time
	for index: int in session.get_mission_ids().size():
		get_mission_button(index).get_parent().visible = not in_app and index / 5 == group
	_said_first = session.get_editor().get_block_count() > 0
	brain.stirred()
	_drag.cancel()
	_board.set_program([] as Array[BlockNode], "", "")
	_board.set_active("")
	_scroll.scroll_vertical = 0
	var mission: MissionDefinition = session.get_mission()
	_yard.show_mission(mission.grid, mission.start_heading)
	_yard.bind_kernel(session.get_kernel())
	_flat.show_mission(mission.grid, mission.start_heading)
	_flat.bind_kernel(session.get_kernel())
	_update_region()
	feel.bind_kernel(session.get_kernel())
	feel.on_mission_opened(mission.grid.get_start(), mission.start_heading, mission.grid.get_goal())
	_pop_block_id = ""
	_star_clock = -1.0
	var editor: ProgramEditor = session.get_editor()
	editor.selection_changed.connect(_on_selection_changed)
	editor.history_changed.connect(_on_history_changed)
	_title_label.text = session.mission_text("name") if session.get_mission_number() == 0 \
			else "%d. %s" % [session.get_mission_number(), session.mission_text("name")]
	_task_label.text = session.mission_text("task")
	_clear_feedback()
	_clear_glow()
	_hide_result()
	_rebuild_palette()
	_refresh_program()
	_refresh_mission_stars()
	_set_editing_enabled(true)
	_say("hello")


func _refresh_mission_stars() -> void:
	var ids: Array[String] = session.get_mission_ids()
	for index: int in ids.size():
		var earned: int = session.get_best_stars(ids[index])
		var icons: Array[Node] = _mission_stars[index].get_children()
		for star: int in icons.size():
			(icons[star] as StarIcon).earned = star < earned
		var is_current: bool = ids[index] == session.get_mission().id
		var fill: Color = GameTheme.WARN if is_current else GameTheme.BUTTON
		GameTheme.apply_button_look(_mission_buttons[index], fill, GameTheme.BLOCK_INK if is_current else GameTheme.INK)


func _rebuild_palette() -> void:
	for child: Node in _palette_row.get_children():
		_palette_row.remove_child(child)
		child.queue_free()
	_palette_buttons.clear()
	for entry: PaletteEntry in session.get_editor().get_palette():
		var tile := BlockTile.new()
		tile.seed_value = hash(entry.type)
		tile.setup(entry.type, session.block_name(entry.type))
		tile.custom_minimum_size = Vector2(0, TARGET)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.pressed.connect(_on_palette_pressed.bind(entry.type))
		_palette_row.add_child(tile)
		_palette_buttons[entry.type] = tile
		_drag.watch(tile)


## Tells the 3D camera where on the screen the picture may appear.
func _update_region() -> void:
	if _yard == null or _view_holder == null or not is_inside_tree():  # a page being swapped out
		return
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var region: Rect2 = _view_holder.get_global_rect()
	if region.size.x < 8.0 or region.size.y < 8.0:
		return
	_yard.set_screen_region(screen, region)


func _update_region_later() -> void:
	_update_region.call_deferred()


# ----------------------------------------------------------------- the program --

## Pip says and feels something about what just happened.
func _say(event: String) -> void:
	var what: Dictionary = brain.say(event, session.get_mission_number())
	_pip.speak(_t(what["key"]), what["mood"])
	if not (what["sound"] as String).is_empty():
		sfx.play(what["sound"])


func get_result_text() -> String:
	return _result_what.text


func get_pip() -> PipCorner:
	return _pip


## Large words plus a feedback message leave little room: the palette then
## shrinks to one row of icons.
func _fit_palette() -> void:
	var tight: bool = session.get_setting("large_text") and _feedback_panel.visible
	_palette_row.columns = 4 if tight else 2
	for type: String in _palette_buttons:
		(_palette_buttons[type] as BlockTile).text = "" if tight else session.block_name(type)


# --------------------------------------------------------------------- time lab --

func get_time_lab() -> TimeLab:
	return _lab


func _on_guess_pressed() -> void:
	if session.is_running():
		return
	sfx.play("tap")
	_drag.cancel()
	_lab.view.paint = PipModel.paint
	_lab.open_guess(session.get_mission().grid, _guess)  # the kernel has no grid before a run


func _on_guessed(square: Vector2i) -> void:
	_guess = square
	_say("guess_set")


func _on_lab_pressed() -> void:
	if _replay == null or session.is_running():
		return
	sfx.play("tap")
	_drag.cancel()
	_lab.view.paint = PipModel.paint
	_lab.open_replay(_replay, _record_words, _guess)


## "3   Turn Left", numbered as on the program board.
func _record_words(record: ActionRecord) -> String:
	var tile: BlockTile = _board.get_tile(record.block_id)
	return tile.text if tile != null else ""


## Keeps the finished run for Time Lab and answers the child's guess.
func _keep_run() -> void:
	var kernel: SimKernel = session.get_kernel()
	_replay = Replay.new(kernel.get_grid(), kernel.get_records(), kernel.get_start_heading())
	_pip.lab_button.disabled = false
	if _guess != TopView.NONE:
		_say("guess_right" if _replay.end_square() == _guess else "guess_other")


## A changed program or mission makes the old recording and guess stale.
func _forget_run() -> void:
	_replay = null
	_guess = TopView.NONE
	_pip.lab_button.disabled = true
	_lab.close()


func _on_palette_pressed(block_type: String) -> void:
	if _drag.eats_tap():
		return
	if not session.is_running():
		_pop_block_id = "pending"  # the chip built by this edit will pop
	var result: EditResult = session.tap_add(block_type)
	_pop_block_id = ""
	sfx.play("place" if result.ok and result.changed else "nope")


func _on_program_edited() -> void:
	_clear_feedback()
	_clear_glow()
	_hide_result()
	_refresh_program()
	brain.stirred()
	_forget_run()
	if not _said_first and session.get_editor().get_block_count() == 1:
		_said_first = true
		_say("first_block")


func _on_selection_changed(_selected: String, _destination: String) -> void:
	_refresh_program()


func _on_history_changed(_can_undo: bool, _can_redo: bool) -> void:
	_update_buttons()


func _refresh_program() -> void:
	var editor: ProgramEditor = session.get_editor()
	var program: Program = editor.get_program()
	_board.set_program(program.blocks, editor.get_selected_id(), editor.get_destination_id())
	_chips.clear()
	_pops.clear()
	for id: String in _board.get_tile_ids():
		_chips[id] = _board.get_tile(id)
	if _pop_block_id == "pending" and _chips.has(editor.get_selected_id()):
		_pop(editor.get_selected_id())
	_empty_label.visible = program.blocks.is_empty()
	_update_buttons()


func _pop(block_id: String) -> void:
	if not _chips.has(block_id) or feel.reduced_motion:
		return
	var spring := Spring.new(20.0, 0.45, 1.12)
	spring.target = 1.0
	_pops[_chips[block_id]] = spring


func _on_block_placed(block_id: String) -> void:
	_pop(block_id)


func _on_chip_pressed(block_id: String, is_repeat: bool) -> void:
	if _drag.eats_tap():
		return
	sfx.play("tap")
	if is_repeat:
		var editor: ProgramEditor = session.get_editor()
		if editor.get_destination_id() == block_id:
			session.select_top_level()
		else:
			session.select_destination(block_id)
	session.select_block(block_id)


func _on_repeat_changed(block_id: String, delta: int) -> void:
	var result: EditResult = session.change_repeat_count(block_id, delta)
	sfx.play("tap" if result.ok else "nope")


func _on_undo_pressed() -> void:
	sfx.play("tap")
	session.undo()


func _on_redo_pressed() -> void:
	sfx.play("tap")
	session.redo()


func _on_delete_pressed() -> void:
	var result: EditResult = session.delete_selected()
	sfx.play("tap" if result.ok else "nope")


func _on_clear_pressed() -> void:
	sfx.play("tap")
	session.clear_program()


func _update_buttons() -> void:
	var editor: ProgramEditor = session.get_editor()
	var running: bool = session.is_running()
	_count_label.text = session.get_text().format("ui.blocks_used", {
		"used": editor.get_block_count(), "limit": editor.get_block_limit()})
	_undo_button.disabled = running or not editor.can_undo()
	_redo_button.disabled = running or not editor.can_redo()
	_delete_button.disabled = running or editor.get_selected_id().is_empty()
	_clear_button.disabled = running or editor.is_empty()
	for entry: PaletteEntry in editor.get_palette():
		if _palette_buttons.has(entry.type):
			var button: Button = _palette_buttons[entry.type]
			# Only a running program locks a block. When a block cannot be added (the
			# program is full) it is dimmed but still tappable, so a tap explains why.
			button.disabled = running
			(button as BlockTile).set_dim(not entry.enabled)


func _set_editing_enabled(enabled: bool) -> void:
	_run_button.disabled = not enabled
	_run_button.text = _t("ui.run") if enabled else _t("ui.running")
	_reset_button.disabled = not enabled
	_update_buttons()


# ------------------------------------------------------------------------- run --

func _on_run_pressed() -> void:
	sfx.play("tap")
	_clear_glow()
	session.run()


func _on_run_started() -> void:
	_stars_before = Progress.total_stars(session)
	_was_new = session.get_best_mask(session.get_mission().id) == 0
	brain.stirred()
	_say("run")
	_drag.cancel()
	_clear_feedback()
	_hide_result()
	feel.on_run_started()
	music.duck(true)
	_set_editing_enabled(false)


func _on_reset_pressed() -> void:
	sfx.play("tap")
	session.reset_run()


func _on_run_reset() -> void:
	feel.on_reset()
	music.duck(false)
	_clear_feedback()
	_hide_result()
	sfx.stop_motor()


func _on_speed_pressed() -> void:
	sfx.play("tap")
	var fast: bool = session.get_speed() == SimDriver.SPEED_1X
	session.set_speed(SimDriver.SPEED_2X if fast else SimDriver.SPEED_1X)
	_speed_button.text = _t("ui.speed_2") if fast else _t("ui.speed_1")


func _on_run_finished(report: RunReport) -> void:
	_react_to_run(report)
	_keep_run()


func _react_to_run(report: RunReport) -> void:
	sfx.stop_motor()
	music.duck(false)
	_set_editing_enabled(true)
	_refresh_mission_stars()
	if report.is_success():
		sfx.play("success")
		feel.on_success()
		if not feel.reduced_motion:
			_confetti.burst(_view_holder.get_global_rect())
		_say("done" if _was_new else "proud")
		_show_result(report)
		return
	var kind: int = report.message.kind
	if kind == FeedbackMessage.Kind.BUMP_WALL or kind == FeedbackMessage.Kind.BUMP_EDGE \
			or kind == FeedbackMessage.Kind.BUMP_AFTER_GOAL:
		sfx.play("bump")
		feel.on_bump()
		_say("bump")
	else:
		sfx.play("nope")
		_say("short")
	_show_feedback(report.lines.what, report.lines.which, report.lines.try_this, GameTheme.WARN)
	if not report.highlight_block_id.is_empty():
		_glow_block_id = report.highlight_block_id
		_show_glow_in = 3  # after the feedback panel has taken its room


func _show_result(report: RunReport) -> void:
	_result_what.text = report.lines.what
	var icons: Array[Node] = _result_stars.get_children()
	for star: int in icons.size():
		(icons[star] as StarIcon).earned = star < report.stars()
	for child: Node in _result_lines.get_children():
		_result_lines.remove_child(child)
		child.queue_free()
	for line: Dictionary in report.star_lines:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.add_child(StarIcon.new(26.0, line["earned"]))
		var text := Label.new()
		text.text = line["text"]
		text.add_theme_font_size_override("font_size", 23)
		if not line["earned"]:
			text.add_theme_color_override("font_color", GameTheme.INK_DIM)
		row.add_child(text)
		_result_lines.add_child(row)
	if not report.lines.try_this.is_empty():
		var invite := _wrapped_label(21)
		invite.text = report.lines.try_this
		invite.add_theme_color_override("font_color", GameTheme.WARN)
		_result_lines.add_child(invite)
	if in_app:
		var learned := _wrapped_label(21)
		learned.text = _t("mission.%s.reflection" % session.get_mission().id)
		_result_lines.add_child(learned)
		if Progress.new_paint_between(_stars_before, Progress.total_stars(session)):
			var prize := _wrapped_label(24)
			prize.text = _t("ui.new_paint")
			prize.add_theme_color_override("font_color", GameTheme.WARN)
			_result_lines.add_child(prize)
	_next_button.visible = session.has_next_mission()
	if in_app:
		if _was_new:
			_result_what.text = _t("pip.done_%d" % session.get_mission_number())
		var last: bool = not session.has_next_mission()
		_next_button.visible = yard_mission == null  # a free yard has no next mission
		_next_button.text = _t("ui.celebrate" if last else "ui.next")
	_pip.visible = false  # the result panel needs the room, and speaks for Pip
	_overlay_layer.visible = true
	_star_clock = 0.0
	_star_target = report.stars()
	_stars_sounded = 0
	for star: int in icons.size():
		(icons[star] as StarIcon).scale = Vector2.ZERO if star < _star_target else Vector2.ONE


func _hide_result() -> void:
	if _pip != null:
		_pip.visible = true
	_star_clock = -1.0
	if _confetti != null:
		_confetti.stop()
	if _overlay_layer != null:
		_overlay_layer.visible = false


func _on_again_pressed() -> void:
	sfx.play("tap")
	_hide_result()
	session.reset_run()


func _on_next_pressed() -> void:
	sfx.play("tap")
	if in_app:
		leave_requested.emit("next")
		return
	session.open_next_mission()


# ----------------------------------------------------------- feedback and hints --

func _show_feedback(what: String, which: String, try_this: String, tint: Color) -> void:
	_what_label.text = what
	_which_label.text = which
	_which_label.visible = not which.is_empty()
	_try_label.text = try_this
	_try_label.visible = not try_this.is_empty()
	_feedback_panel.add_theme_stylebox_override("panel", GameTheme.box(GameTheme.PANEL, tint, 3))
	_feedback_panel.visible = true
	_fit_palette()


func _clear_feedback() -> void:
	_feedback_panel.visible = false
	_hint_label.visible = false
	_hint_label.text = ""
	_fit_palette()


func _on_edit_refused(text: String) -> void:
	if not text.is_empty():
		_show_feedback(text, "", "", GameTheme.BAD)


func _on_hint_pressed() -> void:
	if session.is_running():
		return
	sfx.play("hint")
	session.request_hint()


func _on_hint_given(hint: Hint, text: String) -> void:
	_hint_label.text = text
	_hint_label.visible = not text.is_empty()
	_clear_glow()
	brain.stirred()
	_say("hint")
	match hint.action.type:
		HintAction.Type.PALETTE_BLOCK:
			_glow_palette_type = hint.action.block_type
		HintAction.Type.PROGRAM_BLOCK:
			_glow_block_id = hint.action.block_id
			_show_glow_in = 3
		HintAction.Type.RUN_BUTTON:
			_glow_run = true


func _clear_glow() -> void:
	_glow_block_id = ""
	_glow_palette_type = ""
	_glow_run = false
	for control: Control in _glowing:
		if is_instance_valid(control):
			control.modulate = Color.WHITE
	_glowing.clear()


# ----------------------------------------------------------------------- sound --

func _on_sound_pressed() -> void:
	_on_setting_toggled("sound")


# -------------------------------------------------------------------- settings --

func _setting_values() -> Dictionary:
	return {"sound": not sfx.muted, "reduced_motion": feel.reduced_motion,
			"large_text": session.get_setting("large_text")}


func _on_gear_pressed() -> void:
	sfx.play("tap")
	_drag.cancel()
	_settings.open(_setting_values())


func _on_setting_toggled(key: String) -> void:
	var values: Dictionary = _setting_values()
	session.set_setting(key, not values[key])
	_apply_settings()
	sfx.play("tap")


## Makes the game match what is remembered.
func _apply_settings() -> void:
	sfx.muted = not session.get_setting("sound")
	music.set_muted(sfx.muted)
	_update_sound_button()
	var calm: bool = session.get_setting("reduced_motion")
	feel.reduced_motion = calm
	_board.reduced_motion = calm
	_pip.portrait.reduced_motion = calm
	_drag.reduced_motion = calm
	_motion_button.text = "Motion: Reduced" if calm else "Motion: Full"
	_speed_button.text = _t("ui.speed_2") if session.get_setting("fast") else _t("ui.speed_1")
	_apply_text_size()
	_settings.refresh(_setting_values())


func _grows(control: Control, normal_size: int) -> void:
	_sized.append([control, normal_size])
	control.add_theme_font_size_override("font_size", normal_size)


func _text_factor() -> float:
	return LARGE_TEXT if session.get_setting("large_text") else 1.0


func _apply_text_size() -> void:
	for entry: Array in _sized:
		(entry[0] as Control).add_theme_font_size_override("font_size", roundi(entry[1] * _text_factor()))
	_board.set_text_scale(_text_factor())
	if _feedback_panel != null and not _palette_buttons.is_empty():
		_fit_palette()


func _on_reset_progress() -> void:
	_drag.cancel()
	session.reset_progress()
	_refresh_mission_stars()


func _update_sound_button() -> void:
	_sound_button.text = _t("ui.sound_off") if sfx.muted else _t("ui.sound_on")


# --------------------------------------------------------------------- per frame --

func _process(delta: float) -> void:
	if session == null or session.get_mission() == null:
		return
	_time += delta
	feel.step(delta)
	_animate_pops(delta)
	_animate_stars(delta)
	if _tier_probe_in > 0:
		_tier_probe_in -= 1
		if _tier_probe_in == 0:
			_run_tier_probe()
	_probe_frames += 1
	if probe_enabled and render_mode == "3d" and not _probe_healthy and not _probe_busy \
			and (_probe_frames == 30 or _probe_frames == 70 or _probe_frames == 130):
		_run_probe()
	var pulse: float = 0.5 + 0.5 * sin(_time * 7.0)
	var targets: Array[Control] = []
	if not _glow_block_id.is_empty() and _chips.has(_glow_block_id):
		targets.append(_chips[_glow_block_id])
	if not _glow_palette_type.is_empty() and _palette_buttons.has(_glow_palette_type):
		targets.append(_palette_buttons[_glow_palette_type])
	if _glow_run:
		targets.append(_run_button)
	if session.should_pulse() and not session.is_running():
		targets.append(_hint_button)
	for control: Control in _glowing:
		if is_instance_valid(control) and not targets.has(control):
			control.modulate = Color.WHITE
	for control: Control in targets:
		control.modulate = Color(1.0 + 0.55 * pulse, 1.0 + 0.45 * pulse, 1.0 + 0.2 * pulse)
	_glowing = targets

	_update_cursor()
	if brain.advance(delta) and not session.is_running() and not _overlay_layer.visible and not _settings.visible:
		_say("idle")
	if _show_glow_in > 0:
		_show_glow_in -= 1
		if _show_glow_in == 0 and _chips.has(_glow_block_id):
			_scroll.ensure_control_visible(_chips[_glow_block_id])
	var kernel: SimKernel = session.get_kernel()
	if kernel != null and kernel.get_grid() != null and session.is_running():
		var wheels: Vector2 = kernel.get_wheel_speeds()
		sfx.set_motor(maxf(absf(wheels.x), absf(wheels.y)))
	elif sfx != null and sfx.is_motor_on():
		sfx.stop_motor()


# ------------------------------------------------------------- execution cursor --

## Shows which block is running. It only reads the interpreter.
func _update_cursor() -> void:
	var block_id: String = ""
	var repeat_id: String = ""
	var pass_text: String = ""
	if session.is_running():
		var interpreter: ProgramInterpreter = session.get_driver().get_runner().get_interpreter()
		block_id = interpreter.get_current_block_id()
		if block_id.is_empty():  # one tick between two commands: hold, so it never flickers
			block_id = _board.get_active_id()
		repeat_id = interpreter.get_active_repeat_id()
		if not repeat_id.is_empty():
			pass_text = session.get_text().format("ui.pass_of", {
				"pass": interpreter.get_active_repeat_iteration(), "total": interpreter.get_active_repeat_total()})
	if _board.set_active(block_id, repeat_id, pass_text) and _chips.has(block_id):
		_scroll.ensure_control_visible(_chips[block_id])


# ------------------------------------------------------------------- safe area --

## Keeps the interface clear of camera cut-outs and rounded corners.
func _apply_safe_margins() -> void:
	var margin: int = MARGIN
	var left: int = margin
	var right: int = margin
	var top: int = margin
	var bottom: int = margin
	var window: Vector2i = DisplayServer.window_get_size()
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var screen: Vector2i = DisplayServer.screen_get_size()
	if window.x > 0 and screen.x > 0 and safe.size.x > 0 and safe.size.x < screen.x + 1:
		var scale_x: float = get_viewport_rect().size.x / float(window.x)
		var scale_y: float = get_viewport_rect().size.y / float(window.y)
		left = maxi(margin, int(safe.position.x * scale_x))
		right = maxi(margin, int((screen.x - safe.end.x) * scale_x))
		top = maxi(margin, int(safe.position.y * scale_y))
		bottom = maxi(margin, int((screen.y - safe.end.y) * scale_y))
	_margin_box.add_theme_constant_override("margin_left", left)
	_margin_box.add_theme_constant_override("margin_right", right)
	_margin_box.add_theme_constant_override("margin_top", top)
	_margin_box.add_theme_constant_override("margin_bottom", bottom)


# ---------------------------------------------------------------- for tests --

func get_yard_view() -> YardView:
	return _yard


func get_run_button() -> Button:
	return _run_button


func get_reset_button() -> Button:
	return _reset_button


func get_hint_button() -> Button:
	return _hint_button


func get_undo_button() -> Button:
	return _undo_button


func get_delete_button() -> Button:
	return _delete_button


func get_clear_button() -> Button:
	return _clear_button


func get_speed_button() -> Button:
	return _speed_button


func get_sound_button() -> Button:
	return _sound_button


func get_next_button() -> Button:
	return _next_button


func get_again_button() -> Button:
	return _again_button


func get_mission_button(index: int) -> Button:
	return _mission_buttons[index]


func get_palette_button(block_type: String) -> Button:
	return _palette_buttons.get(block_type, null)


func get_palette_types() -> Array[String]:
	var types: Array[String] = []
	for key: Variant in _palette_buttons.keys():
		types.append(String(key))
	return types


func get_chip(block_id: String) -> Button:
	return _chips.get(block_id, null)


func get_chip_count() -> int:
	return _chips.size()


func get_title_text() -> String:
	return _title_label.text


func get_feedback_lines() -> PackedStringArray:
	if not _feedback_panel.visible:
		return PackedStringArray()
	var lines := PackedStringArray([_what_label.text])
	if _which_label.visible:
		lines.append(_which_label.text)
	if _try_label.visible:
		lines.append(_try_label.text)
	return lines


func get_hint_text() -> String:
	return _hint_label.text if _hint_label.visible else ""


func is_result_visible() -> bool:
	return _overlay_layer.visible


func get_result_stars_earned() -> int:
	var earned: int = 0
	for icon: Node in _result_stars.get_children():
		if (icon as StarIcon).earned:
			earned += 1
	return earned


func get_mission_stars_earned(index: int) -> int:
	var earned: int = 0
	for icon: Node in _mission_stars[index].get_children():
		if (icon as StarIcon).earned:
			earned += 1
	return earned


func get_glow_block_id() -> String:
	return _glow_block_id


func get_glow_palette_type() -> String:
	return _glow_palette_type


func is_run_glowing() -> bool:
	return _glow_run


# ----------------------------------------------- the picture self-check and info --

## Looks at what is really on screen. If the 3D picture area shows nothing but the
## plain background twice in a row, switches to the flat fallback.
func _run_probe() -> void:
	_probe_busy = true
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var fraction: float = RenderProbe.visible_fraction(image, _view_holder.get_global_rect(),
			get_viewport().get_visible_rect().size, Look.BACKDROP)
	_probe_busy = false
	apply_probe_result(fraction)


## Acts on one picture check: `fraction` is how much of the picture area showed
## scene (see RenderProbe), or a negative number when the screen could not be read.
## A healthy picture stops the checks; a blank picture twice switches to the flat view.
func apply_probe_result(fraction: float) -> void:
	_probe_log.append("Picture check %d: %s" % [_probe_log.size() + 1,
			"could not read the screen" if fraction < 0.0 else "%d%% of the picture area shows scene" % int(fraction * 100.0)])
	if fraction < 0.0 or _probe_healthy:
		return
	if RenderProbe.is_healthy(fraction):
		_probe_healthy = true
		return
	_probe_blank += 1
	if _probe_blank >= 2:
		use_flat_view("the 3D picture was blank (%d checks)" % _probe_blank)


## Shows the flat 2D picture instead of the 3D one.
func use_flat_view(reason: String) -> void:
	render_mode = "flat"
	_flat_reason = reason
	_yard.visible = false
	_flat.visible = true
	var mission: MissionDefinition = session.get_mission()
	if mission != null:
		_flat.show_mission(mission.grid, mission.start_heading)
		_flat.bind_kernel(session.get_kernel())


## Back to the 3D picture (used by tests and the info panel).
func use_3d_view() -> void:
	render_mode = "3d"
	_flat_reason = ""
	_yard.visible = true
	_flat.visible = false
	_update_region()


func _on_info_pressed() -> void:
	sfx.play("tap")
	_diag_panel.visible = not _diag_panel.visible
	if _diag_panel.visible:
		_diag_label.text = "\n".join(get_info_lines())


func get_info_lines() -> PackedStringArray:
	var extra := PackedStringArray()
	extra.append("Quality: %s%s, frame time average %.1f ms, 95th percentile %.1f ms" % [feel.quality.tier_name(),
			"" if feel.quality.forced_tier < 0 else " (chosen by hand)", feel.quality.average(), feel.quality.percentile(95.0)])
	extra.append("Effects: %d particles alive of %d" % [feel.particles.count, feel.particles.get_active_limit()])
	extra.append("Music: %s" % ("playing" if music.is_playing() else ("building" if music_enabled and not music.is_ready() else "off")))
	extra.append("Save: %s%s" % [["new", "loaded", "recovered from a spare copy", "damaged, started fresh",
			"from a newer version (not changed)"][session.get_load_status()],
			", last write failed" if session.has_save_failed() else ""])
	extra.append("Picture: %s%s" % [render_mode, "" if _flat_reason.is_empty() else " (%s)" % _flat_reason])
	extra.append_array(_probe_log)
	var camera: Camera3D = _yard.get_camera()
	extra.append("Camera: at %s, size %.2f, offset %s" % [str(camera.position.snapped(Vector3(0.01, 0.01, 0.01))), camera.size, str(camera.frustum_offset.snapped(Vector2(0.001, 0.001)))])
	extra.append("Picture area: %s of %s" % [str(_view_holder.get_global_rect()), str(get_viewport().get_visible_rect().size)])
	extra.append("3D nodes: %d meshes" % _yard.find_children("*", "MeshInstance3D", true, false).size())
	return DeviceInfo.lines(extra)


func get_render_mode() -> String:
	return render_mode


func get_flat_view() -> FlatYardView:
	return _flat


func get_info_button() -> Button:
	return _info_button


func is_info_visible() -> bool:
	return _diag_panel.visible


func get_probe_log() -> PackedStringArray:
	return _probe_log


# ------------------------------------------------------------------- game feel ----

func _on_bolt_collected(_tile: Vector2i) -> void:
	sfx.play("bolt")


func _animate_pops(delta: float) -> void:
	for control: Variant in _pops.keys():
		if not is_instance_valid(control):
			_pops.erase(control)
			continue
		var button: Control = control
		var spring: Spring = _pops[control]
		spring.step(delta)
		button.pivot_offset = button.size * 0.5
		button.scale = Vector2.ONE * spring.value
		if spring.is_settled(0.002, 0.02):
			button.scale = Vector2.ONE
			_pops.erase(control)


## The big stars pop in one after another, each with a higher note (0, 2 and 4 semitones up).
func _animate_stars(delta: float) -> void:
	if _star_clock < 0.0:
		return
	_star_clock += delta
	var icons: Array[Node] = _result_stars.get_children()
	for star: int in mini(_star_target, icons.size()):
		var icon: StarIcon = icons[star]
		var t: float = (_star_clock - 0.3 - 0.3 * star) / 0.35
		icon.pivot_offset = icon.size * 0.5
		icon.scale = Vector2.ZERO if t < 0.0 else Vector2.ONE * Ease.back_out(t)
		if t >= 0.0 and _stars_sounded == star:
			sfx.play("star", star * 2.0)
			_stars_sounded += 1
	if _star_clock > 0.3 + 0.3 * maxi(_star_target, 1) + 0.4:
		_star_clock = -1.0


func _on_quality_pressed() -> void:
	sfx.play("tap")
	var order: Array[int] = [-1, QualityMonitor.Tier.LOW, QualityMonitor.Tier.MID, QualityMonitor.Tier.HIGH]
	var next: int = order[(order.find(feel.quality.forced_tier) + 1) % order.size()]
	feel.quality.forced_tier = next
	feel.quality.max_tier = QualityMonitor.Tier.HIGH if next == QualityMonitor.Tier.HIGH else QualityMonitor.Tier.MID
	if next < 0 and feel.quality.tier > QualityMonitor.Tier.MID:
		feel.quality.tier = QualityMonitor.Tier.MID
		_on_tier_changed(feel.quality.tier)
	_quality_button.text = "Quality: %s" % ("Auto" if next < 0 else QualityMonitor.TIER_NAMES[next].capitalize())


func _on_motion_pressed() -> void:
	_on_setting_toggled("reduced_motion")


func _on_tier_changed(tier: int) -> void:
	feel.particles.budget_scale = feel.quality.particle_scale()
	_yard.set_shadows(feel.quality.shadows_enabled())
	# Shadows are the one feature not yet proven on the phone: look at the picture again afterwards.
	_tier_probe_in = 40 if tier == QualityMonitor.Tier.HIGH and probe_enabled else -1


## After switching shadows on, make sure the picture did not go blank; step back if it did.
func _run_tier_probe() -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var fraction: float = RenderProbe.visible_fraction(image, _view_holder.get_global_rect(),
			get_viewport().get_visible_rect().size, Look.BACKDROP)
	apply_tier_probe_result(fraction)


func apply_tier_probe_result(fraction: float) -> void:
	_probe_log.append("Shadow check: %d%% of the picture area shows scene" % int(maxf(fraction, 0.0) * 100.0))
	if fraction >= 0.0 and not RenderProbe.is_healthy(fraction):
		feel.quality.forced_tier = QualityMonitor.Tier.MID
		feel.quality.tier = QualityMonitor.Tier.MID
		_probe_log.append("Shadows blanked the picture, so they are off again.")
		_quality_button.text = "Quality: Mid"
		_on_tier_changed(QualityMonitor.Tier.MID)


func get_quality_button() -> Button:
	return _quality_button


func get_motion_button() -> Button:
	return _motion_button


func get_star_scale(index: int) -> float:
	return (_result_stars.get_child(index) as Control).scale.x


func get_pop_count() -> int:
	return _pops.size()


func get_redo_button() -> Button:
	return _redo_button


func get_gear_button() -> Button:
	return _gear_button


func get_settings_panel() -> SettingsPanel:
	return _settings


func get_board() -> ProgramBoard:
	return _board


func get_drag() -> BlockDragController:
	return _drag


func get_program_scroll() -> ScrollContainer:
	return _scroll


func get_confetti() -> ScreenConfetti:
	return _confetti


func _exit_tree() -> void:
	if sfx != null:
		sfx.stop_motor()
	if _drag != null:
		_drag.cancel()


## Any touch counts as "still here", so Pip does not nudge a busy child.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		brain.stirred()
