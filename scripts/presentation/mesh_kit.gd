class_name MeshKit
extends RefCounted
## Tiny helpers that build bevelled boxes (the "sharp edges" look) into a
## SurfaceTool. Flat shading, vertex colours for cheap depth (darker near the
## ground), no textures needed. Every face is wound the way Godot expects and its
## normal points away from the solid, which is checked by tests.


## Adds one quad. `points` are four corners in order around the face (either
## direction); `inside` is any point inside the solid, used to point the normal
## outwards. `colors` and `uvs` match `points`.
static func quad(st: SurfaceTool, points: Array[Vector3], colors: Array[Color], uvs: Array[Vector2],
		inside: Vector3) -> void:
	var p: Array[Vector3] = points.duplicate()
	var c: Array[Color] = colors.duplicate()
	var t: Array[Vector2] = uvs.duplicate()
	var normal: Vector3 = (p[1] - p[0]).cross(p[3] - p[0])
	var centre: Vector3 = (p[0] + p[1] + p[2] + p[3]) * 0.25
	if normal.dot(centre - inside) < 0.0:
		p = [p[0], p[3], p[2], p[1]]
		c = [c[0], c[3], c[2], c[1]]
		t = [t[0], t[3], t[2], t[1]]
		normal = -normal
	normal = normal.normalized()
	# Corners now run counter-clockwise seen from outside; Godot's front face is clockwise.
	for index: int in [0, 2, 1, 0, 3, 2]:
		st.set_normal(normal)
		st.set_color(c[index])
		st.set_uv(t[index])
		st.add_vertex(p[index])


## A box from `low` to `high` whose top edges are cut by `bevel`. The bottom face
## is left out (never seen). `base` is the vertex colour at the bottom, `top` at
## the top; the slanted bevel faces use `highlight` so the edges catch the eye.
static func bevel_box(st: SurfaceTool, low: Vector3, high: Vector3, bevel: float, base: Color, top: Color,
		highlight: Color, uv_scale: Vector2 = Vector2.ONE, uv_offset: Vector2 = Vector2.ZERO) -> void:
	var b: float = minf(bevel, minf((high.x - low.x), (high.z - low.z)) * 0.45)
	b = minf(b, (high.y - low.y) * 0.6)
	var mid_y: float = high.y - b
	var inside: Vector3 = (low + high) * 0.5
	var x0: float = low.x
	var x1: float = high.x
	var z0: float = low.z
	var z1: float = high.z
	# The four vertical walls (bottom to the start of the bevel).
	var walls: Array = [
		[Vector3(x0, low.y, z0), Vector3(x1, low.y, z0), Vector3(x1, mid_y, z0), Vector3(x0, mid_y, z0)],
		[Vector3(x1, low.y, z0), Vector3(x1, low.y, z1), Vector3(x1, mid_y, z1), Vector3(x1, mid_y, z0)],
		[Vector3(x1, low.y, z1), Vector3(x0, low.y, z1), Vector3(x0, mid_y, z1), Vector3(x1, mid_y, z1)],
		[Vector3(x0, low.y, z1), Vector3(x0, low.y, z0), Vector3(x0, mid_y, z0), Vector3(x0, mid_y, z1)],
	]
	for wall: Array in walls:
		var pts: Array[Vector3] = [wall[0], wall[1], wall[2], wall[3]]
		quad(st, pts, [base, base, _mix(base, top, 0.7), _mix(base, top, 0.7)], _wall_uvs(pts, uv_scale, uv_offset), inside)
	if b > 0.0:
		var ix0: float = x0 + b
		var ix1: float = x1 - b
		var iz0: float = z0 + b
		var iz1: float = z1 - b
		var slants: Array = [
			[Vector3(x0, mid_y, z0), Vector3(x1, mid_y, z0), Vector3(ix1, high.y, iz0), Vector3(ix0, high.y, iz0)],
			[Vector3(x1, mid_y, z0), Vector3(x1, mid_y, z1), Vector3(ix1, high.y, iz1), Vector3(ix1, high.y, iz0)],
			[Vector3(x1, mid_y, z1), Vector3(x0, mid_y, z1), Vector3(ix0, high.y, iz1), Vector3(ix1, high.y, iz1)],
			[Vector3(x0, mid_y, z1), Vector3(x0, mid_y, z0), Vector3(ix0, high.y, iz0), Vector3(ix0, high.y, iz1)],
		]
		for slant: Array in slants:
			var pts: Array[Vector3] = [slant[0], slant[1], slant[2], slant[3]]
			quad(st, pts, [highlight, highlight, highlight, highlight], _wall_uvs(pts, uv_scale, uv_offset), inside)
		_top(st, Vector3(ix0, high.y, iz0), Vector3(ix1, high.y, iz1), top, uv_scale, uv_offset, inside, Vector3(x0, low.y, z0), Vector3(x1, low.y, z1))
	else:
		_top(st, Vector3(x0, high.y, z0), Vector3(x1, high.y, z1), top, uv_scale, uv_offset, inside, Vector3(x0, low.y, z0), Vector3(x1, low.y, z1))


static func _top(st: SurfaceTool, a: Vector3, b: Vector3, colour: Color, uv_scale: Vector2, uv_offset: Vector2,
		inside: Vector3, full_low: Vector3, full_high: Vector3) -> void:
	var pts: Array[Vector3] = [Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z)]
	var uvs: Array[Vector2] = []
	for point: Vector3 in pts:
		# Texture coordinates follow the FULL tile footprint, so the grain lines up with the bevel.
		var u: float = (point.x - full_low.x) / maxf(full_high.x - full_low.x, 0.0001)
		var v: float = (point.z - full_low.z) / maxf(full_high.z - full_low.z, 0.0001)
		uvs.append(Vector2(u, v) * uv_scale + uv_offset)
	quad(st, pts, [colour, colour, colour, colour], uvs, inside)


static func _wall_uvs(pts: Array[Vector3], uv_scale: Vector2, uv_offset: Vector2) -> Array[Vector2]:
	var uvs: Array[Vector2] = []
	for point: Vector3 in pts:
		uvs.append(Vector2(point.x + point.z, point.y) * uv_scale + uv_offset)
	return uvs


static func _mix(a: Color, b: Color, amount: float) -> Color:
	return a.lerp(b, amount)
