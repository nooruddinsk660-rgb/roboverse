class_name QualityMonitor
extends RefCounted
## Watches the frame times and picks a quality tier, so the game stays smooth on a
## weak phone and shows more on a strong one.
##
## Rules (all hysteresis, so it never flaps):
##   - the first `warmup_seconds` are ignored (loading hiccups)
##   - the 95th-percentile frame time of the last `window` frames is the measure
##   - DOWN one tier when that p95 stays above `down_ms` for `down_seconds`
##   - UP one tier when it stays below `up_ms` for `up_seconds`, never above `max_tier`
##   - at least `dwell_seconds` between any two changes
## The percentile is used rather than the average because a game that is fast on
## average but stutters every half second FEELS bad.

enum Tier { LOW, MID, HIGH }

const TIER_NAMES: Array[String] = ["low", "mid", "high"]

var tier: int = Tier.MID
var max_tier: int = Tier.MID
var window: int = 90
var warmup_seconds: float = 2.0
var down_ms: float = 24.0
var up_ms: float = 17.5
var down_seconds: float = 1.2
var up_seconds: float = 8.0
var dwell_seconds: float = 5.0
## null = automatic. Otherwise the tier is fixed (set from the info panel).
var forced_tier: int = -1

var _samples := PackedFloat32Array()
var _next: int = 0
var _filled: int = 0
var _elapsed: float = 0.0
var _slow_for: float = 0.0
var _fast_for: float = 0.0
var _since_change: float = 1.0e9
var _changes: int = 0


func _init(start_tier: int = Tier.MID, highest_allowed: int = Tier.MID) -> void:
	tier = start_tier
	max_tier = highest_allowed
	_samples.resize(window)


## Feeds one frame time (milliseconds). Returns true when the tier just changed.
func record(frame_ms: float) -> bool:
	var dt: float = frame_ms / 1000.0
	_elapsed += dt
	_since_change += dt
	if forced_tier >= 0:
		var changed: bool = tier != forced_tier
		tier = forced_tier
		return changed
	_samples[_next] = frame_ms
	_next = (_next + 1) % window
	_filled = mini(_filled + 1, window)
	if _elapsed < warmup_seconds or _filled < window / 2:
		return false
	var p95: float = percentile(95.0)
	if p95 > down_ms:
		_slow_for += dt
		_fast_for = 0.0
	elif p95 < up_ms:
		_fast_for += dt
		_slow_for = 0.0
	else:
		_slow_for = 0.0
		_fast_for = 0.0
	if _since_change < dwell_seconds:
		return false
	if _slow_for >= down_seconds and tier > Tier.LOW:
		return _change(tier - 1)
	if _fast_for >= up_seconds and tier < max_tier:
		return _change(tier + 1)
	return false


## The p-th percentile (0..100) of the recent frame times, by nearest rank.
func percentile(p: float) -> float:
	if _filled == 0:
		return 0.0
	var copy := PackedFloat32Array()
	copy.resize(_filled)
	for i: int in _filled:
		copy[i] = _samples[i]
	copy.sort()
	var rank: int = clampi(int(ceil(p / 100.0 * _filled)) - 1, 0, _filled - 1)
	return copy[rank]


func average() -> float:
	if _filled == 0:
		return 0.0
	var total: float = 0.0
	for i: int in _filled:
		total += _samples[i]
	return total / _filled


func tier_name() -> String:
	return TIER_NAMES[tier]


func get_changes() -> int:
	return _changes


## How many effects the tier allows: 0.45 of the particles on LOW.
func particle_scale() -> float:
	return 0.45 if tier == Tier.LOW else 1.0


## Real sun shadows are only for the HIGH tier.
func shadows_enabled() -> bool:
	return tier == Tier.HIGH


func _change(new_tier: int) -> bool:
	tier = new_tier
	_since_change = 0.0
	_slow_for = 0.0
	_fast_for = 0.0
	_changes += 1
	return true
