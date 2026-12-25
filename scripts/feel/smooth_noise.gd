class_name SmoothNoise
extends RefCounted
## Deterministic smooth 1D noise in [-1, 1] ("value noise"): random values at
## integer points (from an integer hash, so no random generator state) blended with
## Perlin's quintic curve, which makes the result continuous with continuous slope.
## Used for camera shake and idle wander; the same seed always gives the same curve.


## A repeatable pseudo-random number in [-1, 1] for an integer lattice point.
static func lattice(seed_value: int, index: int) -> float:
	var h: int = (index * 374761393 + seed_value * 668265263) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	h = h ^ (h >> 16)
	return float(h & 0xffff) / 32767.5 - 1.0


static func sample(seed_value: int, x: float) -> float:
	var cell: int = int(floor(x))
	var f: float = x - float(cell)
	var u: float = f * f * f * (f * (f * 6.0 - 15.0) + 10.0)
	return lerpf(lattice(seed_value, cell), lattice(seed_value, cell + 1), u)


## Two layers (one octave up at half strength) for a livelier wobble, still within [-1, 1].
static func sample2(seed_value: int, x: float) -> float:
	return (sample(seed_value, x) + 0.5 * sample(seed_value + 101, x * 2.13)) / 1.5
