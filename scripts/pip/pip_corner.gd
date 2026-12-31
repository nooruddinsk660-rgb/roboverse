class_name PipCorner
extends HBoxContainer
## Pip's face and speech bubble. Tapping Pip makes it answer.

signal tapped()

var portrait: PipPortrait = null
var button: Button = null
var line: Label = null


func _init(paint: Color) -> void:
	add_theme_constant_override("separation", 10)
	button = Button.new()
	button.custom_minimum_size = Vector2(104, 104)
	button.focus_mode = Control.FOCUS_NONE
	for state: String in ["normal", "hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.pressed.connect(func() -> void: tapped.emit())
	add_child(button)
	portrait = PipPortrait.new(paint, 104)
	portrait.set_anchors_preset(Control.PRESET_FULL_RECT)
	button.add_child(portrait)
	var bubble := PanelContainer.new()
	bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bubble.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bubble.add_theme_stylebox_override("panel", GameTheme.box(GameTheme.INK, GameTheme.PANEL_EDGE, 3, 4))
	add_child(bubble)
	line = Label.new()
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_color_override("font_color", GameTheme.BLOCK_INK)
	bubble.add_child(line)


func speak(words: String, mood: String) -> void:
	line.text = words
	portrait.react(mood)
