class_name ParticleSystem
extends RefCounted
## A pooled particle simulation for effects (dust, sparks, confetti, sparkles).
##
## Physics: each particle moves under constant gravity `g` and linear air drag `k`
## (acceleration = g - k v). That has an EXACT solution, so a step of any length gives
## the true answer (no integration error, no blow-up on a slow frame):
##     v(t) = v_inf + (v0 - v_inf) e^(-k t),         v_inf = g / k   (terminal velocity)
##     x(t) = x0 + v_inf t + (v0 - v_inf) (1 - e^(-k t)) / k
## and, as k -> 0, the familiar  v = v0 + g t,  x = x0 + v0 t + g t^2 / 2.
## A particle that dips below the floor is put back on it and bounces:
## vy -> -restitution * vy, sideways speed is multiplied by (1 - friction).
##
## Particles live in parallel packed arrays (structure of arrays) so nothing is
## allocated while playing; a dead particle is replaced by the last live one.
## Everything is deterministic from the seed. Looks only: never decides an outcome.

const DEFAULT_CAPACITY: int = 160
const SERIES_LIMIT: float = 0.05

var capacity: int = DEFAULT_CAPACITY
var count: int = 0
var floor_y: float = 0.0
## 0..1: a quality tier can shrink how many particles are allowed alive.
var budget_scale: float = 1.0

var px := PackedFloat32Array()
var py := PackedFloat32Array()
var pz := PackedFloat32Array()
var vx := PackedFloat32Array()
var vy := PackedFloat32Array()
var vz := PackedFloat32Array()
var age := PackedFloat32Array()
var life := PackedFloat32Array()
var size_start := PackedFloat32Array()
var size_end := PackedFloat32Array()
var gravity := PackedFloat32Array()
var drag := PackedFloat32Array()
var bounce := PackedFloat32Array()
var friction := PackedFloat32Array()
var spin := PackedFloat32Array()
var colour_start := PackedColorArray()
var colour_end := PackedColorArray()

var _rng := RandomNumberGenerator.new()


func _init(max_particles: int = DEFAULT_CAPACITY, seed_value: int = 1) -> void:
	capacity = maxi(max_particles, 1)
	# Packed arrays are copied when put in a list, so each one is resized by name.
	px.resize(capacity)
	py.resize(capacity)
	pz.resize(capacity)
	vx.resize(capacity)
	vy.resize(capacity)
	vz.resize(capacity)
	age.resize(capacity)
	life.resize(capacity)
	size_start.resize(capacity)
	size_end.resize(capacity)
	gravity.resize(capacity)
	drag.resize(capacity)
	bounce.resize(capacity)
	friction.resize(capacity)
	spin.resize(capacity)
	colour_start.resize(capacity)
	colour_end.resize(capacity)
	_rng.seed = seed_value


func clear() -> void:
	count = 0


func get_active_limit() -> int:
	return maxi(1, int(round(capacity * clampf(budget_scale, 0.0, 1.0))))


