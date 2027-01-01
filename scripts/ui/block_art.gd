class_name BlockArt
extends RefCounted
## Draws the painted toy tiles: chamfered edges, a notch and tab that interlock,
## visible thickness, painted-wood grain, a metal rivet and an icon medallion.
## The shapes are pure functions so they can be tested.

const CHAMFER: float = 6.0
const NOTCH_X: float = 30.0
const NOTCH_W: float = 36.0
const NOTCH_D: float = 6.0
const DEPTH: float = 5.0
const CREAM := Color("fff4da")


## Outline of a tile, clockwise from the top-left chamfer: notch in the top edge,
## matching tab under the bottom edge (so tiles read as one sequence).
static func tile_points(size: Vector2) -> PackedVector2Array:
	var w: float = size.x
	var h: float = size.y
	var c: float = CHAMFER
	var a: float = NOTCH_X
	var b: float = NOTCH_X + NOTCH_W
	return PackedVector2Array([
		Vector2(c, 0), Vector2(a, 0), Vector2(a + 6, NOTCH_D), Vector2(b - 6, NOTCH_D), Vector2(b, 0),
		Vector2(w - c, 0), Vector2(w, c), Vector2(w, h - c), Vector2(w - c, h),
		Vector2(b, h), Vector2(b - 6, h + NOTCH_D), Vector2(a + 6, h + NOTCH_D), Vector2(a, h),
		Vector2(c, h), Vector2(0, h - c), Vector2(0, c)])


static func shifted(points: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for point: Vector2 in points:
		out.append(point + by)
	return out


## Icon strokes (lines) and heads (filled triangles) in a -1..1 square, y down.
static func icon(block_type: String) -> Dictionary:
	var strokes: Array[PackedVector2Array] = []
	var heads: Array[PackedVector2Array] = []
	match block_type:
		"forward":
			strokes.append(PackedVector2Array([Vector2(0, 0.75), Vector2(0, -0.2)]))
			heads.append(PackedVector2Array([Vector2(0, -0.9), Vector2(0.62, -0.1), Vector2(-0.62, -0.1)]))
		"turn_left", "turn_right":
			var side: float = 1.0 if block_type == "turn_left" else -1.0
			var path := PackedVector2Array([Vector2(0.45 * side, 0.8)])
			for step: int in 7:
				var angle: float = step / 6.0 * PI * 0.5
				path.append(Vector2((-0.05 + 0.5 * cos(angle)) * side, 0.2 - 0.5 * sin(angle)))
			path.append(Vector2(-0.2 * side, -0.3))
			strokes.append(path)
			heads.append(PackedVector2Array([Vector2(-0.9 * side, -0.3), Vector2(-0.12 * side, -0.88),
					Vector2(-0.12 * side, 0.28)]))
		"repeat":
			var ring := PackedVector2Array()
			for step: int in 19:
				var angle: float = deg_to_rad(20.0 + step * 15.0)
				ring.append(Vector2(cos(angle), sin(angle)) * 0.62)
			strokes.append(ring)
			var tip: Vector2 = ring[ring.size() - 1]
			var along := Vector2(-tip.y, tip.x).normalized()
			var out: Vector2 = tip.normalized()
			heads.append(PackedVector2Array([tip + along * 0.52, tip + out * 0.42, tip - out * 0.42]))
	return {"strokes": strokes, "heads": heads}


static func _octagon(center: Vector2, radius: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in 8:
		var angle: float = PI / 8.0 + i * PI / 4.0
		out.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return out


static func draw_medallion(item: CanvasItem, center: Vector2, radius: float, block_type: String, colour: Color) -> void:
	item.draw_colored_polygon(_octagon(center + Vector2(0, 2), radius), colour.darkened(0.55))
	item.draw_colored_polygon(_octagon(center, radius - 2.0), CREAM)
	var rim: PackedVector2Array = _octagon(center, radius - 2.0)
	rim.append(rim[0])
	item.draw_polyline(rim, colour.darkened(0.35), 1.5, true)
	var scale: float = radius * 0.66
	var ink: Color = GameTheme.BLOCK_INK
	var shape: Dictionary = icon(block_type)
	for stroke: PackedVector2Array in shape["strokes"]:
		var line := PackedVector2Array()
		for point: Vector2 in stroke:
			line.append(center + point * scale)
		item.draw_polyline(line, ink, radius * 0.2, true)
	for head: PackedVector2Array in shape["heads"]:
		var tri := PackedVector2Array()
		for point: Vector2 in head:
			tri.append(center + point * scale)
		item.draw_colored_polygon(tri, ink)


## One whole tile. `lift` is 1 normally and 0 when pressed (the tile sinks).
static func draw_tile(item: CanvasItem, size: Vector2, colour: Color, block_type: String, seed_value: int,
		lift: float, rim: Color = Color.TRANSPARENT) -> void:
	var down := Vector2(0, DEPTH * (1.0 - lift))
	var face: PackedVector2Array = shifted(tile_points(size), down)
	item.draw_colored_polygon(shifted(tile_points(size), Vector2(0, DEPTH)), colour.darkened(0.45))
	var shades := PackedColorArray()
	for point: Vector2 in face:
		var t: float = clampf((point.y - down.y) / maxf(size.y, 1.0), 0.0, 1.0)
		shades.append(colour.lightened(0.16).lerp(colour.darkened(0.08), t))
	item.draw_polygon(face, shades)
	# painted-wood grain, the same every time for the same block
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	for i: int in 3:
		var y: float = size.y * (0.25 + 0.25 * i) + random.randf_range(-4.0, 4.0) + down.y
		var grain := PackedVector2Array()
		var phase: float = random.randf() * TAU
		for step: int in 13:
			var x: float = 6.0 + (size.x - 12.0) * step / 12.0
			grain.append(Vector2(x, y + sin(phase + x * 0.035) * 2.0))
		item.draw_polyline(grain, Color(colour.darkened(0.5), 0.16), 1.0, true)
	# bevel: light from above, shade below
	var top := PackedVector2Array()
	for index: int in [15, 0, 1, 2, 3, 4, 5, 6]:
		top.append(face[index] + Vector2(0, 1.5))
	item.draw_polyline(top, colour.lightened(0.55), 2.0, true)
	var bottom := PackedVector2Array()
	for index: int in range(7, 15):
		bottom.append(face[index] - Vector2(0, 1.0))
	item.draw_polyline(bottom, colour.darkened(0.3), 2.0, true)
	if size.x > 250.0:
		var rivet := Vector2(size.x - 16.0, size.y * 0.5 + down.y)
		item.draw_circle(rivet + Vector2(0, 1), 5.0, colour.darkened(0.4), true, -1.0, true)
		item.draw_circle(rivet, 4.0, Color("c7d2e0"), true, -1.0, true)
		item.draw_line(rivet + Vector2(-2.5, 1.5), rivet + Vector2(2.5, -1.5), Color("5b6779"), 1.2, true)
	draw_medallion(item, Vector2(32.0, size.y * 0.5 + down.y), 23.0, block_type, colour)
	if rim.a > 0.0:
		var closed: PackedVector2Array = face.duplicate()
		closed.append(face[0])
		item.draw_polyline(closed, rim, 4.0, true)
