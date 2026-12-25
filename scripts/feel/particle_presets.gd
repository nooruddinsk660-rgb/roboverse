class_name ParticlePresets
extends RefCounted
## The recipes for each effect, as parameter dictionaries for ParticleSystem.emit.
## Sizes are in world units (one tile = 1), speeds in tiles per second.


## A soft puff kicked up behind a wheel.
static func dust(backwards: Vector3) -> Dictionary:
	return {
		"count": 2, "direction": (backwards + Vector3.UP * 0.6).normalized(), "spread": 0.7,
		"speed_min": 0.25, "speed_max": 0.7, "life_min": 0.35, "life_max": 0.6,
		"size_start": 0.14, "size_end": 0.36, "gravity": -0.4, "drag": 2.4, "bounce": 0.0, "friction": 0.0,
		"spin": 2.0, "jitter": 0.04,
		"colour_start": Color(0.95, 0.85, 0.7, 0.55), "colour_end": Color(0.95, 0.85, 0.7, 0.0),
	}


## A shower of hot sparks that bounce on the floor (a bump).
static func sparks(away: Vector3) -> Dictionary:
	return {
		"count": 22, "direction": (away + Vector3.UP * 0.8).normalized(), "spread": 0.9,
		"speed_min": 1.6, "speed_max": 3.4, "life_min": 0.35, "life_max": 0.75,
		"size_start": 0.14, "size_end": 0.04, "gravity": 9.0, "drag": 0.6, "bounce": 0.45, "friction": 0.3,
		"spin": 0.0, "jitter": 0.03,
		"colour_start": Color(1.0, 0.85, 0.3, 1.0), "colour_end": Color(1.0, 0.35, 0.1, 0.0),
	}


## Bright specks that burst out and shrink away (a bolt picked up).
static func sparkle() -> Dictionary:
	return {
		"count": 18, "direction": Vector3.UP, "spread": PI, "speed_min": 0.8, "speed_max": 2.2,
		"life_min": 0.4, "life_max": 0.8, "size_start": 0.12, "size_end": 0.0,
		"gravity": 0.0, "drag": 3.0, "bounce": 0.0, "friction": 0.0, "spin": 6.0, "jitter": 0.0,
		"colour_start": Color(1.0, 0.92, 0.4, 1.0), "colour_end": Color(1.0, 0.8, 0.2, 0.0),
	}


## Coloured paper flung up and fluttering down (a mission completed).
static func confetti(colour: Color) -> Dictionary:
	return {
		"count": 10, "direction": Vector3.UP, "spread": 0.55, "speed_min": 2.2, "speed_max": 4.2,
		"life_min": 1.1, "life_max": 1.8, "size_start": 0.11, "size_end": 0.09,
		"gravity": 6.0, "drag": 1.5, "bounce": 0.15, "friction": 0.6, "spin": 9.0, "jitter": 0.15,
		"colour_start": colour, "colour_end": Color(colour.r, colour.g, colour.b, 0.0),
	}


## Confetti drawn on the screen itself (units are pixels, y up), fired from a "cannon".
## Launched at 520-900 px/s against 900 px/s^2 gravity and light drag, it climbs a few
## hundred pixels and flutters down.
static func screen_confetti(direction: Vector3, colour: Color) -> Dictionary:
	return {
		"count": 6, "direction": direction, "spread": 0.42, "speed_min": 520.0, "speed_max": 900.0,
		"life_min": 1.4, "life_max": 2.2, "size_start": 18.0, "size_end": 14.0,
		"gravity": 900.0, "drag": 1.2, "bounce": 0.0, "friction": 0.0, "spin": 11.0, "jitter": 6.0,
		"colour_start": colour, "colour_end": Color(colour.r, colour.g, colour.b, 0.0),
	}


const CONFETTI_COLOURS: Array[Color] = [
	Color("ff4d6d"), Color("ffc233"), Color("39d353"), Color("4cc9f0"), Color("b388ff"), Color("ff8f1f"),
]
