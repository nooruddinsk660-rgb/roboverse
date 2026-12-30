class_name SettingsPanel
extends Control
## Sound, motion, text size, and "start over" behind a grown-up question.
## It changes nothing itself: it asks the screen through signals.

signal toggled(key: String)
signal reset_confirmed()

## Fixed questions in a fixed order (the game never uses randomness).
const QUESTIONS: Array = [[7, 8], [6, 9], [12, 4], [8, 6], [13, 3]]

var _text: Translations = null
var _main: VBoxContainer = null
var _gate: VBoxContainer = null
var _confirm: VBoxContainer = null
var _question: Label = null
var _answer: Label = null
var _typed: String = ""
var _asked: int = -1
var buttons: Dictionary = {}  # name -> Button


func _init(text: Translations) -> void:
	_text = text
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.04, 0.07, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiSkin.bench())
	centre.add_child(panel)
	var pages := VBoxContainer.new()
	pages.custom_minimum_size = Vector2(460, 0)
	panel.add_child(pages)

	_main = _page(pages)
	_main.add_child(_label(_text.text("ui.settings"), 34))
	for key: String in ["sound", "reduced_motion", "large_text"]:
		_button(_main, key, "", func() -> void: toggled.emit(key))
	_button(_main, "start_over", _text.text("ui.start_over"), _open_gate)
	_button(_main, "close", _text.text("ui.close"), close)

	_gate = _page(pages)
	_gate.add_child(_label(_text.text("ui.grownups"), 28))
	_question = _label("", 26)
	_gate.add_child(_question)
	_answer = _label("", 34)
	_gate.add_child(_answer)
	var pad := GridContainer.new()
	pad.columns = 3
	pad.add_theme_constant_override("h_separation", 8)
	pad.add_theme_constant_override("v_separation", 8)
	_gate.add_child(pad)
	for digit: int in [1, 2, 3, 4, 5, 6, 7, 8, 9]:
		_button(pad, "digit%d" % digit, str(digit), _type.bind(str(digit)))
	_button(pad, "erase_digit", "<", _erase)
	_button(pad, "digit0", "0", _type.bind("0"))
	_button(pad, "ok", "OK", _check)
	_button(_gate, "back", _text.text("ui.close"), close)

	_confirm = _page(pages)
	_confirm.add_child(_label(_text.text("ui.erase_question"), 26))
	_button(_confirm, "keep", _text.text("ui.keep"), close)
	_button(_confirm, "erase", _text.text("ui.erase"), func() -> void:
		close()
		reset_confirmed.emit())
	GameTheme.apply_button_look(buttons["erase"], GameTheme.BAD, GameTheme.BLOCK_INK)


func _page(parent: Control) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	parent.add_child(page)
	return page


func _label(words: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = words
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	return label


func _button(parent: Control, id: String, words: String, handler: Callable) -> Button:
	var button := Button.new()
	button.text = words
	button.custom_minimum_size = Vector2(0, 62)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(handler)
	parent.add_child(button)
	buttons[id] = button
	return button


func _show_page(page: VBoxContainer) -> void:
	for other: VBoxContainer in [_main, _gate, _confirm]:
		other.visible = other == page


## `values`: {"sound": bool, "reduced_motion": bool, "large_text": bool}
func open(values: Dictionary) -> void:
	refresh(values)
	_show_page(_main)
	visible = true


func refresh(values: Dictionary) -> void:
	buttons["sound"].text = _text.text("ui.sound_on" if values["sound"] else "ui.sound_off")
	buttons["reduced_motion"].text = _text.text("ui.motion_less" if values["reduced_motion"] else "ui.motion_full")
	buttons["large_text"].text = _text.text("ui.text_large" if values["large_text"] else "ui.text_normal")


func close() -> void:
	visible = false


func _open_gate() -> void:
	_asked = (_asked + 1) % QUESTIONS.size()
	_question.text = _text.format("ui.gate_question", {"a": QUESTIONS[_asked][0], "b": QUESTIONS[_asked][1]})
	_typed = ""
	_answer.text = "?"
	_show_page(_gate)


func _type(digit: String) -> void:
	if _typed.length() < 3:
		_typed += digit
		_answer.text = _typed


func _erase() -> void:
	_typed = _typed.left(-1)
	_answer.text = _typed if not _typed.is_empty() else "?"


func _check() -> void:
	if _typed == str(QUESTIONS[_asked][0] * QUESTIONS[_asked][1]):
		_show_page(_confirm)
	else:
		close()  # no hints and no scolding: it is simply not for now
