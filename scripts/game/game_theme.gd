class_name GameTheme
extends RefCounted
## The look of the interface: dark steel panels with sharp, bevel-like borders,
## and bright toy colours for the blocks. Built in code, one place to change.

const INK := Color("eef2f7")
const INK_DIM := Color("e0cdb0")
const PANEL := Color("212833")
const PANEL_EDGE := Color("46546a")
const BUTTON := Color("39444f")
const BUTTON_EDGE := Color("7e8ea3")
const GOOD := Color("39d353")
const WARN := Color("ffb02e")
const BAD := Color("ff6b6b")
const FORWARD := Color("f6b73c")
const TURN := Color("22b8b0")
const REPEAT := Color("a066f0")
const BLOCK_INK := Color("10151d")


static func block_color(block_type: String) -> Color:
	match block_type:
		"forward":
			return FORWARD
		"turn_left", "turn_right":
			return TURN
		"repeat":
			return REPEAT
	return BUTTON


static func box(fill: Color, edge: Color, border: int = 2, radius: int = 3) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(border)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style


## A button look for a fill colour (normal, hover, pressed, disabled).
static func apply_button_look(button: Button, fill: Color, text_colour: Color = INK) -> void:
	button.add_theme_stylebox_override("normal", UiSkin.button(fill, false))
	button.add_theme_stylebox_override("hover", UiSkin.button(fill.lightened(0.08), false))
	button.add_theme_stylebox_override("pressed", UiSkin.button(fill.darkened(0.12), true))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("disabled", UiSkin.button(fill.darkened(0.45), false))
	button.add_theme_color_override("font_color", text_colour)
	button.add_theme_color_override("font_hover_color", text_colour)
	button.add_theme_color_override("font_pressed_color", text_colour)
	button.add_theme_color_override("font_disabled_color", text_colour.darkened(0.45))


static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font = preload("res://assets/fonts/fredoka_600.woff2")
	theme.default_font_size = 24
	theme.set_color("font_color", "Label", INK)
	theme.set_stylebox("panel", "PanelContainer", UiSkin.bench())
	theme.set_stylebox("normal", "Button", UiSkin.button(BUTTON, false))
	theme.set_stylebox("hover", "Button", UiSkin.button(BUTTON.lightened(0.08), false))
	theme.set_stylebox("pressed", "Button", UiSkin.button(BUTTON.darkened(0.12), true))
	theme.set_stylebox("disabled", "Button", UiSkin.button(BUTTON.darkened(0.4), false))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_color("font_color", "Button", INK)
	theme.set_color("font_hover_color", "Button", INK)
	theme.set_color("font_pressed_color", "Button", INK)
	theme.set_color("font_disabled_color", "Button", INK_DIM.darkened(0.2))
	return theme
