class_name Sfx
extends RefCounted
## Every sound in the game, made from maths (no audio files yet): short, warm,
## toy-like blips and a seamless motor hum. All are 16-bit mono at 22050 Hz and
## quiet by design (peak well below full scale). Tests check length, loudness,
## clean starts and ends, and that the motor loops without a click.

const RATE: int = 22050
const NAMES: Array[String] = ["place", "tap", "nope", "bump", "bolt", "success", "hint", "motor", "star", "pickup", "drop", "tick", "trash", "pip_hello", "pip_curious", "pip_think"]

static var _cache: Dictionary = {}


## The stream for a sound name (cached), or null for an unknown name.
static func get_stream(sound: String) -> AudioStreamWAV:
	if not NAMES.has(sound):
		return null
	if not _cache.has(sound):
		_cache[sound] = _make(sound)
	return _cache[sound]


static func _make(sound: String) -> AudioStreamWAV:
	match sound:
		"place":
			return _wav(_notes([[660.0, 0.05, 0.9], [990.0, 0.06, 0.7]], 0.45))
		"tap":
			return _wav(_notes([[880.0, 0.045, 0.9]], 0.35))
		"nope":
			return _wav(_notes([[330.0, 0.11, 0.9], [247.0, 0.16, 0.9]], 0.4))
		"bump":
			return _wav(_thud(0.28))
		"bolt":
			return _wav(_notes([[1175.0, 0.09, 0.8], [1568.0, 0.2, 0.9]], 0.45))
		"success":
			return _wav(_notes([[523.0, 0.12, 0.8], [659.0, 0.12, 0.8], [784.0, 0.12, 0.8], [1047.0, 0.34, 0.9]], 0.5))
		"hint":
			return _wav(_notes([[784.0, 0.1, 0.8], [988.0, 0.16, 0.9]], 0.38))
		"star":
			return _wav(_notes([[1046.5, 0.28, 0.9]], 0.42))
		"pickup":
			return _wav(_notes([[587.0, 0.05, 0.9], [880.0, 0.07, 0.8]], 0.4))
		"drop":
			return _wav(_notes([[392.0, 0.05, 0.5], [784.0, 0.08, 0.9]], 0.5))
		"tick":
			return _wav(_notes([[1320.0, 0.046, 0.7]], 0.28))
		"trash":
			return _wav(_notes([[440.0, 0.06, 0.8], [294.0, 0.07, 0.8], [196.0, 0.12, 0.9]], 0.45))
		"pip_hello":
			return _wav(_notes([[660.0, 0.06, 0.8], [990.0, 0.06, 0.8], [1320.0, 0.09, 0.7]], 0.32))
		"pip_curious":
			return _wav(_notes([[740.0, 0.07, 0.8], [1110.0, 0.11, 0.7]], 0.3))
		"pip_think":
			return _wav(_notes([[880.0, 0.06, 0.7], [830.0, 0.06, 0.7], [988.0, 0.09, 0.7]], 0.28))
		"motor":
			return _motor()
	return null


## A run of notes [frequency, seconds, decay-speed], one after the other. The
## timbre is a sine with a softer octave above, like a toy xylophone.
static func _notes(notes: Array, volume: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for note: Array in notes:
		var frequency: float = note[0]
		var seconds: float = note[1]
		var decay: float = 6.0 / (note[2] if note[2] > 0.0 else 1.0)
		var count: int = int(seconds * RATE)
		for i: int in count:
			var t: float = float(i) / RATE
			var envelope: float = exp(-t * decay)
			var fade_in: float = minf(float(i) / (RATE * 0.004), 1.0)
			var fade_out: float = minf(float(count - i) / (RATE * 0.008), 1.0)
			var wave: float = sin(TAU * frequency * t) + 0.3 * sin(TAU * frequency * 2.0 * t)
			out.append(wave * envelope * fade_in * fade_out * volume / 1.3)
	return out


## A low thump with a burst of noise on top.
static func _thud(volume: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var count: int = int(0.22 * RATE)
	var state: int = 12345
	for i: int in count:
		var t: float = float(i) / RATE
		state = (state * 1103515245 + 12345) & 0x7fffffff
		var noise: float = float(state) / float(0x7fffffff) * 2.0 - 1.0
		var body: float = sin(TAU * (95.0 - 40.0 * t) * t) * exp(-t * 14.0)
		var click: float = noise * exp(-t * 70.0) * 0.5
		var fade_in: float = minf(float(i) / (RATE * 0.002), 1.0)
		var fade_out: float = minf(float(count - i) / (RATE * 0.01), 1.0)
		out.append((body + click) * fade_in * fade_out * volume * 2.2)
	return out


## A soft motor hum. Every part has a whole number of cycles in the loop, so the
## loop point is silent and click-free.
static func _motor() -> AudioStreamWAV:
	var seconds: float = 0.5
	var count: int = int(seconds * RATE)
	var out := PackedFloat32Array()
	for i: int in count:
		var t: float = float(i) / RATE
		var hum: float = sin(TAU * 80.0 * t) * 0.5 + sin(TAU * 160.0 * t) * 0.28 + sin(TAU * 240.0 * t) * 0.12
		var whirr: float = sin(TAU * 600.0 * t) * 0.05
		out.append((hum + whirr) * 0.22)
	var stream: AudioStreamWAV = _wav(out)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = count
	return stream


static func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i: int in samples.size():
		var value: int = clampi(int(round(samples[i] * 32767.0)), -32768, 32767)
		bytes.encode_s16(i * 2, value)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = bytes
	return stream


## Reads a stream's samples back as floats in -1..1 (for tests).
static func samples_of(stream: AudioStreamWAV) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var count: int = stream.data.size() / 2
	out.resize(count)
	for i: int in count:
		out[i] = float(stream.data.decode_s16(i * 2)) / 32768.0
	return out