## Exact 1D motion under acceleration `a` and linear drag `k` for `t` seconds.
## Returns [position, velocity] in double precision.
##
## For very small k t the closed form subtracts two nearly equal numbers (the terminal
## velocity a / k is enormous), which loses precision. There the Taylor series in k is
## used instead; it is exact for k = 0 and accurate to better than one part in 10^6:
##     v = v0 + a t - k (v0 t + a t^2/2) + k^2 (v0 t^2/2 + a t^3/6) - k^3 (v0 t^3/6 + a t^4/24)
##     x = x0 + v0 t + a t^2/2 - k (v0 t^2/2 + a t^3/6) + k^2 (v0 t^3/6 + a t^4/24) - k^3 (v0 t^4/24 + a t^5/120)
static func advance_1d(x: float, v: float, a: float, k: float, t: float) -> PackedFloat64Array:
	if t <= 0.0:
		return PackedFloat64Array([x, v])
	if k * t < SERIES_LIMIT:
		var t2: float = t * t
		var t3: float = t2 * t
		var t4: float = t3 * t
		var t5: float = t4 * t
		var k2: float = k * k
		var k3: float = k2 * k
		var velocity: float = v + a * t - k * (v * t + a * t2 / 2.0) + k2 * (v * t2 / 2.0 + a * t3 / 6.0) \
				- k3 * (v * t3 / 6.0 + a * t4 / 24.0)
		var position: float = x + v * t + a * t2 / 2.0 - k * (v * t2 / 2.0 + a * t3 / 6.0) \
				+ k2 * (v * t3 / 6.0 + a * t4 / 24.0) - k3 * (v * t4 / 24.0 + a * t5 / 120.0)
		return PackedFloat64Array([position, velocity])
	var decay: float = exp(-k * t)
	var terminal: float = a / k
	var diff: float = v - terminal
	return PackedFloat64Array([x + terminal * t + diff * (1.0 - decay) / k, terminal + diff * decay])


## Emits particles from a parameter dictionary (see ParticlePresets). Returns how many were created.
## Keys: count, direction (Vector3), spread (cone half-angle, radians), speed_min, speed_max, life_min,
## life_max, size_start, size_end, colour_start, colour_end, gravity, drag, bounce, friction, spin,
## jitter (random start offset radius).
func emit(origin: Vector3, params: Dictionary) -> int:
	var wanted: int = int(params.get("count", 1))
	var made: int = 0
	var limit: int = get_active_limit()
	for _i: int in wanted:
		if count >= limit:
			break
		var direction: Vector3 = _random_in_cone(params.get("direction", Vector3.UP), float(params.get("spread", 0.5)))
		var speed: float = _rng.randf_range(float(params.get("speed_min", 1.0)), float(params.get("speed_max", 2.0)))
		var jitter: float = float(params.get("jitter", 0.0))
		var offset := Vector3.ZERO
		if jitter > 0.0:
			offset = Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-0.3, 0.3), _rng.randf_range(-1.0, 1.0)) * jitter
		var i: int = count
		px[i] = origin.x + offset.x
		py[i] = origin.y + offset.y
		pz[i] = origin.z + offset.z
		var velocity: Vector3 = direction * speed
		vx[i] = velocity.x
		vy[i] = velocity.y
		vz[i] = velocity.z
		age[i] = 0.0
		life[i] = _rng.randf_range(float(params.get("life_min", 0.5)), float(params.get("life_max", 1.0)))
		size_start[i] = float(params.get("size_start", 0.1))
		size_end[i] = float(params.get("size_end", 0.0))
		gravity[i] = float(params.get("gravity", 0.0))
		drag[i] = float(params.get("drag", 0.0))
		bounce[i] = float(params.get("bounce", 0.0))
		friction[i] = float(params.get("friction", 0.0))
		spin[i] = _rng.randf_range(-1.0, 1.0) * float(params.get("spin", 0.0))
		colour_start[i] = params.get("colour_start", Color.WHITE)
		colour_end[i] = params.get("colour_end", Color(1, 1, 1, 0))
		count += 1
		made += 1
	return made


## Advances every particle by `dt` seconds (any size) and removes the ones that have expired.
func step(dt: float) -> void:
	if dt <= 0.0:
		return
	var i: int = 0
	while i < count:
		age[i] += dt
		if age[i] >= life[i]:
			_remove(i)
			continue
		var g: float = -gravity[i]
		var k: float = drag[i]
		var fx: PackedFloat64Array = advance_1d(px[i], vx[i], 0.0, k, dt)
		var fy: PackedFloat64Array = advance_1d(py[i], vy[i], g, k, dt)
		var fz: PackedFloat64Array = advance_1d(pz[i], vz[i], 0.0, k, dt)
		px[i] = fx[0]
		vx[i] = fx[1]
		py[i] = fy[0]
		vy[i] = fy[1]
		pz[i] = fz[0]
		vz[i] = fz[1]
		if py[i] < floor_y:
			py[i] = floor_y
			if vy[i] < 0.0:
				vy[i] = -vy[i] * bounce[i]
				var slide: float = 1.0 - friction[i]
				vx[i] *= slide
				vz[i] *= slide
		i += 1


