class_name RenderProbe
extends RefCounted
## Decides, from a screenshot of the running game, whether the 3D picture is
## really on screen. On some phones a 3D scene can silently draw nothing, and a
## game that shows an empty box is worse than one that falls back to a simpler
## picture. The probe samples a grid of points in the picture area and counts how
## many differ from the plain background colour.


## Fraction (0..1) of sample points inside `region` (canvas units) that differ from
## `background` by more than `tolerance` in any colour channel. `canvas_size` is the
## size the region is measured in; the image may be larger (a high-density screen).
## Returns -1.0 when no judgement is possible (no image, an empty image, or an
## empty region).
static func visible_fraction(image: Image, region: Rect2, canvas_size: Vector2, background: Color,
		tolerance: float = 0.05, samples_x: int = 48, samples_y: int = 24) -> float:
	if image == null or image.is_empty() or canvas_size.x <= 0.0 or canvas_size.y <= 0.0:
		return -1.0
	if region.size.x < 4.0 or region.size.y < 4.0:
		return -1.0
	var scale := Vector2(image.get_width() / canvas_size.x, image.get_height() / canvas_size.y)
	var seen: int = 0
	var total: int = 0
	for iy: int in samples_y:
		for ix: int in samples_x:
			var point := Vector2(
					region.position.x + region.size.x * (ix + 0.5) / samples_x,
					region.position.y + region.size.y * (iy + 0.5) / samples_y)
			var px: int = clampi(int(point.x * scale.x), 0, image.get_width() - 1)
			var py: int = clampi(int(point.y * scale.y), 0, image.get_height() - 1)
			var colour: Color = image.get_pixel(px, py)
			total += 1
			if _differs(colour, background, tolerance):
				seen += 1
	return float(seen) / float(maxi(total, 1))


## True when the picture area shows enough scene to trust the 3D view.
static func is_healthy(fraction: float, minimum: float = 0.10) -> bool:
	return fraction >= minimum


static func _differs(a: Color, b: Color, tolerance: float) -> bool:
	return absf(a.r - b.r) > tolerance or absf(a.g - b.g) > tolerance or absf(a.b - b.b) > tolerance
