class_name BlockTile
extends Button
## A block the child can tap or drag. The Button supplies the tap and the text;
## a child node behind the text paints the toy tile (see BlockArt).

const TEXT_LEFT: float = 62.0

var block_type: String = ""
var seed_value: int = 1
var selected: bool = false
## True while the running program is on this block (the execution cursor).
var active: bool = false
var _face: Face = null


class Face extends Control:
	func _draw() -> void:
		var tile: BlockTile = get_parent()
		var colour: Color = GameTheme.block_color(tile.block_type)
		if tile.disabled:
			colour = colour.darkened(0.42)
		var rim := Color.TRANSPARENT
		if tile.active:
			rim = Color("fff35c")
		elif tile.selected:
			rim = Color(1, 1, 1, 0.92)
		var sunk: bool = tile.button_pressed or tile.get_draw_mode() == BaseButton.DRAW_PRESSED
		BlockArt.draw_tile(self, size, colour, tile.block_type, tile.seed_value, 0.2 if sunk else 1.0, rim)
		if tile.active:  # a yellow pointer as well as the rim: never colour alone
			var mid: float = size.y * 0.5
			var tip := PackedVector2Array([Vector2(size.x - 40, mid), Vector2(size.x - 24, mid - 13), Vector2(size.x - 24, mid + 13)])
			draw_colored_polygon(tip, Color("fff35c"))
			tip.append(tip[0])
			draw_polyline(tip, GameTheme.BLOCK_INK, 2.5, true)
		if tile.self_modulate.a < 1.0:
			draw_colored_polygon(BlockArt.tile_points(size), Color(0.08, 0.06, 0.05, 1.0 - tile.self_modulate.a))


func _init() -> void:
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	custom_minimum_size = Vector2(0, 64)
	clip_text = true
	focus_mode = Control.FOCUS_NONE
	add_theme_font_size_override("font_size", 23)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var box := StyleBoxEmpty.new()
		box.content_margin_left = TEXT_LEFT
		box.content_margin_right = 8.0
		box.content_margin_top = 4.0 if state.ends_with("pressed") else 0.0
		add_theme_stylebox_override(state, box)
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		add_theme_color_override(key, GameTheme.BLOCK_INK)
	add_theme_color_override("font_disabled_color", Color(GameTheme.BLOCK_INK, 0.55))
	_face = Face.new()
	_face.show_behind_parent = true
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_face)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAW and _face != null:
		_face.queue_redraw()


func setup(type: String, label: String) -> void:
	block_type = type
	text = label
	_face.queue_redraw()


func set_state(is_selected: bool, is_active: bool) -> void:
	if selected != is_selected or active != is_active:
		selected = is_selected
		active = is_active
		_face.queue_redraw()


## A dimmed tile can still be tapped (the tap explains why it cannot be added).
func set_dim(dim: bool) -> void:
	self_modulate = Color(1, 1, 1, 0.55) if dim else Color.WHITE
	_face.queue_redraw()
