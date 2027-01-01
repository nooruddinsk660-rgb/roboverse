class_name Page
extends Control
## One screen of the app: helpers for words and buttons, and a registry of
## buttons by name (also how tests press them).

signal go(where: String, arg: int)

var session: GameSession = null
var sfx: SfxPlayer = null
var buttons: Dictionary = {}


func setup(game: GameSession, sounds: SfxPlayer) -> void:
	session = game
	sfx = sounds
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Look.BACKDROP
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	build()


## Overridden by each page.
func build() -> void:
	pass


## Closes something inside the page. False means "leave the page".
func step_back() -> bool:
	return false


func _t(key: String, values: Dictionary = {}) -> String:
	return session.get_text().format(key, values) if not values.is_empty() else session.get_text().text(key)


func _calm() -> bool:
	return session.get_setting("reduced_motion")


func _size(normal: int) -> int:
	return roundi(normal * (1.2 if session.get_setting("large_text") else 1.0))


func _column(gap: int = 12) -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	margin.add_child(box)
	return box


func _words(parent: Control, words: String, font_size: int, colour: Color = GameTheme.INK) -> Label:
	var label := Label.new()
	label.text = words
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", _size(font_size))
	label.add_theme_color_override("font_color", colour)
	parent.add_child(label)
	return label


func _button(parent: Control, id: String, words: String, action: Callable, fill: Color = GameTheme.BUTTON,
		height: float = 72.0) -> Button:
	var button := Button.new()
	button.text = words
	button.custom_minimum_size = Vector2(180, height)
	button.add_theme_font_size_override("font_size", 28)
	if fill != GameTheme.BUTTON:
		GameTheme.apply_button_look(button, fill, GameTheme.BLOCK_INK)
		for key: String in ["font_color", "font_hover_color", "font_pressed_color"]:
			button.add_theme_color_override(key, GameTheme.BLOCK_INK)
	button.pressed.connect(func() -> void:
		sfx.play("tap")
		action.call())
	parent.add_child(button)
	buttons[id] = button
	return button


## Title bar with a Back button.
func _header(box: VBoxContainer, title: String) -> void:
	var bar := HBoxContainer.new()
	box.add_child(bar)
	_button(bar, "back", _t("ui.back"), func() -> void: go.emit("back", 0), GameTheme.BUTTON, 62)
	var label: Label = _words(bar, title, 36, GameTheme.WARN)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var balance := Control.new()
	balance.custom_minimum_size = Vector2(180, 0)
	bar.add_child(balance)


func _panel(parent: Control) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiSkin.bench())
	parent.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	return box
