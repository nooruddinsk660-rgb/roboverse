class_name DragGhost
extends Control
## The tile in the child's hand: lifted, a soft shadow under it, tipping a little
## in the direction it is moving.

const LIFT: float = 1.07
const MAX_TILT: float = 0.1

var tile: BlockTile = null
var reduced_motion: bool = false
var _tilt: float = 0.0
var _last_x: float = 0.0
var _small: bool = false


func _init(type: String, label: String, tile_size: Vector2, seed_value: int) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = tile_size
	pivot_offset = tile_size * 0.5
	tile = BlockTile.new()
	tile.seed_value = seed_value
	tile.setup(type, label)
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.size = tile_size
	add_child(tile)


func place(at: Vector2, delta: float) -> void:
	var speed: float = (at.x - _last_x) / maxf(delta, 0.001) if delta > 0.0 else 0.0
	_last_x = at.x
	position = at
	if reduced_motion:
		return
	var aim: float = clampf(speed * 0.00012, -MAX_TILT, MAX_TILT)
	_tilt = lerpf(_tilt, aim, 1.0 - exp(-14.0 * delta))
	rotation = _tilt
	scale = Vector2.ONE * (0.62 if _small else LIFT)


## Shrinks over the bin, so the child can see the lid open behind it.
func set_small(value: bool) -> void:
	_small = value
	modulate.a = 0.85 if value else 1.0
	if not reduced_motion:
		scale = Vector2.ONE * (0.62 if value else LIFT)


func _draw() -> void:
	for i: int in 5:  # a soft shadow from a few faint layers
		var spread: float = 2.0 + i * 3.0
		draw_rect(Rect2(Vector2(6, 16), size - Vector2(12, 8)).grow(spread), Color(0, 0, 0, 0.09))
