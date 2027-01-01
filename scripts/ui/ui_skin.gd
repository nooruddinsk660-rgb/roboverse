class_name UiSkin
extends RefCounted
## The wood-and-metal interface surfaces, painted from maths into small
## nine-patch textures (no art files, no shaders) and cached.

static var _cache: Dictionary = {}


## A chunky painted button: chamfered corners, lit top edge, visible thickness.
static func button(fill: Color, pressed: bool) -> StyleBoxTexture:
	var key: String = "b%s%s" % [fill.to_html(), pressed]
	if _cache.has(key):
		return _cache[key]
	var w: int = 48
	var h: int = 56
	var sink: int = 4 if pressed else 0
	var deep: int = 2 if pressed else 6
	var image := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y: int in h:
		for x: int in w:
			var colour := Color.TRANSPARENT
			var face_bottom: int = h - 6 + sink
			if _inside(x, y - sink, w, h - 6, 6):
				var t: float = float(y - sink) / float(h - 6)
				colour = fill.lightened(0.14).lerp(fill.darkened(0.1), t)
				if y - sink < 3:
					colour = fill.lightened(0.45)
				elif x < 2 or x >= w - 2:
					colour = fill.lightened(0.2) if x < 2 else fill.darkened(0.2)
			elif y >= face_bottom - 8 and y < face_bottom + deep and _inside(x, y - sink - deep, w, h - 6, 6):
				colour = fill.darkened(0.5)
			image.set_pixel(x, y, colour)
	var box := _nine(image, 12.0, 12.0, 12.0, 16.0)
	box.content_margin_left = 14.0
	box.content_margin_right = 14.0
	box.content_margin_top = 4.0 + sink
	box.content_margin_bottom = 10.0 - sink
	_cache[key] = box
	return box


## A walnut board in a steel frame with a rivet in each corner.
static func bench() -> StyleBoxTexture:
	if _cache.has("bench"):
		return _cache["bench"]
	var size: int = 128
	var image := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var tones: PackedFloat32Array = PackedFloat32Array()
	for i: int in size:
		tones.append(random.randf_range(-0.035, 0.035))
	for y: int in size:
		for x: int in size:
			# grain runs across; both waves repeat exactly over the tile
			var wave: float = sin(TAU * (y * 9.0 / size) + 2.0 * sin(TAU * x / size))
			var colour := Color("3b261a").lightened(0.035 * wave + 0.035 + tones[y])
			var edge: int = mini(mini(x, y), mini(size - 1 - x, size - 1 - y))
			if edge < 7:
				colour = Color("8a99ad")
				if edge == 0 or edge == 6:
					colour = Color("3f4a5a")
				elif y < 7 or x < 7:
					colour = colour.lightened(0.22)
			image.set_pixel(x, y, colour)
	for corner: Vector2i in [Vector2i(10, 10), Vector2i(117, 10), Vector2i(10, 117), Vector2i(117, 117)]:
		for y: int in range(-5, 6):
			for x: int in range(-5, 6):
				var far: float = Vector2(x, y).length()
				if far <= 4.6:
					var shine: float = 0.35 if x + y < -1 else 0.0
					image.set_pixel(corner.x + x, corner.y + y, Color("aebbd0").lightened(shine).darkened(0.35 if far > 3.4 else 0.0))
	var box := _nine(image, 16.0, 16.0, 16.0, 16.0)
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	box.content_margin_left = 14.0
	box.content_margin_right = 14.0
	box.content_margin_top = 12.0
	box.content_margin_bottom = 12.0
	_cache["bench"] = box
	return box


static func _inside(x: int, y: int, w: int, h: int, chamfer: int) -> bool:
	if x < 0 or y < 0 or x >= w or y >= h:
		return false
	return mini(x, w - 1 - x) + mini(y, h - 1 - y) >= chamfer


static func _nine(image: Image, left: float, right: float, top: float, bottom: float) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = ImageTexture.create_from_image(image)
	box.texture_margin_left = left
	box.texture_margin_right = right
	box.texture_margin_top = top
	box.texture_margin_bottom = bottom
	return box