## Fraction of life used, 0 at birth and 1 at death.
func life_fraction(i: int) -> float:
	return clampf(age[i] / maxf(life[i], 0.0001), 0.0, 1.0)


## Current size: eases from the start size to the end size over the particle's life.
func size_of(i: int) -> float:
	return lerpf(size_start[i], size_end[i], life_fraction(i))


## Current colour: blends start to end over its life, and fades out over the last 35 percent.
func colour_of(i: int) -> Color:
	var f: float = life_fraction(i)
	var c: Color = colour_start[i].lerp(colour_end[i], f)
	var fade: float = 1.0 if f < 0.65 else clampf((1.0 - f) / 0.35, 0.0, 1.0)
	c.a *= fade
	return c


## Appends camera-facing quads for every live particle (two triangles each, six vertices).
## `right` and `up` are the camera's axes; spin turns the quad about the view direction.
func fill_quads(right: Vector3, up: Vector3, vertices: PackedVector3Array, colours: PackedColorArray) -> void:
	vertices.clear()
	colours.clear()
	for i: int in count:
		var half: float = size_of(i) * 0.5
		var angle: float = spin[i] * age[i]
		var cs: float = cos(angle)
		var sn: float = sin(angle)
		var r: Vector3 = (right * cs + up * sn) * half
		var u: Vector3 = (up * cs - right * sn) * half
		var centre := Vector3(px[i], py[i], pz[i])
		var a: Vector3 = centre - r - u
		var b: Vector3 = centre + r - u
		var c: Vector3 = centre + r + u
		var d: Vector3 = centre - r + u
		var colour: Color = colour_of(i)
		# Clockwise as seen by the camera (Godot's front face).
		for corner: Vector3 in [a, c, b, a, d, c]:
			vertices.append(corner)
			colours.append(colour)


func position_of(i: int) -> Vector3:
	return Vector3(px[i], py[i], pz[i])


func velocity_of(i: int) -> Vector3:
	return Vector3(vx[i], vy[i], vz[i])


## Uniform random direction inside a cone of half-angle `spread` around `axis`.
func _random_in_cone(axis: Vector3, spread: float) -> Vector3:
	var a: Vector3 = axis.normalized() if axis.length() > 0.0 else Vector3.UP
	var cos_max: float = cos(clampf(spread, 0.0, PI))
	var cos_theta: float = lerpf(cos_max, 1.0, _rng.randf())  # uniform over the cap's area
	var sin_theta: float = sqrt(maxf(1.0 - cos_theta * cos_theta, 0.0))
	var phi: float = _rng.randf() * TAU
	var helper: Vector3 = Vector3.RIGHT if absf(a.x) < 0.9 else Vector3.UP
	var u: Vector3 = a.cross(helper).normalized()
	var w: Vector3 = a.cross(u)
	return (a * cos_theta + (u * cos(phi) + w * sin(phi)) * sin_theta).normalized()


func _remove(i: int) -> void:
	var last: int = count - 1
	if i != last:
		px[i] = px[last]
		py[i] = py[last]
		pz[i] = pz[last]
		vx[i] = vx[last]
		vy[i] = vy[last]
		vz[i] = vz[last]
		age[i] = age[last]
		life[i] = life[last]
		size_start[i] = size_start[last]
		size_end[i] = size_end[last]
		gravity[i] = gravity[last]
		drag[i] = drag[last]
		bounce[i] = bounce[last]
		friction[i] = friction[last]
		spin[i] = spin[last]
		colour_start[i] = colour_start[last]
		colour_end[i] = colour_end[last]
	count -= 1
