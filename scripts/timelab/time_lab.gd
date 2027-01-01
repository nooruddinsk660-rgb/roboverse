class_name TimeLab
extends Control
## Time Lab: scrub through the last run like a recording (Black Box), see where
## Pip has been (Ghost Trail) and what each wheel did (Motor Mirror). Also the
## board for a guess before a run (Prediction).

signal guessed(square: Vector2i)

const PLAY_SPEED: float = 1.6  # steps a second

var view: TopView = null
var scrub: HSlider = null
var buttons: Dictionary = {}
var step_label: Label = null
var note_label: Label = null
var wheel_bars: Array[WheelGauge] = []
var playing: bool = false
var _text: Translations = null
var _side: VBoxContainer = null
var _label_for: Callable
var _title: Label = null


func _init(text: Translations) -> void:
	_text = text
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.04, 0.07, 0.86)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for edge: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 24)
	add_child(margin)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiSkin.bench())
	margin.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	panel.add_child(row)
	view = TopView.new()
	view.square_picked.connect(func(square: Vector2i) -> void:
		view.guess = square
		close()
		guessed.emit(square))
	row.add_child(view)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(430, 0)
	column.add_theme_constant_override("separation", 10)
	row.add_child(column)
	_title = _label(column, 34, GameTheme.WARN)
	_side = VBoxContainer.new()
	_side.add_theme_constant_override("separation", 10)
	column.add_child(_side)
	step_label = _label(_side, 26, GameTheme.INK)
	note_label = _label(_side, 22, GameTheme.WARN)
	note_label.custom_minimum_size.y = 34
	var wheels := HBoxContainer.new()
	wheels.add_theme_constant_override("separation", 14)
	_side.add_child(wheels)
	for key: String in ["ui.left_wheel", "ui.right_wheel"]:
		var holder := VBoxContainer.new()
		holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wheels.add_child(holder)
		_label(holder, 20, GameTheme.INK_DIM).text = _text.text(key)
		var bar := WheelGauge.new(_text.text("ui.wheel_back"), _text.text("ui.wheel_still"),
				_text.text("ui.wheel_forward"))
		holder.add_child(bar)
		wheel_bars.append(bar)
	scrub = HSlider.new()
	scrub.step = 0.01
	scrub.custom_minimum_size = Vector2(0, 64)
	scrub.value_changed.connect(func(value: float) -> void: _show(value))
	scrub.drag_started.connect(func() -> void: playing = false)
	_big_handle(scrub)
	_side.add_child(scrub)
	var transport := HBoxContainer.new()
	transport.add_theme_constant_override("separation", 8)
	_side.add_child(transport)
	_button(transport, "back_step", "<", func() -> void: step(-1))
	_button(transport, "play", _text.text("ui.play"), toggle_play)
	_button(transport, "next_step", ">", func() -> void: step(1))
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(space)
	_button(column, "close", _text.text("ui.close"), close)


## A handle big enough for a finger.
func _big_handle(slider: HSlider) -> void:
	var knob := Image.create_empty(48, 48, false, Image.FORMAT_RGBA8)
	for y: int in 48:
		for x: int in 48:
			var far: float = Vector2(x - 23.5, y - 23.5).length()
			if far <= 23.0:
				knob.set_pixel(x, y, Color("ffd23f") if far < 18.0 else Color("6b4f10"))
	var picture: ImageTexture = ImageTexture.create_from_image(knob)
	for name: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		slider.add_theme_icon_override(name, picture)
	for name: String in ["slider", "grabber_area", "grabber_area_highlight"]:
		var bar: StyleBoxFlat = GameTheme.box(Color("1b2230") if name == "slider" else Color("45d6c8"),
				GameTheme.PANEL_EDGE, 0, 6)
		bar.content_margin_top = 8.0
		bar.content_margin_bottom = 8.0
		slider.add_theme_stylebox_override(name, bar)


func _label(parent: Control, font_size: int, colour: Color) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)
	parent.add_child(label)
	return label


func _button(parent: Control, id: String, words: String, action: Callable) -> void:
	var button := Button.new()
	button.text = words
	button.custom_minimum_size = Vector2(80, 64)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	parent.add_child(button)
	buttons[id] = button


## Replays a run. Opens on the step that bumped, if one did: that is the clue.
## `label_for` turns a record into words, e.g. "3   Turn Left".
func open_replay(replay: Replay, label_for: Callable, guess: Vector2i = TopView.NONE) -> void:
	_label_for = label_for
	view.picking = false
	view.guess = guess
	view.show_world(replay.grid, replay)
	_side.visible = true
	_title.text = _text.text("ui.time_lab")
	playing = false
	scrub.max_value = replay.step_count()
	var start: float = float(replay.bump_step() + 1)
	scrub.set_value_no_signal(start)
	_show(start)
	visible = true


func open_guess(world: WorldGrid, guess: Vector2i) -> void:
	view.guess = guess
	view.picking = true
	view.show_world(world, null)
	_side.visible = false
	_title.text = _text.text("ui.guess_prompt")
	playing = false
	visible = true


func close() -> void:
	playing = false
	visible = false


func step(direction: int) -> void:
	playing = false
	var target: float = floorf(scrub.value + 0.001) + direction if direction > 0 else ceilf(scrub.value - 0.001) + direction
	scrub.value = clampf(target, 0.0, scrub.max_value)


func toggle_play() -> void:
	playing = not playing
	if playing and scrub.value >= scrub.max_value:
		scrub.value = 0.0


func _process(delta: float) -> void:
	if not visible or view.picking:
		return
	if playing:
		scrub.value = minf(scrub.value + delta * PLAY_SPEED, scrub.max_value)
		if scrub.value >= scrub.max_value:
			playing = false
	buttons["play"].text = _text.text("ui.pause" if playing else "ui.play")


func _show(time: float) -> void:
	var replay: Replay = view.replay
	view.time = time
	view.queue_redraw()
	var index: int = replay.index_at(time)
	var number: String = _text.format("ui.step_of", {"used": index + 1, "total": replay.step_count()})
	step_label.text = _text.text("ui.step_start") if index < 0 \
			else "%s\n%s" % [number, _label_for.call(replay.records[index])]
	var pose: Dictionary = replay.pose_at(time)
	note_label.text = _text.text("ui.hit_wall") if pose["bumped"] else ""
	var wheels: Vector2 = pose["wheels"]
	for i: int in 2:
		wheel_bars[i].value = signf(wheels[i])
