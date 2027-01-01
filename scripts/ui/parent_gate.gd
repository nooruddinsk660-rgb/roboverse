class_name ParentGate
extends VBoxContainer
## A grown-up question with a number pad. Friction, not security. The questions
## come in a fixed rotation: the game never uses randomness.

signal passed()
signal closed()  # wrong answer or "close": no hints and no scolding

const QUESTIONS: Array = [[7, 8], [6, 9], [12, 4], [8, 6], [13, 3]]

var buttons: Dictionary = {}
var _text: Translations = null
var _question: Label = null
var _answer: Label = null
var _typed: String = ""
var _asked: int = -1


func _init(text: Translations) -> void:
	_text = text
	add_theme_constant_override("separation", 8)
	_label(_text.text("ui.grownups"), 28)
	_question = _label("", 26)
	_answer = _label("", 34)
	var pad := GridContainer.new()
	pad.columns = 3
	pad.add_theme_constant_override("h_separation", 8)
	pad.add_theme_constant_override("v_separation", 8)
	add_child(pad)
	for digit: int in [1, 2, 3, 4, 5, 6, 7, 8, 9]:
		_button(pad, "digit%d" % digit, str(digit), _type.bind(str(digit)))
	_button(pad, "erase_digit", "<", _erase)
	_button(pad, "digit0", "0", _type.bind("0"))
	_button(pad, "ok", "OK", _check)
	_button(self, "back", _text.text("ui.close"), func() -> void: closed.emit())


func _label(words: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = words
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	add_child(label)
	return label


func _button(parent: Control, id: String, words: String, handler: Callable) -> void:
	var button := Button.new()
	button.text = words
	button.custom_minimum_size = Vector2(0, 62)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(handler)
	parent.add_child(button)
	buttons[id] = button


func start() -> void:
	_asked = (_asked + 1) % QUESTIONS.size()
	_question.text = _text.format("ui.gate_question", {"a": QUESTIONS[_asked][0], "b": QUESTIONS[_asked][1]})
	_typed = ""
	_answer.text = "?"


func _type(digit: String) -> void:
	if _typed.length() < 3:
		_typed += digit
		_answer.text = _typed


func _erase() -> void:
	_typed = _typed.left(-1)
	_answer.text = _typed if not _typed.is_empty() else "?"


func _check() -> void:
	if _typed == str(QUESTIONS[_asked][0] * QUESTIONS[_asked][1]):
		passed.emit()
	else:
		closed.emit()
