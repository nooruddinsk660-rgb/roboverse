class_name CameraRig
extends RefCounted
## Gentle camera motion on top of the fitted view: a settling zoom when a mission
## starts, a small push-in when it is won, shake on a bump, and a very slow
## breathing drift. It produces only a zoom factor and a screen-space offset; the
## view applies them to the camera frustum.
##
## SAFETY BOUND: the fitted view leaves a 6 percent margin around the map. The
## extremes here (a push-in to 0.975 and shake of up to 2 percent of the half-width)
## are chosen to stay inside that margin; a test projects the map's corners under the
## worst combination to prove it.

const INTRO_ZOOM: float = 1.14
const PUSH_ZOOM: float = 0.975
const MAX_SHAKE_NDC: float = 0.02
const BREATH_NDC: float = 0.004
const BREATH_HZ: float = 0.25

var zoom_spring := Spring.new(7.0, 0.72, 1.0)
var shake := Shake.new(3)
var reduced_motion: bool = false
var _time: float = 0.0


func reset() -> void:
	zoom_spring.snap_to(1.0)
	shake.reset()
	_time = 0.0


## A mission has just opened: start a little farther back and settle in.
func intro() -> void:
	if reduced_motion:
		zoom_spring.snap_to(1.0)
		return
	zoom_spring.value = INTRO_ZOOM
	zoom_spring.velocity = 0.0
	zoom_spring.target = 1.0


## The mission was won: a slight push-in.
func celebrate() -> void:
	if not reduced_motion:
		zoom_spring.target = PUSH_ZOOM


func relax() -> void:
	zoom_spring.target = 1.0


## An impact of strength 0..1.
func bump(strength: float) -> void:
	if not reduced_motion:
		shake.add(strength)


func step(dt: float) -> void:
	if dt <= 0.0:
		return
	_time += dt
	zoom_spring.step(dt)
	shake.step(dt)


## Multiplies the camera's field size: above 1 is farther away, below 1 is closer.
func zoom() -> float:
	return 1.0 if reduced_motion else clampf(zoom_spring.value, 0.9, 1.3)


## Screen-space offset as a fraction of half the picture width (x) and half its height (y).
func offset_ndc() -> Vector2:
	if reduced_motion:
		return Vector2.ZERO
	var drift := Vector2(0.0, BREATH_NDC * sin(TAU * BREATH_HZ * _time))
	return shake.offset(Vector2(MAX_SHAKE_NDC, MAX_SHAKE_NDC)) + drift


static func worst_case_offset_ndc() -> float:
	return MAX_SHAKE_NDC + BREATH_NDC
