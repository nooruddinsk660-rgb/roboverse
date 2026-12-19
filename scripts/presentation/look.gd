class_name Look
extends RefCounted
## The game's look in one place: bright toy colours on wood and metal, with sharp
## bevelled edges. Textures are made in code (no art files yet) and cached.

# Bright, friendly colours.
const BODY_BLUE := Color("2f80ed")
const PLATE_CREAM := Color("ffe8bd")
const ACCENT_ORANGE := Color("ff8f1f")
const NOSE_RED := Color("e63946")
const WHEEL_DARK := Color("2a2d34")
const VISOR_DARK := Color("12203a")
const EYE_GLOW := Color("8cf6ff")
const GOAL_GREEN := Color("39d353")
const BOLT_GOLD := Color("ffc233")
const WALL_STEEL := Color("6f7f94")
const WALL_TOP := Color("a9b8cb")
const WALL_EDGE := Color("e4edf7")
const TABLE_WOOD := Color("7a4a2b")
const BACKDROP := Color("1b2230")

static var _wood_texture: ImageTexture = null
static var _table_texture: ImageTexture = null
static var _steel_texture: ImageTexture = null


static func wood_material() -> StandardMaterial3D:
	return _textured(_wood(), 0.0, 0.85)


static func table_material() -> StandardMaterial3D:
	return _textured(_table(), 0.0, 0.9)


static func steel_material() -> StandardMaterial3D:
	return _textured(_steel(), 0.55, 0.42)


## A plain coloured material (no texture). `metallic` 0 for toy plastic, higher for metal.
static func plain(colour: Color, metallic: float = 0.0, roughness: float = 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.metallic = metallic
	m.roughness = roughness
	return m


## Bright self-lit material (eye, goal pad).
static func glow(colour: Color, energy: float = 1.4) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.emission_enabled = true
	m.emission = colour
	m.emission_energy_multiplier = energy
	m.roughness = 0.6
	return m


## Vertex-coloured material for the bevelled boxes (colours carry the depth shading).
static func vertex_coloured(metallic: float = 0.3, roughness: float = 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.metallic = metallic
	m.roughness = roughness
	return m


static func _textured(texture: ImageTexture, metallic: float, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = texture
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.metallic = metallic
	m.roughness = roughness
	return m


static func _wood() -> ImageTexture:
	if _wood_texture == null:
		_wood_texture = _make_planks(Color("e9b878"), Color("c98f4f"), 4, 7)
	return _wood_texture


static func _table() -> ImageTexture:
	if _table_texture == null:
		_table_texture = _make_planks(Color("5f3b22"), Color("432714"), 6, 13)
	return _table_texture


static func _steel() -> ImageTexture:
	if _steel_texture == null:
		var size: int = 64
		var image := Image.create(size, size, false, Image.FORMAT_RGB8)
		var noise := FastNoiseLite.new()
		noise.seed = 5
		noise.frequency = 0.9
		for y: int in size:
			for x: int in size:
				# Brushed steel: long streaks along x.
				var streak: float = noise.get_noise_2d(x * 0.08, y * 2.2) * 0.5 + 0.5
				var tone: float = 0.52 + streak * 0.4
				image.set_pixel(x, y, Color(tone, tone * 1.01, tone * 1.04))
		image.generate_mipmaps()
		_steel_texture = ImageTexture.create_from_image(image)
	return _steel_texture


## Wooden planks running along x, with grain and dark seams.
static func _make_planks(light: Color, dark: Color, planks: int, seed_value: int) -> ImageTexture:
	var size: int = 128
	var image := Image.create(size, size, false, Image.FORMAT_RGB8)
	var grain := FastNoiseLite.new()
	grain.seed = seed_value
	grain.frequency = 1.0
	var plank_height: float = float(size) / planks
	for y: int in size:
		var plank: int = int(y / plank_height)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value * 100 + plank
		var shade: float = rng.randf_range(0.0, 1.0)
		var base: Color = light.lerp(dark, shade * 0.7)
		var local: float = fmod(float(y), plank_height)
		var seam: bool = local < 2.0
		for x: int in size:
			var g: float = grain.get_noise_2d(x * 0.03 + plank * 17.0, y * 0.55) * 0.5 + 0.5
			var colour: Color = base.lerp(dark, g * 0.35)
			if seam:
				colour = colour.darkened(0.45)
			image.set_pixel(x, y, colour)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
